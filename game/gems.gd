extends RefCounted
## Stable gem IDs; allocation and validation are separate from combat. Eight active gems are skill IDs.
const Catalog = preload("res://game/catalog.gd")
const Damage = preload("res://game/damage_rules.gd")
const LEGACY_ACTIVE := ["soul_ember","rime_edge","vault_thunder","corrosion_spear","earth_rend","ember_field","blade_storm","frost_nova"]
const ACTIVE := LEGACY_ACTIVE + ["edge_thrust","armor_hammer","return_blade","rift_slash","magma_star","crystal_arrow","storm_orb","venom_rain","bone_fan","flame_wall","static_domain","miasma","crystal_armor","bone_servant","ash_archer","soul_golem","earth_trap","frost_trap","venom_trap","burn_pillar","arc_monolith","ward_monolith"]
const ACTIVE_INFO := ["飛行火球，命中燃燒","寬扇形冰霜斬擊","閃電逐跳衰減","高速毒矛，疊加中毒","前方狹長地裂震波","定點火域持續六次脈衝","跟隨自身連續五次斬擊","自身周圍冰霜爆發"] + ["狹長直線穿刺，多敵命中","重擊使護甲降低四秒","迴旋刀刃去程與回程命中","沿可通行路線位移後掃擊","落點火星爆炸","高速冰箭穿刺首個目標","慢速雷球飛行中脈衝","遠距區域連續毒雨","扇形發射五枚骨刺","橫向火牆持續燃燒","貼近玩家週期電擊","中毒向附近敵人傳播","獲得護盾與五秒防禦","召喚近戰骸骨盟友","召喚遠距火箭盟友","召喚防禦支援盟友","敵人接近後震波引爆","引爆並短暫冰霜控場","引爆後持續毒霧","固定火柱自動發射火彈","自動逐跳雷弧","固定範圍持續護盾支援"]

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
	"returning": {"name":"折返","tags":[&"projectile"],"desc":"投射物耗盡後折返一次，回程可再命中","mana":1.25,"returning":true,"more":0.8},
	"homing": {"name":"追蹤","tags":[&"projectile"],"desc":"轉向鄰近未命中敵人，傷害 ×0.88","mana":1.2,"homing":true,"more":0.88},
	"comet_trail": {"name":"彗尾","tags":[&"projectile"],"desc":"飛行留下有限次範圍傷害","mana":1.3,"trail":true,"more":0.8},
	"volley": {"name":"齊射","tags":[&"projectile"],"desc":"追加兩枚平行飛彈，傷害 ×0.75","mana":1.3,"volley":true,"more":0.75},
	"far_shot": {"name":"遠擊","tags":[&"projectile"],"desc":"遠距傷害最高 ×1.45","mana":1.15,"far":true,"conflict":"distance"},
	"close_shot": {"name":"近擊","tags":[&"projectile"],"desc":"近距傷害最高 ×1.45","mana":1.15,"close":true,"conflict":"distance"},
	"concentrate": {"name":"集中","tags":[&"area"],"desc":"範圍 ×0.72，傷害 ×1.5","mana":1.2,"area":0.72,"more":1.5,"conflict":"area"},
	"concussion": {"name":"震盪","tags":[&"melee",&"area"],"desc":"命中造成短暫移動減速","mana":1.15,"concussion":true},
	"double_slash": {"name":"連斬","tags":[&"melee"],"desc":"延遲追加近戰斬擊，傷害 ×0.62","mana":1.3,"double_slash":true},
	"sweep": {"name":"掃掠","tags":[&"melee"],"desc":"擴大攻擊寬度及距離","mana":1.15,"area":1.25,"more":0.9},
	"ground_charge": {"name":"蓄地","tags":[&"area"],"desc":"延遲追加地面震波","mana":1.25,"ground_charge":true,"cooldown":1.15},
	"pulse": {"name":"脈動","tags":[&"duration",&"area"],"desc":"增加兩次場域脈衝","mana":1.25,"pulse":true},
	"fire_convert": {"name":"烈焰轉化","tags":[&"physical",&"cold",&"lightning",&"poison",&"fire"],"desc":"轉換60%原始傷害為火焰，附燃燒","mana":1.15,"convert":&"fire","conflict":"conversion"},
	"lightning_convert": {"name":"雷化","tags":[&"physical",&"cold",&"lightning",&"poison",&"fire"],"desc":"轉換60%原始傷害為雷電，附感電","mana":1.15,"convert":&"lightning","conflict":"conversion"},
	"poison_convert": {"name":"毒化","tags":[&"physical",&"cold",&"lightning",&"poison",&"fire"],"desc":"轉換60%原始傷害為毒素，附中毒","mana":1.15,"convert":&"poison","conflict":"conversion"},
	"burn_force": {"name":"燃勢","tags":[&"fire"],"desc":"燃燒強度提高65%","mana":1.15,"burn_amp":1.65},
	"frost_lock": {"name":"霜結","tags":[&"cold"],"desc":"延長冰緩與冰凍，冰緩更強","mana":1.15,"frost_amp":true},
	"shock_amp": {"name":"感電增幅","tags":[&"lightning"],"desc":"感電強度提高50%","mana":1.15,"shock_amp":1.5},
	"legion": {"name":"軍團","tags":[&"summon"],"desc":"每次召喚兩隻，技能上限加一","mana":1.45,"legion":true,"more":0.75},
	"swift_minion": {"name":"迅從","tags":[&"summon",&"totem"],"desc":"部署攻擊間隔 ×0.72","mana":1.3,"swift":true},
	"stalwart": {"name":"堅魂","tags":[&"summon",&"defense"],"desc":"護盾支援提高，存續延長","mana":1.2,"stalwart":true},
	"timed_blast": {"name":"定時引爆","tags":[&"trap"],"desc":"陷阱在2秒後自動爆炸","mana":1.2,"timed_blast":true},
	"trap_network": {"name":"佈網","tags":[&"trap"],"desc":"每次佈置兩個陷阱，傷害 ×0.8","mana":1.35,"network":true,"more":0.8},
	"persistent": {"name":"長駐","tags":[&"deploy",&"duration"],"desc":"部署持續時間 ×1.5，場域增加兩跳","mana":1.25,"persistent":true},
	"crit_cast": {"name":"暴擊觸發","tags":[&"attack",&"spell"],"desc":"暴擊時追加一次元素爆發","mana":1.3,"crit_cast":true},
	"retaliate": {"name":"受傷反擊","tags":[&"defense",&"melee"],"desc":"施放後五秒內受擊觸發反擊","mana":1.25,"retaliate":true},
	"kill_mana": {"name":"擊殺回能","tags":[&"attack",&"spell"],"desc":"直接或持續擊殺回復4點法力","mana":1.15,"kill_mana":true},
	"shield_charge": {"name":"護盾充能","tags":[&"defense",&"attack",&"spell"],"desc":"施放後獲得8點護盾，命中可充能","mana":1.25,"shield_charge":true},
}
const LEGACY_SUPPORT := ["split","pierce","chain","burst","wide","echo","erosion","ice","leech","aftershock","disaster","surge"]
const FIXTURES := [
	["soul_ember",["split","pierce","burst"]],
	["vault_thunder",["chain","echo"]],
	["corrosion_spear",["pierce","erosion"]],
	["rime_edge",["ice","aftershock"]],
	["earth_rend",["wide","disaster"]],
	["blade_storm",["leech","surge"]],
	["edge_thrust",["sweep","double_slash","leech"]],
	["crystal_arrow",["homing","far_shot","frost_lock"]],
	["bone_servant",["legion","swift_minion","persistent"]],
	["arc_monolith",["chain","swift_minion","persistent"]],
	["venom_trap",["timed_blast","trap_network","erosion"]],
	["armor_hammer",["concentrate","crit_cast","shield_charge"]],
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
var trial := false
var saved_presets: Array = []
var saved_current := 0

func _init() -> void:
	for i in 3:
		var slots := []
		for id in ACTIVE.slice(0,3):
			slots.append({"active":id,"supports":["","","",""],"links":[true,true,true,true]})
		presets.append(slots)
	rebuild()

func owns(id: String) -> bool:
	return trial or available.is_empty() or id in available

static func label(id: String) -> String:
	return Catalog.SKILLS[id].label if id in ACTIVE else SUPPORT[id].name

func slots() -> Array:
	return presets[current]

static func reason(active: String, support: String) -> String:
	if not ACTIVE.has(active) or not SUPPORT.has(support):
		return "未知寶石"
	var spec: Dictionary = Catalog.SKILLS[active]
	if SUPPORT[support].get("convert",&"") == spec.element:
		return "原生元素不需轉換"
	if support == "returning" and spec.get("returning",false):
		return "技能已內建折返"
	if spec.get("pulse",false) and support in ["pierce","chain"]:
		return "脈衝投射物不使用碰撞穿透連鎖"
	if spec.get("role","") == "guard" or spec.kind == &"ward":
		if not support in ["stalwart","persistent","retaliate","shield_charge"]:
			return "防禦技能不支援攻擊修飾"
	if spec.kind == &"deploy" and support in ["echo","double_slash","ground_charge","retaliate","sweep"]:
		return "部署技能不支援此衍生施放"
	if support == "pulse" and not spec.has("pulses") and not spec.get("pulse",false):
		return "需要脈衝技能"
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
	var conflicts := {}
	var rejected := {}
	# Resolve in stable support catalog order, independent of insertion order.
	for support in SUPPORT:
		for index in 4:
			if slot.supports[index] != support or not slot.links[index] or seen.has(support) or not reason(id,support).is_empty():
				continue
			seen[support] = true
			var data: Dictionary = SUPPORT[support]
			var group: String = data.get("conflict","conversion" if support == "ice" else "area" if support == "wide" else "")
			if not group.is_empty() and conflicts.has(group):
				rejected[support] = "與 " + label(conflicts[group]) + " 互斥"
				continue
			if not group.is_empty():
				conflicts[group] = support
			valid.append(support)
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
			if data.has("convert"):
				var element: StringName = data.convert
				if spec.element != element:
					mod.conversions.append({"from":spec.element,"to":element,"fraction":0.60})
				mod.ailments.append({"fire":&"burn","lightning":&"shock","poison":&"poison"}[String(element)])
			if data.has("pulse") and spec.has("pulses"):
				spec.pulses += 2
			if data.has("persistent"):
				if spec.get("pulse",false):
					spec.reach *= 1.35
				if spec.has("duration"):
					spec.duration *= 1.5
				if spec.has("pulses"):
					spec.pulses += 2
			if data.has("swift") and spec.has("deploy"):
				spec.interval *= 0.72
			if data.has("stalwart"):
				if spec.has("duration"):
					spec.duration *= 1.3
				if spec.has("ward"):
					spec.ward *= 1.5
			if data.has("legion"):
				spec.limit += 1
			if data.has("ice"):
				if spec.element != &"cold":
					mod.conversions.append({"from":spec.element,"to":&"cold","fraction":0.60})
				mod.increased_by_type[&"cold"] = 0.2
				mod.ailments = [&"chill",&"freeze"]
			for key in ["split","pierce","chain","burst","echo","poison","leech","aftershock","disaster","returning","homing","trail","volley","far","close","concussion","double_slash","ground_charge","pulse","burn_amp","frost_amp","shock_amp","legion","timed_blast","network","crit_cast","retaliate","kill_mana","shield_charge"]:
				if data.has(key):
					effects[key] = data[key]
			if data.has("chain") and (spec.kind == &"chain" or spec.get("role","") == "chain"):
				spec.jumps += data.chain
			break
	var estimate := 0.0
	for amount in Damage.build({spec.element:spec.power},{"element":spec.element,"tags":spec.tags,"more":mod.more,"conversions":mod.conversions,"increased_by_type":mod.increased_by_type},{}).values():
		estimate += float(amount)
	return {"spec":spec,"modifier":mod,"effects":effects,"valid":valid,"rejected":rejected,"estimate":estimate}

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

func load_fixture(slot_index: int, fixture_index: int) -> bool:
	if not trial or slot_index < 0 or slot_index >= 3 or fixture_index < 0 or fixture_index >= FIXTURES.size():
		return false
	var fixture: Array = FIXTURES[fixture_index]
	var rows := slots()
	for i in 3:
		if i != slot_index and rows[i].active == fixture[0]:
			rows[i] = rows[slot_index].duplicate(true)
	var supports := ["","","",""]
	for i in fixture[1].size():
		supports[i] = fixture[1][i]
	rows[slot_index] = {"active":fixture[0],"supports":supports,"links":[true,true,true,true]}
	changed()
	return true

func set_trial(enabled: bool) -> void:
	if enabled == trial:
		return
	if enabled:
		saved_presets = presets.duplicate(true)
		saved_current = current
	else:
		presets = saved_presets
		current = saved_current
		saved_presets = []
	trial = enabled
	rebuild()

func save() -> void:
	if trial:
		return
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
