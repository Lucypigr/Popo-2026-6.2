"""Download verified sources for the native/web plugin pilot; never execute archive scripts."""
import concurrent.futures,hashlib,json,pathlib,urllib.request,zipfile,stat,time
OUT=pathlib.Path('build/m082-pilot-sources')
OUT.mkdir(parents=True,exist_ok=True)
SOURCES={
 'effekseer-plugin':('https://github.com/effekseer/EffekseerForGodot4/releases/download/1.80.7/EffekseerForGodot4-180_7.zip','581e02b4ad773df39674c6c5d57bc6c132adf6fe38ae60a75bf230f251d56fef','MIT'),
 'slash':('https://opengameart.org/sites/default/files/High%20res%20slashes_1.zip',None,'CC0'),
 'unity-explosion':('https://unity3d.com/files/labs/downloads/vfx/assets01/Explosion00/Explosion00-flipbooks.zip',None,'CC0'),
}
def fetch(item):
    name,(url,expected,license)=item
    row=dict(name=name,url=url,license=license)
    for attempt in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'EmberCellar VFX qualification'}),timeout=45) as r:
                data=r.read(52428801)
            if len(data)>52428800: raise ValueError('size limit')
            sha=hashlib.sha256(data).hexdigest()
            if expected and sha!=expected: raise ValueError('hash mismatch')
            p=OUT/(name+'.zip');p.write_bytes(data)
            with zipfile.ZipFile(p) as z:
                total=0
                for info in z.infolist():
                    q=pathlib.PurePosixPath(info.filename.replace('\\','/'))
                    if q.is_absolute() or '..' in q.parts or ':' in q.parts[0] or stat.S_ISLNK(info.external_attr>>16): raise ValueError('unsafe member')
                    total+=info.file_size
                    if total>300*1024*1024 or info.file_size>100*1024*1024: raise ValueError('uncompressed size limit')
                members=[{'path':i.filename,'bytes':i.file_size} for i in z.infolist() if not i.is_dir()]
            row.update(status='downloaded',sha256=sha,bytes=len(data),members=members)
            print(name,sha,len(data),len(members),flush=True)
            return row
        except Exception as e:
            (OUT/(name+'.zip')).unlink(missing_ok=True)
            row.update(status='unavailable',error=str(e))
            if attempt<2: time.sleep(2**attempt)
    print(name,row,flush=True);return row
with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
    report=list(pool.map(fetch,SOURCES.items()))
(OUT/'inventory.json').write_text(json.dumps(report,indent=2))
if not any(x['status']=='downloaded' for x in report): raise SystemExit('No sources retrieved')
