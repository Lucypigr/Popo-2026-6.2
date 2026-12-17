extends Node3D
## Shared cast, projectile and hit paths. Hit events carry context for later modifiers.

signal hit_resolved(target, amount: float, event: Dictionary)
signal actor_defeated(target, event: Dictionary)
signal cast_started(skill_id: String, source, direction: Vector2)
signal combat_event(kind: StringName, event: Dictionary)

const Catalog = preload("res://game/catalog.gd")
const Actor = preload("res://game/actor.gd")
const Rules = preload("res://game/damage_rules.gd")
const Ailments = preload("res://game/ailments.gd")
const Context = preload("res://game/combat_context.gd")
const Media = preload("res://game/battle_media.gd")
const BOLT_LIMIT := 96
const EFFECT_LIMIT := 100
const NUMBER_LIMIT := 36
const PARTICLE_LIMIT := 16
const PARTICLE_TEXTURES := {
	&"physical": preload("res://assets/combat/particles/spark_01.png"),
	&"fire": preload("res://assets/combat/particles/flare_01.png"),
	&"cold": preload("res://assets/combat/particles/magic_01.png"),
	&"lightning": preload("res://assets/combat/particles/spark_01.png"),
	&"poison": preload("res://assets/combat/particles/smoke_01.png"),
}

var arena: Node3D
var art: Node3D
var hero: Actor
var ailments := Ailments.new()
var rng := RandomNumberGenerator.new()
var media: Media
var trigger_queue: Array[Dictionary] = []
var emitting := false
var clock := 0.0
var cast_modifiers: Dictionary = {}
var gem_builds: Dictionary = {}
var timed: Array[Dictionary] = []
const TIMED_LIMIT := 24
const DEPLOY_LIMITS := {"minion":6,"totem":3,"trap":8}
var deployed: Array[Dictionary] = []
var deploy_pool: Dictionary = {}
var wards: Dictionary = {}
var retaliation: Dictionary = {}
var sundered: Dictionary = {}
var deploy_serial := 0

var gem_diagnostics := {"hits":0,"triggers":0,"mana":0.0}
var crowded := false
var gem_hit_fx := 12
var gem_shape_fx := 3

func allow_gem_fx(event: Dictionary) -> bool:
	if not crowded or (event.get("gem",{}).is_empty() and not event.has("derived")):
		return true
	if gem_hit_fx <= 0:
		return false
	gem_hit_fx -= 1
	return true


var particles: Array[Dictionary] = []
var particle_index := 0
var probe_particle_count := 0
var cooldowns: Dictionary = {}
var cooldown_spans: Dictionary = {}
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
	media = Media.new()
	add_child(media)
	for i in BOLT_LIMIT:
		var node: MeshInstance3D = art.piece(self, Vector3.ZERO, Vector3.ONE, Color.WHITE, "orb", true)
		node.hide()
		bolts.append({"node": node, "space": 0.0})
	for i in EFFECT_LIMIT:
		var node: MeshInstance3D = art.piece(self, Vector3.ZERO, Vector3.ONE, Color.WHITE, "block", true)
		node.hide()
		effects.append({"node":node, "life":0.0})
	for i in PARTICLE_LIMIT:
		var sprite := Sprite3D.new()
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.shaded = false
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sprite.hide()
		add_child(sprite)
		particles.append({"node": sprite, "life": 0.0})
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

func reset(player: Actor) -> void:
	hero = player
	ailments.reset()
	trigger_queue.clear()
	cast_modifiers.clear()
	gem_builds.clear()
	timed.clear()
	for row in deployed:
		release_deploy(row.node)
	deployed.clear()
	for target in sundered:
		if is_instance_valid(target):
			target.stats.set_modifier(&"m08_sunder",{})
	sundered.clear()
	wards.clear()
	retaliation.clear()
	hero.stats.set_modifier(&"m08_ward",{})
	hero.stats.set_modifier(&"m08_shield",{})
	gem_diagnostics = {"hits":0,"triggers":0,"mana":0.0}
	for entry in particles:
		entry.life = 0.0
		entry.node.hide()
	rng.seed = 19127
	clock = 0.0
	probe_particle_count = 0
	cooldowns.clear()
	cooldown_spans.clear()
	last_chain_hits = 0
	hero_immune = false
	for bolt in bolts:
		bolt.space = 0.0
		bolt.erase("event")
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
	if emitting:
		return false
	return cast_internal(id, aim, manual, Context.new(), 0)

func cast_internal(id: String, aim: Vector2, manual: bool, context: Context, depth: int) -> bool:
	if not hero.alive or hero.conditions.has(&"freeze") or not Catalog.SKILLS.has(id) or cooldown(id) > 0.0:
		return false
	var spec: Dictionary = gem_builds.get(id, {}).get("spec", Catalog.SKILLS[id])
	if hero.mana < float(spec.mana):
		return false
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
	var tempo := hero.stats.read(&"attack_speed" if &"attack" in spec.tags else &"cast_speed")
	cooldowns[id] = maxf(0.08, float(spec.cooldown) / tempo)
	cooldown_spans[id] = cooldowns[id]
	hero.mana -= float(spec.mana)
	gem_diagnostics.mana += float(spec.mana)
	hero.facing = direction
	hero.swish = 0.29 / tempo
	var event := make_event(hero, id, spec.element, spec.tags, context, depth)
	event["ailments"] = spec.ailments
	apply_cast_modifiers(id, event)
	event["cooldown"] = cooldowns[id]
	event["gem"] = gem_builds.get(id, {}).get("effects", {}).duplicate()
	event["support_ids"] = gem_builds.get(id, {}).get("valid", []).duplicate()
	event["spec"] = spec.duplicate(true)
	event["direction"] = direction
	event["origin"] = hero.pos
	event["power"] = spec.power
	event["offense"][&"life_steal"] = float(event.offense.get(&"life_steal",0.0)) + float(event.gem.get("leech",0.0))
	if event.gem.has("poison"):
		event.offense[&"penetration_poison"] = float(event.offense.get(&"penetration_poison",0.0)) + 0.15
	publish(&"cast", event)
	media.play(StringName(id) if media.clips.has(StringName(id)) else &"cast")
	element_burst(hero.pos + direction * 0.75, spec.element, spec.color, 0.70)
	execute_skill(spec, direction, manual, event, available)
	if spec.kind != &"deploy" and event.gem.has("split"):
		for sign_value in [-1,1]:
			request_trigger(event,id,direction.rotated(sign_value * 0.23),&"split")
	if spec.kind != &"deploy" and event.gem.has("echo"):
		request_trigger(event,id,direction,&"echo",hero.pos)

	if event.gem.has("volley") and spec.kind != &"deploy":
		for side in [-1,1]:
			request_trigger(event,id,direction,&"volley",hero.pos+direction.orthogonal()*0.65*side)
	if event.gem.has("double_slash"):
		request_trigger(event,id,direction,&"double_slash",hero.pos)
	if event.gem.has("retaliate"):
		retaliation = {"event":event,"end":clock+5.0}
	if event.gem.has("shield_charge"):
		add_ward(8.0,3.0)
	cast_started.emit(id, hero, direction)
	return true

