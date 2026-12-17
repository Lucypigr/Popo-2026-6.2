"""Fetch only 50 pinned CC BY 3.0 icons; verify upstream Git blob and SHA-256."""
import hashlib
import json
import urllib.request
from pathlib import Path
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
BASE = "https://raw.githubusercontent.com/game-icons/icons/82d948812bfe3f269ef8f731dcdb07b08160edc4/"
SOURCES = json.loads((ROOT / "tools/m08_icon_sources.json").read_text())
for key, entry in SOURCES.items():
    with urllib.request.urlopen(BASE + entry["path"], timeout=30) as response:
        raw = response.read(180001)
    if len(raw) > 180000 or hashlib.sha256(raw).hexdigest() != entry["sha256"]:
        raise ValueError(f"Invalid SHA256 or size: {key}")
    if hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest() != entry["git_sha"]:
        raise ValueError(f"Invalid Git blob: {key}")
    ElementTree.fromstring(raw)
    raw = raw.replace(b'<path d="M0 0h512v512H0z"/>', b'').replace(b'viewBox="0 0 512 512"', b'width="128" height="128" viewBox="0 0 512 512"',1)
    out = ROOT / "assets/gems/icons" / (key + ".svg")
    out.parent.mkdir(parents=True,exist_ok=True)
    out.write_bytes(raw.strip()+b"\n")
