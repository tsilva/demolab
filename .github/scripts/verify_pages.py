"""Check the promoted demo HTML from the public edge, without deployment credentials."""
import http.client
import json
import re
import sys
import time

HOST = "demolab.tsilva.eu"
SITE = "https://" + HOST
AGENT = "DemoLab-Release-Verification/1.0 (+https://github.com/tsilva/demolab)"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def verify(read, run=None):
    _, home = read("/")
    release = re.search(r'<html data-dpl-id="(gha-[1-9]\d*-[1-9]\d*)"', home)[1]
    require(not run or release.split("-")[1] == run, "Unexpected homepage deployment")
    manifest = re.search(r'<meta name="release-manifest" content="[^"]+">', home)[0]
    paths = re.search(r'<meta name="demo-paths" content="([^"]+)">', home)[1].split()
    _, catalog = read("/catalog.json")
    require(paths and paths == sorted(row["path"] for row in json.loads(catalog))
            and len(paths) == len(set(paths)), "Published demo paths differ from the catalog")
    for path in paths:
        require(re.fullmatch(r"/[a-z0-9-]+(?:/[a-z0-9-]+){1,2}", path), "Invalid demo URL")
        for attempt in range(4):
            if attempt:
                time.sleep(0.25 * attempt)
            headers, page = read(path)
            require(f'<html data-dpl-id="{release}"' in page and manifest in page
                    and f'<link rel="canonical" href="{SITE}{path}">' in page,
                    "Wrong release, manifest or canonical URL for " + path)
            require(headers.get("cache-control") == "public, max-age=0, must-revalidate"
                    and "set-cookie" not in headers, "Unsafe browser policy for " + path)
            require("x-demolab-cache" not in headers, "Unexpected page Worker at " + path)
            if headers.get("cf-cache-status") == "HIT":
                print(release, path, "HIT", headers.get("cf-ray"))
                break
        else:
            raise ValueError("No warm demo page at " + path)
    for extra in ({"Origin": SITE}, {"oRiGiN": "null"}, {"Cookie": "cache_probe=1"},
                  {"Range": "bytes=0-63"}, {"Purpose": "prefetch"}, {}):
        headers, _ = read(paths[0] if extra else paths[0] + "?cache_probe=1", extra)
        require("x-demolab-cache" not in headers and headers.get("cf-cache-status") in ("DYNAMIC", "BYPASS"),
                "Expected bypass for " + next(iter(extra), "query string"))
    print(f"Verified {len(paths)} cached demo pages for {release}")


if __name__ == "__main__":
    connection = http.client.HTTPSConnection(HOST, timeout=15)

    def get(path, extra=None):
        for attempt in range(3):
            try:
                connection.request("GET", path, headers={"User-Agent": AGENT, **(extra or {})})
                reply = connection.getresponse()
                data = reply.read(1048577)
                require(len(data) <= 1048576 and reply.status == (206 if extra and "Range" in extra else 200)
                        and not reply.headers.get("cf-mitigated"), f"Unexpected HTTP {reply.status} at {path}")
                return {k.lower(): v for k, v in reply.getheaders()}, data.decode("utf-8")
            except (OSError, http.client.HTTPException):
                connection.close()
                if attempt == 2:
                    raise

    try:
        verify(get, sys.argv[1] if len(sys.argv) > 1 else None)
    finally:
        connection.close()
