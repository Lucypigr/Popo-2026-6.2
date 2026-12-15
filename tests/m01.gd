extends SceneTree
## Deterministic checks exercise the actual dungeon and cast paths.

const Dungeon = preload("res://game/dungeon.tscn")
const Actor = preload("res://game/actor.gd")
const Catalog = preload("res://game/catalog.gd")
const Overlay = preload("res://game/overlay.gd")

var game
var cases := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	cases += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)

func run() -> void:
	game = Dungeon.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	check(game.living == 12 and game.hero.alive, "Main scene opens a live first wave")
	check(game.camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "Camera uses orthogonal projection")
	check(game.hero.imported_anim != null and game.hero.move_anim == "Run", "Player model and run animation imported")
	for id in Catalog.ENEMY_ORDER:
		var actor = game.enemies.filter(func(enemy): return enemy.kind == id)[0]
		check(actor.imported_anim != null and actor.attack_anim == "Attack", "Imported attack animation for " + id)
	check(not game.arena.line_clear(Vector2(-9, 7), Vector2(-6, 7)), "Partition blocks attacks")
	check(game.arena.line_clear(Vector2(-9, 0), Vector2(-6, 0)), "Doorway permits attacks")
	check(is_equal_approx(game.arena.move(Vector2(-8.4, 6), Vector2(0.7, 0), 0.44).x, -8.4), "Partition stops movement")
	check(game.arena.move(Vector2(-8.4, 0), Vector2(0.7, 0), 0.44).x > -8.4, "Doorway permits movement")
	game.arena.update_flow(Vector2(6.5, 5.0))
	check(not game.arena.steer(Vector2(-10, 7), Vector2(6.5, 5)).is_zero_approx(), "Flow field routes across partitions")

	setup_targets([Vector2(1.4, 0), Vector2(2.8, 0), Vector2(-1.5, 0), Vector2(1.4, 2.8)])
	check(game.combat.cast("ash_strike", Vector2.RIGHT, true), "Basic attack fires")
	check(game.enemies[0].health == 107 and game.enemies[2].health == 130, "Basic attack affects only forward targets")
	check(not game.combat.cast("ash_strike", Vector2.RIGHT, true), "Basic attack respects cooldown")
	game.combat.tick(0.4)
	check(game.combat.cooldown("ash_strike") == 0.0, "Cooldown reaches zero")
	check(game.combat.cast("rime_edge", Vector2.RIGHT, true), "Frost casts")
	check(game.enemies[1].health == 64 and game.enemies[2].health == 130, "Frost damage and facing")
	check(game.combat.cast("soul_ember", Vector2.RIGHT, true), "Fire casts")
	check(game.combat.projectile_count() == 1, "Fire uses one pooled projectile")
	game.combat.tick(0.13)
	check(game.enemies[0].health == 19 and game.enemies[1].health == 64, "Fire hits the first target only")
	check(game.combat.projectile_count() == 0, "Hit returns projectile to pool")
	check(game.combat.cast("vault_thunder", Vector2.RIGHT, true), "Lightning casts")
	check(game.combat.last_chain_hits == 4 and game.kills == 1, "Lightning hits four distinct targets")
	check(not game.combat.cast("vault_thunder", Vector2.RIGHT, true), "Lightning cannot instantly retrigger")
	check(game.pickups.size() == 1, "Defeat creates a pickup")
	game.hero.health = 100
	game.hero.pos = game.pickups[0].pos
	game.collect_pickups(0.016)
	check(game.pickups.is_empty() and game.hero.health == 131, "Nearby healing drop restores health once")

	setup_targets([Vector2(2.1, 0), Vector2(3.0, 0)])
	game.combat.cast("vault_thunder", Vector2.RIGHT, true)
	check(game.combat.last_chain_hits == 2, "Chain ends when there are no unvisited candidates")
	game.enemies[0].windup = 0.0
	game.enemies[0].strike_direction = Vector2.LEFT
	game.enemy_attack(game.enemies[0])
	check(game.hero.health == game.hero.maximum - 28.0, "Heavy attack applies damage after windup")
	game.combat.enemy_shot(Vector2(3, 0), Vector2.LEFT, 13, "hexdrifter")
	game.combat.tick(0.30)
	check(game.hero.health == game.hero.maximum - 41.0, "Enemy projectile hits the hero")
	game.combat.damage(game.hero, 500, {"skill": "test"}, Color.WHITE)
	check(game.outcome == "dead" and not game.hero.alive, "Death ends the run")
	game.start_run()
	check(game.outcome.is_empty() and game.hero.health == game.hero.maximum and game.kills == 0, "Retry resets run state")
	game.living = 0
	game._physics_process(1.8)
	check(game.wave == 2 and game.living == 18, "Wave two spawns after clearing")
	game.living = 0
	game._physics_process(1.8)
	check(game.wave == 3 and game.living == 24, "Wave three spawns after clearing")
	game.living = 0
	game._physics_process(0.016)
	check(game.outcome == "clear", "Final wave leads to victory")
	for count in [25, 50, 100]:
		game.start_run(count)
		var first = game.enemies[0].pos
		check(game.living == count and game.enemies.size() == count, "Stress mode %d creates actual enemies" % count)
		game.start_run(count)
		check(game.enemies[0].pos == first, "Stress mode %d has a deterministic spawn" % count)
		game.combat.damage(game.hero, 20, {"skill": "bench"}, Color.WHITE)
		check(game.hero.health == game.hero.maximum, "Stress mode %d preserves player life" % count)
	game.start_run(25)
	touch(10, true, Overlay.LEFT + Vector2(43, 0))
	check(game.hud.movement().x > 0.5, "Touch joystick reports movement")
	touch(11, true, Overlay.ATTACK_POINTS[1])
	touch(11, false, Overlay.ATTACK_POINTS[1] + Vector2(0, -44))
	check(game.combat.cooldown("soul_ember") > 0.0 and game.hero.facing.y < -0.9, "Second finger casts a dragged fireball")
	check(game.hud.movement().x > 0.5, "Ability release preserves movement finger")
	touch(10, false, Overlay.LEFT)
	check(game.hud.movement().is_zero_approx(), "Joystick release stops movement")
	print("M01 regression: %d checked, %d failed" % [cases, failures])
	quit(int(failures > 0))

func touch(index: int, pressed: bool, point: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = point
	game.hud.touch(event)

func setup_targets(points: Array[Vector2]) -> void:
	game.start_run()
	for enemy in game.enemies:
		game.actors.remove_child(enemy)
		enemy.queue_free()
	game.enemies.clear()
	game.hero.pos = Vector2.ZERO
	game.living = points.size()
	for point in points:
		var enemy := Actor.new()
		game.actors.add_child(enemy)
		enemy.setup(game.art, "cryptmaul", Catalog.ENEMIES.cryptmaul, point)
		game.enemies.append(enemy)
	game.arena.refresh_buckets(game.enemies)
