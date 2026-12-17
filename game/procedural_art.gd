extends Node3D
## Static room chunks, batched floors/edges and bounded prop scenes.
const Map = preload("res://game/procedural_map.gd")
var stage
var layout: Map
var chunks := {}
var barrier: Node3D
var features := {}
var hazards := {}
var resources := {}
var floor_materials := {}
var visible_chunks := 0

func construct(plan: Map, art) -> void:
	layout = plan
	stage = art
	var floors := {}
	var walls := {}
	for tile: Vector2i in layout.tiles:
		var p := Map.world(tile)
		var chunk := Vector2i((Vector2(tile)/Map.PITCH).floor())
		if not chunks.has(chunk):
			var node := Node3D.new()
			add_child(node)
			chunks[chunk] = node
			floors[chunk] = []
			walls[chunk] = []
		floors[chunk].append(Transform3D(Basis.from_scale(Vector3(Map.TILE,0.20,Map.TILE)),Vector3(p.x,-0.22,p.y)))
		for d: Vector2i in Map.DIRECTIONS:
			# Interior solid props are rendered by their own geometry, not walls.
			if layout.tiles.has(tile+d):
				continue
			var inner := false
			for room in layout.rooms:
				if room.rect.has_point(tile+d):
					inner = true
					break
			if inner:
				continue
			var at := p+Vector2(d)*Map.TILE*0.5
			var size := Vector3(0.24,0.54,Map.TILE+0.15) if d.x!=0 else Vector3(Map.TILE+0.15,0.54,0.24)
			walls[chunk].append(Transform3D(Basis.from_scale(size),Vector3(at.x,0.27,at.y)))
	var floor_tint: Color = [Color("#4c4245"),Color("#49454c"),Color("#384348")][layout.theme]
	# Ground under collision props remains solid visually.
	for prop in layout.props:
		if prop.solid:
			var p: Vector2 = prop.point
			var chunk := Vector2i((Vector2(layout.tile_at(p))/Map.PITCH).floor())
			floors[chunk].append(Transform3D(Basis.from_scale(Vector3(Map.TILE,0.20,Map.TILE)),Vector3(p.x,-0.22,p.y)))
	for chunk in chunks:
		batch(chunks[chunk],floors[chunk],floor_tint)
		batch_floor(chunks[chunk],floors[chunk])
		batch(chunks[chunk],walls[chunk],Color("#77645e") if layout.theme!=2 else Color("#57675f"))
	for prop in layout.props:
		var parent: Node3D = chunk_for(prop.point)
		var at: Vector2 = prop.point
		var model: String = prop.model
		var node: Node3D
		if model in ["floor_stone","floor_cave"]:
			continue # rendered for the whole room by the shared tile batch
		if model in ["coffin","gravestone","altar","crystal","stalagmite"]:
			node = original(parent,model,at)
		else:
			node = imported(parent,model,at,0.99 if prop.solid else 2.3)
		if model in ["chest","altar"] and layout.rooms[prop.room].type in [4,5] and at.distance_to(Map.world(layout.rooms[prop.room].center))<3:
			features[prop.room] = stage.piece(parent,Vector3(at.x,0.04,at.y),Vector3(1.2,0.045,1.2),Color("#dbbb71"),"disc",true)
	# Additional actual imported decor: nonblocking room centre accents / outside
	# edges. Placed clear of paths and normalized to sub-tile footprint.
	for i in layout.rooms.size():
		var room := layout.rooms[i]
		var p := Map.world(room.center)
		var parent := chunk_for(p)
		var edge := Map.world(room.rect.position+Vector2i(1,1))
		var pair: Array = [["candle","barrel"],["shrine_column","stairs"],["rock","cave_wall"]][layout.theme]
		imported(parent,pair[0],edge,0.68)
		imported(parent,pair[1],Map.world(room.rect.end-Vector2i(2,2)),0.72)
		if room.seal:
			imported(parent,"key",p,0.55)
		if layout.theme==2 and room.type==6:
			var hazard: MeshInstance3D = stage.piece(parent,Vector3(p.x,0.03,p.y),Vector3(4.4,0.025,4.4),Color(0.45,0.73,0.31,0.34),"disc",true)
			hazard.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			hazards[i] = hazard
		if room.type==0:
			imported(parent,"arch",Map.world(room.rect.position+Vector2i(1,room.rect.size.y/2)),0.85)
	barrier = Node3D.new()
	add_child(barrier)
	for tile in layout.gate:
		var p := Map.world(tile)
		stage.piece(barrier,Vector3(p.x,0.65,p.y),Vector3(Map.TILE,1.3,Map.TILE),Color("#a76a46"),"block",true)
	update_visibility(Map.world(layout.rooms[0].center))

func chunk_for(point: Vector2) -> Node3D:
	return chunks[Vector2i((Vector2(layout.tile_at(point))/Map.PITCH).floor())]

