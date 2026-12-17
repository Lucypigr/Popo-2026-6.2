extends RefCounted
## A single update visits only afflicted actors. DoT entries retain attribution after source death.

const Actor = preload("res://game/actor.gd")
const Stats = preload("res://game/combat_stats.gd")
const TICK := 0.5
const IDS := [&"bleed", &"burn", &"chill", &"freeze", &"shock", &"poison"]
const RULES := {
	&"bleed": {"time": 3.0, "scale": 0.20, "cap": 3, "type": &"physical", "color": Color("#e85f69")},
	&"burn": {"time": 2.5, "scale": 0.35, "cap": 1, "type": &"fire", "color": Color("#ff8d4c")},
	&"chill": {"time": 2.0, "scale": 0.0, "cap": 1, "type": &"cold", "color": Color("#a1defa")},
	&"freeze": {"time": 0.90, "scale": 0.0, "cap": 1, "type": &"cold", "color": Color("#c1eeff")},
	&"shock": {"time": 2.2, "scale": 0.0, "cap": 1, "type": &"lightning", "color": Color("#f7d383")},
	&"poison": {"time": 3.5, "scale": 0.22, "cap": 5, "type": &"poison", "color": Color("#a5df77")},
}
var active: Dictionary = {}

func apply(target: Actor, id: StringName, strength: float, cause: Dictionary) -> bool:
	if not target.alive or not RULES.has(id) or id in target.stats.immunities or strength <= 0.0:
		return false
	var rule: Dictionary = RULES[id]
	var resist := target.stats.read(&"status_resist")
	var control := target.stats.read(&"control_resist") if id in [&"chill", &"freeze"] else 0.0
	var duration: float = rule.time * (1.0 - resist) * (1.0 - control)
	if id in [&"chill",&"freeze"] and cause.get("gem",{}).has("frost_amp"):
		duration *= 1.35
	if duration < 0.08:
		return false
	var state: Dictionary = active.get(target, {})
	var stacks: Array = state.get(id, [])
	var entry := {"power": clampf(strength, 0.0, Stats.LIMIT) * (1.0 - resist) * (1.0 - control),
		"remaining": duration, "elapsed": 0.0, "cause": cause}
	if stacks.size() < int(rule.cap):
		stacks.append(entry)
	else:
		var weakest := 0
		for index in range(1, stacks.size()):
			if stacks[index].power < stacks[weakest].power:
				weakest = index
			elif stacks[index].power == stacks[weakest].power and stacks[index].remaining < stacks[weakest].remaining:
				weakest = index
		if stacks[weakest].power > entry.power:
			return false
		# Preserve the cadence when refreshing an existing effect.
		if int(rule.cap) == 1:
			entry.elapsed = stacks[weakest].elapsed
		stacks[weakest] = entry
	state[id] = stacks
	active[target] = state
	refresh_actor(target, state)
	return true

func refresh_actor(target: Actor, state: Dictionary) -> void:
	target.conditions.clear()
	for id: StringName in state:
		target.conditions[id] = state[id].size()
	var chill: Array = state.get(&"chill", [])
	var shock: Array = state.get(&"shock", [])
	target.move_factor = 0.0 if state.has(&"freeze") else 1.0 - (clampf(chill[0].power, 0.0, 0.55) if not chill.is_empty() else 0.0)
	target.exposure = clampf(shock[0].power, 0.0, 0.50) if not shock.is_empty() else 0.0

func tick(delta: float, apply_tick: Callable, expired: Callable) -> void:
	for target: Actor in active.keys():
		if not is_instance_valid(target) or not target.alive:
			active.erase(target)
			continue
		var state: Dictionary = active[target]
		for id: StringName in state.keys():
			var stacks: Array = state[id]
			var rule: Dictionary = RULES[id]
			for index in range(stacks.size() - 1, -1, -1):
				var entry: Dictionary = stacks[index]
				entry.elapsed += minf(entry.remaining, delta)
				entry.remaining = maxf(0.0, entry.remaining - delta)
				if float(rule.scale) > 0.0:
					while entry.elapsed + 0.00001 >= TICK:
						entry.elapsed -= TICK
						apply_tick.call(target, id, rule.type, entry.power * TICK, entry.cause)
						if not target.alive:
							break
					if not target.alive:
						break
					if entry.remaining <= 0.0 and entry.elapsed > 0.00001:
						apply_tick.call(target, id, rule.type, entry.power * entry.elapsed, entry.cause)
				if not target.alive:
					break
				if entry.remaining <= 0.0:
					stacks.remove_at(index)
			if not target.alive:
				break
			if stacks.is_empty():
				state.erase(id)
				expired.call(target, id)
		if not target.alive or state.is_empty():
			clear(target)
		else:
			refresh_actor(target, state)

func clear(target: Actor) -> void:
	active.erase(target)
	if is_instance_valid(target):
		refresh_actor(target, {})

func reset() -> void:
	for target: Actor in active.keys():
		clear(target)
