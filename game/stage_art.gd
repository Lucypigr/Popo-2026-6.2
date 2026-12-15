extends Node3D
## Presentation meshes and lightweight lighting. Collision and navigation belong to Arena.

var meshes: Dictionary = {}
var materials: Dictionary = {}
var lamps: Array[OmniLight3D] = []
var ground_batches: Dictionary = {}
const WALL_MODEL := preload("res://assets/dungeon/template-wall.glb")
const GATE_MODEL := preload("res://assets/dungeon/gate.glb")

func material(color: Color, glow: bool = false) -> StandardMaterial3D:
	var key := [color, glow]
	if not materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.88
		if glow:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		materials[key] = mat
	return materials[key]

func shape(kind: String) -> Mesh:
	if not meshes.has(kind):
		var mesh: Mesh
		match kind:
			"orb":
				var sphere := SphereMesh.new()
				sphere.radial_segments = 10
				sphere.rings = 5
				sphere.radius = 0.5
				sphere.height = 1.0
				mesh = sphere
			"spire":
				var cone := CylinderMesh.new()
				cone.top_radius = 0.11
				cone.bottom_radius = 0.5
				cone.height = 1.0
				cone.radial_segments = 6
				mesh = cone
			"disc":
				var cylinder := CylinderMesh.new()
				cylinder.top_radius = 0.5
				cylinder.bottom_radius = 0.5
				cylinder.height = 1.0
				cylinder.radial_segments = 18
				mesh = cylinder
			_:
				mesh = BoxMesh.new()
		meshes[kind] = mesh
	return meshes[kind]

