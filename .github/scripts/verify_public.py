"""Verify every gallery object over public HTTPS after authenticated storage succeeds."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
import http.client
import json
import os
import re
import threading
import time
from typing import NamedTuple

HOST = "assets-demolab.tsilva.eu"
SITE = "https://demolab.tsilva.eu"
CDN = "https://" + HOST
AGENT = "DemoLab-Release-Verification/1.0 (+https://github.com/tsilva/demolab)"
MAX_FILE = 16 * 1024 * 1024
MAX_RECORDING = 512_000_000
_client = threading.local()


def require(ok, message):
    if not ok:
        raise ValueError(message)


class Evidence(NamedTuple):
    size: int
    digest: str
    prefix: bytes


def measure(stream, limit):
    """Bound memory even with several simultaneous 4K downloads."""
    digest = sha256()
    size = 0
    prefix = b""
    while chunk := stream.read(min(limit + 1 - size, 256 * 1024)):
        size += len(chunk)
        require(size <= limit, "Oversized recording")
        digest.update(chunk)
        if len(prefix) < 64:
            prefix += chunk[:64-len(prefix)]
    return Evidence(size, digest.hexdigest(), prefix)


def fetch(path, limit, ranged=False):
    headers = {"User-Agent": AGENT, "Origin": SITE}
    if ranged:
        headers["Range"] = "bytes=0-63"
    for attempt in range(3):
        connection = getattr(_client, "conn", None)
        if connection is None:
            connection = _client.conn = http.client.HTTPSConnection(HOST, timeout=45)
        try:
            connection.request("GET", "/" + path, headers=headers)
            reply = connection.getresponse()
            body = measure(reply, limit) if limit > MAX_FILE else reply.read(limit + 1)
            if reply.status not in (408, 429, 500, 502, 503, 504) or attempt == 2:
                return reply.status, reply.headers, body
        except (http.client.HTTPException, OSError):
            if attempt == 2:
                raise
        connection.close()
        _client.conn = None
        time.sleep(0.5 * (attempt + 1))


def check(file, read=fetch):
    path, digest, size = file["key"], file["sha256"], file["size"]
    require(re.fullmatch(r"[a-f0-9]{64}", digest) and path.startswith("site-assets/"+digest+"/")
            and re.fullmatch(r"[a-z0-9][a-z0-9._/-]*", path)
            and all(part not in ("", ".", "..") for part in path.split("/")), "Unexpected asset path")
    address = path + "?v=" + digest
    original = file["contentType"] == "video/mp4" and re.fullmatch(
        r"hero/[a-z0-9-]+\.recordings-\d{4}-\d{2}-\d{2}\.mp4", path.split("/", 2)[2])
    require(file["url"] == CDN + "/" + address and type(size) is int and
            0 < size <= (MAX_RECORDING if original else MAX_FILE), "Invalid release asset")
    code, h, body = read(address, size)
    require(code == 200 and not h.get("cf-mitigated") and not h.get("set-cookie"),
            f"Public verification HTTP {code} for {path}")
    require(h.get("access-control-allow-origin") == SITE and
            h.get("content-type", "").split(";")[0] == file["contentType"], "Invalid CORS or type for "+path)
    control = [v.strip().lower() for v in h.get("cache-control", "").split(",")]
    require(sorted(control) == ["immutable", "max-age=31536000", "public"], "Invalid cache policy for "+path)
    info = body if isinstance(body, Evidence) else Evidence(len(body), sha256(body).hexdigest(), body[:64])
    require(info.size == size and info.digest == digest, "Changed bytes for "+path)
    if path.split("/")[2] in ("downloads", "sources"):
        require(h.get("content-disposition") == 'attachment; filename="'+path.split("/")[-1]+'"',
                "Invalid download disposition for "+path)
    if file["contentType"] == "video/mp4":
        code, h, chunk = read(address, 64, True)
        require(code == 206 and h.get("content-range") == f"bytes 0-63/{size}"
                and h.get("access-control-allow-origin") == SITE and not h.get("cf-mitigated")
                and chunk == info.prefix, "Invalid media range for "+path)


def verify(receipt, digest, read=fetch):
    require(re.fullmatch(r"[a-f0-9]{64}", digest) and receipt["mode"] == "storage"
            and receipt["manifestSha256"] == digest and receipt["publicChecks"] == 0
            and receipt["challenged"] == 0, "Invalid storage evidence")
    path = f"site-assets/{digest}/publication.json?v={digest}"
    code, h, raw = read(path, 1024 * 1024)
    require(code == 200 and not h.get("cf-mitigated") and not h.get("set-cookie")
            and h.get("access-control-allow-origin") == SITE
            and h.get("content-type", "").split(";")[0] == "application/json"
            and len(raw) <= 1024 * 1024 and sha256(raw).hexdigest() == digest,
            f"Invalid public manifest, HTTP {code}")
    files = json.loads(raw)["objects"]
    require(5 <= len(files) <= 1024 and len(files) == len({f["key"] for f in files})
            == receipt["assets"] == receipt["uploaded"] + receipt["reused"], "Incomplete inventory")
    mask = receipt.get("mask", "1" * len(files))
    writes = receipt.get("writes", "0" * len(files))
    require(re.fullmatch(r"[01]+", mask) and re.fullmatch(r"[01]+", writes)
            and len(mask) == len(files) == len(writes)
            and ("mask" not in receipt or writes.count("1") == receipt["uploaded"])
            and all(a == "1" or b == "0" for a, b in zip(mask, writes)), "Invalid verification scope")
    selected = [item for item, bit in zip(files, mask) if bit == "1"]
    started = time.monotonic()
    with ThreadPoolExecutor(max_workers=8) as pool:
        list(pool.map(lambda item: check(item, read), selected))
    return dict(receipt, mode="full", publicChecks=len(files), fetched=len(selected), carried=len(files)-len(selected), publicMs=int(1000*(time.monotonic()-started)))


if __name__ == "__main__":
    result = verify(json.loads(os.environ["STORED"]), os.environ["DIGEST"])
    print("Public verification", result["fetched"], "fetched,", result["carried"], "carried in", result["publicMs"], "ms")
    with open(os.environ["GITHUB_OUTPUT"], "a") as out:
        print("receipt="+json.dumps(result, separators=(",", ":")), file=out)
