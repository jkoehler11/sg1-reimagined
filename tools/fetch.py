"""Fetches a file for the tools, and does not give up when the connection breaks: import fetch; fetch.file(url, to).
It tries again for some minutes, and goes on where it broke off if the server can do that. What the server refuses (404 and the like) it says at once."""
import http.client
import os
import time
import urllib.error
import urllib.request

import trust                                               # noqa: before anything is fetched

WAITS = [2, 5, 10, 20, 40, 60, 60]                         # seconds; the count starts anew whenever something came through
BROKEN = (OSError, http.client.HTTPException)              # urllib's own errors are OSErrors too


def passing(e):
    """Whether an error may be gone the next time."""
    return not isinstance(e, urllib.error.HTTPError) or e.code in (408, 425, 429) or e.code >= 500


def file(url, to, wait=60):
    """Into `to`, which is only there once it is whole."""
    part, tag, whole, tries = to + ".part", None, None, 0
    have = 0
    while True:
        came = 0
        try:
            head = {"User-Agent": "asset-fetcher/1.0"}
            if have and tag:
                head.update({"Range": "bytes=%d-" % have, "If-Range": tag})
            with urllib.request.urlopen(urllib.request.Request(url, headers=head), timeout=wait) as r:
                if r.status != 206:                         # from the beginning
                    have, whole = 0, int(r.headers["Content-Length"]) if r.headers["Content-Length"] else None
                tag = r.headers["ETag"] if not (r.headers["ETag"] or "W/").startswith("W/") else None
                with open(part, "r+b" if have else "wb") as f:
                    f.seek(have)
                    f.truncate()
                    while piece := r.read(1 << 18):
                        try:
                            f.write(piece)
                        except OSError as e:                # the disk, not the connection
                            raise SystemExit("%s could not be written: %s" % (part, e))
                        have, came = have + len(piece), came + len(piece)
            if whole is not None and have != whole:
                raise http.client.IncompleteRead(b"", whole - have)
            os.replace(part, to)
            return
        except BROKEN as e:
            if not passing(e):
                raise
            tries = 0 if came > 1 << 20 and tag else tries
            if tries == len(WAITS):
                raise ConnectionError("the connection to %s kept breaking (%s). Build again when it is back; it goes on from here" % (url.split("/")[2], getattr(e, "reason", None) or e or type(e).__name__)) from e
            print("%s: %r, again in %d s" % (url.rsplit("/", 1)[1], e, WAITS[tries]), flush=True)
            time.sleep(WAITS[tries])
            tries += 1
