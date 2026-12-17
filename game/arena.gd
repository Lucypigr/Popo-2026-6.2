extends Node3D
## Grid buckets serve local combat queries. A shared flow field handles static obstacles.

const CELL := 1.25
const GRID := Vector2i(38, 25)
const ORIGIN := Vector2(-23.75, -15.625)
const DIRECTIONS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const ROOM_NAMES := ["灰燼門廊", "沉鐘祭室", "深窟迴廊"]
const FLOOR := Rect2(-22.0, -14.0, 44.0, 28.0)

var map_layout: RefCounted
var grid := GRID
var origin := ORIGIN
var gate_open := false
var obstacles: Array[Rect2] = []
var blocked := PackedByteArray()
var distances := PackedInt32Array()
var flow_target := Vector2i(-1, -1)
var residents: Dictionary = {}

func _init() -> void:
	configure(null)

func configure(layout: RefCounted) -> void:
	map_layout = layout
	gate_open = false
	obstacles.clear()
	grid = GRID
	origin = ORIGIN
	if layout != null:
		grid = layout.bounds.size
		origin = Vector2(layout.bounds.position)*CELL
		rebuild_flow()
		return
	for x: float in [-7.4, 7.4]:
		obstacles.append(Rect2(x - 0.38, -14.0, 0.76, 10.5))
		obstacles.append(Rect2(x - 0.38, 3.5, 0.76, 10.5))
	for p: Vector2 in [Vector2(-15, -5), Vector2(-15, 5), Vector2(0, -5), Vector2(0, 5), Vector2(15, -5), Vector2(15, 5)]:
		obstacles.append(Rect2(p - Vector2(0.67, 0.67), Vector2(1.34, 1.34)))
	rebuild_flow()

func rebuild_flow() -> void:
	flow_target = Vector2i(-1,-1)
	blocked.resize(grid.x * grid.y)
	distances.resize(blocked.size())
	for y in grid.y:
		for x in grid.x:
			var cell := Vector2i(x, y)
			blocked[index(cell)] = int(not walkable(center(cell), 0.72 if map_layout != null else 0.56))

func walkable(point: Vector2, radius: float = 0.0) -> bool:
	if map_layout != null:
		# Sample the bounding square, including edge-adjacent tiles. The grid
		# is shared by motion, projectile collision, and navigation.
		var first: Vector2i = map_layout.tile_at(point-Vector2.ONE*radius)
		var last: Vector2i = map_layout.tile_at(point+Vector2.ONE*radius)
		for y in range(first.y,last.y+1):
			for x in range(first.x,last.x+1):
				var p := Vector2i(x,y)
				if not map_layout.tiles.has(p) or (not gate_open and p in map_layout.gate):
					return false
		return true
	if not FLOOR.grow(-radius).has_point(point):
		return false
	for box in obstacles:
		if box.grow(radius).has_point(point):
			return false
	return true

func move(point: Vector2, offset: Vector2, radius: float) -> Vector2:
	var next := point + Vector2(offset.x, 0.0)
	if walkable(next, radius):
		point.x = next.x
	next = point + Vector2(0.0, offset.y)
	if walkable(next, radius):
		point.y = next.y
	return point

func line_clear(from: Vector2, to: Vector2, radius: float = 0.0) -> bool:
	if map_layout != null:
		var steps := maxi(1,ceili(from.distance_to(to)/0.45))
		for i in range(steps+1):
			if not walkable(from.lerp(to,float(i)/steps),radius):
				return false
		return true
	if not FLOOR.grow(-radius).has_point(to):
		return false
	for box in obstacles:
		var grown := box.grow(radius)
		if grown.has_point(from) or grown.has_point(to):
			return false
		var a := grown.position
		var c := grown.end
		var b := Vector2(c.x, a.y)
		var d := Vector2(a.x, c.y)
		if Geometry2D.segment_intersects_segment(from, to, a, b) != null or Geometry2D.segment_intersects_segment(from, to, b, c) != null or Geometry2D.segment_intersects_segment(from, to, c, d) != null or Geometry2D.segment_intersects_segment(from, to, d, a) != null:
			return false
	return true

func index(cell: Vector2i) -> int:
	return cell.x + cell.y * grid.x

func cell_at(point: Vector2) -> Vector2i:
	return Vector2i(((point - origin) / CELL).floor()).clamp(Vector2i.ZERO, grid - Vector2i.ONE)

func center(cell: Vector2i) -> Vector2:
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * CELL

func update_flow(target: Vector2) -> void:
	var goal := cell_at(target)
	if blocked[index(goal)]:
		for step: Vector2i in DIRECTIONS:
			var adjacent := (goal + step).clamp(Vector2i.ZERO, grid - Vector2i.ONE)
			if not blocked[index(adjacent)]:
				goal = adjacent
				break
	if map_layout != null and blocked[index(goal)]:
		for distance in range(1,3):
			for y in range(-distance,distance+1):
				for x in range(-distance,distance+1):
					var adjacent := (goal+Vector2i(x,y)).clamp(Vector2i.ZERO,grid-Vector2i.ONE)
					if not blocked[index(adjacent)]:
						goal = adjacent
						break
				if not blocked[index(goal)]:
					break
			if not blocked[index(goal)]:
				break
	if goal == flow_target:
		return
	flow_target = goal
	distances.fill(10000)
	if blocked[index(goal)]:
		return
	var queue := PackedInt32Array()
	queue.append(index(goal))
	distances[index(goal)] = 0
	var head := 0
	while head < queue.size():
		var current := queue[head]
		head += 1
		var coords := Vector2i(current % grid.x, current / grid.x)
		for step: Vector2i in DIRECTIONS:
			var next := coords + step
			if next.x < 0 or next.y < 0 or next.x >= grid.x or next.y >= grid.y:
				continue
			var next_index := index(next)
			if blocked[next_index] or distances[next_index] != 10000:
				continue
			distances[next_index] = distances[current] + 1
			queue.append(next_index)

func steer(point: Vector2, target: Vector2) -> Vector2:
	if line_clear(point, target, 0.45):
		return point.direction_to(target)
	var cell := cell_at(point)
	var best := cell
	for step: Vector2i in DIRECTIONS:
		var next := (cell + step).clamp(Vector2i.ZERO, grid - Vector2i.ONE)
		if distances[index(next)] < distances[index(best)]:
			best = next
	return point.direction_to(center(best)) if best != cell else point.direction_to(target)

func refresh_buckets(enemies: Array) -> void:
	residents.clear()
	for enemy in enemies:
		if not enemy.alive:
			continue
		var cell := cell_at(enemy.pos)
		if not residents.has(cell):
			residents[cell] = []
		residents[cell].append(enemy)

func nearby(point: Vector2, radius: float) -> Array:
	var first := cell_at(point - Vector2.ONE * radius)
	var last := cell_at(point + Vector2.ONE * radius)
	var found := []
	var reach_sq := radius * radius
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for enemy in residents.get(Vector2i(x, y), []):
				if enemy.alive and point.distance_squared_to(enemy.pos) <= reach_sq:
					found.append(enemy)
	return found

func room_name(x: float) -> String:
	return ROOM_NAMES[0] if x < -7.4 else ROOM_NAMES[2] if x > 7.4 else ROOM_NAMES[1]

func unlock_gate() -> void:
	if map_layout != null and not gate_open:
		gate_open = true
		rebuild_flow()
