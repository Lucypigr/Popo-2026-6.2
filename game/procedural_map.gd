extends RefCounted
## Seeded topology, tile geometry and encounter plans; no dependency on rendering or saves.
const TILE := 1.25
const PITCH := 18
const DIRECTIONS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const THEMES := ["灰燼墓穴", "沉鐘聖堂", "腐晶深窟"]
const TYPES := ["安全起始區", "一般戰鬥房", "大型敵群房", "菁英房", "寶箱房", "強化祭壇", "伏擊區", "最終守衛房"]
const ENEMIES := [
	["cinderling","cinderling","shield_guard","cryptmaul","bone_archer","hexdrifter","rift_assassin"],
	["bone_archer","hexdrifter","bell_mender","shield_guard","bone_archer","cinderling","cryptmaul"],
	["grave_beast","grave_beast","rift_assassin","hexdrifter","cinderling","shield_guard","bell_mender"],
]
const REWARD_RESERVE := 96 # <= 90 formal kills + one chest + one ambush reward.
var seed_value: int
var theme: int
var difficulty: int
var rooms: Array[Dictionary] = []
var links: Array[Vector2i] = []
var tiles := {} # Vector2i -> room index, -1 for corridor
var props: Array[Dictionary] = []
var gate: Array[Vector2i] = []
var total := 0
var guardian := -1
var bounds := Rect2i()
var random := RandomNumberGenerator.new()

func build(value: int, style: int, tier: int) -> void:
	seed_value = value
	theme = clampi(style, 0, 2)
	difficulty = clampi(tier, 0, 2)
	random.seed = value
	rooms.clear()
	links.clear()
	tiles.clear()
	props.clear()
	gate.clear()
	total = 0
	var occupied := {}
	for p: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i(1,1),Vector2i.DOWN]:
		occupied[p] = rooms.size()
		rooms.append({"cell":p})
	links.assign([Vector2i(0,1),Vector2i(1,2),Vector2i(2,3),Vector2i(3,0)])
	var count := random.randi_range(8,12)
	while rooms.size() < count:
		var choices: Array[Dictionary] = []
		for i in rooms.size():
			for direction: Vector2i in DIRECTIONS:
				var p: Vector2i = rooms[i].cell + direction
				if occupied.has(p):
					continue
				# Crypts stretch horizontally; cathedral favors elongated nave;
				# caves grow irregularly in all directions.
				var weight := 3 if (theme == 0 and direction.x != 0) or (theme == 1 and direction.y != 0) else 1
				for n in weight:
					choices.append({"parent":i,"cell":p})
		var choice: Dictionary = choices[random.randi_range(0,choices.size()-1)]
		links.append(Vector2i(choice.parent,rooms.size()))
		occupied[choice.cell] = rooms.size()
		rooms.append({"cell":choice.cell})
	guardian = rooms.size()-1 # last addition is a leaf; single gated entrance
	var types := [1,2,3,4,5,6]
	for i in range(count-8):
		types.append([1,2,6][random.randi_range(0,2)])
	# Fisher-Yates, using only the seeded RNG.
	for i in range(types.size()-1,0,-1):
		var j := random.randi_range(0,i)
		var tmp: int = types[i]
		types[i] = types[j]
		types[j] = tmp
	var combat_rooms: Array[int] = []
	var seal_count := 0
	for i in count:
		var room: Dictionary = rooms[i]
		room.type = 0 if i == 0 else 7 if i == guardian else types[i-1]
		room.seal = room.type in [1,2,3] and seal_count < 3
		# Precisely one seal of each mandatory combat type, not an optional duplicate.
		if room.seal:
			for j in i:
				if rooms[j].type == room.type and rooms[j].seal:
					room.seal = false
			seal_count += int(room.seal)
		var size := Vector2i(12,12)
		if theme == 0:
			size = Vector2i(14,12)
		elif theme == 1:
			size = Vector2i(12,14) if room.type != 2 else Vector2i(16,16)
		else:
			size = Vector2i(12+2*random.randi_range(0,1),12+2*random.randi_range(0,1))
		room.center = room.cell * PITCH
		room.rect = Rect2i(room.center-size/2,size)
		room.spawns = []
		room.count = 0
		room.remaining = 0
		room.visited = false
		room.active = false
		room.completed = false
		room.claimed = false
		fill_rect(room.rect, i)
		if room.type in [1,2,3,6,7]:
			combat_rooms.append(i)
	# Links use straight adjacent-cell corridors; room tiles keep ownership.
	for edge: Vector2i in links:
		var a: Vector2i = rooms[edge.x].center
		var b: Vector2i = rooms[edge.y].center
		var direction := b-a
		var half := 1 if theme == 0 else 2
		var rect := Rect2i(Vector2i(mini(a.x,b.x),mini(a.y,b.y)),Vector2i(absi(direction.x)+1,absi(direction.y)+1))
		if direction.x != 0:
			rect.position.y -= half
			rect.size.y += half*2
		else:
			rect.position.x -= half
			rect.size.x += half*2
		fill_rect(rect,-1)
		if edge.y == guardian:
			var middle := (a+b)/2
			for offset in range(-half,half+1):
				gate.append(middle+Vector2i(0,offset) if direction.x != 0 else middle+Vector2i(offset,0))
	for i in count:
		decorate(i)
	var budget := 60 + difficulty*10 + random.randi_range(0,10)
	var weights := 0
	for i in combat_rooms:
		weights += room_weight(rooms[i].type)
	var counts: Array[int] = []
	var left := budget
	for i in combat_rooms:
		var count_for_room := floori(float(budget*room_weight(rooms[i].type))/weights)
		counts.append(count_for_room)
		left -= count_for_room
	for n in left:
		counts[n%counts.size()] += 1
	for n in combat_rooms.size():
		var i := combat_rooms[n]
		var room := rooms[i]
		room.count = counts[n]
		room.remaining = room.count
		total += room.count
		var candidates: Array[Vector2i] = []
		for y in range(room.rect.position.y+2,room.rect.end.y-2):
			for x in range(room.rect.position.x+2,room.rect.end.x-2):
				var p := Vector2i(x,y)
				if tiles.has(p) and p.distance_squared_to(room.center) >= 4 and safe_spawn(p):
					candidates.append(p)
		# Every spawn uses a unique interior tile, separated from entrances.
		for j in room.count:
			var at := random.randi_range(0,candidates.size()-1)
			var p := candidates[at]
			candidates.remove_at(at)
			var pool: Array = ENEMIES[theme]
			var kind: String = pool[random.randi_range(0,pool.size()-1)]
			if room.type == 7 and j == 0:
				kind = "cryptmaul"
			elif room.type == 6 and j % 3 == 0:
				kind = "rift_assassin" if theme != 2 else "grave_beast"
			room.spawns.append({"point":world(p),"kind":kind,"elite":(room.type in [3,7] and j==0),"seed":random.randi()})
	var first: Vector2i = tiles.keys()[0]
	bounds = Rect2i(first,Vector2i.ONE)
	for p: Vector2i in tiles:
		bounds = bounds.expand(p)
	bounds = bounds.grow(2)

