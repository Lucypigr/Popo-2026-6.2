extends Node3D

const CombatStats = preload("res://game/combat_stats.gd")
## Runtime actor state with interchangeable model presentation.

const MODEL_PATHS := {
	"wanderer": "res://assets/actors/wanderer.glb",
	"cinderling": "res://assets/actors/cinderling.glb",
	"hexdrifter": "res://assets/actors/hexdrifter.glb",
	"cryptmaul": "res://assets/actors/cryptmaul.glb",
	"bone_archer":"res://assets/actors/bone_archer.glb",
	"shield_guard":"res://assets/actors/shield_guard.glb",
	"bell_mender":"res://assets/actors/bell_mender.glb",
	"rift_assassin":"res://assets/actors/rift_assassin.glb",
}

var spec: Dictionary
var kind: String
var pos: Vector2
var health: float
var maximum: float
var stats := CombatStats.new()
var mana := 0.0
var shield := 0.0
var conditions: Dictionary = {}
var move_factor := 1.0
var exposure := 0.0
var shield_delay := 0.0
var alive := true
var radius := 0.5
var facing := Vector2.DOWN
var steering := Vector2.ZERO
var strike_direction := Vector2.ZERO
var windup := 0.0
var recovery := 0.0
var flash := 0.0
var swish := 0.0
var stride := 0.0
var active_anim := ""
var art: Node3D
var form: Node3D
var render_meshes: Array[MeshInstance3D] = []
var recently_flashed := false
var was_animated := true
var contact: MeshInstance3D
var hint: MeshInstance3D
var vitality: Node3D
var vitality_fill: MeshInstance3D
var imported_anim: AnimationPlayer
var move_anim := ""
var idle_anim := ""
var attack_anim := ""
var dead_anim := ""
var hurt_anim := ""
var affixes: Array = []
var ward_element: StringName = &"fire"
var elite_strength := 1.0
var special_cooldown := 0.0
var special_attack := ""
var special_point := Vector2.ZERO
var summon_count := 0
var summoned := false
var buff_time := 0.0
var dash_left := 0.0
var dash_hit := false
var heal_clock := 0.0
var elite_title := ""
var guard_front := false
var hurt_time := 0.0


func setup(stage: Node3D, id: String, data: Dictionary, point: Vector2) -> void:
	art = stage
	kind = id
	spec = data
	stats.configure(spec)
	refill()
	pos = point
	radius = 0.48 * float(spec.size)
	var player := id == "wanderer"
	var size: float = spec.size
	contact = art.piece(self, Vector3(0, 0.025, 0), Vector3(1.61, 0.024, 1.61) * size, Color("#201e27"), "disc")
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if player:
		art.piece(self, Vector3(0, 0.042, 0), Vector3(1.45, 0.022, 1.45), Color("#cf9b63"), "disc", true)
		art.piece(self, Vector3(0, 0.057, 0), Vector3(1.26, 0.018, 1.26), Color("#322833"), "disc")
	hint = art.piece(self, Vector3(0, 0.07, 0), Vector3(1.7, 0.035, 1.7), Color("#a4473d"), "disc", true)
	hint.hide()
	form = Node3D.new()
	add_child(form)
	form.scale = Vector3.ONE * size
	var path: String = MODEL_PATHS.get(id, "")
	if not path.is_empty() and ResourceLoader.exists(path):
		var model := (load(path) as PackedScene).instantiate() as Node3D
		form.add_child(model)
		imported_anim = find_animation(model)
	if form.get_child_count() == 0:
		if kind == "grave_beast":
			build_beast()
		else:
			build_original(player)
	if kind == "bone_archer":
		build_bow()
	if imported_anim != null:
		idle_anim = find_clip(["idle", "stand"])
		move_anim = find_clip(["run", "walk"])
		attack_anim = find_clip(["attack", "slash", "punch", "cast", "shoot"])
		dead_anim = find_clip(["death", "die"])
		hurt_anim = find_clip(["hurt", "hit"])
		play_clip(idle_anim, true)
	collect_meshes(form)
	if not player:
		vitality = Node3D.new()
		add_child(vitality)
		vitality.position = Vector3(0, 2.15 * size, 0)
		art.piece(vitality, Vector3.ZERO, Vector3(0.92, 0.055, 0.12), Color("#221820"), "block", true)
		vitality_fill = art.piece(vitality, Vector3(0, 0.006, 0), Vector3(0.84, 0.06, 0.10), Color("#d36356"), "block", true)
		vitality.hide()
	sync_view(0, false, true)

func refill() -> void:
	maximum = stats.read(&"health")
	health = maximum
	mana = stats.read(&"mana")
	shield = stats.read(&"shield")
	shield_delay = 0.0

