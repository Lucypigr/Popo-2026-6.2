"""Convert selected CC0 source effects with the official Linux editor, no asset scripts."""
import hashlib,json,os,pathlib,subprocess,zipfile,stat
root=pathlib.Path(os.environ["RUNNER_TEMP"])/"m082-convert"
root.mkdir(exist_ok=True)
out=pathlib.Path("build/m082-converted").resolve();out.mkdir(parents=True,exist_ok=True)
def fetch(url,dst,limit,digest):
    subprocess.run(["curl","--fail","--location","--retry","2","--max-time","120","--max-filesize",str(limit),"-o",str(dst),url],check=True)
    actual=hashlib.sha256(dst.read_bytes()).hexdigest()
    assert actual==digest,(dst.name,actual)
def unpack(archive,dest,limit,allowed=None):
    with zipfile.ZipFile(archive) as z:
        assert sum(x.file_size for x in z.infolist())<limit
        for info in z.infolist():
            rel=pathlib.PurePosixPath(info.filename)
            assert not rel.is_absolute() and ".." not in rel.parts and not stat.S_ISLNK(info.external_attr>>16)
            if info.is_dir() or (allowed and rel.suffix.lower() not in allowed):continue
            dst=dest.joinpath(*rel.parts);dst.parent.mkdir(parents=True,exist_ok=True);dst.write_bytes(z.read(info))
            if info.external_attr>>16&0o111:dst.chmod(0o755)
release=json.loads(subprocess.check_output(["gh","api","repos/effekseer/Effekseer/releases/tags/1807"]))
asset=next(a for a in release["assets"] if a["name"]=="Effekseer1.80.7Linux.zip")
assert asset["digest"].startswith("sha256:")
fetch(asset["browser_download_url"],root/"editor.zip",150_000_000,asset["digest"].split(":")[1])
unpack(root/"editor.zip",root/"editor",500_000_000)
editor=next(x for x in (root/"editor").rglob("Effekseer") if x.is_file())
editor.chmod(0o755)
packs=[
("magical-spiral","MAGICALxSPIRAL","6f0ca8de20cf88930811bf5e3dee83471e0ac76d06899cdcad7fe6a0cf54dda7",["Thunder1","Thunder2","Thunder3","Icicle1","IcicleBroken","Salamander1","Magic1_fire","Lance3","Attack_Impact"]),
("tktk01","tktk01","4eb95a35d5bb1d41ac3b95f5aac214e01a8bfad77a4daca044006e8c83717304",["Sword1","Sword3","Sword9","Fire1","Fire3","Dark1","Magic1"]),
("tktk02","tktk02","97b0ed533ef77031826269bd4b43da3aa3299f2d5440f76ca6ada8b6494438ac",["Spear1","Spear2","Sword1","Claw1","Fire1","Dark1"])]
records=[]
for pack,folder,digest,names in packs:
    url="https://effekseer.github.io/contributes/"+folder+".zip"
    archive=root/(pack+".zip");fetch(url,archive,50_000_000,digest)
    unpack(archive,out,100_000_000,{".efkproj",".png",".jpg",".dds",".tga",".efkmodel",".efkmat",".efkcurve",".wav",".ogg"})
    for name in names:
        source=out/folder/(name+".efkproj");target=source.with_suffix(".efkefc")
        proc=subprocess.run(["xvfb-run","-a",str(editor),"-cui","-in",str(source),"-o",str(target)],cwd=editor.parent,timeout=45,capture_output=True,text=True)
        if proc.returncode!=0 or not target.exists() or target.stat().st_size<32:
            print("CONVERT FAILED",source.name,proc.returncode,proc.stdout,proc.stderr,flush=True)
            if proc.returncode==134:
                raise RuntimeError("Editor process aborted; stop batch and inspect first full diagnostic")
            continue
        records.append({"source":str(source.relative_to(out)),"target":str(target.relative_to(out)),"sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"license":"CC0","source_url":url,"source_sha256":digest})
        print("CONVERTED",target.name,target.stat().st_size,flush=True)
    for proj in (out/folder).rglob("*.efkproj"):proj.unlink()
(out/"conversion-manifest.json").write_text(json.dumps(records,indent=2))
assert len(records)==sum(len(p[3]) for p in packs),f"Converted {len(records)} effects only"
