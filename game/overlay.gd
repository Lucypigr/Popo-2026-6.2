extends Control
## One logical safe area for mouse, keyboard and independently tracked touch pointers.

signal cast_requested(id: String, direction: Vector2, mode: int)
signal restart_requested(count: int)
signal quality_changed(high: bool)
signal training_action(action: StringName, index: int)
signal gems_changed
signal gear_requested(id: int)
signal redeem_requested(id: int)
signal difficulty_changed(index: int)
signal mixed_changed(enabled: bool)
signal explore_action(action: StringName, value: int)
const ProcMap = preload("res://game/procedural_map.gd")
const MAP_BUTTON := Rect2(302,25,150,36)
const EXPLORE_BUTTON := Rect2(479,465,194,42)
const MINI_MAP := Rect2(925,100,196,196)
const MAP_CLOSE := Rect2(930,103,100,38)
const MAP_START := Rect2(821,321,208,44)
const MAP_FIXED := Rect2(821,375,208,44)
const MAP_PERF := Rect2(821,429,208,38)
const MAP_SETTLE := Rect2(821,491,208,46)
const MAP_SEED_MINUS := Rect2(821,282,38,34)
const MAP_SEED_PLUS := Rect2(991,282,38,34)
var map_open := false
var map_data: Dictionary = {}
var map_mode := 0
var map_seed := 7072026
var map_theme := 0
var seed_field: LineEdit
const SEED_FIELD := Rect2(862,282,126,34)

enum { AUTO, MOUSE, TOUCH }
const EnemyRules = preload("res://game/enemy_rules.gd")
const Catalog = preload("res://game/catalog.gd")
const Gems = preload("res://game/gems.gd")
const Media = preload("res://game/battle_media.gd")
const GearPanel = preload("res://game/gear_panel.gd")
const Training = preload("res://game/training.gd")
const Ailments = preload("res://game/ailments.gd")
const Stats = preload("res://game/combat_stats.gd")
const GOLD := Color("#caa47c")
const IVORY := Color("#f4e2c6")
const MUTE := Color("#b4a7a9")
const EDGE := Color("#705264")
const PANEL := Color("#201821ed")
const LEFT := Vector2(127, 529)
const MOVE_AREA_RIGHT := 310.0
const MOVE_AREA_TOP := 370.0
const STICK_RING := 63.0
const STICK_TRAVEL := 55.0
const STICK_DEADZONE := 7.0
const TOUCH_MOUSE_GRACE_MS := 650
const MOVE_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]
const ATTACK_POINTS := [Vector2(1050, 527), Vector2(974, 571), Vector2(963, 486), Vector2(1039, 438)]
const RADII := [39.0, 31.0, 31.0, 31.0]
const LAB_BUTTON := Rect2(1015, 25, 110, 36)
const GEAR_BUTTON := Rect2(693, 25, 72, 36)
const RESULT_LOOT := Rect2(479, 420, 194, 34)
const GEM_BAG := Rect2(841, 38, 125, 42)
const GEM_BUTTON := Rect2(771, 25, 112, 36)
const QUALITY_BUTTON := Rect2(894, 25, 111, 36)
const RESTART_BUTTON := Rect2(479, 364, 194, 48)
const BENCH_BUTTONS := [Rect2(845, 123, 80, 31), Rect2(937, 123, 80, 31), Rect2(1029, 123, 80, 31)]
const RUN_BUTTON := Rect2(845, 163, 264, 32)
const TEST_BUTTON := Rect2(845, 203, 264, 32)
const GROUP_BUTTON := Rect2(684,112,112,43)
const VISUAL_PREV := Rect2(390,188,38,36)
const VISUAL_CAST := Rect2(434,188,200,36)
const VISUAL_NEXT := Rect2(640,188,38,36)
const TRAIN_PANEL := Rect2(25, 103, 349, 286)
const TRAIN_CONTROLS := [
	[Rect2(39, 150, 39, 32), &"previous", 0, "<"],
	[Rect2(320, 150, 39, 32), &"next", 0, ">"],
	[Rect2(39, 190, 59, 31), &"adjust", -1, "-"],
	[Rect2(299, 190, 60, 31), &"adjust", 1, "+"],
	[Rect2(108, 190, 85, 31), &"target", 0, ""],
	[Rect2(203, 190, 86, 31), &"rank", 0, ""],
	[Rect2(39, 276, 100, 32), &"refill", 0, "生命法力"],
	[Rect2(149, 276, 100, 32), &"cooldown", 0, "冷卻重置"],
	[Rect2(259, 276, 100, 32), &"impact", 0, "試受擊"],
	[Rect2(249, 319, 110, 32), &"clear", 0, "清空統計"],
	[Rect2(249, 354, 110, 27), &"exit", 0, "返回冒險"],
]
const FONT_PATH := "res://assets/fonts/Interface.otf"
const TITLE_PATH := "res://assets/fonts/Title.otf"

const DIFF_BUTTONS := [Rect2(845,300,80,36),Rect2(937,300,80,36),Rect2(1029,300,80,36)]
const MIX_BUTTON := Rect2(845,342,264,34)
const ENEMY_PANEL := Rect2(830,100,294,284)
const ENEMY_KIND_PREV := Rect2(842,139,42,36)
const ENEMY_KIND_NEXT := Rect2(1070,139,42,36)
const ENEMY_AFFIX := Rect2(842,184,270,36)
const ENEMY_AFFIX_TWO := Rect2(842,225,270,36)
const ENEMY_DIFF := Rect2(842,267,270,36)
const ENEMY_SPAWN := Rect2(842,331,270,40)
var difficulty_choice := 0
var active_difficulty := 0
var mixed_choice := false
var affix_icons: Dictionary = {}
var focus_name := ""
var focus_affixes: Array = []
var elite_labels: Array[Dictionary] = []
var gear_panel := GearPanel.new()
var floor_labels: Array[Dictionary] = []
var legendary_name := ""
var legendary_time := 0.0
var gems: Gems
var gem_open := false
var skill_ids: Array = Catalog.SKILL_ORDER.duplicate()
var gem_specs: Dictionary = {}
var gem_icons: Dictionary = {}
var gem_slot := 0
var gem_socket := 0
var gem_detail := ""
var gem_feedback := ""
var gem_previous: Dictionary = {}
var active_page := 0
var support_page := 0
var gem_filter := 0
var gem_fixture := -1
const GEM_FIXTURE := Rect2(655,38,175,42)
var gem_search: LineEdit
const GEM_SEARCH := Rect2(430,94,185,43)
const COLLECTION_SEARCH := Rect2(310,93,195,42)

func filtered_gems(active: bool) -> Array:
	var ids: Array = Gems.ACTIVE if active else Gems.SUPPORT.keys()
	var result := []
	for id in ids:
		if not gem_search.text.is_empty() and not (Gems.label(id).contains(gem_search.text) or id.contains(gem_search.text.to_lower())):
			continue
		if gem_filter == 1 and not gems.owns(id):
			continue
		if gem_filter == 2 and gems.owns(id):
			continue
		if gem_filter == 3 and not active and not Gems.reason(gems.slots()[gem_slot].active,id).is_empty():
			continue
		result.append(id)
	return result
const GEM_CLOSE := Rect2(981,38,125,42)
const GEM_LINK := Rect2(824,480,132,42)
const GEM_REMOVE := Rect2(965,480,132,42)

