extends RefCounted
## The same item record is used on the floor, in the collection and after loading.

const Data = preload("res://game/gear_catalog.gd")
const Stats = preload("res://game/combat_stats.gd")
const SAVE := "user://equipment_v1.json"
const CAPACITY := 30
const MAX_ID := 1_000_000_000
const COUNTS := {"normal": [0,0], "magic": [1,1], "rare": [2,2], "unique": [0,0]}

var items: Array[Dictionary] = []
var equipped: Dictionary = {}
var next_id := 1
var changes: Dictionary = {}
var save_ok := true
var save_path := SAVE
var primary_valid := false

func _init() -> void:
	starter_items()

func starter_items() -> void:
	items.clear()
	equipped.clear()
	changes.clear()
	next_id = 1
	var seeded := RandomNumberGenerator.new()
	seeded.seed = 40401
	for id: String in ["cinder_sabre", "vault_wand", "ash_buckler", "scout_boots"]:
		items.append(generate(seeded, 1, "normal", id))

static func draw_rarity(random: RandomNumberGenerator, level: int) -> String:
	var roll := random.randi_range(1, 100)
	if level >= 3 and roll <= 3:
		return "unique"
	if roll <= 12 + level * 3:
		return "rare"
	if roll <= 45 + level * 3:
		return "magic"
	return "normal"

func generate(random: RandomNumberGenerator, level: int, forced := "", base_id := "") -> Dictionary:
	var rarity := draw_rarity(random, level) if forced.is_empty() else forced
	var unique := ""
	if rarity == "unique":
		unique = str(choose(random, Data.UNIQUES.keys()))
		base_id = Data.UNIQUES[unique].base
	if base_id.is_empty():
		base_id = str(choose(random, Data.BASES.keys()))
	var item := {"id":next_id, "base":base_id, "rarity":rarity, "level":level, "affixes":[], "unique":unique}
	next_id += 1
	var groups := {}
	var slot: String = Data.BASES[base_id].slot
	for side in 2:
		var kind := "p" if side == 0 else "s"
		for i in int(COUNTS[rarity][side]):
			var pool: Array = []
			for id: String in Data.AFFIXES:
				var rule: Array = Data.AFFIXES[id]
				if kind == rule[1] and slot in rule[3] and not groups.has(rule[2]):
					pool.append(id)
			if pool.is_empty():
				break
			var selected: String = choose(random, pool)
			var tier := random.randi_range(1, level)
			var band := Data.affix_band(selected, tier)
			var value := snappedf(random.randf_range(band.x, band.y), 0.001)
			item.affixes.append({"id":selected,"tier":tier,"value":value})
			groups[Data.AFFIXES[selected][2]] = true
	return item

static func choose(random: RandomNumberGenerator, pool: Array) -> Variant:
	return pool[random.randi_range(0, pool.size() - 1)]

func item_at(id: int) -> Dictionary:
	for item in items:
		if item.id == id:
			return item
	return {}

func claim(item: Dictionary) -> bool:
	if items.size() >= CAPACITY or not item_at(item.id).is_empty():
		return false
	items.append(item)
	save()
	return true

func worn(slot: String) -> Dictionary:
	return item_at(equipped.get(slot, 0))

func wear(id: int) -> bool:
	var item := item_at(id)
	if item.is_empty():
		return false
	var slot: String = Data.BASES[item.base].slot
	if equipped.get(slot, 0) == id:
		equipped.erase(slot)
	else:
		equipped[slot] = id
	rebuild()
	save()
	return true

func discard(id: int) -> bool:
	if id in equipped.values():
		return false
	for index in items.size():
		if items[index].id == id:
			items.remove_at(index)
			save()
			return true
	return false

func rebuild() -> void:
	changes = compile(equipped)

func compile(loadout: Dictionary) -> Dictionary:
	var result := {}
	for slot: String in Data.SLOTS:
		var item := item_at(loadout.get(slot, 0))
		var contribution := Data.gear_stats(item)
		for stat: StringName in contribution:
			for mode: String in contribution[stat]:
				Data.add(result, stat, mode, contribution[stat][mode])
	return result

