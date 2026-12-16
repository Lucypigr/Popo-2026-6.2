extends SceneTree
## Formula tests are deterministic. Integration uses the exported scenes' normal entry points.

const Dungeon = preload("res://game/dungeon.tscn")
const Stats = preload("res://game/combat_stats.gd")
const Damage = preload("res://game/damage_rules.gd")
const Status = preload("res://game/ailments.gd")
const Context = preload("res://game/combat_context.gd")
const Catalog = preload("res://game/catalog.gd")
const Actor = preload("res://game/actor.gd")
const Media = preload("res://game/battle_media.gd")
const Overlay = preload("res://game/overlay.gd")

var game
var cases := 0
var failures := 0
var events: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	cases += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", label)

func close(actual: float, expected: float, label: String) -> void:
	check(is_equal_approx(actual, expected), "%s: %.5f expected %.5f" % [label, actual, expected])

func fresh(values: Dictionary = {}) -> Stats:
	var stats := Stats.new()
	stats.configure({"stats": values, "health": 100.0})
	return stats

func collect(kind: StringName, event: Dictionary) -> void:
	events.append({"kind":kind, "data":event})

func count(kind: StringName) -> int:
	return events.filter(func(row): return row.kind == kind).size()

func run() -> void:
	test_rules()
	test_statuses()
	test_scene()
	print("M02 regression: %d checked, %d failed" % [cases, failures])
	quit(int(failures != 0))

func test_rules() -> void:
	var stats := fresh({&"attack_damage": 10.0, &"mana": 80.0, &"resist_fire": 2.0, &"block": 2.0})
	stats.set_modifier(&"training", {&"attack_damage":{"flat":10.0, "increased":0.5, "more":2.0}})
	close(stats.read(&"attack_damage"), 60.0, "Stat flat, additive and multiplicative order")
	stats.set_modifier(&"training", {&"attack_damage":{"flat":5.0}})
	close(stats.read(&"attack_damage"), 15.0, "Same contributor replaces rather than multiplies")
	stats.set_modifier(&"training", {})
	close(stats.read(&"attack_damage"), 10.0, "Removing modifier drops cached bonuses")
	close(stats.read(&"mana"), 80.0, "Mana base")
	close(stats.read(&"resist_fire"), 0.75, "Resist upper cap")
	close(stats.read(&"block"), 0.75, "Block upper cap")

	var event := {"element":&"physical", "tags":[&"attack"], "flat":{&"physical":10.0},
		"increased":0.2, "increased_by_type":{&"fire":0.1}, "more":[1.50, 0.8],
		"conversions":[{"from":&"physical","to":&"fire","fraction":0.5}, {"from":&"fire","to":&"poison","fraction":1.0}]}
	var packet := Damage.build({&"physical":100.0,&"fire":10.0}, event, {&"attack_damage":20.0})
	close(packet[&"physical"], 93.60, "Base flat and conversion occur before damage multipliers")
	close(packet[&"fire"], 101.40, "Converted physical is not converted again")
	close(packet[&"poison"], 14.40, "Only original fire converts to poison")
	var cycle := Damage.convert_damage({&"fire":90.0,&"cold":40.0}, [
		{"from":&"fire","to":&"cold","fraction":1.0}, {"from":&"fire","to":&"physical","fraction":0.5},
		{"from":&"cold","to":&"fire","fraction":1.0}])
	close(cycle[&"fire"], 40.0, "Cycle reads only original components")
	close(cycle[&"cold"], 60.0, "Overconversion is normalized")
	close(cycle[&"physical"], 30.0, "Normalization conserves starting damage")
	close(Damage.build({&"cold":15.0}, {"element":&"cold","tags":[&"spell"]}, {&"spell_damage": 5.0})[&"cold"], 20.0, "Spell flat damage")
	check(Damage.build({&"bogus":100.0}, {}, {}).is_empty(), "Unknown damage kind ignored")

	var defender := fresh({&"armor":250.0,&"resist_fire":0.60,&"resist_cold":-0.20,&"block":0.50,&"evasion":0.25})
	var attacker := {&"critical":1.0,&"critical_multiplier":2.0,&"penetration":0.20}
	var negated := Damage.resolve({&"fire":100.0}, attacker, defender, false, Vector3(0.10, 0.0, 0.0))
	check(negated.evaded and not negated.critical and not negated.blocked and negated.amount == 0.0, "Evasion precedes crit and block")
	var mixed := Damage.resolve({&"physical":100.0,&"fire":100.0,&"cold":10.0,&"lightning":5.0,&"poison":5.0}, attacker, defender, false, Vector3(0.90,0.0,0.0))
	check(mixed.critical and mixed.blocked and mixed.damage.size() == 5, "All five types resolve with crit and block")
	close(mixed.damage[&"fire"], 42.0, "Penetration and fire resist before block")
	close(mixed.damage[&"cold"], 8.4, "Cold vulnerability persists through penetration")
	close(mixed.damage[&"physical"], 200.0 * (1.0 - 200.0 / 1200.0) * 0.35, "Armor mitigation is damage-scaled")
	var periodic := Damage.resolve({&"fire":10.0}, attacker, defender, true, Vector3.ZERO, 0.25)
	check(not periodic.critical and not periodic.evaded and not periodic.blocked, "DoT does not roll hit-only defenses")
	close(periodic.amount, 7.5, "DoT resistance and shock vulnerability apply exactly once")
	close(Damage.resolve({&"fire":0.0}, {}, defender, false, Vector3.ONE).amount, 0.0, "No artificial minimum damage")

