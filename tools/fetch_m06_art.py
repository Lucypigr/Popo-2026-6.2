"""Build four CC0 KayKit enemy models from the same SHA-256 verified M01 archives.
The venom beast and bow are original procedural geometry in actor.gd.
"""
import argparse
import hashlib
import json
from pathlib import Path
from fetch_m01_art import archive, member, unpack_glb, merge_skin, compact, pack_glb, write_asset

MODELS = {
    "bone_archer": ("skeletons", "Skeleton_Rogue", "Running_B", "2H_Ranged_Shoot", []),
    "shield_guard": ("adventurers", "Knight", "Walking_A", "Block_Attack", ["1H_Sword_Offhand","Badge_Shield","Round_Shield","Spike_Shield","2H_Sword"]),
    "bell_mender": ("adventurers", "Mage", "Walking_A", "Spellcast_Long", ["Spellbook","Spellbook_open","1H_Wand"]),
    "rift_assassin": ("adventurers", "Rogue_Hooded", "Running_B", "Dualwield_Melee_Attack_Stab", ["1H_Crossbow","2H_Crossbow","Throwable"]),
}
def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--cache", type=Path)
    args = cli.parse_args()
    sources = {name: archive(name, args.cache) for name in ("skeletons","adventurers")}
    manifest = {}
    for id,(source,model,move,attack,exclude) in MODELS.items():
        z=sources[source]
        path, = [p for p in z.namelist() if p.endswith("/gltf/"+model+".glb")]
        raw=member(z,path)
        d,b=unpack_glb(raw)
        aliases={"Idle":"Idle", move:"Run", attack:"Attack","Hit_A":"Hit","Death_A":"Death"}
        d["animations"]=[{**a,"name":aliases[a["name"]]} for a in d["animations"] if a["name"] in aliases]
        assert len(d["animations"])==5
        for node in d["nodes"]:
            if node.get("name") in exclude:
                node.pop("mesh",None)
        merge_skin(d,b)
        data=pack_glb(d,compact(d,b))
        write_asset("actors/"+id+".glb",data)
        manifest[id]={"source":source,"member":path,"sha256":hashlib.sha256(raw).hexdigest(),"import_sha256":hashlib.sha256(data).hexdigest(),"clips":aliases,"excluded":exclude}
        print(id,len(data))
    (Path(__file__).parent/"m06_model_sources.json").write_text(json.dumps(manifest,indent=2)+"\n")
if __name__=="__main__":
    main()
