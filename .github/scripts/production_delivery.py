"""Verify the exact CI commit and promote its GitHub Actions build on Vercel."""

import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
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


def request(method, url, token):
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


def config_names(config):
    names = config.get("configNames")
    allowed = {
        "ASSET_RETENTION_SECONDS",
        "OPENROUTER_APP_NAME",
        "OPENROUTER_MODEL",
        "OPENROUTER_SITE_URL",
        "R2_ACCOUNT_ID",
        "R2_BUCKET_NAME",
        "R2_ENDPOINT",
        "R2_OBJECT_PREFIX",
        "SENTRY_BASE_URL",
        "SENTRY_DSN",
        "SENTRY_ENVIRONMENT",
        "SENTRY_ORG",
        "SENTRY_PROJECT",
        "SENTRY_TRACES_SAMPLE_RATE",
        "TUBESCRIBE_PUBLIC_ORIGIN",
    }
    if (
        not isinstance(names, list)
        or any(not isinstance(name, str) for name in names)
        or len(names) != len(set(names))
        or any(name not in config["secretNames"] for name in names)
        or any(
            name not in allowed
            and not name.startswith(("NEXT_PUBLIC_", "PUBLIC_", "VITE_"))
            for name in names
        )
    ):
        raise DeliveryError("Invalid pinned public configuration allowlist; no writes.")
    return set(names)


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


def public_build_settings(config):
    names = config["publicBuildNames"]
    if not names:
        return {}
    if not set(names) <= config_names(config):
        raise DeliveryError("Build settings must be explicitly classified as public Config.")
    project = config["vercelProjectId"]
    rows = vercel(config, "GET", f"/v10/projects/{project}/env")["envs"]
    settings = {}
    for key in names:
        matches = [
            row for row in rows
            if row.get("key") == key and "production" in row.get("target", [])
        ]
        if len(matches) != 1:
            raise DeliveryError("Expected one Production build setting for " + key + ".")
        row = matches[0]
        if (
            row["target"] != ["production"]
            or row.get("gitBranch")
            or row.get("customEnvironmentIds")
            or row.get("type") not in ("plain", "encrypted")
            or row.get("visibility") not in (None, "config")
            or not re.fullmatch(r"[A-Za-z0-9_-]+", row.get("id", ""))
        ):
            raise DeliveryError("Invalid public Production build setting " + key + ".")
        value = vercel(config, "GET", f"/v1/projects/{project}/env/{row['id']}")
        public = value.get("value")
        if (
            value.get("key") != key
            or not isinstance(public, str)
            or not public
            or any(ord(char) < 32 or ord(char) == 127 for char in public)
        ):
            raise DeliveryError("Invalid public value for " + key + ".")
        settings[key] = public
    return settings


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x") as stream:
        json.dump(value, stream)


def prepare(config):
    root = config["rootDirectory"]
    settings_file = json.loads((ROOT / root / "vercel.json").read_text())
    if settings_file.get("git", {}).get("deploymentEnabled") is not False:
        raise DeliveryError("Expected automatic Vercel Git deployments to be disabled.")
    project = verify_project(config)
    verify_domains(config)
    settings = public_build_settings(config)
    fields = (
        "framework", "nodeVersion", "buildCommand", "installCommand", "outputDirectory",
        "directoryListing", "analyticsId", "rootDirectory", "sourceFilesOutsideRootDirectory",
    )
    link = {
        "projectId": config["vercelProjectId"],
        "orgId": config["vercelTeamId"],
        "projectName": config["vercelProjectName"],
    }
    write_json(ROOT / root / ".vercel/project.json", link | {
        "settings": {key: project.get(key) for key in fields},
    })
    if root != ".":
        write_json(ROOT / ".vercel/repo.json", {
            "remoteName": "origin",
            "projects": [{"name": link["projectName"], "orgId": link["orgId"],
                          "id": link["projectId"], "directory": root}],
        })
    with Path(required("GITHUB_ENV")).open("a") as stream:
        for name, value in settings.items():
            stream.write(f"{name}={value}\n")


def verify_artifact(config):
    output = ROOT / config["rootDirectory"] / ".vercel/output"
    artifact = json.loads((output / "config.json").read_text())
    if artifact.get("version") != 3 or not any(
        item.is_file()
        for directory in ("static", "functions")
        for item in (output / directory).rglob("*")
    ):
        raise DeliveryError("Expected a nonempty Vercel Build Output API artifact.")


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


def stage(config, sha):
    verify_artifact(config)
    env = os.environ.copy()
    if config["rootDirectory"] == ".":
        env["VERCEL_ORG_ID"] = config["vercelTeamId"]
        env["VERCEL_PROJECT_ID"] = config["vercelProjectId"]
    else:
        env.pop("VERCEL_ORG_ID", None)
        env.pop("VERCEL_PROJECT_ID", None)
    response = subprocess.run(
        [
            "vercel", "deploy", "--prebuilt", "--prod", "--skip-domain", "--archive=tgz",
            "--yes", "--non-interactive", "--meta", "prebuiltCommit=" + sha,
            "--meta", "prebuiltRun=" + required("GITHUB_RUN_ID"),
            "--meta", "prebuiltAttempt=" + required("GITHUB_RUN_ATTEMPT"),
        ],
        cwd=ROOT, env=env, capture_output=True, text=True, timeout=900,
    )
    if response.returncode:
        raise DeliveryError("Vercel prebuilt upload failed; CLI output suppressed.")
    payload = json.loads(response.stdout)
    deployment_id = payload.get("deployment", {}).get("id", "")
    if payload.get("status") != "ok" or not isinstance(deployment_id, str):
        raise DeliveryError("Vercel did not confirm prebuilt upload.")
    verify_staged(config, deployment_id, sha)
    with Path(required("GITHUB_OUTPUT")).open("a") as stream:
        stream.write(f"deployment_id={deployment_id}\n")
    print(f"Verified staged prebuilt deployment {deployment_id} commit {sha}")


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
            time.sleep(5)
    raise DeliveryError("Timed out waiting for the verified Production alias.")


def promote(config, sha):
    deployment_id = required("DEPLOYMENT_ID")
    verify_staged(config, deployment_id, sha)
    verify_domains(config)
    context(config)
    project = config["vercelProjectId"]
    vercel(config, "POST", f"/v10/projects/{project}/promote/{deployment_id}")
    for domain in config["productionDomains"]:
        wait_for_alias(config, domain, deployment_id)
    print(f"Production READY: {deployment_id} commit {sha}")


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ("check", "prepare", "stage", "promote"):
        raise DeliveryError("Use check, prepare, stage or promote.")
    operation = sys.argv[1]
    config = configuration()
    sha = context(config)
    verify_checkout(sha)
    verify_ci(config, sha)
    if operation == "check":
        print("CI passed for commit " + sha)
    elif operation == "prepare":
        prepare(config)
    elif operation == "stage":
        stage(config, sha)
    else:
        promote(config, sha)


if __name__ == "__main__":
    try:
        main()
    except DeliveryError as error:
        sys.exit(str(error))
    except Exception:
        sys.exit("Production delivery failed; private details suppressed.")
