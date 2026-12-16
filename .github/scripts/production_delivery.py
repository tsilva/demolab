"""Verify the exact CI commit and promote its GitHub Actions build on Vercel."""

import http.client
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VERCEL = "https://api.vercel.com"
GITHUB = "https://api.github.com"


class DeliveryError(Exception):
    """Only explicitly safe messages may reach the runner log."""


class ProviderError(DeliveryError):
    def __init__(self, status):
        self.status = status
        super().__init__(f"Provider request failed (HTTP {status}); response suppressed.")


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise DeliveryError("Provider redirect rejected.")


class InterruptedRequest(DeliveryError):
    """Transport failed without an authoritative HTTP result."""


def request(method, url, token):
    # A POST may already have taken effect when the response is lost.
    for attempt in range(3):
        try:
            return request_once(method, url, token)
        except (InterruptedRequest, ProviderError) as error:
            if method != "GET" or attempt == 2:
                raise
            if isinstance(error, ProviderError) and error.status not in (408, 500, 502, 503, 504):
                raise
            print("Retrying interrupted provider read", attempt + 1)
            time.sleep(0.5 * (attempt + 1))


def request_once(method, url, token):
    headers = {
        "Content-Type": "application/json",
        "User-Agent": "production-delivery",
        "Authorization": "Bearer " + token,
    }
    req = urllib.request.Request(url, headers=headers, method=method)
    try:
        with urllib.request.build_opener(NoRedirect()).open(req, timeout=30) as response:
            if method == "POST":
                return None
            return json.load(response)
    except urllib.error.HTTPError as error:
        raise ProviderError(error.code) from None
    except DeliveryError:
        raise
    except (OSError, http.client.HTTPException, json.JSONDecodeError):
        raise InterruptedRequest(f"Provider {method} interrupted; details suppressed.") from None
    except Exception:
        raise DeliveryError("Provider request failed; details suppressed.") from None


def required(name):
    value = os.environ.get(name, "")
    if not value or any(c in value for c in "\r\n\0"):
        raise DeliveryError(
            "Required workflow credential/configuration is missing or invalid."
        )
    return value


def configuration():
    return json.loads(Path(__file__).with_name("production-delivery.json").read_text())


def context(config):
    if (
        required("GITHUB_REPOSITORY") != config["repository"]
        or required("GITHUB_REF") != "refs/heads/main"
        or required("GITHUB_EVENT_NAME") not in ("workflow_run", "workflow_dispatch")
        or required("GITHUB_WORKFLOW_REF")
        != config["repository"]
        + "/.github/workflows/production-delivery.yml@refs/heads/main"
    ):
        raise DeliveryError(
            "Workflow repository, branch, event or workflow path mismatch; no writes."
        )
    sha = required("GITHUB_SHA")
    if not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise DeliveryError("Invalid commit SHA; no writes.")
    triggering_ci_run(config, sha)
    latest = request(
        "GET",
        GITHUB + "/repos/" + config["repository"] + "/git/ref/heads/main",
        required("GH_TOKEN"),
    )
    if latest["object"]["sha"] != sha:
        raise DeliveryError("This run is superseded by a newer main commit; no writes.")
    return sha


def validate_ci_run(run, config, sha):
    """Accept only the approved repository's successful main-push CI."""
    try:
        for key in ("id", "workflow_id", "run_number", "run_attempt"):
            if type(run[key]) is not int or run[key] <= 0:
                raise ValueError()
        expected = {
            "path": ".github/workflows/ci.yml",
            "event": "push",
            "head_branch": "main",
            "head_sha": sha,
            "status": "completed",
            "conclusion": "success",
        }
        if any(run.get(key) != value for key, value in expected.items()):
            raise ValueError()
        for key in ("repository", "head_repository"):
            repo = run[key]
            if (
                type(repo["id"]) is not int
                or repo["id"] != config["githubRepositoryId"]
                or repo["full_name"] != config["repository"]
            ):
                raise ValueError()
    except (KeyError, TypeError, ValueError):
        raise DeliveryError(
            "CI must be a successful main-push run of the approved ci.yml for this exact commit; no writes."
        ) from None

