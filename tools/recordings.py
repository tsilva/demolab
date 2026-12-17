"""Lossless recording inputs and the immutable files used for playback."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from http.client import HTTPException
import json
from pathlib import Path
import re
import time
from urllib.request import urlopen

CDN = "https://assets-demolab.tsilva.eu"
MAX_PART = 16 * 1024 * 1024
INDEX = Path(__file__).resolve().parents[1] / "recordings.json"


def address(name, digest):
    key = f"site-assets/{digest}/{name}"
    return key, f"{CDN}/{key}?v={digest}"


def originals():
    return json.loads(INDEX.read_bytes())


def part_name(slug, index):
    return f"hero/{slug}.original.{index}.mp4"


def playlist(slug, source, local=False):
    """The first range is the fMP4 initialization section. Times are microseconds."""
    parts = source["parts"]
    seconds = (max(t for _, t, _ in parts) + 999999) // 1000000
    lines = ["#EXTM3U", "#EXT-X-VERSION:7", f"#EXT-X-TARGETDURATION:{seconds}",
             "#EXT-X-PLAYLIST-TYPE:VOD", "#EXT-X-INDEPENDENT-SEGMENTS"]
    for i, (size, duration, digest) in enumerate(parts):
        if not (type(size) is int and 0 < size <= MAX_PART and type(duration) is int
                and (duration == 0 if i == 0 else duration > 0) and re.fullmatch("[0-9a-f]{64}", digest)):
            raise ValueError(f"Invalid recording part {slug}/{i}")
        name = part_name(slug, i)
        url = "/" + name if local else address(name, digest)[1]
        if i == 0:
            lines.append(f'#EXT-X-MAP:URI="{url}"')
        else:
            lines.extend([f"#EXTINF:{duration / 1e6:.6f},", url])
    return ("\n".join(lines + ["#EXT-X-ENDLIST", ""])).encode()


def metadata(run, source):
    slug = run["id"]
    if not (re.fullmatch("[a-z0-9-]+", slug) and re.fullmatch("recordings-[a-z0-9-]+", source["release"])
            and re.fullmatch("[0-9a-f]{64}", source["sha256"]) and re.fullmatch("[0-9a-f]{6}", source["avc"])
            and source["resolution"] == run["resolution"]
            and abs(sum(t for _, t, _ in source["parts"]) / 1e6 - run["duration"]) < 0.15):
        raise ValueError("Invalid original recording for " + slug)
    digest = sha256(playlist(slug, source)).hexdigest()
    codecs = "avc1." + source["avc"] + ("" if run["audio"] == "Silent" else ",mp4a.40.2")
    return dict(playlist=f"streams/{slug}.{digest}.m3u8", codecs=codecs, sha256=source["sha256"])


def split(stream, root, slug, source, local=False):
    """Stream just one bounded part at a time. Never transcode or trust a release filename."""
    full = sha256()
    for i, (size, _, digest) in enumerate(source["parts"]):
        data = stream.read(size)
        if len(data) != size or sha256(data).hexdigest() != digest:
            raise ValueError(f"Original recording checksum mismatch for {slug}/{i}")
        full.update(data)
        name = part_name(slug, i)
        path = root / (name if local else address(name, digest)[0])
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
    if stream.read(1) or full.hexdigest() != source["sha256"]:
        raise ValueError("Original recording length or checksum mismatch for " + slug)


def materialize(root, items, directory=None):
    """Read public release assets without credentials or a local cache."""
    def load(slug):
        source = items[slug]
        if directory is not None:
            with (directory / (slug + ".mp4")).open("rb") as stream:
                split(stream, root, slug, source, local=True)
            return
        url = f'https://github.com/tsilva/demolab/releases/download/{source["release"]}/{slug}.mp4'
        for attempt in range(3):
            try:
                with urlopen(url, timeout=60) as stream:
                    split(stream, root, slug, source)
                return
            except (OSError, HTTPException):
                if attempt == 2:
                    raise
                time.sleep(2 ** attempt)

    with ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(load, items))
