"""Build the selected source animations from the two verified Actions archives.
Only explicitly selected PNG/TGA members are decoded; no foreign scripts are run.
"""
import hashlib, io, json, sys, zipfile
from pathlib import Path
from PIL import Image, ImageChops
root=Path(__file__).resolve().parents[1]
out=root/'assets/m082'
out.mkdir(exist_ok=True)
source=zipfile.ZipFile(sys.argv[1]); pilot=zipfile.ZipFile(sys.argv[2])
records={}
def archive(outer,name,expected):
    data=outer.read(name+'.zip')
    assert hashlib.sha256(data).hexdigest()==expected
    return zipfile.ZipFile(io.BytesIO(data))
spell=archive(source,'spell-animations','a41abd0f6bf3727b084c68f6bb4685c8b946b3d1d9def38a3b43eb28e6dc684f')
slash=archive(pilot,'slash','ea95fbf09f33c7b38edf34afc891b02541cb545fd69b493a248cc5cfecbdcb10')
thunder=archive(source,'magical-spiral','6f0ca8de20cf88930811bf5e3dee83471e0ac76d06899cdcad7fe6a0cf54dda7')
explosion=archive(pilot,'unity-explosion','5931820e3e8f5062446b059bf4b0489a8fc56df5de35170721fe9cd4139d6d42')
def split(a,name,cols,rows,indices):
    im=Image.open(io.BytesIO(a.read(name))).convert('RGBA')
    w,h=im.width/cols,im.height/rows
    return [im.crop((round(i%cols*w),round(i//cols*h),round((i%cols+1)*w),round((i//cols+1)*h))) for i in indices]
def atlas(name,frames,src,cell=256,normalize=False):
    # Uniform crop across all frames preserves timing and relative movement.
    if normalize:
        boxes=[f.getbbox() for f in frames if f.getbbox()]
        box=(min(b[0] for b in boxes),min(b[1] for b in boxes),max(b[2] for b in boxes),max(b[3] for b in boxes))
        frames=[f.crop(box) for f in frames]
    cols=4; rows=(len(frames)+cols-1)//cols
    dst=Image.new('RGBA',(cols*cell,rows*cell))
    for i,f in enumerate(frames):
        f.thumbnail((cell-4,cell-4),Image.Resampling.LANCZOS)
        dst.paste(f,(i%cols*cell+(cell-f.width)//2,i//cols*cell+(cell-f.height)//2))
    path=out/(name+'.webp')
    dst.save(path,quality=90,method=2)
    records[name]={'frames':len(frames),'cell':cell,'cols':cols,'source':src,'sha256':hashlib.sha256(path.read_bytes()).hexdigest()}
atlas('fire_cast',split(spell,'fireball.png',4,10,range(1,12)),'Viktor Hahn fireball.png frames 1–11',normalize=True)
atlas('fire_flight',split(spell,'fireball.png',4,10,range(12,28)),'Viktor Hahn fireball.png frames 12–27',normalize=True)
atlas('fire_impact',split(explosion,'Explosion00_5x5.tga',5,5,range(25)),'Unity Labs Explosion00_5x5.tga frames 0–24')
atlas('frost_burst',split(spell,'flash_freeze.png',8,12,range(0,96,3)),'Viktor Hahn flash_freeze.png every third frame')
atlas('poison_burst',split(spell,'skull_smoke_green.png',19,2,range(1,38,2)),'Viktor Hahn skull_smoke_green.png odd frames',normalize=True)
# Source tints preserved; bolt atlas original eight distinct electric arcs, not generated geometry.
ls=split(thunder,'MAGICALxSPIRAL/Texture/Thunder2.png',2,4,range(8))
for im in ls:
    alpha=ImageChops.lighter(ImageChops.lighter(*im.convert('RGB').split()[:2]),im.convert('RGB').split()[2])
    im.putalpha(alpha)
atlas('electric_arc',ls,'MAGICAL X SPIRAL Thunder2.png eight authored arc shapes',cell=128)
atlas('electric_impact',split(spell,'flash02.png',5,2,range(10)),'Viktor Hahn flash02.png all 10 frames',normalize=True)
# These are individual authored poses, not a packed animation; animate between them in-game.
poses=[Image.open(io.BytesIO(slash.read('High res slashes/Jab/Jab '+s+'.png'))).convert('RGBA') for s in ['small','medium','big']]
atlas('jab',poses,'MetaShinryu Jab small/medium/big PNG',cell=384)
(out/'manifest.json').write_text(json.dumps(records,ensure_ascii=False,indent=2))
(out/'LICENSE-spell.txt').write_bytes(spell.read('license.txt'))
print([(p.name,p.stat().st_size) for p in out.iterdir()])
