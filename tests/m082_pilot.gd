extends SceneTree
const Visual = preload("res://game/visual_fx.gd")
const Dungeon = preload("res://game/dungeon.tscn")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var fx := Visual.new()
	var failures := 0
	for id in Visual.PILOT:
		var conf: Array = Visual.PILOT[id]
		var path: String = "res://assets/m082/"+id+".webp"
		var frames := fx.sequence(id)
		if not ResourceLoader.exists(path) or frames.size()!=conf[0] or frames[0].get_width()!=conf[1]:
			printerr("FAIL atlas ",id)
			failures+=1
	var game := Dungeon.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.start_run(-1)
	var ids: Array = ["soul_ember","vault_thunder","corrosion_spear","frost_nova","edge_thrust"]
	for i in 30:
		game.training_action(&"visual_cast",0)
		game.combat.animate(0.05)
		game.training_action(&"visual_select",1)
	print("M082 PILOT atlas validation: ",Visual.PILOT.size()-failures," / ",Visual.PILOT.size(),"; gallery invoked 30 times")
	game.free()
	quit(1 if failures else 0)
