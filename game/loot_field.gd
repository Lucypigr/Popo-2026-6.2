extends RefCounted
## Visual capacity is independent of reward records. Nearby items share meshes and beams.

const Data = preload("res://game/gear_catalog.gd")
const Gems = preload("res://game/gems.gd")
const BODY_LIMIT := 20
const BEAM_LIMIT := 5
const LABEL_LIMIT := 5
const RARITIES := ["normal","magic","rare","unique"]
const AQUA := Color("#91d7c7")
const HEAL := Color("#9fdf9b")
const EMBER := Color("#fbc57d")

var stage
var bodies: Array[Sprite3D] = []
var art_icons := {}
const Visual = preload("res://game/visual_fx.gd")
var visual := Visual.new()
var beams: Array[MeshInstance3D] = []
var labels: Array[Dictionary] = []
var timer := 0.0
var clock := 0.0

func prepare(parent: Node3D, art) -> void:
	stage = art
	for i in BODY_LIMIT:
		var glyph := Sprite3D.new()
		glyph.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		glyph.shaded=false
		glyph.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(glyph)
		bodies.append(glyph)
	for i in BEAM_LIMIT:
		beams.append(stage.piece(parent, Vector3.ZERO, Vector3.ONE, EMBER, "spire", true))
	reset()

func reset() -> void:
	for mesh in bodies:
		mesh.hide()
	for mesh in beams:
		mesh.hide()
	labels.clear()
	timer = 0.0

static func title(offer: Dictionary) -> String:
	return Data.label(offer.item) if offer.kind == "gear" else Gems.label(offer.gem)

static func rank(offer: Dictionary) -> int:
	return RARITIES.find(offer.item.rarity) if offer.kind == "gear" else 1

static func tint(offer: Dictionary) -> Color:
	return Data.RARITIES[offer.item.rarity][1] if offer.kind == "gear" else AQUA

static func icon(offer: Dictionary) -> String:
	return Data.BASES[offer.item.base].icon if offer.kind == "gear" else offer.gem

static func load_icons() -> Dictionary:
	var icons := {}
	for row: Dictionary in Data.BASES.values():
		icons[row.icon] = load("res://assets/loot/icons/" + row.icon + ".svg")
	return icons

func update(entries: Array[Dictionary], hero: Vector2, camera: Camera3D, filter: int, delta: float) -> void:
	if entries.is_empty():
		if not labels.is_empty() or bodies[0].visible:
			reset()
		return
	clock += delta
	timer -= delta
	if timer > 0:
		return
	timer = 0.14
	var nearby := []
	for entry in entries:
		if hero.distance_squared_to(entry.pos) < 190:
			nearby.append(entry)
	nearby.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_rank := rank(a.reward) if a.has("reward") else -1
		var b_rank := rank(b.reward) if b.has("reward") else -1
		if a_rank != b_rank and maxi(a_rank,b_rank) >= 2:
			return a_rank > b_rank
		return hero.distance_squared_to(a.pos) < hero.distance_squared_to(b.pos))
	labels.clear()
	var beam_count := 0
	var slot := 0
	for entry: Dictionary in nearby:
		if slot >= BODY_LIMIT:
			break
		var offer: Dictionary = entry.get("reward", {})
		var at := Vector3(entry.pos.x, 0.44, entry.pos.y)
		var model := bodies[slot]
		var rarity := rank(offer) if not offer.is_empty() else -1
		var color := tint(offer) if rarity >= 0 else HEAL if entry.kind == "heal" else EMBER
		var icon_id := icon(offer) if rarity>=0 else ("symbol_01" if entry.kind=="heal" else "star_04")
		if not art_icons.has(icon_id):
			var path := "res://assets/loot/icons/"+icon_id+".svg"
			if not ResourceLoader.exists(path):
				path="res://assets/gems/icons/"+icon_id+".svg"
			art_icons[icon_id]=load(path) if ResourceLoader.exists(path) else visual.texture(icon_id)
		model.texture = art_icons[icon_id]
		model.pixel_size = (0.64 if rarity>=0 else 0.44)/float(model.texture.get_width())
		model.modulate = Color(color,0.97)
		model.position = at + Vector3.UP * sin(clock * 4.2 + slot) * 0.1
		model.show()
		slot += 1
		var flash: bool = rarity == 1 and entry.age < 0.65
		if (rarity >= 2 or flash) and beam_count < BEAM_LIMIT:
			var beam := beams[beam_count]
			beam_count += 1
			var height := 2.75 if rarity == 3 else 1.65 if rarity == 2 else 0.8
			var width := 0.23 if rarity == 3 else 0.14
			beam.mesh = visual.quad
			beam.material_override = visual.material("trace_01",Color(color,0.73))
			beam.position = Vector3(at.x, height * 0.5 + 0.16, at.z)
			beam.scale = Vector3(width*3.5, height, 1.0)
			beam.show()
		if rarity >= filter and rarity >= 0:
			var point := camera.unproject_position(at + Vector3.UP * 0.65)
			if Rect2(95, 103, 962, 312).has_point(point):
				labels.append({"point":point, "name":title(offer), "icon":icon(offer), "rank":rarity, "tint":color})
	for i in range(slot, BODY_LIMIT):
		bodies[i].hide()
	for i in range(beam_count, BEAM_LIMIT):
		beams[i].hide()
	labels.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rank > b.rank)
