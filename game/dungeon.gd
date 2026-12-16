extends Node3D
## Fixed-step dungeon loop. Arena, combat and controls communicate through narrow interfaces.

const Arena = preload("res://game/arena.gd")
const Art = preload("res://game/stage_art.gd")
const Actor = preload("res://game/actor.gd")
const Combat = preload("res://game/combat.gd")
const Overlay = preload("res://game/overlay.gd")
const Catalog = preload("res://game/catalog.gd")
const Training = preload("res://game/training.gd")
const Gems = preload("res://game/gems.gd")
const Gear = preload("res://game/gear.gd")
const GearData = preload("res://game/gear_catalog.gd")
const Loot = preload("res://game/loot_table.gd")
const LootField = preload("res://game/loot_field.gd")
const MAX_HEALTH := 160.0
const WALK_SPEED := 6.75
const WAVE_SIZES := [12, 18, 24]
const PLAYER := {"health": MAX_HEALTH, "stats": {&"mana": 100.0, &"mana_regen": 10.0, &"critical": 0.08}, "size": 1.11, "color": Color("#b5a585")}

var arena: Arena
var art: Art
var combat: Combat
var hud: Overlay
var camera: Camera3D
var hero: Actor
var actors: Node3D
var drops: Node3D
var enemies: Array[Actor] = []
var pickups: Array[Dictionary] = []
var defeated: Dictionary = {}
var rng := RandomNumberGenerator.new()
var tick_id := 0
var living := 0
var kills := 0
var embers := 0
var wave := 0
var wave_timer := 0.0
var diagnostics := 0.0
var stress_size := 0
var training: Training
var training_group := false
var gems := Gems.new()
var gear := Gear.new()
var gear_rng := RandomNumberGenerator.new()
var field := LootField.new()
var live_rewards := {}
var pity_dirty := false
var bag_notice := 0.0
var focused_enemy: Actor
var probe_events: Dictionary = {}
var outcome := ""
var damage_flash := 0.0
var damage_lock := 0.0
var browser_probe := false
var perf_frames := 0
var perf_start_usec := 0
var perf_window_usec := 0
var perf_samples: Array[float] = []
var aim_marker: MeshInstance3D
var camera_anchor := Vector3.ZERO

func _ready() -> void:
	arena = Arena.new()
	add_child(arena)
	art = Art.new()
	add_child(art)
	art.construct(arena)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 20.6
	camera.rotation_degrees.x = -46
	camera.current = true
	camera.near = 0.1
	camera.far = 82
	add_child(camera)
	aim_marker = art.piece(self, Vector3.ZERO, Vector3(0.22, 0.035, 0.32), Color("#dcb184"), "disc", true)
	aim_marker.hide()
	actors = Node3D.new()
	add_child(actors)
	drops = Node3D.new()
	add_child(drops)
	field.prepare(drops, art)
	combat = Combat.new()
	add_child(combat)
	combat.prepare(arena, art)
	combat.hit_resolved.connect(on_hit)
	combat.actor_defeated.connect(on_defeat)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Overlay.new()
	layer.add_child(hud)
	hud.cast_requested.connect(cast)
	hud.restart_requested.connect(start_run)
	hud.quality_changed.connect(set_quality)
	hud.training_action.connect(training_action)
	gear_rng.randomize()
	gear.restore()
	gems.restore()
	gear.migrate(gems.restored_legacy)
	gear.remember_configured(gems.presets)
	if gems.restored_legacy and gear.save_ok:
		gems.save()
	gems.available = gear.unlocked
	hud.gear_panel.gear = gear
	hud.gear_panel.gems = gems
	hud.gear_panel.live_rewards = live_rewards
	hud.gear_panel.icons = LootField.load_icons()
	hud.gear_requested.connect(wear_gear)
	hud.redeem_requested.connect(redeem_pending)
	hud.gems = gems
	hud.gems_changed.connect(apply_gems)
	if OS.has_feature("web"):
		browser_probe = "probe=1" in str(JavaScriptBridge.eval("window.location.search"))
	if browser_probe:
		combat.media.probe_enabled = true
		combat.combat_event.connect(record_probe_event)
	start_run()
	finish("ready")

