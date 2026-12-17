extends RefCounted
## Shared flow/buckets; per-actor state, staggered decisions, and bounded telegraphs.
const Rules = preload("res://game/enemy_rules.gd")
const Actor = preload("res://game/actor.gd")
const WARNING_LIMIT := 24
var game
var warnings: Array[Dictionary] = []
var zones: Array[Dictionary] = []
var zone_pool: Array[MeshInstance3D] = []
var summon_total := 0
var diagnostics := {}

func prepare(dungeon) -> void:
	game = dungeon
	for i in WARNING_LIMIT:
		var node: MeshInstance3D = game.art.piece(game,Vector3.ZERO,Vector3.ONE,Color("#cf805e"),"disc",true)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		warnings.append({"node":node,"owner":null})
	for i in Rules.MAX_ZONES:
		var node: MeshInstance3D = game.art.piece(game,Vector3.ZERO,Vector3.ONE,Color("#81b54f"),"disc",true)
		node.material_override = game.art.material(Color(0.38,0.59,0.20,0.35),true)
		node.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		zone_pool.append(node)
	reset()

func reset() -> void:
	for entry in warnings:
		entry.owner = null
		entry.node.hide()
	zones.clear()
	for node in zone_pool:
		node.hide()
	summon_total = 0
	diagnostics = {}

func count(id: String) -> void:
	diagnostics[id] = int(diagnostics.get(id,0))+1

func reserve_warning(enemy: Actor, point: Vector2, radius: float, direction: Vector2, reach: float, color: Color) -> bool:
	# Avoid simultaneous unavoidable overlapping threats and rendering overload in giant packs.
	if game.combat.crowded:
		var active := 0
		for entry in warnings:
			active += int(entry.owner!=null)
		if active>=12:
			return false
	for entry in warnings:
		if entry.owner != null:
			continue
		entry.owner = enemy
		var node: MeshInstance3D = entry.node
		node.mesh = game.art.shape("disc" if radius > 0.0 else "block")
		node.material_override = game.art.material(Color(color,0.44),true)
		var mat: StandardMaterial3D = node.material_override
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var center := point if radius > 0.0 else point + direction*reach*0.5
		node.position = Vector3(center.x,0.09,center.y)
		node.rotation.y = 0.0 if radius > 0.0 else atan2(direction.x,direction.y)
		node.scale = Vector3(radius*2.0,0.025,radius*2.0) if radius > 0.0 else Vector3(0.48,0.035,reach)
		node.show()
		return true
	return false

func release_warning(enemy: Actor) -> void:
	for entry in warnings:
		if entry.owner == enemy:
			entry.owner = null
			entry.node.hide()

func step(delta: float) -> void:
	tick_zones(delta)
	# Spawn only after iterating, so new actors cannot change this frame's decision cadence.
	var initial: int = game.enemies.size()
	for i in initial:
		var enemy: Actor = game.enemies[i]
		if not enemy.alive or enemy.kind not in Rules.Catalog.ENEMIES:
			continue
		if game.layout != null and enemy.pos.distance_squared_to(game.hero.pos)>625.0:
			if enemy.windup>0.0 or enemy.dash_left>0.0 or not enemy.special_attack.is_empty():
				release_warning(enemy)
			enemy.windup = 0.0
			enemy.dash_left = 0.0
			enemy.special_attack = ""
			enemy.steering = Vector2.ZERO
			continue
		var spec := enemy.spec
		enemy.recover_resources(delta)
		enemy.recovery = maxf(enemy.recovery-delta,0.0)
		if enemy.buff_time > 0.0:
			enemy.buff_time -= delta
			if enemy.buff_time <= 0.0:
				enemy.stats.set_modifier(&"mender",{})
		if not enemy.affixes.is_empty():
			enemy.special_cooldown = maxf(0.0,enemy.special_cooldown-delta)
			if "renewal" in enemy.affixes:
				enemy.heal_clock += delta
				if enemy.heal_clock >= 3.5:
					enemy.heal_clock = 0.0
					var previous := enemy.health
					enemy.health = minf(enemy.maximum,enemy.health+enemy.maximum*0.055*enemy.elite_strength)
					if enemy.health > previous:
						count("renewal")
						game.combat.spark(enemy.pos,0.8,Rules.AFFIXES.renewal.color,0.38,0.48)
		if enemy.conditions.has(&"freeze"):
			enemy.windup = 0.0
			enemy.dash_left = 0.0
			enemy.special_attack = ""
			enemy.steering = Vector2.ZERO
			release_warning(enemy)
			continue
		if enemy.dash_left > 0.0:
			dash_step(enemy,delta)
			continue
		if enemy.windup > 0.0:
			enemy.windup = maxf(enemy.windup-delta,0.0)
			if enemy.windup <= 0.0:
				release_warning(enemy)
				if not enemy.special_attack.is_empty():
					resolve_affix(enemy)
				else:
					attack(enemy)
				if not game.hero.alive:
					return
			continue
		if (game.tick_id+i)%5 == 0:
			decide(enemy)
		enemy.pos = game.arena.move(enemy.pos, enemy.steering*float(spec.speed)*enemy.stats.read(&"move_speed")*delta*enemy.move_factor,enemy.radius)

