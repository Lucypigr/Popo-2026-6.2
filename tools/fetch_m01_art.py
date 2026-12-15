"""Rebuild the M01 CC0 models with bounded, hash-verified downloads."""
import argparse
import hashlib
import io
import json
import struct
import urllib.request
import zipfile
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCES = {
    "kenney": (
        "https://opengameart.org/sites/default/files/kenney_modular-dungeon-kit_2.0.zip",
        "bd7834276915424b92603fe98bf8254b591405d4c17d01cbba4fa7263144486b",
    ),
    "adventurers": (
        "https://codeload.github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/zip/refs/heads/main",
        "e19176d799036452bc783c00dd1036e158c66c5a43b7285ccbfea3466d6f57bf",
    ),
    "skeletons": (
        "https://codeload.github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0/zip/refs/heads/main",
        "bb666ec30ff243f54cffdd936fcceeb5c68cdb424d230fe637b7bfd756c0c8e6",
    ),
}
MODELS = {
    "wanderer": ("adventurers", "Knight", "Running_A", "1H_Melee_Attack_Slice_Horizontal"),
    "cinderling": ("skeletons", "Skeleton_Minion", "Running_B", "Unarmed_Melee_Attack_Punch_A"),
    "hexdrifter": ("skeletons", "Skeleton_Mage", "Walking_A", "Spellcast_Shoot"),
    "cryptmaul": ("skeletons", "Skeleton_Warrior", "Walking_D_Skeletons", "2H_Melee_Attack_Chop"),
}
LIMIT = 30_000_000
WIDTHS = {5121: 1, 5123: 2, 5125: 4, 5126: 4}
ELEMENTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def archive(name, cache):
    url, checksum = SOURCES[name]
    cached = cache / f"{name}.zip" if cache else None
    if cached and cached.exists():
        if cached.stat().st_size > LIMIT:
            raise ValueError(f"{name} exceeds the archive size limit")
        data = cached.read_bytes()
    else:
        with urllib.request.urlopen(url, timeout=35) as response:
            data = response.read(LIMIT + 1)
    if len(data) > LIMIT or hashlib.sha256(data).hexdigest() != checksum:
        raise ValueError(f"{name} failed size or SHA-256 verification")
    return zipfile.ZipFile(io.BytesIO(data))


def member(source, name):
    entry = source.getinfo(name)
    path = Path(entry.filename)
    if path.is_absolute() or ".." in path.parts or entry.file_size > 8_000_000:
        raise ValueError(f"Unsafe archive member {entry.filename}")
    return source.read(entry)


def write_asset(path, data):
    out = ROOT / "assets" / path
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(data)


def unpack_glb(data):
    magic, version, total, size, chunk_type = struct.unpack_from("<4sIII4s", data)
    if (magic, version, total, chunk_type) != (b"glTF", 2, len(data), b"JSON"):
        raise ValueError("Expected a complete GLB 2 file")
    document = json.loads(data[20:20 + size])
    return document, bytearray(data[28 + size:])


def pack_glb(document, binary):
    document["buffers"][0]["byteLength"] = len(binary)
    definition = json.dumps(document, separators=(",", ":")).encode()
    definition += b" " * (-len(definition) % 4)
    return (
        struct.pack("<4sIII4s", b"glTF", 2, len(definition) + len(binary) + 28, len(definition), b"JSON")
        + definition + struct.pack("<I4s", len(binary), b"BIN\0") + binary
    )


def merge_skin(document, binary):
    groups = defaultdict(list)
    nodes = document["nodes"]
    meshes = document["meshes"]
    accessors = document["accessors"]
    views = document["bufferViews"]
    for node in nodes:
        if "skin" in node and "mesh" in node:
            if any(key in node for key in ("matrix", "translation", "rotation", "scale")):
                raise ValueError("Expected identity skin mesh transforms")
            primitive, = meshes[node["mesh"]]["primitives"]
            groups[node["skin"], primitive["material"]].append((node, primitive))

    def read(index):
        accessor = accessors[index]
        view = views[accessor["bufferView"]]
        stride = WIDTHS[accessor["componentType"]] * ELEMENTS[accessor["type"]]
        if view.get("byteStride", stride) != stride or "sparse" in accessor:
            raise ValueError("Expected tightly packed vertex data")
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        return binary[start:start + stride * accessor["count"]]

    def append(data, schema, count, buffer_target):
        binary.extend(b"\0" * (-len(binary) % 4))
        views.append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(data), "target": buffer_target})
        binary.extend(data)
        accessors.append({**schema, "count": count, "bufferView": len(views) - 1})
        return len(accessors) - 1

    for (skin, material), group in groups.items():
        if len(group) == 1:
            continue
        attributes = {}
        for semantic in group[0][1]["attributes"]:
            indices = [primitive["attributes"][semantic] for _, primitive in group]
            sources = [accessors[index] for index in indices]
            schema = {key: sources[0][key] for key in ("componentType", "type", "normalized") if key in sources[0]}
            for bound, operation in (("min", min), ("max", max)):
                if bound in sources[0]:
                    schema[bound] = list(map(operation, zip(*(a[bound] for a in sources))))
            attributes[semantic] = append(b"".join(read(index) for index in indices), schema, sum(a["count"] for a in sources), 34962)
        vertex_start = 0
        triangles = []
        for node, primitive in group:
            index = primitive["indices"]
            component = {5123: "H", 5125: "I"}[accessors[index]["componentType"]]
            triangles.extend(value + vertex_start for (value,) in struct.iter_unpack("<" + component, read(index)))
            vertex_start += accessors[primitive["attributes"]["POSITION"]]["count"]
            node.pop("mesh")
            node.pop("skin")
        index = append(struct.pack(f"<{len(triangles)}I", *triangles), {"componentType": 5125, "type": "SCALAR", "min": [min(triangles)], "max": [max(triangles)]}, len(triangles), 34963)
        meshes.append({"name": "MergedBody", "primitives": [{"attributes": attributes, "material": material, "indices": index}]})
        group[0][0].update({"mesh": len(meshes) - 1, "skin": skin})