func start_run(population: int = 0) -> void:
	if hero != null and population == 0 and gear.pending.size() > Gear.PENDING_LIMIT - 54:
		hud.open_rewards()
		hud.gear_panel.notice = "請先整理待領戰利品"
		return
	if pity_dirty or not gear.save_ok:
		gear.save()
		pity_dirty = not gear.save_ok
	for child in actors.get_children():
		actors.remove_child(child)
		child.queue_free()
	enemies.clear()
	field.reset()
	pickups.clear()
	live_rewards.clear()
	defeated.clear()
	training = Training.new() if population == -1 else null
	training_group = false
	focused_enemy = null
	probe_events.clear()
	stress_size = population if population in [25, 50, 100] else 0
	rng.seed = 521016 + stress_size
	kills = 0
	embers = 0
	living = 0
	wave = 1
	wave_timer = 0.0
	bag_notice = 0.0
	damage_flash = 0.0
	damage_lock = 0.0
	tick_id = 0
	outcome = ""
	perf_start_usec = Time.get_ticks_usec()
	perf_window_usec = 0
	perf_frames = 0
	perf_samples.clear()
	hero = Actor.new()
	actors.add_child(hero)
	hero.setup(art, "wanderer", PLAYER, Vector2(-14.0, 1.3) if stress_size == 0 and training == null else Vector2.ZERO)
	camera_anchor = Vector3(hero.pos.x, 0.0, hero.pos.y)
	update_camera(0)
	combat.reset(hero)
	apply_gear()
	hero.refill()
	apply_gems()
	hud.reset_touch()
	hud.show_result("")
	if training != null:
		var dummy := Actor.new()
		actors.add_child(dummy)
		dummy.setup(art, "training_dummy", Training.DUMMY, Vector2(2.3, 0.0))
		training.dummy = dummy
		enemies.append(dummy)
		living = 1
		hud.lab_open = false
		hud.announce("戰鬥測試場")
	else:
		spawn_wave()
	arena.update_flow(hero.pos)
	arena.refresh_buckets(enemies)
	refresh_hud()
	publish_probe()

func spawn_wave() -> void:
	var amount := stress_size if stress_size > 0 else int(WAVE_SIZES[wave - 1])
	for i in amount:
		var enemy_id: String = Catalog.ENEMY_ORDER[i % Catalog.ENEMY_ORDER.size()]
		if stress_size == 0:
			enemy_id = "cryptmaul" if i % 8 == 7 or (i == 4 and wave == 1) else "hexdrifter" if i % 3 == 2 else "cinderling"
		var point := find_spawn(i, amount)
		var enemy := Actor.new()
		actors.add_child(enemy)
		enemy.setup(art, enemy_id, Catalog.ENEMIES[enemy_id], point)
		enemy.recovery = rng.randf_range(0.15, 0.85)
		enemies.append(enemy)
	living += amount
	hud.announce("壓力測試 · %d 隻" % amount if stress_size else "第 %d 波 · %s" % [wave, Arena.ROOM_NAMES[wave - 1]])

func find_spawn(index: int, amount: int) -> Vector2:
	var room_x: float = [-14.2, 0.0, 14.2][wave - 1]
	for attempt in 80:
		var point: Vector2
		if stress_size > 0:
			var theta := index * TAU / amount + rng.randf_range(-0.1, 0.1)
			point = Vector2.from_angle(theta) * rng.randf_range(5.0, 12.0) + Vector2(rng.randf_range(-0.4, 0.4), 0.0)
		else:
			point = Vector2(room_x + rng.randf_range(-5.8, 5.8), rng.randf_range(-7.8, 6.4))
		if arena.walkable(point, 0.75) and point.distance_squared_to(hero.pos) >= (21.0 if stress_size == 0 and wave == 1 else 13.0):
			var free := true
			for enemy in enemies:
				if enemy.alive and enemy.pos.distance_squared_to(point) < 0.64:
					free = false
					break
			if free or attempt > 55:
				return point
	return Vector2(0, -4)

