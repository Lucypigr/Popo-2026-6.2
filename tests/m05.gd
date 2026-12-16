extends SceneTree

const Dungeon = preload("res://game/dungeon.tscn")
const Gear = preload("res://game/gear.gd")
const Data = preload("res://game/gear_catalog.gd")
const Gems = preload("res://game/gems.gd")
const Loot = preload("res://game/loot_table.gd")
const Field = preload("res://game/loot_field.gd")
const Profile = preload("res://game/profile_file.gd")
const Directory := "user://m05_regression"
var cases := 0
var failures := 0
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	cases += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func clean() -> void:
	var folder := DirAccess.open(Directory)
	if folder == null:
		return
	for file in folder.get_files():
		folder.remove(file)

func configured(name: String) -> Gear:
	var gear := Gear.new()
	gear.save_path = Directory + "/" + name
	gear.legacy_path = ""
	return gear

func counts(enemy: String, area: int, wave: int, rank: int, iterations: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = 7714
	var outcomes := {}
	for i in iterations:
		var row := Loot.roll(random,enemy,area,wave,rank,0,Gear.START_GEMS)
		outcomes[row.kind] = outcomes.get(row.kind,0) + 1
		if row.kind == "gear":
			outcomes[row.rarity] = outcomes.get(row.rarity,0) + 1
			var slot := str(row.slot)
			outcomes[slot] = outcomes.get(slot,0) + 1
		elif row.kind == "gem" and row.gem not in Gear.START_GEMS:
			outcomes["new"] = outcomes.get("new",0) + 1
	return outcomes

func test_distribution() -> void:
	var weak := counts("cinderling",0,1,0,18000)
	var caster := counts("hexdrifter",1,1,0,18000)
	var early_elite := counts("cryptmaul",0,1,1,18000)
	var late := counts("cryptmaul",2,3,1,18000)
	var low := counts("cinderling",0,3,0,18000)
	var far := counts("cinderling",2,3,0,18000)
	check(weak == counts("cinderling",0,1,0,18000),"Weighted table is deterministic by seed")
	check(caster.gem > 3 * weak.gem and caster.new > caster.gem * 0.85,"Casters favor gems and unowned gems have weighted preference")
	check(late.gear > 2 * weak.gear and late.rare > 6 * weak.rare,"Later and elite enemies yield more rare gear")
	check(early_elite["2"] > early_elite["4"] * 4 and caster["4"] > caster["2"] * 4,"Heavy enemies favor armor while casters favor rings")
	check(weak.embers > weak.gear and early_elite.heal > weak.heal,"Existing embers and healing are weighted by encounter")
	check(far.gear > low.gear,"Region changes loot mix independently of wave")
	check(not early_elite.has("unique") and late.unique > 25 and late.unique < 200,"Legendary is restricted to late wave and rare per kill")
	check(late.rare > early_elite.rare and late.rare > low.rare,"Wave and rank boosts are independently visible")
	var all_rare := true
	for i in 450:
		var roll := Loot.roll(rng,"cinderling",0,1,0,Loot.PITY-1,[])
		all_rare = all_rare and roll.kind == "gear" and roll.rarity == "rare"
	check(all_rare,"Pity guarantees rare by seventeenth eligible kill")
	var plain_count := 0
	var biased_count := 0
	var gear := configured("distribution")
	for i in 1000:
		for affix: Dictionary in gear.generate(rng,3,"rare","iron_hauberk").affixes:
			plain_count += int(affix.tier == 3)
		for affix: Dictionary in gear.generate(rng,3,"rare","iron_hauberk",2).affixes:
			biased_count += int(affix.tier == 3)
	check(biased_count > plain_count * 1.7,"Elite/deep rerolls increase actual top affix tier frequency")
	print("M05 distribution (18k each) | first ", weak, " | caster ", caster, " | final elite ", late)

func make_gear(gear: Gear, rarity: String) -> Dictionary:
	var item := gear.generate(rng,3,rarity)
	return {"kind":"gear", "item":item, "id":item.id}

func make_gem(gear: Gear, key: String) -> Dictionary:
	var offer := {"kind":"gem","gem":key,"id":gear.next_id}
	gear.next_id += 1
	return offer

func test_migration() -> void:
	var gear := configured("equipment_v2.json")
	gear.legacy_path = Directory + "/equipment_v1.json"
	var item := gear.generate(rng,3,"unique")
	item.erase("locked")
	var rare := gear.generate(rng,3,"rare","cinder_sabre")
	var records := gear.items + [item,rare]
	var legacy_data := {"version":1,"items":records,"equipped":{"weapon":rare.id},"next_id":gear.next_id}
	check(Profile.write(gear.legacy_path,legacy_data,false),"Write independent M04 save fixture")
	var builds := Gems.new()
	builds.save_path = Directory + "/gems_v2.json"
	builds.legacy_path = Directory + "/gems_v1.json"
	for i in 3:
		builds.presets[i][0].supports[i] = ["echo","pierce","ice"][i]
	builds.presets[1][0].links[1] = false
	var original := builds.presets.duplicate(true)
	check(Profile.write(builds.legacy_path,{"version":1,"current":1,"presets":original},false),"Write independent M03 save fixture")
	gear.restore()
	builds.restore()
	gear.migrate(builds.restored_legacy)
	builds.available = gear.unlocked
	builds.save()
	check(gear.restored_legacy and builds.restored_legacy and gear.save_ok and builds.save_ok,"Both saves migrate and write v2 profile")
	check(gear.unlocked.size()==20 and builds.presets==original and builds.current==1,"All 20 unlocks and all presets, selections and links preserved")
	check(gear.worn("weapon").affixes == rare.affixes and gear.item_at(item.id).unique==item.unique,"Real affixes and legendary ID preserved")
	check(gear.item_at(item.id).locked and not gear.discard(item.id),"Migrated legendary is auto-locked")
	check(Profile.read(gear.legacy_path).version == 1 and Profile.read(builds.legacy_path).version == 1,"Legacy backups remain intact")
	builds.select(2)
	var broken := FileAccess.open(builds.save_path,FileAccess.WRITE)
	broken.store_string("{corrupt")
	broken.close()
	var resumed := Gems.new()
	resumed.save_path = builds.save_path
	resumed.legacy_path = builds.legacy_path
	resumed.restore()
	check(resumed.current == 1 and resumed.presets == original,"Corrupt gem primary restores previous generation")

func test_transactions() -> void:
	var gear := configured("transactions")
	var builds := Gems.new()
	builds.available = gear.unlocked
	check(gear.unlocked.size()==6 and not builds.change_active(0,"corrosion_spear") and not builds.change_support(0,0,"echo"),"Fresh player has basic gems and cannot configure locked gems")
	var item := gear.items[0]
	gear.toggle_flag(item.id,"favorite")
	check(not gear.discard(item.id),"Favorite protects gear")
	gear.toggle_flag(item.id,"favorite")
	gear.toggle_flag(item.id,"locked")
	check(not gear.discard(item.id),"Manual lock protects gear")
	gear.toggle_flag(item.id,"locked")
	check(gear.discard(item.id) and gear.ember_total==1,"Confirmed recycling awards embers once")
	check(not gear.discard(item.id) and gear.ember_total==1,"Cannot recycle same ID twice")
	while gear.items.size()<Gear.CAPACITY:
		gear.claim(gear.generate(rng,1))
	check(gear.items.size()==48,"Bag capacity is 48")
	var drop := make_gear(gear,"rare")
	check(gear.queue_reward(drop) and gear.redeem(drop.id)=="full","Full bag leaves gear pending")
	check(gear.pending.size()==1 and gear.redeem(drop.id)=="full","Repeated full pickup still leaves exactly one")
	var gem := make_gem(gear,"corrosion_spear")
	check(gear.queue_reward(gem) and gear.redeem(gem.id)=="claimed","Gem unlock requires no equipment slot")
	check(builds.owns("corrosion_spear"),"Collection updates existing build editor")
	check(gear.redeem(gem.id)=="missing" and gear.ember_total==1,"Claimed gem cannot be redeemed twice")
	var duplicate := make_gem(gear,"corrosion_spear")
	check(gear.queue_reward(duplicate) and gear.redeem(duplicate.id)=="duplicate" and gear.ember_total==4,"Repeated gem ID reward becomes three embers")
	var reopened := configured("transactions")
	reopened.restore()
	check(reopened.pending.size()==1 and reopened.find_offer(drop.id).item.affixes==drop.item.affixes,"Reload reconstructs pending item and rolled affixes")
	check(reopened.unlocked.has("corrosion_spear") and reopened.ember_total==4 and reopened.redeem(duplicate.id)=="missing","Reload retains rewards and cannot collect twice")
	check(reopened.discard(reopened.items[0].id) and reopened.redeem(drop.id)=="claimed" and reopened.items.size()==48,"Freeing a space admits pending equipment")
	check(reopened.redeem(drop.id)=="missing","Equipment pickup consumes the same durable reward record")
	reopened.set_filter(2)
	var interrupted := make_gem(reopened,"echo")
	check(reopened.queue_reward(interrupted),"Journal durable gear and gem drops")
	var bad_path := Directory + "/missing_folder/fails"
	reopened.save_path = bad_path
	var balance := reopened.ember_total
	check(reopened.redeem(interrupted.id)=="error" and reopened.find_offer(interrupted.id).gem=="echo","Save failure rolls back pickup and leaves reward")
	check(not reopened.unlocked.has("echo") and balance==reopened.ember_total,"Save failure cannot grant gem or currency by accident")
	var retry := configured("transactions")
	retry.restore()
	check(retry.floor_filter==2 and retry.redeem(interrupted.id)=="claimed","Interrupted claim succeeds once after reload")
	builds.presets[0][0].supports[0] = "wide"
	retry.remember_configured(builds.presets)
	check(retry.unlocked.has("wide"),"A valid preset recovers its gem if gear fell back to an older generation")

func test_dungeon() -> void:
	var game = Dungeon.instantiate()
	root.add_child(game)
	game.gear.save_path = Directory + "/dungeon"
	game.gear_rng.seed = 5
	game.start_run()
	game.gear.pity = Loot.PITY - 1
	game.on_defeat(game.enemies[0],{})
	check(game.pickups.size()==1 and game.gear.pending.size()==1 and game.gear.pity==0,"Real dungeon defeat creates and journals pity reward")
	var offer: Dictionary = game.gear.pending[0]
	game.redeem_pending(offer.id)
	check(not game.gear.find_offer(offer.id).is_empty(),"Pending tab cannot claim an active floor item remotely")
	var restored := configured("dungeon")
	restored.restore()
	check(restored.find_offer(offer.id).item == offer.item,"Uncollected floor item survives abnormal close and reload")
	game.finish("clear")
	check(game.live_rewards.is_empty() and game.gear.pending.size()==1,"Clear exposes the uncollected reward for sorting")
	game.redeem_pending(offer.id)
	check(game.gear.item_at(offer.id)==offer.item and game.gear.pending.is_empty(),"Clear screen claim moves exact item to backpack")
	game.start_run(-1)
	game.training_action(&"group",0)
	game.on_defeat(game.enemies[0],{})
	check(game.pickups.is_empty() and game.gear.pending.is_empty(),"Training never grants loot")
	for count in [25,50,100]:
		game.start_run(count)
		game.on_defeat(game.enemies[0],{})
		check(game.pickups.is_empty() and game.gear.pending.is_empty() and game.field.bodies.size()==20 and game.field.beams.size()==5,"Pressure mode isolated and pools capped: " + str(count))
	var icons := Field.load_icons()
	check(icons.size()==10,"Every gear base uses an imported icon")
	for key: String in icons:
		check(icons[key] is Texture2D,"Equipment icon " + key)
	for audio in ["pickup","rare_drop","unique_drop"]:
		check(load("res://assets/loot/audio/"+audio+".wav") is AudioStream,"Loot cue " + audio)
	game.free()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Directory))
	clean()
	rng.seed = 3112
	test_distribution()
	test_migration()
	test_transactions()
	test_dungeon()
	clean()
	print("M05 regression: %d checked, %d failed" % [cases,failures])
	quit(1 if failures else 0)