## A contributor owns one slot per skill. Calling again with the same ID replaces it.
func set_cast_modifier(skill: String, contributor: StringName, modifier: Dictionary) -> bool:
	if not Catalog.SKILLS.has(skill):
		return false
	var registered: Dictionary = cast_modifiers.get(skill, {})
	if modifier.is_empty():
		registered.erase(contributor)
	else:
		registered[contributor] = modifier.duplicate(true)
	cast_modifiers[skill] = registered
	return true

func apply_cast_modifiers(skill: String, event: Dictionary) -> void:
	var registered: Dictionary = cast_modifiers.get(skill, {})
	if registered.is_empty():
		return
	var order := registered.keys()
	order.sort()
	event["tags"] = event.tags.duplicate()
	event["ailments"] = event.ailments.duplicate()
	for id in order:
		var edit: Dictionary = registered[id]
		for key in ["flat", "increased_by_type"]:
			var sum: Dictionary = event.get(key, {})
			for kind in edit.get(key, {}):
				sum[kind] = float(sum.get(kind, 0.0)) + float(edit[key][kind])
			event[key] = sum
		for key in ["more", "conversions"]:
			var entries: Array = event.get(key, [])
			entries.append_array(edit.get(key, []))
			event[key] = entries
		for key in ["tags", "ailments"]:
			for value in edit.get(key, []):
				if not value in event[key]:
					event[key].append(value)
		event["increased"] = float(event.get("increased", 0.0)) + float(edit.get("increased", 0.0))
		if edit.has("mix"):
			event["mix"] = edit.mix

func make_event(source: Actor, id: String, element: StringName, tags: Array, context: Context = null, depth: int = 0) -> Dictionary:
	cast_serial += 1
	return {"id": cast_serial, "skill": id, "element": element, "tags": tags, "source": source,
		"source_id": source.get_instance_id() if is_instance_valid(source) else 0,
		"source_kind": source.kind if is_instance_valid(source) else "",
		"offense": source.stats.values.duplicate() if is_instance_valid(source) else {},
		"context": context if context != null else Context.new(), "depth": depth}

func publish(kind: StringName, event: Dictionary) -> void:
	if not combat_event.has_connections():
		return
	var previous := emitting
	emitting = true
	combat_event.emit(kind, event.duplicate(true))
	emitting = previous

## M03 can subscribe to combat_event and request deferred casts using the originating result.
func request_trigger(event: Dictionary, skill: String, direction: Vector2, variant: StringName = &"", point: Vector2 = Vector2.ZERO) -> bool:
	var context := event.get("context") as Context
	var depth := int(event.get("depth", 0)) + 1
	if context == null or not is_instance_valid(hero) or event.get("source_id", -1) != hero.get_instance_id():
		return false
	if not Catalog.SKILLS.has(skill) or trigger_queue.size() >= Context.MAX_TRIGGERS:
		return false
	var key := skill if variant == &"" else skill + ":" + String(variant)
	var target_id := int(event.get("target_id", 0))
	if variant == &"split":
		target_id = -1 if direction.cross(event.direction) > 0 else -2
	elif variant == &"volley":
		target_id = -1 if direction.cross(point-event.origin) > 0 else -2
	if not context.reserve(hero.get_instance_id(), key, target_id, depth):
		return false
	trigger_queue.append({"id":skill,"direction":direction,"context":context,"depth":depth,"variant":variant,"event":event.duplicate(true),"point":point,"due":clock + (0.22 if variant in [&"echo",&"aftershock",&"double_slash",&"ground_charge"] else 0.0)})
	return true

func execute_skill(spec: Dictionary, direction: Vector2, manual: bool, event: Dictionary, available: int = -1) -> void:
	var origin: Vector2 = event.get("origin",hero.pos)
	match spec.kind:
		&"arc":
			arc(spec,direction,event)
		&"projectile":
			var slot := available if available >= 0 else find_bolt()
			if slot >= 0:
				launch(slot,origin,direction,spec.speed,spec.reach,spec.power,spec.color,true,event)
			if spec.has("fan") and not event.has("derived"):
				for i in range(1,int(spec.fan)):
					var sub := find_bolt()
					if sub < 0:
						break
					launch(sub,origin,direction.rotated((i-2.5)*0.23),spec.speed,spec.reach,spec.power,spec.color,true,event)
		&"dash":
			var initial := origin
			for i in ceili(float(spec.reach)/0.32):
				var step := origin+direction*0.32
				if not arena.line_clear(origin,step,hero.radius):
					break
				origin = step
			hero.pos = origin
			event.origin = initial
			var dash_spec := spec.duplicate()
			dash_spec.reach = maxf(2.5,initial.distance_to(origin)+1.4)
			arc(dash_spec,direction,event)
			beam(initial,origin,0.75,spec.color,0.3,0.55)
		&"impact":
			var at: Vector2 = clipped(origin,direction*spec.reach)
			if timed.size() < TIMED_LIMIT:
				timed.append({"event":event,"spec":spec,"center":at,"left":1,"next":clock+spec.delay})
				beam(at+Vector2(-1.4,-1.4),at,2.0,spec.color,spec.delay,0.3)
		&"ward":
			add_ward(spec.ward,spec.duration)
			wards["armor"] = clock+spec.duration
			hero.stats.set_modifier(&"m08_ward",{&"armor":{"flat":22.0},&"block":{"flat":0.12}})
			element_burst(hero.pos,&"cold",spec.color,1.8)
		&"deploy":
			deploy(spec,event,direction)
		&"chain":
			chain(spec,direction,manual,event)
		&"wave":
			arc(spec,direction,event)
			for i in (5 if high_quality else 3):
				var at: Vector2 = origin + direction * spec.reach * (i+1)/5.0
				if arena.line_clear(origin,at):
					var fx := effect(at,0.16,spec.color,0.32,Vector3(0.9,0.25,1.5),"spire")
					fx.rotation.y = atan2(direction.x,direction.y)
		&"nova":
			radial(origin,spec.radius,spec.power,event,spec.color,&"nova")
		&"field",&"spin":
			var center := origin
			if spec.kind == &"field":
				center = clipped(origin,direction * float(spec.get("placement",3.7)))
			if timed.size() < TIMED_LIMIT:
				timed.append({"event":event,"spec":spec,"center":center,"left":spec.pulses,"next":clock})