var typeface: Font
var title_face: Font
var mouse_mode := true
var mouse_attack := false
var lab_open := false
var quality := true
var joystick := -1
var stick_origin := LEFT
var stick_center := LEFT
var last_touch_ms := -TOUCH_MOUSE_GRACE_MS
var held_movement_keys: Dictionary = {}
var web_window: JavaScriptObject
var web_page: JavaScriptObject
var web_canvas: JavaScriptObject
var web_interrupt: JavaScriptObject
var web_cancel: JavaScriptObject
var stick := Vector2.ZERO
var touch_skill: Dictionary = {}
var aiming := -1
var aim_vector := Vector2.ZERO
var current_health := 1.0
var max_health := 1.0
var mana := 0.0
var max_mana := 1.0
var shield := 0.0
var combat_icons: Dictionary = {}
var training_view: Dictionary = {}
var player_conditions: Dictionary = {}
var enemy_conditions: Dictionary = {}
var cooldown_spans: Dictionary = {}
var cooldowns: Dictionary = {}
var damage_flash := 0.0
var room := ""
var wave := 1
var living := 0
var embers := 0
var stress := 0
var fps := 0
var bullets := 0
var cpu := 0.0
var draws := 0
var message := ""
var message_time := 0.0
var result := ""
var results_kills := 0
var results_embers := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	seed_field = LineEdit.new()
	add_child(seed_field)
	seed_field.position = SEED_FIELD.position
	seed_field.size = SEED_FIELD.size
	seed_field.max_length = 10
	seed_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	seed_field.placeholder_text = "Seed"
	seed_field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	seed_field.text_submitted.connect(func(_value: String): commit_map_seed())
	seed_field.hide()
	gem_search = LineEdit.new()
	add_child(gem_search)
	gem_search.position = GEM_SEARCH.position
	gem_search.size = GEM_SEARCH.size
	gem_search.placeholder_text = "搜尋寶石"
	gem_search.text_changed.connect(func(value: String):
		active_page = 0
		support_page = 0
		gear_panel.gem_page = 0
		gear_panel.gem_query = value)
	gem_search.hide()
	combat_icons = Media.load_icons()
	for id in EnemyRules.AFFIXES:
		affix_icons[id] = load("res://assets/enemies/icons/"+id+".svg")
	for id in Gems.ACTIVE + Gems.SUPPORT.keys():
		var path := "res://assets/gems/icons/%s.svg" % id
		if ResourceLoader.exists(path):
			gem_icons[id] = load(path)
	typeface = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else ThemeDB.fallback_font
	title_face = load(TITLE_PATH) if ResourceLoader.exists(TITLE_PATH) else typeface
	gem_search.add_theme_font_override("font",typeface)
	get_viewport().size_changed.connect(interrupt_input)
	if OS.has_feature("web"):
		mouse_mode = not bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches || (navigator.maxTouchPoints > 0 && !matchMedia('(pointer: fine)').matches)"))
		register_web_input_events()
	elif DisplayServer.is_touchscreen_available():
		mouse_mode = false

func register_web_input_events() -> void:
	web_window = JavaScriptBridge.get_interface("window")
	web_page = JavaScriptBridge.get_interface("document")
	web_canvas = web_page.getElementById("canvas")
	web_interrupt = JavaScriptBridge.create_callback(on_web_interrupt)
	web_cancel = JavaScriptBridge.create_callback(on_web_touch_cancel)
	web_window.addEventListener("blur", web_interrupt)
	web_window.addEventListener("pagehide", web_interrupt)
	web_page.addEventListener("visibilitychange", web_interrupt)
	# The Godot Web template otherwise forwards touchcancel as an ordinary release.
	web_canvas.addEventListener("touchcancel", web_cancel, true)

func _exit_tree() -> void:
	if web_window != null:
		web_window.removeEventListener("blur", web_interrupt)
		web_window.removeEventListener("pagehide", web_interrupt)
		web_page.removeEventListener("visibilitychange", web_interrupt)
		web_canvas.removeEventListener("touchcancel", web_cancel, true)

func on_web_interrupt(_args: Array) -> void:
	interrupt_input()

func on_web_touch_cancel(args: Array) -> void:
	var changed: JavaScriptObject = args[0].changedTouches
	for index in int(changed.length):
		cancel_touch(int(changed.item(index).identifier))

func _process(delta: float) -> void:
	var collection := gear_panel.opened and gear_panel.tab == 1
	var show_search := gem_open or collection
	if gem_search.visible != show_search:
		gem_search.visible = show_search
	if show_search:
		var search_at := COLLECTION_SEARCH if collection else GEM_SEARCH
		if gem_search.position != search_at.position:
			gem_search.position = search_at.position
		if gem_search.size != search_at.size:
			gem_search.size = search_at.size
	if seed_field.visible != map_open:
		seed_field.visible = map_open
	message_time = maxf(0.0, message_time - delta)
	legendary_time = maxf(0.0, legendary_time - delta)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		interrupt_input()

func interrupt_input() -> void:
	reset_touch()
	held_movement_keys.clear()

func release_joystick() -> void:
	joystick = -1
	stick = Vector2.ZERO
	stick_center = LEFT

func reset_touch() -> void:
	release_joystick()
	touch_skill.clear()
	mouse_attack = false
	aiming = -1
	aim_vector = Vector2.ZERO

func movement() -> Vector2:
	if not result.is_empty() or gem_open:
		return Vector2.ZERO
	var keyboard := Vector2(
		int(held_movement_keys.has(KEY_D) or held_movement_keys.has(KEY_RIGHT)) - int(held_movement_keys.has(KEY_A) or held_movement_keys.has(KEY_LEFT)),
		int(held_movement_keys.has(KEY_S) or held_movement_keys.has(KEY_DOWN)) - int(held_movement_keys.has(KEY_W) or held_movement_keys.has(KEY_UP))
	)
	return stick if joystick >= 0 else keyboard.limit_length()

func cursor_direction(origin: Vector2, camera: Camera3D) -> Vector2:
	if not mouse_mode:
		return Vector2.ZERO
	var cursor := get_global_mouse_position()
	if not Rect2(Vector2.ZERO, Vector2(1152, 648)).has_point(cursor):
		return Vector2.ZERO
	var ray_start := camera.project_ray_origin(cursor)
	var ray := camera.project_ray_normal(cursor)
	var cross: Variant = Plane(Vector3.UP, 0).intersects_ray(ray_start, ray)
	if cross == null:
		return Vector2.ZERO
	return origin.direction_to(Vector2(cross.x, cross.z))

func auto_attack_held() -> bool:
	return mouse_attack and not modal_open()

func modal_open() -> bool:
	return gem_open or gear_panel.opened or map_open

func toggle_gear() -> void:
	if gear_panel.gear == null:
		return
	gear_panel.opened = not gear_panel.opened
	gem_open = false
	lab_open = false
	interrupt_input()
	if gear_panel.opened:
		gear_panel.refresh()

func gear_press(point: Vector2) -> void:
	match gear_panel.press(point):
		"close":
			toggle_gear()
		"equip":
			gear_requested.emit(gear_panel.selected)
			gear_panel.refresh()
		"build":
			gear_panel.opened = false
			toggle_gems()
		"redeem":
			redeem_requested.emit(gear_panel.selected)
			gear_panel.refresh()

func open_rewards() -> void:
	if not gear_panel.opened:
		toggle_gear()
	gear_panel.change_tab(3)

func announce_legendary(item_name: String) -> void:
	legendary_name = item_name
	legendary_time = 3.6

