extends RefCounted
## Attribute values are rebuilt only when base stats or the keyed modifier set changes.

const TYPES := [&"physical", &"fire", &"cold", &"lightning", &"poison"]
const LIMIT := 1_000_000.0
const DEFAULTS := {
	&"health": 1.0, &"mana": 0.0, &"attack_damage": 0.0, &"spell_damage": 0.0,
	&"attack_speed": 1.0, &"cast_speed": 1.0, &"move_speed": 1.0, &"critical": 0.0, &"critical_multiplier": 1.5,
	&"armor": 0.0, &"evasion": 0.0, &"block": 0.0, &"block_reduction": 0.65,
	&"shield": 0.0, &"life_steal": 0.0, &"life_regen": 0.0, &"mana_regen": 0.0,
	&"shield_regen": 0.0, &"penetration": 0.0, &"status_resist": 0.0, &"control_resist": 0.0,
}
const RANK_RESIST := {&"normal": 0.0, &"elite": 0.50, &"boss": 0.80}
const RATE_LIMITS := {
	&"critical": Vector2(0, 1), &"evasion": Vector2(0, 0.75), &"block": Vector2(0, 0.75),
	&"block_reduction": Vector2(0, 0.85), &"life_steal": Vector2(0, 0.30),
	&"penetration": Vector2(0, 1), &"status_resist": Vector2(0, 0.90), &"control_resist": Vector2(0, 0.95),
	&"attack_speed": Vector2(0.20, 5), &"cast_speed": Vector2(0.20, 5), &"move_speed": Vector2(0.50, 1.75),
	&"critical_multiplier": Vector2(1, 5),
}

var base: Dictionary = {}
var modifiers: Dictionary = {}
var values: Dictionary = {}
var rank: StringName = &"normal"
var immunities: Array = []

func configure(spec: Dictionary) -> void:
	base = spec.get("stats", {}).duplicate()
	base[&"health"] = base.get(&"health", spec.get("health", 1))
	rank = spec.get("rank", &"normal")
	immunities = spec.get("immunities", []).duplicate()
	modifiers.clear()
	rebuild()

func set_modifier(id: StringName, changes: Dictionary) -> void:
	if changes.is_empty():
		modifiers.erase(id)
	else:
		modifiers[id] = changes.duplicate(true)
	rebuild()

func read(id: StringName) -> float:
	return values.get(id, 0.0)

func rebuild() -> void:
	values.clear()
	var keys := DEFAULTS.duplicate()
	keys.merge(base, false)
	for changes: Dictionary in modifiers.values():
		keys.merge(changes, false)
	for id: StringName in keys:
		var fixed := number(base.get(id, DEFAULTS.get(id, 0.0)))
		var added := 0.0
		var more := 1.0
		for changes: Dictionary in modifiers.values():
			var rule: Dictionary = changes.get(id, {})
			fixed += number(rule.get("flat", 0.0))
			added += number(rule.get("increased", 0.0))
			more = clampf(more * number(rule.get("more", 1.0)), 0.0, 100.0)
		var bounds: Vector2 = RATE_LIMITS.get(id, Vector2(0.0, LIMIT))
		if str(id).begins_with("resist_"):
			bounds = Vector2(-0.75, 0.75)
		if str(id).begins_with("penetration_"):
			bounds = Vector2(0.0, 1.0)
		if id == &"health":
			bounds.x = 1.0
		values[id] = clampf(fixed * maxf(0.0, 1.0 + added) * more, bounds.x, bounds.y)
	values[&"control_resist"] = 1.0 - (1.0 - read(&"control_resist")) * (1.0 - float(RANK_RESIST.get(rank, 0.0)))

static func number(raw: Variant) -> float:
	if not (raw is float or raw is int):
		return 0.0
	var value := float(raw)
	return clampf(value, -LIMIT, LIMIT) if is_finite(value) else 0.0