def triggering_ci_run(config, sha):
    # workflow_run's GITHUB_SHA is the default-branch tip, not necessarily the
    # triggering CI commit. Reject stale events instead of deploying that tip.
    if required("GITHUB_EVENT_NAME") != "workflow_run":
        return None
    try:
        event = json.loads(Path(required("GITHUB_EVENT_PATH")).read_text())
        repo = event["repository"]
        if (
            event["action"] != "completed"
            or type(repo["id"]) is not int
            or repo["id"] != config["githubRepositoryId"]
            or repo["full_name"] != config["repository"]
        ):
            raise ValueError()
        run = event["workflow_run"]
        validate_ci_run(run, config, sha)
        return run
    except (OSError, KeyError, TypeError, ValueError):
        raise DeliveryError("Invalid completed CI event; no credentials requested.") from None

def verify_ci(config, sha):
    """Recheck CI once; pending, failed or superseded CI never holds a runner."""
    trigger = triggering_ci_run(config, sha)
    url = (
        GITHUB
        + "/repos/"
        + config["repository"]
        + "/actions/workflows/ci.yml/runs?"
        + urllib.parse.urlencode(
            {"head_sha": sha, "branch": "main", "event": "push", "per_page": 10}
        )
    )
    try:
        runs = request("GET", url, required("GH_TOKEN"))["workflow_runs"]
        candidates = [run for run in runs if run.get("head_sha") == sha]
        if not candidates or any(
            type(run.get("run_number")) is not int for run in candidates
        ):
            raise ValueError()
        latest = max(candidates, key=lambda run: run["run_number"])
        validate_ci_run(latest, config, sha)
        if trigger and any(
            latest[key] != trigger[key]
            for key in ("id", "workflow_id", "run_attempt", "run_number")
        ):
            raise ValueError()
    except (KeyError, TypeError, ValueError):
        raise DeliveryError(
            "The latest exact-commit CI run must already have succeeded; delivery held without waiting."
        ) from None


def vercel(config, method, path):
    return request(
        method,
        VERCEL + path + "?teamId=" + config["vercelTeamId"],
        required("VERCEL_TOKEN"),
    )


def verify_checkout(sha):
    head = subprocess.run(
        ["git", "rev-parse", "HEAD"], cwd=ROOT, capture_output=True, text=True, check=True, timeout=10,
    )
    if head.stdout.strip() != sha:
        raise DeliveryError("Checkout does not match the authorized commit.")


def verify_project(config):
    project = vercel(config, "GET", "/v9/projects/" + config["vercelProjectId"])
    link = project.get("link") or {}
    if (
        project.get("id") != config["vercelProjectId"]
        or project.get("accountId") != config["vercelTeamId"]
        or project.get("name") != config["vercelProjectName"]
        or (project.get("rootDirectory") or ".") != config["rootDirectory"]
        or project.get("nodeVersion") != config["nodeVersion"] + ".x"
        or link.get("type") != "github"
        or str(link.get("repoId")) != str(config["githubRepositoryId"])
        or f"{link.get('org')}/{link.get('repo')}" != config["repository"]
        or link.get("productionBranch") not in (None, "main")
    ):
        raise DeliveryError("Vercel project, GitHub link, root or Node version mismatch.")
    return project


def verify_domains(config):
    project = config["vercelProjectId"]
    for domain in config["productionDomains"]:
        record = vercel(config, "GET", f"/v9/projects/{project}/domains/{domain}")
        if (
            record.get("name") != domain
            or record.get("projectId") != project
            or record.get("verified") is not True
            or any(record.get(field) for field in ("gitBranch", "customEnvironmentId", "redirect"))
        ):
            raise DeliveryError("Expected a verified Production domain on the pinned project.")


def static_target(config):
    """Only nonsecret project coordinates cross the reusable workflow boundary."""
    if any(config[key] != [] for key in ("secretNames", "configNames", "publicBuildNames")):
        raise DeliveryError("Static delivery requires empty application allowlists.")
    settings = json.loads((ROOT / config["rootDirectory"] / "vercel.json").read_text())
    if settings.get("git", {}).get("deploymentEnabled") is not False:
        raise DeliveryError("Expected automatic Vercel Git deployments to be disabled.")
    return {key: config[key] for key in (
        "vercelProjectId", "vercelProjectName", "productionDomains", "nodeVersion", "rootDirectory"
    )}


