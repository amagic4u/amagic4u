class_name Stars
extends RefCounted
## Stage stars, three separate goals: 1 = cleared; 2 = the bonus shape was made (stages without a bonus shape: at least a
## quarter of the moves left); 3 = at least `star_moves` moves left (0 = half of the moves). Timed stages use the same rules.


static func need_for_third(start_moves: int, star_moves: int) -> int:
	return star_moves if star_moves > 0 else ceili(float(start_moves) * 0.5)


static func count(moves_left: int, start_moves: int, star_moves: int, mission_target: int, mission_count: int) -> int:
	var n := 1
	if mission_target > 0:
		if mission_count >= mission_target:
			n += 1
	elif float(moves_left) / float(maxi(1, start_moves)) >= 0.25:
		n += 1
	if moves_left >= need_for_third(start_moves, star_moves):
		n += 1
	return n
