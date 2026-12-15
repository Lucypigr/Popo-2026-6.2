extends Node3D
## Shared cast, projectile and hit paths. Hit events carry context for later modifiers.

signal hit_resolved(target, amount: int, event: Dictionary)
signal actor_defeated(target, event: Dictionary)
signal cast_started(skill_id: String, source, direction: Vector2)

const Catalog = preload("res://game/catalog.gd")
const BOLT_LIMIT := 96
const EFFECT_LIMIT := 100
const NUMBER_LIMIT := 36

var arena: Node3D
var art: Node3D
var hero: Node3D
var cooldowns: Dictionary = {}
var bolts: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var numbers: Array[Dictionary] = []
var effect_index := 0
var number_index := 0
var cast_serial := 0
var high_quality := true
var last_chain_hits := 0
var hero_immune := false

func prepare(world_arena: Node3D, stage: Node3D) -> void:
	arena = world_arena
	art = stage
	for i in BOLT_LIMIT:
		var node: MeshInstance3D = art.piece(self, Vector3.ZERO, Vector3.ONE, Color.WHITE, "orb", true)
		node.hide()
		bolts.append({"node": node, "space": 0.0})
	for i in EFFECT_LIMIT:
		var node: MeshInstance3D = art.piece(self, Vector3.ZERO, Vector3.ONE, Color.WHITE, "block", true)
		node.hide()
		effects.append({"node":node, "life":0.0})
	for i in NUMBER_LIMIT:
		var node := Label3D.new()
		node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		node.font_size = 46
		node.outline_size = 12
		node.outline_modulate = Color("#211823")
		node.pixel_size = 0.010
		node.no_depth_test = true
		node.hide()
		add_child(node)
		numbers.append({"node":node, "life":0.0})

func reset(player: Node3D) -> void:
	hero = player
	cooldowns.clear()
	last_chain_hits = 0
	hero_immune = false
	for bolt in bolts:
		bolt.space = 0.0
		bolt.node.hide()
	for fx in effects:
		fx.life = 0.0
		fx.node.hide()
	for number in numbers:
		number.life = 0.0
		number.node.hide()

func cooldown(id: String) -> float:
	return cooldowns.get(id, 0.0)

func cast(id: String, aim: Vector2, manual: bool) -> bool:
	if not hero.alive or not Catalog.SKILLS.has(id) or cooldown(id) > 0.0:
		return false
	var spec: Dictionary = Catalog.SKILLS[id]
	var direction: Vector2 = aim.normalized() if manual else hero.facing
	if direction.is_zero_approx():
		direction = hero.facing
	if not manual:
		var auto_target: Node3D = nearest(hero.pos, spec.reach, {}, direction, false)
		if auto_target != null:
			direction = hero.pos.direction_to(auto_target.pos)
	var available := -1
	if spec.kind == &"projectile":
		available = find_bolt()
		if available < 0:
			return false
	cooldowns[id] = spec.cooldown
	hero.facing = direction
	hero.swish = 0.29
	cast_serial += 1
	var event := {"id": cast_serial, "skill": id, "element": spec.element, "tags": spec.tags}
	match spec.kind:
		&"arc":
			arc(spec, direction, event)
		&"projectile":
			launch(available, hero.pos, direction, spec.speed, spec.reach, spec.power, spec.color, true, event)
			spark(hero.pos + direction * 0.72, 1.0, spec.color, 0.13, 0.52)
		&"chain":
			chain(spec, direction, manual, event)
	cast_started.emit(id, hero, direction)
	return true

