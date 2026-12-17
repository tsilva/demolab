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
from tools.package_gallery import plan, CDN, IMMUTABLE


class GalleryRelease(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)

    def build(self, label, mutate=None):
        output = self.root / label / "output"
        static = output / "static"
        shutil.copytree("dist", static)
        if mutate:
            mutate(static)
        before = {str(f.relative_to(static)): sha256(f.read_bytes()).hexdigest()
                  for f in static.rglob("*") if f.is_file() and not f.is_symlink()}
        (output / "config.json").write_text('{"version":3,"routes":[{"handle":"filesystem"}]}')
        directory = output.parent / "public"
        digest, originals = plan(output, directory, f"gha-{label}-1")
        raw = (directory / "publication.json").read_bytes()
        self.assertEqual(sha256(raw).hexdigest(), digest)
        records = json.loads(raw)["objects"]
        routes = json.loads((output / "config.json").read_bytes())["routes"]
        self.assertEqual(routes.pop(), {"handle": "filesystem"})
        segments = {r["key"]: r for r in records if ".original." in r["key"]}
        self.assertEqual(len(routes) + len(segments), len(records))
        for slug, source in originals.items():
            for i, (size, _, checksum) in enumerate(source["parts"]):
                name = recordings.part_name(slug, i)
                key, url = recordings.address(name, checksum)
                self.assertEqual(segments.pop(key), dict(key=key, url=url, sha256=checksum, size=size,
                                                       contentType="video/mp4", cacheControl=IMMUTABLE))
                self.assertFalse((static / name).exists())
        self.assertFalse(segments)
        by_path = {}
        for record in records:
            key = record["key"]
            if ".original." in key:
                continue
            data = (directory / key).read_bytes()
            checksum = sha256(data).hexdigest()
            name = key.split("/", 2)[2]
            if name.endswith(".full.mp4"):
                self.assertEqual(record["contentType"], "video/mp4")
            self.assertNotIn(name, by_path)
            self.assertEqual(key, f"site-assets/{checksum}/{name}")
            self.assertEqual(record["sha256"], checksum)
            self.assertEqual(record["size"], len(data))
            self.assertEqual(record["cacheControl"], IMMUTABLE)
            self.assertEqual(record["url"], f"{CDN}/{key}?v={checksum}")
            redirects = [r for r in routes if re.fullmatch(r["src"], "/" + name)]
            self.assertEqual(len(redirects), 1)
            self.assertEqual(redirects[0]["status"], 307)
            self.assertEqual(redirects[0]["headers"], {"Location": record["url"], "Cache-Control":"no-store"})
            self.assertFalse((static / name).exists())
            if name != "catalog.js":
                self.assertEqual(checksum, before[name])
            by_path[name] = record["url"]
        index_file = directory / by_path["catalog.js"].split(CDN+"/")[1].split("?")[0]
        index = json.loads(index_file.read_text().splitlines()[0].removeprefix("const releaseAssets = ")[:-1])
        self.assertEqual(index, {k:v for k,v in by_path.items() if "/" in k})
        for run in json.loads((static / "catalog.json").read_bytes()):
            name, checksum = run["recording"], run["recordingSha256"]
            self.assertEqual(index[name], f"{CDN}/site-assets/{checksum}/{name}?v={checksum}")
        for original in Path("dist").rglob("*.html"):
            html = (static / original.relative_to("dist")).read_text()
            self.assertIn(f'data-dpl-id="gha-{label}-1"', html)
            self.assertIn(f'{CDN}/site-assets/{digest}/publication.json?v={digest}', html)
            for name in ("style.css", "catalog.js", "app.js", "hero.js", "mark.svg"):
                self.assertIn('"' + by_path[name] + '"', html)
        return digest, by_path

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
        with self.assertRaisesRegex(ValueError, "Missing "):
            self.build("6", lambda root: (root / "stills/syzygy-0.jpg").unlink())
        with self.assertRaisesRegex(ValueError, "Unexpected public symlink"):
            self.build("7", lambda root: (root / "stills/wrong.jpg").symlink_to("../catalog.js"))

    def test_changed_playlist_fails_before_deployment(self):
        with self.assertRaisesRegex(ValueError, "Changed original playlist"):
            self.build("10", lambda root: next((root / "streams").glob("*.m3u8")).write_bytes(b"bad"))

    def test_lossless_parts_and_original_integrity(self):
        chunks = [b"init", b"picture", b"sound"]
        data = b"".join(chunks)
        source = dict(sha256=sha256(data).hexdigest(),
                      parts=[[len(chunk), i, sha256(chunk).hexdigest()] for i, chunk in enumerate(chunks)])
        recordings.split(BytesIO(data), self.root, "fixture", source)
        for i, chunk in enumerate(chunks):
            name = recordings.part_name("fixture", i)
            key, _ = recordings.address(name, sha256(chunk).hexdigest())
            self.assertEqual((self.root / key).read_bytes(), chunk)
        for damaged in (data[:-1], data + b"x", b"x" + data[1:]):
            with self.assertRaisesRegex(ValueError, "checksum mismatch"):
                recordings.split(BytesIO(damaged), self.root, "fixture", source)
        with self.assertRaisesRegex(ValueError, "checksum mismatch"):
            recordings.split(BytesIO(data), self.root, "fixture", dict(source, sha256="0" * 64))
        source["parts"][1][0] = recordings.MAX_PART + 1
        with self.assertRaisesRegex(ValueError, "Invalid recording part"):
            recordings.playlist("fixture", source)
