"""Download the selected KayKit CC0 GLBs, pinned to a verified upstream Git tree."""
import concurrent.futures
import hashlib
import json
import urllib.request
from pathlib import Path
from fetch_m01_art import write_asset, unpack_glb, pack_glb

REV = "b0ca9bd96a8072ab36a3a5464f00ed1e06a16d07"
MANIFEST = Path(__file__).with_name("m07_model_sources.json")
BASE = "https://raw.githubusercontent.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0/" + REV + "/"

def share_atlas(name, row, data):
    doc, binary = unpack_glb(data)
    image, = doc["images"]
    view = doc["bufferViews"][image["bufferView"]]
    start = view.get("byteOffset",0)
    atlas = bytes(binary[start:start+view["byteLength"]])
    # All 13 KayKit models use the same image; preserve its exact bytes.
    atlas_hash = hashlib.sha256(atlas).hexdigest()
    if atlas_hash != "f9ae182518f908bd09461a56a430b9ca7369812ac10890224cc6f32e7da3e1ee":
        raise ValueError("Unexpected shared atlas")
    doc["images"] = [{"uri":"dungeon_texture.png","name":"dungeon_texture"}]
    refs = doc["accessors"]
    used = sorted({a["bufferView"] for a in refs})
    mapping = {v:i for i,v in enumerate(used)}
    doc["bufferViews"] = [doc["bufferViews"][i] for i in used]
    for ref in refs:
        ref["bufferView"] = mapping[ref["bufferView"]]
    compact = bytearray()
    for view in doc["bufferViews"]:
        offset = view.get("byteOffset",0)
        compact.extend(b"\0"*(-len(compact)%4))
        view["byteOffset"] = len(compact)
        compact.extend(binary[offset:offset+view["byteLength"]])
    compact.extend(b"\0"*(-len(compact)%4))
    output = pack_glb(doc,compact)
    digest=hashlib.sha256(output).hexdigest()
    if row.get("import_sha256",digest)!=digest:
        raise ValueError("Imported GLB SHA-256 mismatch: "+name)
    row["import_sha256"] = digest
    row["atlas_sha256"] = atlas_hash
    write_asset("m07/"+name+".glb",output)
    return atlas

def fetch(pair):
    name,row = pair
    with urllib.request.urlopen(BASE+row["path"], timeout=45) as res:
        data = res.read(row["size"]+1)
    if len(data)!=row["size"] or len(data)>500000 or hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()!=row["blob"]:
        raise ValueError("Git blob mismatch: "+name)
    sha=hashlib.sha256(data).hexdigest()
    if row.get("sha256",sha)!=sha:
        raise ValueError("SHA-256 mismatch: "+name)
    row["sha256"]=sha
    if name!="license":
        doc,_=unpack_glb(data)
        if any("uri" in obj for obj in doc.get("images",[])):
            raise ValueError("GLB requires external images: "+name)
    if name=="license":
        write_asset("m07/LICENSE.txt",data)
    else:
        atlas=share_atlas(name,row,data)
        if name=="chest":
            write_asset("m07/dungeon_texture.png",atlas)
    print(name,len(data))
    return name,row

if __name__=="__main__":
    with concurrent.futures.ThreadPoolExecutor(max_workers=5) as pool:
        result=dict(pool.map(fetch,json.loads(MANIFEST.read_text()).items()))
    MANIFEST.write_text(json.dumps(result,indent=2)+"\n")