func clipped(origin: Vector2, offset: Vector2) -> Vector2:
	var point := origin
	var steps := maxi(1,ceili(offset.length()/0.30))
	for i in steps:
		var next := origin + offset*float(i+1)/steps
		if not arena.line_clear(point,next,0.28):
			break
		point = next
	return point

func add_ward(amount: float, duration: float) -> void:
	if not hero.alive:
		return
	var cap := minf(60.0, maxf(amount,float(wards.get("cap",0.0))))
	wards["cap"] = cap
	wards["end"] = clock+duration
	hero.stats.set_modifier(&"m08_shield",{&"shield":{"flat":cap}})
	hero.shield = minf(hero.stats.read(&"shield"),hero.shield+amount)

func tick_wards() -> void:
	if wards.has("end") and clock >= wards.end:
		hero.stats.set_modifier(&"m08_shield",{})
		hero.shield = minf(hero.shield,hero.stats.read(&"shield"))
		wards.erase("end")
		wards.erase("cap")
	if wards.has("armor") and clock >= wards.armor:
		hero.stats.set_modifier(&"m08_ward",{})
		wards.erase("armor")
	for target in sundered.keys():
		if not is_instance_valid(target):
			sundered.erase(target)
		elif clock >= sundered[target]:
			target.stats.set_modifier(&"m08_sunder",{})
			sundered.erase(target)
	if not retaliation.is_empty() and clock >= retaliation.end:
		retaliation.clear()

# Fixed-cap deployment pool. Each body is allocated at most once per concurrent role;
# inactive bodies are hidden, and no deployment owns enemy rewards or a separate damage path.
func release_deploy(node: Node3D) -> void:
	node.hide()
	# Hidden pooled animated allies must not keep advancing their skeletons.
	node.process_mode = Node.PROCESS_MODE_DISABLED

func acquire_deploy(spec: Dictionary) -> Node3D:
	var key: String = spec.deploy+":"+spec.role
	var pool: Array = deploy_pool.get(key,[])
	for node: Node3D in pool:
		if not node.visible:
			node.process_mode = Node.PROCESS_MODE_INHERIT
			node.show()
			return node
	var node: Node3D
	if spec.deploy == "minion":
		var ally := Actor.new()
		add_child(ally)
		var model := "cinderling" if spec.role == "melee" else "bone_archer" if spec.role == "ranged" else "shield_guard"
		ally.setup(art,model,{"health":1.0,"size":0.83,"color":Color("#9ed9b3")},hero.pos)
		art.piece(ally,Vector3(0,0.08,0),Vector3(1.45,0.045,1.45),Color("#65f4c4"),"disc",true)
		art.piece(ally,Vector3(0,2.1,0),Vector3(0.20,0.45,0.20),Color("#8ef9d6"),"spire",true)
		node = ally
	else:
		node = Node3D.new()
		add_child(node)
		var color: Color = spec.color
		art.piece(node,Vector3(0,0.08,0),Vector3(1.15,0.12,1.15),Color("#497c77"),"disc",true)
		if spec.deploy == "trap":
			art.piece(node,Vector3(0,0.21,0),Vector3(0.75,0.26,0.75),Color("#544952"))
			if spec.role == "cloud":
				art.piece(node,Vector3(0,0.52,0),Vector3(0.78,0.68,0.78),color,"orb",true)
			elif spec.role == "freeze":
				art.piece(node,Vector3(0,0.6,0),Vector3(0.5,0.95,0.5),color,"spire",true)
			else:
				art.piece(node,Vector3(0,0.43,0),Vector3(0.9,0.16,0.2),color)
				art.piece(node,Vector3(0,0.43,0),Vector3(0.2,0.16,0.9),color)
			for j in 4:
				var v := Vector2.from_angle(j*PI/2.0)*0.52
				art.piece(node,Vector3(v.x,0.36,v.y),Vector3(0.22,0.52,0.22),color,"spire",true)
		else:
			art.piece(node,Vector3(0,0.63,0),Vector3(0.55,1.2,0.55),Color("#655464"),"spire")
			if spec.role == "chain":
				art.piece(node,Vector3(0,1.44,0),Vector3(0.55,0.78,0.55),color,"spire",true)
			elif spec.role == "guard":
				art.piece(node,Vector3(0,1.22,0),Vector3(0.95,0.82,0.20),color,"block",true)
			else:
				art.piece(node,Vector3(0,1.44,0),Vector3(0.55,0.65,0.55),color,"orb",true)
			art.piece(node,Vector3(0,0.25,0),Vector3(0.95,0.20,0.95),color,"disc",true)
	pool.append(node)
	deploy_pool[key] = pool
	return node

func deploy(spec: Dictionary, event: Dictionary, direction: Vector2) -> void:
	if event.has("derived"):
		return
	var copies := 2 if event.gem.has("legion") or event.gem.has("network") else 1
	for i in copies:
		var type: String = spec.deploy
		var same: Array = []
		var group: Array = []
		for row in deployed:
			if row.spec.deploy == type:
				group.append(row)
				if row.event.skill == event.skill:
					same.append(row)
		var victims := same if same.size() >= int(spec.limit) else group if group.size() >= int(DEPLOY_LIMITS[type]) else []
		if not victims.is_empty():
			release_deploy(victims[0].node)
			deployed.erase(victims[0])
		var point := clipped(hero.pos,direction*(2.8 if type == "trap" else 1.7)+direction.orthogonal()*float(i)*1.25)
		var node := acquire_deploy(spec)
		node.position = Vector3(point.x,0,point.y)
		if node is Actor:
			node.pos = point
			node.facing = direction
		deploy_serial += 1
		deployed.append({"node":node,"spec":spec.duplicate(true),"event":event.duplicate(true),"pos":point,"end":clock+spec.duration,"next":clock+0.45,"born":clock,"serial":deploy_serial})
		element_burst(point,spec.element,spec.color,1.1)

