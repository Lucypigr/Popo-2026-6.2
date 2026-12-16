extends SceneTree
## Reproducible fixed-step CPU timing, deliberately no renderer FPS claims.
const Dungeon = preload("res://game/dungeon.tscn")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = Dungeon.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	var modes := [false,true] if game.has_method("select_mixed") else [false]
	for population in [25,50,100]:
		for mixed in modes:
			if game.has_method("select_mixed"):
				game.select_mixed(mixed)
			game.start_run(population)
			await process_frame
			for i in 120:
				game._physics_process(1.0/60.0)
				game.combat.animate(1.0/60.0)
			var windows: Array[float] = []
			for round_id in 5:
				var began := Time.get_ticks_usec()
				for i in 180:
					game._physics_process(1.0/60.0)
					game.combat.animate(1.0/60.0)
				windows.append((Time.get_ticks_usec()-began)/180_000.0)
			windows.sort()
			print("CPU ",JSON.stringify({"version":ProjectSettings.get_setting("application/config/version"),"n":population,"mixed":mixed,"median_ms":windows[2],"samples":windows}))
	game.queue_free()
	await process_frame
	quit()
