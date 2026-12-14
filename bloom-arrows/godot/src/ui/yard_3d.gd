class_name Yard3D
extends Node
## Real 3D look for the pieces that have a facing (mailbox, scarecrow, windmill, bench, fence).
## Each piece is assembled from Godot primitives, lit, and rendered once per facing into a small sprite (a SubViewport
## with a transparent background). The sprites are cached, so the yard only ever draws flat textures: forty pieces cost
## the same as forty images. Until a sprite is ready (or where nothing can render, e.g. the headless test runner)
## `texture()` returns null and the caller keeps drawing the old 2D picture.

const YAW_STEP := 15.0
const VIEW_PX := 288              # bake size in pixels
const UNIT := 100.0               # 1 world unit = 100 local picture pixels (the yard art uses ~pixels)
const PITCH := 30.0               # camera looks down at the piece by this much (2.5D feel, but truly 3D)
const SAILS_PHASES := 8

# world-unit height / width of each model, used to frame the camera
const DIMS := {
	"mailbox": Vector2(0.9, 1.25), "scarecrow": Vector2(1.3, 1.95), "windmill": Vector2(1.7, 2.7),
	"bench": Vector2(1.6, 0.95), "fence": Vector2(1.6, 0.95),
}

static var _node: Yard3D
static var cache: Dictionary = {}            # "id|yaw|phase" -> ImageTexture
static var dirty := false                    # a new sprite arrived: redraw
static var enabled := true

var _queue: Array = []
var _busy := false
var _vp: SubViewport
var _key_pending: Dictionary = {}


static func supported() -> bool:
	if not enabled:
		return false
	return DisplayServer.get_name() != "headless" and Engine.get_main_loop() is SceneTree


static func has_model(id: String) -> bool:
	return DIMS.has(id)


static func snap(rot_deg: float) -> int:
	return posmod(int(round(rot_deg / YAW_STEP)), int(360.0 / YAW_STEP))


static func _key(id: String, yaw: int, phase: int) -> String:
	return "%s|%d|%d" % [id, yaw, phase]


## Sprite of `id` turned by `rot_deg`, or null while it is still being rendered / when 3D is unavailable.
static func texture(id: String, rot_deg: float, t: float = 0.0) -> Texture2D:
	if not supported() or not has_model(id):
		return null
	var yaw := snap(rot_deg)
	var phase := int(floor(t * 1.6 * float(SAILS_PHASES) / 4.0)) % SAILS_PHASES if id == "windmill" else 0
	var k := _key(id, yaw, phase)
	if cache.has(k):
		return cache[k]
	_request(id, yaw, phase)
	if id == "windmill":   # keep the sails turning with whatever phase of this facing exists
		for p in SAILS_PHASES:
			var k2 := _key(id, yaw, p)
			if cache.has(k2):
				return cache[k2]
	return null


static func _request(id: String, yaw: int, phase: int) -> void:
	if _node == null or not is_instance_valid(_node):
		_node = Yard3D.new()
		_node.name = "Yard3DBaker"
		((Engine.get_main_loop() as SceneTree).root).add_child.call_deferred(_node)
	_node.enqueue(id, yaw, phase)


func enqueue(id: String, yaw: int, phase: int) -> void:
	var k := _key(id, yaw, phase)
	if _key_pending.has(k):
		return
	_key_pending[k] = true
	_queue.append([id, yaw, phase])


func _process(_dt: float) -> void:
	if _busy or _queue.is_empty() or not is_inside_tree():
		return
	_busy = true
	var job: Array = _queue.pop_front()
	await _bake(str(job[0]), int(job[1]), int(job[2]))
	_key_pending.erase(_key(str(job[0]), int(job[1]), int(job[2])))
	_busy = false


func _ensure_viewport() -> void:
	if _vp != null:
		return
	_vp = SubViewport.new()
	_vp.size = Vector2i(VIEW_PX, VIEW_PX)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var cam := Camera3D.new()
	cam.name = "Cam"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees = Vector3(-PITCH, 0, 0)
	_vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.15
	sun.light_color = Color("FFF3DC")
	_vp.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("B9C7E0")
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)