func preview(id: int, current: Stats) -> Array:
	var item := item_at(id)
	if item.is_empty() or current == null:
		return []
	var proposed := equipped.duplicate()
	var slot: String = Data.BASES[item.base].slot
	if proposed.get(slot, 0) == id:
		proposed.erase(slot)
	else:
		proposed[slot] = id
	var sample := Stats.new()
	sample.base = current.base.duplicate()
	sample.modifiers = current.modifiers.duplicate()
	sample.rank = current.rank
	sample.set_modifier(&"equipment", compile(proposed))
	var result := []
	for stat: StringName in Data.LABELS:
		var delta := sample.read(stat) - current.read(stat)
		if absf(delta) >= 0.0005:
			result.append([stat, delta])
	return result

func save() -> void:
	var target := save_path + ".new"
	var file := FileAccess.open(target, FileAccess.WRITE)
	save_ok = file != null
	if file == null:
		return
	file.store_string(JSON.stringify({"version":1, "items":items, "equipped":equipped, "next_id":next_id}))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		save_ok = false
		return
	var folder := DirAccess.open(save_path.get_base_dir())
	if folder == null:
		save_ok = false
		return
	var name := save_path.get_file()
	if primary_valid and folder.file_exists(name):
		if folder.rename(name, name + ".bak") != OK:
			save_ok = false
			return
	save_ok = folder.rename(name + ".new", name) == OK
	primary_valid = save_ok

func restore() -> void:
	primary_valid = false
	for path: String in [save_path, save_path + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var reader := FileAccess.open(path, FileAccess.READ)
		if reader == null or reader.get_length() > 65_536:
			continue
		var parser := JSON.new()
		if parser.parse(reader.get_as_text()) == OK and restore_data(parser.data):
			primary_valid = path == save_path
			return

func restore_data(raw: Variant) -> bool:
	if not raw is Dictionary or raw.get("version") != 1 or not raw.get("items") is Array:
		return false
	if raw.items.size() > CAPACITY or not raw.get("equipped") is Dictionary:
		return false
	var restored: Array[Dictionary] = []
	var by_id := {}
	var latest := 0
	for row: Variant in raw.items:
		if not valid(row) or by_id.has(int(row.id)):
			return false
		var clean: Dictionary = row.duplicate(true)
		clean.id = int(row.id)
		clean.level = int(row.level)
		by_id[clean.id] = clean
		restored.append(clean)
		latest = maxi(latest, clean.id)
	var loadout := {}
	for slot: String in Data.SLOTS:
		var id: Variant = raw.equipped.get(slot, 0)
		if id == 0:
			continue
		if not integer(id, 1, MAX_ID) or not by_id.has(int(id)) or Data.BASES[by_id[int(id)].base].slot != slot:
			return false
		loadout[slot] = int(id)
	var next: Variant = raw.get("next_id")
	if not integer(next, latest + 1, MAX_ID):
		return false
	items = restored
	equipped = loadout
	next_id = int(next)
	rebuild()
	return true

static func integer(value: Variant, low: int, high: int) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= low and value <= high and floorf(value) == value

static func valid(item: Variant) -> bool:
	if not item is Dictionary or not integer(item.get("id"), 1, MAX_ID) or not integer(item.get("level"), 1, 3):
		return false
	if not Data.BASES.has(item.get("base")) or not COUNTS.has(item.get("rarity")) or not item.get("affixes") is Array:
		return false
	var unique: Variant = item.get("unique")
	if item.rarity == "unique":
		return item.level == 3 and item.affixes.is_empty() and Data.UNIQUES.has(unique) and Data.UNIQUES[unique].base == item.base
	if unique != "" or item.affixes.size() > 4:
		return false
	var groups := {}
	var counts := [0,0]
	for row: Variant in item.affixes:
		if not row is Dictionary or not Data.AFFIXES.has(row.get("id")) or not integer(row.get("tier"), 1, item.level):
			return false
		var rule: Array = Data.AFFIXES[row.id]
		if groups.has(rule[2]) or not Data.BASES[item.base].slot in rule[3]:
			return false
		groups[rule[2]] = true
		counts[0 if rule[1] == "p" else 1] += 1
		var band := Data.affix_band(row.id, int(row.tier))
		var value: Variant = row.get("value")
		if not (value is float or value is int) or not is_finite(value) or value < band.x - 0.00051 or value > band.y + 0.00051:
			return false
	var caps: Array = COUNTS[item.rarity]
	return counts == caps
