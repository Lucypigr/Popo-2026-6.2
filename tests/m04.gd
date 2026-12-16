extends SceneTree

const Dungeon = preload("res://game/dungeon.tscn")
const Gear = preload("res://game/gear.gd")
const Data = preload("res://game/gear_catalog.gd")
const TestSave := "user://m04_test_equipment.json"

var cases := 0
var failures := 0
var random := RandomNumberGenerator.new()
var game

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, description: String) -> void:
	cases += 1
	if not value:
		failures += 1
		printerr("FAIL: ", description)

func cleanup() -> void:
	for suffix in ["", ".bak", ".new"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TestSave + suffix))

func check_generator(gear: Gear) -> void:
	random.seed = 885
	var mirror_rng := RandomNumberGenerator.new()
	mirror_rng.seed = 885
	var mirror := Gear.new()
	check(gear.generate(random,3) == mirror.generate(mirror_rng,3), "Seeded item generation is repeatable")
	var seen := {}
	var tiers := {}
	var valid := true
	for base: String in Data.BASES:
		for rarity: String in ["normal","magic","rare"]:
			for level in [1,2,3]:
				for i in 30:
					var item := gear.generate(random,level,rarity,base)
					valid = valid and Gear.valid(item)
					for row: Dictionary in item.affixes:
						seen[row.id] = true
						tiers[row.tier] = true
			check(valid, base + " " + rarity + " affixes all valid and count exact")
	check(seen.size()==Data.AFFIXES.size() and tiers.size()==3, "All 22 affixes and three tiers can roll")
	var legends := {}
	for i in 200:
		var item := gear.generate(random,3,"unique")
		legends[item.unique] = true
		valid = valid and Gear.valid(item) and item.affixes.is_empty()
	check(valid and legends.size()==3, "Each fixed legendary can roll and uses correct base")
	var known := {}
	for level in [1,2]:
		for i in 120:
			known[Gear.draw_rarity(random,level)] = true
	check(known.size()==3 and not known.has("unique"),"Lower tiers never roll legendary")
	var rare := gear.generate(random,3,"rare","iron_hauberk")
	var bad := rare.duplicate(true)
	bad.affixes[1] = bad.affixes[0].duplicate()
	check(not Gear.valid(bad),"Reject duplicate group")
	bad = rare.duplicate(true)
	bad.affixes[0].id = "keen"
	check(not Gear.valid(bad),"Reject affix restricted to different slot")
	bad = rare.duplicate(true)
	bad.affixes[0].value = 1e6
	check(not Gear.valid(bad),"Reject out-of-band numeric roll")
	bad = rare.duplicate(true)
	bad.affixes[0].tier = 2.5
	check(not Gear.valid(bad),"Reject fractional tier")
	bad = rare.duplicate(true)
	bad.affixes.pop_back()
	check(not Gear.valid(bad),"Reject wrong number of affixes")

func check_collection(gear: Gear) -> void:
	check(gear.items.size()==4 and gear.changes.is_empty(),"M03 player starts with no equipment equipped")
	check(gear.wear(1) and gear.worn("weapon").id==1 and gear.changes[&"attack_damage"].flat==7.0,"Equip saber")
	check(not gear.discard(1),"Cannot discard worn gear")
	check(gear.wear(2) and gear.worn("weapon").id==2 and not gear.changes.has(&"attack_damage"),"Replacement clears former weapon bonus")
	check(gear.wear(3) and gear.worn("offhand").id==3 and gear.changes.has(&"spell_damage"),"Wear independent offhand")
	check(gear.wear(2) and gear.worn("weapon").is_empty(),"Unequip returns item to collection")
	check(not gear.wear(7000),"Reject unowned equipment")
	check(gear.wear(2) and gear.save_ok and FileAccess.file_exists(TestSave),"Save current loadout")
	var copy := Gear.new()
	copy.save_path = TestSave
	copy.restore()
	check(copy.equipped == gear.equipped and copy.items == gear.items and copy.next_id == gear.next_id,"Preserve ID, all item rolls and equipped IDs across reload")
	check(copy.changes == gear.changes,"Reload rebuilds compiled modifiers")
	var mismatched := {"version":1,"items":copy.items,"equipped":{"ring":1},"next_id":copy.next_id}
	check(not copy.restore_data(mismatched) and copy.equipped == gear.equipped,"Reject wrong equipped slot and retain current state")
	var write := FileAccess.open(TestSave,FileAccess.WRITE)
	write.store_string("{ malformed")
	write.close()
	copy.restore()
	check(copy.worn("offhand").id == 3 and copy.worn("weapon").is_empty(),"Recover previously valid generation after corruption")
	var added := gear.generate(random,3,"rare")
	check(gear.claim(added) and not gear.claim(added),"Pickup commits once for same generated ID")
	check(gear.discard(added.id) and gear.item_at(added.id).is_empty(),"Discard unworn item")
	while gear.items.size() < Gear.CAPACITY:
		gear.claim(gear.generate(random,1))
	check(not gear.claim(gear.generate(random,3)) and gear.items.size()==Gear.CAPACITY,"Full collection rejects pickup without overriding another item")