func decide(enemy: Actor) -> void:
	var spec := enemy.spec
	var hero: Actor = game.hero
	var direct := enemy.pos.direction_to(hero.pos)
	var distance := enemy.pos.distance_to(hero.pos)
	var behavior: StringName = spec.behavior
	var ranged := behavior in [&"ranged",&"archer",&"support"]
	var in_range := distance <= float(spec.reach)
	var clear: bool = in_range and game.arena.line_clear(enemy.pos,hero.pos)
	var preferred := 5.2 if behavior == &"support" else 4.3 if behavior == &"archer" else 3.2
	if enemy.recovery <= 0.0 and clear and enemy.special_cooldown <= 0.0 and start_affix(enemy):
		return
	var ally: Actor
	if behavior == &"support" and enemy.recovery <= 0.0:
		ally = support_target(enemy)
	var can_attack := clear and (not ranged or distance >= preferred*0.70)
	if behavior == &"support":
		can_attack = ally != null or can_attack
	if enemy.recovery <= 0.0 and can_attack:
		var reach: float = spec.reach
		var warning_dir := direct
		if behavior == &"support" and ally != null:
			enemy.special_point = ally.pos
			warning_dir = enemy.pos.direction_to(ally.pos)
		else:
			enemy.special_point = hero.pos
		var needs_pool := behavior in [&"archer",&"guard",&"beast",&"support",&"assassin"]
		var radius := 2.5 if behavior == &"beast" else 2.8 if behavior == &"support" and ally != null else 0.0
		var center := enemy.pos + direct*1.3 if behavior == &"beast" else enemy.special_point
		if not needs_pool or reserve_warning(enemy,center if radius > 0 else enemy.pos,radius,warning_dir,reach,Color("#a8d86d") if behavior == &"beast" else Color("#e9c677") if behavior == &"support" else Color("#ed8b75")):
			enemy.windup = float(spec.prep)
			enemy.strike_direction = warning_dir
			enemy.facing = warning_dir
			enemy.steering = Vector2.ZERO
			if not needs_pool:
				game.combat.attack_warning(enemy.pos,direct,minf(distance+0.5,reach),spec.prep)
			else:
				game.combat.media.play(&"enemy_warning")
			count(str(behavior)+"_warning")
			return
	var desired := Vector2.ZERO
	# Keep recovery meaningful; ranged retreat and sidestep instead of charging into melee.
	if ranged and clear and distance < preferred:
		desired = -direct
		if not game.arena.walkable(enemy.pos+desired*1.0,enemy.radius):
			var side := direct.orthogonal()
			desired = side if game.arena.walkable(enemy.pos+side,enemy.radius) else -side
	elif not clear or distance > float(spec.reach)*0.82:
		desired = game.arena.steer(enemy.pos,hero.pos)
	if behavior == &"guard" and distance > 2.0:
		for neighbor: Actor in game.arena.nearby(enemy.pos,5.0):
			if neighbor == enemy or neighbor.spec.get("behavior") not in [&"support",&"archer",&"ranged"]:
				continue
			var defend := neighbor.pos + neighbor.pos.direction_to(hero.pos)*1.8
			if game.arena.walkable(defend,enemy.radius) and game.arena.line_clear(enemy.pos,defend,enemy.radius):
				desired = enemy.pos.direction_to(defend) if enemy.pos.distance_to(defend)>0.65 else Vector2.ZERO
				break
	var separate := Vector2.ZERO
	for neighbor: Actor in game.arena.nearby(enemy.pos,1.6):
		if neighbor == enemy:
			continue
		var away := enemy.pos-neighbor.pos
		var spacing := enemy.radius+neighbor.radius+0.22
		var length := away.length()
		if length < spacing:
			separate += (away/length if length > 0.02 else Vector2.RIGHT.rotated(float(enemy.get_instance_id()%8)*TAU/8.0))*(spacing-length)
	enemy.steering = (desired+separate.limit_length(1.0)*0.90).limit_length(1.0)
	if clear:
		enemy.facing = direct
	elif not desired.is_zero_approx():
		enemy.facing = desired.normalized()

