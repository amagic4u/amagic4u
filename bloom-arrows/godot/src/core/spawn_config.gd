class_name SpawnConfig
extends RefCounted
## Refill rules: never spawns obstacles or portals. Weights are per-mille [추정].

var color_count: int = 4
var bomb_permille: int = 0
var rainbow_permille: int = 0
var jump_permille: int = 0
var rotate_permille: int = 0
var color_change_permille: int = 0


func spawn(rng: RandomNumberGenerator) -> Tile:
	assert(color_count > 0, "color_count must be > 0")
	var r := rng.randi_range(0, 999)
	var acc := bomb_permille
	if r < acc:
		return Tile.of(Tile.Type.BOMB)
	acc += rainbow_permille
	if r < acc:
		return Tile.of(Tile.Type.RAINBOW)
	acc += jump_permille
	if r < acc:
		return Tile.of(Tile.Type.JUMP)
	acc += rotate_permille
	if r < acc:
		return Tile.of(Tile.Type.ROTATE)
	acc += color_change_permille
	if r < acc:
		return Tile.of(Tile.Type.COLOR_CHANGE)
	return Tile.arrow(rng.randi_range(0, color_count - 1), rng.randi_range(0, 3))
