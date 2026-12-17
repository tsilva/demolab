"""Remux one capture for the public archive and print its recordings.json entry."""
import argparse
from hashlib import file_digest
import json
from pathlib import Path
import re
import subprocess
import tempfile

import recordings


def stream_hashes(path):
    return subprocess.check_output(["ffmpeg", "-nostdin", "-v", "error", "-i", path,
                                    "-map", "0", "-c", "copy", "-f", "streamhash", "-"])


def prepare(run, capture, release, directory):
    slug = run["id"]
    directory.mkdir(exist_ok=True, parents=True)
    target = directory / (slug + "-faststart.mp4")
    with tempfile.TemporaryDirectory(dir=directory) as tmp:
        video = Path(tmp) / target.name
        subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-i", capture,
                        "-map", "0:v:0", "-map", "0:a:0?", "-c", "copy",
                        "-map_metadata", "-1", "-map_chapters", "-1", "-movflags", "+faststart", video], check=True)
        if stream_hashes(capture) != stream_hashes(video):
            raise ValueError("Capture streams changed")
        tracks = json.loads(subprocess.check_output(
            ["ffprobe", "-v", "error", "-show_streams", "-of", "json", video]))["streams"]
        if (tracks[0]["codec_name"] != "h264" or len(tracks) != (1 if run["audio"] == "Silent" else 2)
                or len(tracks) == 2 and (tracks[1]["codec_name"], tracks[1]["profile"]) != ("aac", "LC")):
            raise ValueError("Expected H.264 and optional AAC-LC")
        if abs(float(tracks[0]["duration"]) - run["duration"]) > 0.15:
            raise ValueError("Recording duration differs from catalog")
        resolution = f'{tracks[0]["width"]}×{tracks[0]["height"]}'
        with video.open("rb") as stream:
            recordings.check_faststart(stream, video.stat().st_size)
            source = dict(release=release, asset=target.stem, resolution=resolution,
                          sha256=file_digest(stream, "sha256").hexdigest(), size=video.stat().st_size)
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