func _input(event: InputEvent) -> void:
	if gem_search.visible:
		if event is InputEventKey and gem_search.has_focus() and event.physical_keycode != KEY_ESCAPE:
			return
		if (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventScreenDrag) and Rect2(gem_search.position,gem_search.size).has_point(event.position):
			if event is InputEventScreenTouch and event.pressed:
				gem_search.grab_focus()
			return
	if map_open:
		if event is InputEventKey and seed_field.has_focus() and event.physical_keycode != KEY_ESCAPE:
			return
		if (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventScreenDrag) and SEED_FIELD.has_point(event.position):
			if event is InputEventScreenTouch and event.pressed:
				seed_field.grab_focus()
			return
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_M,KEY_ESCAPE]:
			map_open = false
		elif event is InputEventScreenTouch and event.pressed and not event.canceled:
			use_touch()
			map_press(event.position)
		elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and mouse_available():
			map_press(event.position)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_M and not modal_open():
		toggle_map()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_I or (event.physical_keycode == KEY_ESCAPE and gear_panel.opened):
			toggle_gear()
			get_viewport().set_input_as_handled()
			return
	if gear_panel.opened:
		if event is InputEventScreenTouch and event.pressed and not event.canceled:
			use_touch()
			gear_press(event.position)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and mouse_available():
			gear_press(event.position)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_G,KEY_ESCAPE]:
		if event.physical_keycode == KEY_G or gem_open:
			toggle_gems()
			get_viewport().set_input_as_handled()
			return
	if gem_open:
		if event is InputEventScreenTouch and event.pressed and not event.canceled:
			use_touch()
			gem_press(event.position)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and mouse_available():
			gem_press(event.position)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.physical_keycode in MOVE_KEYS:
		if event.pressed:
			held_movement_keys[event.physical_keycode] = true
		else:
			held_movement_keys.erase(event.physical_keycode)
	if event is InputEventKey and event.pressed and not event.echo:
		mouse_mode = true
		match event.physical_keycode:
			KEY_TAB, KEY_F1:
				lab_open = not lab_open
				get_viewport().set_input_as_handled()
			KEY_1, KEY_2, KEY_3:
				if lab_open:
					restart_requested.emit([25, 50, 100][event.physical_keycode - KEY_1])
			KEY_ENTER, KEY_SPACE:
				if not result.is_empty():
					restart_requested.emit(0)
			KEY_Q:
				request_skill(1, Vector2.ZERO, MOUSE)
			KEY_E:
				request_skill(2, Vector2.ZERO, MOUSE)
			KEY_R:
				request_skill(3, Vector2.ZERO, MOUSE)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			mouse_attack = false
		elif mouse_available():
			mouse_mode = true
			if not interface_press(event.position, true):
				mouse_attack = true
				request_skill(0, Vector2.ZERO, MOUSE)
	elif event is InputEventScreenTouch:
		use_touch()
		touch(event)
	elif event is InputEventScreenDrag:
		use_touch()
		if event.index == joystick:
			update_stick(event.position)
		elif touch_skill.has(event.index):
			aiming = event.index
			aim_vector = event.position - touch_skill[event.index].start
			touch_skill[event.index].drag = aim_vector
	elif event is InputEventMouseMotion and event.relative.length() >= 3.0 and mouse_available():
		mouse_mode = true

func use_touch() -> void:
	mouse_mode = false
	mouse_attack = false
	last_touch_ms = Time.get_ticks_msec()

func mouse_available() -> bool:
	return joystick < 0 and touch_skill.is_empty() and Time.get_ticks_msec() - last_touch_ms >= TOUCH_MOUSE_GRACE_MS

func update_stick(point: Vector2) -> void:
	var offset := point - stick_origin
	var strength := clampf((offset.length() - STICK_DEADZONE) / (STICK_TRAVEL - STICK_DEADZONE), 0.0, 1.0)
	stick = offset.normalized() * strength

func cancel_touch(index: int) -> void:
	if joystick == index:
		release_joystick()
	touch_skill.erase(index)
	if aiming == index:
		aiming = -1
		aim_vector = Vector2.ZERO

func can_start_movement(point: Vector2) -> bool:
	# Wide Web viewports can report negative logical x in the left letterbox.
	return point.x < MOVE_AREA_RIGHT and point.y >= MOVE_AREA_TOP and point.y < 648.0

func touch(event: InputEventScreenTouch) -> void:
	if event.canceled:
		cancel_touch(event.index)
		return
	if event.pressed:
		if interface_press(event.position, false):
			return
		if joystick == -1 and can_start_movement(event.position):
			joystick = event.index
			stick_origin = LEFT if event.position.distance_to(LEFT) <= STICK_RING else event.position
			stick_center = stick_origin.clamp(Vector2(71, 440), Vector2(276, 553))
			update_stick(event.position)
		else:
			var slot := ability_at(event.position)
			if slot >= 0:
				touch_skill[event.index] = {"slot": slot, "start": event.position, "drag": Vector2.ZERO}
		return
	var data: Dictionary = touch_skill.get(event.index, {})
	cancel_touch(event.index)
	if data.is_empty():
		return
	var offset: Vector2 = event.position - data.start
	if offset.length() < 17.0 and data.drag.length() >= 17.0:
		offset = data.drag
	request_skill(data.slot, offset.normalized(), TOUCH if offset.length() >= 17.0 else AUTO)

func interface_press(point: Vector2, mouse: bool) -> bool:
	if MAP_BUTTON.has_point(point) or (not map_data.is_empty() and not lab_open and MINI_MAP.has_point(point)) or (not result.is_empty() and EXPLORE_BUTTON.has_point(point)):
		toggle_map()
		return true
	if GEAR_BUTTON.has_point(point):
		toggle_gear()
		return true
	if GEM_BUTTON.has_point(point):
		toggle_gems()
		return true
	if not result.is_empty() and RESULT_LOOT.has_point(point) and gear_panel.gear != null:
		open_rewards()
		return true
	if not result.is_empty() and RESTART_BUTTON.has_point(point):
		restart_requested.emit(0)
		return true
	if LAB_BUTTON.has_point(point):
		lab_open = not lab_open
		return true
	if QUALITY_BUTTON.has_point(point):
		quality = not quality
		quality_changed.emit(quality)
		return true
	if lab_open:
		for i in BENCH_BUTTONS.size():
			if BENCH_BUTTONS[i].has_point(point):
				restart_requested.emit([25, 50, 100][i])
				return true
		if RUN_BUTTON.has_point(point):
			restart_requested.emit(0)
			return true
		if TEST_BUTTON.has_point(point):
			restart_requested.emit(-1)
			return true
		for i in DIFF_BUTTONS.size():
			if DIFF_BUTTONS[i].has_point(point):
				difficulty_changed.emit(i)
				return true
		if MIX_BUTTON.has_point(point):
			mixed_changed.emit(not mixed_choice)
			return true
		if Rect2(830, 75, 294, 306).has_point(point):
			return true
	if not training_view.is_empty() and not lab_open and ENEMY_PANEL.has_point(point):
		for entry in [[ENEMY_KIND_PREV,&"enemy_kind",-1],[ENEMY_KIND_NEXT,&"enemy_kind",1],[ENEMY_AFFIX,&"enemy_affix",0],[ENEMY_AFFIX_TWO,&"enemy_affix_two",0],[ENEMY_DIFF,&"enemy_difficulty",0],[ENEMY_SPAWN,&"enemy_spawn",0]]:
			if entry[0].has_point(point):
				training_action.emit(entry[1],entry[2])
				break
		return true
	if not training_view.is_empty() and not lab_open:
		if VISUAL_PREV.has_point(point) or VISUAL_NEXT.has_point(point):
			training_action.emit(&"visual_select",-1 if VISUAL_PREV.has_point(point) else 1)
			return true
		if VISUAL_CAST.has_point(point):
			training_action.emit(&"visual_cast",0)
			return true
	if not training_view.is_empty() and GROUP_BUTTON.has_point(point):
		training_action.emit(&"group",0)
		return true
	if not training_view.is_empty() and TRAIN_PANEL.has_point(point):
		for control in TRAIN_CONTROLS:
			if control[0].has_point(point):
				if control[1] == &"exit":
					restart_requested.emit(0)
				else:
					training_action.emit(control[1], control[2])
				return true
		for i in Ailments.IDS.size():
			if ailment_button(i).has_point(point):
				training_action.emit(&"ailment", i)
				return true
		return true
	if mouse:
		var slot := ability_at(point)
		if slot >= 0:
			request_skill(slot, Vector2.ZERO, AUTO)
			return true
	return not result.is_empty()

func request_skill(slot: int, direction: Vector2, mode: int) -> void:
	if result.is_empty() and not modal_open():
		cast_requested.emit(skill_ids[slot], direction, mode)

func ability_at(point: Vector2) -> int:
	for i in ATTACK_POINTS.size():
		if point.distance_to(ATTACK_POINTS[i]) <= RADII[i] + 4:
			return i
	return -1

func announce(text: String) -> void:
	message = text
	message_time = 2.65

