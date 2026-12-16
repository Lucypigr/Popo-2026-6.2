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

static func roll(random: RandomNumberGenerator, enemy: String, area: int, wave: int, difficulty: int, pity: int, owned: Array) -> Dictionary:
	var row: Dictionary = MONSTERS.get(enemy, MONSTERS.cinderling)
	var weights: Array = row.weights.duplicate()
	for i in weights.size():
		weights[i] = weights[i] + WAVE[wave - 1][i] + AREA[area][i]
	weights[0] += difficulty * 3
	var reward := str(KIND[index(random, weights)])
	var guaranteed := pity >= PITY - 1
	if guaranteed:
		reward = "gear"
	if reward == "gear":
		var rarity_weights := [72 - 12 * (wave - 1) - 9 * difficulty, 25 + 4 * (wave - 1), 3 + 8 * (wave - 1) + 9 * difficulty, 0]
		if wave == 3:
			rarity_weights[3] = 1 + difficulty
		var rarity: String = RARITY[index(random, rarity_weights)]
		if guaranteed and rarity in ["normal", "magic"]:
			rarity = "rare"
		return {"kind":"gear", "rarity":rarity, "slot":index(random, row.slots),
			"level":mini(3, wave + (1 if difficulty > 0 and wave > 1 else 0)), "tier_bias":difficulty + (1 if area == 2 else 0)}
	if reward == "gem":
		var ids := Gems.ACTIVE + Gems.SUPPORT.keys()
		var gem_weights := []
		for id: String in ids:
			gem_weights.append(1 if id in owned else 7 if enemy == "hexdrifter" and id in Gems.SUPPORT else 5)
		return {"kind":"gem", "gem":ids[index(random, gem_weights)]}
	return {"kind":reward}
