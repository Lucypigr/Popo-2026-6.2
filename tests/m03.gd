extends SceneTree
const Dungeon = preload("res://game/dungeon.tscn")
const Gems = preload("res://game/gems.gd")
const Catalog = preload("res://game/catalog.gd")
const Actor = preload("res://game/actor.gd")
const Context = preload("res://game/combat_context.gd")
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
func capture(kind: StringName, event: Dictionary) -> void:
	events.append([kind,event])
func count(kind: StringName) -> int:
	return events.filter(func(e): return e[0]==kind).size()
func advance(seconds: float) -> void:
	for i in ceili(seconds*60):
		game.combat.tick(1.0/60)
func fixture(id: String, ids: Array) -> void:
	# Use the real build compiler and same registration route as the editor.
	var slot := {"active":id,"supports":["","","",""],"links":[true,true,true,true]}
	for i in ids.size():
		slot.supports[i]=ids[i]
	game.gems.presets[0][0] = slot
	for i in range(1,3):
		if game.gems.presets[0][i].active==id:
			game.gems.presets[0][i].active="frost_nova" if id!="frost_nova" else "ember_field"
	game.gems.current=0
	game.gems.rebuild()
	game.apply_gems()
func fresh(group: bool = false) -> void:
	game.start_run(-1)
	if group:
		game.training_action(&"group",0)
	game.hero.stats.set_modifier(&"deterministic",{&"critical":{"flat":-1.0}})
	game.hero.health = 80
	events.clear()
