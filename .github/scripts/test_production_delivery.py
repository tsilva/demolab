"""Fail-closed delivery tests; all external requests are mocked."""

import importlib.util
import os
import unittest
from pathlib import Path
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    "delivery", Path(__file__).with_name("production_delivery.py")
)
d = importlib.util.module_from_spec(spec)
spec.loader.exec_module(d)


class CompletedCIGateTests(unittest.TestCase):
    """Synthetic GitHub events exercise the production authorization boundary."""

    def setUp(self):
        import json
        import tempfile

        self.json = json
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.event_path = Path(self.temp.name) / "event.json"
        self.sha = "a" * 40
        self.repo = {"id": 123, "full_name": "tsilva/example"}
        self.config = {"repository": "tsilva/example", "githubRepositoryId": 123}
        self.run = {
            "id": 51, "workflow_id": 12, "run_number": 3, "run_attempt": 1,
            "path": ".github/workflows/ci.yml", "event": "push",
            "head_branch": "main", "head_sha": self.sha,
            "status": "completed", "conclusion": "success",
            "repository": self.repo.copy(), "head_repository": self.repo.copy(),
        }
        self.env = {
            "GITHUB_REPOSITORY": "tsilva/example", "GITHUB_REF": "refs/heads/main",
            "GITHUB_EVENT_NAME": "workflow_run", "GITHUB_SHA": self.sha,
            "GITHUB_WORKFLOW_REF": "tsilva/example/.github/workflows/production-delivery.yml@refs/heads/main",
            "GITHUB_EVENT_PATH": str(self.event_path), "GH_TOKEN": "fake-github",
        }
        self.write_event(self.run)

    def write_event(self, run, **changes):
        event = {"action": "completed", "repository": self.repo, "workflow_run": run}
        self.event_path.write_text(self.json.dumps(event | changes))

    def test_completed_main_ci_authorizes_its_exact_commit_without_sleeping(self):
        with (
            patch.dict(os.environ, self.env, clear=True),
            patch.object(d, "request", side_effect=[
                {"object": {"sha": self.sha}}, {"workflow_runs": [self.run]},
            ]) as request,
            patch.object(d.time, "sleep") as sleep,
        ):
            self.assertEqual(d.context(self.config), self.sha)
            d.verify_ci(self.config, self.sha)
        self.assertEqual(request.call_count, 2)
        sleep.assert_not_called()
        self.assertTrue(all(call.args[0] == "GET" for call in request.call_args_list))

    def test_manual_dispatch_requires_already_successful_ci_without_event_file(self):
        self.event_path.unlink()
        with (
            patch.dict(os.environ, self.env | {"GITHUB_EVENT_NAME": "workflow_dispatch"}, clear=True),
            patch.object(d, "request", return_value={"workflow_runs": [self.run]}),
            patch.object(d.time, "sleep") as sleep,
        ):
            d.verify_ci(self.config, self.sha)
        sleep.assert_not_called()

    def test_push_and_untrusted_events_are_rejected_before_network(self):
        for event in ("push", "pull_request", "pull_request_target", "repository_dispatch"):
            with (
                self.subTest(event=event),
                patch.dict(os.environ, self.env | {"GITHUB_EVENT_NAME": event}, clear=True),
                patch.object(d, "request") as request,
            ):
                with self.assertRaises(d.DeliveryError):
                    d.context(self.config)
                request.assert_not_called()

    def test_untrusted_or_unsuccessful_trigger_is_rejected_before_network(self):
        bad = [
            {"head_sha": "b" * 40}, {"head_branch": "feature"},
            {"event": "pull_request"}, {"event": "workflow_dispatch"},
            {"path": ".github/workflows/impostor.yml"},
            {"conclusion": "failure"}, {"conclusion": "cancelled"},
            {"conclusion": "skipped"}, {"conclusion": "neutral"},
            {"status": "in_progress"}, {"id": 0}, {"run_attempt": True},
            {"head_repository": self.repo | {"id": 456}},
            {"repository": self.repo | {"id": 456}},
            {"head_repository": self.repo | {"full_name": "attacker/example"}},
        ]
        for change in bad:
            self.write_event(self.run | change)
            with (
                self.subTest(change=change), patch.dict(os.environ, self.env, clear=True),
                patch.object(d, "request") as request,
            ):
                with self.assertRaises(d.DeliveryError):
                    d.context(self.config)
                request.assert_not_called()

    def test_invalid_event_envelope_is_rejected_before_network(self):
        for changes in ({"action": "requested"}, {"repository": self.repo | {"id": 456}}):
            self.write_event(self.run, **changes)
            with (
                self.subTest(changes=changes), patch.dict(os.environ, self.env, clear=True),
                patch.object(d, "request") as request,
            ):
                with self.assertRaises(d.DeliveryError):
                    d.context(self.config)
                request.assert_not_called()
        self.event_path.write_text("not-json")
        with patch.dict(os.environ, self.env, clear=True), patch.object(d, "request") as request:
            with self.assertRaises(d.DeliveryError):
                d.context(self.config)
            request.assert_not_called()

    def test_authoritative_ci_metadata_must_still_match_the_completed_event(self):
        for change in (
            {"id": 52}, {"workflow_id": 13}, {"run_attempt": 2}, {"run_number": 4},
            {"status": "in_progress"}, {"conclusion": "failure"},
            {"head_repository": self.repo | {"id": 456}},
            {"path": ".github/workflows/impostor.yml"},
        ):
            with (
                self.subTest(change=change), patch.dict(os.environ, self.env, clear=True),
                patch.object(d, "request", return_value={"workflow_runs": [self.run | change]}) as request,
                patch.object(d.time, "sleep") as sleep,
            ):
                with self.assertRaises(d.DeliveryError):
                    d.verify_ci(self.config, self.sha)
                request.assert_called_once()
                sleep.assert_not_called()

    def test_latest_pending_or_failed_run_blocks_an_older_success(self):
        for status, conclusion in (("queued", None), ("in_progress", None), ("completed", "failure")):
            latest = self.run | {"id": 52, "run_number": 4, "status": status, "conclusion": conclusion}
            with (
                self.subTest(status=status),
                patch.dict(os.environ, self.env | {"GITHUB_EVENT_NAME": "workflow_dispatch"}, clear=True),
                patch.object(d, "request", return_value={"workflow_runs": [self.run, latest]}),
                patch.object(d.time, "sleep") as sleep,
            ):
                with self.assertRaises(d.DeliveryError):
                    d.verify_ci(self.config, self.sha)
                sleep.assert_not_called()

    def test_missing_ci_blocks_before_any_secret_access(self):
        with (
            patch.dict(os.environ, self.env, clear=True),
            patch.object(d, "configuration", return_value=self.config),
            patch.object(d.sys, "argv", ["production_delivery.py", "promote"]),
            patch.object(d, "request", side_effect=[
                {"object": {"sha": self.sha}}, {"workflow_runs": []},
            ]),
            patch.object(d, "verify_checkout"),
            patch.object(d, "vercel") as vercel,
            patch.object(d.time, "sleep") as sleep,
        ):
            with self.assertRaises(d.DeliveryError):
                d.main()
        vercel.assert_not_called()
        sleep.assert_not_called()

    def test_main_advancing_after_ci_completion_holds_delivery(self):
        with (
            patch.dict(os.environ, self.env, clear=True),
            patch.object(d, "request", return_value={"object": {"sha": "b" * 40}}),
        ):
            with self.assertRaises(d.DeliveryError):
                d.context(self.config)