func cast_damage(id: String, item: int) -> Vector2:
	game.gear.starter_items()
	if item > 0:
		game.gear.wear(item)
	game.start_run(-1)
	game.hero.stats.set_modifier(&"test_crit",{&"critical":{"flat":-1.0}})
	game.arena.refresh_buckets(game.enemies)
	game.combat.cast(id,Vector2.RIGHT,true)
	var duration: float = game.combat.cooldowns[id]
	for i in 25:
		game.combat.tick(1.0/60.0)
	return Vector2(game.training.display(game.combat.clock,game.hero).total,duration)

func defeat_test(index: int) -> void:
	var target = game.enemies[index]
	var event: Dictionary = game.combat.make_event(game.hero,"test",&"physical",[&"attack"])
	game.combat.damage(target,100_000_000.0,event,Color.WHITE)

func check_game() -> void:
	game = Dungeon.instantiate()
	root.add_child(game)
	game.gear.save_path = TestSave
	game.gear.starter_items()
	var attack: Vector2 = cast_damage("ash_strike",0)
	var with_saber: Vector2 = cast_damage("ash_strike",1)
	check(attack.x>0.0 and with_saber.x > attack.x and with_saber.y < attack.y,"Weapon attack flat damage and tempo reach actual combat")
	var spell: Vector2 = cast_damage("soul_ember",0)
	var with_staff: Vector2 = cast_damage("soul_ember",2)
	check(spell.x > 0 and with_staff.x > spell.x and game.hero.stats.read(&"mana")==111,"Wand updates real spell impact and mana")
	check(game.gear.preview(1,game.hero.stats).any(func(row: Array) -> bool: return row[0]==&"spell_damage" and row[1]==-8.0),"Replacement preview includes loss of old item")
	game.hero.health = 70
	game.hero.mana = 23
	game.wear_gear(1)
	check(game.hero.health==70 and game.hero.mana==23,"Swapping weapon never replenishes resources")
	game.wear_gear(3)
	check(game.hero.stats.read(&"armor")==14.0 and game.hero.stats.read(&"block")==0.08,"Offhand defense reaches live combat cache")
	var chest: Dictionary = game.gear.generate(random,1,"normal","iron_hauberk")
	game.gear.claim(chest)
	game.wear_gear(chest.id)
	check(game.hero.maximum==182 and game.hero.health==70,"New life cap applies without healing")
	game.hero.health = 178
	game.wear_gear(chest.id)
	check(game.hero.maximum==160 and game.hero.health==160,"Unequip correctly clamps resources to new cap")
	game.wear_gear(4)
	check(is_equal_approx(game.hero.stats.read(&"move_speed"),1.08),"Boots connect to movement multiplier")
	var clock: float = game.combat.clock
	game.hud.toggle_gear()
	game._physics_process(1.0/60.0)
	check(game.hud.modal_open() and game.combat.clock==clock and not game.hud.auto_attack_held(),"Equipment cabinet pauses gameplay and held combat input")
	game.hud.toggle_gear()
	game.training_action(&"group",0)
	for i in 3:
		defeat_test(i)
	check(game.pickups.is_empty(),"Training creates no persistent gear drops")
	game.start_run(25)
	for i in 3:
		defeat_test(i)
	check(game.pickups.is_empty(),"Stress benchmark creates no persistent gear drops")
	game.start_run()
	game.gear.pity = 16
	defeat_test(0)
	var drops: Array = game.pickups.filter(func(entry: Dictionary) -> bool: return entry.kind == "gear")
	check(game.kills==1 and drops.size()==1,"Real combat defeat creates one gear pickup when pity is reached")
	var pickup_id: int = drops[0].reward.id
	check(game.gear.item_at(pickup_id).is_empty(),"Floor gear needs pickup")
	game.hero.pos = drops[0].pos
	game.collect_pickups(1.0/60.0)
	check(not game.gear.item_at(pickup_id).is_empty(),"Proximity claims generated item exactly once")
	check(game.pickups.filter(func(entry: Dictionary) -> bool: return entry.kind == "gear").is_empty(),"Successful collection removes floor object")
	game.start_run()
	check(not game.gear.item_at(pickup_id).is_empty() and game.gear.worn("weapon").id==1,"New run preserves earned gear and equipped item")
	game.wave = 3
	game.gear.pity = 16
	defeat_test(0)
	drops = game.pickups.filter(func(entry: Dictionary) -> bool: return entry.kind == "gear")
	check(drops.size()==1 and drops[0].reward.item.rarity in ["rare","unique"] and drops[0].reward.item.level==3,"Late-wave pity reward is at least rare with tier III cap")
	game.free()

func run() -> void:
	cleanup()
	var gear := Gear.new()
	gear.save_path = TestSave
	check_generator(gear)
	check_collection(gear)
	cleanup()
	check_game()
	cleanup()
	print("M04 regression: %d checked, %d failed" % [cases,failures])
	quit(0 if failures==0 else 1)