def verify_publication(meta):
    digest = required("STAGED_MANIFEST")
    if (not re.fullmatch(r"[a-f0-9]{64}", digest)
            or digest != required("HANDOFF_MANIFEST")
            or digest != meta.get("publicManifest")):
        raise DeliveryError("Staged and independently packaged manifests must match.")
    try:
        receipt = json.loads(required("PUBLIC_RECEIPT"))
        total = receipt["assets"]
        valid = (
            receipt["manifestSha256"] == digest and receipt["mode"] == "full"
            and type(total) is int and 5 <= total <= 1024
            and receipt["publicChecks"] == total and receipt["challenged"] == 0
            and all(type(receipt[k]) is int and 0 <= receipt[k] <= total for k in ("uploaded", "reused"))
            and receipt["uploaded"] + receipt["reused"] == total
        )
    except (TypeError, KeyError, ValueError):
        valid = False
    if not valid:
        raise DeliveryError("The complete public CDN receipt is missing or does not match.")


def verify_staged(config, deployment_id, sha):
    if not re.fullmatch(r"dpl_[A-Za-z0-9]+", deployment_id):
        raise DeliveryError("Invalid staged deployment ID.")
    deployment = vercel(config, "GET", "/v13/deployments/" + deployment_id)
    meta = deployment.get("meta") or {}
    if (
        deployment.get("id") != deployment_id
        or deployment.get("projectId") != config["vercelProjectId"]
        or deployment.get("target") != "production"
        or deployment.get("readyState") != "READY"
        or deployment.get("prebuilt") is not True
        or deployment.get("alias") != []
        or deployment.get("aliasError")
        or meta.get("prebuiltCommit") != sha
        or meta.get("prebuiltRun") != required("GITHUB_RUN_ID")
        or meta.get("prebuiltAttempt") != required("GITHUB_RUN_ATTEMPT")
    ):
        raise DeliveryError("Vercel did not verify the staged prebuilt commit and Actions run.")
    verify_publication(meta)


def wait_for_alias(config, domain, deployment_id):
    for attempt in range(24):
        try:
            alias = vercel(config, "GET", "/v4/aliases/" + domain)
        except ProviderError as error:
            if error.status != 404:
                raise
        else:
            if alias.get("alias") != domain or alias.get("projectId") != config["vercelProjectId"]:
                raise DeliveryError("Production alias belongs to a different project.")
            if alias.get("deploymentId") == deployment_id:
                print(f"{domain} is serving {deployment_id}")
                return
        if attempt < 23:
            time.sleep((0.5, 1, 2, 4)[attempt] if attempt < 4 else 6)
    raise DeliveryError("Timed out waiting for the verified Production alias.")


def promote(config, sha):
    deployment_id = required("DEPLOYMENT_ID")
    # All three reads use pinned targets. Never open the promotion window
    # until all checks pass and main is verified again.
    with ThreadPoolExecutor(max_workers=3) as pool:
        checks = (
            pool.submit(verify_project, config),
            pool.submit(verify_staged, config, deployment_id, sha),
            pool.submit(verify_domains, config),
        )
        for check in checks:
            check.result()
    if context(config) != sha:
        raise DeliveryError("Release identity changed during validation.")
    project = config["vercelProjectId"]
    if not config["productionDomains"]:
        raise DeliveryError("No Production alias configured.")
    try:
        vercel(config, "POST", f"/v10/projects/{project}/promote/{deployment_id}")
    except (InterruptedRequest, ProviderError) as error:
        if isinstance(error, ProviderError) and error.status not in (500, 502, 503, 504):
            raise
        # The write may have committed. Never replay it. Only a verified
        # pointer to this exact staged deployment can authorize the purge.
        print("Ambiguous promotion response. Checking live aliases without resubmitting.")
    for domain in config["productionDomains"]:
        wait_for_alias(config, domain, deployment_id)
    print(f"Production READY: {deployment_id} commit {sha}")


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ("check", "promote"):
        raise DeliveryError("Use check or promote.")
    operation = sys.argv[1]
    config = configuration()
    sha = context(config)
    verify_checkout(sha)
    verify_ci(config, sha)
    target = static_target(config)
    if operation == "check":
        with Path(required("GITHUB_OUTPUT")).open("a") as stream:
            print("target=" + json.dumps(target, separators=(",", ":")), file=stream)
        print("CI passed for commit " + sha)
    else:
        promote(config, sha)


if __name__ == "__main__":
    try:
        main()
    except DeliveryError as error:
        sys.exit(str(error))
    except Exception:
        sys.exit("Production delivery failed; private details suppressed.")
