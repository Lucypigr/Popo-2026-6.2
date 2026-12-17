extends Node3D
## Fixed-step dungeon loop. Arena, combat and controls communicate through narrow interfaces.

const ProcMap = preload("res://game/procedural_map.gd")
const ProcArt = preload("res://game/procedural_art.gd")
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
const EnemyAI = preload("res://game/enemy_ai.gd")
const EnemyRules = preload("res://game/enemy_rules.gd")
const MAX_HEALTH := 160.0
const WALK_SPEED := 6.75
const WAVE_SIZES := [12, 18, 24]
const PLAYER := {"health": MAX_HEALTH, "stats": {&"mana": 100.0, &"mana_regen": 10.0, &"critical": 0.08}, "size": 1.11, "color": Color("#b5a585")}

var layout: ProcMap
var map_art: ProcArt
var map_mode := 0 # 0 classic, -2 expedition, -3 fixed seed, -4 performance
var theme_choice := 0
var last_seed := 7072026
var fixed_seed := 7072026
var seed_source := RandomNumberGenerator.new()
var room_owners := {}
var current_room := -1
var seals := 0
var guardian_defeated := false
var hazard_clock := 0.0
var classic_nodes: Array[Node3D] = []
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
var enemy_ai := EnemyAI.new()
var difficulty := 0
var difficulty_choice := 0
var mixed_stress := false
var mixed_choice := false
var test_enemy := 0
var visual_index := 0
var test_affix := -1
var test_affix_two := -1
var test_live := false
var test_difficulty := 0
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
	for node in art.get_children():
		if node is MeshInstance3D or node is MultiMeshInstance3D or node is OmniLight3D:
			classic_nodes.append(node)
	seed_source.randomize()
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
	enemy_ai.prepare(self)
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
	hud.difficulty_changed.connect(select_difficulty)
	hud.mixed_changed.connect(select_mixed)
	hud.explore_action.connect(explore_action)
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
	var reserve := ProcMap.REWARD_RESERVE if population == -2 else 54
	if hero != null and population in [0,-2] and gear.pending.size() > Gear.PENDING_LIMIT - reserve:
		hud.map_open = false
		hud.open_rewards()
		hud.gear_panel.notice = "請先整理待領戰利品"
		return
	if pity_dirty or not gear.save_ok:
		gear.save()
		pity_dirty = not gear.save_ok
	enemy_ai.reset()
	test_live = false
	for child in actors.get_children():
		actors.remove_child(child)
		child.queue_free()
	enemies.clear()
	field.reset()
	pickups.clear()
	live_rewards.clear()
	defeated.clear()
	training = Training.new() if population == -1 else null
	gems.set_trial(population in [-1,25,50,100,-4])
	training_group = false
	focused_enemy = null
	probe_events.clear()
	stress_size = population if population in [25, 50, 100] else 0
	map_mode = population if population in [-2,-3,-4] else 0
	room_owners.clear()
	current_room = -1
	seals = 0
	guardian_defeated = false
	hazard_clock = 0.0
	if is_instance_valid(map_art):
		remove_child(map_art)
		map_art.queue_free()
		map_art = null
	layout = null
	if map_mode != 0:
		layout = ProcMap.new()
		if map_mode == -2:
			var next_seed := seed_source.randi()
			last_seed = next_seed if next_seed!=last_seed else posmod(last_seed+1,4294967296)
			fixed_seed = last_seed
		else:
			last_seed = fixed_seed
		layout.build(last_seed,theme_choice,difficulty_choice)
		if not layout.validate():
			push_error("Invalid procedural dungeon; returning to classic")
			layout = null
			map_mode = 0
	arena.configure(layout)
	for node in classic_nodes:
		node.visible = layout == null and (not node is OmniLight3D or hud.quality)
	if layout != null:
		map_art = ProcArt.new()
		add_child(map_art)
		map_art.construct(layout,art)
	hud.map_open = false
	hud.map_mode = map_mode
	hud.map_seed = fixed_seed
	hud.map_theme = theme_choice
	difficulty = difficulty_choice
	mixed_stress = mixed_choice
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
	hero.setup(art, "wanderer", PLAYER, ProcMap.world(layout.rooms[0].center) if layout != null else Vector2(-14.0, 1.3) if stress_size == 0 and training == null else Vector2.ZERO)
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
	elif layout != null:
		hud.lab_open = false
		if map_mode == -4:
			# Benchmark starts in the biggest ordinary encounter rather than
			# measuring an empty safe room. It remains a no-reward fixed map.
			var biggest := 0
			for i in layout.rooms.size():
				if i!=layout.guardian and layout.rooms[i].count>layout.rooms[biggest].count:
					biggest = i
			hero.pos = ProcMap.world(layout.rooms[biggest].center)
			update_camera(0)
		step_exploration(0.0)
	else:
		spawn_wave()
	arena.update_flow(hero.pos)
	arena.refresh_buckets(enemies)
	refresh_hud()
	publish_probe()