func _bake(id: String, yaw: int, phase: int) -> void:
	_ensure_viewport()
	var model := Yard3D.build(id, phase)
	model.rotation_degrees.y = -float(yaw) * YAW_STEP
	_vp.add_child(model)
	var cam: Camera3D = _vp.get_node("Cam")
	var side := side_units(id)
	cam.size = side
	# aim at the middle of the piece; the camera sits back along its own view direction
	var target := Vector3(0, DIMS[id].y * 0.5, 0)
	cam.position = target + Vector3(0, sin(deg_to_rad(PITCH)), cos(deg_to_rad(PITCH))) * 6.0
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var img := _vp.get_texture().get_image()
	if img != null and not img.is_empty():
		cache[_key(id, yaw, phase)] = ImageTexture.create_from_image(img)
		dirty = true
	model.queue_free()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


## World size covered by the (square) bake of `id`.
static func side_units(id: String) -> float:
	var d: Vector2 = DIMS[id]
	return maxf(d.x, d.y) * 1.25


## Edge length of the sprite in local picture pixels.
static func side_px(id: String) -> float:
	return side_units(id) * UNIT


## Where the sprite's centre sits in local picture coordinates (origin = base centre of the piece, y grows down).
static func center_px(id: String) -> Vector2:
	var d: Vector2 = DIMS[id]
	# the target is the piece's middle height; the base sits half a height lower, foreshortened by the pitch
	return Vector2(0, -d.y * 0.5 * cos(deg_to_rad(PITCH)) * UNIT)


