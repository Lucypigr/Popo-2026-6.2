extends RefCounted
## Stable gem IDs; allocation and validation are separate from combat. Eight active gems are skill IDs.
const Catalog = preload("res://game/catalog.gd")
const Damage = preload("res://game/damage_rules.gd")
const ACTIVE := ["soul_ember","rime_edge","vault_thunder","corrosion_spear","earth_rend","ember_field","blade_storm","frost_nova"]
const ACTIVE_INFO := ["飛行火球，命中燃燒","寬扇形冰霜斬擊","閃電逐跳衰減","高速毒矛，疊加中毒","前方狹長地裂震波","定點火域持續六次脈衝","跟隨自身連續五次斬擊","自身周圍冰霜爆發"]
const SUPPORT := {
	"split": {"name":"分裂","tags":[&"projectile"],"desc":"額外兩枚分叉投射物；每枚傷害 ×0.72","mana":1.3,"more":0.72,"split":2},
	"pierce": {"name":"穿透","tags":[&"projectile"],"desc":"額外穿過兩個敵人；傷害 ×0.90","mana":1.15,"more":0.90,"pierce":2},
	"chain": {"name":"連鎖","tags":[&"projectile",&"chain"],"desc":"追加兩跳，每跳傷害衰減","mana":1.25,"more":0.85,"chain":2},
	"burst": {"name":"爆裂","tags":[&"projectile"],"desc":"直接命中時小範圍爆炸；傷害 ×0.85","mana":1.3,"more":0.85,"burst":true},
	"wide": {"name":"擴域","tags":[&"area"],"desc":"範圍 ×1.35；傷害 ×0.85","mana":1.15,"more":0.85,"area":1.35},
	"echo": {"name":"迴響","tags":[&"spell"],"desc":"延遲再施放一次，回響傷害 ×0.65","mana":1.6,"cooldown":1.15,"echo":true},
	"erosion": {"name":"侵蝕","tags":[&"poison"],"desc":"中毒強度 ×1.65，另有 15% 毒素穿透","mana":1.2,"poison":1.65},
	"ice": {"name":"冰化","tags":[&"cold",&"physical",&"fire",&"lightning"],"desc":"60% 原始傷害轉冰；冰傷 +20%，冰緩與冰凍","mana":1.15,"ice":true},
	"leech": {"name":"汲血","tags":[&"attack"],"desc":"直接生命傷害偷取 12%；傷害 ×0.90","mana":1.1,"more":0.90,"leech":0.12},
	"aftershock": {"name":"餘震","tags":[&"area"],"desc":"命中後延遲局部震波，傷害為原本 45%","mana":1.25,"aftershock":true},
	"disaster": {"name":"災爆","tags":[&"area"],"desc":"擊殺時引爆周圍，傷害為原本 70%","mana":1.25,"disaster":true},
	"surge": {"name":"蓄勢","tags":[&"attack"],"desc":"傷害 ×1.55，冷卻 ×1.45","mana":1.2,"more":1.55,"cooldown":1.45},
}
const FIXTURES := [
	["soul_ember",["split","pierce","burst"]],
	["vault_thunder",["chain","echo"]],
	["corrosion_spear",["pierce","erosion"]],
	["rime_edge",["ice","aftershock"]],
	["earth_rend",["wide","disaster"]],
	["blade_storm",["leech","surge"]],
]
const Profile = preload("res://game/profile_file.gd")
const SAVE := "user://gem_builds_v2.json"
const LEGACY := "user://gem_builds_v1.json"
var presets: Array = []
var current := 0
var compiled: Dictionary = {}
var save_ok := true
var save_path := SAVE
var legacy_path := LEGACY
var primary_valid := false
var restored_legacy := false
var available: Array = []

func _init() -> void:
	for i in 3:
		var slots := []
		for id in ACTIVE.slice(0,3):
			slots.append({"active":id,"supports":["","","",""],"links":[true,true,true,true]})
		presets.append(slots)
	rebuild()

func owns(id: String) -> bool:
	return available.is_empty() or id in available

static func label(id: String) -> String:
	return Catalog.SKILLS[id].label if id in ACTIVE else SUPPORT[id].name

func slots() -> Array:
	return presets[current]

static func reason(active: String, support: String) -> String:
	if not ACTIVE.has(active) or not SUPPORT.has(support):
		return "未知寶石"
	for tag in SUPPORT[support].tags:
		if tag in Catalog.SKILLS[active].tags:
			return ""
	return "技能標籤不相容"

