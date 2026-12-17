"""Immutable public MP4s imported by the DemoLab publisher."""
from hashlib import file_digest
import json
from pathlib import Path
import re
import shutil

CDN = "https://assets-demolab.tsilva.eu"
MAX_ASSET = 16 * 1024 * 1024
MAX_RECORDING = 512_000_000
INDEX = Path(__file__).resolve().parents[1] / "recordings.json"


def address(name, digest):
    key = f"site-assets/{digest}/{name}"
    return key, f"{CDN}/{key}?v={digest}"


def originals():
    return json.loads(INDEX.read_bytes())


def metadata(run, source):
    slug = run["id"]
    tag = source["release"]
    size = source["size"]
    if not (re.fullmatch("[a-z0-9-]+", slug) and re.fullmatch(r"recordings-\d{4}-\d{2}-\d{2}", tag)
            and re.fullmatch("[0-9a-f]{64}", source["sha256"])
            and source["resolution"] == run["resolution"]
            and type(size) is int and 0 < size <= MAX_RECORDING):
        raise ValueError("Invalid original recording for " + slug)
    return dict(path=f"hero/{slug}.{tag}.mp4", size=size, sha256=source["sha256"])


def preview(directory, root, run):
    original = run["original"]
    source = directory / (run["id"] + ".mp4")
    if not source.exists():
        return
    with source.open("rb") as stream:
        if source.stat().st_size != original["size"] or file_digest(stream, "sha256").hexdigest() != original["sha256"]:
            raise ValueError("Changed original recording for " + run["id"])
    shutil.copyfile(source, root / original["path"])
    original["local"] = True
