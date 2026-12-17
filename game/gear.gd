extends RefCounted
## The same item record is used on the floor, in the collection and after loading.

const Data = preload("res://game/gear_catalog.gd")
const Stats = preload("res://game/combat_stats.gd")
const Profile = preload("res://game/profile_file.gd")
const Gems = preload("res://game/gems.gd")
const SAVE := "user://equipment_v2.json"
const LEGACY := "user://equipment_v1.json"
const CAPACITY := 48
const PENDING_LIMIT := 192
const START_GEMS := ["soul_ember","rime_edge","vault_thunder","split","pierce","burst"]
const EMBER_CAP := 1_000_000_000
const RECYCLE := {"normal":1, "magic":3, "rare":7, "unique":18}
const MAX_ID := 1_000_000_000
const COUNTS := {"normal": [0,0], "magic": [1,1], "rare": [2,2], "unique": [0,0]}

var items: Array[Dictionary] = []
var equipped: Dictionary = {}
var next_id := 1
var changes: Dictionary = {}
var save_ok := true
var save_path := SAVE
var primary_valid := false
var legacy_path := LEGACY
var restored_legacy := false
var loaded := false
var unlocked: Array = START_GEMS.duplicate()
var pending: Array[Dictionary] = []
var ember_total := 0
var pity := 0
var floor_filter := 0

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

func generate(random: RandomNumberGenerator, level: int, forced := "", base_id := "", tier_bias := 0) -> Dictionary:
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
			for reroll in tier_bias:
				tier = maxi(tier, random.randi_range(1, level))
			var band := Data.affix_band(selected, tier)
			var value := snappedf(random.randf_range(band.x, band.y), 0.001)
			item.affixes.append({"id":selected,"tier":tier,"value":value})
			groups[Data.AFFIXES[selected][2]] = true
	if rarity == "unique":
		item["locked"] = true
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
	if not save_ok:
		items.pop_back()
	return save_ok

func worn(slot: String) -> Dictionary:
	return item_at(equipped.get(slot, 0))

func wear(id: int) -> bool:
	var item := item_at(id)
	if item.is_empty():
		return false
	var previous := equipped.duplicate()
	var slot: String = Data.BASES[item.base].slot
	if equipped.get(slot, 0) == id:
		equipped.erase(slot)
	else:
		equipped[slot] = id
	save()
	if not save_ok:
		equipped = previous
	rebuild()
	return save_ok

func protected_item(item: Dictionary) -> bool:
	return item.get("locked", false) or item.get("favorite", false) or item.id in equipped.values()

func discard(id: int) -> bool:
	for index in items.size():
		var item := items[index]
		if item.id != id or protected_item(item):
			continue
		var before := ember_total
		items.remove_at(index)
		ember_total = mini(EMBER_CAP, before + int(RECYCLE[item.rarity]))
		save()
		if not save_ok:
			items.insert(index, item)
			ember_total = before
		return save_ok
	return false

func toggle_flag(id: int, flag: String) -> void:
	var item := item_at(id)
	if item.is_empty() or flag not in ["favorite","locked"]:
		return
	var previous: bool = item.get(flag, false)
	item[flag] = not previous
	save()
	if not save_ok:
		item[flag] = previous

func add_embers(amount: int) -> bool:
	var before := ember_total
	ember_total = mini(EMBER_CAP, before + amount)
	save()
	if not save_ok:
		ember_total = before
	return save_ok

func set_filter(value: int) -> void:
	var before := floor_filter
	floor_filter = clampi(value, 0, 2)
	save()
	if not save_ok:
		floor_filter = before

func queue_reward(offer: Dictionary) -> bool:
	if pending.size() >= PENDING_LIMIT or not valid_offer(offer) or not find_offer(offer.id).is_empty():
		return false
	pending.append(offer)
	save()
	return true

func find_offer(id: int) -> Dictionary:
	for offer in pending:
		if offer.id == id:
			return offer
	return {}

func redeem(id: int) -> String:
	for i in pending.size():
		var offer := pending[i]
		if offer.id != id:
			continue
		var is_gear: bool = offer.kind == "gear"
		if is_gear and items.size() >= CAPACITY:
			return "full"
		var before := ember_total
		var duplicate: bool = not is_gear and offer.gem in unlocked
		if is_gear:
			items.append(offer.item)
		elif duplicate:
			ember_total = mini(EMBER_CAP, ember_total + 3)
		else:
			unlocked.append(offer.gem)
		pending.remove_at(i)
		save()
		if not save_ok:
			pending.insert(i, offer)
			ember_total = before
			if is_gear:
				items.pop_back()
			elif not duplicate:
				unlocked.pop_back()
			return "error"
		return "duplicate" if duplicate else "claimed"
	return "missing"