func deploy_counts() -> Dictionary:
	var counts := {"minion":0,"totem":0,"trap":0}
	for row in deployed:
		counts[row.spec.deploy] += 1
	return counts

func tick_deployed(delta: float) -> void:
	for i in range(deployed.size()-1,-1,-1):
		var row := deployed[i]
		var spec: Dictionary = row.spec
		if not hero.alive or clock >= row.end:
			release_deploy(row.node)
			deployed.remove_at(i)
			continue
		var point: Vector2 = row.pos
		var is_minion: bool = spec.deploy == "minion"
		var target: Node3D = nearest(point,spec.reach,{},hero.facing,false) if clock >= row.get("seek",0.0) else row.get("target")
		if clock >= row.get("seek",0.0):
			row.target = target
			row.seek = clock+0.20
		if not is_instance_valid(target) or not target.alive:
			target = null
		if is_minion:
			var ally: Actor = row.node
			var desired := hero.pos+Vector2.from_angle(float(row.serial)*2.4)*1.5
			if target != null and spec.role != "guard":
				var dest: Vector2 = target.pos
				desired = dest if spec.role == "melee" else dest+dest.direction_to(point)*4.5
			var distance := point.distance_to(desired)
			var moving := distance > (1.45 if spec.role == "melee" and target != null else 0.65)
			if moving:
				var dir := point.direction_to(desired)
				var offset := dir*minf(distance,delta*5.0)
				ally.pos = arena.move(point,offset,0.32)
				if point.distance_squared_to(ally.pos) < 0.00001:
					ally.pos = arena.move(point,arena.steer(point,hero.pos)*delta*4.0,0.32)
				ally.facing = dir
			row.pos = ally.pos
			point = row.pos
			ally.sync_view(delta,moving,true)
		if not is_minion:
			row.node.scale.y = 1.0+0.08*sin(clock*5.0+float(row.serial))
		if clock < row.next:
			continue
		if spec.deploy == "trap":
			if clock-row.born < 0.45:
				continue
			if nearest(point,2.0,{},hero.facing,false) == null and not (row.event.gem.has("timed_blast") and clock-row.born >= 2.0):
				continue
			var event: Dictionary = row.event
			event.origin = point
			if spec.role == "cloud":
				if timed.size() < TIMED_LIMIT:
					var cloud := spec.duplicate()
					cloud.kind = &"field"
					cloud.interval = 0.55
					timed.append({"event":event,"spec":cloud,"center":point,"left":spec.pulses,"next":clock})
			else:
				radial(point,spec.radius,spec.power,event,spec.color,&"nova")
				if spec.role == "freeze":
					for foe in arena.nearby(point,spec.radius):
						if arena.line_clear(point,foe.pos):
							apply_ailment(foe,&"freeze",1.0,event)
			media.play(&"earth_rend")
			release_deploy(row.node)
			deployed.remove_at(i)
			continue
		row.next = clock+spec.interval
		# Normal periodic actions get a new root. Traps and all derivatives retain the cast root.
		var event: Dictionary = row.event.duplicate(true)
		event.context = Context.new()
		event.depth = 0
		cast_serial += 1
		event.id = cast_serial
		event.origin = point
		if spec.role == "guard":
			if point.distance_to(hero.pos) <= spec.reach:
				add_ward(spec.ward,2.8)
				beam(point,hero.pos,0.65,spec.color,0.28,0.12)
			continue
		if target == null or point.distance_to(target.pos) > (2.15 if spec.role == "melee" else spec.reach) or not arena.line_clear(point,target.pos):
			continue
		var dir: Vector2 = point.direction_to(target.pos)
		event.direction = dir
		publish(&"cast",event)
		if is_minion:
			row.node.swish = 0.32
			row.node.facing = dir
		if spec.role == "melee":
			damage(target,spec.power,event,spec.color)
			beam(point,target.pos,0.75,spec.color,0.19,0.23)
		elif spec.role == "chain":
			chain(spec,dir,false,event)
		else:
			var shot := spec.duplicate()
			shot.kind = &"projectile"
			event.spec = shot
			execute_skill(shot,dir,true,event)
			for variant in [&"split",&"volley"]:
				if event.gem.has(String(variant)):
					for side in [-1,1]:
						request_trigger(event,event.skill,dir.rotated(side*0.23),variant,point+dir.orthogonal()*side*0.6)
		media.play(&"corrosion_spear")

func radial(center: Vector2, radius: float, power: float, event: Dictionary, color: Color, style: StringName) -> void:
	for target: Node3D in arena.nearby(center,radius):
		if arena.line_clear(center,target.pos):
			if target.kind == "shield_guard":
				var impact := event.duplicate()
				impact["impact_origin"] = center
				damage(target,power,impact,color)
			else:
				damage(target,power,event,color)
	var derived := style in [&"burst",&"aftershock",&"disaster"]
	if crowded and derived:
		if gem_shape_fx <= 0:
			return
		gem_shape_fx -= 1
	var count := 5 if crowded and derived else 10 if high_quality else 6
	for i in count:
		var angle := i * TAU / count + (clock * 4.0 if style == &"spin" else 0.0)
		var dir := Vector2.from_angle(angle)
		var at := center + dir * radius
		if arena.line_clear(center,at):
			if style == &"spin":
				beam(center+dir*radius*0.48,at+dir.orthogonal()*0.75,0.65,color,0.21,0.15)
			elif style == &"nova":
				beam(center+dir*0.5,at,0.21,color,0.28,0.10)
			else:
				beam(at,center+dir.rotated(TAU/count)*radius,0.14,color,0.53 if style == &"field" else 0.24,0.14)
	if style == &"field":
		element_burst(center,&"fire",color,1.5)

