"""Fetch ten CC BY 3.0 equipment icons from the pinned upstream catalog."""
import hashlib
import json
import urllib.request
from pathlib import Path
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
BASE = "https://raw.githubusercontent.com/game-icons/icons/82d948812bfe3f269ef8f731dcdb07b08160edc4/"
LIMIT = 180_000

def main():
    sources = json.loads((ROOT / "tools/m05_icon_sources.json").read_text())
    out = ROOT / "assets/loot/icons"
    out.mkdir(parents=True, exist_ok=True)
    for key, entry in sources.items():
        target = out / (key + ".svg")
        if target.exists() and hashlib.sha256(target.read_bytes()).hexdigest() == entry["output_sha256"]:
            continue
        with urllib.request.urlopen(BASE + entry["path"], timeout=30) as response:
            raw = response.read(LIMIT + 1)
        git_blob = b"blob " + str(len(raw)).encode() + b"\0" + raw
        if (len(raw) > LIMIT or hashlib.sha256(raw).hexdigest() != entry["sha256"]
                or hashlib.sha1(git_blob).hexdigest() != entry["git_sha"]):
            raise ValueError(f"Upstream mismatch: {key}")
        data = prepare(raw)
        if hashlib.sha256(data).hexdigest() != entry["output_sha256"]:
            raise ValueError(f"Transformed mismatch: {key}")
        target.write_bytes(data)

def prepare(raw):
    root = ElementTree.fromstring(raw)
    if not root.tag.endswith("}svg"):
        raise ValueError("Expected SVG")
    # Upstream first path is a solid square. Removing it preserves the foreground paths.
    return (raw.replace(b'<path d="M0 0h512v512H0z"/>', b'')
            .replace(b'viewBox="0 0 512 512"', b'width="128" height="128" viewBox="0 0 512 512"', 1)
            .strip() + b"\n")

if __name__ == "__main__":
    main()
