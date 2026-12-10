class_name Tile
extends RefCounted
## One board cell. Plain data; all rules live in PathRules.

enum Type { ARROW, BOMB, RAINBOW, ROTATE, JUMP, COLOR_CHANGE, PORTAL, EMPTY, RAKE }   # RAKE is appended after EMPTY so saved/level values never shift
enum Dir { UP, RIGHT, DOWN, LEFT }
enum Obstacle { NONE, ICE, THORN }

var type: int = Type.EMPTY
var color_id: int = 0
var dir: int = Dir.UP
var obstacle: int = Obstacle.NONE
var durability: int = 0
var portal_pair: int = 0


static func arrow(p_color: int, p_dir: int = Dir.UP) -> Tile:
	var t := Tile.new()
	t.type = Type.ARROW
	t.color_id = p_color
	t.dir = p_dir
	return t


static func of(p_type: int) -> Tile:
	var t := Tile.new()
	t.type = p_type
	return t


static func portal(p_pair: int) -> Tile:
	var t := Tile.new()
	t.type = Type.PORTAL
	t.portal_pair = p_pair
	return t


func clone() -> Tile:
	var t := Tile.new()
	t.type = type
	t.color_id = color_id
	t.dir = dir
	t.obstacle = obstacle
	t.durability = durability
	t.portal_pair = portal_pair
	return t
