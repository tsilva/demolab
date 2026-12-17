"""Remux one capture for the public archive and print its recordings.json entry."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import subprocess
import tempfile

import recordings


def stream_hashes(path):
    return subprocess.check_output(["ffmpeg", "-nostdin", "-v", "error", "-i", path,
                                    "-map", "0", "-c", "copy", "-f", "streamhash", "-"])


def ranges(text):
    size = int(re.search(r'BYTERANGE="(\d+)@0"', text)[1])
    offset = size
    parts = [[size, 0]]
    for seconds, length, start in re.findall(r'#EXTINF:([\d.]+),\s+#EXT-X-BYTERANGE:(\d+)@(\d+)', text):
        size = int(length)
        if int(start) != offset or size > recordings.MAX_PART:
            raise ValueError("Non-contiguous or oversized fragment. Check the capture keyframe interval.")
        offset += size
        duration = round(float(seconds) * 1_000_000)
        # Group whole fragments without moving a keyframe or changing timestamps.
        if (len(parts) > 1 and parts[-1][0] + size <= recordings.MAX_PART
                and parts[-1][1] + duration <= 8_000_000):
            parts[-1][0] += size
            parts[-1][1] += duration
        else:
            parts.append([size, duration])
    return parts


def prepare(run, capture, release, directory):
    slug = run["id"]
    directory.mkdir(exist_ok=True, parents=True)
    target = directory / (slug + ".mp4")
    with tempfile.TemporaryDirectory(dir=directory) as tmp:
        video = Path(tmp) / target.name
        index = video.with_suffix(".m3u8")
        subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-i", capture,
                        "-map", "0:v:0", "-map", "0:a:0?", "-c", "copy",
                        "-map_metadata", "-1", "-map_chapters", "-1", "-hls_time", "2",
                        "-hls_playlist_type", "vod", "-hls_segment_type", "fmp4",
                        "-hls_flags", "single_file+independent_segments",
                        "-hls_segment_filename", video, index], check=True)
        if stream_hashes(capture) != stream_hashes(video):
            raise ValueError("Capture streams changed")
        tracks = json.loads(subprocess.check_output(
            ["ffprobe", "-v", "error", "-show_streams", "-of", "json", video]))["streams"]
        if (tracks[0]["codec_name"] != "h264" or len(tracks) != (1 if run["audio"] == "Silent" else 2)
                or len(tracks) == 2 and (tracks[1]["codec_name"], tracks[1]["profile"]) != ("aac", "LC")):
            raise ValueError("Expected H.264 and optional AAC-LC")
        parts = ranges(index.read_text())
        full = sha256()
        with video.open("rb") as stream:
            for part in parts:
                data = stream.read(part[0])
                if len(data) != part[0]:
                    raise ValueError("Incomplete recording")
                if part[1] == 0:
                    start = data.index(b"avcC") + 5
                    codec = data[start:start+3].hex()
                full.update(data)
                part.append(sha256(data).hexdigest())
            if stream.read(1):
                raise ValueError("Unindexed recording data")
        resolution = f'{tracks[0]["width"]}×{tracks[0]["height"]}'
        source = dict(release=release, resolution=resolution, sha256=full.hexdigest(), avc=codec, parts=parts)
        recordings.metadata(run, source)
        target.hardlink_to(video)  # Fail if the destination already exists.
        return {slug: source}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("slug")
    parser.add_argument("capture", type=Path)
    parser.add_argument("release")
    parser.add_argument("directory", type=Path)
    args = parser.parse_args()
    if not re.fullmatch("[a-z0-9-]+", args.slug):
        parser.error("Expected a lowercase catalog slug")
    slug = args.slug
    run = json.loads((recordings.INDEX.parent / "data" / (slug + ".json")).read_bytes())
    if run["id"] != slug:
        parser.error("Catalog ID does not match slug")
    print(json.dumps(prepare(run, args.capture, args.release, args.directory), ensure_ascii=False))