func run() -> void:
	var g := Gems.new()
	check(Gems.LEGACY_ACTIVE.size()==8 and Gems.LEGACY_SUPPORT.size()==12,"8 active and 12 supports")
	for id in Gems.ACTIVE+Gems.SUPPORT.keys():
		check(load("res://assets/gems/icons/"+id+".svg") is Texture2D,"Unique icon "+id)
	for id in Gems.ACTIVE.slice(3):
		check(load("res://assets/gems/audio/"+id+".wav") is AudioStream,"New cast audio "+id)
	var slot: Dictionary = g.slots()[0]
	slot.supports=["split","split","wide","pierce"]
	slot.links=[true,true,true,false]
	var compiled := Gems.compile(slot)
	check(compiled.valid==["split"],"Duplicate, incompatible, unlinked ignored")
	slot.supports[0]=""
	slot.supports[1]=""
	check(Gems.compile(slot).valid.is_empty(),"Removing restores original effects")
	check(Gems.compile(slot).spec.mana==Catalog.SKILLS[slot.active].mana,"Removing restores original mana")
	slot.supports=["pierce","split","",""]
	slot.links=[true,true,true,true]
	var ordered := Gems.compile(slot)
	slot.supports=["split","pierce","",""]
	check(Gems.compile(slot)==ordered,"Stable modifier order")
	check(not g.change_active(0,"rime_edge"),"Duplicate active rejected")
	check(not g.change_support(0,2,"split"),"Duplicate support rejected")
	var fixture_path := "user://m03_test_builds.json"
	for suffix: String in ["",".bak",".new"]:
		DirAccess.remove_absolute(fixture_path + suffix)
	g.save_path = fixture_path
	g.legacy_path = ""
	g.select(2)
	g.change_support(0,0,"burst")
	g.toggle_link(0,0)
	var restored := Gems.new()
	restored.save_path = fixture_path
	restored.legacy_path = ""
	restored.restore()
	check(restored.current==2 and restored.slots()[0].supports[0]=="burst" and not restored.slots()[0].links[0],"Save restores preset, ID and link")
	for suffix: String in ["",".bak",".new"]:
		DirAccess.remove_absolute(fixture_path + suffix)

	game=Dungeon.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.combat.combat_event.connect(capture)
	for build in Gems.FIXTURES.slice(0,6):
		var id: String = build[0]
		var support: Array = build[1]
		fresh(true)
		fixture(id,support)
		check(game.gems.compiled[id].valid.size()==support.size(),"Fixture all compatible "+id)
		var mana: float = game.hero.mana
		check(game.combat.cast(id,Vector2.RIGHT,true),"Real cast "+id)
		var cast_event: Dictionary = events.filter(func(e): return e[0]==&"cast")[0][1]
		advance(4.0)
		check(game.training.total>0.0,"Actual damage "+id)
		check(mana>game.hero.mana,"Mana consumed "+id)
		check(cast_event.context.remaining>=0 and count(&"trigger")<=Context.MAX_TRIGGERS,"Bounded derived events "+id)
		check(game.combat.trigger_queue.is_empty() and game.combat.timed.is_empty(),"Events terminate "+id)
		match id:
			"soul_ember":
				check(count(&"trigger")>=3,"Split and burst trigger")
				check(game.combat.gem_diagnostics.hits>=3,"Projectile multiple targets")
			"vault_thunder":
				check(count(&"trigger")==1,"One echo, no self recursion")
				check(game.combat.gem_diagnostics.hits>=6,"Chain and echo hit several")
			"corrosion_spear":
				check(game.training.dummy.conditions.has(&"poison") or count(&"ailment")>=2,"Poison applied")
				check(game.combat.gem_diagnostics.hits>=2,"Pierce reaches next target")
			"rime_edge":
				check(count(&"trigger")>0,"Aftershock triggers")
				check(count(&"ailment")>0,"Cold ailments")
			"earth_rend":
				check(count(&"kill")>0 and count(&"trigger")>0,"Disaster triggers on actual kill")
			"blade_storm":
				check(game.hero.health>80.0,"Leech restores life")
				check(game.combat.gem_diagnostics.hits>=5,"Spin has repeated hits")
		print("BUILD ",id," damage=",game.training.total," hits=",game.combat.gem_diagnostics.hits," triggers=",game.combat.gem_diagnostics.triggers," mana=",game.combat.gem_diagnostics.mana)
	for id in ["ember_field","frost_nova"]:
		fresh()
		fixture(id,[])
		check(game.combat.cast(id,Vector2.RIGHT,true),"New skill casts "+id)
		advance(3.4)
		check(game.training.total>0,"New skill real damage "+id)
	fresh()
	# Dense durable targets demonstrate pierce -> chain and root budget cap even with split/burst.
	for point in [Vector2(4,0),Vector2(6,0),Vector2(8,0),Vector2(8,1.4),Vector2(6,-1.8),Vector2(4,2.2)]:
		var dummy := Actor.new()
		game.actors.add_child(dummy)
		dummy.setup(game.art,"training_dummy",{"health":100000.0,"size":1.0,"color":Color.WHITE},point)
		game.enemies.append(dummy)
	game.arena.refresh_buckets(game.enemies)
	fixture("soul_ember",["split","pierce","chain","burst"])
	check(game.combat.cast("soul_ember",Vector2.RIGHT,true),"All four projectile modifiers cast")
	var root_event: Dictionary = events.filter(func(e):return e[0]==&"cast")[0][1]
	advance(3.0)
	check(game.combat.gem_diagnostics.hits>6,"Composite projectile hits")
	check(game.combat.gem_diagnostics.triggers<=12 and root_event.context.remaining>=0,"Composite trigger budget")
	check(root_event.context.visited.keys().any(func(k):return String(k[1]).ends_with(":chain")),"Projectile actually chains after piercing")
	check(game.combat.trigger_queue.is_empty() and game.combat.projectile_count()==0,"Composite events terminate")
	fresh()
	fixture("soul_ember",["ice"])
	check(game.combat.cast("soul_ember",Vector2.RIGHT,true),"Conversion cast")
	fixture("soul_ember",[])
	advance(.35)
	var hit: Dictionary = events.filter(func(e): return e[0]==&"hit")[0][1]
	check(hit.damage.has(&"cold") and hit.damage.has(&"fire"),"In-flight snapshot survives reconfiguration")
	fresh()
	game.hud.toggle_gems()
	var saved: Vector2 = game.hero.pos
	game.hud.request_skill(1,Vector2.RIGHT,0)
	game._physics_process(0.5)
	check(game.combat.cooldowns.is_empty() and game.hero.pos==saved,"Modal blocks battle")
	game.hud.toggle_gems()
	game.hud.request_skill(1,Vector2.RIGHT,0)
	check(not game.combat.cooldowns.is_empty(),"Closing config resumes skills")
	game.queue_free()
	print("M03 regression: %d checked, %d failed" % [cases,failures])
	quit(int(failures!=0))
