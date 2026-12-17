extends SceneTree
const Dungeon = preload("res://game/dungeon.tscn")
const Gems = preload("res://game/gems.gd")
const Catalog = preload("res://game/catalog.gd")
const Actor = preload("res://game/actor.gd")
var game
var cases := 0
var failures := 0
var events: Array = []
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String) -> void:
	cases += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",label)
func advance(seconds: float) -> void:
	for i in ceili(seconds*60):
		game.combat.tick(1.0/60)
func fixture(id: String, ids: Array) -> Dictionary:
	var slot := {"active":id,"supports":["","","",""],"links":[true,true,true,true]}
	for i in ids.size():
		slot.supports[i]=ids[i]
	game.gems.presets[0][0] = slot
	game.gems.presets[0][1].active="rime_edge" if id!="rime_edge" else "soul_ember"
	game.gems.presets[0][2].active="vault_thunder" if id!="vault_thunder" else "frost_nova"
	game.gems.current=0
	game.gems.rebuild()
	game.apply_gems()
	return game.gems.compiled[id]
func fresh() -> void:
	game.start_run(-1)
	game.hero.stats.set_modifier(&"deterministic",{&"critical":{"flat":1.0}})
	game.hero.health = 80
	for point in [Vector2(1.9,0),Vector2(3.8,0),Vector2(5.5,0),Vector2(6.6,1.2),Vector2(3.5,-1.6),Vector2(7.5,0),Vector2(9.0,0)]:
		var dummy := Actor.new()
		game.actors.add_child(dummy)
		dummy.setup(game.art,"training_dummy",{"health":100000.0,"size":0.9,"color":Color.WHITE,"stats":{&"armor":20.0}},point)
		game.enemies.append(dummy)
	game.arena.refresh_buckets(game.enemies)
	events.clear()
func roots_safe() -> bool:
	for event in events:
		if event.has("context") and (event.context.remaining<0 or int(event.get("depth",0))>4 or event.context.visited.size()>12):
			return false
	return true