func batch(parent: Node3D, transforms: Array, color: Color) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = stage.shape("block")
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i,transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = stage.material(color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

func batch_floor(parent: Node3D, transforms: Array) -> void:
	if transforms.is_empty():
		return
	var id := "floor_cave" if layout.theme==2 else "floor_stone"
	if not resources.has(id):
		resources[id] = load("res://assets/m07/"+id+".glb")
	var scene: PackedScene = resources[id]
	var template: Node3D = scene.instantiate()
	var nodes := template.find_children("*","MeshInstance3D",true,false)
	if template is MeshInstance3D:
		nodes.append(template)
	for visual: MeshInstance3D in nodes:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = visual.mesh
		mm.instance_count = transforms.size()
		# Imported tiles are 4x4; keep the top just below gameplay y=0.
		var scale_factor := Map.TILE/4.0
		var top := visual.mesh.get_aabb().end.y
		for i in transforms.size():
			var t: Transform3D = transforms[i]
			mm.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*scale_factor),Vector3(t.origin.x,-top*scale_factor-0.004,t.origin.z)))
		var mesh := MultiMeshInstance3D.new()
		mesh.multimesh = mm
		if not floor_materials.has(id):
			var source: Material = visual.mesh.surface_get_material(0)
			if source is StandardMaterial3D:
				var tint: Color = [Color("#82717a"),Color("#8b829c"),Color("#6d9182")][layout.theme]
				var mat: StandardMaterial3D = source.duplicate()
				mat.albedo_color *= tint
				floor_materials[id] = mat
		if floor_materials.has(id):
			mesh.material_override = floor_materials[id]
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mesh)
	template.free()

func imported(parent: Node3D, id: String, point: Vector2, width: float) -> Node3D:
	if not resources.has(id):
		resources[id] = load("res://assets/m07/"+id+".glb")
	var scene: PackedScene = resources[id]
	var mount := Node3D.new()
	parent.add_child(mount)
	mount.position = Vector3(point.x,0,point.y)
	var model: Node3D = scene.instantiate()
	mount.add_child(model)
	var box := AABB()
	var first := true
	var nodes := model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D:
		nodes.append(model)
	for mesh: MeshInstance3D in nodes:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var b: AABB = mount.global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var factor := width/maxf(0.01,maxf(box.size.x,box.size.z))
	# Keep tall props from hiding player silhouettes.
	factor = minf(factor,1.55/maxf(box.size.y,0.01))
	model.scale *= factor
	model.position -= Vector3(box.get_center().x,box.position.y,box.get_center().z)*factor
	return mount

func original(parent: Node3D,id: String,p: Vector2) -> Node3D:
	var mount := Node3D.new()
	parent.add_child(mount)
	mount.position = Vector3(p.x,0,p.y)
	match id:
		"coffin":
			stage.piece(mount,Vector3(0,0.17,0),Vector3(0.85,0.34,1.18),Color("#887873"))
			stage.piece(mount,Vector3(0,0.39,0),Vector3(0.94,0.13,1.20),Color("#b3a08e"))
			stage.piece(mount,Vector3(0,0.47,-0.12),Vector3(0.12,0.04,0.58),Color("#56444a"))
			stage.piece(mount,Vector3(0,0.47,-0.22),Vector3(0.40,0.04,0.10),Color("#56444a"))
		"gravestone":
			stage.piece(mount,Vector3(0,0.11,0),Vector3(0.88,0.22,0.65),Color("#71636a"))
			stage.piece(mount,Vector3(0,0.61,0),Vector3(0.62,1,0.25),Color("#a49aa0"))
			stage.piece(mount,Vector3(0,1.08,0),Vector3(0.62,0.31,0.25),Color("#b6a8a6"),"disc")
		"altar":
			stage.piece(mount,Vector3(0,0.15,0),Vector3(1.05,0.30,1.05),Color("#8d7667"))
			stage.piece(mount,Vector3(0,0.55,0),Vector3(0.66,0.68,0.66),Color("#594955"))
			stage.piece(mount,Vector3(0,0.96,0),Vector3(1,0.15,1),Color("#a68a79"))
			stage.piece(mount,Vector3(0,1.12,0),Vector3(0.23,0.32,0.23),Color("#f1bd75"),"spire",true)
		_:
			for j in 3:
				var tint := Color("#58a9a0") if id=="crystal" else Color("#766a67")
				var shard: MeshInstance3D = stage.piece(mount,Vector3((j-1)*0.27,0.52-j*0.08,0),Vector3(0.38,1.05-j*0.16,0.40),tint,"spire",id=="crystal")
				shard.rotation.z = (j-1)*0.23
	return mount

func update_visibility(point: Vector2) -> void:
	visible_chunks = 0
	for cell in chunks:
		var center := (Vector2(cell)*Map.PITCH+Vector2.ONE*Map.PITCH*0.5)*Map.TILE
		var node: Node3D = chunks[cell]
		node.visible = absf(center.x-point.x)<38 and absf(center.y-point.y)<34
		visible_chunks += int(node.visible)

func claim(room: int) -> void:
	if features.has(room):
		features[room].visible = false

func clear_hazard(room: int) -> void:
	if hazards.has(room):
		hazards[room].hide()
