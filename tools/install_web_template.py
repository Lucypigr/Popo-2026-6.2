"""Install the Godot 4.7.2 single-threaded release template using ZIP ranges."""
import hashlib
import os
import re
import tempfile
import urllib.request
import zipfile
from pathlib import Path

VERSION = "4.7.2.stable"
ARCHIVE = "https://godot-releases.nbg1.your-objectstorage.com/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz"
TEMPLATE = "web_nothreads_release.zip"
SHA256 = "d3ee2f08cef0cf3cf6678a6355a92a8db48ccdd35cbd2e8bfd5f0e8a0b4032a0"


def read_range(spec, limit, query):
    request = urllib.request.Request(f"{ARCHIVE}?{query}", headers={"Range": f"bytes={spec}"})
    with urllib.request.urlopen(request, timeout=55) as response:
        match = re.fullmatch(r"bytes (\d+)-(\d+)/(\d+)", response.headers.get("Content-Range", ""))
        if response.status != 206 or not match:
            raise ValueError("Godot mirror did not return the requested byte range")
        first, last, total = map(int, match.groups())
        data = response.read(limit + 1)
        if len(data) > limit or len(data) != last - first + 1:
            raise ValueError("Incomplete template byte range")
        return first, last, total, data


def main():
    data_home = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))
    target = data_home / "godot/export_templates" / VERSION / TEMPLATE
    if target.exists() and hashlib.sha256(target.read_bytes()).hexdigest() == SHA256:
        return
    with tempfile.TemporaryDirectory() as folder:
        sparse = Path(folder) / "templates.zip"
        first, last, total, tail = read_range("-65536", 65536, "member=directory")
        if last != total - 1:
            raise ValueError("Missing ZIP central directory")
        with sparse.open("wb") as output:
            output.seek(first)
            output.write(tail)
        with zipfile.ZipFile(sparse) as source:
            entry = source.getinfo(f"templates/{TEMPLATE}")
        expected_first = entry.header_offset
        expected_last = expected_first + entry.compress_size + 512
        first, last, archive_size, member = read_range(
            f"{expected_first}-{expected_last}", 20_000_000, f"member={expected_first}"
        )
        if (first, last, archive_size) != (expected_first, expected_last, total):
            raise ValueError("Template byte range did not match the ZIP directory")
        with sparse.open("r+b") as output:
            output.seek(first)
            output.write(member)
        with zipfile.ZipFile(sparse) as source:
            payload = source.read(entry)
        if hashlib.sha256(payload).hexdigest() != SHA256:
            raise ValueError("Unexpected Godot single-threaded template SHA-256")
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(payload)
        print(f"Installed {VERSION} {TEMPLATE}")


if __name__ == "__main__":
    main()