func test_statuses() -> void:
	var system := Status.new()
	var target := Actor.new()
	target.stats.configure({"health": 100.0})
	var ticks: Array = []
	var ended: Array = []
	var tick := func(_who, id, kind, amount, source): ticks.append([id, kind, amount, source.source_id])
	var expire := func(_who, id): ended.append(id)
	for id: StringName in Status.IDS:
		check(system.apply(target, id, 1.0, {"source_id":11}), "%s applies" % id)
	close(target.move_factor, 0.0, "Freeze stops movement")
	close(target.exposure, 0.50, "Shock is capped")
	for i in 5:
		system.apply(target, &"bleed", 2.0, {"source_id":22})
	for i in 8:
		system.apply(target, &"poison", 2.0, {"source_id":33})
	check(target.conditions[&"bleed"] == 3 and target.conditions[&"poison"] == 5, "Bleed and poison stack caps")
	check(not system.apply(target, &"burn", 0.2, {"source_id":44}), "Weaker burn does not overwrite strong source")
	system.tick(0.4, tick, expire)
	check(system.apply(target, &"burn", 3.0, {"source_id":55}), "Stronger burn overrides and refreshes duration")
	system.tick(0.11, tick, expire)
	check(ticks.any(func(row): return row[0] == &"burn" and row[3] == 55), "Refresh keeps tick cadence and new owner")
	system.tick(1.6, tick, expire)
	close(target.move_factor, 1.0, "Control expiration restores movement")
	check(ended.has(&"freeze") and ended.has(&"chill"), "Control expiration event")
	system.tick(3.0, tick, expire)
	check(target.conditions.is_empty() and system.active.is_empty(), "All expired statuses drop from update set")
	close(target.exposure, 0.0, "Shock expiration removes vulnerability")

	for rank: StringName in [&"normal", &"elite", &"boss"]:
		target.stats.configure({"rank":rank,"immunities":[&"poison"], "stats":{&"status_resist":0.20}})
		check(not system.apply(target, &"poison", 2.0, {"source_id":1}), "%s immunity applies" % rank)
		check(system.apply(target, &"freeze", 1.0, {"source_id":1}), "%s accepts a shortened freeze" % rank)
		var factor: float = {&"normal":1.0,&"elite":0.50,&"boss":0.20}[rank]
		close(system.active[target][&"freeze"][0].remaining, 0.9 * 0.8 * factor, "%s status and control resistance" % rank)
		system.clear(target)
	target.free()

