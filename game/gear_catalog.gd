extends RefCounted
## Stable base and affix IDs shared by generation, save validation and combat.

const SLOTS := ["weapon", "offhand", "body", "boots", "ring"]
const SLOT_LABELS := ["武器", "副手", "護甲", "足具", "戒指"]
const RARITIES := {
	"normal": ["普通", Color("#ded2be")], "magic": ["魔法", Color("#93c5f9")],
	"rare": ["稀有", Color("#f0cf81")], "unique": ["傳奇", Color("#f99c76")],
}
const BASES := {
	"cinder_sabre": {"name":"餘燼軍刀", "slot":"weapon", "icon":"blade", "stats":{&"attack_damage":7.0, &"attack_speed":0.06}},
	"vault_wand": {"name":"地窖法杖", "slot":"weapon", "icon":"wand", "stats":{&"spell_damage":8.0, &"mana":11.0}},
	"ash_buckler": {"name":"鑄灰圓盾", "slot":"offhand", "icon":"shield", "stats":{&"armor":14.0, &"block":0.08}},
	"ember_focus": {"name":"餘火法器", "slot":"offhand", "icon":"focus", "stats":{&"shield":12.0, &"shield_regen":2.2, &"mana_regen":1.1}},
	"iron_hauberk": {"name":"灰鐵鎖甲", "slot":"body", "icon":"armor", "stats":{&"health":22.0, &"armor":18.0}},
	"woven_robe": {"name":"織骨長袍", "slot":"body", "icon":"robe", "stats":{&"shield":24.0, &"shield_regen":3.2, &"resist_cold":0.08}},
	"scout_boots": {"name":"斥候皮靴", "slot":"boots", "icon":"boot", "stats":{&"move_speed":0.08, &"evasion":0.035}},
	"warden_greaves": {"name":"守窖脛甲", "slot":"boots", "icon":"greave", "stats":{&"armor":10.0, &"life_regen":1.3}},
	"coal_band": {"name":"煤晶指環", "slot":"ring", "icon":"ring", "stats":{&"resist_fire":0.10, &"mana":10.0}},
	"glass_signet": {"name":"霜玻印戒", "slot":"ring", "icon":"signet", "stats":{&"resist_cold":0.10, &"critical":0.03}},
}
const AFFIXES := {
	"keen": ["鋒利", "p", "power", ["weapon"], &"attack_damage", "flat", 3.0, 7.0],
	"arcane": ["聚魔", "p", "power", ["weapon","offhand"], &"spell_damage", "flat", 4.0, 8.0],
	"vital": ["健壯", "p", "resource", ["body","boots","ring"], &"health", "flat", 7.0, 15.0],
	"deep": ["深泉", "p", "resource", ["offhand","body","ring"], &"mana", "flat", 7.0, 15.0],
	"layered": ["厚鑄", "p", "guard", ["offhand","body","boots"], &"armor", "flat", 5.0, 12.0],
	"warded": ["結界", "p", "guard", ["offhand","body","ring"], &"shield", "flat", 7.0, 15.0],
	"precise": ["精準", "p", "critical", ["weapon","ring"], &"critical", "flat", 0.018, 0.040],
	"rending": ["裂心", "p", "critical", ["weapon","ring"], &"critical_multiplier", "flat", 0.10, 0.18],
	"slipping": ["輕身", "p", "guard", ["boots","body"], &"evasion", "flat", 0.025, 0.050],
	"bracing": ["架守", "p", "guard", ["offhand"], &"block", "flat", 0.035, 0.075],
	"swift": ["迅擊", "s", "tempo", ["weapon","ring"], &"attack_speed", "increased", 0.05, 0.10],
	"chant": ["速詠", "s", "tempo", ["weapon","offhand","ring"], &"cast_speed", "increased", 0.06, 0.11],
	"striding": ["飛步", "s", "tempo", ["boots"], &"move_speed", "increased", 0.04, 0.10],
	"renewal": ["回生", "s", "recovery", ["body","boots","ring"], &"life_regen", "flat", 0.65, 1.5],
	"flow": ["回湧", "s", "recovery", ["offhand","body","ring"], &"mana_regen", "flat", 0.55, 1.3],
	"siphon": ["汲命", "s", "recovery", ["weapon","ring"], &"life_steal", "flat", 0.02, 0.045],
	"fireward": ["抗焰", "s", "resist_fire", ["offhand","body","boots","ring"], &"resist_fire", "flat", 0.07, 0.13],
	"iceward": ["抗霜", "s", "resist_cold", ["offhand","body","boots","ring"], &"resist_cold", "flat", 0.07, 0.13],
	"voltward": ["抗雷", "s", "resist_lightning", ["offhand","body","boots","ring"], &"resist_lightning", "flat", 0.07, 0.13],
	"venomward": ["抗毒", "s", "resist_poison", ["offhand","body","boots","ring"], &"resist_poison", "flat", 0.07, 0.13],
	"piercing": ["破防", "s", "penetration", ["weapon","offhand"], &"penetration", "flat", 0.04, 0.08],
	"stout": ["鎮定", "s", "control", ["body","boots"], &"control_resist", "flat", 0.07, 0.13],
}
const UNIQUES := {
	"oath": {"name":"鍛火之誓", "base":"cinder_sabre", "stats":{&"life_steal":0.10, &"attack_damage":12.0, &"cast_speed":-0.12}, "description":"近戰汲血；施法速度降低"},
	"lantern": {"name":"葬火孤燈", "base":"ember_focus", "stats":{&"shield":28.0, &"shield_regen":6.0, &"cast_speed":0.18, &"health":-20.0}, "description":"護盾恢復與施法更快；犧牲生命"},
	"broken_seal": {"name":"裂庭印戒", "base":"glass_signet", "stats":{&"critical":0.13, &"critical_multiplier":0.28, &"resist_fire":-0.20}, "description":"提高暴擊與倍率；火焰抗性降低"},
}
const LABELS := {
	&"attack_damage":"攻擊傷害", &"spell_damage":"法術傷害", &"health":"最大生命", &"mana":"最大法力",
	&"armor":"護甲", &"shield":"護盾", &"shield_regen":"護盾恢復", &"life_regen":"生命恢復",
	&"mana_regen":"法力恢復", &"critical":"暴擊率", &"critical_multiplier":"暴擊倍率",
	&"attack_speed":"攻擊速度", &"cast_speed":"施法速度", &"move_speed":"移動速度",
	&"block":"格擋率", &"evasion":"閃避率", &"life_steal":"生命偷取", &"penetration":"穿透",
	&"resist_fire":"火焰抗性", &"resist_cold":"冰霜抗性", &"resist_lightning":"閃電抗性",
	&"resist_poison":"毒素抗性", &"control_resist":"控場抗性",
}
const RATES := [&"critical", &"critical_multiplier", &"attack_speed", &"cast_speed", &"move_speed",
	&"block", &"evasion", &"life_steal", &"penetration", &"resist_fire", &"resist_cold",
	&"resist_lightning", &"resist_poison", &"control_resist"]