func recover_resources(delta: float) -> void:
	health = minf(maximum, health + stats.read(&"life_regen") * delta)
	mana = minf(stats.read(&"mana"), mana + stats.read(&"mana_regen") * delta)
	if shield_delay > 0.0:
		shield_delay -= delta
	else:
		shield = minf(stats.read(&"shield"), shield + stats.read(&"shield_regen") * delta)

func build_original(player: bool) -> void:
	if kind == "training_dummy":
		art.piece(form, Vector3(0, 0.16, 0), Vector3(1.38, 0.30, 1.38), Color("#47312f"), "disc")
		art.piece(form, Vector3(0, 0.85, 0), Vector3(0.22, 1.55, 0.26), Color("#80544c"))
		art.piece(form, Vector3(0, 1.23, 0.05), Vector3(1.26, 0.76, 0.25), Color("#a56747"))
		art.piece(form, Vector3(0, 1.26, 0.20), Vector3(0.53, 0.53, 0.10), Color("#e9b87f"), "orb")
		return
	var tint: Color = spec.color
	var dark := tint.darkened(0.45)
	var pale := tint.lightened(0.24)
	var eye := Color("#fbe2a4") if player else Color("#ff825f")
	if kind == "cinderling":
		art.piece(form, Vector3(0, 0.71, -0.12), Vector3(0.9, 0.87, 1.12), dark, "orb")
		art.piece(form, Vector3(0, 0.82, 0.48), Vector3(0.68, 0.59, 0.67), pale, "orb")
		for x: float in [-0.32, 0.32]:
			for z: float in [-0.45, 0.38]:
				art.piece(form, Vector3(x, 0.28, z), Vector3(0.28, 0.56, 0.29), tint, "spire")
			var ear: MeshInstance3D = art.piece(form, Vector3(x * 0.75, 1.08, 0.42), Vector3(0.21, 0.52, 0.23), dark, "spire")
			ear.rotation.z = -x
			art.piece(form, Vector3(x * 0.49, 0.9, 0.76), Vector3(0.13, 0.09, 0.08), eye, "orb", true)
		return
	if kind == "hexdrifter":
		art.piece(form, Vector3(0, 0.76, 0), Vector3(0.91, 1.38, 0.78), dark, "spire")
		art.piece(form, Vector3(0, 1.38, 0.05), Vector3(0.76, 0.8, 0.63), tint, "orb")
		art.piece(form, Vector3(0, 1.34, 0.40), Vector3(0.46, 0.35, 0.11), dark, "orb")
		art.piece(form, Vector3(0, 1.39, 0.47), Vector3(0.25, 0.08, 0.06), Color("#d5a6ff"), "block", true)
		art.piece(form, Vector3(0.60, 0.88, 0.04), Vector3(0.11, 1.3, 0.12), pale)
		art.piece(form, Vector3(0.60, 1.61, 0.04), Vector3(0.34, 0.51, 0.31), tint, "spire", true)
		return
	var broad := 1.0 if player else 1.18
	art.piece(form, Vector3(0, 0.99, 0), Vector3(0.82, 0.80, 0.52) * broad, tint, "spire")
	art.piece(form, Vector3(0, 1.54, 0.02), Vector3(0.52, 0.59, 0.57) * broad, pale, "orb")
	art.piece(form, Vector3(0, 1.51, 0.3), Vector3(0.29, 0.11, 0.09), eye, "block", true)
	for x: float in [-1.0, 1.0]:
		art.piece(form, Vector3(x * 0.24, 0.37, 0.04), Vector3(0.27, 0.61, 0.34) * broad, dark)
		art.piece(form, Vector3(x * 0.53, 1.13, 0), Vector3(0.4, 0.41, 0.51) * broad, pale, "orb")
		art.piece(form, Vector3(x * 0.55, 0.87, 0.11), Vector3(0.29, 0.48, 0.34) * broad, tint)
	if player:
		var cloak: MeshInstance3D = art.piece(form, Vector3(0, 0.87, -0.29), Vector3(0.69, 1.13, 0.13), Color("#72453e"))
		cloak.rotation.x = 0.15
		var blade: MeshInstance3D = art.piece(form, Vector3(0.62, 0.90, 0.46), Vector3(0.13, 0.11, 0.99), Color("#dacfba"))
		blade.rotation.y = -0.31
	else:
		art.piece(form, Vector3(-0.66, 0.84, 0.35), Vector3(0.19, 1.35, 0.21), Color("#51444a"))
		art.piece(form, Vector3(-0.66, 1.51, 0.35), Vector3(0.81, 0.44, 0.49), Color("#aaa199"))