# --- models ----------------------------------------------------------------------------------------------------------
static func _mat(c: Color, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func _add(parent: Node3D, mesh: Mesh, pos: Vector3, c: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = _mat(c)
	parent.add_child(mi)
	return mi


static func _box(parent: Node3D, size: Vector3, pos: Vector3, c: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _add(parent, m, pos, c, rot)


static func _cyl(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, c: Color, seg: int = 16, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return _add(parent, m, pos, c, rot)


static func _ball(parent: Node3D, r: float, pos: Vector3, c: Color, squash: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 20
	m.rings = 10
	var mi := _add(parent, m, pos, c)
	mi.scale = squash
	return mi


const C_WOOD := Color("B07A44")
const C_WOOD_D := Color("7A5230")
const C_WOOD_L := Color("D2A468")
const C_RED := Color("C9473F")
const C_CREAM := Color("F1E6C8")


static func build(id: String, phase: int = 0) -> Node3D:
	var root := Node3D.new()
	match id:
		"mailbox":
			_mailbox(root)
		"scarecrow":
			_scarecrow(root)
		"windmill":
			_windmill(root, phase)
		"bench":
			_bench(root)
		"fence":
			_fence(root)
	return root


static func _mailbox(r: Node3D) -> void:
	_cyl(r, 0.05, 0.06, 0.8, Vector3(0, 0.4, 0), C_WOOD_D, 10)
	_box(r, Vector3(0.52, 0.36, 0.44), Vector3(0, 0.86, 0), C_RED)
	_cyl(r, 0.22, 0.22, 0.52, Vector3(0, 1.04, 0), C_RED, 18, Vector3(0, 0, 90))
	_box(r, Vector3(0.4, 0.28, 0.02), Vector3(0, 0.86, 0.225), Color("8E2F2B"))
	_ball(r, 0.026, Vector3(0.12, 0.86, 0.245), Color("F0C14B"))
	_cyl(r, 0.012, 0.012, 0.3, Vector3(0.3, 1.0, 0), C_WOOD_D, 6)
	_box(r, Vector3(0.02, 0.1, 0.16), Vector3(0.3, 1.14, 0.08), Color("F2C94C"))
	_cyl(r, 0.25, 0.3, 0.06, Vector3(0, 0.03, 0), Color("6FA04F"), 14)


static func _scarecrow(r: Node3D) -> void:
	_cyl(r, 0.05, 0.06, 1.55, Vector3(0, 0.78, 0), C_WOOD_D, 10)
	_cyl(r, 0.05, 0.05, 1.3, Vector3(0, 1.12, 0), C_WOOD, 10, Vector3(0, 0, 90))
	_box(r, Vector3(0.5, 0.62, 0.3), Vector3(0, 0.98, 0), Color("5B87C9"))
	_box(r, Vector3(0.52, 0.06, 0.32), Vector3(0, 0.69, 0), Color("3E629B"))
	for sx in [-0.6, 0.6]:
		_cyl(r, 0.07, 0.04, 0.2, Vector3(sx, 1.12, 0), Color("E6C35C"), 8, Vector3(0, 0, 90))
	_ball(r, 0.21, Vector3(0, 1.5, 0), Color("F2D29B"))
	for ex in [-0.08, 0.08]:
		_ball(r, 0.028, Vector3(ex, 1.53, 0.19), Color("3A2A1A"))
	_cyl(r, 0.0, 0.035, 0.1, Vector3(0, 1.47, 0.22), Color("E8913A"), 8, Vector3(90, 0, 0))
	_cyl(r, 0.34, 0.34, 0.04, Vector3(0, 1.66, 0), Color("8A5B2E"), 20)
	_cyl(r, 0.19, 0.2, 0.22, Vector3(0, 1.78, 0), Color("A8743F"), 18)
	_cyl(r, 0.2, 0.2, 0.04, Vector3(0, 1.7, 0), Color("C9473F"), 18)


static func _windmill(r: Node3D, phase: int) -> void:
	_cyl(r, 0.34, 0.56, 1.6, Vector3(0, 0.8, 0), C_CREAM, 8, Vector3(0, 22.5, 0))
	_cyl(r, 0.575, 0.6, 0.12, Vector3(0, 0.06, 0), Color("B9B2A4"), 8, Vector3(0, 22.5, 0))   # stone footing
	_cyl(r, 0.0, 0.5, 0.78, Vector3(0, 1.98, 0), C_RED, 8, Vector3(0, 22.5, 0))
	_cyl(r, 0.37, 0.37, 0.05, Vector3(0, 1.6, 0), C_WOOD_D, 8, Vector3(0, 22.5, 0))
	_box(r, Vector3(0.22, 0.4, 0.06), Vector3(0, 0.22, 0.5), C_WOOD_D)
	_box(r, Vector3(0.16, 0.2, 0.05), Vector3(0, 1.1, 0.4), Color("6E9AC8"))
	_cyl(r, 0.06, 0.06, 0.34, Vector3(0, 1.75, 0.3), C_WOOD_D, 10, Vector3(90, 0, 0))
	var hub := Node3D.new()
	hub.position = Vector3(0, 1.75, 0.5)
	hub.rotation_degrees.z = 22.5 + float(phase) * (90.0 / float(SAILS_PHASES))
	r.add_child(hub)
	_ball(hub, 0.09, Vector3.ZERO, C_WOOD_D)
	for k in 4:
		var arm := Node3D.new()
		arm.rotation_degrees.z = float(k) * 90.0
		hub.add_child(arm)
		_box(arm, Vector3(0.06, 0.86, 0.04), Vector3(0, 0.46, 0), C_WOOD_D)
		_box(arm, Vector3(0.26, 0.6, 0.02), Vector3(0.15, 0.55, 0.0), Color("F7EFD8"))


static func _bench(r: Node3D) -> void:
	_box(r, Vector3(1.3, 0.07, 0.42), Vector3(0, 0.44, 0), C_WOOD)
	for i in 3:
		_box(r, Vector3(1.3, 0.012, 0.012), Vector3(0, 0.482, -0.12 + 0.12 * float(i)), C_WOOD_D)
	_box(r, Vector3(1.3, 0.3, 0.05), Vector3(0, 0.78, -0.2), C_WOOD_L, Vector3(-8, 0, 0))
	_box(r, Vector3(1.3, 0.05, 0.05), Vector3(0, 0.96, -0.23), C_WOOD)
	for sx in [-0.58, 0.58]:
		_box(r, Vector3(0.07, 0.44, 0.34), Vector3(sx, 0.22, 0), C_WOOD_D)
		_box(r, Vector3(0.08, 0.06, 0.4), Vector3(sx, 0.62, 0.0), C_WOOD_D)


static func _fence(r: Node3D) -> void:
	for i in 4:
		var x := -0.6 + 0.4 * float(i)
		_box(r, Vector3(0.14, 0.62, 0.07), Vector3(x, 0.31, 0), C_WOOD)
		_cyl(r, 0.0, 0.1, 0.16, Vector3(x, 0.7, 0), C_WOOD_L, 4, Vector3(0, 45, 0))
	for y in [0.2, 0.46]:
		_box(r, Vector3(1.42, 0.09, 0.05), Vector3(0, y, 0.06), C_WOOD_L)
