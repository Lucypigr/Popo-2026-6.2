"""Prepare isolated Effekseer test from official release and tagged example assets."""
import hashlib, json, os, pathlib, subprocess, zipfile
from install_web_template import read_range, VERSION
root=pathlib.Path(os.environ["RUNNER_TEMP"])/"m082-native"
root.mkdir(exist_ok=True)
def download(url,path,max_bytes):
    subprocess.run(["curl","--fail","--location","--retry","2","--max-time","90","--max-filesize",str(max_bytes),"-o",str(path),url],check=True)
plugin=root/"plugin.zip"
download("https://github.com/effekseer/EffekseerForGodot4/releases/download/1.80.7/EffekseerForGodot4-180_7.zip",plugin,52428800)
assert hashlib.sha256(plugin.read_bytes()).hexdigest()=="581e02b4ad773df39674c6c5d57bc6c132adf6fe38ae60a75bf230f251d56fef"
# The existing installer deliberately installs only the normal single-thread template.
# Isolate the two dlink templates; the ZIP's member CRC is verified by ZipFile.read.
home=pathlib.Path(os.environ.get("XDG_DATA_HOME",pathlib.Path.home()/".local/share"))
dest=home/"godot/export_templates"/VERSION
dest.mkdir(parents=True,exist_ok=True)
for variant in ["debug","release"]:
    name=f"web_dlink_nothreads_{variant}.zip"
    sparse=root/f"template-{variant}.tpz"
    first,last,total,tail=read_range("-65536",65536,"member=directory")
    with sparse.open("wb") as f:
        f.seek(first);f.write(tail)
    with zipfile.ZipFile(sparse) as z:
        entry=z.getinfo("templates/"+name)
    first,last,total2,chunk=read_range(f"{entry.header_offset}-{entry.header_offset+entry.compress_size+512}",40000000,f"member={entry.header_offset}")
    assert total==total2 and first==entry.header_offset
    with sparse.open("r+b") as f:
        f.seek(first);f.write(chunk)
    with zipfile.ZipFile(sparse) as z:
        payload=z.read(entry)
    (dest/name).write_bytes(payload)
    print("DLINK TEMPLATE",name,hashlib.sha256(payload).hexdigest(),flush=True)
    sparse.unlink()
p=root/"project";p.mkdir(exist_ok=True)
with zipfile.ZipFile(plugin) as z:
    for info in z.infolist():
        parts=pathlib.PurePosixPath(info.filename).parts
        if len(parts)<3 or parts[1]!="addons" or ".." in parts or info.is_dir():continue
        if "bin" in parts and not ("linux" in parts or "web" in parts):continue
        dst=p.joinpath(*parts[1:]);dst.parent.mkdir(parents=True,exist_ok=True);dst.write_bytes(z.read(info))
api="repos/effekseer/EffekseerForGodot4/git/trees/1.80.7?recursive=1"
tree=json.loads(subprocess.check_output(["gh","api",api]))["tree"]
samples=[r["path"] for r in tree if r["path"].lower().endswith(".efkefc")]
print("OFFICIAL SAMPLE PATHS",samples,flush=True)
assert samples,"No tagged .efkefc sample"
# Prefer a project sample of a fire/explosion; preserve relative directory and companion resources.
sample=next((s for s in samples if any(k in s.lower() for k in ["fire","explosion","laser"])),samples[0])
parent=str(pathlib.PurePosixPath(sample).parent)
for row in tree:
    path=row["path"]
    if row.get("type")!="blob" or not path.startswith(parent+"/") or pathlib.PurePosixPath(path).suffix.lower() not in {".efkefc",".png",".jpg",".dds",".efkmodel",".efkmat",".efkcurve",".wav",".ogg",".tga"}:continue
    if row.get("size",0)>20_000_000:continue
    dst=p/"sample"/pathlib.PurePosixPath(path).relative_to(parent);dst.parent.mkdir(parents=True,exist_ok=True)
    data=subprocess.check_output(["gh","api","repos/effekseer/EffekseerForGodot4/git/blobs/"+row["sha"],"-H","Accept: application/vnd.github.raw+json"])
    assert hashlib.sha1(("blob "+str(len(data))+"\0").encode()+data).hexdigest()==row["sha"]
    dst.write_bytes(data)
resource="res://sample/"+pathlib.PurePosixPath(sample).name
(p/"project.godot").write_text('''config_version=5
[application]
config/name="M082 Native Effekseer qualification"
run/main_scene="res://probe.tscn"
[editor_plugins]
enabled=PackedStringArray("res://addons/effekseer/plugin.cfg")
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
environment/defaults/default_clear_color=Color(0.025,0.025,0.025,1)
''')
(p/"probe.tscn").write_text('''[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://probe.gd" id="1"]
[node name="Probe" type="Node3D"]
script = ExtResource("1")
[node name="Camera3D" type="Camera3D" parent="."]
position = Vector3(0,0,8)
current = true
''')
(p/"probe.gd").write_text('''extends Node3D
var emitter: Node3D
var elapsed := 0.0
func _ready() -> void:
	assert(ClassDB.class_exists("EffekseerEmitter3D"))
	var effect := load("%s")
	assert(effect != null)
	emitter = ClassDB.instantiate("EffekseerEmitter3D")
	add_child(emitter)
	emitter.set("effect",effect)
	emitter.call("play")
	print("NATIVE_EFFECT_PLAY_REQUEST")
func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= 1.5:
		elapsed = 0
		emitter.call("play")
'''%resource)
(p/"export_presets.cfg").write_text('''[preset.0]
name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter=""
exclude_filter="web/*"
export_path="web/index.html"
[preset.0.options]
variant/extensions_support=true
variant/thread_support=false
''')
print("SELECTED",sample,resource)