func select_difficulty(index: int) -> void:
	difficulty_choice = clampi(index,0,2)
	hud.difficulty_choice = difficulty_choice

func select_mixed(enabled: bool) -> void:
	mixed_choice = enabled
	hud.mixed_choice = enabled

func create_enemy(id: String, point: Vector2, affixes: Array, tier: int, summoned: bool = false, element: StringName = &"fire") -> Actor:
	var enemy := Actor.new()
	actors.add_child(enemy)
	var data := EnemyRules.spec_for(id,tier,affixes,element) if not summoned else Catalog.ENEMIES.cinderling.duplicate(true)
	if summoned:
		data.health = 28.0
		data.damage = 5.0
		data.size = 0.70
	enemy.affixes = affixes.duplicate()
	enemy.ward_element = element
	enemy.elite_strength = EnemyRules.DIFFICULTIES[tier].strength
	enemy.summoned = summoned
	enemy.setup(art,id,data,point)
	if not affixes.is_empty():
		enemy.identify_elite(EnemyRules.label(id,affixes,element))
		enemy.special_cooldown = rng.randf_range(2.0,5.0)
	enemy.recovery = rng.randf_range(0.15,0.85)
	enemies.append(enemy)
	living += 1
	return enemy

func spawn_wave() -> void:
	var amount := stress_size if stress_size > 0 else int(WAVE_SIZES[wave-1])
	var tier := 2 if stress_size > 0 and mixed_stress else 0 if stress_size > 0 else difficulty
	var rule: Dictionary = EnemyRules.DIFFICULTIES[tier]
	for i in amount:
		var id: String = Catalog.LEGACY_ENEMIES[i%Catalog.LEGACY_ENEMIES.size()] if stress_size > 0 and not mixed_stress else EnemyRules.composition(wave,tier,i)
		var point := find_spawn(i,amount)
		var affixes := []
		# Plain stress retains M05's identical monster mix for comparison.
		if (stress_size == 0 or mixed_stress) and (id == "cryptmaul" or rng.randf() < float(rule.elite)):
			affixes = EnemyRules.roll_affixes(rng,id,int(rule.max))
		var element: StringName = EnemyRules.ELEMENTS[rng.randi_range(0,3)] if "ward" in affixes else &"fire"
		create_enemy(id,point,affixes,tier,false,element)
	hud.announce(("混合菁英 · " if mixed_stress else "壓力測試 · ") + "%d 隻" % amount if stress_size else "第 %d 波 · %s" % [wave, Arena.ROOM_NAMES[wave-1]])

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
	combat.hero_immune = stress_size > 0 or map_mode == -4 or damage_lock > 0.0
	combat.crowded = living >= 50
	damage_lock = maxf(0.0, damage_lock - delta)
	var move := hud.movement() * hero.move_factor
	if not move.is_zero_approx():
		hero.pos = arena.move(hero.pos, move * WALK_SPEED * hero.stats.read(&"move_speed") * delta, hero.radius)
		if hero.swish <= 0.0:
			hero.facing = move.normalized()
	if layout != null:
		step_exploration(delta)
	if tick_id % 10 == 1:
		arena.update_flow(hero.pos)
	arena.refresh_buckets(enemies)
	if hud.auto_attack_held():
		var direction := hud.cursor_direction(hero.pos, camera)
		combat.cast("ash_strike", direction, not direction.is_zero_approx())
	if training == null or test_live:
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
	if living == 0 and training == null and layout == null:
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
	enemy_ai.step(delta)

func enemy_attack(enemy: Actor) -> void:
	enemy_ai.attack(enemy)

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
	art.high_quality(high and layout == null)
	refresh_render_scale()

