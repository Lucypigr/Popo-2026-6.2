extends RefCounted
## Test settings exist in this run only. The game has no persistent test writes.

const Actor = preload("res://game/actor.gd")
const Ailments = preload("res://game/ailments.gd")
const DUMMY := {"health": 100_000.0, "size": 1.2, "color": Color("#af7553"), "rank": &"normal"}
const ATTRIBUTES := [
	[&"attack_damage", "攻擊傷害", 5.0], [&"spell_damage", "法術傷害", 5.0],
	[&"attack_speed", "攻速", 0.15], [&"cast_speed", "施法速度", 0.15],
	[&"critical", "暴擊率", 0.25], [&"critical_multiplier", "暴擊倍率", 0.25],
	[&"armor", "護甲", 35.0], [&"resist_fire", "火焰抗性", 0.15],
	[&"resist_cold", "冰霜抗性", 0.15], [&"resist_lightning", "閃電抗性", 0.15],
	[&"resist_poison", "毒素抗性", 0.15], [&"evasion", "閃避率", 0.15],
	[&"block", "格擋率", 0.15], [&"shield", "護盾", 30.0],
	[&"penetration", "穿透", 0.15], [&"life_steal", "生命偷取", 0.05],
	[&"health", "最大生命", 20.0], [&"mana", "最大法力", 20.0],
	[&"life_regen", "生命恢復", 2.0], [&"mana_regen", "法力恢復", 2.0],
	[&"shield_regen", "護盾恢復", 3.0], [&"status_resist", "異常抗性", 0.15],
	[&"control_resist", "控場抗性", 0.15],
]
const RANKS := [&"normal", &"elite", &"boss"]
const RANK_NAMES := ["普通", "菁英", "首領"]
const AILMENT_NAMES := ["流血", "燃燒", "冰緩", "冰凍", "感電", "中毒"]
const DPS_WINDOW := 5.0
const MAX_SAMPLES := 256
var dummy: Actor
var stats_index := 0
var target_dummy := false
var rank := 0
var hero_mods: Dictionary = {}
var dummy_mods: Dictionary = {}
var hits: Array[Vector2] = []
var total := 0.0
var last_types: Dictionary = {}
var last_skill := ""
var last_supports: Array = []

func record(now: float, amount: float, event: Dictionary) -> void:
	if amount <= 0.0:
		return
	hits.append(Vector2(now, amount))
	total += amount
	last_types = event.get("damage", {})
	last_skill = str(event.get("skill",""))
	last_supports = event.get("support_ids",[]).duplicate()
	if hits.size() > MAX_SAMPLES:
		hits.pop_front()

func command(action: StringName, index: int, hero: Actor, combat) -> void:
	var target := dummy if target_dummy else hero
	match action:
		&"previous":
			stats_index = posmod(stats_index - 1, ATTRIBUTES.size())
		&"next":
			stats_index = posmod(stats_index + 1, ATTRIBUTES.size())
		&"target":
			target_dummy = not target_dummy
		&"adjust":
			var attribute: Array = ATTRIBUTES[stats_index]
			var mods := dummy_mods if target_dummy else hero_mods
			var id: StringName = attribute[0]
			var old := float(mods.get(id, {}).get("flat", 0.0))
			var value := float(target.stats.read(id))
			mods[id] = {"flat": old + float(attribute[2]) * index}
			target.stats.set_modifier(&"training", mods)
			if is_equal_approx(target.stats.read(id), value):
				mods[id] = {"flat": old}
				target.stats.set_modifier(&"training", mods)
			target.maximum = target.stats.read(&"health")
			target.health = minf(target.health, target.maximum)
			target.mana = minf(target.mana, target.stats.read(&"mana"))
			target.shield = minf(target.shield, target.stats.read(&"shield"))
		&"rank":
			rank = (rank + 1) % RANKS.size()
			dummy.stats.rank = RANKS[rank]
			dummy.stats.rebuild()
		&"ailment":
			if index >= 0 and index < Ailments.IDS.size():
				var id: StringName = Ailments.IDS[index]
				var event: Dictionary = combat.make_event(hero, "training_ailment", Ailments.RULES[id].type, [&"dot"])
				var strength := 14.0 if Ailments.RULES[id].scale > 0 else 0.45
				combat.apply_ailment(dummy, id, strength, event)
		&"refill":
			hero.refill()
			dummy.refill()
		&"cooldown":
			combat.cooldowns.clear()
		&"clear":
			hits.clear()
			total = 0.0
			last_types = {}
			last_skill = ""
			last_supports.clear()
			combat.ailments.clear(dummy)
			dummy.refill()
		&"impact":
			var frame: Dictionary = combat.make_event(null, "training_hit", &"physical", [&"attack", &"physical"])
			combat.damage(hero, 22.0, frame, Color("#e9bbcc"))

func display(now: float, hero: Actor) -> Dictionary:
	while not hits.is_empty() and now - hits[0].x > DPS_WINDOW:
		hits.pop_front()
	var sum := 0.0
	for sample in hits:
		sum += sample.y
	var target := dummy if target_dummy else hero
	var attribute: Array = ATTRIBUTES[stats_index]
	var id: StringName = attribute[0]
	var value: float = target.stats.read(id)
	return {"dps": sum / DPS_WINDOW, "total": total, "target": "木樁" if target_dummy else "角色",
		"attribute": attribute[1], "value": value, "rank": RANK_NAMES[rank],
		"types": last_types, "ailments": dummy.conditions.duplicate(), "last_skill":last_skill, "last_supports":last_supports}
