extends SceneTree
const Visual = preload("res://game/visual_fx.gd")
const Gems = preload("res://game/gems.gd")
const Catalog = preload("res://game/catalog.gd")
const Dungeon = preload("res://game/dungeon.tscn")
var tested := 0
var failed := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String) -> void:
	tested += 1
	if not ok:
		failed += 1
		printerr("FAIL: ",label)
func run() -> void:
	var fx := Visual.new()
	for id in Gems.ACTIVE:
		check(Visual.CASTS.has(id),"Explicit visual profile "+id)
		var texture := fx.texture(fx.cast_texture(id,Catalog.SKILLS[id].element))
		check(texture != null and texture.get_width()>=128,"Imported visual texture "+id)
	for id in Visual.SEQUENCES:
		var frames := fx.sequence(id)
		check(frames.size()==8 and frames[0].get_width()==128,"Shared flipbook "+id)
	for id in ["slash_01","twirl_02","trace_01","flame_05","circle_04","spark_03","smoke_04"]:
		var image := fx.texture(id).get_image()
		check(image != null and image.get_pixel(0,0).a<0.1,"Transparent black-background mask "+id)
	for id in ["grave_beast","crossbow","coffin","gravestone","altar","low_wall","brazier","obelisk","shrine","urn","trap_base","ward","lantern","rock","crypt_door","stalagmite","cave_column","crystal","practice_target"]:
		check(load(Visual.ROOT+id+".glb") is PackedScene,"Imported scene "+id)
	var game := Dungeon.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	var saved: Array = game.gems.presets.duplicate(true)
	var owned: Array = game.gems.available.duplicate()
	game.start_run(-1)
	for id in Gems.ACTIVE:
		game.training_action(&"visual_cast",0)
		game.training_action(&"visual_select",1)
	check(game.gems.available==owned and game.gems.presets==saved,"Gallery does not change official slots or collections")
	check(game.visual_index==0,"Gallery wraps 30 previews")
	game.set_quality(false)
	check(is_equal_approx(game.get_viewport().scaling_3d_scale,0.86),"Ordinary low quality clarity")
	game.stress_size=25
	game.refresh_render_scale()
	check(is_equal_approx(game.get_viewport().scaling_3d_scale,0.78),"Medium crowd low quality resolution")
	game.stress_size=100
	game.refresh_render_scale()
	check(is_equal_approx(game.get_viewport().scaling_3d_scale,0.70),"Dense crowd retains baseline low-resolution floor")
	game.set_quality(true)
	check(is_equal_approx(game.get_viewport().scaling_3d_scale,1.0),"High quality never scales down")
	print("M081 TESTS: ",tested-failed," passed, ",failed," failed")
	root.remove_child(game)
	game.free()
	quit(1 if failed else 0)
