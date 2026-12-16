extends RefCounted
## Damage packets are resolved once. The caller provides independent random rolls.

const Stats = preload("res://game/combat_stats.gd")

static func build(components: Dictionary, event: Dictionary, offense: Dictionary) -> Dictionary:
	var tags: Array = event.get("tags", [])
	var packet := {}
	var primary: StringName = event.get("element", &"physical")
	for kind: StringName in Stats.TYPES:
		var amount := maxf(0.0, Stats.number(components.get(kind, 0.0)))
		if kind == primary:
			if &"attack" in tags:
				amount += offense.get(&"attack_damage", 0.0)
			elif &"spell" in tags:
				amount += offense.get(&"spell_damage", 0.0)
		amount = maxf(0.0, amount + Stats.number(event.get("flat", {}).get(kind, 0.0)))
		if amount > 0.0:
			packet[kind] = amount
	packet = convert_damage(packet, event.get("conversions", []))
	var additive := Stats.number(event.get("increased", 0.0))
	var multiplicative := 1.0
	for factor in event.get("more", []):
		multiplicative = clampf(multiplicative * Stats.number(factor), 0.0, 100.0)
	for kind: StringName in packet:
		var bonus := Stats.number(event.get("increased_by_type", {}).get(kind, 0.0))
		packet[kind] = clampf(packet[kind] * maxf(0.0, 1.0 + additive + bonus) * multiplicative, 0.0, Stats.LIMIT)
	return packet

static func convert_damage(packet: Dictionary, conversions: Array) -> Dictionary:
	var output := {}
	for kind: StringName in packet:
		var portions := {}
		var total := 0.0
		for raw: Variant in conversions:
			if not raw is Dictionary or raw.get("from") != kind:
				continue
			var into: Variant = raw.get("to")
			if not into in Stats.TYPES or into == kind:
				continue
			var fraction := clampf(Stats.number(raw.get("fraction", 0.0)), 0.0, 1.0)
			portions[into] = portions.get(into, 0.0) + fraction
			total += fraction
		var value: float = packet[kind]
		output[kind] = output.get(kind, 0.0) + value * maxf(0.0, 1.0 - total)
		for into: StringName in portions:
			output[into] = output.get(into, 0.0) + value * portions[into] / maxf(1.0, total)
	return output

static func resolve(packet: Dictionary, offense: Dictionary, defense, dot: bool, rolls: Vector3, exposure: float = 0.0) -> Dictionary:
	var evaded: bool = not dot and rolls.x < defense.read(&"evasion")
	var critical: bool = not dot and not evaded and rolls.y < float(offense.get(&"critical", 0.0))
	var blocked: bool = not dot and not evaded and rolls.z < defense.read(&"block")
	var resolved := {}
	var total := 0.0
	if not evaded:
		var crit_scale: float = offense.get(&"critical_multiplier", 1.5) if critical else 1.0
		for kind: StringName in packet:
			var damage := float(packet[kind]) * crit_scale
			var pierce := clampf(float(offense.get(&"penetration", 0.0)) + float(offense.get(StringName("penetration_" + kind), 0.0)), 0.0, 1.0)
			if kind == &"physical":
				var armor: float = defense.read(&"armor") * (1.0 - pierce)
				damage *= 1.0 - minf(0.85, armor / maxf(1.0, armor + damage * 5.0))
			else:
				var resistance: float = defense.read(StringName("resist_" + kind))
				# Penetration removes positive protection; innate vulnerabilities are preserved.
				damage *= 1.0 - (maxf(0.0, resistance - pierce) if resistance > 0 else resistance)
			if blocked:
				damage *= 1.0 - float(defense.read(&"block_reduction"))
			damage *= 1.0 + clampf(exposure, 0.0, 0.50)
			resolved[kind] = damage
			total += damage
	return {"amount": clampf(total if dot else roundf(total), 0.0, Stats.LIMIT), "damage": resolved,
		"critical": critical, "blocked": blocked, "evaded": evaded}
