"""Verified M08.1 source cache and PNG/GLB rebuild. Never execute upstream scripts."""
import argparse, hashlib, io, json, struct, time, urllib.request, zipfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'assets/m081'
MANIFEST = json.loads((ROOT / 'tools/m081_sources.json').read_text())
LIMIT = 52_428_800

def sha(data):
    return hashlib.sha256(data).hexdigest()

def checked(data, expected):
    if len(data) > LIMIT or sha(data) != expected:
        raise ValueError('Source or output hash/size mismatch')
    return data

def fetch(name, cache):
    spec = MANIFEST['sources'][name]
    path = cache / name
    if path.exists():
        return checked(path.read_bytes(), spec['sha256'])
    for attempt in range(3):
        try:
            request = urllib.request.Request(spec['url'], headers={'User-Agent':'EmberCellar asset importer'})
            with urllib.request.urlopen(request, timeout=60) as response:
                data = response.read(LIMIT + 1)
            checked(data,spec['sha256'])
            if len(data) != spec['bytes']:
                raise ValueError('Source size mismatch')
            path.write_bytes(data)
            return data
        except (OSError, ValueError):
            if attempt == 2:
                raise
            time.sleep(2 ** attempt)

def member(archive,spec):
    info = archive.getinfo(spec['member'])
    if info.file_size > LIMIT or info.is_dir():
        raise ValueError('Invalid archive member')
    return checked(archive.read(info),spec['sha256'])

def write(name, data):
    (OUT / name).write_bytes(data)

def with_image(raw, image):
    size, kind = struct.unpack_from('<II',raw,12)
    document = json.loads(raw[20:20+size])
    for entry in document['images']:
        entry.pop('bufferView',None)
        entry.pop('mimeType',None)
        entry['uri']=image
    payload=json.dumps(document,separators=(',',':')).encode()
    payload+=b' '*((-len(payload))%4)
    tail=raw[20+size:]
    return struct.pack('<4sII',b'glTF',2,20+len(payload)+len(tail))+struct.pack('<II',len(payload),kind)+payload+tail

def rebuild_png_and_graves(cache):
    from PIL import Image,ImageChops
    with zipfile.ZipFile(cache/'particles.zip') as archive:
        for name,spec in MANIFEST['particles'].items():
            im=Image.open(io.BytesIO(member(archive,spec))).convert('RGB')
            im.thumbnail((256,256),Image.Resampling.LANCZOS)
            r,g,b=im.split()
            out=Image.new('RGBA',im.size,(255,255,255,255))
            out.putalpha(ImageChops.lighter(ImageChops.lighter(r,g),b))
            out.save(OUT/name,optimize=True)
    with zipfile.ZipFile(cache/'effects.zip') as archive:
        for name,entries in MANIFEST['flipbooks'].items():
            atlas=Image.new('RGBA',(512,256))
            for i,spec in enumerate(entries):
                frame=Image.open(io.BytesIO(member(archive,spec))).convert('RGBA').resize((128,128),Image.Resampling.LANCZOS)
                atlas.paste(frame,((i%4)*128,(i//4)*128))
            atlas.save(OUT/name,optimize=True)
    with zipfile.ZipFile(cache/'graves.zip') as archive:
        for name,spec in MANIFEST['graveyard'].items():
            raw=member(archive,spec)
            write(name,with_image(raw,'grave_colormap.png') if name.endswith('.glb') else raw)

def verify():
    for name,spec in MANIFEST['outputs'].items():
        data=(OUT/name).read_bytes()
        checked(data,spec['sha256'])
        if len(data)!=spec['bytes']:
            raise ValueError(name+' invalid size')
        if (name.endswith('.glb') and data[:4]!=b'glTF') or (name.endswith('.png') and data[:8]!=b'\x89PNG\r\n\x1a\n'):
            raise ValueError(name+' invalid signature')
    print(f"Verified {len(MANIFEST['outputs'])} pinned runtime outputs")

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--cache',type=Path,default=ROOT/'.asset-cache/m081')
    parser.add_argument('--fetch',action='store_true',help='Fetch and verify only the pinned upstream files')
    parser.add_argument('--rebuild-png-and-graves',action='store_true',help='Rebuild selected archive members (requires Pillow; use matching version)')
    args=parser.parse_args()
    if args.fetch or args.rebuild_png_and_graves:
        args.cache.mkdir(parents=True,exist_ok=True)
        for name in MANIFEST['sources']:
            fetch(name,args.cache)
        if args.rebuild_png_and_graves:
            rebuild_png_and_graves(args.cache)
        print('Verified all pinned sources and archive-member hashes')
    verify()

if __name__=='__main__':
    main()
