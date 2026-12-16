"""Import the pinned M02 icons, sound cues and particle sprites."""
import argparse
import hashlib
import io
import urllib.request
import zipfile
from pathlib import Path
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1] / "assets/combat"
ICONS = "https://raw.githubusercontent.com/game-icons/icons/82d948812bfe3f269ef8f731dcdb07b08160edc4/"
AUDIO = "https://raw.githubusercontent.com/blancmathis/Super_Bash_Folds/1028a3b739ef54efdcbe5a2ef0ad1714fe569c47/public/assets/audio/open/"
PARTICLES = "https://opengameart.org/sites/default/files/kenney_particlePack.zip"

SOURCES = {
    "icons/bleed.svg": (ICONS + "lorc/bleeding-wound.svg", "7421fd81d434f751c90ed313d3764ae49f2859d99a3f75eb10413c0c7b5f0161"),
    "icons/burn.svg": (ICONS + "carl-olsen/flame.svg", "49e7468e3d989f6130242d024eb1f4f42686ccfc5792db6dceac2ee13edcf727"),
    "icons/chill.svg": (ICONS + "lorc/snowflake-1.svg", "e2f79295d5a0dcf128ebe8b1d2c0bb556013229ae39ba5f8db45b74595ebd762"),
    "icons/freeze.svg": (ICONS + "lorc/frozen-orb.svg", "25c665bd9f1a871ce54a6d75d7ed3f53ef9283b4828274580e68594b604ecb48"),
    "icons/shock.svg": (ICONS + "lorc/lightning-trio.svg", "12aa88b830c13d88a0d14ffaaa1083a05901ea32a0b58c8d9cdfb10f84d1ce05"),
    "icons/poison.svg": (ICONS + "lorc/poison-bottle.svg", "6b0e457a30238bc99a7567ac9ace76bf77386c1b92f985cbe1338d119e754492"),
    "icons/physical.svg": (ICONS + "lorc/broadsword.svg", "37eda3d1e9c41d2389ed28e163472672391df6bd4e02b6e36e8acc37087e5079"),
    "icons/fire.svg": (ICONS + "sbed/fire.svg", "1d8234aeb6443d278931f6ca79ed534ebe9c9d7236e8ccb284e6bb20d2b8fcf1"),
    "icons/cold.svg": (ICONS + "lorc/ice-cube.svg", "6edcf4e6099aeed05ac7e4e6a436d5c809d94e228f43578ed52f7372f99caac8"),
    "icons/lightning.svg": (ICONS + "sbed/electric.svg", "efd52f63d2df742e35c1db0fd335c78712d2a8cc793a5b0fde9bb01336744e19"),
    "icons/toxin.svg": (ICONS + "lorc/fizzing-flask.svg", "f656e721243b22da474c31caa68e1b57cb55b27e1036b5eb2069b349e553aaa3"),
    "audio/hit": (AUDIO + "sfx/hit-light.ogg", "d0bf60905b59ff630ffe01eb0edeeacd2504eaa8fb6523aeef7d2458b78264d3"),
    "audio/critical": (AUDIO + "sfx/hit-heavy.ogg", "4ab53b26f4ea575120dcc1348526c9e0db2afc6af7a442aa0489bdead2ca80b6"),
    "audio/block": (AUDIO + "sfx/shield.ogg", "7e89ce2ca0dbda95ea2b78d4b50791cab35c10d20e9f5ccd45dd0b00e99ff548"),
    "audio/cast": (AUDIO + "sfx/projectile.ogg", "2676ddc4e341ee557b4d1dc8767ef8655540d66fb3ded6a1614080dbc4dc6f18"),
    "icons-license": (ICONS + "license.txt", "fac95252798668fab5ea2cb08338f2ebc6bf894a72b19a15af1ca62f0a6d2e79"),
    "audio/license": (AUDIO + "licenses/KENNEY_IMPACT_SOUNDS.txt", "743effa63cc81bf05341a89a2cba89e7de0ef90022b8da1176d82be9d6850fa3"),
    "audio/particles": (PARTICLES, "163b839ba7f62f8a420da93a62beaa80013588d5d6b1eb30841e1a553635ad70"),
}


def read_source(key, cache):
    url, checksum = SOURCES[key]
    limit = 12_000_000 if key == "audio/particles" else 180_000
    saved = cache / key if cache else None
    if saved and saved.exists():
        with saved.open("rb") as stream:
            data = stream.read(limit + 1)
    else:
        with urllib.request.urlopen(url, timeout=30) as stream:
            data = stream.read(limit + 1)
    if len(data) > limit or hashlib.sha256(data).hexdigest() != checksum:
        raise ValueError(f"{key} failed SHA-256 or size verification")
    return data


def write(path, data):
    path = ROOT / path
    path.parent.mkdir(parents=True, exist_ok=True)
    if not path.exists() or path.read_bytes() != data:
        path.write_bytes(data)


def license_text(data):
    return ("\n".join(line.rstrip() for line in data.decode("utf-8").splitlines()).strip() + "\n").encode()


def read_member(archive, name):
    info = archive.getinfo(name)
    if Path(name).is_absolute() or ".." in Path(name).parts or info.file_size > 2_000_000:
        raise ValueError(f"Unsafe particle archive member: {name}")
    return archive.read(info)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--cache", type=Path, help="Optional verified upstream payload directory")
    options = cli.parse_args()
    for key in SOURCES:
        if key.startswith("icons/"):
            data = read_source(key, options.cache)
            ElementTree.fromstring(data)
            data = data.replace(b'<path d="M0 0h512v512H0z"/>', b'')
            data = data.replace(b'viewBox="0 0 512 512"', b'width="128" height="128" viewBox="0 0 512 512"', 1)
            write(key, data.strip() + b"\n")
        elif key.startswith("audio/") and key not in {"audio/license", "audio/particles"}:
            data = read_source(key, options.cache)
            if not data.startswith(b"OggS"):
                raise ValueError(f"Invalid audio payload: {key}")
            write(key + ".ogg", data)
    with zipfile.ZipFile(io.BytesIO(read_source("audio/particles", options.cache))) as archive:
        for name in ("flare_01.png", "magic_01.png", "smoke_01.png", "spark_01.png"):
            data = read_member(archive, "PNG/" + name)
            if not data.startswith(b"\x89PNG\r\n\x1a\n"):
                raise ValueError(f"Invalid particle payload: {name}")
            write(f"particles/{name}", data)
        write("particles/CC0.txt", license_text(read_member(archive, "License.txt")))
    write("icons/ATTRIBUTION.txt", license_text(read_source("icons-license", options.cache)))
    write("audio/CC0.txt", license_text(read_source("audio/license", options.cache)))


if __name__ == "__main__":
    main()