func run_trigger(request: Dictionary) -> void:
	if request.variant == &"":
		cast_internal(request.id,request.direction,not request.direction.is_zero_approx(),request.context,request.depth)
		return
	if not hero.alive:
		return
	var event: Dictionary = request.event
	var spec: Dictionary = event.spec
	event["depth"] = request.depth
	event["derived"] = request.variant
	event["id"] = cast_serial + 1
	cast_serial += 1
	gem_diagnostics.triggers += 1
	# Echo/split retain projectile behavior, but never create further echoes/splits.
	if request.variant in [&"split",&"echo",&"volley",&"double_slash"]:
		if request.variant == &"echo":
			event["more"] = event.get("more",[]) + [0.65]
			event.origin = request.point
		elif request.variant == &"volley":
			event.origin = request.point
		elif request.variant == &"double_slash":
			event["more"] = event.get("more",[]) + [0.62]
			event.origin = hero.pos
		publish(&"trigger",event)
		execute_skill(spec,request.direction,true,event)
	else:
		event["gem"] = {}
		event["ailments"] = []
		event["more"] = event.get("more",[]) + [0.45 if request.variant == &"aftershock" else 0.70 if request.variant == &"disaster" else 0.5]
		publish(&"trigger",event)
		radial(request.point,2.3 if request.variant == &"disaster" else 1.8,maxf(12.0,event.get("hit_power",spec.power)) if request.variant == &"retaliate" else event.get("hit_power",spec.power),event,spec.color,request.variant)

func hit_supports(kind: StringName, target: Actor, event: Dictionary) -> void:
	if event.get("source_id",0) != hero.get_instance_id():
		return
	var gem: Dictionary = event.get("gem",{})
	if kind == &"kill" and gem.has("kill_mana"):
		hero.mana = minf(hero.stats.read(&"mana"),hero.mana+4.0)
	if event.get("dot",false):
		return
	if kind == &"hit":
		if gem.has("burst"):
			request_trigger(event,event.skill,event.direction,&"burst",target.pos)
		if gem.has("aftershock"):
			request_trigger(event,event.skill,event.direction,&"aftershock",target.pos)
		if gem.has("ground_charge"):
			request_trigger(event,event.skill,event.direction,&"ground_charge",target.pos)
		if gem.has("crit_cast") and event.get("critical",false):
			request_trigger(event,event.skill,event.direction,&"crit_cast",target.pos)
		if gem.has("concussion"):
			apply_ailment(target,&"chill",0.22,event)
		if gem.has("shield_charge") and event.context.reserve(hero.get_instance_id(),event.skill+":shield",0,int(event.depth)+1):
			add_ward(4.0,3.0)
		if event.get("spec",{}).get("armor_break",false) and target.alive:
			target.stats.set_modifier(&"m08_sunder",{&"armor":{"flat":-float(target.stats.base.get(&"armor",0.0))*0.4}})
			sundered[target] = clock+4.0
		if event.get("spec",{}).get("spread",false) and not event.has("derived"):
			for other in arena.nearby(target.pos,3.0):
				if other != target and arena.line_clear(target.pos,other.pos):
					if not event.context.reserve(hero.get_instance_id(),event.skill+":spread",other.get_instance_id(),int(event.depth)+1):
						continue
					var child := event.duplicate()
					child.depth = int(event.depth)+1
					child.derived = &"spread"
					apply_ailment(other,&"poison",float(event.power)*0.18,child)
					gem_diagnostics.triggers += 1
	elif kind == &"kill" and gem.has("disaster"):
		request_trigger(event,event.skill,event.direction,&"disaster",target.pos)

func arc(spec: Dictionary, direction: Vector2, event: Dictionary) -> void:
	var origin: Vector2 = event.get("origin",hero.pos)
	var cutoff := cos(deg_to_rad(spec.arc * 0.5))
	for target: Node3D in arena.nearby(origin, spec.reach):
		var offset: Vector2 = target.pos - origin
		if (offset.length_squared() < 0.16 or offset.normalized().dot(direction) >= cutoff) and arena.line_clear(origin, target.pos):
			damage(target, spec.power, event, spec.color)
	var slices := 12 if high_quality else 7
	var previous: Vector2 = origin + direction.rotated(deg_to_rad(-spec.arc * 0.5)) * spec.reach
	for index in range(1, slices + 1):
		var angle := deg_to_rad(-spec.arc * 0.5 + spec.arc * index / slices)
		var endpoint: Vector2 = origin + direction.rotated(angle) * spec.reach
		if arena.line_clear(origin, endpoint):
			beam(previous, endpoint, 0.29, spec.color, 0.21, 0.145)
		previous = endpoint

func chain(spec: Dictionary, direction: Vector2, manual: bool, event: Dictionary) -> void:
	var visited := {}
	var point: Vector2 = event.get("origin",hero.pos)
	var power: float = spec.power
	last_chain_hits = 0
	for jump in spec.jumps:
		var target := nearest(point, spec.reach if jump == 0 else spec.jump_range, visited, direction, jump == 0 and manual)
		if target == null:
			if jump == 0:
				beam(point, point + direction * 1.9, 1.1, spec.color, 0.14, 0.10)
			break
		if jump >= int(Catalog.SKILLS[event.skill].jumps):
			var context: Context = event.context
			if not context.reserve(hero.get_instance_id(),event.skill+":extra_chain",target.get_instance_id(),int(event.depth)+1):
				break
			gem_diagnostics.triggers += 1
		var target_point: Vector2 = target.pos
		visited[target.get_instance_id()] = true
		last_chain_hits += 1
		var pivot := (point + target_point) * 0.5 + point.direction_to(target_point).orthogonal() * (0.25 if jump % 2 == 0 else -0.25)
		beam(point, pivot, 1.02, spec.color, 0.26, 0.16)
		beam(pivot, target_point, 1.02, spec.color, 0.26, 0.16)
		if target.kind == "shield_guard":
			var impact := event.duplicate()
			impact["impact_origin"] = point
			damage(target,power,impact,spec.color)
		else:
			damage(target,power,event,spec.color)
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

func enemy_shot(from: Vector2, direction: Vector2, power: float, id: String, source: Actor = null) -> void:
	var slot := find_bolt()
	if slot >= 0:
		var arrow := id == "bone_archer"
		var element: StringName = &"physical" if arrow else &"lightning" if id == "bell_mender" else &"poison"
		var event := make_event(source,id,element,[&"attack" if arrow else &"spell",&"projectile",element])
		event["ailments"] = [] if arrow else [&"shock"] if element == &"lightning" else [&"poison"]
		publish(&"cast", event)
		launch(slot,from,direction,14.5 if arrow else 9.5,13.0 if arrow else 12.3,power,Color("#f1d5a1") if arrow else Color("#ecd17f") if element == &"lightning" else Color("#b5d46d"),false,event)

