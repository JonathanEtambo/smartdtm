"""Send a local APK through the development-only chunk controller fixture."""
import hashlib
import json
import math
import secrets
import sys
import urllib.request
from pathlib import Path

apk = Path(sys.argv[1])
base = sys.argv[2].rstrip("/")
size = apk.stat().st_size
chunk_size = 2 * 1024 * 1024
count = math.ceil(size / chunk_size)
token = secrets.token_hex(16)
hasher = hashlib.sha256()
with apk.open("rb") as hashed_source:
    for block in iter(lambda: hashed_source.read(1024 * 1024), b""):
        hasher.update(block)
digest = hasher.hexdigest()


def get_count():
    with urllib.request.urlopen(base + "/count", timeout=30) as response:
        return json.load(response)["rows"]


before = get_count()
with apk.open("rb") as source:
    for index in range(count):
        chunk = source.read(chunk_size)
        boundary = "smartdtmtest" + secrets.token_hex(8)
        fields = {
            "_csrf": "a" * 64,
            "upload_id": token,
            "chunk_index": str(index),
            "chunk_count": str(count),
            "chunk_bytes": str(chunk_size),
            "total_size": str(size),
            "platform": "android",
            "version_name": "1.0.1",
            "build_number": "2",
            "channel": "stable",
            "release_notes": "Véritable APK local",
            "minimum_os_version": "",
        }
        parts = []
        for key, value in fields.items():
            parts.append(f"--{boundary}\r\nContent-Disposition: form-data; name=\"{key}\"\r\n\r\n{value}\r\n".encode())
        parts.append(f"--{boundary}\r\nContent-Disposition: form-data; name=\"chunk\"; filename=\"part.bin\"\r\nContent-Type: application/octet-stream\r\n\r\n".encode())
        parts.extend((chunk, f"\r\n--{boundary}--\r\n".encode()))
        request = urllib.request.Request(
            base + "/", data=b"".join(parts), method="POST",
            headers={"Content-Type": f"multipart/form-data; boundary={boundary}", "Accept": "application/json"},
        )
        with urllib.request.urlopen(request, timeout=90) as response:
            result = json.load(response)
        if not result.get("success"):
            raise RuntimeError(f"chunk {index}: {result}")
        if index < count - 1 and result["data"].get("next_index") != index + 1:
            raise RuntimeError(f"chunk {index}: wrong next index")
        if index == count - 1:
            if result["data"].get("sha256") != digest or result["data"].get("file_size") != size:
                raise RuntimeError("Final checksum or size mismatch")
            print(f"FINAL id={result['data']['id']} bytes={size} sha256_match=True", flush=True)
        elif (index + 1) % 20 == 0:
            print(f"SENT {index + 1}/{count}", flush=True)

after = get_count()
if after != before + 1:
    raise RuntimeError(f"Expected one new database row, found {before}->{after}")
print(f"DATABASE_ROWS {before}->{after}", flush=True)