func show_result(state: String, kills: int = 0, collected: int = 0) -> void:
	result = state
	results_kills = kills
	results_embers = collected
	if state.is_empty():
		legendary_time = 0.0

func update_status(location: String, current_wave: int, count: int, collected: int, benchmark: int) -> void:
	room = location
	wave = current_wave
	living = count
	embers = collected
	stress = benchmark

func update_diagnostics(new_fps: int, count: int, projectile_count: int, cpu_time: float, draw_calls: int) -> void:
	fps = new_fps
	living = count
	bullets = projectile_count
	cpu = cpu_time
	draws = draw_calls

func update_combat(hp: float, maximum: float, recharge: Dictionary, flash: float) -> void:
	current_health = hp
	max_health = maximum
	cooldowns = recharge
	damage_flash = flash

func _draw() -> void:
	if typeface == null:
		return
	shade_edge()
	if result.is_empty() and not modal_open():
		draw_elite_labels()
	draw_header()
	draw_vitals()
	draw_conditions(player_conditions, Vector2(367, 523), "自身")
	draw_conditions(enemy_conditions, Vector2(690,68) if not focus_name.is_empty() else Vector2(470,68), "目標")
	if not focus_name.is_empty() and not modal_open():
		var target_rect := Rect2(295,65,390,28)
		panel(target_rect,PANEL,GOLD if not focus_affixes.is_empty() else EDGE)
		centered(focus_name,Vector2(502+12*focus_affixes.size(),85),15,IVORY)
		for i in focus_affixes.size():
			draw_texture_rect(affix_icons[focus_affixes[i]],Rect2(301+i*24,69,20,20),false,EnemyRules.AFFIXES[focus_affixes[i]].color)
	if not training_view.is_empty():
		draw_training()
		if not lab_open:
			draw_enemy_lab()
	if not mouse_mode:
		draw_joystick()
	for index in ATTACK_POINTS.size():
		draw_skill(index)
	if aiming >= 0 and aim_vector.length() >= 17.0 and touch_skill.has(aiming):
		var slot: int = touch_skill[aiming].slot
		var origin: Vector2 = ATTACK_POINTS[slot]
		var dir := aim_vector.normalized()
		var color: Color = Catalog.SKILLS[skill_ids[slot]].color
		draw_line(origin, origin + dir * 81.0, Color(color, 0.82), 3.0, true)
		draw_colored_polygon(PackedVector2Array([origin + dir * 95.0, origin + dir * 76.0 + dir.orthogonal() * 7.0, origin + dir * 76.0 - dir.orthogonal() * 7.0]), color)
	if result.is_empty() and not modal_open():
		draw_floor_labels()
	if legendary_time > 0.0 and result.is_empty() and not modal_open():
		panel(Rect2(365,76,422,70),Color("#392330"),Color("#f99c76"))
		centered("傳奇掉落",Vector2(576,101),17,Color("#f99c76"))
		centered(legendary_name,Vector2(576,129),24,IVORY,title_face)
	elif message_time > 0.0 and result.is_empty() and training_view.is_empty():
		var alpha := clampf(message_time * 1.65, 0, 1)
		var plaque := Rect2(414, 84, 324, 47)
		panel(plaque, Color(0.11, 0.08, 0.12, alpha * 0.82), Color(GOLD, alpha * 0.62))
		centered(message, Vector2(576, 115), 20, Color(IVORY, alpha), title_face)
	if not map_data.is_empty() and not lab_open and result.is_empty() and not modal_open():
		draw_minimap()
	if lab_open:
		draw_lab()
	if not result.is_empty():
		draw_result()
	if gem_open:
		draw_gems()
	if gear_panel.opened:
		gear_panel.draw(self)
	if map_open:
		draw_map()

func shade_edge() -> void:
	for i in 14:
		var amount := float(14 - i) / 14.0
		var shadow := Color(0.047, 0.027, 0.057, amount * 0.064)
		draw_rect(Rect2(0, i * 5, 1152, 5), shadow)
		draw_rect(Rect2(0, 643 - i * 5, 1152, 5), shadow)
	if damage_flash > 0.0:
		draw_rect(Rect2(2, 2, 1148, 644), Color(0.96, 0.16, 0.19, damage_flash * 1.5), false, 9)

func draw_header() -> void:
	panel(Rect2(25, 24, 260, 64), PANEL, EDGE)
	draw_circle(Vector2(51, 55), 16, Color("#493142"))
	draw_colored_polygon(PackedVector2Array([Vector2(51, 40), Vector2(60, 55), Vector2(51, 70), Vector2(42, 55)]), GOLD)
	draw_circle(Vector2(51, 55), 3.5, Color("#533140"))
	write("餘燼地窖", Vector2(77, 56), 26, IVORY, title_face)
	write(room+" · "+EnemyRules.NAMES[active_difficulty], Vector2(78, 77), 12, MUTE)
	panel(Rect2(465, 23, 222, 41), PANEL, EDGE)
	var activity := "敵群 %d / 3    ·    剩餘 %d" % [wave, living] if stress == 0 else "壓力測試    ·    剩餘 %d" % living
	if not map_data.is_empty():
		activity = "印記 %d / 3 · 剩餘 %d" % [map_data.seals,map_data.remaining]
	centered(activity if training_view.is_empty() else "木樁 · 戰鬥測試場", Vector2(576, 49), 16, IVORY)
	button(MAP_BUTTON,"地下城地圖",map_open)
	button(GEAR_BUTTON, "背包", gear_panel.opened)
	button(GEM_BUTTON, "寶石構築台", gem_open)
	button(QUALITY_BUTTON, "畫質 · 高" if quality else "畫質 · 低", false)
	button(LAB_BUTTON, "效能測試", lab_open)

func draw_vitals() -> void:
	var box := Rect2(347, 552, 453, 73)
	panel(box, PANEL, EDGE)
	write("生命", Vector2(368, 573), 14, IVORY)
	write("%d / %d" % [int(current_health), int(max_health)], Vector2(413, 573), 14, Color("#efb5ac"))
	if shield > 0.0:
		write("護盾 %d" % int(shield), Vector2(567, 573), 13, Color("#b8ddff"))
	resource_bar(Rect2(369, 579, 290, 8), current_health, max_health, Color("#bb5d5e"))
	write("法力", Vector2(368, 607), 14, IVORY)
	write("%d / %d" % [int(mana), int(max_mana)], Vector2(413, 607), 14, Color("#a8ccef"))
	resource_bar(Rect2(484, 597, 175, 8), mana, max_mana, Color("#557eba"))
	draw_line(Vector2(678, 568), Vector2(678, 607), EDGE, 1)
	draw_circle(Vector2(704, 585), 8, Color("#4d3134"))
	draw_colored_polygon(PackedVector2Array([Vector2(704, 575), Vector2(711, 585), Vector2(704, 593), Vector2(697, 585)]), Color("#e5ae6e"))
	write("餘燼 %d" % embers, Vector2(721, 592), 17, IVORY)
	var prompt := "WASD 移動 · 左鍵攻擊 · Q / E / R 施法" if mouse_mode else "點按自動瞄準 · 拖曳技能手動瞄準"
	centered(prompt, Vector2(576, 642), 12, MUTE)

func resource_bar(rect: Rect2, amount: float, maximum: float, color: Color) -> void:
	draw_rect(rect, color.darkened(0.66))
	var fill := rect
	fill.size.x *= clampf(amount / maxf(maximum, 1.0), 0.0, 1.0)
	if fill.size.x > 0.0:
		draw_rect(fill, color)
	draw_rect(rect, color.darkened(0.25), false, 1.0)

func draw_conditions(conditions: Dictionary, at: Vector2, label: String) -> void:
	if conditions.is_empty():
		return
	var box := Rect2(at, Vector2(49 + conditions.size() * 25, 26))
	panel(box, PANEL, EDGE)
	write(label, at + Vector2(9, 18), 12, IVORY)
	var offset := 43.0
	for id: StringName in Ailments.IDS:
		if not conditions.has(id):
			continue
		draw_combat_icon(id, Rect2(at + Vector2(offset, 4), Vector2(18, 18)), Ailments.RULES[id].color)
		if conditions[id] > 1:
			write(str(conditions[id]), at + Vector2(offset + 11, 23), 10, IVORY)
		offset += 25

