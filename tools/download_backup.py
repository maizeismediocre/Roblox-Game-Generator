"""Download a place's latest saved version from Roblox and write it as the backup .rbxl (save-game).

    py -I tools/download_backup.py "<location url>" "<Game> Backup.rbxl"

<location url> is the "location" from open_cloud_invoke GET /asset-delivery-api/v1/assetId/<placeId>
(a short-lived Roblox CDN link). The file comes gzip- or zstd-compressed; this unpacks it, checks it
is a real place file (binary "<roblox!" or XML "<roblox"), and only then replaces the backup, so a
failed download never overwrites a good backup. Prints one line: OK <bytes> <sha256 start> or FAILED.
"""
import gzip
import hashlib
import os
import sys
import urllib.parse
import urllib.request

ALLOWED_HOST_END = ".rbxcdn.com"  # Roblox's file CDN; refuse anything else


def unpack(data: bytes) -> bytes:
    if data[:2] == b"\x1f\x8b":
        return gzip.decompress(data)
    if data[:4] == b"\x28\xb5\x2f\xfd":  # zstd frame
        from compression import zstd  # Python 3.14+
        return zstd.decompress(data)
    return data


def main() -> int:
    if len(sys.argv) != 3:
        print("FAILED: usage: download_backup.py <location url> <backup path>")
        return 1
    url, out_path = sys.argv[1], sys.argv[2]
    host = urllib.parse.urlparse(url).hostname or ""
    if urllib.parse.urlparse(url).scheme != "https" or not host.endswith(ALLOWED_HOST_END):
        print(f"FAILED: not a Roblox CDN link ({host})")
        return 1
    if not out_path.lower().endswith(".rbxl"):
        print("FAILED: the backup path must end in .rbxl")
        return 1
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "place-backup"}), timeout=120) as r:
            data = unpack(r.read())
    except Exception as e:  # noqa: BLE001 - report any network/unpack error as one line
        print(f"FAILED: download or unpack: {e}")
        return 1
    if not data.startswith(b"<roblox"):
        print(f"FAILED: not a place file (starts {data[:8]!r}); backup left unchanged")
        return 1
    tmp = out_path + ".part"
    with open(tmp, "wb") as f:
        f.write(data)
    os.replace(tmp, out_path)
    print(f"OK {len(data)} bytes, sha256 {hashlib.sha256(data).hexdigest()[:16]} -> {out_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