func find_bolt() -> int:
	for index in bolts.size():
		if bolts[index].space <= 0.0:
			return index
	return -1

func launch(index: int, start: Vector2, direction: Vector2, speed: float, reach: float, power: float, color: Color, friendly: bool, event: Dictionary) -> void:
	var bolt := bolts[index]
	bolt.merge({"pos": start, "direction": direction, "speed": speed, "space": reach, "power": power, "color": color, "friendly": friendly, "event": event}, true)
	bolt["visited"] = {}
	bolt["pierce"] = int(event.get("gem",{}).get("pierce",0)) if friendly else 0
	bolt["chains"] = int(event.get("gem",{}).get("chain",0)) if friendly else 0
	bolt["chain_depth"] = int(event.depth)
	var gem: Dictionary = event.get("gem",{})
	var spec: Dictionary = event.get("spec",{})
	bolt["return"] = friendly and (gem.has("returning") or spec.get("returning",false))
	bolt["returned"] = false
	bolt["start"] = start
	bolt["travel"] = 0.0
	bolt["next_pulse"] = clock+(0.02 if friendly and gem.has("trail") else 0.35)
	bolt["pulse"] = friendly and spec.get("pulse",false)
	bolt["trail"] = friendly and gem.has("trail")
	bolt["homing"] = friendly and gem.has("homing")
	bolt["extended"] = friendly and (bolt["return"] or bolt["pulse"] or bolt["trail"] or bolt["homing"] or gem.has("far") or gem.has("close"))
	bolt["next_seek"] = clock
	bolt["reach"] = reach
	bolt.node.mesh = art.shape("spire" if (event.skill in ["corrosion_spear","bone_archer"] or spec.get("blade",false)) else "orb")
	bolt.node.material_override = art.material(color, true)
	bolt.node.scale = Vector3(0.19,1.16,0.19) if (event.skill in ["corrosion_spear","bone_archer"] or spec.get("blade",false)) else Vector3(0.39, 0.29, 0.68) if friendly else Vector3(0.37, 0.35, 0.45)
	bolt.node.position = Vector3(start.x, 0.82, start.y)
	bolt.node.rotation = Vector3(PI/2 if (event.skill in ["corrosion_spear","bone_archer"] or spec.get("blade",false)) else 0.0,atan2(direction.x,direction.y),0.0)
	bolt.node.show()

func tick(delta: float) -> void:
	clock += delta
	if not deployed.is_empty():
		tick_deployed(delta)
	if not wards.is_empty() or not sundered.is_empty() or not retaliation.is_empty():
		tick_wards()
	ailments.tick(delta, apply_periodic, expire_ailment)
	var pending := trigger_queue
	trigger_queue = []
	for request in pending:
		if request.due > clock:
			trigger_queue.append(request)
		else:
			run_trigger(request)
	for i in range(timed.size()-1,-1,-1):
		var zone := timed[i]
		if clock >= zone.next:
			var spec: Dictionary = zone.spec
			var center: Vector2 = hero.pos if spec.kind == &"spin" else zone.center
			if spec.get("style",&"") == &"wall":
				var side: Vector2 = zone.event.direction.orthogonal()
				for target in arena.nearby(center,spec.radius+1.0):
					var local: Vector2 = target.pos-center
					if absf(local.dot(side)) <= spec.radius and absf(local.dot(zone.event.direction)) < 1.0 and arena.line_clear(center,target.pos):
						damage(target,spec.power,zone.event,spec.color)
				beam(center-side*spec.radius,center+side*spec.radius,0.8,spec.color,0.5,0.4)
			else:
				radial(center,spec.radius,spec.power,zone.event,spec.color,spec.get("style",spec.kind))
				if spec.get("style",&"") == &"rain":
					for n in 4:
						var point: Vector2 = center+Vector2.from_angle(n*TAU/4.0+clock)*spec.radius*0.65
						spark(point,1.1,spec.color,0.4,0.28)
			zone.left -= 1
			zone.next += float(spec.get("interval",1.0))
			if zone.left <= 0:
				timed.remove_at(i)
	for id in cooldowns:
		cooldowns[id] = maxf(float(cooldowns[id]) - delta, 0.0)
	for bolt in bolts:
		if bolt.space <= 0.0:
			continue
		var previous: Vector2 = bolt.pos
		if bolt.extended:
			if bolt.homing and clock >= bolt.get("next_seek",0.0):
				bolt.next_seek = clock+0.12
				var lock := nearest(previous,5.5,bolt.visited,bolt.direction,false)
				if lock != null:
					bolt.direction = bolt.direction.lerp(previous.direction_to(lock.pos),0.48).normalized()
					bolt.node.rotation.y = atan2(bolt.direction.x,bolt.direction.y)
			if (bolt.pulse or bolt.trail) and clock >= bolt.next_pulse:
				bolt.next_pulse = clock+(0.32 if bolt.event.get("gem",{}).has("pulse") else 0.45)
				var event: Dictionary = bolt.event
				var context: Context = event.context
				if context.reserve(hero.get_instance_id(),event.skill+":path",int(bolt.travel*10.0),int(event.depth)+1):
					var child := event.duplicate()
					child.depth = int(event.depth)+1
					child.derived = &"path"
					child.gem = {}
					radial(previous,float(event.get("spec",{}).get("radius",2.3)) if bolt.pulse else 1.4,bolt.power*(0.78 if bolt.pulse else 0.32),child,bolt.color,&"nova")
					gem_diagnostics.triggers += 1
		var distance := minf(bolt.speed * delta, bolt.space)
		var next: Vector2 = previous + bolt.direction * distance
		bolt.space -= distance
		if bolt.extended:
			bolt.travel += distance
		if not arena.line_clear(previous, next, 0.08):
			spark(previous, 0.8, bolt.color, 0.17, 0.5)
			bolt.space = 0.0
		else:
			var candidates: Array = arena.nearby((previous + next) * 0.5, distance * 0.5 + 1.1) if bolt.friendly else [hero]
			var target: Node3D
			var first := INF
			for actor: Node3D in candidates:
				if not actor.alive or bolt.visited.has(actor.get_instance_id()):
					continue
				var on_segment := Geometry2D.get_closest_point_to_segment(actor.pos, previous, next)
				if on_segment.distance_squared_to(actor.pos) <= pow(actor.radius + 0.20, 2):
					var time := previous.distance_squared_to(on_segment)
					if time < first:
						first = time
						target = actor
			if target != null:
				bolt.visited[target.get_instance_id()] = true
				var hit_event: Dictionary = bolt.event
				if target.kind == "shield_guard" and bolt.friendly:
					hit_event = bolt.event.duplicate()
					hit_event["impact_origin"] = previous
				var scale := 1.0
				if bolt.extended:
					var gem: Dictionary = hit_event.get("gem",{})
					if gem.has("far"):
						scale = lerpf(0.8,1.45,clampf(bolt.travel/12.0,0,1))
					if gem.has("close"):
						scale = lerpf(1.45,0.8,clampf(bolt.travel/12.0,0,1))
				damage(target, bolt.power*scale, hit_event, bolt.color)
				if bolt.pulse:
					pass
				elif bolt.pierce > 0:
					bolt.pierce -= 1
				elif bolt.chains > 0 and bolt.friendly:
					var next_target := nearest(target.pos,5.25,bolt.visited,bolt.direction,false)
					var context: Context = bolt.event.context
					if next_target != null and context.reserve(hero.get_instance_id(),bolt.event.skill+":chain",next_target.get_instance_id(),int(bolt.chain_depth)+1):
						bolt.direction = target.pos.direction_to(next_target.pos)
						bolt.space = 5.25
						bolt.power *= 0.77
						bolt.chains -= 1
						bolt.chain_depth += 1
						bolt.event = bolt.event.duplicate()
						bolt.event.depth = bolt.chain_depth
						next = target.pos
						bolt.node.rotation.y = atan2(bolt.direction.x,bolt.direction.y)
						gem_diagnostics.triggers += 1
					else:
						bolt.space = 0.0
				else:
					bolt.space = 0.0
			bolt.pos = next
			bolt.node.position = Vector3(next.x, 0.82, next.y)
		bolt.node.visible = bolt.space > 0.0
		if bolt.space <= 0.0 and bolt.extended and bolt.return and not bolt.returned:
			var context: Context = bolt.event.context
			if context.reserve(hero.get_instance_id(),bolt.event.skill+":return",int(bolt.event.id),int(bolt.event.depth)+1):
				bolt.returned = true
				bolt.direction = bolt.pos.direction_to(bolt.start)
				bolt.space = bolt.pos.distance_to(bolt.start)
				bolt.visited = {}
				bolt.power *= 0.75
				bolt.event = bolt.event.duplicate()
				bolt.event.depth += 1
				bolt.node.rotation.y = atan2(bolt.direction.x,bolt.direction.y)
				bolt.node.visible = bolt.space > 0
				gem_diagnostics.triggers += 1
		if bolt.space <= 0.0:
			bolt.erase("event")

