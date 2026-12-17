from hashlib import sha256
from io import BytesIO
import unittest
from verify_public import CDN, SITE, Evidence, check, measure, verify


class PublicEvidence(unittest.TestCase):
    def test_routine_requires_every_write_and_reads_only_changed_files(self):
        import json
        from unittest.mock import patch
        raw = json.dumps({"objects": [{"key": str(i)} for i in range(5)]}).encode()
        digest = sha256(raw).hexdigest()
        receipt = dict(manifestSha256=digest, assets=5, mode="storage", publicChecks=0,
                       challenged=0, uploaded=1, reused=4, writes="00100", mask="00101")
        def read(*_):
            return 200, {"access-control-allow-origin": SITE, "content-type": "application/json"}, raw
        with patch("verify_public.check") as checked:
            result = verify(receipt, digest, read)
            self.assertEqual((result["fetched"], result["carried"]), (2, 3))
            self.assertEqual({call.args[0]["key"] for call in checked.call_args_list}, {"2", "4"})
            for mask in ("00000", "1", "00101x"):
                with self.assertRaises(ValueError):
                    verify(receipt | {"mask": mask}, digest, read)

    def test_require_exact_bytes_and_disposition(self):
        data = b"fixture"
        digest = sha256(data).hexdigest()
        key = f"site-assets/{digest}/downloads/example.zip"
        file = dict(key=key, sha256=digest, size=len(data), url=f"{CDN}/{key}?v={digest}",
                    contentType="application/zip")
        headers = {"content-type": "application/zip", "access-control-allow-origin": SITE,
                   "cache-control": "public, max-age=31536000, immutable",
                   "content-disposition": 'attachment; filename="example.zip"'}
        check(file, lambda *_: (200, headers, data))
        for code, patch, body in [(403, {}, data), (200, {"cf-mitigated":"challenge"}, data),
                                  (200, {"cache-control":"private"}, data), (200, {}, b"changed"),
                                  (200, {"content-disposition":"inline"}, data),
                                  (200, {"access-control-allow-origin":"*"}, data)]:
            with self.assertRaises(ValueError):
                check(file, lambda *_: (code, headers | patch, body))

    def test_do_not_contact_cdn_without_matching_storage_evidence(self):
        digest = "a"*64
        with self.assertRaises(ValueError):
            verify(dict(mode="storage", manifestSha256="b"*64), digest, lambda *_: self.fail())

    def test_large_recordings_are_streamed_and_range_checked(self):
        data = b"abcd" * 100000
        digest = sha256(data).hexdigest()
        self.assertEqual(measure(BytesIO(data), len(data)), Evidence(len(data), digest, data[:64]))
        with self.assertRaisesRegex(ValueError, "Oversized"):
            measure(BytesIO(data), len(data)-1)
        size = 465728265
        key = f"site-assets/{digest}/hero/demo.recordings-2026-12-17.mp4"
        item = dict(key=key, sha256=digest, size=size, url=f"{CDN}/{key}?v={digest}", contentType="video/mp4")
        headers = {"content-type": "video/mp4", "access-control-allow-origin": SITE,
                   "cache-control": "public, max-age=31536000, immutable"}
        def response(path, limit, ranged=False):
            if ranged:
                return 206, headers | {"content-range": f"bytes 0-63/{size}"}, data[:64]
            return 200, headers, Evidence(size, digest, data[:64])
        check(item, response)
        for patch in (dict(size=512000001), dict(contentType="application/zip"),
                      dict(key=key.replace("recordings", "preview"),url=item["url"].replace("recordings", "preview"))):
            with self.assertRaisesRegex(ValueError, "Invalid release asset"):
                check(item | patch, lambda *_: self.fail())
        with self.assertRaisesRegex(ValueError, "Changed bytes"):
            check(item, lambda *_: (200, headers, Evidence(size, "0"*64, data[:64])))