func draw_joystick() -> void:
	draw_circle(stick_center, STICK_RING, Color("#1c1525b9"))
	draw_arc(stick_center, STICK_RING, 0, TAU, 54, Color("#936e6dcc"), 2, true)
	draw_arc(stick_center, 49, 0, TAU, 48, Color("#613f53b2"), 1.4, true)
	for n in 4:
		var direction := Vector2.from_angle(n * PI / 2)
		draw_line(stick_center + direction * 49, stick_center + direction * 59, Color("#b48a78"), 2.0, true)
	var nub := stick_center + stick * 46.0
	draw_circle(nub, 24, Color("#5b3e4eea"))
	draw_arc(nub, 23, 0, TAU, 30, Color("#d7a77c"), 1.8, true)
	centered("移動", stick_center + Vector2(0, 86), 13, IVORY)

func draw_skill(index: int) -> void:
	var id: String = skill_ids[index]
	var spec: Dictionary = gem_specs.get(id,{}).get("spec",Catalog.SKILLS[id])
	var at: Vector2 = ATTACK_POINTS[index]
	var radius: float = RADII[index]
	var tint: Color = spec.color
	var remaining: float = cooldowns.get(id, 0.0)
	draw_circle(at, radius + 4, Color("#211724e8"))
	draw_circle(at, radius - 3, Color("#342633ee"))
	draw_arc(at, radius, 0.0, TAU, 50, tint.darkened(0.34), 1.9, true)
	if remaining > 0.0:
		draw_circle(at, radius - 4, Color("#221824cc"))
		draw_arc(at, radius, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - clampf(remaining / float(cooldown_spans.get(id, spec.cooldown)), 0.0, 1.0)), 36, tint, 3.5, true)
		centered("%.1f" % remaining, at + Vector2(0, -2), 15, IVORY)
	else:
		var icon_id := Media.icon_key(spec.element)
		var icon_color: Color = tint if mana >= float(spec.mana) else tint.darkened(0.55)
		if gem_icons.has(id):
			draw_texture_rect(gem_icons[id],Rect2(at + Vector2(-14,-23),Vector2(28,28)),false,icon_color)
		elif combat_icons.has(icon_id):
			draw_combat_icon(icon_id, Rect2(at + Vector2(-14, -23), Vector2(28, 28)), icon_color)
		else:
			draw_icon(index, at + Vector2(0, -10), icon_color)
	centered(spec.label, at + Vector2(0, 17), 13 if index == 0 else 12, IVORY)
	if mouse_mode:
		centered(["左鍵","Q","E","R"][index], at + Vector2(0, radius + 15), 11, MUTE)

func draw_icon(index: int, point: Vector2, tint: Color) -> void:
	match index:
		0:
			draw_line(point + Vector2(-11, 10), point + Vector2(11, -11), tint, 4.5, true)
			draw_line(point + Vector2(-9, 1), point + Vector2(0, 10), tint, 3, true)
		1:
			draw_colored_polygon(PackedVector2Array([point + Vector2(-14, 11), point + Vector2(-8, -3), point + Vector2(7, -14), point + Vector2(14, -6), point + Vector2(10, 7), point + Vector2(2, 10)]), tint)
		2:
			for i in 3:
				var dir := Vector2.from_angle(PI * (0.12 + i / 3.0)) * 13
				draw_line(point - dir, point + dir, tint, 2.5, true)
		3:
			draw_colored_polygon(PackedVector2Array([point + Vector2(1, -14), point + Vector2(-9, 1), point + Vector2(-1, 0), point + Vector2(-5, 13), point + Vector2(11, -5), point + Vector2(3, -3)]), tint)

func draw_lab() -> void:
	panel(Rect2(830, 75, 294, 306), PANEL, GOLD)
	write("同場敵群", Vector2(846, 108), 16, IVORY, title_face)
	for i in BENCH_BUTTONS.size():
		var count: int = [25, 50, 100][i]
		button(BENCH_BUTTONS[i], str(count), stress == count)
	button(RUN_BUTTON, "返回冒險", stress == 0 and training_view.is_empty())
	button(TEST_BUTTON, "戰鬥測試場", not training_view.is_empty())
	write("%d FPS    ·    投射物 %d    ·    Draw %d" % [fps, bullets, draws], Vector2(844, 255), 13, IVORY)
	write("CPU %.1f ms    ·    GPU 無計時" % cpu, Vector2(844, 276), 12, MUTE)
	for i in DIFF_BUTTONS.size():
		button(DIFF_BUTTONS[i],EnemyRules.NAMES[i],difficulty_choice==i)
	button(MIX_BUTTON,"混合菁英：開" if mixed_choice else "混合菁英：關",mixed_choice)

func draw_enemy_lab() -> void:
	panel(ENEMY_PANEL,PANEL,GOLD)
	write("怪物實戰測試",Vector2(844,125),17,IVORY,title_face)
	button(ENEMY_KIND_PREV,"<",false)
	button(ENEMY_KIND_NEXT,">",false)
	var kind: String = training_view.get("enemy_kind","cinderling")
	centered(Catalog.ENEMIES[kind].label,Vector2(977,163),16,IVORY)
	var selection: Array = training_view.get("enemy_selected",[])
	var tier: int = training_view.get("enemy_difficulty",0)
	for i in 2:
		var rect: Rect2 = ENEMY_AFFIX if i == 0 else ENEMY_AFFIX_TWO
		var index: int = training_view.get("enemy_affix" if i==0 else "enemy_affix_two",-1)
		var id: String = EnemyRules.AFFIXES.keys()[index] if index>=0 else ""
		var label: String = "無詞綴" if id.is_empty() else EnemyRules.AFFIXES[id].label
		var enabled := not id.is_empty() and id in selection and (i==0 or tier==2 and index!=int(training_view.get("enemy_affix",-1)))
		if i==1 and tier<2:
			label = "第二詞綴：絕境限定"
		elif not id.is_empty() and not enabled:
			label += "（不相容）"
		button(rect,label,enabled)
		if not id.is_empty():
			draw_texture_rect(affix_icons[id],Rect2(rect.position+Vector2(7,7),Vector2(21,21)),false,EnemyRules.AFFIXES[id].color)
	button(ENEMY_DIFF,"難度 · "+EnemyRules.NAMES[tier],false)
	centered("安全測試 · 不掉獎勵",Vector2(977,322),13,MUTE)
	button(ENEMY_SPAWN,"生成怪物／重新測試",training_view.get("enemy_live",false))

func ailment_button(index: int) -> Rect2:
	return Rect2(39 + index * 54, 230, 50, 35)

func draw_combat_icon(id: StringName, rect: Rect2, tint: Color) -> void:
	var icon: Texture2D = combat_icons.get(id)
	if icon != null:
		draw_texture_rect(icon, rect, false, tint)