func support_target(enemy: Actor) -> Actor:
	var best: Actor
	var lowest := 0.88
	for neighbor: Actor in game.arena.nearby(enemy.pos,5.5):
		if neighbor == enemy or neighbor.summoned or neighbor.kind == "bell_mender" or not game.arena.line_clear(enemy.pos,neighbor.pos):
			continue
		var fraction := neighbor.health/neighbor.maximum
		if fraction < lowest:
			lowest = fraction
			best = neighbor
	return best

func attack(enemy: Actor) -> void:
	var spec := enemy.spec
	var behavior: StringName = spec.behavior
	var ranged := behavior in [&"ranged",&"archer",&"support"]
	enemy.recovery = maxf(0.65,float(spec.recover)/enemy.stats.read(&"cast_speed" if ranged else &"attack_speed"))
	enemy.swish = 0.36
	count(str(behavior)+"_attack")
	if behavior == &"support":
		var healed := 0
		for ally: Actor in game.arena.nearby(enemy.special_point,2.8):
			if ally == enemy or ally.kind == "bell_mender" or ally.summoned or not game.arena.line_clear(enemy.pos,ally.pos):
				continue
			if healed >= 3:
				break
			ally.health = minf(ally.maximum,ally.health+ally.maximum*0.12)
			ally.buff_time = 3.2
			ally.stats.set_modifier(&"mender",{&"attack_speed":{"increased":0.18},&"move_speed":{"increased":0.12},&"attack_damage":{"flat":3.0}})
			healed += 1
			game.combat.beam(enemy.pos,ally.pos,0.82,Color("#e9dc8c"),0.45,0.12)
		if healed > 0:
			count("support_heal")
			game.combat.media.play(&"enemy_bell")
			return
	if ranged:
		game.combat.enemy_shot(enemy.pos,enemy.strike_direction,spec.damage,enemy.kind,enemy)
		return
	if behavior == &"assassin":
		enemy.dash_left = 0.42
		enemy.dash_hit = false
		enemy.steering = enemy.strike_direction
		game.combat.media.play(&"enemy_dash")
		return
	if behavior == &"beast":
		var center := enemy.pos + enemy.strike_direction*1.3
		hit_area(enemy,center,2.1,spec.damage,&"poison",Color("#a6cf67"),[&"poison"],"beast_bite")
		add_zone(enemy,center,2.5,4.0,2)
		return
	var offset: Vector2 = game.hero.pos-enemy.pos
	var cutoff := 0.32 if behavior == &"heavy" else 0.57
	if offset.length() <= float(spec.reach)+0.32 and (offset.length_squared()<0.16 or offset.normalized().dot(enemy.strike_direction)>=cutoff) and game.arena.line_clear(enemy.pos,game.hero.pos):
		hit_hero(enemy,spec.damage,&"physical",Color("#ff7d77"),[],"melee")
	game.combat.spark(enemy.pos+enemy.strike_direction*float(spec.reach)*0.66,0.19,Color("#d18a68"),0.21,1.0 if behavior == &"heavy" else 0.56)

func dash_step(enemy: Actor, delta: float) -> void:
	var previous := enemy.pos
	enemy.dash_left = maxf(0.0,enemy.dash_left-delta)
	enemy.pos = game.arena.move(previous,enemy.strike_direction*14.0*delta*enemy.move_factor,enemy.radius)
	var hero: Actor = game.hero
	if not enemy.dash_hit and hero.pos.distance_to(Geometry2D.get_closest_point_to_segment(hero.pos,previous,enemy.pos)) <= hero.radius+enemy.radius+0.18 and game.arena.line_clear(enemy.pos,hero.pos):
		enemy.dash_hit = true
		hit_hero(enemy,enemy.spec.damage,&"physical",Color("#c5a4f2"),[],"dash_hit")
	if enemy.pos.distance_squared_to(previous)<0.00001:
		enemy.dash_left = 0.0
	if enemy.dash_left <= 0.0:
		enemy.steering = Vector2.ZERO
		enemy.recovery = maxf(enemy.recovery,0.85)

