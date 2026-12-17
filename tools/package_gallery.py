"""Prepare the built gallery for immutable publication. Read public masters without credentials."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import shutil
if __package__:
    from . import recordings
else:
    import recordings

CDN = recordings.CDN
address = recordings.address
IMMUTABLE = "public, max-age=31536000, immutable"
TYPES = {
    ".jpeg": "image/jpeg", ".jpg": "image/jpeg", ".mp4": "video/mp4",
    ".svg": "image/svg+xml", ".zip": "application/zip", ".js": "text/javascript",
    ".css": "text/css", ".json": "application/json",
}
ENTRY = ("app.js", "hero.js", "catalog.js", "style.css", "mark.svg")
DIRECTORIES = ("downloads", "hero", "sources", "stills")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def encode(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False)


def plan(output, assets, release):
    """Work only on a disposable Vercel build output, never the source gallery."""
    require(re.fullmatch(r"gha-[1-9]\d*-[1-9]\d*", release), "Invalid release")
    root = output / "static"
    config_path = output / "config.json"
    require(not root.is_symlink() and not config_path.is_symlink(), "Unexpected symlink")
    config = json.loads(config_path.read_bytes())
    require(config.get("version") == 3 and isinstance(config.get("routes"), list), "Invalid routes")
    require(not assets.resolve().is_relative_to(output.resolve()), "Assets inside deployment")
    require(not any(p.is_symlink() for p in root.rglob("*")), "Unexpected public symlink")
    assets.mkdir()
    objects, urls = [], {}

    def add(name, data):
        require(re.fullmatch(r"[a-z0-9][a-z0-9._/-]*", name) and
                all(part not in ("", ".", "..") for part in name.split("/")), "Unsafe asset")
        require(0 < len(data) <= recordings.MAX_PART, "Invalid size for " + name)
        digest = sha256(data).hexdigest()
        key, url = address(name, digest)
        file = assets / key
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(data)
        mime = TYPES.get(Path(name).suffix)
        if name.startswith("downloads/"):
            mime = mime or "application/octet-stream"
        require(mime and name not in urls, "Unknown or duplicate asset " + name)
        objects.append(dict(key=key, url=url, sha256=digest, size=len(data),
                            contentType=mime, cacheControl=IMMUTABLE))
        urls[name] = url

    for folder in DIRECTORIES:
        for path in sorted((root / folder).iterdir()):
            require(path.is_file(), "Unexpected nested asset")
            add(folder + "/" + path.name, path.read_bytes())

    records = json.loads((root / "catalog.json").read_bytes())
    originals = recordings.originals()
    require(set(originals) == {item["id"] for item in records}, "Missing original recordings")
    for item in records:
        slug = item["id"]
        source = originals[slug]
        original = recordings.metadata(item, source)
        require(item.get("original") == original and
                (root / original["playlist"]).read_bytes() == recordings.playlist(slug, source),
                "Changed original playlist " + slug)
        # The immutable playlist already carries the segment addresses. Keep
        # these out of the homepage JS index and the legacy redirect table.
        for i, (size, _, checksum) in enumerate(source["parts"]):
            key, url = address(recordings.part_name(slug, i), checksum)
            objects.append(dict(key=key, url=url, sha256=checksum, size=size,
                                contentType="video/mp4", cacheControl=IMMUTABLE))
        required = [f"sources/{slug}.zip", *(f"stills/{slug}-{i}.jpg" for i in range(3))]
        required.extend(item.get("preview", {}).values())
        name = f"hero/{slug}.full.mp4"
        require(item.get("recording") == name and
                re.fullmatch(r"[a-f0-9]{64}", item.get("recordingSha256", "")) and
                urls.get(name) == address(name, item["recordingSha256"])[1],
                "Missing or changed recording " + name)
        if "download" in item:
            download = item["download"]
            name = f"downloads/{slug}." + download["extension"]
            require(urls[name].endswith("?v=" + download["sha256"]), "Changed download " + name)
        if item.get("tapeSha256"):
            require(urls[f"downloads/{slug}.tap"].endswith("?v=" + item["tapeSha256"]), "Changed tape")
        for name in required:
            require(name in urls, "Missing " + name)

    # Resolve dynamic URLs once per catalog. Different releases can load concurrently.
    index = ("const releaseAssets = " + encode(urls) + ";\n").encode()
    original = {}
    for name in ENTRY:
        data = (root / name).read_bytes()
        original[name] = sha256(data).hexdigest()[:16]
        add(name, (index if name == "catalog.js" else b"") + data)
    manifest = (encode({"objects": objects}) + "\n").encode()
    require(len(objects) <= 1024 and len(manifest) <= 1024 * 1024, "Publication manifest too large")
    digest = sha256(manifest).hexdigest()
    _, manifest_url = address("publication.json", digest)
    (assets / "publication.json").write_bytes(manifest)

    pages = sorted(root.rglob("*.html"))
    require((root / "index.html") in pages and len(pages) == len(records)+1, "Missing gallery pages")
    for page in pages:
        html = page.read_text()
        require(html.count('<html lang="en">') == html.count("<head>") == 1, "Unexpected page structure")
        html = html.replace('<html lang="en">', f'<html data-dpl-id="{release}" lang="en">')
        html = html.replace("<head>", f'<head>\n  <meta name="release-manifest" content="{manifest_url}">')
        for name in ENTRY:
            before = name if name == "mark.svg" else name + "?v=" + original[name]
            html, count = re.subn(r'(?<=\")/?' + re.escape(before) + r'(?=\")', urls[name], html)
            require(count == (2 if name == "mark.svg" else 1), "Missing or stale asset " + name)
        page.write_text(html)

    # Keep old gallery links, including alternate playable formats. A redirect is
    # mutable and must revalidate even though its destination is immutable.
    aliases = [{"src": "^/" + re.escape(name) + "$", "status": 307,
                "headers": {"Location": url, "Cache-Control": "no-store"}}
               for name, url in sorted(urls.items())]
    config["routes"] = aliases + config["routes"]
    config_path.write_text(encode(config))
    for folder in DIRECTORIES:
        shutil.rmtree(root / folder)
    for name in ENTRY:
        (root / name).unlink()
    (root / ".demolab-build").unlink(missing_ok=True)
    return digest, originals


def package(output, assets, release):
    digest, originals = plan(output, assets, release)
    # The pinned Vercel job only needs the manifest digest. The separate
    # gallery handoff builds and verifies the actual bytes for R2.
    if output != Path(".vercel/output"):
        recordings.materialize(assets, originals)
    return digest


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    parser.add_argument("assets", type=Path)
    parser.add_argument("release")
    args = parser.parse_args()
    print(package(args.output, args.assets, args.release))
