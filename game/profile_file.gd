extends RefCounted
## An interrupted replacement leaves the previous generation readable.

static func read(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 262_144:
		return null
	var parser := JSON.new()
	return parser.data if parser.parse(file.get_as_text()) == OK else null

static func write(path: String, data: Dictionary, backup_primary: bool) -> bool:
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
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