func start_affix(enemy: Actor) -> bool:
	for id in enemy.affixes:
		if id not in Rules.HAZARDS:
			continue
		if id == "reinforce" and (enemy.summon_count >= Rules.SUMMON_LIMIT or summon_total >= Rules.TOTAL_SUMMON_LIMIT or game.living >= 100):
			continue
		var rule: Dictionary = Rules.AFFIXES[id]
		var point: Vector2 = game.hero.pos if id == "thunder_pulse" or id == "plague" else enemy.pos
		if not reserve_warning(enemy,point,rule.radius,Vector2.ZERO,0.0,rule.color):
			return false
		enemy.special_attack = id
		enemy.special_point = point
		enemy.special_cooldown = rule.interval
		enemy.windup = rule.warning
		enemy.steering = Vector2.ZERO
		game.combat.media.play(&"enemy_warning")
		count(id+"_warning")
		return true
	return false

func resolve_affix(enemy: Actor) -> void:
	var id := enemy.special_attack
	enemy.special_attack = ""
	var rule: Dictionary = Rules.AFFIXES[id]
	enemy.recovery = 0.85
	enemy.swish = 0.3
	count(id)
	if id == "reinforce":
		summon(enemy)
	elif id == "plague":
		add_zone(enemy,enemy.special_point,rule.radius,rule.damage*enemy.elite_strength,3)
	else:
		var ailments := [&"chill"] if id == "frost_ring" else [&"shock"]
		hit_area(enemy,enemy.special_point,rule.radius,rule.damage*enemy.elite_strength,rule.element,rule.color,ailments,id+"_hit")
		game.combat.effect(enemy.special_point,0.12,rule.color,0.40,Vector3(rule.radius*2,0.035,rule.radius*2),"disc")
		game.combat.media.play(&"enemy_bell")

func summon(enemy: Actor) -> void:
	if enemy.summon_count >= Rules.SUMMON_LIMIT or summon_total >= Rules.TOTAL_SUMMON_LIMIT or game.living >= 100:
		return
	for i in 8:
		var point := enemy.pos+Vector2.from_angle(i*TAU/8.0)*1.7
		if not game.arena.walkable(point,0.48):
			continue
		if not game.arena.nearby(point,0.8).is_empty() or point.distance_to(game.hero.pos)<1.3:
			continue
		var child: Actor = game.create_enemy("cinderling",point,[],0,true)
		child.recovery = 1.0
		enemy.summon_count += 1
		summon_total += 1
		count("summoned")
		return

func add_zone(enemy: Actor, center: Vector2, radius: float, power: float, pulses: int) -> void:
	if zones.size() >= Rules.MAX_ZONES:
		return
	var event: Dictionary = game.combat.make_event(enemy,"enemy_poison_zone",&"poison",[&"spell",&"area",&"poison"])
	event["ailments"] = [&"poison"]
	var node: MeshInstance3D
	for candidate in zone_pool:
		if not candidate.visible:
			node = candidate
			break
	if node == null:
		return
	node.position = Vector3(center.x,0.10,center.y)
	node.scale = Vector3(radius*2,0.025,radius*2)
	node.show()
	zones.append({"center":center,"radius":radius,"power":power,"left":pulses,"due":0.55,"event":event,"node":node})
	count("poison_zone")

func tick_zones(delta: float) -> void:
	for i in range(zones.size()-1,-1,-1):
		var zone := zones[i]
		zone.due -= delta
		if zone.due > 0.0:
			continue
		zone.due = 0.85
		zone.left -= 1
		# Telegraph remains visible between bounded pulses; source snapshot remains valid if owner dies.
		game.combat.spark(zone.center,0.25,Color("#b2d469"),0.22,0.52)
		if game.hero.pos.distance_to(zone.center)<=zone.radius and game.arena.line_clear(zone.center,game.hero.pos):
			game.combat.damage(game.hero,zone.power,zone.event,Color("#a5dc67"))
			count("poison_pulse")
		if zone.left<=0:
			zone.node.hide()
			zones.remove_at(i)

func hit_area(enemy: Actor,center: Vector2,radius: float,power: float,element: StringName,color: Color,ailments: Array,id: String) -> void:
	if game.hero.pos.distance_to(center)<=radius and game.arena.line_clear(center,game.hero.pos):
		hit_hero(enemy,power,element,color,ailments,id)

func hit_hero(enemy: Actor,power: float,element: StringName,color: Color,ailments: Array,id: String) -> void:
	var event: Dictionary = game.combat.make_event(enemy,enemy.kind+":"+id,element,[&"attack",&"melee",element])
	event["ailments"]=ailments
	game.combat.publish(&"cast",event)
	game.combat.damage(game.hero,power,event,color)
	count(id)