func piece(parent: Node3D, at: Vector3, size: Vector3, color: Color, kind: String = "block", glow: bool = false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape(kind)
	node.material_override = material(color, glow)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position = at
	node.scale = size
	return node

func batch_ground(at: Vector3, size: Vector3, color: Color) -> void:
	if not ground_batches.has(color):
		ground_batches[color] = []
	ground_batches[color].append(Transform3D(Basis.from_scale(size), at))

func construct(arena: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6142026
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#120e16")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#b7a8c3")
	environment.ambient_light_energy = 0.65
	var world_env := WorldEnvironment.new()
	world_env.environment = environment
	add_child(world_env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-54, -30, 0)
	key.light_color = Color("#f3c8a2")
	key.light_energy = 0.86
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, 143, 0)
	fill.light_color = Color("#858fcb")
	fill.light_energy = 0.35
	add_child(fill)
	piece(self, Vector3(0, -0.46, 0), Vector3(44.35, 0.8, 28.35), Color("#252330"))
	var palettes := [
		[Color("#38343c"), Color("#403940"), Color("#423e46"), Color("#383743")],
		[Color("#393342"), Color("#433744"), Color("#3c3847"), Color("#48404a")],
		[Color("#313641"), Color("#3a3d4c"), Color("#374354"), Color("#3e4351")],
	]
	for x in 22:
		for z in 14:
			var at := Vector3(-21.0 + x * 2.0, -0.095, -13.0 + z * 2.0)
			var palette: Array = palettes[mini(x / 7, 2)]
			batch_ground(at, Vector3(1.95, 0.17, 1.95), palette[rng.randi_range(0, 3)])
			if rng.randf() < 0.31:
				batch_ground(at + Vector3(0.0, 0.088, 0.72), Vector3(rng.randf_range(0.45, 1.2), 0.018, 0.032), Color("#66535a"))
	for color: Color in ground_batches:
		var instances: Array = ground_batches[color]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = shape("block")
		multi.instance_count = instances.size()
		for i in instances.size():
			multi.set_instance_transform(i, instances[i])
		var draw := MultiMeshInstance3D.new()
		draw.multimesh = multi
		draw.material_override = material(color)
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(draw)
	for rect: Rect2 in arena.obstacles:
		if rect.size.y > 2.0:
			build_wall(rect.get_center(), rect.size, false)
		else:
			var point := rect.get_center()
			build_column(point, 2.05)
	for x: float in [-21.6, 21.6]:
		build_wall(Vector2(x, 0), Vector2(0.8, 28), true)
	for z: float in [-13.6, 13.6]:
		build_wall(Vector2(0, z), Vector2(44, 0.8), z > 0)
	for x: float in [-7.4, 7.4]:
		var gate := GATE_MODEL.instantiate() as Node3D
		add_child(gate)
		gate.position = Vector3(x, 0, 0)
		gate.rotation.y = PI * 0.5
		gate.scale = Vector3(1.80, 0.68, 0.78)
		for z: float in [-3.65, 3.65]:
			build_column(Vector2(x, z), 1.77)
			brazier(Vector2(x, z * 0.82))
	for x: float in [-15.0, 0.0, 15.0]:
		altar(Vector2(x, -8.5), x == 0.0)
	batch_props()

func batch_props() -> void:
	var groups: Dictionary = {}
	var originals: Array[Node] = []
	for node in get_children():
		var visual: Array[Node] = []
		if node is MeshInstance3D:
			visual.append(node)
		elif node.scene_file_path in ["res://assets/dungeon/template-wall.glb", "res://assets/dungeon/gate.glb"]:
			visual.assign(node.find_children("*", "MeshInstance3D", true, false))
		if visual.is_empty():
			continue
		originals.append(node)
		for entry: MeshInstance3D in visual:
			var key := [entry.mesh, entry.material_override]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(global_transform.affine_inverse() * entry.global_transform)
	for node in originals:
		remove_child(node)
		node.queue_free()
	for key: Array in groups:
		var transforms: Array = groups[key]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = key[0]
		multi.instance_count = transforms.size()
		for i in transforms.size():
			multi.set_instance_transform(i, transforms[i])
		var draw := MultiMeshInstance3D.new()
		draw.multimesh = multi
		draw.material_override = key[1]
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(draw)

func build_wall(at: Vector2, size: Vector2, low: bool) -> void:
	var high := 0.35 if low else 1.5
	if not low:
		var side := size.y > size.x
		var length := maxf(size.x, size.y)
		var count := maxi(1, roundi(length / 3.2))
		var pitch := length / count
		for i in count:
			var wall := WALL_MODEL.instantiate() as Node3D
			add_child(wall)
			var offset := (i + 0.5) * pitch - length * 0.5
			wall.position = Vector3(at.x + (0.33 if side else offset), 0.0, at.y + (offset if side else 0.33))
			wall.rotation.y = PI * 0.5 if side else 0.0
			wall.scale = Vector3(pitch / 4.0, 0.39, 0.37)
		return
	piece(self, Vector3(at.x, high * 0.5, at.y), Vector3(size.x, high, size.y), Color("#292630"))
	piece(self, Vector3(at.x, high + 0.04, at.y), Vector3(size.x + 0.12, 0.14, size.y + 0.12), Color("#57515e"))

func build_column(at: Vector2, height: float) -> void:
	piece(self, Vector3(at.x, 0.13, at.y), Vector3(1.36, 0.26, 1.36), Color("#62555a"))
	piece(self, Vector3(at.x, height / 2, at.y), Vector3(0.94, height, 0.94), Color("#49424d"))
	piece(self, Vector3(at.x, height, at.y), Vector3(1.21, 0.27, 1.21), Color("#69606b"))
	piece(self, Vector3(at.x, height + 0.21, at.y), Vector3(0.86, 0.16, 0.86), Color("#383640"))

func brazier(at: Vector2) -> void:
	piece(self, Vector3(at.x, 0.52, at.y), Vector3(0.55, 0.26, 0.55), Color("#32222c"), "disc")
	piece(self, Vector3(at.x, 0.73, at.y), Vector3(0.43, 0.48, 0.43), Color("#f18a4c"), "spire", true)
	piece(self, Vector3(at.x, 0.83, at.y), Vector3(0.19, 0.43, 0.19), Color("#ffd387"), "spire", true)
	var light := OmniLight3D.new()
	light.omni_range = 5.7
	light.light_energy = 0.8
	light.light_color = Color("#ef7640")
	add_child(light)
	light.position = Vector3(at.x, 1.4, at.y)
	lamps.append(light)

func altar(at: Vector2, main: bool) -> void:
	var tint := Color("#cda879") if main else Color("#746594")
	piece(self, Vector3(at.x, 0.02, at.y), Vector3(4.5, 0.075, 4.5), Color("#292831"), "disc")
	piece(self, Vector3(at.x, 0.08, at.y), Vector3(2.65, 0.09, 2.65), Color("#51414c"), "disc")
	for n in 8:
		var offset := Vector2.from_angle(n * TAU / 8.0) * 1.58
		var runic := piece(self, Vector3(at.x + offset.x, 0.10, at.y + offset.y), Vector3(0.18, 0.045, 0.52), tint, "block", true)
		runic.rotation.y = -n * TAU / 8.0
	var shard := piece(self, Vector3(at.x, 0.77, at.y), Vector3(0.48, 1.1, 0.5), tint, "spire", true)
	shard.rotation.z = 0.28

func high_quality(enabled: bool) -> void:
	for lamp in lamps:
		lamp.visible = enabled
