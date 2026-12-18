"""Source qualification only. No upstream code execution; no assets enter game yet."""
import concurrent.futures, hashlib, json, pathlib, urllib.request, urllib.parse, zipfile, time, stat
OUT=pathlib.Path('build/m082')
OUT.mkdir(parents=True,exist_ok=True)
LIMIT=52_428_800
SOURCES={
 'magical-spiral':('https://effekseer.github.io/contributes/MAGICALxSPIRAL.zip','CC0','MAGICAL X SPIRAL','https://effekseer.github.io/en/contribute.html'),
 'tktk01':('https://effekseer.github.io/contributes/tktk01.zip','CC0','tktk','https://effekseer.github.io/en/contribute.html'),
 'tktk02':('https://effekseer.github.io/contributes/tktk02.zip','CC0','tktk','https://effekseer.github.io/en/contribute.html'),
 'spell-animations':('https://opengameart.org/sites/default/files/spell_animations.zip','CC BY 4.0','Viktor Hahn','https://opengameart.org/content/spell-animation-spritesheets'),
}
def get(url,limit=LIMIT):
    for n in range(3):
        try:
            req=urllib.request.Request(url,headers={'User-Agent':'EmberCellar VFX qualification','Accept':'*/*'})
            with urllib.request.urlopen(req,timeout=40) as resp:
                if urllib.parse.urlsplit(resp.url).scheme!='https': raise ValueError('Non-HTTPS redirect')
                data=resp.read(limit+1)
            if len(data)>limit: raise ValueError('Download exceeds size limit')
            return data
        except Exception:
            if n==2: raise
            time.sleep(2**n)
def inspect_zip(path):
    with zipfile.ZipFile(path) as z:
        members=[]; total=0
        for info in z.infolist():
            pure=pathlib.PurePosixPath(info.filename.replace('\\','/'))
            if pure.is_absolute() or '..' in pure.parts or ':' in pure.parts[0] or stat.S_ISLNK(info.external_attr>>16): raise ValueError('Unsafe member '+info.filename)
            total+=info.file_size
            if total>LIMIT*5 or info.file_size>LIMIT: raise ValueError('Archive size limit')
            if not info.is_dir():
                members.append({'path':info.filename,'bytes':info.file_size})
        return members
def probe(item):
    name,(url,license,author,page)=item
    row={'name':name,'url':url,'license':license,'author':author,'license_page':page}
    try:
        data=get(url)
        path=OUT/(name+'.zip')
        path.write_bytes(data)
        members=inspect_zip(path)
        row.update(sha256=hashlib.sha256(data).hexdigest(),bytes=len(data),members=members,status='downloaded_candidate')
        print(name, len(data), 'bytes', len(members),'files',flush=True)
    except Exception as e:
        row.update(status='unavailable',error=str(e))
        (OUT/(name+'.zip')).unlink(missing_ok=True)
        print(name,'unavailable:',e,flush=True)
    return row
with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
    report=list(pool.map(probe,SOURCES.items()))
try:
    release=json.loads(get('https://api.github.com/repos/effekseer/EffekseerForGodot4/releases/tags/1.80.7',2*1024*1024))
    metadata={'tag':release['tag_name'],'page':release['html_url'],'assets':[{'name':a['name'],'url':a['browser_download_url'],'bytes':a['size'],'digest':a.get('digest')} for a in release['assets']]}
    print('Effekseer plugin',metadata,flush=True)
    (OUT/'effekseer-release.json').write_text(json.dumps(metadata,indent=2))
except Exception as e:
    (OUT/'effekseer-release.json').write_text(json.dumps({'error':str(e)}))
for name,url in [('binbun','https://binbun3d.itch.io/magic-projectiles-vfx'),('unity','https://unity.com/blog/engine-platform/free-vfx-image-sequences-flipbooks'),('slash','https://opengameart.org/content/high-resolution-slash-effects')]:
    try:
        data=get(url,4*1024*1024)
        (OUT/(name+'-source.html')).write_bytes(data)
        print(name,'source page retrieved',len(data),flush=True)
    except Exception as e:
        print(name,'page unavailable:',e,flush=True)
(OUT/'source-inventory.json').write_text(json.dumps(report,indent=2,ensure_ascii=False))
if not any(r['status']=='downloaded_candidate' for r in report):
    raise SystemExit('No licensed candidate archives retrieved')