func test_scene() -> void:
	game = Dungeon.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.combat.combat_event.connect(collect)
	game.hud.restart_requested.emit(-1)
	var hero: Actor = game.hero
	var dummy: Actor = game.training.dummy
	check(game.training != null and game.living == 1, "Training UI route creates one dummy")
	check(game.stress_size == 0, "Training does not act as a stress run")
	check(Media.load_icons().size() == 11, "All status and damage textures import")
	for cue in Media.SOUNDS:
		var stream := load("res://assets/combat/audio/%s.ogg" % cue) as AudioStream
		check(stream != null and stream.get_length() > 0.05, "%s cue imports" % cue)
	hero.stats.set_modifier(&"fixture", {&"critical":{"flat":1.0}, &"life_steal":{"flat":0.20}})
	hero.health = 100.0
	var mana := hero.mana
	check(game.combat.cast("soul_ember", Vector2.RIGHT, true), "Fire through the live cast route")
	close(hero.mana, mana - 9.0, "Mana is consumed on valid casts")
	check(count(&"cast") == 1 and count(&"hit") == 0, "Cast event precedes projectile hit")
	game.combat.tick(0.18)
	check(count(&"hit") == 1 and count(&"critical") == 1 and count(&"hurt") == 1, "Projectile emits hit, crit and hurt")
	check(dummy.conditions.has(&"burn") and count(&"ailment") == 1, "Fire applies burn")
	check(hero.health > 100.0 and hero.health < hero.maximum, "Life steal only heals resolved health damage")
	check(game.training.total > 0.0, "Dummy records real damage")
	var counted: int = count(&"critical")
	game.combat.tick(0.55)
	check(count(&"critical") == counted and count(&"hurt") > 1, "Periodic damage emits hurt without new crit")
	var dot: Dictionary = events.filter(func(row): return row.kind == &"hurt")[-1].data
	check(dot.dot and dot.source_id == hero.get_instance_id() and dot.amount < 20.0, "DoT payload records actual tick and source")

	game.combat.set_cast_modifier("rime_edge", &"fixture", {"flat":{&"cold":20.0}, "more":[2.0], "tags":[&"area"]})
	game.combat.set_cast_modifier("rime_edge", &"fixture", {"flat":{&"cold":5.0}})
	check(game.combat.cast("rime_edge", Vector2.RIGHT, true), "Frost connects through shared damage engine")
	check(dummy.conditions.has(&"chill") and dummy.conditions.has(&"freeze"), "Critical Frost inflicts chill and freeze")
	var hit: Dictionary = events.filter(func(row): return row.kind == &"hurt")[-1].data
	close(hit.damage[&"cold"], 72.0, "Registered modifier replaces its prior bonus")
	check(game.combat.cast("vault_thunder", Vector2.RIGHT, true), "Lightning connects through shared damage engine")
	check(dummy.conditions.has(&"shock") and game.combat.last_chain_hits == 1, "Shock and bounded distinct chain hits")

	game.combat.ailments.clear(dummy)
	dummy.stats.set_modifier(&"shield_test", {&"shield":{"flat":30.0}})
	dummy.refill()
	var damage_before := dummy.health
	game.combat.damage(dummy, 20.0, {"element":&"physical"}, Color.WHITE)
	close(dummy.shield, 10.0, "Shield absorbs post-defense damage before life")
	close(dummy.health, damage_before, "Shield hit does not lose life")
	game.combat.damage(dummy, 20.0, {"element":&"physical"}, Color.WHITE)
	check(dummy.health < damage_before and dummy.shield <= 0.0, "Overflow after shield goes to life")

	hero.mana = 0.0
	game.combat.cooldowns.clear()
	check(not game.combat.cast("vault_thunder", Vector2.RIGHT, true), "Insufficient mana does not cast")
	close(game.combat.cooldown("vault_thunder"), 0.0, "Rejected cast does not set cooldown")
	hero.recover_resources(0.5)
	close(hero.mana, 5.0, "Resource restoration uses elapsed time and cached mana regeneration")
	hero.stats.set_modifier(&"tempo_fixture", {&"attack_speed":{"flat":1.0}, &"cast_speed":{"flat":1.0},
		&"life_regen":{"flat":2.0}, &"shield":{"flat":24.0}, &"shield_regen":{"flat":8.0}})
	hero.health = 80.0
	hero.shield = 0.0
	hero.shield_delay = 1.0
	hero.recover_resources(0.5)
	close(hero.health, 81.0, "Passive life restores without combat")
	close(hero.shield, 0.0, "Shield does not recover during its delay")
	hero.recover_resources(0.5)
	hero.recover_resources(0.5)
	close(hero.shield, 4.0, "Shield restores after its delay")
	hero.mana = 100.0
	check(game.combat.cast("soul_ember", Vector2.RIGHT, true), "Spell cast succeeds with cast speed modifier")
	close(game.combat.cooldown("soul_ember"), 0.425, "Cast speed adjusts spell cooldown")
	check(game.combat.cast("ash_strike", Vector2.RIGHT, true), "Attack succeeds with attack speed modifier")
	close(game.combat.cooldown("ash_strike"), 0.195, "Attack speed adjusts attack cooldown")
	hero.stats.set_modifier(&"tempo_fixture", {})
	game.combat.cooldowns.clear()
	game.hud.training_action.emit(&"refill", 0)
	close(hero.mana, hero.stats.read(&"mana"), "Training resource button restores mana")
	game.combat.cast("ash_strike", Vector2.RIGHT, true)
	check(game.combat.cooldown("ash_strike") > 0.0, "Basic cooldown starts")
	game.hud.training_action.emit(&"cooldown", 0)
	close(game.combat.cooldown("ash_strike"), 0.0, "Training cooldown button resets")
	game.hud.training_action.emit(&"adjust", 1)
	close(hero.stats.read(&"attack_damage"), 5.0, "Training attribute control changes only the run")
	game.hud.training_action.emit(&"rank", 0)
	close(dummy.stats.read(&"control_resist"), 0.50, "Elite dummy preset uses engine control resist")
	game.hud.training_action.emit(&"rank", 0)
	close(dummy.stats.read(&"control_resist"), 0.80, "Boss dummy preset uses engine control resist")

	var root_context := Context.new()
	for i in Context.MAX_TRIGGERS:
		check(root_context.reserve(2, "bonus", i, 1), "Cast context permits trigger %d" % i)
	check(not root_context.reserve(2, "bonus", 16, 1), "Exhausted trigger budget refuses requests")
	var standalone := Context.new()
	check(standalone.reserve(2, "bonus", 5, 1) and not standalone.reserve(2, "bonus", 5, 2), "Cast context deduplicates the same source, skill and target")
	check(not standalone.reserve(2, "bonus", 6, Context.MAX_DEPTH + 1), "Cast context limits chain depth")
	var manual: Dictionary = game.combat.make_event(hero, "fixture", &"physical", [&"attack"])
	manual["target_id"] = dummy.get_instance_id()
	check(game.combat.request_trigger(manual, "ash_strike", Vector2.RIGHT), "Deferred trigger can be requested by event source")
	check(not game.combat.request_trigger(manual, "ash_strike", Vector2.RIGHT), "Duplicate deferred request is refused")
	game.combat.tick(0.01)
	check(game.combat.cooldown("ash_strike") > 0.0, "Valid trigger drains through normal cast route")

	game.hud.restart_requested.emit(0)
	check(game.training == null and game.living == 12 and game.hero.stats.read(&"attack_damage") == 0.0, "Leaving training restores ordinary state")
	check(game.combat.ailments.active.is_empty() and game.combat.trigger_queue.is_empty(), "Training effects and queued triggers are discarded")
	var victim: Actor = game.enemies[0]
	victim.health = 2.0
	var cause: Dictionary = game.combat.make_event(game.hero, "poison_fixture", &"poison", [&"dot"])
	var owner: int = game.hero.get_instance_id()
	check(game.combat.apply_ailment(victim, &"poison", 20.0, cause), "Poison can be applied to an actual enemy")
	game.hero.alive = false
	game.combat.tick(0.51)
	var kill: Dictionary = events.filter(func(row): return row.kind == &"kill")[-1].data
	check(not victim.alive and game.kills == 1 and kill.dot and kill.source_id == owner, "DoT kill keeps attribution after its source dies")
