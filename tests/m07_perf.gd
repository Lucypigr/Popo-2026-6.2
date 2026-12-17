extends SceneTree
## Fixed-step CPU time, separate from rendered Web FPS. Move within a populated room.
const Dungeon = preload("res://game/dungeon.tscn")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game = Dungeon.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	for theme in 3:
		game.theme_choice = theme
		game.difficulty_choice = 2
		game.fixed_seed = 7072026
		game.start_run(-4)
		await process_frame
		var windows: Array[float] = []
		for window in 6:
			var began := Time.get_ticks_usec()
			for i in 180:
				game.hud.held_movement_keys.clear()
				game.hud.held_movement_keys[[KEY_D,KEY_S,KEY_A,KEY_W][(i/45)%4]]=true
				game._physics_process(1.0/60.0)
				game.combat.animate(1.0/60.0)
			if window>0:
				windows.append((Time.get_ticks_usec()-began)/180_000.0)
		windows.sort()
		print("DUNGEON_CPU ",JSON.stringify({"theme":theme,"rooms":game.layout.rooms.size(),"total":game.layout.total,"active":game.living,"median_ms":windows[2],"samples":windows}))
	game.free()
	quit()