class PrebuiltTests(unittest.TestCase):
    def test_pushes_pass_a_boolean_to_the_cache_workflow(self):
        # workflow_run has no manual inputs. A missing input on its own
        # produces an empty string that fails the reusable boolean contract.
        workflow = (d.ROOT / ".github/workflows/production-delivery.yml").read_text()
        self.assertIn("audit: ${{ github.event_name == 'schedule' || inputs.cache_audit == true }}", workflow)
        adapter = (d.ROOT / ".github/workflows/prebuilt-delivery.yml").read_text()
        self.assertLess(adapter.index("mode: cache-gate"), adapter.index("operation: promote"))


    def test_promotion_waits_for_each_target_check_and_final_tip(self):
        for fail in ("verify_project", "verify_domains", "verify_staged", "context", None):
            with (
                self.subTest(fail=fail),
                patch.dict(os.environ, {"DEPLOYMENT_ID": "dpl_example"}),
                patch.object(d, "verify_project") as project,
                patch.object(d, "verify_domains") as domains,
                patch.object(d, "verify_staged") as staged,
                patch.object(d, "context", return_value="b" if fail=="context" else "a") as tip,
                patch.object(d, "vercel") as api,
                patch.object(d, "wait_for_alias") as alias,
            ):
                config = d.configuration()
                if fail:
                    if fail != "context":
                        getattr(d, fail).side_effect = d.DeliveryError("held")
                    with self.assertRaises(d.DeliveryError):
                        d.promote(config, "a")
                    api.assert_not_called()
                    alias.assert_not_called()
                    if fail != "context":
                        tip.assert_not_called()
                else:
                    d.promote(config, "a")
                    tip.assert_called_once_with(config)
                    self.assertEqual(api.call_args.args[1], "POST")
                    alias.assert_called_once_with(config, "demolab.tsilva.eu", "dpl_example")
                for check in (project, domains, staged):
                    check.assert_called_once()

    def test_only_transient_reads_are_retried(self):
        for method, error, count in [
            ("GET", d.InterruptedRequest("lost"), 3), ("GET", d.ProviderError(503), 3),
            ("GET", d.ProviderError(403), 1), ("POST", d.InterruptedRequest("lost"), 1),
            ("POST", d.ProviderError(502), 1),
        ]:
            with (
                self.subTest(method=method, error=error),
                patch.object(d, "request_once", side_effect=error) as send,
                patch.object(d.time, "sleep"),
                self.assertRaises(d.DeliveryError),
            ):
                d.request(method, "https://example.org", "fake")
            self.assertEqual(send.call_count, count)

    def test_lost_promotion_reply_requires_exact_alias_and_never_reposts(self):
        config = d.configuration()
        domain = config["productionDomains"][0]
        alias = {"alias": domain, "projectId": config["vercelProjectId"], "deploymentId": "dpl_current"}
        for change in ({}, {"alias": "other"}, {"projectId": "wrong"}, {"deploymentId": "dpl_old"}):
            with (
                self.subTest(change=change),
                patch.dict(os.environ, {"DEPLOYMENT_ID": "dpl_current"}),
                patch.object(d, "verify_project"), patch.object(d, "verify_domains"),
                patch.object(d, "verify_staged"), patch.object(d, "context", return_value="a"),
                patch.object(d.time, "sleep"),
                patch.object(d, "vercel", side_effect=[d.InterruptedRequest("lost")] + [alias | change]*24) as api,
            ):
                if change:
                    with self.assertRaises(d.DeliveryError):
                        d.promote(config, "a")
                else:
                    d.promote(config, "a")
                methods = [call.args[1] for call in api.call_args_list]
                self.assertEqual(methods[0], "POST")
                self.assertEqual(methods.count("POST"), 1)
                self.assertIn("GET", methods)

    def test_early_publisher_setup_keeps_every_promotion_dependency(self):
        root = d.ROOT / ".github/workflows"
        caller = (root / "production-delivery.yml").read_text()
        adapter = (root / "prebuilt-delivery.yml").read_text()
        publisher = (root / "public-asset-publish.yml").read_text()
        self.assertIn("full-handoff: ${{ github.event_name == 'workflow_dispatch' || github.run_attempt != 1 }}", caller)
        self.assertIn("!inputs.full-handoff && github.event_name == 'workflow_run' && github.run_attempt == 1", adapter)
        self.assertIn("needs: [stage, prepare, assets]", adapter)
        self.assertIn("needs: [stage, receipts]", adapter)
        self.assertIn("needs.receipts.result == 'success'", adapter)
        self.assertNotIn("VERCEL_TOKEN", adapter + caller)
        self.assertIn("HANDOFF: ${{ needs.prepare.outputs.manifest }}", adapter)
        self.assertIn("STORED: ${{ needs.assets.outputs.receipt }}", adapter)
        self.assertNotIn("actions/checkout", publisher)
        self.assertLess(publisher.index("actions/gallery-handoff@"), publisher.index("actions/publish-r2-assets@"))
        for key in ("manifest", "artifact"):
            self.assertIn("steps.handoff.outputs." + key, publisher)

    def test_only_project_coordinates_reach_the_shared_build(self):
        config = d.configuration()
        target = d.static_target(config)
        self.assertEqual(set(target), {
            "vercelProjectId", "vercelProjectName", "productionDomains", "nodeVersion", "rootDirectory"
        })
        for key in ("secretNames", "configNames", "publicBuildNames"):
            with self.subTest(key=key), self.assertRaises(d.DeliveryError):
                d.static_target(config | {key: ["UNREVIEWED"]})

    def test_only_the_same_commit_run_and_attempt_can_be_promoted(self):
        import json
        config = d.configuration()
        sha = "a" * 40
        deployment = "dpl_example"
        digest = "d" * 64
        meta = {"prebuiltCommit": sha, "prebuiltRun": "81", "prebuiltAttempt": "2", "publicManifest": digest}
        receipt = {"mode": "full", "manifestSha256": digest, "assets": 12, "publicChecks": 12,
                   "challenged": 0, "uploaded": 1, "reused": 11}
        staged = {
            "id": deployment, "projectId": config["vercelProjectId"], "target": "production",
            "readyState": "READY", "prebuilt": True, "alias": [], "meta": meta,
        }
        env = {"GITHUB_RUN_ID": "81", "GITHUB_RUN_ATTEMPT": "2", "DEPLOYMENT_ID": deployment,
               "STAGED_MANIFEST": digest, "HANDOFF_MANIFEST": digest, "PUBLIC_RECEIPT": json.dumps(receipt)}
        with (
            patch.dict(os.environ, env, clear=True),
            patch.object(d, "verify_project"),
            patch.object(d, "vercel", return_value=staged) as api,
        ):
            d.verify_staged(config, deployment, sha)
            for bad in ({"mode": "storage"}, {"challenged": 1}, {"publicChecks": 11},
                        {"manifestSha256": "0"*64}, {"reused": 10}):
                with patch.dict(os.environ, {"PUBLIC_RECEIPT": json.dumps(receipt | bad)}), self.assertRaises(d.DeliveryError):
                    d.verify_staged(config, deployment, sha)
            for key in ("STAGED_MANIFEST", "HANDOFF_MANIFEST", "PUBLIC_RECEIPT"):
                with patch.dict(os.environ, {key:"0"*64}), self.assertRaises(d.DeliveryError):
                    d.verify_staged(config, deployment, sha)
            for change in (
                {"meta": meta | {"publicManifest": "b" * 64}},
                {"meta": meta | {"prebuiltCommit": "b" * 40}},
                {"meta": meta | {"prebuiltRun": "80"}},
                {"meta": meta | {"prebuiltAttempt": "1"}},
                {"projectId": "prj_other"}, {"prebuilt": False}, {"alias": ["example.org"]},
            ):
                api.return_value = staged | change
                with self.subTest(change=change), self.assertRaises(d.DeliveryError):
                    d.promote(config, sha)
            self.assertTrue(all(call.args[1] == "GET" for call in api.call_args_list))


if __name__ == "__main__":
    unittest.main()
