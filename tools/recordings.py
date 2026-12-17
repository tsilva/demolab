"""Immutable public MP4s imported by the DemoLab publisher."""
from hashlib import file_digest
import json
from pathlib import Path
import re
import shutil
from struct import unpack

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
    asset = source.get("asset", slug)
    tag = source["release"]
    size = source["size"]
    if not (re.fullmatch("[a-z0-9-]+", slug) and asset in (slug, slug + "-faststart")
            and re.fullmatch(r"recordings-\d{4}-\d{2}-\d{2}", tag)
            and re.fullmatch("[0-9a-f]{64}", source["sha256"])
            and source["resolution"] == run["resolution"]
            and type(size) is int and 0 < size <= MAX_RECORDING):
        raise ValueError("Invalid original recording for " + slug)
    return dict(path=f"hero/{asset}.{tag}.mp4", size=size, sha256=source["sha256"])


def check_faststart(stream, size):
    """Check the top-level boxes of the non-fragmented MP4s we generate."""
    indexed = False
    media = False
    while stream.tell() + 8 <= size:
        offset = stream.tell()
        length, kind = unpack(">I4s", stream.read(8))
        if length < 8 or offset + length > size or kind == b"moof":
            raise ValueError("Invalid or fragmented fast-start MP4")
        if kind == b"moov":
            indexed = True
        if kind == b"mdat":
            if not indexed:
                raise ValueError("MP4 index must precede media data")
            media = True
        stream.seek(offset + length)
    if not media or stream.tell() != size:
        raise ValueError("Incomplete fast-start MP4")
    stream.seek(0)


def preview(directory, root, run):
    original = run["original"]
    asset = Path(original["path"]).name.split(".", 1)[0]
    source = directory / (asset + ".mp4")
    if not source.exists():
        return
    with source.open("rb") as stream:
        size = source.stat().st_size
        if asset == run["id"] + "-faststart":
            check_faststart(stream, size)
        if size != original["size"] or file_digest(stream, "sha256").hexdigest() != original["sha256"]:
            raise ValueError("Changed original recording for " + run["id"])
    shutil.copyfile(source, root / original["path"])
    original["local"] = True
