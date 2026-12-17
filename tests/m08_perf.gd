extends SceneTree
const Dungeon = preload("res://game/dungeon.tscn")
func _initialize() -> void:
	call_deferred("run")
func build(game, id: String, supports: Array, slot: int) -> void:
	var mods := ["","","",""]
	for i in supports.size():
		mods[i]=supports[i]
	game.gems.presets[0][slot]={"active":id,"supports":mods,"links":[true,true,true,true]}
	game.gems.rebuild()
	game.apply_gems()
func run() -> void:
	var game = Dungeon.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	for population in [25,50,100,-4]:
		for mode in ["base","deploy","projectile"]:
			game.select_mixed(population!=25)
			game.start_run(population)
			await process_frame
			game.hero.stats.set_modifier(&"perf", {&"mana":{"flat":5000.0},&"mana_regen":{"flat":1000.0},&"health":{"flat":100000.0}})
			game.hero.refill()
			if mode=="deploy":
				build(game,"bone_servant",["legion","swift_minion","persistent"],0)
				build(game,"ash_archer",["legion","homing","volley"],1)
				build(game,"arc_monolith",["swift_minion","chain","persistent"],2)
			elif mode=="projectile":
				build(game,"storm_orb",["split","homing","comet_trail","volley"],0)
				build(game,"return_blade",["pierce","volley","burst","far_shot"],1)
				build(game,"soul_ember",["split","pierce","chain","burst"],2)
			else:
				build(game,"soul_ember",[],0)
				build(game,"rime_edge",[],1)
				build(game,"vault_thunder",[],2)
			var windows: Array[float] = []
			var peak := 0
			for w in 5:
				var began := Time.get_ticks_usec()
				for i in 180:
					if i%45==0:
						for slot in game.gems.slots():
							game.combat.cast(slot.active,Vector2.RIGHT,false)
					game._physics_process(1.0/60.0)
					game.combat.animate(1.0/60.0)
					peak=maxi(peak,game.combat.projectile_count())
				windows.append((Time.get_ticks_usec()-began)/180000.0)
			windows.sort()
			print("M08_CPU ",JSON.stringify({"population":population,"mode":mode,"median_ms":windows[2],"samples":windows,"peak_bolts":peak,"deploy":game.combat.deploy_counts(),"hits":game.combat.gem_diagnostics.hits}))
	game.free()
	quit()
