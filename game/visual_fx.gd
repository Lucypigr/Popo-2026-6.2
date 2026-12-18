extends RefCounted
# All textures are sourced assets, shared and cached. No combat rules here.
const ROOT := "res://assets/m081/"
const CASTS := {
	"ash_strike":"slash_04","soul_ember":"flame_01","rime_edge":"slash_02","vault_thunder":"spark_03",
	"corrosion_spear":"trace_05","earth_rend":"dirt_02","ember_field":"fire_01","blade_storm":"twirl_02",
	"frost_nova":"magic_03","edge_thrust":"trace_01","armor_hammer":"scorch_02","return_blade":"slash_03",
	"rift_slash":"slash_01","magma_star":"impact_fire","crystal_arrow":"star_04","storm_orb":"spark_06",
	"venom_rain":"poison_cloud","bone_fan":"spark_05","flame_wall":"flame_column","static_domain":"magic_04",
	"miasma":"smoke_08","crystal_armor":"circle_04","bone_servant":"magic_ring","ash_archer":"magic_02",
	"soul_golem":"magic_03","earth_trap":"earth_shock","frost_trap":"impact_ice","venom_trap":"smoke_04",
	"burn_pillar":"flame_column","arc_monolith":"spark_03","ward_monolith":"magic_ring",
}
const SEQUENCES := ["impact_fire","impact_ice","poison_cloud","flame_column","magic_ring","earth_shock"]
const ELEMENT := {&"physical":"scorch_02",&"fire":"impact_fire",&"cold":"impact_ice",&"lightning":"spark_03",&"poison":"poison_cloud"}
const PROJECTILES := {"soul_ember":"flame_05","corrosion_spear":"trace_05","return_blade":"slash_03","crystal_arrow":"trace_01","storm_orb":"light_02","bone_fan":"trace_03","bone_archer":"trace_01","ash_archer":"flame_05","burn_pillar":"flame_05"}
# Atlas metadata is fixed by tools/build_m082_pilot.py.
const PILOT := {"fire_cast":[11,256],"fire_flight":[16,256],"fire_impact":[25,256],"frost_burst":[32,256],"poison_burst":[19,256],"electric_arc":[8,128],"electric_impact":[10,256],"jab":[3,384]}
const PILOT_CASTS := {"soul_ember":"fire_cast","frost_nova":"frost_burst","vault_thunder":"electric_impact","corrosion_spear":"poison_burst","edge_thrust":"jab"}
const PILOT_HITS := {"soul_ember":"fire_impact","vault_thunder":"electric_impact","corrosion_spear":"poison_burst"}
var textures := {}
var frames := {}
var materials := {}
var plane := PlaneMesh.new()
var quad := QuadMesh.new()

func _init() -> void:
	plane.size = Vector2.ONE
	quad.size = Vector2.ONE

func texture(id: String) -> Texture2D:
	if not textures.has(id):
		var path := "res://assets/m082/"+id+".webp" if PILOT.has(id) else ROOT+id+".png"
		textures[id] = load(path) if ResourceLoader.exists(path) else load(ROOT+"star_04.png")
	return textures[id]

func sequence(id: String) -> Array:
	if not id in SEQUENCES and not PILOT.has(id):
		return [texture(id)]
	if not frames.has(id):
		var sheet := texture(id)
		var list := []
		var config: Array = PILOT.get(id,[8,128])
		var cell: int = config[1]
		for i in config[0]:
			var frame := AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2((i%4)*cell,floori(i/4.0)*cell,cell,cell)
			frame.filter_clip = true
			list.append(frame)
		frames[id] = list
	return frames[id]

func cast_texture(id: String, element: StringName) -> String:
	return PILOT_CASTS.get(id,CASTS.get(id,ELEMENT.get(element,"star_04")))

func projectile_texture(id: String, element: StringName) -> String:
	return PROJECTILES.get(id,"flame_05" if element==&"fire" else "spark_05" if element==&"lightning" else "trace_05" if element==&"poison" else "trace_01")

func material(id: String, color: Color) -> StandardMaterial3D:
	var key := [id,color]
	if not materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = texture(id)
		mat.albedo_color = color
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		materials[key] = mat
	return materials[key]
