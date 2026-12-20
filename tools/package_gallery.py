"""Prepare the built gallery for immutable publication. Record master checksums without downloading videos."""
import argparse
from hashlib import sha256
import json
import os
import subprocess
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


def browser_monitoring():
    """Both publishing jobs run this step against the same approved commit."""
    root = Path(__file__).resolve().parents[1]
    require(re.fullmatch(r"[a-f0-9]{40}", os.environ.get("GITHUB_SHA", "")), "Missing commit")
    # The independent gallery job starts from a clean checkout without node_modules.
    env = {key: os.environ[key] for key in ("HOME", "PATH", "GITHUB_SHA")}
    subprocess.run(["npm", "ci", "--ignore-scripts", "--min-release-age=1", "--no-audit",
                    "--no-fund", "--include=dev"], cwd=root, env=env, check=True,
                   stdout=subprocess.DEVNULL)
    script = subprocess.check_output(["node", "tools/monitoring.mjs"], cwd=root, env=env)
    require(env["GITHUB_SHA"].encode() in script, "Missing monitoring release")
    return script + b"\n"


def package(output, assets, release, *, monitoring=b""):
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
        require(0 < len(data) <= recordings.MAX_ASSET, "Invalid size for " + name)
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
        name = original["path"]
        require(item.get("original") == original and name not in urls, "Changed original recording " + slug)
        # The authenticated Worker imports missing masters from the public archive.
        key, url = address(name, original["sha256"])
        objects.append(dict(key=key, url=url, sha256=original["sha256"], size=original["size"],
                            contentType="video/mp4", cacheControl=IMMUTABLE))
        urls[name] = url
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
        if name == "app.js":
            data = monitoring + data
        add(name, (index if name == "catalog.js" else b"") + data)
    manifest = (encode({"objects": objects}) + "\n").encode()
    require(len(objects) <= 1024 and len(manifest) <= 1024 * 1024, "Publication manifest too large")
    digest = sha256(manifest).hexdigest()
    _, manifest_url = address("publication.json", digest)
    (assets / "publication.json").write_bytes(manifest)

    pages = sorted(root.rglob("*.html"))
    paths = sorted(item["path"] for item in records)
    require(len(set(paths)) == len(records) and
            all(re.fullmatch(r"/[a-z0-9-]+(?:/[a-z0-9-]+){1,2}", path) for path in paths) and
            set(pages) == {root / "index.html", *(root / (path[1:] + ".html") for path in paths)},
            "Missing or unexpected gallery pages")
    for page in pages:
        html = page.read_text()
        require(html.count('<html lang="en">') == html.count("<head>") == 1, "Unexpected page structure")
        html = html.replace('<html lang="en">', f'<html data-dpl-id="{release}" lang="en">')
        html = html.replace("<head>", f'<head>\n  <meta name="release-manifest" content="{manifest_url}">')
        if page == root / "index.html":
            # The release check compares this inventory with the public catalog.
            html = html.replace("<head>", f'<head>\n  <meta name="demo-paths" content="{" ".join(paths)}">')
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
    # Opt in only generated canonical pages. Browsers must revalidate after a purge.
    details = {
        "src": "^(" + "|".join(paths) + ")$",
        "headers": {"Link": f"<{CDN}>; rel=preconnect",
                    "Cloudflare-CDN-Cache-Control": "public, max-age=86400",
                    "Cache-Control": "public, max-age=0, must-revalidate"},
        "continue": True,
    }
    config["routes"] = aliases + [details] + config["routes"]
    config_path.write_text(encode(config))
    for folder in DIRECTORIES:
        shutil.rmtree(root / folder)
    for name in ENTRY:
        (root / name).unlink()
    (root / ".demolab-build").unlink(missing_ok=True)
    return digest


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    parser.add_argument("assets", type=Path)
    parser.add_argument("release")
    args = parser.parse_args()
    sdk = browser_monitoring() if os.environ.get("GITHUB_ACTIONS") == "true" else b""
    print(package(args.output, args.assets, args.release, monitoring=sdk))
