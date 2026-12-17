extends SceneTree
const Dungeon = preload("res://game/dungeon.tscn")
const Catalog = preload("res://game/catalog.gd")
const Rules = preload("res://game/enemy_rules.gd")
const Actor = preload("res://game/actor.gd")
const Loot = preload("res://game/loot_table.gd")
var game
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL M06: ",label)

func fixture() -> void:
	game.start_run(0)
	game.enemy_ai.reset()
	for e in game.enemies:
		game.actors.remove_child(e)
		e.queue_free()
	game.enemies.clear()
	game.defeated.clear()
	game.living = 0
	game.hero.pos = Vector2.ZERO
	game.hero.stats.set_modifier(&"fixture",{&"health":{"flat":2000.0},&"critical":{"flat":-1.0}})
	game.hero.refill()
	game.combat.hero_immune = false

func foe(kind: String, point: Vector2, affixes: Array = [], tier: int = 0) -> Actor:
	var e: Actor = game.create_enemy(kind,point,affixes,tier)
	e.recovery = 0
	game.arena.refresh_buckets(game.enemies)
	return e

func attack(e: Actor) -> void:
	e.strike_direction = e.pos.direction_to(game.hero.pos)
	e.special_point = game.hero.pos
	game.enemy_attack(e)

func run() -> void:
	game = Dungeon.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	check(Catalog.ENEMY_ORDER.size()==8,"Eight stable enemy IDs")
	check(Rules.AFFIXES.size()==8 and game.hud.affix_icons.size()==8,"Eight loaded affix icons")
	for id in Catalog.ENEMY_ORDER:
		var found = game.enemies.filter(func(e): return e.kind==id)
		check(not found.is_empty(),"First wave includes "+id)
		if not found.is_empty():
			var e: Actor = found[0]
			check(e.imported_anim!=null and not e.move_anim.is_empty() and not e.attack_anim.is_empty() and not e.dead_anim.is_empty(),"Move attack death animation "+id)
			if id not in Catalog.LEGACY_ENEMIES:
				check(not e.hurt_anim.is_empty(),"Hurt animation "+id)
				check(e.stats.read(&"resist_fire")<0 or e.stats.read(&"resist_cold")<0 or e.stats.read(&"resist_lightning")<0,"Explicit elemental weakness "+id)
	var random := RandomNumberGenerator.new()
	random.seed = 90238
	var valid := true
	var seen := {}
	for id in Catalog.ENEMY_ORDER:
		for i in 160:
			var affixes := Rules.roll_affixes(random,id,2)
			var chosen := []
			for affix in affixes:
				valid = valid and Rules.allowed(id,chosen,affix)
				seen[affix]=true
				chosen.append(affix)
			valid = valid and affixes.size()<=2
	check(valid and seen.size()==8,"Weighted selection covers all affixes without duplicates or forbidden pairs")
	check(not Rules.allowed("grave_beast",[],"plague") and not Rules.allowed("bell_mender",[],"renewal") and not Rules.allowed("shield_guard",[],"plated"),"Native ability exclusions")
	check(not Rules.allowed("cinderling",["frost_ring"],"thunder_pulse") and not Rules.allowed("cinderling",["renewal"],"ward"),"Hazard and defense combinations excluded")
	fixture()
	var archer := foe("bone_archer",Vector2(4,0))
	game.enemy_ai.decide(archer)
	check(archer.windup>0.65 and game.enemy_ai.diagnostics.has("archer_warning"),"Archer telegraphs")
	check(game.art.model_cache.has("res://assets/m081/crossbow.glb"),"Archer has actual licensed crossbow")
	attack(archer)
	check(game.combat.projectile_count()==1,"Archer launches physical arrow using bolt pool")
	var before: float = game.hero.health
	game.combat.tick(0.30)
	check(game.hero.health<before and not game.hero.conditions.has(&"poison"),"Arrow physical hit differs from hexdrifter")
	archer.pos = Vector2(1.8,0)
	archer.windup=0
	archer.recovery=1
	game.enemy_ai.decide(archer)
	check(archer.steering.x>0.5,"Archer retreats from melee")
	fixture()
	var guard := foe("shield_guard",Vector2(2,0))
	guard.facing = Vector2.LEFT
	var event: Dictionary = game.combat.make_event(game.hero,"test",&"physical",[&"attack"])
	var front: float = guard.health
	game.combat.damage(guard,45,event,Color.WHITE)
	front -= guard.health
	guard.refill()
	guard.facing = Vector2.RIGHT
	var back: float = guard.health
	game.combat.damage(guard,45,event,Color.WHITE)
	back -= guard.health
	check(front<back*0.55 and front>0,"Shield front blocks without immunity; rear takes extra damage")
	guard.pos=Vector2(5,0)
	var protected := foe("bone_archer",Vector2(6.0,0))
	game.enemy_ai.decide(guard)
	check(guard.steering.x<0,"Guard moves between fragile ally and player")
	fixture()
	var beast := foe("grave_beast",Vector2(2,0))
	check(beast.render_meshes.size()<=6 and beast.imported_anim != null and beast.form.get_child(0).scene_file_path=="res://assets/m081/grave_beast.glb","Poison beast uses downloaded animated model")
	var beast_copy := foe("grave_beast",Vector2(5,3))
	check(beast_copy.render_meshes.size()==beast.render_meshes.size() and beast_copy.render_meshes[0].mesh == beast.render_meshes[0].mesh,"Poison beast reuses shared imported meshes")
	before=game.hero.health
	attack(beast)
	check(game.hero.health<before and game.hero.conditions.has(&"poison"),"Beast bite applies poison")
	check(game.enemy_ai.zones.size()==1 and game.enemy_ai.zones[0].node.visible,"Poison fog uses visible fixed zone")
	game.hero.pos=Vector2(5.0,2.0)
	before=game.hero.health
	game.enemy_ai.tick_zones(0.6)
	check(game.hero.health==before,"Move out of fog to avoid pulse")
	game.hero.pos=Vector2.ZERO
	game.enemy_ai.tick_zones(0.9)
	check(game.hero.health<before,"Fog pulse damages player in area")
	game.enemy_ai.tick_zones(0.9)
	check(game.enemy_ai.zones.is_empty(),"Fog expires after bounded pulses")
	fixture()
	var mender := foe("bell_mender",Vector2(5,0))
	var ally := foe("cinderling",Vector2(4.4,1))
	ally.health=10
	game.enemy_ai.decide(mender)
	check(mender.windup>0.8,"Mender warns before healing")
	var old_health:=ally.health
	game.enemy_ai.attack(mender)
	check(ally.health>old_health and ally.buff_time>0 and ally.stats.read(&"attack_speed")>1.0,"Mender heals and buffs allies")
	game.enemy_ai.step(3.3)
	check(ally.buff_time<=0.0 and not ally.stats.modifiers.has(&"mender"),"Support buffs expire")
	fixture()
	var assassin := foe("rift_assassin",Vector2(5,0))
	game.enemy_ai.decide(assassin)
	check(assassin.windup>=0.8,"Dash is telegraphed")
	game.enemy_ai.release_warning(assassin)
	attack(assassin)
	before=game.hero.health
	for i in 26:
		game.enemy_ai.dash_step(assassin,0.016)
	check(assassin.pos.x<1.0 and game.hero.health<before and assassin.dash_hit,"Assassin traverses and hits along dash")
	check(game.enemy_ai.diagnostics.get("dash_hit",0)==1,"Dash hit resolves once")
	assassin.pos=Vector2(5,0)
	attack(assassin)
	game.hero.pos=Vector2(0,3)
	before=game.hero.health
	for i in 26:
		game.enemy_ai.dash_step(assassin,0.016)
	check(game.hero.health==before,"Lateral dodge avoids committed dash")
	fixture()
	var normal := Rules.spec_for("cinderling",0,[])
	var enhanced := Rules.spec_for("cinderling",2,["frenzy"])
	check(enhanced.health>normal.health and enhanced.stats[&"attack_speed"]>1.0 and enhanced.stats[&"move_speed"]>1.0,"Frenzy speed and attack cadence")
	var plate := foe("cinderling",Vector2(3,0),["plated"])
	check(plate.stats.read(&"armor")>=65,"Plated increases mitigation")
	var ward := foe("cinderling",Vector2(5,0),["ward"],2)
	check(ward.stats.read(&"resist_fire")>0.45 and ward.stats.read(&"resist_fire")<=0.70 and ward.stats.read(&"resist_cold")==0.0,"Ward selects one element and caps resistance")
	var renew := foe("cinderling",Vector2(5,2),["renewal"])
	renew.health=20
	renew.heal_clock=3.4
	game.enemy_ai.step(0.2)
	check(renew.health>20 and renew.health<renew.maximum,"Regeneration periodic and bounded")
	for affix in ["plague","frost_ring","thunder_pulse"]:
		fixture()
		var e := foe("cinderling",Vector2(2,0),[affix],2)
		e.special_cooldown=0
		check(game.enemy_ai.start_affix(e) and e.windup>=1.0,affix+" warning precedes hit")
		before=game.hero.health
		game.enemy_ai.release_warning(e)
		game.enemy_ai.resolve_affix(e)
		if affix=="plague":
			game.enemy_ai.tick_zones(0.6)
			check(game.hero.health<before and game.hero.conditions.has(&"poison"),"Plague actual damaging zone")
		else:
			check(game.hero.health<before and game.hero.conditions.has(&"chill" if affix=="frost_ring" else &"shock"),affix+" damage and status")
	fixture()
	var summoner := foe("cinderling",Vector2(3,0),["reinforce"],2)
	for i in 6:
		game.enemy_ai.summon(summoner)
		game.arena.refresh_buckets(game.enemies)
	check(summoner.summon_count==2 and game.enemy_ai.summon_total==2,"Per-elite summon cap")
	var child: Actor = game.enemies.filter(func(e): return e.summoned)[0]
	var pity: int = game.gear.pity
	var killed: int = game.kills
	var pending: int = game.gear.pending.size()
	game.combat.damage(child,9999,game.combat.make_event(game.hero,"test",&"physical",[&"attack"]),Color.WHITE)
	check(game.gear.pity==pity and game.kills==killed and game.gear.pending.size()==pending,"Summon grants no drops, kill reward or pity")
	for i in 5:
		var extra := foe("cinderling",Vector2(3.0,float(i)-3.0),["reinforce"],2)
		game.enemy_ai.summon(extra)
		game.arena.refresh_buckets(game.enemies)
		game.enemy_ai.summon(extra)
		game.arena.refresh_buckets(game.enemies)
	check(game.enemy_ai.summon_total<=Rules.TOTAL_SUMMON_LIMIT,"Global summon cap")
	fixture()
	var ice := foe("rift_assassin",Vector2(3,0),["frost_ring"],2)
	game.enemy_ai.start_affix(ice)
	game.combat.apply_ailment(ice,&"freeze",1.0,game.combat.make_event(game.hero,"test",&"cold",[]))
	game.enemy_ai.step(0.05)
	check(ice.windup==0 and ice.special_attack.is_empty() and ice.stats.read(&"control_resist")==0.5,"Freeze interrupts elite warning; elite retains M02 control resistance")
	var all_guaranteed:=true
	var early_unique:=false
	var common_rare:=0
	var abyss_rare:=0
	for i in 4000:
		var roll := Loot.roll(random,"shield_guard",1,2,1,0,[],2,["ward","frost_ring"])
		early_unique = early_unique or roll.get("rarity")=="unique"
		abyss_rare += int(roll.get("rarity")=="rare")
		var low := Loot.roll(random,"shield_guard",1,2,1,0,[],0,[])
		common_rare += int(low.get("rarity")=="rare")
		var pity_roll := Loot.roll(random,"grave_beast",0,1,0,16,[],2,["frenzy"])
		all_guaranteed = all_guaranteed and pity_roll.kind=="gear" and pity_roll.rarity=="rare"
	check(all_guaranteed and not early_unique,"17th pity and third-wave-only legendary preserved")
	check(abyss_rare>common_rare,"High difficulty and affixes increase rare loot distribution")
	for tier in 3:
		game.select_difficulty(tier)
		game.start_run(0)
		var valid_tier := true
		for e in game.enemies:
			valid_tier = valid_tier and e.affixes.size()<=Rules.DIFFICULTIES[tier].max
		check(valid_tier and game.difficulty==tier,"Difficulty and affix count "+str(tier))
	game.select_mixed(true)
	for number in [25,50,100]:
		game.start_run(number)
		var types := {}
		for e in game.enemies:
			types[e.kind]=true
		check(game.living==number and types.size()==8 and game.enemies.any(func(e):return e.affixes.size()==2),"Mixed elite stress population "+str(number))
		game.enemy_ai.step(0.016)
		check(game.enemy_ai.warnings.size()==game.enemy_ai.WARNING_LIMIT and game.enemy_ai.zones.size()<=Rules.MAX_ZONES,"Bounded pools "+str(number))
	game.start_run(-1)
	game.training_action(&"enemy_kind",3)
	game.training_action(&"enemy_difficulty",0)
	game.training_action(&"enemy_affix",0)
	game.training_action(&"enemy_spawn",0)
	check(game.test_live and game.training!=null and game.enemies.any(func(e):return e.kind==Catalog.ENEMY_ORDER[game.test_enemy]),"Training UI spawns selected live monster")
	var training_pity: int = game.gear.pity
	for e in game.enemies.duplicate():
		if e.kind != "training_dummy":
			game.combat.damage(e,99999,game.combat.make_event(game.hero,"test",&"physical",[&"attack"]),Color.WHITE)
	check(game.gear.pity==training_pity,"Training monster kill does not change loot pity")
	print("M06 regression: %d checked, %d failed"%[checks,failures])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
