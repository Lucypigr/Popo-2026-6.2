extends SceneTree
const Dungeon = preload("res://game/dungeon.tscn")
const Plan = preload("res://game/procedural_map.gd")
const Arena = preload("res://game/arena.gd")
const Gear = preload("res://game/gear.gd")
var checks := 0
var failures := 0
var game

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL M07: ",label)

func go_room(index: int) -> void:
	# Travel the actual reachable tile graph using the production movement and
	# room activation path, rather than teleport into a locked room.
	var layout: Plan = game.layout
	var from := layout.tile_at(game.hero.pos)
	var target: Vector2i = layout.rooms[index].center
	var previous := {from:from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head<queue.size() and not previous.has(target):
		var p := queue[head]
		head += 1
		for d: Vector2i in Plan.DIRECTIONS:
			var next := p+d
			if not previous.has(next) and game.arena.walkable(Plan.world(next),game.hero.radius):
				previous[next]=p
				queue.append(next)
	check(previous.has(target),"Walkable route to room %d" % index)
	if not previous.has(target):
		return
	var path: Array[Vector2i] = []
	var p := target
	while p!=from:
		path.push_front(p)
		p=previous[p]
	for tile in path:
		var to := Plan.world(tile)
		game.hero.pos = game.arena.move(game.hero.pos,to-game.hero.pos,game.hero.radius)
		game.step_exploration(0.0)
	check(game.hero.pos.distance_to(Plan.world(target))<0.1,"Physical traversal to room centre")

func kill_room(index: int) -> void:
	for enemy in game.enemies.duplicate():
		if enemy.alive and game.room_owners.get(enemy,-1)==index:
			enemy.health=1.0
			var event: Dictionary = game.combat.make_event(game.hero,"fixture",&"physical",[&"attack"])
			for attempt in 5:
				if enemy.alive:
					game.combat.damage(enemy,100000.0,event,Color.WHITE)
	check(game.layout.rooms[index].remaining==0,"Room completion through combat signal")

func run() -> void:
	var plan := Plan.new()
	var arena := Arena.new()
	var variant_counts := {}
	for seed in 324:
		var theme := seed%3
		var tier := (seed/3)%3
		plan.build(430000+seed,theme,tier)
		check(plan.validate(),"Seed %d topology and gate" % seed)
		variant_counts[plan.rooms.size()] = true
		arena.configure(plan)
		arena.update_flow(Plan.world(plan.rooms[0].center))
		var safe := true
		for i in plan.rooms.size():
			var entry: Dictionary = plan.rooms[i]
			var seen := {}
			for spawn in entry.spawns:
				var c := arena.cell_at(spawn.point)
				safe = safe and arena.walkable(spawn.point,0.72) and not seen.has(c)
				seen[c]=true
				safe = safe and (arena.distances[arena.index(c)]<10000 if i!=plan.guardian else arena.distances[arena.index(c)]==10000)
		check(safe,"Seed %d spawn radius and closed-gate flow" % seed)
		arena.unlock_gate()
		arena.update_flow(Plan.world(plan.rooms[0].center))
		var guard := arena.cell_at(Plan.world(plan.rooms[plan.guardian].center))
		check(arena.distances[arena.index(guard)]<10000,"Seed %d unlocked flow" % seed)
		if seed%36 == 0:
			var signature := str(plan.rooms)+str(plan.links)+str(plan.tiles)
			var same:=Plan.new()
			same.build(430000+seed,theme,tier)
			check(signature==str(same.rooms)+str(same.links)+str(same.tiles),"Seed reproducibility")
	check(variant_counts.size()==5,"All five room counts")
	arena.free()
	game = Dungeon.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	var initial_pending: int = game.gear.pending.size()
	var initial_pity: int = game.gear.pity
	var initial_currency: int = game.gear.ember_total
	var gear_items: Array = game.gear.items.duplicate(true)
	var loaded_models := {}
	game.hud.toggle_map()
	for tier in 3:
		game.hud.map_press(Vector2(854+70*tier,264))
		check(game.difficulty_choice==tier,"Difficulty button hitbox")
	for theme in 3:
		game.hud.map_press(Vector2(925,161+theme*34))
		check(game.theme_choice==theme,"Theme button hitbox")
	game.hud.map_open=false
	for theme in 3:
		for tier in 3:
			game.theme_choice=theme
			game.difficulty_choice=tier
			game.fixed_seed=717711+theme*10+tier
			game.start_run(-3)
			check(game.layout!=null and game.living==0 and game.layout.rooms[0].visited,"Safe start, lazy encounters")
			if game.layout==null:
				continue
			loaded_models.merge(game.map_art.resources)
			check(game.layout.theme==theme and game.difficulty==tier,"Theme and tier actually selected")
			var layout: Plan = game.layout
			var landmark := -1
			for i in layout.rooms.size():
				var entry: Dictionary = layout.rooms[i]
				if entry.seal:
					go_room(i)
					check(not game.enemies.is_empty() and entry.active,"Room entry spawns encounter")
					kill_room(i)
				if entry.type==4:
					landmark=i
			check(game.seals==3 and game.arena.gate_open,"Three seals open guardian")
			go_room(layout.guardian)
			kill_room(layout.guardian)
			check(game.guardian_defeated and game.outcome.is_empty(),"Guardian clear allows continued exploration")
			go_room(landmark)
			check(layout.rooms[landmark].claimed,"Chest interaction")
			var before: int = game.kills
			go_room(landmark)
			check(game.kills==before and layout.rooms[landmark].claimed,"Re-entry doesn't spawn or repeat chest")
			for i in layout.rooms.size():
				if layout.rooms[i].type==5:
					go_room(i)
					check(layout.rooms[i].claimed and game.hero.stats.modifiers.has(&"dungeon_altar"),"Altar restores and buffs")
			game.explore_action(&"settle",0)
			check(game.outcome=="clear","Optional settlement")
			check(game.gear.pending.size()==initial_pending and game.gear.pity==initial_pity and game.gear.ember_total==initial_currency and game.gear.items==gear_items,"Practice cannot modify formal loot")
	check(loaded_models.size()>=12,"Actually loaded scene assets")
	game.theme_choice=0
	game.difficulty_choice=0
	game.start_run(-2)
	var seed_value: int = game.last_seed
	game.start_run(-2)
	check(seed_value!=game.last_seed,"Normal adventure new seed")
	var layout: Plan = game.layout
	var chest := -1
	for i in layout.rooms.size():
		if layout.rooms[i].type==4:
			chest=i
	go_room(chest)
	var after: int = game.gear.pending.size()
	check(after==initial_pending+1,"Real chest queues one durable reward")
	go_room(chest)
	check(game.gear.pending.size()==after,"Real chest single reward")
	var ambush := -1
	for i in layout.rooms.size():
		if layout.rooms[i].type==6:
			ambush=i
			break
	game.gear.pity = 16
	go_room(ambush)
	var before_kill: int = game.gear.pending.size()
	kill_room(ambush)
	check(game.gear.pending.size()>=before_kill+2,"Normal monster pity and ambush bonus both enter durable pending list")
	check(layout.rooms[ambush].claimed,"Ambush bonus marked claimed")
	var after_ambush: int = game.gear.pending.size()
	game.complete_room(ambush)
	check(game.gear.pending.size()==after_ambush,"Repeat completion cannot duplicate ambush reward")
	after = after_ambush
	var restored := Gear.new()
	restored.restore()
	check(restored.pending.size()==after and not restored.pending.is_empty(),"Queued rewards survive restore")
	# A full-width reserve prevents even a worst-case run losing gear/gems.
	var original_pending: Array = game.gear.pending.duplicate(true)
	while game.gear.pending.size()<=Gear.PENDING_LIMIT-Plan.REWARD_RESERVE:
		game.gear.pending.append({"id":game.gear.next_id,"kind":"gem","gem":"soul_ember"})
		game.gear.next_id += 1
	var old_seed: int = game.last_seed
	game.start_run(-2)
	check(game.last_seed==old_seed and game.hud.gear_panel.opened,"Insufficient reward reserve blocks new formal expedition")
	game.gear.pending.assign(original_pending)
	game.hud.gear_panel.opened = false
	game.gear.save()
	game.start_run(0)
	check(game.layout==null and game.living==12 and game.arena.grid==Arena.GRID,"Classic mode unchanged")
	game.start_run(25)
	check(game.layout==null and game.living==25,"Classic pressure mode unchanged")
	print("M07 regression: %d checked, %d failed" % [checks,failures])
	game.free()
	quit(1 if failures else 0)