func _physics_process(delta: float) -> void:
	if hero == null or not outcome.is_empty() or hud.modal_open():
		return
	tick_id += 1
	hero.recover_resources(delta)
	combat.hero_immune = stress_size > 0 or damage_lock > 0.0
	combat.crowded = living >= 50
	damage_lock = maxf(0.0, damage_lock - delta)
	var move := hud.movement() * hero.move_factor
	if not move.is_zero_approx():
		hero.pos = arena.move(hero.pos, move * WALK_SPEED * hero.stats.read(&"move_speed") * delta, hero.radius)
		if hero.swish <= 0.0:
			hero.facing = move.normalized()
	if tick_id % 10 == 1:
		arena.update_flow(hero.pos)
	arena.refresh_buckets(enemies)
	if hud.auto_attack_held():
		var direction := hud.cursor_direction(hero.pos, camera)
		combat.cast("ash_strike", direction, not direction.is_zero_approx())
	if training == null:
		enemy_steps(delta)
	combat.tick(delta)
	if not hero.alive:
		return
	bag_notice = maxf(0.0, bag_notice - delta)
	collect_pickups(delta)
	for enemy in defeated.keys():
		defeated[enemy] -= delta
		if defeated[enemy] <= 0.0:
			defeated.erase(enemy)
			enemies.erase(enemy)
			enemy.queue_free()
	if living == 0 and training == null:
		wave_timer += delta
		if stress_size > 0:
			if wave_timer >= 0.9:
				wave_timer = 0.0
				spawn_wave()
		elif wave == WAVE_SIZES.size():
			finish("clear")
		elif wave_timer >= 1.7:
			wave_timer = 0.0
			wave += 1
			spawn_wave()

func enemy_steps(delta: float) -> void:
	for i in enemies.size():
		var enemy := enemies[i]
		if not enemy.alive:
			continue
		var spec := enemy.spec
		enemy.recover_resources(delta)
		if enemy.conditions.has(&"freeze"):
			enemy.windup = 0.0
			enemy.steering = Vector2.ZERO
			continue
		enemy.recovery = maxf(enemy.recovery - delta, 0.0)
		if enemy.windup > 0.0:
			enemy.windup = maxf(enemy.windup - delta, 0.0)
			if enemy.windup <= 0.0:
				enemy_attack(enemy)
				if not hero.alive:
					return
			continue
		if (tick_id + i) % 5 == 0:
			var distance := enemy.pos.distance_to(hero.pos)
			var direct := enemy.pos.direction_to(hero.pos)
			var clear := false
			if distance <= spec.reach:
				clear = arena.line_clear(enemy.pos, hero.pos)
			if clear and enemy.recovery <= 0.0:
				enemy.windup = spec.prep
				enemy.strike_direction = direct
				enemy.facing = direct
				enemy.steering = Vector2.ZERO
				combat.attack_warning(enemy.pos, direct, minf(distance + 0.5, spec.reach), spec.prep)
				continue
			var desired := Vector2.ZERO
			if spec.behavior == &"ranged" and clear and distance < 3.2:
				desired = -direct
			elif not clear or distance > spec.reach * 0.82:
				desired = arena.steer(enemy.pos, hero.pos)
			var separate := Vector2.ZERO
			for neighbor: Actor in arena.nearby(enemy.pos, 1.13):
				if neighbor != enemy:
					var away := enemy.pos - neighbor.pos
					if away.length_squared() > 0.001:
						separate += away.normalized() * (1.14 - away.length())
			enemy.steering = (desired + separate.limit_length(1.0) * 0.60).limit_length(1.0)
			if not desired.is_zero_approx():
				enemy.facing = desired.normalized()
			elif clear:
				enemy.facing = direct
		enemy.pos = arena.move(enemy.pos, enemy.steering * float(spec.speed) * delta * enemy.move_factor, enemy.radius)

func enemy_attack(enemy: Actor) -> void:
	var spec := enemy.spec
	enemy.recovery = spec.recover / enemy.stats.read(&"cast_speed" if spec.behavior == &"ranged" else &"attack_speed")
	enemy.swish = 0.31
	if spec.behavior == &"ranged":
		combat.enemy_shot(enemy.pos, enemy.strike_direction, spec.damage, enemy.kind, enemy)
		return
	var offset := hero.pos - enemy.pos
	var cutoff := 0.32 if spec.behavior == &"heavy" else 0.57
	if offset.length() <= spec.reach + 0.32 and (offset.length_squared() < 0.16 or offset.normalized().dot(enemy.strike_direction) >= cutoff) and arena.line_clear(enemy.pos, hero.pos):
		var event := combat.make_event(enemy, enemy.kind, &"physical", [&"attack", &"melee", &"physical"])
		combat.publish(&"cast", event)
		combat.damage(hero, spec.damage, event, Color("#ff7d77"))
	var impact := enemy.pos + enemy.strike_direction * float(spec.reach) * 0.66
	combat.spark(impact, 0.19, Color("#d18a68"), 0.21, 1.0 if spec.behavior == &"heavy" else 0.56)

