from hashlib import sha256
import unittest
from verify_public import CDN, SITE, check, verify


class PublicEvidence(unittest.TestCase):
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