func refresh_render_scale() -> void:
	# Low quality keeps improved clarity for ordinary exploration; dense crowds
	# use the previous low-resolution floor rather than dropping skill effects.
	var crowd := maxi(living,stress_size)
	var scale := 1.0 if combat.high_quality else 0.70 if crowd>=50 else 0.78 if crowd>=25 else 0.86
	if not is_equal_approx(get_viewport().scaling_3d_scale,scale):
		get_viewport().scaling_3d_scale = scale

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
	enemy_ai.release_warning(target)
	defeated[target] = 0.49
	if target.summoned:
		return
	kills += 1
	var room_index: int = room_owners.get(target,-1)
	if layout != null and room_index >= 0:
		var entry: Dictionary = layout.rooms[room_index]
		entry.remaining = maxi(0,entry.remaining-1)
		if entry.remaining == 0:
			complete_room(room_index)
	room_owners.erase(target)
	if stress_size != 0 or training != null or map_mode in [-3,-4]:
		return
	var area := layout.theme if layout != null else Arena.ROOM_NAMES.find(arena.room_name(target.pos.x))
	var rank: StringName = target.stats.rank
	var rank_bonus := 2 if rank == &"boss" else 1 if rank == &"elite" else 0
	var loot_wave := wave if layout == null else 3 if seals >= 3 or room_index == layout.guardian else 2 if seals > 0 else 1
	var roll := Loot.roll(gear_rng,target.kind,area,loot_wave,rank_bonus,gear.pity,gear.unlocked,difficulty,target.affixes)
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
	refresh_render_scale()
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
	hud.elite_labels.clear()
	var elite_bars := 0
	var animation_budget := 32 if combat.crowded and mixed_stress else 1000
	for enemy in enemies:
		var offset := enemy.pos - ground_center
		var draw := absf(offset.x) <= visible_half_width and absf(offset.y) <= visible_half_depth
		enemy.visible = draw
		var detailed := draw and (combat.high_quality or enemy.pos.distance_squared_to(hero.pos) <= 81.0)
		if combat.crowded and mixed_stress:
			# Keep nearby/active enemies animated; far crowd members still move and warn,
			# but don't evaluate every skeleton on every software-rendered frame.
			detailed = detailed and (enemy == focused_enemy or enemy.windup>0.0 or (animation_budget>0 and enemy.pos.distance_squared_to(hero.pos)<100.0))
			animation_budget -= int(detailed)
		enemy.sync_view(delta, not enemy.steering.is_zero_approx() and enemy.windup <= 0, detailed)
		if combat.crowded and enemy.vitality != null and not enemy.affixes.is_empty():
			# The gold contact marker remains on every elite. Near/focused elites get
			# full bars; cap redundant full-health bar geometry in dense crowds.
			var relevant := enemy == focused_enemy or (elite_bars < 8 and enemy.pos.distance_squared_to(hero.pos)<81.0)
			enemy.vitality.visible = relevant and detailed and enemy.alive
			elite_bars += int(enemy.vitality.visible)
		if detailed and enemy.alive and not enemy.elite_title.is_empty() and (enemy == focused_enemy or (hud.elite_labels.size() < 6 and enemy.pos.distance_squared_to(hero.pos)<100.0)):
			var at := Vector3(enemy.pos.x,2.55*float(enemy.spec.size),enemy.pos.y)
			hud.elite_labels.append({"point":camera.unproject_position(at),"name":enemy.elite_title,"affixes":enemy.affixes})
	combat.animate(delta)
	if stress_size == 0 and training == null and outcome.is_empty():
		field.update(pickups,hero.pos,camera,gear.floor_filter,delta)
	damage_flash = maxf(0.0, damage_flash - delta)
	hud.update_combat(hero.health, hero.maximum, combat.cooldowns, damage_flash)
	hud.cooldown_spans = combat.cooldown_spans
	hud.mana = hero.mana
	hud.max_mana = hero.stats.read(&"mana")
	hud.shield = hero.shield
	if stress_size > 0 or map_mode == -4:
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
	var point := Vector3(hero.pos.x,0,hero.pos.y) if layout != null else Vector3(clampf(hero.pos.x, -4.8, 4.8), 0.0, clampf(hero.pos.y, -7.5, 7.5))
	camera_anchor = camera_anchor.lerp(point, 1.0 - exp(-delta * 6.5)) if delta > 0 else point
	camera.position = camera_anchor + Vector3(0.0, 19.0, 18.4)
	camera.size = 23.0 if stress_size else 18.4 if layout != null else 20.6