func draw_training() -> void:
	panel(TRAIN_PANEL, PANEL, GOLD)
	write("戰鬥測試場", Vector2(40, 132), 19, IVORY, title_face)
	write("DPS %.1f" % training_view.dps, Vector2(260, 132), 17, GOLD)
	for control in TRAIN_CONTROLS:
		var label: String = control[3]
		if control[1] == &"target":
			label = training_view.target
		elif control[1] == &"rank":
			label = training_view.rank
		button(control[0], label, false)
	centered("%s  %s" % [training_view.attribute, str(snappedf(training_view.value, 0.01))], Vector2(200, 172), 16, IVORY)
	for i in Ailments.IDS.size():
		var id: StringName = Ailments.IDS[i]
		var area := ailment_button(i)
		panel(area, PANEL, GOLD if training_view.ailments.has(id) else EDGE)
		draw_combat_icon(id, Rect2(area.position + Vector2(15, 3), Vector2(20, 20)), Ailments.RULES[id].color)
		centered(Training.AILMENT_NAMES[i], area.position + Vector2(25, 32), 10, IVORY)
	if training_view.has("hits"):
		button(GROUP_BUTTON,"單靶" if training_view.get("group",false) else "靶群",false)
		panel(Rect2(390,112,288,68),PANEL,EDGE)
		centered("命中 %d · 觸發 %d · 耗魔 %.1f" % [training_view.hits,training_view.triggers,training_view.mana],Vector2(534,135),15,IVORY)
		var last: String = training_view.get("last_skill","")
		var parts: PackedStringArray = []
		for id in training_view.get("last_supports",[]):
			if Gems.SUPPORT.has(id):
				parts.append(Gems.SUPPORT[id].name)
		var last_label: String = Catalog.SKILLS.get(last,{}).get("label","尚未命中" if last.is_empty() else "異常測試")
		centered(last_label + (" · " + "／".join(parts) if not parts.is_empty() else ""),Vector2(534,159),14,GOLD)
	button(VISUAL_PREV,"<",false)
	button(VISUAL_NEXT,">",false)
	var preview_id: String = training_view.get("visual_id","soul_ember")
	button(VISUAL_CAST,"%d/30  %s · 施放" % [int(training_view.get("visual_index",0))+1,Catalog.SKILLS[preview_id].label],false)
	write("累積傷害 %.0f" % training_view.total, Vector2(40, 338), 15, IVORY)
	for i in Stats.TYPES.size():
		var kind: StringName = Stats.TYPES[i]
		var at := Vector2(41 + i * 40, 351)
		var tint: Color = [Color("#efcead"), Color("#f8865c"), Color("#96d8e7"), Color("#edc975"), Color("#b0db73")][i]
		draw_combat_icon(Media.icon_key(kind), Rect2(at, Vector2(19, 19)), tint)
		write(str(roundi(training_view.types.get(kind, 0.0))), at + Vector2(20, 15), 10, IVORY)

