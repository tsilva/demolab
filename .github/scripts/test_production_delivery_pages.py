import unittest
from pathlib import Path
from unittest.mock import patch

from verify_pages import SITE, verify


class PageChecks(unittest.TestCase):
    path = "/demo/mac"
    home = ('<html data-dpl-id="gha-123-1"><meta name="release-manifest" content="manifest">'
            '<meta name="demo-paths" content="/demo/mac">')
    page = home + f'<link rel="canonical" href="{SITE}{path}">'
    hit = {"cf-cache-status": "HIT", "cache-control": "public, max-age=0, must-revalidate"}

    def reader(self, page=None, headers=None, bypass="DYNAMIC"):
        def read(path, extra=None):
            if path == "/":
                return {}, self.home
            if path == "/catalog.json":
                return {}, '[{"path":"/demo/mac"}]'
            if path == self.path + "?cache_probe=1":
                return {"cf-cache-status": bypass}, ""
            self.assertEqual(path, self.path)
            if extra:
                return {"cf-cache-status": bypass}, ""
            return headers or self.hit, page or self.page
        return read

    def test_browser_wait_starts_after_purge_and_checks_release_identity(self):
        workflow = (Path(__file__).resolve().parents[1] / "workflows/prebuilt-delivery.yml").read_text()
        job = workflow.split("\n  verify-pages:\n", 1)[1]
        self.assertRegex(job, r"(?m)^    needs: refresh-pages$")
        self.assertRegex(job, r"(?m)^          wait-for-purge: true$")
        self.assertNotIn("id-token: write", job)

    def test_require_the_promoted_release_and_matching_page(self):
        verify(self.reader(), "123")
        with self.assertRaisesRegex(ValueError, "homepage deployment"):
            verify(self.reader(), "124")
        for value in ("gha-123-1", "manifest", self.path):
            with self.assertRaisesRegex(ValueError, "Wrong release"):
                verify(self.reader(page=self.page.replace(value, "stale")))

    @patch("verify_pages.time.sleep")
    def test_fail_missing_cache_and_unsafe_variants(self, _sleep):
        with self.assertRaisesRegex(ValueError, "No warm"):
            verify(self.reader(headers=self.hit | {"cf-cache-status": "MISS"}))
        with self.assertRaisesRegex(ValueError, "Unexpected page Worker"):
            verify(self.reader(headers=self.hit | {"x-demolab-cache": "HIT"}))
        with self.assertRaisesRegex(ValueError, "Unsafe"):
            verify(self.reader(headers=self.hit | {"set-cookie": "unexpected"}))
        with self.assertRaisesRegex(ValueError, "Expected bypass"):
            verify(self.reader(bypass="HIT"))
