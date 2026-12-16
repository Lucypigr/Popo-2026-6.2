extends RefCounted
## Shared by all hits descending from one cast, including projectiles and deferred triggers.

const MAX_DEPTH := 4
const MAX_TRIGGERS := 12
var remaining := MAX_TRIGGERS
var visited: Dictionary = {}

func reserve(source_id: int, skill: String, target_id: int, depth: int) -> bool:
	if remaining <= 0 or depth > MAX_DEPTH:
		return false
	var key := [source_id, skill, target_id]
	if visited.has(key):
		return false
	visited[key] = true
	remaining -= 1
	return true