func animate(delta: float) -> void:
	gem_hit_fx = 12
	gem_shape_fx = 3
	for entry in particles:
		if entry.life <= 0.0:
			continue
		entry.life = maxf(0.0, entry.life - delta)
		entry.node.visible = entry.life > 0.0
		if entry.node.visible:
			var remaining := float(entry.life) / float(entry.total)
			entry.node.modulate.a = remaining * 0.65
			entry.node.scale = Vector3.ONE * float(entry.size) * (1.5 - remaining * 0.5)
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

func damage(target: Actor, power: float, event: Dictionary, color: Color) -> void:
	if emitting or power <= 0.0:
		return
	var element: StringName = event.get("element", &"physical")
	var components: Dictionary = event.get("mix", {})
	var packet := {element: power}
	if not components.is_empty():
		packet.clear()
		for kind: StringName in components:
			packet[kind] = power * float(components[kind])
	var hit_event := event
	if not event.get("gem",{}).is_empty():
		hit_event = event.duplicate()
		hit_event["hit_power"] = power
	resolve_damage(target, Rules.build(packet, event, event.get("offense", {})), hit_event, color)

func resolve_damage(target: Actor, packet: Dictionary, event: Dictionary, color: Color) -> void:
	if not target.alive or packet.is_empty() or (target == hero and hero_immune):
		return
	var dot: bool = event.get("dot", false)
	var offense: Dictionary = event.get("offense", {})
	var rolls := Vector3.ONE if dot else Vector3(rng.randf(), rng.randf(), rng.randf())
	var result := Rules.resolve(packet, offense, target.stats, dot, rolls, target.exposure)
	# Directional guard uses the projectile/cast impact origin, not the player's later position.
	if target.kind == "shield_guard" and not dot and not result.evaded and not target.conditions.has(&"freeze") and result.amount > 0.0:
		var source: Variant = event.get("source")
		var origin: Vector2 = event.get("impact_origin",event.get("origin",source.pos if is_instance_valid(source) else target.pos))
		var direction := target.pos.direction_to(origin)
		if not direction.is_zero_approx():
			var front := direction.dot(target.facing) >= 0.45
			var scale := 0.46 if front else 1.18
			result.amount = roundf(result.amount*scale)
			for kind in result.damage:
				result.damage[kind] *= scale
			if front:
				result.blocked = true
	var absorbed := minf(target.shield, result.amount)
	target.shield -= absorbed
	var remaining := float(result.amount) - absorbed
	var health_loss := remaining if target.kind == "training_dummy" else minf(target.health, remaining)
	target.health = maxf(1.0 if target.kind == "training_dummy" else 0.0, target.health - health_loss)
	if result.amount > 0:
		target.shield_delay = 2.0
	var impact := event.duplicate()
	impact.merge(result, true)
	impact["target_id"] = target.get_instance_id()
	impact["target"] = target
	impact["absorbed"] = absorbed
	impact["health_loss"] = health_loss
	if not dot:
		publish(&"evade" if result.evaded else &"hit", impact)
	if result.critical:
		publish(&"critical", impact)
	if result.blocked:
		publish(&"block", impact)
	if result.evaded or result.amount <= 0.0:
		return
	var source: Variant = event.get("source")
	if not dot and is_instance_valid(source) and source.alive and source != target:
		source.health = minf(source.maximum, source.health + health_loss * float(offense.get(&"life_steal", 0.0)))
	if not dot and event.get("source_id",0) == hero.get_instance_id():
		gem_diagnostics.hits += 1
		hit_supports(&"hit",target,impact)
	if target == hero and not dot and not retaliation.is_empty() and clock < retaliation.end:
		var counter: Dictionary = retaliation.event
		retaliation.clear()
		request_trigger(counter,counter.skill,counter.direction,&"retaliate",hero.pos)
	publish(&"hurt", impact)
	hit_resolved.emit(target, result.amount, impact)
	if not dot:
		if allow_gem_fx(event):
			present_hit(target, result, color)
		else:
			target.flash = 0.105
	if target.health <= 0.0:
		target.alive = false
		sundered.erase(target)
		target.windup = 0.0
		target.recovery = 0.0
		ailments.clear(target)
		if allow_gem_fx(event):
			spark(target.pos, 0.31, color.lightened(0.20), 0.29, 1.21)
		publish(&"kill", impact)
		hit_supports(&"kill",target,impact)
		actor_defeated.emit(target, impact)
	elif not dot:
		apply_hit_ailments(target, packet, impact)