static func compile(slot: Dictionary) -> Dictionary:
	var id: String = slot.active
	var spec: Dictionary = Catalog.SKILLS[id].duplicate(true)
	var mod := {"more":[],"conversions":[],"ailments":[],"increased_by_type":{}}
	var effects := {}
	var valid := []
	var seen := {}
	# Resolve in stable support catalog order, independent of insertion order.
	for support in SUPPORT:
		for index in 4:
			if slot.supports[index] != support or not slot.links[index] or seen.has(support) or not reason(id,support).is_empty():
				continue
			seen[support] = true
			valid.append(support)
			var data: Dictionary = SUPPORT[support]
			spec.mana *= float(data.get("mana",1.0))
			spec.cooldown *= float(data.get("cooldown",1.0))
			if data.has("more"):
				mod.more.append(data.more)
			if data.has("area"):
				spec.reach *= data.area
				if spec.has("radius"):
					spec.radius *= data.area
				if spec.has("arc"):
					spec.arc = minf(180.0, spec.arc * data.area)
			if data.has("ice"):
				if spec.element != &"cold":
					mod.conversions.append({"from":spec.element,"to":&"cold","fraction":0.60})
				mod.increased_by_type[&"cold"] = 0.2
				mod.ailments = [&"chill",&"freeze"]
			for key in ["split","pierce","chain","burst","echo","poison","leech","aftershock","disaster"]:
				if data.has(key):
					effects[key] = data[key]
			if data.has("chain") and spec.kind == &"chain":
				spec.jumps += data.chain
			break
	var estimate := 0.0
	for amount in Damage.build({spec.element:spec.power},{"element":spec.element,"tags":spec.tags,"more":mod.more,"conversions":mod.conversions,"increased_by_type":mod.increased_by_type},{}).values():
		estimate += float(amount)
	return {"spec":spec,"modifier":mod,"effects":effects,"valid":valid,"estimate":estimate}

func rebuild() -> void:
	compiled.clear()
	for slot in slots():
		compiled[slot.active] = compile(slot)

func change_active(index: int, id: String) -> bool:
	if not ACTIVE.has(id) or not owns(id) or index < 0 or index >= 3:
		return false
	for i in 3:
		if i != index and slots()[i].active == id:
			return false
	slots()[index].active = id
	changed()
	return true

func change_support(index: int, socket: int, id: String) -> bool:
	if index < 0 or index >= 3 or socket < 0 or socket >= 4 or (id != "" and (not SUPPORT.has(id) or not owns(id))):
		return false
	var slot: Dictionary = slots()[index]
	if id != "" and id in slot.supports and slot.supports[socket] != id:
		return false
	slot.supports[socket] = id
	changed()
	return true

func toggle_link(index: int, socket: int) -> void:
	slots()[index].links[socket] = not slots()[index].links[socket]
	changed()

func select(index: int) -> void:
	current = clampi(index,0,2)
	changed()

func changed() -> void:
	rebuild()
	save()

func save() -> void:
	save_ok = Profile.write(save_path, {"version":2,"current":current,"presets":presets}, primary_valid)
	primary_valid = save_ok or (primary_valid and FileAccess.file_exists(save_path))

func restore() -> void:
	var paths := [save_path, save_path + ".bak"]
	if not legacy_path.is_empty():
		paths.append_array([legacy_path, legacy_path + ".bak"])
	for path: String in paths:
		if not (restore_data(Profile.read_browser(path)) or restore_data(Profile.read(path))):
			continue
		primary_valid = path == save_path
		restored_legacy = path == legacy_path or path == legacy_path + ".bak"
		return

func restore_data(data: Variant) -> bool:
	if not data is Dictionary or (data.get("version") != 1 and data.get("version") != 2) or not data.get("presets") is Array or data.presets.size()!=3:
		return false
	var valid_presets := 0
	for p in 3:
		var rows: Variant = data.presets[p]
		if not rows is Array or rows.size()!=3:
			continue
		var used := []
		for i in 3:
			var row: Variant = rows[i]
			if not row is Dictionary or not ACTIVE.has(row.get("active")) or row.active in used or not row.get("supports") is Array or row.supports.size()!=4 or not row.get("links") is Array or row.links.size()!=4:
				break
			used.append(row.active)
		if used.size()!=3:
			continue
		valid_presets += 1
		for i in 3:
			var row: Dictionary = rows[i]
			var supports := ["","","",""]
			var links := [true,true,true,true]
			for j in 4:
				if SUPPORT.has(row.supports[j]) and not row.supports[j] in supports:
					supports[j] = row.supports[j]
				links[j] = row.links[j] == true
			presets[p][i] = {"active":row.active,"supports":supports,"links":links}
	var selected: Variant = data.get("current",0)
	current = clampi(int(selected),0,2) if selected is float or selected is int else 0
	rebuild()
	return valid_presets > 0

func apply(combat) -> void:
	combat.gem_builds = compiled.duplicate(true)
	for id in ACTIVE:
		combat.set_cast_modifier(id,&"gems",compiled[id].modifier if compiled.has(id) else {})
