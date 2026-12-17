extends Node3D
## Presentation meshes and lightweight lighting. Collision and navigation belong to Arena.

var meshes: Dictionary = {}
var materials: Dictionary = {}
var lamps: Array[OmniLight3D] = []
var ground_batches: Dictionary = {}
var model_cache: Dictionary = {}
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

func model_info(path: String) -> Dictionary:
	if model_cache.has(path):
		return model_cache[path]
	var scene := load(path) as PackedScene
	var root := scene.instantiate() as Node3D
	var parts := []
	var box := AABB()
	var first := true
	var nodes := root.find_children("*","MeshInstance3D",true,false)
	if root is MeshInstance3D:
		nodes.append(root)
	# Compute local transforms without placing these temporary nodes in the tree.
	for mesh: MeshInstance3D in nodes:
		var xform := mesh.transform
		var parent := mesh.get_parent()
		while parent != null and parent != root:
			if parent is Node3D:
				xform = parent.transform*xform
			parent = parent.get_parent()
		var bounds: AABB = xform*mesh.get_aabb()
		box = bounds if first else box.merge(bounds)
		first = false
		parts.append({"mesh":mesh.mesh,"transform":xform,"material":mesh.material_override})
	root.free()
	var info := {"parts":parts,"box":box}
	model_cache[path] = info
	return info

func imported_prop(parent: Node3D,path: String,point: Vector3,width: float,max_height: float = 1.55,tint: Color = Color.WHITE) -> Node3D:
	var info := model_info(path)
	var box: AABB = info.box
	var factor := minf(width/maxf(0.001,maxf(box.size.x,box.size.z)),max_height/maxf(0.001,box.size.y))
	var mount := Node3D.new()
	parent.add_child(mount)
	mount.position = point
	mount.set_meta("static_model",true)
	var offset := Vector3(box.get_center().x,box.position.y,box.get_center().z)
	for part in info.parts:
		var mesh := MeshInstance3D.new()
		mesh.mesh = part.mesh
		mesh.material_override = part.material
		if tint!=Color.WHITE:
			var source := mesh.mesh.surface_get_material(0) as StandardMaterial3D
			if source != null:
				var key := [path,tint]
				if not materials.has(key):
					var mat := source.duplicate() as StandardMaterial3D
					mat.albedo_color *= tint
					materials[key] = mat
				mesh.material_override = materials[key]
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mount.add_child(mesh)
		mesh.transform = Transform3D(Basis.from_scale(Vector3.ONE*factor),-offset*factor)*part.transform
	return mount

func batch_model(parent: Node3D,path: String,transforms: Array,tint: Color = Color.WHITE) -> void:
	if transforms.is_empty():
		return
	var info := model_info(path)
	var box: AABB = info.box
	var extents := Vector3(maxf(box.size.x,0.001),maxf(box.size.y,0.001),maxf(box.size.z,0.001))
	var normalize := Transform3D(Basis.from_scale(Vector3.ONE/extents),-box.get_center()/extents)
	for part in info.parts:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = part.mesh
		multi.instance_count = transforms.size()
		for i in transforms.size():
			multi.set_instance_transform(i,transforms[i]*normalize*part.transform)
		var draw := MultiMeshInstance3D.new()
		draw.multimesh = multi
		draw.material_override = part.material
		if tint!=Color.WHITE:
			var src := multi.mesh.surface_get_material(0) as StandardMaterial3D
			if src != null:
				var key := [path,tint]
				if not materials.has(key):
					var mat := src.duplicate() as StandardMaterial3D
					mat.albedo_color *= tint
					materials[key] = mat
				draw.material_override = materials[key]
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(draw)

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
	environment.ambient_light_color = Color("#c2b9cb")
	environment.ambient_light_energy = 0.78
	var world_env := WorldEnvironment.new()
	world_env.environment = environment
	add_child(world_env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-54, -30, 0)
	key.light_color = Color("#f3c8a2")
	key.light_energy = 0.92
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
	for color: Color in ground_batches:
		batch_model(self,"res://assets/m07/floor_stone.glb",ground_batches[color],color.lightened(0.34))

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
		elif node.has_meta("static_model") or node.scene_file_path in ["res://assets/dungeon/template-wall.glb", "res://assets/dungeon/gate.glb"]:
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
	var along_y := size.y>size.x
	var length := maxf(size.x,size.y)
	var count := maxi(1,ceili(length/2.0))
	var transforms := []
	for i in count:
		var offset := (i+0.5)*length/count-length*0.5
		var t := Vector3(at.x+(0.0 if along_y else offset),high*0.5,at.y+(offset if along_y else 0.0))
		var basis := Basis(Vector3.UP,PI*0.5 if along_y else 0.0).scaled_local(Vector3(length/count,high,minf(size.x,size.y)))
		transforms.append(Transform3D(basis,t))
	batch_model(self,"res://assets/m081/low_wall.glb",transforms)

func build_column(at: Vector2, height: float) -> void:
	imported_prop(self,"res://assets/m07/pillar.glb",Vector3(at.x,0,at.y),1.27,height)

func brazier(at: Vector2) -> void:
	imported_prop(self,"res://assets/m081/brazier.glb",Vector3(at.x,0,at.y),0.75,0.85)

func altar(at: Vector2, main: bool) -> void:
	imported_prop(self,"res://assets/m081/altar.glb",Vector3(at.x,0,at.y),1.7,1.28)
	if main:
		imported_prop(self,"res://assets/m081/urn.glb",Vector3(at.x,1.04,at.y),0.41,0.55)
	else:
		imported_prop(self,"res://assets/m081/lantern.glb",Vector3(at.x,1.0,at.y),0.36,0.48)

func high_quality(enabled: bool) -> void:
	for lamp in lamps:
		lamp.visible = enabled