func training_action(action: StringName, index: int) -> void:
	if training == null or not outcome.is_empty():
		return
	if action == &"visual_select" or action == &"visual_cast":
		if action == &"visual_select":
			visual_index = posmod(visual_index+index,Gems.ACTIVE.size())
		else:
			var id: String = Gems.ACTIVE[visual_index]
			hero.refill()
			combat.cooldowns[id]=0.0
			combat.cast(id,hero.facing,false)
		refresh_hud()
		publish_probe()
		return
	if action == &"enemy_kind":
		test_enemy = posmod(test_enemy+index,Catalog.ENEMY_ORDER.size())
	elif action == &"enemy_affix":
		test_affix = posmod(test_affix+2,EnemyRules.AFFIXES.size()+1)-1
	elif action == &"enemy_affix_two":
		test_affix_two = posmod(test_affix_two+2,EnemyRules.AFFIXES.size()+1)-1
	elif action == &"enemy_difficulty":
		test_difficulty = (test_difficulty+1)%3
	elif action == &"enemy_spawn":
		var id: String = Catalog.ENEMY_ORDER[test_enemy]
		var chosen := selected_affixes()
		start_run(-1)
		test_live = true
		var foe := create_enemy(id,Vector2(5.0,-1.7),chosen,test_difficulty)
		foe.recovery = 1.25
		if id == "bell_mender" or id == "shield_guard":
			var partner := create_enemy("bone_archer" if id == "shield_guard" else "cinderling",Vector2(6.0,0.0),[],test_difficulty)
			partner.health *= 0.45
		arena.refresh_buckets(enemies)
		refresh_hud()
		publish_probe()
		return
	else:
		pass
	if action in [&"enemy_kind",&"enemy_affix",&"enemy_affix_two",&"enemy_difficulty"]:
		refresh_hud()
		publish_probe()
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

func selected_affixes() -> Array:
	var selected := []
	var id: String = Catalog.ENEMY_ORDER[test_enemy]
	for i in [test_affix,test_affix_two if test_difficulty == 2 else -1]:
		if i >= 0:
			var affix: String = EnemyRules.AFFIXES.keys()[i]
			if EnemyRules.allowed(id,selected,affix):
				selected.append(affix)
	return selected

func record_probe_event(kind: StringName, _event: Dictionary) -> void:
	probe_events[kind] = probe_events.get(kind, 0) + 1