func arc(spec: Dictionary, direction: Vector2, event: Dictionary) -> void:
	var cutoff := cos(deg_to_rad(spec.arc * 0.5))
	for target: Node3D in arena.nearby(hero.pos, spec.reach):
		var offset: Vector2 = target.pos - hero.pos
		if (offset.length_squared() < 0.16 or offset.normalized().dot(direction) >= cutoff) and arena.line_clear(hero.pos, target.pos):
			damage(target, spec.power, event, spec.color)
	var slices := 12 if high_quality else 7
	var previous: Vector2 = hero.pos + direction.rotated(deg_to_rad(-spec.arc * 0.5)) * spec.reach
	for index in range(1, slices + 1):
		var angle := deg_to_rad(-spec.arc * 0.5 + spec.arc * index / slices)
		var endpoint: Vector2 = hero.pos + direction.rotated(angle) * spec.reach
		if arena.line_clear(hero.pos, endpoint):
			beam(previous, endpoint, 0.29, spec.color, 0.21, 0.145)
		previous = endpoint

func chain(spec: Dictionary, direction: Vector2, manual: bool, event: Dictionary) -> void:
	var visited := {}
	var point: Vector2 = hero.pos
	var power: float = spec.power
	last_chain_hits = 0
	for jump in spec.jumps:
		var target := nearest(point, spec.reach if jump == 0 else spec.jump_range, visited, direction, jump == 0 and manual)
		if target == null:
			if jump == 0:
				beam(point, point + direction * 1.9, 1.1, spec.color, 0.14, 0.10)
			break
		var target_point: Vector2 = target.pos
		visited[target.get_instance_id()] = true
		last_chain_hits += 1
		var pivot := (point + target_point) * 0.5 + point.direction_to(target_point).orthogonal() * (0.25 if jump % 2 == 0 else -0.25)
		beam(point, pivot, 1.02, spec.color, 0.26, 0.16)
		beam(pivot, target_point, 1.02, spec.color, 0.26, 0.16)
		damage(target, power, event, spec.color)
		point = target_point
		power *= spec.decay

func nearest(origin: Vector2, reach: float, visited: Dictionary, direction: Vector2, aimed: bool) -> Node3D:
	var selected: Node3D
	var best := INF
	for target: Node3D in arena.nearby(origin, reach):
		if visited.has(target.get_instance_id()):
			continue
		var offset: Vector2 = target.pos - origin
		var forward := offset.normalized().dot(direction)
		if aimed and forward < 0.63:
			continue
		var score := offset.length_squared() * (1.0 + (1.0 - forward) * 0.5 if aimed else 1.0)
		if score < best and arena.line_clear(origin, target.pos):
			best = score
			selected = target
	return selected

func enemy_shot(from: Vector2, direction: Vector2, power: float, id: String) -> void:
	var slot := find_bolt()
	if slot >= 0:
		launch(slot, from, direction, 9.5, 12.3, power, Color("#f18eb8"), false, {"id": -1, "skill": id, "element": &"shadow"})

func find_bolt() -> int:
	for index in bolts.size():
		if bolts[index].space <= 0.0:
			return index
	return -1

func launch(index: int, start: Vector2, direction: Vector2, speed: float, reach: float, power: float, color: Color, friendly: bool, event: Dictionary) -> void:
	var bolt := bolts[index]
	bolt.merge({"pos": start, "direction": direction, "speed": speed, "space": reach, "power": power, "color": color, "friendly": friendly, "event": event}, true)
	bolt.node.material_override = art.material(color, true)
	bolt.node.scale = Vector3(0.39, 0.29, 0.68) if friendly else Vector3(0.37, 0.35, 0.45)
	bolt.node.position = Vector3(start.x, 0.82, start.y)
	bolt.node.rotation.y = atan2(direction.x, direction.y)
	bolt.node.show()

