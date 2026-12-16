extends RefCounted
## Keep IDs in saves and future gem data stable. Damage, geometry and targeting are data.

const SKILLS := {
	"ash_strike": {"label": "普攻", "pc": "左鍵", "kind": &"arc", "element": &"physical", "tags": [&"attack", &"melee", &"area", &"physical"], "power": 23.0, "mana": 0.0, "ailments": [&"bleed"], "cooldown": 0.39, "reach": 2.85, "arc": 100.0, "color": Color("#ffe2a2")},
	"soul_ember": {"label": "火魂彈", "pc": "Q", "kind": &"projectile", "element": &"fire", "tags": [&"spell", &"projectile", &"fire"], "power": 45.0, "mana": 9.0, "ailments": [&"burn"], "cooldown": 0.85, "reach": 15.0, "speed": 19.0, "color": Color("#ff7647")},
	"rime_edge": {"label": "霜刃", "pc": "E", "kind": &"arc", "element": &"cold", "tags": [&"spell", &"area", &"cold"], "power": 43.0, "mana": 16.0, "ailments": [&"chill", &"freeze"], "cooldown": 1.9, "reach": 5.0, "arc": 112.0, "color": Color("#75dce9")},
	"vault_thunder": {"label": "雷鳴", "pc": "R", "kind": &"chain", "element": &"lightning", "tags": [&"spell", &"chain", &"lightning"], "power": 49.0, "mana": 19.0, "ailments": [&"shock"], "cooldown": 2.8, "reach": 10.5, "jumps": 4, "jump_range": 5.25, "decay": 0.77, "color": Color("#c2aeff")},
}

const ENEMIES := {
	"cinderling": {"behavior": &"chase", "health": 62.0, "stats": {&"resist_fire": 0.12}, "speed": 3.9, "damage": 10.0, "reach": 1.35, "prep": 0.26, "recover": 0.62, "color": Color("#b48256"), "size": 0.88},
	"hexdrifter": {"behavior": &"ranged", "health": 47.0, "stats": {&"resist_poison": 0.28}, "speed": 3.1, "damage": 13.0, "reach": 8.4, "prep": 0.55, "recover": 1.18, "color": Color("#8f76b4"), "size": 0.92},
	"cryptmaul": {"behavior": &"heavy", "health": 130.0, "rank": &"elite", "stats": {&"armor": 5.0}, "speed": 2.0, "damage": 28.0, "reach": 2.4, "prep": 0.86, "recover": 1.0, "color": Color("#93756c"), "size": 1.32},
}

const SKILL_ORDER := ["ash_strike", "soul_ember", "rime_edge", "vault_thunder"]
const ENEMY_ORDER := ["cinderling", "hexdrifter", "cryptmaul"]