def compact(document, binary):
    nodes = [node for node in document["nodes"] if "mesh" in node]
    mappings = {old: new for new, old in enumerate(sorted({node["mesh"] for node in nodes}))}
    document["meshes"] = [document["meshes"][old] for old in mappings]
    for node in nodes:
        node["mesh"] = mappings[node["mesh"]]
    pointers = []
    for mesh in document["meshes"]:
        for primitive in mesh["primitives"]:
            pointers.append((primitive, "indices"))
            pointers.extend((primitive["attributes"], key) for key in primitive["attributes"])
    for animation in document["animations"]:
        for sampler in animation["samplers"]:
            pointers.extend([(sampler, "input"), (sampler, "output")])
    pointers.extend((skin, "inverseBindMatrices") for skin in document["skins"])
    mappings = {old: new for new, old in enumerate(sorted({obj[key] for obj, key in pointers}))}
    document["accessors"] = [document["accessors"][old] for old in mappings]
    for obj, key in pointers:
        obj[key] = mappings[obj[key]]
    views = document["accessors"] + document.get("images", [])
    mappings = {old: new for new, old in enumerate(sorted({obj["bufferView"] for obj in views}))}
    document["bufferViews"] = [document["bufferViews"][old] for old in mappings]
    for view in views:
        view["bufferView"] = mappings[view["bufferView"]]
    compacted = bytearray()
    for view in document["bufferViews"]:
        start = view.get("byteOffset", 0)
        compacted.extend(b"\0" * (-len(compacted) % 4))
        view["byteOffset"] = len(compacted)
        compacted.extend(binary[start:start + view["byteLength"]])
    compacted.extend(b"\0" * (-len(compacted) % 4))
    return compacted


def build_actor(data, run_clip, attack_clip, player):
    document, binary = unpack_glb(data)
    aliases = {
        "Idle": "Idle",
        run_clip: "Run",
        attack_clip: "Attack",
        "Death_A": "Death",
    }
    kept = []
    for animation in document["animations"]:
        original = animation["name"]
        if original in aliases:
            animation["name"] = aliases[original]
            kept.append(animation)
    if len(kept) != len(aliases):
        raise ValueError(f"Missing animation in rig: {list(aliases)} / {[a['name'] for a in kept]}")
    document["animations"] = kept
    if player:
        exclude = {"1H_Sword_Offhand", "Rectangle_Shield", "Round_Shield", "Spike_Shield", "2H_Sword"}
        for node in document["nodes"]:
            if node.get("name") in exclude:
                node.pop("mesh")
    merge_skin(document, binary)
    return pack_glb(document, compact(document, binary))


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--cache", type=Path, help="Optional folder containing the three verified upstream ZIPs")
    args = cli.parse_args()
    sources = {name: archive(name, args.cache) for name in SOURCES}
    for filename in ("template-wall.glb", "gate.glb", "Textures/colormap.png"):
        write_asset("dungeon/" + filename, member(sources["kenney"], "Models/GLB format/" + filename))
    for name, source in sources.items():
        license_path = next(path for path in source.namelist() if Path(path).name.lower() == "license.txt")
        destination = "dungeon" if name == "kenney" else "actors"
        license_text = member(source, license_path).decode("utf-8")
        normalized = "\n".join(line.rstrip() for line in license_text.splitlines()).strip("\n") + "\n"
        write_asset(f"{destination}/{name}-license.txt", normalized.encode())
    for label, (name, model, run_clip, attack) in MODELS.items():
        source = sources[name]
        filename, = [p for p in source.namelist() if p.endswith("/gltf/" + model + ".glb")]
        output = build_actor(member(source, filename), run_clip, attack, label == "wanderer")
        write_asset(f"actors/{label}.glb", output)
        print(f"{label}: {len(output):,} bytes")


if __name__ == "__main__":
    main()