func tick(delta: float) -> void:
	for id in cooldowns:
		cooldowns[id] = maxf(float(cooldowns[id]) - delta, 0.0)
	for bolt in bolts:
		if bolt.space <= 0.0:
			continue
		var previous: Vector2 = bolt.pos
		var distance := minf(bolt.speed * delta, bolt.space)
		var next: Vector2 = previous + bolt.direction * distance
		bolt.space -= distance
		if not arena.line_clear(previous, next, 0.08):
			spark(previous, 0.8, bolt.color, 0.17, 0.5)
			bolt.space = 0.0
		else:
			var candidates: Array = arena.nearby((previous + next) * 0.5, distance * 0.5 + 1.1) if bolt.friendly else [hero]
			var target: Node3D
			var first := INF
			for actor: Node3D in candidates:
				if not actor.alive:
					continue
				var on_segment := Geometry2D.get_closest_point_to_segment(actor.pos, previous, next)
				if on_segment.distance_squared_to(actor.pos) <= pow(actor.radius + 0.20, 2):
					var time := previous.distance_squared_to(on_segment)
					if time < first:
						first = time
						target = actor
			if target != null:
				damage(target, bolt.power, bolt.event, bolt.color)
				bolt.space = 0.0
			bolt.pos = next
			bolt.node.position = Vector3(next.x, 0.82, next.y)
		bolt.node.visible = bolt.space > 0.0

func animate(delta: float) -> void:
	for fx in effects:
		if fx.life <= 0.0:
			continue
		fx.life = maxf(fx.life - delta, 0.0)
		fx.node.visible = fx.life > 0.0
		if fx.node.visible:
			var ratio := 0.25 + 0.75 * float(fx.life) / float(fx.total)
			fx.node.scale = fx.size * Vector3(ratio, ratio, 1.0)
	for number in numbers:
		if number.life <= 0.0:
			continue
		number.life = maxf(number.life - delta, 0.0)
		number.node.visible = number.life > 0.0
		number.node.position.y += delta * 1.85
		number.node.modulate.a = clampf(number.life * 2.6, 0.0, 1.0)

func damage(target: Node3D, power: float, event: Dictionary, color: Color) -> void:
	if not target.alive or power <= 0 or (target == hero and hero_immune):
		return
	var amount := maxi(1, roundi(power))
	target.health = maxf(target.health - amount, 0.0)
	target.flash = 0.105
	spark(target.pos, 0.99, color, 0.17, 0.44 * float(target.spec.size))
	if high_quality or target == hero:
		var number := numbers[number_index]
		number_index = (number_index + 1) % NUMBER_LIMIT
		number.life = 0.64
		number.node.text = str(amount)
		number.node.modulate = color.lightened(0.34)
		number.node.position = Vector3(target.pos.x, 1.65 * float(target.spec.size), target.pos.y)
		number.node.show()
	hit_resolved.emit(target, amount, event)
	if target.health <= 0.0:
		target.alive = false
		target.windup = 0.0
		target.recovery = 0.0
		spark(target.pos, 0.31, color.lightened(0.20), 0.29, 1.21)
		actor_defeated.emit(target, event)

func beam(from: Vector2, to: Vector2, height: float, color: Color, life: float, width: float) -> void:
	var point := (from + to) * 0.5
	var fx := effect(point, height, color, life, Vector3(width, width, maxf(0.035, from.distance_to(to))), "block")
	var offset := to - from
	fx.rotation.y = atan2(offset.x, offset.y)

func spark(at: Vector2, height: float, color: Color, life: float, size: float) -> void:
	effect(at, height, color, life, Vector3.ONE * size, "orb")

func attack_warning(from: Vector2, direction: Vector2, reach: float, life: float) -> void:
	beam(from, from + direction * reach, 0.115, Color("#e47d60"), life, 0.18)

func effect(at: Vector2, height: float, color: Color, life: float, size: Vector3, kind: String) -> MeshInstance3D:
	var fx := effects[effect_index]
	effect_index = (effect_index + 1) % EFFECT_LIMIT
	fx.life = life
	fx.total = life
	fx.size = size
	fx.node.mesh = art.shape(kind)
	fx.node.material_override = art.material(color, true)
	fx.node.position = Vector3(at.x, height, at.y)
	fx.node.rotation = Vector3.ZERO
	fx.node.scale = size
	fx.node.show()
	return fx.node

func projectile_count() -> int:
	var count := 0
	for bolt in bolts:
		count += int(bolt.space > 0.0)
	return count