static func affix_band(id: String, tier: int) -> Vector2:
	var row: Array = AFFIXES[id]
	var factor := 1.0 + 0.45 * (tier - 1)
	return Vector2(row[6], row[7]) * factor

static func label(item: Dictionary) -> String:
	if not item.get("unique", "").is_empty():
		return UNIQUES[item.unique].name
	return BASES[item.base].name

static func amount(stat: StringName, value: float) -> String:
	return "%+.1f%%" % (value * 100.0) if stat in RATES else "%+.1f" % value

static func gear_stats(item: Dictionary) -> Dictionary:
	var result := {}
	if item.is_empty():
		return result
	for stat: StringName in BASES[item.base].stats:
		result[stat] = {"flat": BASES[item.base].stats[stat]}
	if not item.unique.is_empty():
		var fixed: Dictionary = UNIQUES[item.unique].stats
		for stat: StringName in fixed:
			add(result, stat, "flat", fixed[stat])
	for row: Dictionary in item.affixes:
		var rule: Array = AFFIXES[row.id]
		add(result, rule[4], rule[5], row.value)
		if row.id == "warded":
			add(result, &"shield_regen", "flat", row.value * 0.15)
	return result

static func add(terms: Dictionary, stat: StringName, mode: String, value: float) -> void:
	if not terms.has(stat):
		terms[stat] = {}
	terms[stat][mode] = terms[stat].get(mode, 0.0) + value