func cast(skill: String, screen_direction: Vector2, mode: int) -> void:
	if hero == null or not outcome.is_empty() or hud.modal_open():
		return
	var direction := screen_direction
	if mode == Overlay.MOUSE:
		direction = hud.cursor_direction(hero.pos, camera)
	combat.cast(skill, direction, mode != Overlay.AUTO)

func wear_gear(id: int) -> void:
	if gear.wear(id):
		apply_gear()

func apply_gear() -> void:
	hero.stats.set_modifier(&"equipment", gear.changes)
	# Adjust maximums without replenishing the current resources by swapping.
	hero.maximum = hero.stats.read(&"health")
	hero.health = minf(hero.health, hero.maximum)
	hero.mana = minf(hero.mana, hero.stats.read(&"mana"))
	hero.shield = minf(hero.shield, hero.stats.read(&"shield"))
	hud.gear_panel.stats = hero.stats

func apply_gems() -> void:
	gems.apply(combat)
	hud.skill_ids = ["ash_strike",gems.slots()[0].active,gems.slots()[1].active,gems.slots()[2].active]
	hud.gem_specs = gems.compiled

func set_quality(high: bool) -> void:
	combat.high_quality = high
	art.high_quality(high)
	get_viewport().scaling_3d_scale = 1.0 if high else 0.70

func on_hit(target: Actor, amount: float, event: Dictionary) -> void:
	if target != hero:
		focused_enemy = target
	if training != null and target != hero:
		training.record(combat.clock, amount, event)
	if target == hero:
		damage_flash = 0.19
		damage_lock = 0.30
		if stress_size > 0:
			hero.health = hero.maximum

func on_defeat(target: Actor, _event: Dictionary) -> void:
	if target == hero:
		finish("dead")
		return
	living -= 1
	kills += 1
	defeated[target] = 0.49
	if stress_size != 0 or training != null:
		return
	var area := Arena.ROOM_NAMES.find(arena.room_name(target.pos.x))
	var rank: StringName = target.stats.rank
	var difficulty := 2 if rank == &"boss" else 1 if rank == &"elite" else 0
	var roll := Loot.roll(gear_rng,target.kind,area,wave,difficulty,gear.pity,gear.unlocked)
	gear.pity = 0 if roll.get("rarity") in ["rare","unique"] else mini(Loot.PITY - 1, gear.pity + 1)
	pity_dirty = true
	match roll.kind:
		"gear", "gem":
			place_reward(target.pos, roll)
		"heal", "embers":
			pickups.append({"pos":target.pos,"kind":roll.kind,"age":0.0})

func place_reward(at: Vector2, roll: Dictionary) -> void:
	var offer := {"id":gear.next_id, "kind":roll.kind}
	if roll.kind == "gear":
		var candidates: Array = []
		for id: String in GearData.BASES:
			if GearData.BASES[id].slot == GearData.SLOTS[roll.slot]:
				candidates.append(id)
		offer.item = gear.generate(gear_rng,roll.level,roll.rarity,Gear.choose(gear_rng,candidates),roll.tier_bias)
	else:
		offer.gem = roll.gem
		gear.next_id += 1
	if not gear.queue_reward(offer):
		return
	pity_dirty = not gear.save_ok
	live_rewards[offer.id] = true
	pickups.append({"pos":at,"kind":offer.kind,"reward":offer,"age":0.0})
	match LootField.rank(offer):
		2:
			combat.media.play(&"rare_drop")
		3:
			combat.media.play(&"unique_drop")
			hud.announce_legendary(LootField.title(offer))

func redeem_pending(id: int) -> void:
	if not live_rewards.has(id):
		claim_reward(id)