func draw_elite_labels() -> void:
	var placed: Array[Rect2] = []
	for item in elite_labels:
		var font_size := 17
		var width: float = typeface.get_string_size(item.name,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x+25.0*item.affixes.size()+12.0
		var area := Rect2(item.point-Vector2(width*0.5,28.0),Vector2(width,25))
		if not Rect2(25,95,1100,400).encloses(area) or placed.any(func(other: Rect2) -> bool: return other.grow(2).intersects(area)):
			continue
		placed.append(area)
		panel(area,Color("#251c21ef"),GOLD)
		for i in item.affixes.size():
			var id: String = item.affixes[i]
			draw_texture_rect(affix_icons[id],Rect2(area.position+Vector2(5+i*25,3),Vector2(19,19)),false,EnemyRules.AFFIXES[id].color)
		write(item.name,area.position+Vector2(6+25*item.affixes.size(),19),font_size,IVORY)

func draw_floor_labels() -> void:
	var placed: Array[Rect2] = []
	for item in floor_labels:
		if placed.size() >= 5:
			break
		var where: Vector2 = item.point
		var size := typeface.get_string_size(item.name,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x + 45.0
		var rect := Rect2(where - Vector2(size * 0.5,27), Vector2(size,27))
		if placed.any(func(other: Rect2) -> bool: return other.grow(3.0).intersects(rect)):
			continue
		placed.append(rect)
		panel(rect,Color("#19141df0"),item.tint if item.rank >= 2 else EDGE)
		var texture: Texture2D = gear_panel.icons.get(item.icon, gem_icons.get(item.icon))
		if texture != null:
			draw_texture_rect(texture,Rect2(rect.position + Vector2(7,4),Vector2(19,19)),false,item.tint)
		write(item.name,rect.position + Vector2(31,19),15,item.tint)

func draw_result() -> void:
	draw_rect(Rect2(0, 0, 1152, 648), Color("#120e1abb"))
	panel(Rect2(386, 215, 380, 245), Color("#241b28fa"), GOLD)
	if result == "ready":
		centered("餘燼地窖", Vector2(576, 279), 38, IVORY, title_face)
		centered("經典三波 · 或探索程序地下城", Vector2(576, 325), 17, MUTE)
		button(RESTART_BUTTON, "經典模式", false)
		button(EXPLORE_BUTTON,"探索地下城",true)
		if gear_panel.gear != null and not gear_panel.gear.pending.is_empty():
			button(RESULT_LOOT, "整理戰利品 · %d" % gear_panel.gear.pending.size(), false)
		return
	centered("地窖已淨空" if result == "clear" else "你倒在地窖", Vector2(576, 284), 34, IVORY, title_face)
	centered("擊殺 %d    ·    餘燼 %d" % [results_kills, results_embers], Vector2(576, 330), 19, MUTE)
	button(RESTART_BUTTON, "經典模式", false)
	button(EXPLORE_BUTTON,"探索地下城",true)
	button(RESULT_LOOT, "整理戰利品 · %d" % gear_panel.gear.pending.size(), false)

func panel(rect: Rect2, fill: Color, outline: Color) -> void:
	var p := rect.position
	var q := rect.end
	var c := 8.0
	var corners := PackedVector2Array([Vector2(p.x + c, p.y), Vector2(q.x - c, p.y), Vector2(q.x, p.y + c), Vector2(q.x, q.y - c), Vector2(q.x - c, q.y), Vector2(p.x + c, q.y), Vector2(p.x, q.y - c), Vector2(p.x, p.y + c)])
	draw_colored_polygon(corners, fill)
	corners.append(corners[0])
	draw_polyline(corners, outline, 1.3, true)

func button(rect: Rect2, text: String, active: bool) -> void:
	var hovered := mouse_mode and rect.has_point(get_global_mouse_position())
	panel(rect, Color("#513745") if active or hovered else PANEL, GOLD if active or hovered else EDGE)
	centered(text, Vector2(rect.get_center().x, rect.get_center().y + 6.0), 15, IVORY)

func write(value: String, at: Vector2, height: int, tint: Color, font: Font = null) -> void:
	draw_string(font if font != null else typeface, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, height, tint)

func centered(value: String, at: Vector2, height: int, tint: Color, font: Font = null) -> void:
	var face := font if font != null else typeface
	var width := face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	write(value, at - Vector2(width * 0.5, 0), height, tint, face)

func toggle_gems() -> void:
	if gems == null:
		return
	gem_open = not gem_open
	interrupt_input()
	lab_open = false
	gem_detail = ""
	gem_feedback = ""
	gem_previous = {}
	gem_search.release_focus()

func preset_rect(i: int) -> Rect2:
	return Rect2(47+i*130,94,120,43)

func slot_rect(i: int) -> Rect2:
	return Rect2(47+i*242,149,230,56)

func socket_rect(i: int) -> Rect2:
	return Rect2(47+i*181,221,170,52)

func active_rect(i: int) -> Rect2:
	return Rect2(47+(i%4)*181,321+int(i/4.0)*56,170,48)

func support_rect(i: int) -> Rect2:
	return Rect2(47+(i%4)*181,467+int(i/4.0)*48,170,43)

func gem_press(point: Vector2) -> void:
	if gems.trial and GEM_FIXTURE.has_point(point):
		gem_fixture = (gem_fixture+1)%Gems.FIXTURES.size()
		gem_previous = gems.compiled[gems.slots()[gem_slot].active]
		if gems.load_fixture(gem_slot,gem_fixture):
			gem_feedback = "已套用試玩流派 "+str(gem_fixture+1)
			gem_detail = ""
			gems_changed.emit()
		return
	if GEM_BAG.has_point(point):
		toggle_gems()
		toggle_gear()
		gear_panel.change_tab(1)
		return
	if GEM_CLOSE.has_point(point) or GEM_BUTTON.has_point(point):
		toggle_gems()
		return
	for i in 3:
		if preset_rect(i).has_point(point):
			gems.select(i)
			gem_previous = {}
			gem_detail = ""
			gem_feedback = ""
			gems_changed.emit()
			return
		if slot_rect(i).has_point(point):
			gem_slot = i
			gem_previous = {}
			gem_detail = ""
			gem_feedback = ""
			return
	for i in 4:
		if socket_rect(i).has_point(point):
			gem_socket = i
			gem_detail = gems.slots()[gem_slot].supports[i]
			gem_feedback = ""
			return
	var active_ids := filtered_gems(true)
	var support_ids := filtered_gems(false)
	if Rect2(625,94,126,43).has_point(point):
		gem_filter = (gem_filter+1)%4
		active_page = 0
		support_page = 0
		return
	if Rect2(572,280,89,38).has_point(point):
		active_page = posmod(active_page-1,maxi(1,ceili(active_ids.size()/8.0)))
		return
	if Rect2(667,280,89,38).has_point(point):
		active_page = posmod(active_page+1,maxi(1,ceili(active_ids.size()/8.0)))
		return
	if Rect2(572,424,89,38).has_point(point):
		support_page = posmod(support_page-1,maxi(1,ceili(support_ids.size()/12.0)))
		return
	if Rect2(667,424,89,38).has_point(point):
		support_page = posmod(support_page+1,maxi(1,ceili(support_ids.size()/12.0)))
		return
	for i in mini(8,maxi(0,active_ids.size()-active_page*8)):
		if active_rect(i).has_point(point):
			gem_detail = active_ids[active_page*8+i]
			if not gems.owns(gem_detail):
				gem_feedback = "擊倒敵人後可拾取解鎖"
				return
			gem_previous = gems.compiled[gems.slots()[gem_slot].active]
			gem_feedback = "已安裝" if gems.change_active(gem_slot,gem_detail) else "其他技能欄已使用"
			gems_changed.emit()
			return
	for i in mini(12,maxi(0,support_ids.size()-support_page*12)):
		if support_rect(i).has_point(point):
			gem_detail = support_ids[support_page*12+i]
			if not gems.owns(gem_detail):
				gem_feedback = "擊倒敵人後可拾取解鎖"
				return
			gem_previous = gems.compiled[gems.slots()[gem_slot].active]
			gem_feedback = "已安裝" if gems.change_support(gem_slot,gem_socket,gem_detail) else "不可重複安裝"
			gems_changed.emit()
			return
	if GEM_LINK.has_point(point):
		gem_previous = gems.compiled[gems.slots()[gem_slot].active]
		gems.toggle_link(gem_slot,gem_socket)
		gems_changed.emit()
	elif GEM_REMOVE.has_point(point):
		gem_previous = gems.compiled[gems.slots()[gem_slot].active]
		gems.change_support(gem_slot,gem_socket,"")
		gem_detail = ""
		gems_changed.emit()

func gem_tile(rect: Rect2, id: String, label: String, active: bool, tint: Color = IVORY) -> void:
	panel(rect,Color("#4b3340") if active else Color("#261f2a"),GOLD if active else EDGE)
	if gem_icons.has(id):
		draw_texture_rect(gem_icons[id],Rect2(rect.position+Vector2(8,7),Vector2(29,29)),false,tint)
	write(label,rect.position+Vector2(44,29),17,tint)

func draw_gems() -> void:
	draw_rect(Rect2(0,0,1152,648),Color("#100c16ed"))
	panel(Rect2(23,23,1106,602),Color("#201923"),GOLD)
	write("寶石構築台",Vector2(47,74),32,IVORY,title_face)
	write("試玩模式 · 不影響正式收藏" if gems.trial else "點選技能欄、插槽與寶石即可配置",Vector2(320,69),18,MUTE)
	if gems.trial:
		button(GEM_FIXTURE,"試玩流派 %d / 12" % (gem_fixture+1),true)
	button(GEM_BAG,"背包管理",false)
	button(GEM_CLOSE,"返回戰鬥",true)
	for i in 3:
		button(preset_rect(i),"預設 %d" % (i+1),gems.current == i)
		var id: String = gems.slots()[i].active
		gem_tile(slot_rect(i),id,"%s · %s" % [["Q","E","R"][i],Catalog.SKILLS[id].label],i==gem_slot)
	var slot: Dictionary = gems.slots()[gem_slot]
	var build: Dictionary = gems.compiled[slot.active]
	for i in 4:
		var id: String = slot.supports[i]
		var good: bool = id in build.valid and slot.links[i]
		var name: String = Gems.SUPPORT[id].name if Gems.SUPPORT.has(id) else "空插槽"
		gem_tile(socket_rect(i),id,name,i==gem_socket,IVORY if good or id=="" else MUTE)
		var at := socket_rect(i).position
		write("已連線" if good else "未連線" if not slot.links[i] else "不相容" if id!="" else "可安裝",at+Vector2(45,47),12,Color("#92cda4") if good else MUTE)
	write("主動寶石",Vector2(47,310),20,GOLD)
	var active_ids := filtered_gems(true)
	var support_ids := filtered_gems(false)
	active_page = clampi(active_page,0,maxi(0,ceili(active_ids.size()/8.0)-1))
	support_page = clampi(support_page,0,maxi(0,ceili(support_ids.size()/12.0)-1))
	button(Rect2(625,94,126,43),["全部","已解鎖","未解鎖","相容"][gem_filter],gem_filter!=0)
	button(Rect2(572,280,89,38),"‹ %d" % (active_page+1),false)
	button(Rect2(667,280,89,38),"%d ›" % maxi(1,ceili(active_ids.size()/8.0)),false)
	for i in mini(8,maxi(0,active_ids.size()-active_page*8)):
		var id: String = active_ids[active_page*8+i]
		var owned := gems.owns(id)
		gem_tile(active_rect(i),id,Catalog.SKILLS[id].label,slot.active==id,IVORY if owned else MUTE)
		if not owned:
			write("未解鎖",active_rect(i).position + Vector2(113,43),11,MUTE)
	write("輔助寶石",Vector2(47,453),20,GOLD)
	button(Rect2(572,424,89,38),"‹ %d" % (support_page+1),false)
	button(Rect2(667,424,89,38),"%d ›" % maxi(1,ceili(support_ids.size()/12.0)),false)
	for i in mini(12,maxi(0,support_ids.size()-support_page*12)):
		var id: String = support_ids[support_page*12+i]
		var owned := gems.owns(id)
		var allowed: bool = owned and Gems.reason(slot.active,id).is_empty()
		gem_tile(support_rect(i),id,Gems.SUPPORT[id].name,slot.supports[gem_socket]==id,IVORY if allowed else MUTE)
		if not owned:
			write("未解鎖",support_rect(i).position + Vector2(113,39),11,MUTE)
	panel(Rect2(790,94,317,511),Color("#2e2530"),EDGE)
	var base: Dictionary = Catalog.SKILLS[slot.active]
	var spec: Dictionary = build.spec
	var estimate: float = build.estimate
	var before: Dictionary = gem_previous.get("spec",base)
	var before_damage: float = gem_previous.get("estimate",base.power)
	write(base.label,Vector2(813,136),26,IVORY,title_face)
	write(Gems.ACTIVE_INFO[Gems.ACTIVE.find(slot.active)],Vector2(813,163),15,MUTE)
	write("修改前 → 目前配置" if not gem_previous.is_empty() else "基礎 → 目前配置",Vector2(813,194),17,GOLD)
	write("傷害 %.1f → %.1f" % [before_damage,estimate],Vector2(813,221),18,IVORY)
	write("冷卻 %.2f → %.2f 秒" % [before.cooldown,spec.cooldown],Vector2(813,248),18,IVORY)
	write("法力 %.1f → %.1f" % [before.mana,spec.mana],Vector2(813,275),18,IVORY)
	write("單次基礎傷害，不含暴擊與多次命中",Vector2(813,297),13,MUTE)
	write("生效輔助 %d / 4" % build.valid.size(),Vector2(813,326),17,GOLD)
	for i in build.valid.size():
		write(Gems.SUPPORT[build.valid[i]].name,Vector2(813+(i%2)*128,350+int(i/2.0)*23),17,IVORY)
	if Gems.SUPPORT.has(gem_detail):
		var info: Dictionary = Gems.SUPPORT[gem_detail]
		var reason: String = build.rejected.get(gem_detail,Gems.reason(slot.active,gem_detail))
		write(info.name + " · " + ("相容" if reason.is_empty() else reason),Vector2(813,405),17,GOLD)
		var desc: String = info.desc
		write(desc.substr(0,19),Vector2(813,430),15,IVORY)
		write(desc.substr(19),Vector2(813,451),15,IVORY)
	button(GEM_LINK,"斷開連線" if slot.links[gem_socket] else "重新連線",slot.links[gem_socket])
	button(GEM_REMOVE,"移除寶石",false)
	write(gem_feedback,Vector2(813,555),17,IVORY)
	write("試玩配置不會保存" if gems.trial else "配置已保存" if gems.save_ok else "保存失敗",Vector2(813,584),15,MUTE)

func toggle_map() -> void:
	map_open = not map_open
	if map_open:
		seed_field.text = str(map_seed)
	lab_open = false
	interrupt_input()

func theme_rect(i: int) -> Rect2:
	return Rect2(821,145+i*34,208,32)

func commit_map_seed() -> void:
	if seed_field.text.is_valid_int():
		explore_action.emit(&"seed_set",clampi(seed_field.text.to_int(),0,4294967295))
	seed_field.text = str(map_seed)
	seed_field.release_focus()

func map_press(point: Vector2) -> void:
	commit_map_seed()
	if MAP_CLOSE.has_point(point) or MAP_BUTTON.has_point(point):
		map_open = false
		return
	for i in 3:
		if theme_rect(i).has_point(point):
			explore_action.emit(&"theme",i)
			return
	for i in 3:
		if Rect2(821+i*70,249,66,30).has_point(point):
			difficulty_changed.emit(i)
			return
	if MAP_SEED_MINUS.has_point(point):
		explore_action.emit(&"seed",-1)
		seed_field.text = str(map_seed)
	elif MAP_SEED_PLUS.has_point(point):
		explore_action.emit(&"seed",1)
		seed_field.text = str(map_seed)
	elif MAP_START.has_point(point):
		explore_action.emit(&"start",-2)
	elif MAP_FIXED.has_point(point):
		explore_action.emit(&"start",-3)
	elif MAP_PERF.has_point(point):
		explore_action.emit(&"start",-4)
	elif MAP_SETTLE.has_point(point) and map_data.get("guardian",false):
		map_open = false
		explore_action.emit(&"settle",0)

func draw_minimap() -> void:
	panel(MINI_MAP,PANEL,EDGE)
	write("探索 %d%% · 印記 %d/3" % [roundi(100.0*map_data.visited/map_data.rooms.size()),map_data.seals],MINI_MAP.position+Vector2(10,20),13,IVORY)
	draw_layout(Rect2(MINI_MAP.position+Vector2(8,27),MINI_MAP.size-Vector2(16,53)),false)
	centered("點擊完整地圖",MINI_MAP.end-Vector2(98,9),12,MUTE)

func draw_map() -> void:
	draw_rect(Rect2(0,0,1152,648),Color("#100d17d9"))
	panel(Rect2(92,88,968,485),Color("#231c29fc"),GOLD)
	write("地下城探索",Vector2(123,133),30,IVORY,title_face)
	button(MAP_CLOSE,"關閉",false)
	for i in 3:
		button(theme_rect(i),ProcMap.THEMES[i],map_theme==i)
	for i in 3:
		button(Rect2(821+i*70,249,66,30),EnemyRules.NAMES[i],difficulty_choice==i)
	button(MAP_SEED_MINUS,"−",false)
	button(MAP_SEED_PLUS,"+",false)

	button(MAP_START,"新冒險 · 隨機 Seed",true)
	button(MAP_FIXED,"固定 Seed · 無獎勵",false)
	button(MAP_PERF,"大型地圖效能測試",map_mode==-4)
	button(MAP_SETTLE,"完成冒險並結算",map_data.get("guardian",false))
	if map_data.is_empty():
		write("選擇主題與難度，開始新的地下城探索。",Vector2(123,195),20,IVORY)
		write("收集三枚印記，解開最終守衛房。",Vector2(123,239),17,MUTE)
		write("探索支線，尋找寶箱與強化祭壇。",Vector2(123,275),17,MUTE)
		write("固定 Seed 可重現上次地圖，不提供正式獎勵。",Vector2(123,332),17,MUTE)
		write("經典三波及戰鬥測試場仍可從效能測試進入。",Vector2(123,368),17,MUTE)
		return
	write("%s · Seed %d%s" % [ProcMap.THEMES[map_data.theme],map_data.seed," · 練習" if map_mode!=-2 else ""],Vector2(123,164),15,MUTE)
	draw_layout(Rect2(128,182,650,314),true)
	write("探索 %d%% · 剩餘怪物 %d/%d · 未領寶箱 %d" % [roundi(100.0*map_data.visited/map_data.rooms.size()),map_data.remaining,map_data.total,map_data.chests],Vector2(123,523),16,IVORY)
	write("金色：印記    綠色：已完成    紫色：目標    灰色：未探索",Vector2(123,549),13,MUTE)

func draw_layout(rect: Rect2, full: bool) -> void:
	var rooms: Array = map_data.rooms
	var min_cell := Vector2(rooms[0].cell[0],rooms[0].cell[1])
	var max_cell := min_cell
	for room in rooms:
		var c := Vector2(room.cell[0],room.cell[1])
		min_cell = min_cell.min(c)
		max_cell = max_cell.max(c)
	var span := max_cell-min_cell+Vector2.ONE
	var pitch := minf(rect.size.x/span.x,rect.size.y/span.y)
	var base := rect.get_center()-span*pitch*0.5+Vector2.ONE*pitch*0.5-min_cell*pitch
	var points: Array[Vector2] = []
	var known := {}
	for i in rooms.size():
		var room: Dictionary = rooms[i]
		points.append(base+Vector2(room.cell[0],room.cell[1])*pitch)
		if room.visited:
			known[i] = true
	for edge in map_data.links:
		if rooms[edge[0]].visited or rooms[edge[1]].visited:
			known[edge[0]]=true
			known[edge[1]]=true
			draw_line(points[edge[0]],points[edge[1]],Color("#8c7d7e") if rooms[edge[0]].visited and rooms[edge[1]].visited else Color("#49434f"),maxf(2,pitch*0.10),true)
	if map_data.seals==3:
		known[map_data.guardian_room]=true
	for i in rooms.size():
		if not known.has(i):
			continue
		var room: Dictionary = rooms[i]
		var rr := Rect2(points[i]-Vector2.ONE*pitch*0.34,Vector2.ONE*pitch*0.68)
		var tint := Color("#3e3745")
		if room.visited:
			tint = Color("#526e5b") if room.complete else Color("#815f69") if room.type in [4,5,7] else Color("#50576a")
		elif i==map_data.guardian_room and map_data.seals==3:
			tint = Color("#8c608e")
		draw_rect(rr,tint)
		draw_rect(rr,GOLD if room.seal and room.visited and not room.complete else Color("#96838a") if room.visited else Color("#58505d"),false,1.5)
		if full and room.visited:
			var labels := ["起始","戰鬥","敵群","菁英","寶箱","祭壇","伏擊","守衛"]
			centered("出口" if room.type==7 and room.complete else labels[room.type],points[i]+Vector2(0,4),clampi(int(pitch*0.20),11,15),IVORY)
		elif not room.visited:
			centered("守衛" if full and i==map_data.guardian_room and map_data.seals==3 else "?",points[i]+Vector2(0,4),clampi(int(pitch*0.3),10,16),MUTE)
	var player := Vector2(map_data.player[0],map_data.player[1])/(ProcMap.TILE*ProcMap.PITCH)
	draw_circle(base+player*pitch,maxf(3,pitch*0.09),Color("#fff2c2"))
