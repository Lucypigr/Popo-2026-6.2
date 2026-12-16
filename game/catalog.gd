extends RefCounted
## Keep IDs in saves and future gem data stable. Damage, geometry and targeting are data.

const SKILLS := {
	"ash_strike": {"label": "普攻", "pc": "左鍵", "kind": &"arc", "element": &"physical", "tags": [&"attack", &"melee", &"area", &"physical"], "power": 23.0, "mana": 0.0, "ailments": [&"bleed"], "cooldown": 0.39, "reach": 2.85, "arc": 100.0, "color": Color("#ffe2a2")},
	"soul_ember": {"label": "火魂彈", "pc": "Q", "kind": &"projectile", "element": &"fire", "tags": [&"spell", &"projectile", &"fire"], "power": 45.0, "mana": 9.0, "ailments": [&"burn"], "cooldown": 0.85, "reach": 15.0, "speed": 19.0, "color": Color("#ff7647")},
	"rime_edge": {"label": "霜刃", "pc": "E", "kind": &"arc", "element": &"cold", "tags": [&"spell", &"area", &"cold"], "power": 43.0, "mana": 16.0, "ailments": [&"chill", &"freeze"], "cooldown": 1.9, "reach": 5.0, "arc": 112.0, "color": Color("#75dce9")},
	"vault_thunder": {"label": "雷鳴", "pc": "R", "kind": &"chain", "element": &"lightning", "tags": [&"spell", &"chain", &"lightning"], "power": 49.0, "mana": 19.0, "ailments": [&"shock"], "cooldown": 2.8, "reach": 10.5, "jumps": 4, "jump_range": 5.25, "decay": 0.77, "color": Color("#c2aeff")},
	"corrosion_spear": {"label":"腐蝕矛","kind":&"projectile","element":&"poison","tags":[&"spell",&"projectile",&"poison"],"power":32.0,"mana":12.0,"ailments":[&"poison"],"cooldown":0.95,"reach":17.0,"speed":24.0,"color":Color("#a3ce65")},
	"earth_rend": {"label":"裂地擊","kind":&"wave","element":&"physical","tags":[&"attack",&"melee",&"area",&"physical"],"power":72.0,"mana":22.0,"ailments":[&"bleed"],"cooldown":2.7,"reach":8.0,"arc":48.0,"color":Color("#e9ae70")},
	"ember_field": {"label":"灰燼領域","kind":&"field","element":&"fire","tags":[&"spell",&"area",&"fire",&"duration"],"power":16.0,"mana":24.0,"ailments":[&"burn"],"cooldown":4.5,"reach":7.0,"radius":3.3,"pulses":6,"interval":0.5,"color":Color("#f18a41")},
	"blade_storm": {"label":"旋刃風暴","kind":&"spin","element":&"physical","tags":[&"attack",&"melee",&"area",&"physical",&"duration"],"power":24.0,"mana":19.0,"ailments":[&"bleed"],"cooldown":3.5,"reach":3.5,"radius":3.5,"pulses":5,"interval":0.24,"color":Color("#e1c5a9")},
	"frost_nova": {"label":"寒霜新星","kind":&"nova","element":&"cold","tags":[&"spell",&"area",&"cold"],"power":59.0,"mana":21.0,"ailments":[&"chill",&"freeze"],"cooldown":3.1,"reach":4.6,"radius":4.6,"color":Color("#96e4ff")},

}

const ENEMIES := {
	"cinderling": {"label":"餘燼骸兵", "behavior": &"chase", "health": 62.0, "stats": {&"resist_fire": 0.12}, "speed": 3.9, "damage": 10.0, "reach": 1.35, "prep": 0.26, "recover": 0.62, "color": Color("#b48256"), "size": 0.88},
	"hexdrifter": {"label":"幽魂術士", "behavior": &"ranged", "health": 47.0, "stats": {&"resist_poison": 0.28}, "speed": 3.1, "damage": 13.0, "reach": 8.4, "prep": 0.55, "recover": 1.18, "color": Color("#8f76b4"), "size": 0.92},
	"cryptmaul": {"label":"地窖重衛", "behavior": &"heavy", "health": 130.0, "rank": &"elite", "stats": {&"armor": 5.0}, "speed": 2.0, "damage": 28.0, "reach": 2.4, "prep": 0.86, "recover": 1.0, "color": Color("#93756c"), "size": 1.32},
	"bone_archer": {"label":"骸骨弓手", "behavior":&"archer", "health":52.0,"stats":{&"resist_cold":0.18,&"resist_fire":-0.18},"speed":3.4,"damage":14.0,"reach":10.2,"prep":0.72,"recover":1.45,"color":Color("#e2c499"),"size":0.95},
	"shield_guard": {"label":"不死盾衛","behavior":&"guard","health":101.0,"stats":{&"armor":14.0,&"resist_lightning":-0.23},"speed":2.45,"damage":19.0,"reach":2.1,"prep":0.62,"recover":1.05,"color":Color("#95a4b5"),"size":1.12},
	"grave_beast": {"label":"墓穴毒獸","behavior":&"beast","health":80.0,"stats":{&"resist_poison":0.42,&"resist_cold":-0.22},"speed":3.65,"damage":14.0,"reach":2.7,"prep":0.70,"recover":1.55,"color":Color("#b0c875"),"size":1.07},
	"bell_mender": {"label":"破鐘術士","behavior":&"support","health":54.0,"stats":{&"resist_lightning":0.24,&"resist_fire":-0.20},"speed":2.8,"damage":10.0,"reach":7.5,"prep":0.85,"recover":2.4,"color":Color("#e5bd70"),"size":0.93},
	"rift_assassin": {"label":"裂影刺客","behavior":&"assassin","health":60.0,"stats":{&"resist_cold":-0.25,&"resist_poison":0.17},"speed":4.15,"damage":22.0,"reach":6.2,"prep":0.85,"recover":1.55,"color":Color("#c5a4f2"),"size":0.90},
}

const SKILL_ORDER := ["ash_strike", "soul_ember", "rime_edge", "vault_thunder"]
const LEGACY_ENEMIES := ["cinderling", "hexdrifter", "cryptmaul"]
const ENEMY_ORDER := LEGACY_ENEMIES + ["bone_archer", "shield_guard", "grave_beast", "bell_mender", "rift_assassin"]
