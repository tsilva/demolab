"""Use the real gallery from the CI build, with a disposable deployment tree."""
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import re
import shutil
import tempfile
import unittest

from tools import recordings
from tools.package_gallery import package, CDN, IMMUTABLE


class GalleryRelease(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)

    def build(self, label, mutate=None, *, monitoring=b""):
        output = self.root / label / "output"
        static = output / "static"
        shutil.copytree("dist", static)
        if mutate:
            mutate(static)
        before = {str(f.relative_to(static)): sha256(f.read_bytes()).hexdigest()
                  for f in static.rglob("*") if f.is_file() and not f.is_symlink()}
        (output / "config.json").write_text('{"version":3,"routes":[{"handle":"filesystem"}]}')
        directory = output.parent / "public"
        digest = package(output, directory, f"gha-{label}-1", monitoring=monitoring)
        raw = (directory / "publication.json").read_bytes()
        self.assertEqual(sha256(raw).hexdigest(), digest)
        records = json.loads(raw)["objects"]
        routes = json.loads((output / "config.json").read_bytes())["routes"]
        self.assertEqual(routes.pop(), {"handle": "filesystem"})
        details = routes.pop()
        self.assertIs(details["continue"], True)
        self.assertEqual(details["headers"], {
            "Link": f"<{CDN}>; rel=preconnect",
            "Cloudflare-CDN-Cache-Control": "public, max-age=86400",
            "Cache-Control": "public, max-age=0, must-revalidate",
        })
        paths = sorted(row["path"] for row in json.loads((static / "catalog.json").read_bytes()))
        for path in paths:
            self.assertRegex(path, details["src"])
        for path in ("/", "/catalog.json", "/api/test", "/unknown/demo", "/downloads/test.zip",
                     paths[0] + ".html", paths[0] + "/", "/prefix" + paths[0]):
            self.assertNotRegex(path, details["src"])
        originals = recordings.originals()
        self.assertEqual(len(routes), len(records))
        by_path = {}
        masters = {f'hero/{s.get("asset", slug)}.{s["release"]}.mp4':s for slug,s in originals.items()}
        for record in records:
            key = record["key"]
            name = key.split("/", 2)[2]
            if name in masters:
                source = masters.pop(name)
                checksum = source["sha256"]
                self.assertEqual(record["size"], source["size"])
                self.assertEqual(record["contentType"], "video/mp4")
                self.assertFalse((directory / key).exists())
                self.assertNotIn(name, before)
            else:
                data = (directory / key).read_bytes()
                checksum = sha256(data).hexdigest()
                self.assertEqual(record["size"], len(data))
                if name == "app.js":
                    self.assertTrue(data.startswith(monitoring))
                    self.assertEqual(sha256(data[len(monitoring):]).hexdigest(), before[name])
                elif name != "catalog.js":
                    self.assertEqual(checksum, before[name])
            if name.endswith(".full.mp4"):
                self.assertEqual(record["contentType"], "video/mp4")
            self.assertNotIn(name, by_path)
            self.assertEqual(key, f"site-assets/{checksum}/{name}")
            self.assertEqual(record["sha256"], checksum)
            self.assertEqual(record["cacheControl"], IMMUTABLE)
            self.assertEqual(record["url"], f"{CDN}/{key}?v={checksum}")
            redirects = [r for r in routes if re.fullmatch(r["src"], "/" + name)]
            self.assertEqual(len(redirects), 1)
            self.assertEqual(redirects[0]["status"], 307)
            self.assertEqual(redirects[0]["headers"], {"Location": record["url"], "Cache-Control":"no-store"})
            self.assertFalse((static / name).exists())
            by_path[name] = record["url"]
        self.assertFalse(masters)
        self.assertIn(f'<meta name="demo-paths" content="{" ".join(paths)}">',
                      (static / "index.html").read_text())
        index_file = directory / by_path["catalog.js"].split(CDN+"/")[1].split("?")[0]
        index = json.loads(index_file.read_text().splitlines()[0].removeprefix("const releaseAssets = ")[:-1])
        self.assertEqual(index, {k:v for k,v in by_path.items() if "/" in k})
        for run in json.loads((static / "catalog.json").read_bytes()):
            original = run["original"]
            self.assertEqual(index[original["path"]], recordings.address(original["path"], original["sha256"])[1])
            name, checksum = run["recording"], run["recordingSha256"]
            self.assertEqual(index[name], f"{CDN}/site-assets/{checksum}/{name}?v={checksum}")
        for original in Path("dist").rglob("*.html"):
            html = (static / original.relative_to("dist")).read_text()
            self.assertIn(f'data-dpl-id="gha-{label}-1"', html)
            self.assertIn(f'{CDN}/site-assets/{digest}/publication.json?v={digest}', html)
            for name in ("style.css", "catalog.js", "app.js", "hero.js", "mark.svg"):
                self.assertIn('"' + by_path[name] + '"', html)
        return digest, by_path

    def test_monitoring_is_part_of_the_application_digest(self):
        _, plain = self.build("501")
        _, enabled = self.build("502", monitoring=b"/* browser SDK */\n")
        self.assertNotEqual(plain.pop("app.js"), enabled.pop("app.js"))
        self.assertEqual(plain, enabled)

    def test_homepage_only_caches_the_variant_covered_by_the_url_purge(self):
        rules = json.loads(Path("vercel.json").read_text())["headers"]
        origin = [{"type": "header", "key": "origin"}]
        for present in (False, True):
            headers = {}
            for rule in rules:
                if rule["source"] != "/":
                    continue
                if "has" in rule or "missing" in rule:
                    self.assertEqual(rule.get("has", rule.get("missing")), origin)
                    if ("has" in rule) != present:
                        continue
                for header in rule["headers"]:
                    self.assertNotIn(header["key"], headers)
                    headers[header["key"]] = header["value"]
            self.assertEqual(headers.pop("Link"), f"<{CDN}>; rel=preconnect")
            self.assertEqual(headers.pop("Cache-Control"), "public, max-age=0, must-revalidate")
            self.assertEqual(headers, {"CDN-Cache-Control": "no-store"} if present else
                             {"Cloudflare-CDN-Cache-Control": "public, max-age=86400"})

    def test_release_identity_changes_without_reuploading_unchanged_files(self):
        self.assertEqual(self.build("1"), self.build("2"))

    def test_same_path_changed_bytes_update_only_still_and_catalog(self):
        _, old = self.build("3")
        name = "stills/syzygy-0.jpg"
        _, new = self.build("4", lambda root: (root / name).write_bytes(b"fixture"))
        self.assertEqual({key for key in old if old[key] != new[key]}, {name, "catalog.js"})

    def test_changed_packaged_download_fails_before_deployment(self):
        with self.assertRaisesRegex(ValueError, "Changed download"):
            self.build("5", lambda root: (root / "downloads/syzygy-game-boy.gb").write_bytes(b"bad"))

    def test_recording_is_required_and_checked_before_deployment(self):
        name = "hero/syzygy-game-boy.full.mp4"
        with self.assertRaisesRegex(ValueError, "Missing or changed recording"):
            self.build("8", lambda root: (root / name).write_bytes(b"bad"))
        with self.assertRaisesRegex(ValueError, "Missing or changed recording"):
            self.build("9", lambda root: (root / name).unlink())

    def test_missing_or_unexpected_files_cannot_be_published(self):
        with self.assertRaisesRegex(ValueError, "gallery pages"):
            self.build("10", lambda root: (root / "syzygy/game-boy.html").rename(root / "stray.html"))
        with self.assertRaisesRegex(ValueError, "Missing "):
            self.build("6", lambda root: (root / "stills/syzygy-0.jpg").unlink())
        with self.assertRaisesRegex(ValueError, "Unexpected public symlink"):
            self.build("7", lambda root: (root / "stills/wrong.jpg").symlink_to("../catalog.js"))

    def test_changed_original_fails_before_deployment(self):
        def tamper(root):
            path = root / "catalog.json"
            catalog = json.loads(path.read_bytes())
            catalog[0]["original"]["size"] += 1
            path.write_text(json.dumps(catalog))
        with self.assertRaisesRegex(ValueError, "Changed original recording"):
            self.build("10", tamper)

    def test_invalid_archive_inputs(self):
        run = json.loads(Path("dist/catalog.json").read_bytes())[0]
        source = recordings.originals()[run["id"]]
        for patch in [dict(size=0), dict(size=512_000_001), dict(release="../unknown"),
                      dict(sha256="invalid"), dict(resolution="1×1"), dict(asset="../other"), dict(asset="wrong")]:
            with self.assertRaisesRegex(ValueError, "Invalid original"):
                recordings.metadata(run, source | patch)
        (self.root / (run["id"] + ".mp4")).write_bytes(b"bad")
        with self.assertRaisesRegex(ValueError, "Changed original"):
            recordings.preview(self.root, self.root, run)

    def test_preview_selects_release_asset_without_replacing_old_mp4(self):
        slug = "demo"
        data = b"\0\0\0\x08moov\0\0\0\x0bmdatnew"
        source = dict(asset="demo-faststart", release="recordings-2026-12-17", resolution="3840×2160",
                      size=len(data), sha256=sha256(data).hexdigest())
        run = dict(id=slug, resolution=source["resolution"])
        run["original"] = recordings.metadata(run, source)
        (self.root / "demo.mp4").write_bytes(b"old")
        (self.root / "demo-faststart.mp4").write_bytes(data)
        (self.root / "hero").mkdir()
        recordings.preview(self.root, self.root, run)
        self.assertTrue(run["original"]["local"])
        self.assertEqual((self.root / "hero/demo-faststart.recordings-2026-12-17.mp4").read_bytes(), data)
        self.assertEqual((self.root / "demo.mp4").read_bytes(), b"old")

    def test_faststart_rejects_late_indexes_and_fragmented_or_truncated_media(self):
        index, media, fragment = (b"\0\0\0\x08"+kind for kind in (b"moov", b"mdat", b"moof"))
        for data in (media + index, index + fragment + media, index + media[:-1],
                     index + b"\0\0\0\x00mdat", index):
            with self.assertRaises(ValueError):
                recordings.check_faststart(BytesIO(data), len(data))
