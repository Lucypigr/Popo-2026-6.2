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
var bodies: Array[MeshInstance3D] = []
var beams: Array[MeshInstance3D] = []
var labels: Array[Dictionary] = []
var timer := 0.0
var clock := 0.0

func prepare(parent: Node3D, art) -> void:
	stage = art
	for i in BODY_LIMIT:
		bodies.append(stage.piece(parent, Vector3.ZERO, Vector3.ONE, EMBER, "spire", true))
	for i in BEAM_LIMIT:
		beams.append(stage.piece(parent, Vector3.ZERO, Vector3.ONE, EMBER, "spire", true))
	reset()

func reset() -> void:
	for mesh in bodies + beams:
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
		var shape := String(Data.BASES[offer.item.base].slot) if offer.get("kind") == "gear" else ""
		model.mesh = stage.shape("block" if shape in ["weapon","body"] else "disc" if shape in ["offhand","ring"] else "spire")
		model.material_override = stage.material(color, true)
		model.position = at + Vector3.UP * sin(clock * 4.2 + slot) * 0.1
		model.scale = Vector3(0.27,0.72,0.22) if shape == "weapon" else Vector3(0.55,0.42,0.48) if rarity >= 0 else Vector3(0.25,0.40,0.25)
		model.rotation.y = clock * 2.1
		model.show()
		slot += 1
		var flash: bool = rarity == 1 and entry.age < 0.65
		if (rarity >= 2 or flash) and beam_count < BEAM_LIMIT:
			var beam := beams[beam_count]
			beam_count += 1
			var height := 2.75 if rarity == 3 else 1.65 if rarity == 2 else 0.8
			var width := 0.23 if rarity == 3 else 0.14
			beam.mesh = stage.shape("disc" if rarity == 3 else "spire")
			beam.material_override = stage.material(color, true)
			beam.position = Vector3(at.x, height * 0.5 + 0.16, at.z)
			beam.scale = Vector3(width, height, width)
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
