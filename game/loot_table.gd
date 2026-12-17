extends RefCounted
## Distribution is independent of combat and spawn randomness. One primary reward per kill.

const Gems = preload("res://game/gems.gd")
const PITY := 17
const KIND := ["gear", "gem", "embers", "heal", ""]
const RARITY := ["normal", "magic", "rare", "unique"]
const MONSTERS := {
	"cinderling": {"weights":[13,6,56,8,17], "slots":[6,1,2,6,2]},
	"hexdrifter": {"weights":[9,20,45,6,20], "slots":[3,5,1,1,8]},
	"cryptmaul": {"weights":[28,7,45,13,7], "slots":[3,5,8,3,1]},
	"bone_archer":{"weights":[20,11,48,6,15],"slots":[10,2,1,5,3]},
	"shield_guard":{"weights":[28,5,42,12,13],"slots":[2,7,12,1,2]},
	"grave_beast":{"weights":[12,15,47,12,14],"slots":[4,5,2,7,3]},
	"bell_mender":{"weights":[12,24,42,10,12],"slots":[2,4,1,2,12]},
	"rift_assassin":{"weights":[23,12,43,7,15],"slots":[9,1,1,12,2]},
}
const AFFIX_BIAS := {
	"frenzy":[2,0,1,0,0],"plated":[2,0,0,0,0],"ward":[0,2,0,0,0],"renewal":[1,0,0,2,0],
	"plague":[0,2,0,1,0],"frost_ring":[0,3,0,0,0],"thunder_pulse":[0,2,0,0,0],"reinforce":[1,0,3,0,0],
}
const WAVE := [[0,0,0,0,0], [2,2,0,0,-4], [4,3,0,0,-7]]
const AREA := [[0,0,0,1,0], [0,3,0,0,0], [3,0,0,0,0]]

static func index(random: RandomNumberGenerator, weights: Array) -> int:
	var total := 0
	for weight: int in weights:
		total += weight
	var pick := random.randi_range(1, total)
	for i in weights.size():
		pick -= int(weights[i])
		if pick <= 0:
			return i
	return weights.size() - 1

static func roll(random: RandomNumberGenerator, enemy: String, area: int, wave: int, difficulty: int, pity: int, owned: Array, tier: int = 0, affixes: Array = []) -> Dictionary:
	var row: Dictionary = MONSTERS.get(enemy, MONSTERS.cinderling)
	var weights: Array = row.weights.duplicate()
	for i in weights.size():
		weights[i] = weights[i] + WAVE[wave - 1][i] + AREA[area][i]
	tier = clampi(tier,0,2)
	var affix_bonus := mini(affixes.size(),2)
	weights[0] += difficulty * 3 + tier * 3 + affix_bonus * 2
	weights[1] += tier + (6 if enemy in ["hexdrifter","bell_mender"] and owned.size() < 20 else 1)
	for id in affixes.slice(0,2):
		if AFFIX_BIAS.has(id):
			for i in weights.size():
				weights[i] += AFFIX_BIAS[id][i]
	var reward := str(KIND[index(random, weights)])
	var guaranteed := pity >= PITY - 1
	if guaranteed:
		reward = "gear"
	if reward == "gear":
		var quality_bonus := tier * 4 + affix_bonus * 3
		var rarity_weights := [maxi(5,72 - 12 * (wave - 1) - 9 * difficulty - quality_bonus), 25 + 4 * (wave - 1), 3 + 8 * (wave - 1) + 9 * difficulty + quality_bonus, 0]
		if wave == 3:
			rarity_weights[3] = 1 + difficulty + tier
		var rarity: String = RARITY[index(random, rarity_weights)]
		if guaranteed and rarity in ["normal", "magic"]:
			rarity = "rare"
		return {"kind":"gear", "rarity":rarity, "slot":index(random, row.slots),
			"level":mini(3, wave + (1 if difficulty > 0 and wave > 1 else 0)), "tier_bias":difficulty + tier + (1 if area == 2 else 0)}
	if reward == "gem":
		var ids := Gems.ACTIVE + Gems.SUPPORT.keys()
		var gem_weights := []
		for id: String in ids:
			var compatible := false
			if id in Gems.SUPPORT:
				for active in owned:
					if active in Gems.ACTIVE and Gems.reason(active,id).is_empty():
						compatible = true
						break
			gem_weights.append(1 if id in owned else 11 if id in Gems.ACTIVE and owned.size() < 20 else 9 if compatible else 7 if enemy in ["hexdrifter","bell_mender"] and id in Gems.SUPPORT else 5)
		return {"kind":"gem", "gem":ids[index(random, gem_weights)]}
	return {"kind":reward}
