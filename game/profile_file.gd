extends RefCounted
## An interrupted replacement leaves the previous generation readable.

const JOURNAL := "popo-2026-6.2.profile/"
const MAX_BYTES := 262_144

static func read_browser(path: String) -> Variant:
	if not OS.has_feature("web") or not browser_path(path):
		return null
	var key := JSON.stringify(JOURNAL + path)
	var raw: Variant = JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+key+")}catch{return null}})()")
	return decode(raw) if raw is String and raw.length() <= MAX_BYTES else null

static func browser_path(path: String) -> bool:
	return path in ["user://equipment_v2.json","user://equipment_v2.json.bak",
		"user://gem_builds_v2.json","user://gem_builds_v2.json.bak"]

static func put_browser(path: String, encoded: String, backup_primary: bool) -> bool:
	if not OS.has_feature("web") or not browser_path(path):
		return false
	var key := JSON.stringify(JOURNAL + path)
	var contents := JSON.stringify(encoded)
	# localStorage commits before the event returns, even if IndexedDB is still flushing.
	var script := "(()=>{try{const k="+key+";const old=localStorage.getItem(k);"
	if backup_primary:
		script += "if(old!==null)localStorage.setItem(k+'.bak',old);"
	script += "localStorage.setItem(k,"+contents+");return true}catch{return false}})()"
	return JavaScriptBridge.eval(script) == true

static func read(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return null
	return decode(file.get_as_text())

static func decode(raw: String) -> Variant:
	var parser := JSON.new()
	return parser.data if parser.parse(raw) == OK else null

static func write(path: String, data: Dictionary, backup_primary: bool) -> bool:
	var encoded := JSON.stringify(data)
	var browser_saved := put_browser(path, encoded, backup_primary)
	return write_file(path, encoded, backup_primary) or browser_saved

static func write_file(path: String, encoded: String, backup_primary: bool) -> bool:
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(encoded)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return false
	var folder := DirAccess.open(path.get_base_dir())
	if folder == null:
		return false
	var name := path.get_file()
	if backup_primary and folder.file_exists(name) and folder.rename(name, name + ".bak") != OK:
		return false
	return folder.rename(name + ".new", name) == OK