func claim_reward(id: int) -> bool:
	var offer := gear.find_offer(id)
	var result := gear.redeem(id)
	if result in ["full","error","missing"]:
		var notice := "背包已滿，裝備保留" if result == "full" else "存檔失敗，戰利品保留" if result == "error" else ""
		if bag_notice <= 0.0 and not notice.is_empty():
			hud.announce(notice)
			bag_notice = 2.0
		hud.gear_panel.notice = notice
		return false
	var award := "重複寶石 · 餘燼 +3" if result == "duplicate" else "拾取 · " + LootField.title(offer)
	hud.announce(award)
	hud.gear_panel.notice = award
	combat.media.play(&"pickup")
	return true

func collect_pickups(delta: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var item := pickups[i]
		item.age += delta
		if hero.pos.distance_squared_to(item.pos) > 2.56:
			continue
		match item.kind:
			"gear", "gem":
				if not claim_reward(item.reward.id):
					continue
				live_rewards.erase(item.reward.id)
			"heal":
				hero.health = minf(hero.maximum, hero.health + 31.0)
				combat.spark(hero.pos, 0.89, Color("#adf6aa"), 0.22, 0.93)
			"embers":
				if not gear.add_embers(1):
					continue
				embers += 1
		pickups.remove_at(i)

func finish(result: String) -> void:
	if pity_dirty or not gear.save_ok:
		gear.save()
		pity_dirty = not gear.save_ok
	live_rewards.clear()
	field.reset()
	outcome = result
	hud.reset_touch()
	hud.show_result(result, kills, embers)
	publish_probe()

func _process(delta: float) -> void:
	if hero == null:
		return
	update_camera(delta)
	var mouse_direction := hud.cursor_direction(hero.pos, camera)
	aim_marker.visible = hud.mouse_mode and outcome.is_empty() and not mouse_direction.is_zero_approx()
	if aim_marker.visible:
		var at := hero.pos + mouse_direction * 1.56
		aim_marker.position = Vector3(at.x, 0.095, at.y)
	hero.sync_view(delta, not hud.movement().is_zero_approx(), true)
	var ground_center := Vector2(camera.position.x, camera.position.z - 18.4)
	var visible_half_width := camera.size * 1152.0 / 648.0 * 0.5 + 2.3
	var visible_half_depth := camera.size / sin(deg_to_rad(46.0)) * 0.5 + 3.0
	for enemy in enemies:
		var offset := enemy.pos - ground_center
		var draw := absf(offset.x) <= visible_half_width and absf(offset.y) <= visible_half_depth
		enemy.visible = draw
		var detailed := draw and (combat.high_quality or enemy.pos.distance_squared_to(hero.pos) <= 81.0)
		enemy.sync_view(delta, not enemy.steering.is_zero_approx() and enemy.windup <= 0, detailed)
	combat.animate(delta)
	if stress_size == 0 and training == null and outcome.is_empty():
		field.update(pickups,hero.pos,camera,gear.floor_filter,delta)
	damage_flash = maxf(0.0, damage_flash - delta)
	hud.update_combat(hero.health, hero.maximum, combat.cooldowns, damage_flash)
	hud.cooldown_spans = combat.cooldown_spans
	hud.mana = hero.mana
	hud.max_mana = hero.stats.read(&"mana")
	hud.shield = hero.shield
	if stress_size > 0:
		sample_performance(Time.get_ticks_usec())
	diagnostics += delta
	if diagnostics >= 0.3:
		diagnostics = 0.0
		if pity_dirty:
			gear.save()
			pity_dirty = not gear.save_ok
		refresh_hud()
		publish_probe()

func sample_performance(now_usec: int) -> void:
	if now_usec - perf_start_usec < 2_000_000:
		return
	if perf_window_usec == 0:
		perf_window_usec = now_usec
		return
	perf_frames += 1
	var elapsed_usec := now_usec - perf_window_usec
	if elapsed_usec < 1_000_000:
		return
	perf_samples.append(perf_frames * 1_000_000.0 / elapsed_usec)
	if perf_samples.size() > 45:
		perf_samples.pop_front()
	perf_frames = 0
	perf_window_usec = now_usec

func update_camera(delta: float) -> void:
	var point := Vector3(clampf(hero.pos.x, -4.8, 4.8), 0.0, clampf(hero.pos.y, -7.5, 7.5))
	camera_anchor = camera_anchor.lerp(point, 1.0 - exp(-delta * 6.5)) if delta > 0 else point
	camera.position = camera_anchor + Vector3(0.0, 19.0, 18.4)
	camera.size = 23.0 if stress_size else 20.6

func training_action(action: StringName, index: int) -> void:
	if training == null or not outcome.is_empty():
		return
	if action == &"group":
		var enable := not training_group
		start_run(-1)
		training_group = enable
		if enable:
			for point in [Vector2(4.1,0),Vector2(6.1,0),Vector2(3.6,1.3),Vector2(3.6,-1.3),Vector2(5.5,1.8)]:
				var target := Actor.new()
				actors.add_child(target)
				target.setup(art,"practice_target",{"health":55.0,"size":0.85,"color":Color("#947879")},point)
				enemies.append(target)
				living += 1
			arena.refresh_buckets(enemies)
		refresh_hud()
		publish_probe()
		return
	training.command(action, index, hero, combat)
	if action == &"clear":
		combat.gem_diagnostics = {"hits":0,"triggers":0,"mana":0.0}
	refresh_hud()
	publish_probe()

func record_probe_event(kind: StringName, _event: Dictionary) -> void:
	probe_events[kind] = probe_events.get(kind, 0) + 1

func refresh_hud() -> void:
	hud.floor_labels = field.labels
	hud.training_view = training.display(combat.clock, hero) if training != null else {}
	if training != null:
		hud.training_view.merge(combat.gem_diagnostics)
		hud.training_view["builds"] = gems.slots().duplicate(true)
		hud.training_view["group"] = training_group
	hud.player_conditions = hero.conditions.duplicate()
	hud.enemy_conditions = focused_enemy.conditions.duplicate() if is_instance_valid(focused_enemy) and focused_enemy.alive else {}
	hud.update_status(arena.room_name(hero.pos.x), wave, living, embers, stress_size)
	hud.update_diagnostics(Engine.get_frames_per_second(), living, combat.projectile_count(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

func publish_probe() -> void:
	if not browser_probe or hero == null:
		return
	var state := {"version":ProjectSettings.get_setting("application/config/version"), "position":[hero.pos.x, hero.pos.y], "movement":[hud.movement().x, hud.movement().y], "health":hero.health, "enemies":living, "projectiles":combat.projectile_count(), "cooldowns":combat.cooldowns, "last_chain_hits":combat.last_chain_hits, "kills":kills, "mode":stress_size, "outcome":outcome, "touch":not hud.mouse_mode, "width":get_viewport().get_visible_rect().size.x, "height":get_viewport().get_visible_rect().size.y, "quality":hud.quality, "facing":[hero.facing.x,hero.facing.y], "fps":Engine.get_frames_per_second(), "samples":perf_samples, "frames":Engine.get_process_frames(), "draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)}
	state.merge({"mana": hero.mana, "training": hud.training_view, "events": probe_events,
		"audio": combat.media.probe_cues, "icons": hud.combat_icons.size(), "effects": combat.visible_effect_count(), "particles": combat.probe_particle_count, "gems":gems.slots(), "gem_preset":gems.current, "gem_open":hud.gem_open, "gem_diagnostics":combat.gem_diagnostics, "gem_icons":hud.gem_icons.size()})
	state.merge({"gear_open":hud.gear_panel.opened,"gear_items":gear.items,"gear_worn":gear.equipped,
		"gear_selected":hud.gear_panel.selected,"gear_preview":hud.gear_panel.preview,"gear_stats":hero.stats.values,
		"gear_drops":pickups.filter(func(entry: Dictionary) -> bool: return entry.kind == "gear").size(),
		"pending_loot":gear.pending,"owned_gems":gear.unlocked,"ember_wallet":gear.ember_total,"floor_filter":gear.floor_filter,
		"bag_tab":hud.gear_panel.tab,"bag_sort":hud.gear_panel.sort_mode,"bag_filter":hud.gear_panel.rarity_filter,
		"gem_feedback":hud.gem_feedback,"loot_icons":hud.gear_panel.icons.size(),"loot_labels":field.labels.size()})
	JavaScriptBridge.eval("window.__M01 = " + JSON.stringify(state))