func fill_rect(rect: Rect2i, owner: int) -> void:
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var p := Vector2i(x,y)
			if owner >= 0 or not tiles.has(p):
				tiles[p] = owner

func room_weight(type: int) -> int:
	return 4 if type in [2,7] else 3 if type in [3,6] else 2

func decorate(i: int) -> void:
	var room := rooms[i]
	var rect: Rect2i = room.rect
	var corners := [rect.position+Vector2i(2,2),Vector2i(rect.end.x-3,rect.position.y+2),Vector2i(rect.position.x+2,rect.end.y-3),rect.end-Vector2i(3,3)]
	var models: Array = [["coffin","gravestone","torch","pillar"],["pillar","altar","torch","arch"],["rock","crystal","cave_wall","stalagmite"]][theme]
	for j in corners.size():
		var p: Vector2i = corners[j]
		tiles.erase(p) # solid, one tile footprint, routes remain clear
		props.append({"room":i,"point":world(p),"model":models[j],"solid":true})
	if room.type in [4,5]:
		props.append({"room":i,"point":world(room.center+Vector2i(0,-2)),"model":"chest" if room.type==4 else "altar","solid":true})
		tiles.erase(room.center+Vector2i(0,-2))
	# Distinct floor modules; corridor archways and scenery use matching tiles.
	props.append({"room":i,"point":world(room.center),"model":"floor_cave" if theme==2 else "floor_stone","solid":false})

static func world(p: Vector2i) -> Vector2:
	return Vector2(p)*TILE+Vector2.ONE*TILE*0.5

func tile_at(point: Vector2) -> Vector2i:
	return Vector2i((point/TILE).floor())

func room_at(point: Vector2) -> int:
	return int(tiles.get(tile_at(point),-1))

func reachable(open_gate: bool) -> Dictionary:
	var visited := {}
	var queue: Array[Vector2i] = [rooms[0].center]
	visited[queue[0]] = true
	var head := 0
	while head < queue.size():
		var p := queue[head]
		head += 1
		for step: Vector2i in DIRECTIONS:
			var next := p+step
			if tiles.has(next) and not visited.has(next) and (open_gate or next not in gate):
				visited[next] = true
				queue.append(next)
	return visited

func validate() -> bool:
	if rooms.size() < 8 or rooms.size() > 12 or total < 60 or total > 90 or links.size() < rooms.size():
		return false
	var open := reachable(true)
	var closed := reachable(false)
	var seals := 0
	var sum := 0
	var kinds := {}
	for i in rooms.size():
		var room := rooms[i]
		kinds[room.type] = true
		seals += int(room.seal)
		sum += int(room.count)
		if not open.has(room.center) or (closed.has(room.center) != (i!=guardian)):
			return false
		if room.spawns.size()!=room.count:
			return false
		for spawn: Dictionary in room.spawns:
			var p := tile_at(spawn.point)
			if not open.has(p) or tiles.get(p,-1)!=i or not safe_spawn(p):
				return false
		for j in i:
			if room.rect.intersects(rooms[j].rect):
				return false
	return seals==3 and sum==total and kinds.size()==8 and open.size()==tiles.size()

func safe_spawn(p: Vector2i) -> bool:
	for y in range(-1,2):
		for x in range(-1,2):
			if not tiles.has(p+Vector2i(x,y)):
				return false
	return true