func run() -> void:
	check(Gems.ACTIVE.size()==30 and Gems.SUPPORT.size()==40,"70 stable ids")
	var g := Gems.new()
	g.available=["soul_ember","rime_edge","vault_thunder"]
	var stored := g.presets.duplicate(true)
	g.set_trial(true)
	check(g.change_active(0,"bone_servant") and g.change_support(0,0,"legion"),"Trial all available")
	check(g.load_fixture(0,6) and g.slots()[0].active=="edge_thrust","Trial fixture button route")
	g.set_trial(false)
	check(g.presets==stored and not g.owns("bone_servant"),"Trial restores official inventory and configuration")
	for id in Gems.ACTIVE+Gems.SUPPORT.keys():
		check(ResourceLoader.exists("res://assets/gems/icons/"+id+".svg"),"Icon "+id)
	game = Dungeon.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.combat.combat_event.connect(func(_kind,event): events.append(event))
	for id in Gems.ACTIVE:
		fresh()
		fixture(id,[])
		check(game.combat.cast(id,Vector2.RIGHT,true),"Cast "+id)
		advance(5.0)
		var spec: Dictionary = Catalog.SKILLS[id]
		if spec.get("role","")=="guard" or spec.kind==&"ward":
			check(game.hero.shield>0 or game.hero.stats.read(&"armor")>0,"Defensive effect "+id)
		else:
			check(game.training.total>0,"Damage "+id)
		check(roots_safe(),"Root limits "+id)
		print("ACTIVE ",id," damage=",snappedf(game.training.total,.1)," hits=",game.combat.gem_diagnostics.hits)
	for build in Gems.FIXTURES:
		fresh()
		var id: String = build[0]
		var mods: Array = build[1]
		var data := fixture(id,mods)
		check(data.valid.size()==mods.size(),"Build compatible "+id)
		check(game.combat.cast(id,Vector2.RIGHT,true),"Build cast "+id)
		advance(5.0)
		check(game.training.total>0 and roots_safe(),"Build actual damage & bounds "+id)
		print("BUILD ",id," damage=",snappedf(game.training.total,.1)," dps=",snappedf(game.training.total/5.0,.1)," hits=",game.combat.gem_diagnostics.hits," triggers=",game.combat.gem_diagnostics.triggers," mana=",snappedf(game.combat.gem_diagnostics.mana,.01))
	for support in Gems.SUPPORT:
		var selected := ""
		for id in Gems.ACTIVE:
			if Gems.reason(id,support).is_empty():
				selected = id
				break
		check(not selected.is_empty(),"Support compatible "+support)
		if selected.is_empty():
			continue
		fresh()
		var data := fixture(selected,[support])
		check(data.valid==[support] and data.spec.mana>Catalog.SKILLS[selected].mana,"Support active/cost "+support)
		check(game.combat.cast(selected,Vector2.RIGHT,true),"Support cast "+support)
		advance(3.0)
		check(roots_safe(),"Support bounded "+support)
		var slot: Dictionary = game.gems.slots()[0]
		slot.links[0]=false
		check(Gems.compile(slot).valid.is_empty(),"Disconnect "+support)
	# Compare actual hit/event outcomes, not only tooltip data.
	for row in [["soul_ember","returning"],["soul_ember","comet_trail"],["soul_ember","volley"],["edge_thrust","double_slash"],["armor_hammer","ground_charge"],["armor_hammer","crit_cast"]]:
		fresh()
		fixture(row[0],[row[1]])
		game.combat.cast(row[0],Vector2.RIGHT,true)
		advance(3.5)
		check(game.combat.gem_diagnostics.triggers>0 and roots_safe(),"Actual derived behavior "+row[1])
	fresh()
	fixture("soul_ember",["homing"])
	game.combat.cast("soul_ember",Vector2(1,0.6),true)
	var d: Vector2 = game.combat.bolts[0].direction
	advance(0.18)
	check(game.combat.bolts[0].direction != d,"Projectile actual homing turn")
	for row in [["fire_convert",&"fire"],["lightning_convert",&"lightning"],["poison_convert",&"poison"]]:
		fresh()
		fixture("edge_thrust",[row[0]])
		game.combat.cast("edge_thrust",Vector2.RIGHT,true)
		check(events.any(func(e): return e.get("damage",{}).has(row[1])),"Actual mixed damage "+row[0])
	fresh()
	fixture("armor_hammer",["concussion","shield_charge"])
	game.combat.cast("armor_hammer",Vector2.RIGHT,true)
	check(game.hero.shield>0 and game.enemies.any(func(e):return e.conditions.has(&"chill")),"Shield charge and concussive slow")
	fresh()
	fixture("crystal_armor",["retaliate"])
	game.combat.cast("crystal_armor",Vector2.RIGHT,true)
	var hostile: Dictionary = game.combat.make_event(game.enemies[0],"ash_strike",&"physical",[&"attack"])
	game.combat.damage(game.hero,10,hostile,Color.WHITE)
	advance(0.3)
	check(game.combat.gem_diagnostics.triggers>0,"Actual damage retaliation")
	fresh()
	fixture("soul_ember",["kill_mana"])
	for foe in game.enemies:
		foe.health=1
		foe.kind="practice_target"
	game.combat.cast("soul_ember",Vector2.RIGHT,true)
	var after: float = game.hero.mana
	advance(0.5)
	check(game.hero.mana>after,"Kill restores mana")
	fresh()
	fixture("earth_trap",["timed_blast"])
	game.combat.cast("earth_trap",Vector2.LEFT,true)
	check(game.combat.deploy_counts().trap==1,"Trap armed")
	advance(2.2)
	check(game.combat.deploy_counts().trap==0,"Timed trap detonates without a nearby target")

	fresh()
	var data := fixture("soul_ember",["ice","lightning_convert","far_shot","close_shot"])
	check(data.valid==["ice","far_shot"] and data.rejected.size()==2,"Conversions and distance conflicts")
	fresh()
	fixture("bone_servant",["legion","swift_minion","persistent"])
	for i in 12:
		game.hero.mana=1000
		game.combat.cooldowns.clear()
		game.combat.cast("bone_servant",Vector2.RIGHT,true)
	check(game.combat.deploy_counts().minion==4,"Per skill minion cap")
	fixture("ash_archer",["legion"])
	for i in 6:
		game.hero.mana=1000
		game.combat.cooldowns.clear()
		game.combat.cast("ash_archer",Vector2.RIGHT,true)
	check(game.combat.deploy_counts().minion==6,"Global minion cap")
	for id in ["burn_pillar","arc_monolith"]:
		fixture(id,[])
		for i in 5:
			game.hero.mana=1000
			game.combat.cooldowns.clear()
			game.combat.cast(id,Vector2.RIGHT,true)
	check(game.combat.deploy_counts().totem==3,"Totem cap")
	for id in ["earth_trap","frost_trap","venom_trap"]:
		fixture(id,["trap_network"])
		for i in 4:
			game.hero.mana=1000
			game.combat.cooldowns.clear()
			game.combat.cast(id,Vector2.RIGHT,true)
	check(game.combat.deploy_counts().trap==8,"Trap cap")
	advance(3.0)
	check(roots_safe() and game.combat.timed.size()<=24 and game.combat.projectile_count()<=96,"Mixed deployment bounded")
	advance(40.0)
	check(game.combat.deployed.is_empty() and game.combat.trigger_queue.is_empty(),"Deployments expire")
	check(game.combat.deploy_pool.values().all(func(pool):return pool.all(func(node):return node.process_mode==Node.PROCESS_MODE_DISABLED and not node.visible)),"Inactive pooled models do not animate")
	game.start_run(0)
	check(not game.gems.trial and game.combat.deployed.is_empty(),"Exit restores official state")
	game.queue_free()
	print("M08 regression: %d checked, %d failed" % [cases,failures])
	quit(int(failures!=0))