func apply_hit_ailments(target: Actor, packet: Dictionary, event: Dictionary) -> void:
	for id: StringName in event.get("ailments", []):
		var rule: Dictionary = Ailments.RULES.get(id, {})
		if rule.is_empty():
			continue
		var base: float = packet.get(rule.type, 0.0)
		if base <= 0.0 or (id in [&"freeze", &"bleed"] and not event.critical):
			continue
		var strength: float = base * float(rule.scale) if rule.scale > 0 else 0.30
		if id == &"poison":
			strength *= float(event.get("gem",{}).get("poison",1.0))
		if id == &"burn":
			strength *= float(event.get("gem",{}).get("burn_amp",1.0))
		if id == &"shock":
			strength = 0.18*float(event.get("gem",{}).get("shock_amp",1.0))
		if id == &"chill" and event.get("gem",{}).has("frost_amp"):
			strength *= 1.4
		if id == &"freeze":
			strength = 1.0
		apply_ailment(target, id, strength, event)

func apply_ailment(target: Actor, id: StringName, strength: float, event: Dictionary) -> bool:
	if emitting:
		return false
	var attribution := event.duplicate()
	attribution.erase("target")
	if not ailments.apply(target, id, strength, attribution):
		return false
	var info := {"ailment": id, "target": target, "target_id": target.get_instance_id(), "stacks": target.conditions[id]}
	info.merge(attribution)
	publish(&"ailment", info)
	var rule: Dictionary = Ailments.RULES[id]
	if allow_gem_fx(event):
		element_burst(target.pos, rule.type, rule.color, 0.82)
	return true

func apply_periodic(target: Actor, id: StringName, kind: StringName, power: float, cause: Dictionary) -> void:
	var event := cause.duplicate()
	event["element"] = kind
	event["dot"] = true
	event["tags"] = [&"dot", kind]
	event["ailment"] = id
	resolve_damage(target, {kind: power}, event, Ailments.RULES[id].color)

func expire_ailment(target: Actor, id: StringName) -> void:
	publish(&"ailment_expired", {"target": target, "target_id": target.get_instance_id(), "ailment": id})

func present_hit(target: Actor, result: Dictionary, color: Color) -> void:
	target.flash = 0.105
	target.hurt_time = 0.28
	var cue: StringName = &"block" if result.blocked else &"critical" if result.critical else &"hit"
	if target == hero or (target.pos.distance_squared_to(hero.pos) < 144.0 and (high_quality or cue != &"hit")):
		media.play(cue)
	if result.blocked:
		element_burst(target.pos, &"cold", Color("#d8e6ff"), 1.05)
	else:
		spark(target.pos, 0.99, color, 0.17, (0.70 if result.critical else 0.44) * float(target.spec.size))
	if high_quality or target == hero:
		var number := numbers[number_index]
		number_index = (number_index + 1) % NUMBER_LIMIT
		number.life = 0.64
		number.node.font_size = 60 if result.critical else 46
		number.node.text = "%s%d" % ["!" if result.critical else "", roundi(result.amount)]
		number.node.modulate = (Color("#d8e6ff") if result.blocked else color.lightened(0.34))
		number.node.position = Vector3(target.pos.x, 1.65 * float(target.spec.size), target.pos.y)
		number.node.show()

func element_burst(at: Vector2, element: StringName, color: Color, size: float) -> void:
	if not high_quality:
		spark(at, 0.74, color, 0.15, size * 0.51)
		return
	var height := 0.43 if element == &"cold" else 0.80
	var texture: Texture2D = PARTICLE_TEXTURES.get(element)
	if texture != null:
		var entry := particles[particle_index]
		particle_index = (particle_index + 1) % PARTICLE_LIMIT
		var sprite: Sprite3D = entry.node
		sprite.texture = texture
		sprite.pixel_size = 1.32 / float(texture.get_width())
		sprite.position = Vector3(at.x, height, at.y)
		sprite.modulate = Color(color, 0.65)
		sprite.scale = Vector3.ONE * size
		entry.life = 0.36 if element == &"poison" else 0.25
		entry.total = entry.life
		entry.size = size
		sprite.show()
		if media.probe_enabled:
			probe_particle_count += 1
	var count := 3 if element in [&"physical", &"fire"] else 5
	for i in count:
		var heading := Vector2.from_angle(i * TAU / count)
		var spot := at + heading * size * 0.39
		match element:
			&"lightning":
				beam(at, spot + heading * 0.38, height + i * 0.04, color, 0.13, 0.075)
			&"cold":
				var shard := effect(spot, height, color, 0.25, Vector3(0.13, 0.43, 0.13) * size, "block")
				shard.rotation.z = -0.55 + i * 0.24
			&"poison":
				spark(spot, height + (i % 2) * 0.26, color, 0.34, 0.33 * size)
			&"fire":
				var flame := effect(spot, height, color, 0.21, Vector3(0.24, 0.64, 0.24) * size, "block")
				flame.rotation.z = -0.28 + i * 0.28
			_:
				beam(spot, spot + heading * 0.30, height, color, 0.12, 0.075)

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

func visible_effect_count() -> int:
	var count := 0
	for entry in effects:
		count += int(entry.life > 0.0)
	return count