func collect_meshes(root: Node) -> void:
	if root is MeshInstance3D:
		root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		render_meshes.append(root)
	for child in root.get_children():
		collect_meshes(child)

func find_animation(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root
	for child in root.get_children():
		var found := find_animation(child)
		if found != null:
			return found
	return null

func find_clip(tokens: Array) -> String:
	for token: String in tokens:
		for clip: String in imported_anim.get_animation_list():
			if clip.to_lower().contains(token):
				return clip
	return ""

func play_clip(clip: String, loops: bool) -> void:
	if imported_anim == null or clip.is_empty() or active_anim == clip:
		return
	imported_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	imported_anim.play(clip, 0.09)
	active_anim = clip

func sync_view(delta: float, moving: bool, animate: bool) -> void:
	position = Vector3(pos.x, 0, pos.y)
	rotation.y = lerp_angle(rotation.y, atan2(facing.x, facing.y), minf(delta * 21.0, 1.0)) if delta > 0 else atan2(facing.x, facing.y)
	flash = maxf(flash - delta, 0.0)
	hurt_time = maxf(hurt_time - delta, 0.0)
	swish = maxf(swish - delta, 0.0)
	var flash_now := flash > 0.044
	if recently_flashed != flash_now:
		recently_flashed = flash_now
		var overlay: Material = art.material(Color(1.0, 0.88, 0.66, 0.64), true) if flash_now else null
		if overlay != null:
			overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		for mesh in render_meshes:
			mesh.material_overlay = overlay
	hint.visible = alive and windup > 0.0
	if vitality != null:
		vitality.visible = alive and (health < maximum or not affixes.is_empty()) and animate
		vitality.rotation.y = -rotation.y
		var fraction := clampf(health / maximum, 0, 1)
		vitality_fill.scale.x = 0.84 * fraction
		vitality_fill.position.x = (fraction - 1.0) * 0.42
	if not alive:
		play_clip(dead_anim, false)
		if dead_anim.is_empty():
			form.rotation.z = lerpf(form.rotation.z, 1.28, minf(delta * 10.0, 1.0))
		return
	if not animate:
		if was_animated and imported_anim != null:
			imported_anim.pause()
			active_anim = ""
		was_animated = false
		return
	was_animated = true
	if swish > 0.0 and not attack_anim.is_empty():
		play_clip(attack_anim, false)
	elif hurt_time > 0.0 and not hurt_anim.is_empty():
		play_clip(hurt_anim, false)
	elif moving and not move_anim.is_empty():
		play_clip(move_anim, true)
	else:
		play_clip(idle_anim, true)
	stride += delta * (14.0 if moving else 3.0)
	form.position.y = (absf(sin(stride)) * 0.13 if moving else sin(stride) * 0.025) if imported_anim == null else 0.0
	form.rotation.x = -swish * 0.7

func build_bow() -> void:
	# Original short bow attached to the Skeleton Rogue hand bone.
	var root := find_skeleton(form)
	if root == null:
		return
	var attach := BoneAttachment3D.new()
	var bone := root.find_bone("handslot.l")
	if bone < 0:
		bone = root.find_bone("hand.l")
	if bone < 0:
		return
	root.add_child(attach)
	attach.bone_idx = bone
	for i in 5:
		var angle := -1.05 + i * 0.52
		var limb: MeshInstance3D = art.piece(attach,Vector3(0.06+cos(angle)*0.29,sin(angle)*0.62,0),Vector3(0.09,0.27,0.09),Color("#a77447"))
		limb.rotation.z = angle
	art.piece(attach,Vector3(0.18,0,0),Vector3(0.025,1.03,0.025),Color("#f4dfaf"))
	batch_parts(attach,"archer_bow")

func find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root
	for child in root.get_children():
		var found := find_skeleton(child)
		if found != null:
			return found
	return null

func build_beast() -> void:
	# Original low-poly quadruped: segmented legs, venom sacs, armored carapace and fangs.
	var body := Node3D.new()
	body.name = "BeastBody"
	form.add_child(body)
	art.piece(body,Vector3(0,0.70,-0.12),Vector3(1.17,0.78,1.53),Color("#536b43"),"orb")
	art.piece(body,Vector3(0,0.77,0.78),Vector3(0.73,0.60,0.81),Color("#768052"),"orb")
	art.piece(body,Vector3(0,0.45,1.06),Vector3(0.67,0.25,0.35),Color("#413d3b"),"block")
	for side: float in [-1.0,1.0]:
		art.piece(body,Vector3(side*0.42,0.88,-0.38),Vector3(0.57,0.62,0.72),Color("#a7d65b"),"orb",true)
		art.piece(body,Vector3(side*0.22,0.84,1.12),Vector3(0.12,0.12,0.12),Color("#e0ff78"),"orb",true)
		var fang: MeshInstance3D = art.piece(body,Vector3(side*0.26,0.41,1.25),Vector3(0.18,0.41,0.18),Color("#e0d3ad"),"spire")
		fang.rotation.x = PI
	for z: float in [-0.58,0.46]:
		for x: float in [-0.48,0.48]:
			var leg := Node3D.new()
			leg.name = "Leg%d" % body.get_child_count()
			body.add_child(leg)
			leg.position = Vector3(x,0.55,z)
			art.piece(leg,Vector3(x*0.32,-0.19,0),Vector3(0.20,0.54,0.21),Color("#6b754e"),"spire").rotation.z = x
			art.piece(leg,Vector3(x*0.62,-0.45,0.14),Vector3(0.32,0.24,0.44),Color("#404b36"),"block")
	# Combine static pieces into shared vertex-colored meshes before creating animation tracks.
	batch_parts(body,"venom_body")
	for child in body.get_children():
		if str(child.name).begins_with("Leg"):
			batch_parts(child,"venom_leg_left" if child.position.x<0 else "venom_leg_right")
	var anim := AnimationPlayer.new()
	form.add_child(anim)
	anim.root_node = NodePath("..")
	var lib := AnimationLibrary.new()
	for clip in ["Idle","Run","Attack","Hit","Death"]:
		var motion := Animation.new()
		motion.length = 0.64 if clip == "Run" else 0.45 if clip in ["Attack","Hit","Death"] else 1.15
		var track := motion.add_track(Animation.TYPE_VALUE)
		motion.track_set_path(track,NodePath("BeastBody:position"))
		var offsets := [Vector3.ZERO, Vector3(0,0.08,0), Vector3.ZERO]
		if clip == "Attack":
			offsets = [Vector3.ZERO,Vector3(0,0.12,0.32),Vector3.ZERO]
		elif clip == "Hit":
			offsets = [Vector3.ZERO,Vector3(0,0,-0.20),Vector3.ZERO]
		elif clip == "Death":
			offsets = [Vector3.ZERO,Vector3(0,-0.23,0),Vector3(0,-0.40,0)]
		for j in 3:
			motion.track_insert_key(track,motion.length*j/2.0,offsets[j])
		if clip == "Run":
			for leg in body.get_children():
				if not str(leg.name).begins_with("Leg"):
					continue
				var t := motion.add_track(Animation.TYPE_VALUE)
				motion.track_set_path(t,NodePath("BeastBody/%s:rotation:x" % leg.name))
				var phase := 0.42 if leg.get_index()%2 == 0 else -0.42
				for j in 3:
					motion.track_insert_key(t,motion.length*j/2.0,phase if j!=1 else -phase)
		if clip == "Death":
			var t := motion.add_track(Animation.TYPE_VALUE)
			motion.track_set_path(t,NodePath("BeastBody:rotation:z"))
			motion.track_insert_key(t,0.0,0.0)
			motion.track_insert_key(t,motion.length,1.2)
		lib.add_animation(clip,motion)
	anim.add_animation_library("",lib)
	imported_anim = anim

func identify_elite(label: String) -> void:
	if vitality == null or affixes.is_empty():
		return
	vitality_fill.material_override = art.material(Color("#f3bb65"),true)
	contact.material_override = art.material(Color("#9b6942"),true)
	elite_title = label

func batch_parts(parent: Node3D, key: String) -> void:
	# All pieces here are rigid meshes; merge by their already-known local transforms
	# and keep per-vertex colors. Shared across all actors (no per-enemy mesh rebuild).
	var parts: Array[MeshInstance3D] = []
	for child in parent.get_children():
		if child is MeshInstance3D:
			parts.append(child)
	if parts.is_empty():
		return
	if not art.meshes.has(key):
		var build := SurfaceTool.new()
		build.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in parts:
			var color: Color = part.material_override.albedo_color
			var transform := part.transform
			var normal_basis := transform.basis.inverse().transposed()
			for surface in part.mesh.get_surface_count():
				var arrays: Array = part.mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				if indices.is_empty():
					for i in vertices.size():
						build.set_color(color)
						build.set_normal((normal_basis*normals[i]).normalized())
						build.add_vertex(transform*vertices[i])
				else:
					for i in indices:
						build.set_color(color)
						build.set_normal((normal_basis*normals[i]).normalized())
						build.add_vertex(transform*vertices[i])
		build.index()
		var mesh := build.commit()
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.88
		mesh.surface_set_material(0,material)
		art.meshes[key]=mesh
	for part in parts:
		parent.remove_child(part)
		part.queue_free()
	var combined := MeshInstance3D.new()
	combined.mesh = art.meshes[key]
	combined.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(combined)