static func valid_offer(offer: Variant) -> bool:
	if not offer is Dictionary or not integer(offer.get("id"), 1, MAX_ID):
		return false
	if offer.get("kind") == "gear":
		return valid(offer.get("item")) and offer.item.id == offer.id
	return offer.get("kind") == "gem" and (offer.get("gem") in Gems.ACTIVE or Gems.SUPPORT.has(offer.get("gem")))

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
	save_ok = Profile.write(save_path, {"version":2, "items":items, "equipped":equipped, "next_id":next_id,
		"unlocked":unlocked, "pending":pending, "embers":ember_total, "pity":pity, "filter":floor_filter}, primary_valid)
	primary_valid = save_ok or (primary_valid and FileAccess.file_exists(save_path))

func restore() -> void:
	primary_valid = false
	loaded = false
	restored_legacy = false
	var paths := [save_path, save_path + ".bak"]
	if not legacy_path.is_empty() and (save_path == SAVE or legacy_path != LEGACY):
		paths.append_array([legacy_path, legacy_path + ".bak"])
	for path: String in paths:
		if path.is_empty() or not (restore_data(Profile.read_browser(path)) or restore_data(Profile.read(path))):
			continue
		primary_valid = path == save_path
		restored_legacy = path == legacy_path or path == legacy_path + ".bak"
		loaded = true
		return

func migrate(gem_legacy: bool) -> void:
	if restored_legacy or (not loaded and gem_legacy):
		unlocked = Gems.LEGACY_ACTIVE + Gems.LEGACY_SUPPORT
		save()

func remember_configured(presets: Array) -> void:
	var before := unlocked.size()
	for slots: Array in presets:
		for slot: Dictionary in slots:
			for id: String in [slot.active] + slot.supports:
				if not id.is_empty() and id not in unlocked:
					unlocked.append(id)
	if unlocked.size() != before:
		save()

func restore_data(raw: Variant) -> bool:
	if not raw is Dictionary or (raw.get("version") != 1 and raw.get("version") != 2) or not raw.get("items") is Array:
		return false
	if raw.items.size() > CAPACITY or not raw.get("equipped") is Dictionary:
		return false
	var restored: Array[Dictionary] = []
	var by_id := {}
	var latest := 0
	for row: Variant in raw.items:
		if not valid(row) or by_id.has(int(row.id)):
			return false
		var clean := normalize_item(row)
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
	var recovered: Array[Dictionary] = []
	var owned := START_GEMS.duplicate()
	if raw.version == 2:
		if not raw.get("pending") is Array or raw.pending.size() > PENDING_LIMIT or not raw.get("unlocked") is Array:
			return false
		for offer: Variant in raw.pending:
			if not valid_offer(offer) or by_id.has(int(offer.id)):
				return false
			var clean: Dictionary = offer.duplicate(true)
			clean.id = int(offer.id)
			if clean.kind == "gear":
				clean.item = normalize_item(clean.item)
			by_id[clean.id] = clean
			latest = maxi(latest, clean.id)
			recovered.append(clean)
		for id: Variant in raw.unlocked:
			if (id in Gems.ACTIVE or Gems.SUPPORT.has(id)) and id not in owned:
				owned.append(id)
	var next: Variant = raw.get("next_id")
	var embers: Variant = raw.get("embers", 0)
	var saved_pity: Variant = raw.get("pity", 0)
	var filter: Variant = raw.get("filter", 0)
	if not integer(next, latest + 1, MAX_ID) or not integer(embers, 0, EMBER_CAP) or not integer(saved_pity, 0, 17) or not integer(filter, 0, 2):
		return false
	items = restored
	equipped = loadout
	next_id = int(next)
	unlocked = owned
	pending = recovered
	ember_total = int(embers)
	pity = int(saved_pity)
	floor_filter = int(filter)
	rebuild()
	return true

static func normalize_item(raw: Dictionary) -> Dictionary:
	var item := raw.duplicate(true)
	item.id = int(item.id)
	item.level = int(item.level)
	if item.rarity == "unique" and not item.has("locked"):
		item.locked = true
	for row: Dictionary in item.affixes:
		row.tier = int(row.tier)
		var original := float(row.value)
		var rounded := snappedf(original, 0.001)
		row.value = rounded if absf(rounded - original) < 1e-10 else original
	return item

static func integer(value: Variant, low: int, high: int) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= low and value <= high and floorf(value) == value

static func valid(item: Variant) -> bool:
	if not item is Dictionary or not integer(item.get("id"), 1, MAX_ID) or not integer(item.get("level"), 1, 3):
		return false
	if not Data.BASES.has(item.get("base")) or not COUNTS.has(item.get("rarity")) or not item.get("affixes") is Array:
		return false
	for flag: String in ["favorite","locked"]:
		if item.has(flag) and not item[flag] is bool:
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
