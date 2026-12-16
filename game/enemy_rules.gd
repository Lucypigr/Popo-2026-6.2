extends RefCounted
## Spawn tables and affixes are independent of the loot RNG and saved data.
const Catalog = preload("res://game/catalog.gd")
const NAMES := ["初探", "深窟", "絕境"]
const DIFFICULTIES := [
	{"elite":0.06,"strength":1.0,"health":1.0,"damage":1.0,"max":1},
	{"elite":0.22,"strength":1.12,"health":1.12,"damage":1.10,"max":1},
	{"elite":0.40,"strength":1.28,"health":1.25,"damage":1.20,"max":2},
]
const AFFIXES := {
	"frenzy":{"label":"狂襲","weight":14,"color":Color("#ff9b63")},
	"plated":{"label":"厚甲","weight":13,"color":Color("#b8c6de")},
	"ward":{"label":"元素壁壘","weight":12,"color":Color("#c6a3f5")},
	"renewal":{"label":"再生","weight":10,"color":Color("#a7e99a")},
	"plague":{"label":"疫霧","weight":9,"color":Color("#b4df62"),"interval":7.5,"warning":1.0,"radius":2.7,"element":&"poison","damage":8.0},
	"frost_ring":{"label":"冰環","weight":10,"color":Color("#82daff"),"interval":7.0,"warning":1.0,"radius":3.5,"element":&"cold","damage":17.0},
	"thunder_pulse":{"label":"雷脈","weight":10,"color":Color("#f9da7a"),"interval":7.2,"warning":1.15,"radius":2.5,"element":&"lightning","damage":19.0},
	"reinforce":{"label":"召援","weight":7,"color":Color("#e8a4bd"),"interval":8.5,"warning":1.2,"radius":2.0},
}
const HAZARDS := ["plague","frost_ring","thunder_pulse","reinforce"]
const ELEMENTS := [&"fire",&"cold",&"lightning",&"poison"]
const ELEMENT_NAMES := {&"fire":"火焰",&"cold":"冰霜",&"lightning":"閃電",&"poison":"毒素"}
const SUMMON_LIMIT := 2
const TOTAL_SUMMON_LIMIT := 8
const MAX_ZONES := 12

static func allowed(kind: String, chosen: Array, id: String) -> bool:
	if id not in AFFIXES or id in chosen:
		return false
	if kind == "grave_beast" and id == "plague":
		return false
	if kind == "bell_mender" and id in ["renewal","reinforce"]:
		return false
	if kind == "shield_guard" and id in ["plated","renewal"]:
		return false
	if id in HAZARDS and chosen.any(func(other): return other in HAZARDS):
		return false
	if (id == "renewal" and ("plated" in chosen or "ward" in chosen)) or (id in ["plated","ward"] and "renewal" in chosen):
		return false
	return true

static func roll_affixes(random: RandomNumberGenerator, kind: String, count: int) -> Array:
	var result := []
	for i in clampi(count,0,2):
		var options := []
		var total := 0
		for id in AFFIXES:
			if allowed(kind,result,id):
				options.append(id)
				total += int(AFFIXES[id].weight)
		if total == 0:
			break
		var pick := random.randi_range(1,total)
		for id in options:
			pick -= int(AFFIXES[id].weight)
			if pick <= 0:
				result.append(id)
				break
	return result

static func spec_for(kind: String, difficulty: int, affixes: Array, element: StringName = &"fire") -> Dictionary:
	var spec: Dictionary = Catalog.ENEMIES[kind].duplicate(true)
	var rule: Dictionary = DIFFICULTIES[clampi(difficulty,0,2)]
	var strength: float = rule.strength
	spec.health *= float(rule.health) * (1.28 if not affixes.is_empty() and kind != "cryptmaul" else 1.0)
	spec.damage *= float(rule.damage)
	if not affixes.is_empty():
		spec.rank = &"elite"
		if "frenzy" in affixes:
			spec.stats[&"move_speed"] = 1.0 + 0.22 * strength
			spec.stats[&"attack_speed"] = 1.0 + 0.30 * strength
			spec.stats[&"cast_speed"] = 1.0 + 0.26 * strength
		if "plated" in affixes:
			spec.stats[&"armor"] = spec.stats.get(&"armor",0.0) + 65.0 * strength
		if "ward" in affixes:
			var key := StringName("resist_" + element)
			spec.stats[key] = minf(0.70, float(spec.stats.get(key,0.0)) + 0.38 * strength)
	return spec

static func composition(wave: int, difficulty: int, index: int) -> String:
	# First wave includes all eight for variety; later/higher tiers have more coordinated pairs.
	var roster := ["cinderling","hexdrifter","bone_archer","shield_guard","cryptmaul","grave_beast","bell_mender","rift_assassin","cinderling","cinderling","hexdrifter","cinderling"]
	if wave >= 2:
		roster = ["shield_guard","bone_archer","rift_assassin","grave_beast","cryptmaul","bell_mender","cinderling","hexdrifter","cinderling","rift_assassin"]
	if difficulty > 0:
		roster = ["shield_guard","bell_mender","bone_archer","rift_assassin","grave_beast","cryptmaul","hexdrifter","cinderling","shield_guard","bone_archer","rift_assassin","grave_beast"]
	return roster[index % roster.size()]

static func label(kind: String, affixes: Array, element: StringName) -> String:
	var parts := PackedStringArray()
	for id in affixes:
		parts.append(AFFIXES[id].label + ("·" + ELEMENT_NAMES.get(element,"") if id == "ward" else ""))
	return str(Catalog.ENEMIES.get(kind,{}).get("label",kind)) + (" · " + "／".join(parts) if not parts.is_empty() else "")
