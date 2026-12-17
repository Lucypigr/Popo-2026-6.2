"""Pack verified GLTF data and externalize repeated embedded cave texture."""
import json, struct
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]/'assets/m081'

def glb(document, binary):
    payload=json.dumps(document,separators=(',',':')).encode()
    payload+=b' '*((-len(payload))%4)
    binary+=b'\0'*((-len(binary))%4)
    return (struct.pack('<4sII',b'glTF',2,28+len(payload)+len(binary))+
            struct.pack('<II',len(payload),0x4e4f534a)+payload+
            struct.pack('<II',len(binary),0x004e4942)+binary)

def crossbow(cache):
    document=json.loads((cache/'crossbow_1handed.gltf').read_text())
    document['images'][0]['uri']='crossbow_texture.png'
    document['buffers'][0].pop('uri')
    (ROOT/'crossbow.glb').write_bytes(glb(document,(cache/'crossbow_1handed.bin').read_bytes()))
    (ROOT/'crossbow_texture.png').write_bytes((cache/'rogue_texture.png').read_bytes())

def cave_materials(cache):
    (ROOT/'cave_colormap.png').write_bytes((cache/'texture_15.png').read_bytes())
    tints={'stalagmite':(0.80,0.82,0.72,1),'cave_column':(0.73,0.82,0.75,1),'crystal':(0.27,0.86,0.66,1)}
    for name,tint in tints.items():
        path=ROOT/(name+'.glb')
        raw=path.read_bytes()
        size=struct.unpack_from('<I',raw,12)[0]
        document=json.loads(raw[20:20+size])
        binary=raw[28+size:]
        # Blender's final bufferView contains the original image. No accessors use it.
        image=document['images'][0]
        index=image.get('bufferView',len(document['bufferViews'])-1)
        used={a.get('bufferView') for a in document['accessors']}
        if index not in used and index==len(document['bufferViews'])-1:
            view=document['bufferViews'].pop()
            binary=binary[:view.get('byteOffset',0)]
        document['buffers'][0]['byteLength']=len(binary)
        document['images']=[{'uri':'cave_colormap.png','name':'cave_colormap'}]
        material=document['materials'][0]['pbrMetallicRoughness']
        material['baseColorFactor']=list(tint)
        if name=='crystal':
            material['metallicFactor']=0.10
            material['roughnessFactor']=0.53
        path.write_bytes(glb(document,binary))

if __name__=='__main__':
    import argparse
    p=argparse.ArgumentParser();p.add_argument('cache',type=Path);a=p.parse_args()
    crossbow(a.cache)
    cave_materials(a.cache)
