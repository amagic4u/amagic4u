class_name EffectResult
extends RefCounted

var removed: Dictionary = {}  # Vector2i -> true (set)
var ice_cracked: Array[Vector2i] = []
var rotate_targets: Array[Vector2i] = []
var color_change_targets: Array[Vector2i] = []
var truncated: bool = false