func refresh_hud() -> void:
	hud.floor_labels = field.labels
	hud.training_view = training.display(combat.clock, hero) if training != null else {}
	if training != null:
		hud.training_view.merge(combat.gem_diagnostics)
		hud.training_view["deployments"] = combat.deploy_counts()
		hud.training_view["builds"] = gems.slots().duplicate(true)
		hud.training_view["group"] = training_group
		hud.training_view["enemy_kind"] = Catalog.ENEMY_ORDER[test_enemy]
		hud.training_view["enemy_affix"] = test_affix
		hud.training_view["enemy_affix_two"] = test_affix_two
		hud.training_view["enemy_difficulty"] = test_difficulty
		hud.training_view["enemy_selected"] = selected_affixes()
		hud.training_view["enemy_live"] = test_live
		hud.training_view["enemy_ai"] = enemy_ai.diagnostics
		hud.training_view["visual_id"] = Gems.ACTIVE[visual_index]
		hud.training_view["visual_index"] = visual_index
	hud.player_conditions = hero.conditions.duplicate()
	hud.enemy_conditions = focused_enemy.conditions.duplicate() if is_instance_valid(focused_enemy) and focused_enemy.alive else {}
	hud.focus_name = EnemyRules.label(focused_enemy.kind,focused_enemy.affixes,focused_enemy.ward_element) if is_instance_valid(focused_enemy) and focused_enemy.alive and focused_enemy.kind in Catalog.ENEMIES else ""
	hud.focus_affixes = focused_enemy.affixes.duplicate() if not hud.focus_name.is_empty() else []
	hud.active_difficulty = test_difficulty if training != null and test_live else difficulty
	hud.update_status(arena.room_name(hero.pos.x) if layout == null else ProcMap.THEMES[layout.theme], wave, living, embers, stress_size)
	hud.map_data = map_snapshot()
	hud.update_diagnostics(Engine.get_frames_per_second(), living, combat.projectile_count(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

func publish_probe() -> void:
	if not browser_probe or hero == null:
		return
	var state := {"version":ProjectSettings.get_setting("application/config/version"), "position":[hero.pos.x, hero.pos.y], "movement":[hud.movement().x, hud.movement().y], "health":hero.health, "enemies":living, "projectiles":combat.projectile_count(), "cooldowns":combat.cooldowns, "last_chain_hits":combat.last_chain_hits, "kills":kills, "mode":stress_size, "outcome":outcome, "touch":not hud.mouse_mode, "width":get_viewport().get_visible_rect().size.x, "height":get_viewport().get_visible_rect().size.y, "quality":hud.quality, "facing":[hero.facing.x,hero.facing.y], "fps":Engine.get_frames_per_second(), "samples":perf_samples, "frames":Engine.get_process_frames(), "draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)}
	state.merge({"mana": hero.mana, "training": hud.training_view, "events": probe_events,
		"audio": combat.media.probe_cues, "icons": hud.combat_icons.size(), "effects": combat.visible_effect_count(), "particles": combat.probe_particle_count, "gems":gems.slots(), "gem_preset":gems.current, "gem_open":hud.gem_open, "gem_diagnostics":combat.gem_diagnostics, "gem_icons":hud.gem_icons.size(), "deployments":combat.deploy_counts(), "gem_trial":gems.trial})
	state.merge({"gear_open":hud.gear_panel.opened,"gear_items":gear.items,"gear_worn":gear.equipped,
		"gear_selected":hud.gear_panel.selected,"gear_preview":hud.gear_panel.preview,"gear_stats":hero.stats.values,
		"gear_drops":pickups.filter(func(entry: Dictionary) -> bool: return entry.kind == "gear").size(),
		"pending_loot":gear.pending,"owned_gems":gear.unlocked,"ember_wallet":gear.ember_total,"floor_filter":gear.floor_filter,
		"bag_tab":hud.gear_panel.tab,"bag_sort":hud.gear_panel.sort_mode,"bag_filter":hud.gear_panel.rarity_filter,
		"gem_feedback":hud.gem_feedback,"loot_icons":hud.gear_panel.icons.size(),"loot_labels":field.labels.size()})
	state["render_scale"] = get_viewport().scaling_3d_scale
	state["dungeon"] = map_snapshot()
	state["map_open"] = hud.map_open
	state["map_seed"] = hud.map_seed
	state["map_theme"] = hud.map_theme
	state["map_difficulty_choice"] = hud.difficulty_choice
	state.merge({"difficulty":difficulty,"mixed_stress":mixed_stress,"enemy_ai":enemy_ai.diagnostics,"summons":enemy_ai.summon_total,"zones":enemy_ai.zones.size(),"affix_icons":hud.affix_icons.size(),"monster_types":enemies.filter(func(e): return e.alive).map(func(e): return e.kind),"elite_count":enemies.filter(func(e): return e.alive and not e.affixes.is_empty()).size()})
	JavaScriptBridge.eval("window.__M01 = " + JSON.stringify(state))

func explore_action(action: StringName, value: int) -> void:
	match action:
		&"theme":
			theme_choice = posmod(value,ProcMap.THEMES.size())
			hud.map_theme = theme_choice
		&"seed":
			fixed_seed = posmod(fixed_seed+value,4294967296)
			hud.map_seed = fixed_seed
		&"seed_set":
			fixed_seed = clampi(value,0,4294967295)
			hud.map_seed = fixed_seed
		&"start":
			start_run(value)
		&"settle":
			if guardian_defeated and layout != null and outcome.is_empty():
				finish("clear")

func step_exploration(delta: float) -> void:
	var index := layout.room_at(hero.pos)
	if index != current_room:
		current_room = index
		map_art.update_visibility(hero.pos)
		if index >= 0:
			var room := layout.rooms[index]
			room.visited = true
			if not room.active:
				room.active = true
				hud.announce(ProcMap.TYPES[room.type])
				if room.type==0:
					room.completed = true
				else:
					activate_room(index)
	if tick_id%10 == 1:
		map_art.update_visibility(hero.pos)
	if index < 0:
		return
	var room := layout.rooms[index]
	if room.type in [4,5] and not room.claimed and hero.pos.distance_to(ProcMap.world(room.center))<=1.4:
		room.claimed = true
		room.completed = true
		map_art.claim(index)
		if room.type == 4:
			bonus_reward(hero.pos,2)
			hud.announce("寶箱已領取")
		else:
			hero.stats.set_modifier(&"dungeon_altar",{&"attack_damage":{"flat":8.0},&"spell_damage":{"flat":8.0},&"mana_regen":{"flat":2.0}})
			hero.refill()
			hud.announce("祭壇已強化 · 生命法力恢復")
	# Poison pockets in cave ambush rooms, visible on the ground and avoidable.
	hazard_clock = maxf(0.0,hazard_clock-delta)
	if layout.theme==2 and room.type==6 and not room.completed and hero.pos.distance_to(ProcMap.world(room.center))<2.2 and hazard_clock<=0:
		hazard_clock = 1.6
		combat.effect(ProcMap.world(room.center),0.1,Color("#9dc86a"),0.7,Vector3(4.4,0.035,4.4),"disc")
		if map_mode != -4:
			var event := combat.make_event(null,"cave_poison",&"poison",[&"area"])
			combat.damage(hero,6.0,event,Color("#9dc86a"))

func activate_room(index: int) -> void:
	var room := layout.rooms[index]
	# No actor creation before a room is entered. Each plan is deterministic.
	for spawn in room.spawns:
		rng.seed = spawn.seed
		var id: String = spawn.kind
		var affixes := []
		var rule: Dictionary = EnemyRules.DIFFICULTIES[difficulty]
		var elite_chance := float(rule.elite)+ (0.18 if room.type==3 else 0.06 if room.type in [2,6,7] else 0.0)
		if spawn.elite or rng.randf()<elite_chance:
			affixes = EnemyRules.roll_affixes(rng,id,int(rule.max))
		var element: StringName = EnemyRules.ELEMENTS[rng.randi_range(0,3)] if "ward" in affixes else &"fire"
		var enemy := create_enemy(id,spawn.point,affixes,difficulty,false,element)
		room_owners[enemy] = index
		enemy.recovery = maxf(enemy.recovery,0.75)
	arena.refresh_buckets(enemies)

func complete_room(index: int) -> void:
	var room := layout.rooms[index]
	if room.completed:
		return
	room.completed = true
	map_art.clear_hazard(index)
	if room.seal:
		seals += 1
		hud.announce("地下城印記 %d / 3" % seals)
		if seals == 3:
			arena.unlock_gate()
			map_art.barrier.hide()
			hud.announce("三枚印記 · 守衛房已開啟")
	if room.type == 6 and not room.claimed:
		room.claimed = true
		bonus_reward(ProcMap.world(room.center),2)
	if index == layout.guardian:
		guardian_defeated = true
		hud.announce("守衛已擊敗 · 可結算或繼續探索")

func bonus_reward(point: Vector2, loot_wave: int) -> void:
	if map_mode != -2:
		return
	var roll := Loot.roll(gear_rng,"cryptmaul",layout.theme,loot_wave,1,Loot.PITY-1,gear.unlocked,difficulty)
	# Bonus caches are guaranteed gear but do not consume or advance kill pity.
	place_reward(point,roll)

func map_snapshot() -> Dictionary:
	if layout == null:
		return {}
	var rooms: Array = []
	var remaining := 0
	var visited := 0
	var chests := 0
	var active := 0
	for r in layout.rooms:
		remaining += int(r.remaining)
		visited += int(r.visited)
		chests += int(r.type==4 and not r.claimed)
		active += int(r.active and not r.completed)
		rooms.append({"cell":[r.cell.x,r.cell.y],"type":r.type,"visited":r.visited,"complete":r.completed,"seal":r.seal,"claimed":r.claimed,"remaining":r.remaining})
	var edges: Array = []
	for e in layout.links:
		edges.append([e.x,e.y])
	return {"theme":layout.theme,"seed":layout.seed_value,"mode":map_mode,"rooms":rooms,"links":edges,"seals":seals,"guardian":guardian_defeated,"guardian_room":layout.guardian,"remaining":remaining,"total":layout.total,"visited":visited,"chests":chests,"active_rooms":active,"room":current_room,"player":[hero.pos.x,hero.pos.y],"chunks":map_art.visible_chunks}
