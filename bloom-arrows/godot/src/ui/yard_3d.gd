class_name Yard3D
extends Node
## Real 3D look for every decoration of the yard (all but the flat flowers).
## Each piece is assembled from Godot primitives, lit, and rendered once per facing into a small sprite (a SubViewport
## with a transparent background). The sprites are cached, so the yard only ever draws flat textures: forty pieces cost
## the same as forty images. Until a sprite is ready (or where nothing can render, e.g. the headless test runner)
## `texture()` returns null and the caller keeps drawing the old 2D picture.

const YAW_STEP := 15.0
const CACHE_MAX := 320            # sprites kept; the oldest are dropped beyond this
const UNIT := 100.0               # 1 world unit = 100 local picture pixels (the yard art uses ~pixels)
const PITCH := 30.0               # camera looks down at the piece by this much (2.5D feel, but truly 3D)
const SAILS_PHASES := 4

# world-unit height / width of each model, used to frame the camera
const DIMS := {
	"mailbox": Vector2(0.9, 1.25), "scarecrow": Vector2(1.3, 1.95), "windmill": Vector2(1.7, 2.7),
	"bench": Vector2(1.6, 0.95), "fence": Vector2(1.6, 0.95),
	"snowman": Vector2(0.9, 1.6), "xmas_tree": Vector2(1.4, 2.3),
	"tree": Vector2(1.9, 2.5), "maple": Vector2(1.9, 2.5), "bush": Vector2(1.2, 0.84),
	"lantern": Vector2(0.64, 1.4), "campfire": Vector2(1.0, 1.1), "string_lights": Vector2(1.7, 0.9),
	"fountain": Vector2(1.7, 1.7), "pond": Vector2(2.0, 1.0), "stones": Vector2(0.96, 0.4),
	"butterfly_house": Vector2(0.8, 1.55), "butterfly_lamp": Vector2(0.8, 1.5), "flower_arch": Vector2(1.7, 1.75),
	"moon_rabbit": Vector2(0.95, 1.15), "primrose_bed": Vector2(1.3, 0.8), "moon_swing": Vector2(1.7, 1.7),
	"sprout_cart": Vector2(1.45, 0.95), "sunflower_pot": Vector2(1.1, 1.6), "glass_house": Vector2(1.7, 1.85),
	"pinwheels": Vector2(1.15, 1.5), "rainbow_bridge": Vector2(2.0, 1.5), "carousel": Vector2(1.9, 2.35),
}

## Flowers share one frame; level 1 is small, level 10 big (see flower_h / flower_r).
const FLOWER_DIMS := Vector2(1.15, 1.5)   # tall frame: the bloom tips towards the camera and its far petals rise

static var _node: Yard3D
static var cache: Dictionary = {}            # "id|yaw|phase" -> ImageTexture
static var dirty := false                    # a new sprite arrived: redraw
static var _pre: Dictionary = {}
static var _shown: Dictionary = {}           # id -> the sprite last drawn for it (kept on screen while the new facing bakes)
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
	return DIMS.has(id)   # flowers have a model too (_flower) but the yard paints them instead


## World width / height of the model (the shared flower frame for flowers).
static func dims(id: String) -> Vector2:
	return FLOWER_DIMS if Yard.is_flower(id) else DIMS[id]


static func snap(rot_deg: float) -> int:
	return posmod(int(round(rot_deg / YAW_STEP)), int(360.0 / YAW_STEP))


static func _key(id: String, yaw: int, phase: int) -> String:
	return "%s|%d|%d" % [id, yaw, phase]


# --- shipped atlases (assets/art/y3d_<id>.png, made by tools/bake_yard_3d.gd) ------------------------------------------
const ATLAS_COLS := 6            # 8 for the windmill (its sheet would otherwise be taller than 4096 px, too much for old GPUs)
const FRAMES_PER_PHASE := 24     # 360 / YAW_STEP
static var _warming: Array[String] = []   # asked for in the background, not picked up yet
static var _atlas_frames: Dictionary = {}   # "id|yaw|phase" -> AtlasTexture


## Edge of one atlas frame in pixels (about one texel per local picture pixel, capped).
static func frame_px(id: String) -> int:
	return mini(320, int(round(side_px(id) / 8.0)) * 8)


static func atlas_cols(id: String) -> int:
	return 8 if id == "windmill" else ATLAS_COLS


static func phases_of(id: String) -> int:
	return SAILS_PHASES if id == "windmill" else 1


## Atlas size in pixels for `id`.
static func atlas_size(id: String) -> Vector2i:
	var rows := int(ceil(float(FRAMES_PER_PHASE * phases_of(id)) / float(atlas_cols(id))))
	return Vector2i(atlas_cols(id) * frame_px(id), rows * frame_px(id))


## Starts loading the atlases of these pieces in the background (the yard screen calls this when it opens, so the
## first turn of a piece never waits for a file).
static func warm(ids: Array) -> void:
	for id in ids:
		var path := ArtLib.DIR + "y3d_" + str(id) + ".png"
		if has_model(str(id)) and not ArtLib.disabled and ResourceLoader.exists(path):
			if not _warming.has(path):
				_warming.append(path)
				ResourceLoader.load_threaded_request(path)


## The yard is closed: its big pictures (up to 40 MB) leave the memory; they come back from the disk when a piece is shown again.
static func release() -> void:
	_atlas_frames.clear()
	for path in _warming:   # a background load holds its picture until somebody takes it
		ResourceLoader.load_threaded_get(path)
	_warming.clear()
	for n in ArtLib._cache.keys():
		if str(n).begins_with("y3d_"):
			ArtLib._cache.erase(n)


static func has_atlas(id: String) -> bool:
	return has_model(id) and ArtLib.has("y3d_" + id)


## The ready-made sprite for one facing, or null when no atlas ships for this piece.
static func atlas_frame(id: String, yaw: int, phase: int) -> Texture2D:
	var sheet := ArtLib.tex("y3d_" + id)
	if sheet == null or not has_model(id):
		return null
	var k := _key(id, yaw, phase)
	if _atlas_frames.has(k) and (_atlas_frames[k] as AtlasTexture).atlas == sheet:
		return _atlas_frames[k]
	var i := phase * FRAMES_PER_PHASE + yaw
	var fp := frame_px(id)
	var at := AtlasTexture.new()
	at.atlas = sheet
	at.region = Rect2(float(i % atlas_cols(id)) * fp, float(i / atlas_cols(id)) * fp, fp, fp)
	_atlas_frames[k] = at
	return at


## Sprite of `id` turned by `rot_deg`, or null while it is still being rendered / when 3D is unavailable.
static func texture(id: String, rot_deg: float, t: float = 0.0) -> Texture2D:
	if not has_model(id):
		return null
	var yaw := snap(rot_deg)
	var phase := int(floor(t * 1.6)) % SAILS_PHASES if id == "windmill" else 0
	var baked := atlas_frame(id, yaw, phase)
	if baked != null:
		return baked
	if not supported():
		return null
	var k := _key(id, yaw, phase)
	if cache.has(k):
		_shown[id] = cache[k]
		if not _pre.has(k):   # first time this facing is on screen: bake the neighbours while the game is idle
			_pre[k] = true
			var n0 := int(360.0 / YAW_STEP)
			for d0 in [1, -1, 2, -2]:
				if not cache.has(_key(id, posmod(yaw + d0, n0), phase)):
					_request(id, posmod(yaw + d0, n0), phase, false)
		return cache[k]
	# the facing the player asked for is baked first, its neighbours right after, so turning step by step is instant
	_request(id, yaw, phase, true)
	var n := int(360.0 / YAW_STEP)
	for d in [1, -1, 2, -2]:
		if not cache.has(_key(id, posmod(yaw + d, n), phase)):
			_request(id, posmod(yaw + d, n), phase, false)
	if id == "windmill":   # keep the sails turning with whatever phase of this facing exists
		for p in SAILS_PHASES:
			var k2 := _key(id, yaw, p)
			if cache.has(k2):
				return cache[k2]
	# nothing for this facing yet: keep the previous sprite instead of flashing the flat picture
	return _shown.get(id, null)


static func _request(id: String, yaw: int, phase: int, urgent: bool = false) -> void:
	if _node == null or not is_instance_valid(_node):
		_node = Yard3D.new()
		_node.name = "Yard3DBaker"
		((Engine.get_main_loop() as SceneTree).root).add_child.call_deferred(_node)
	_node.enqueue(id, yaw, phase, urgent)


func enqueue(id: String, yaw: int, phase: int, urgent: bool = false) -> void:
	var k := _key(id, yaw, phase)
	if _key_pending.has(k):
		if urgent:   # already waiting further back: move it to the front
			for i in _queue.size():
				if _key(str(_queue[i][0]), int(_queue[i][1]), int(_queue[i][2])) == k:
					_queue.push_front(_queue.pop_at(i))
					break
		return
	_key_pending[k] = true
	if urgent:
		_queue.push_front([id, yaw, phase])
	else:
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
	var img := await render_image(id, yaw, phase, bake_px(id))
	if img != null and not img.is_empty():
		cache[_key(id, yaw, phase)] = ImageTexture.create_from_image(img)
		dirty = true
		if cache.size() > CACHE_MAX:
			for k in cache.keys().slice(0, 60):
				cache.erase(k)


## Renders `id` turned by `yaw` steps into a square image of `px` pixels (needs a real renderer). Used by the runtime
## fallback baker and by tools/bake_yard_3d.gd, which fills the shipped atlases.
func render_image(id: String, yaw: int, phase: int, px: int) -> Image:
	_ensure_viewport()
	_vp.size = Vector2i(px, px)
	var model := Yard3D.build(id, phase)
	model.rotation_degrees.y = -float(yaw) * YAW_STEP
	_vp.add_child(model)
	var cam: Camera3D = _vp.get_node("Cam")
	var side := side_units(id)
	cam.size = side
	# aim at the middle of the piece; the camera sits back along its own view direction
	var target := Vector3(0, dims(id).y * 0.5, 0)
	cam.position = target + Vector3(0, sin(deg_to_rad(PITCH)), cos(deg_to_rad(PITCH))) * 6.0
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var img := _vp.get_texture().get_image()
	model.queue_free()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return img


## World size covered by the (square) bake of `id`.
static func side_units(id: String) -> float:
	var d: Vector2 = dims(id)
	return maxf(d.x, d.y) * 1.25


## Pixels of the (square) bake: about 1.5 texels per local pixel so the sprite stays sharp on a phone.
static func bake_px(id: String) -> int:
	return clampi(int(ceil(side_px(id) * 1.5 / 32.0)) * 32, 192, 480)


## Where a point of the model (world units, origin = base centre) lands in the sprite's local picture pixels when the
## piece is turned `rot_deg`: the same projection the baker's camera uses, so overlays stay exactly on the piece.
static func local_point(rot_deg: float, p: Vector3) -> Vector2:
	var q := Basis(Vector3.UP, deg_to_rad(-float(snap(rot_deg)) * YAW_STEP)) * p
	var up := q.y * cos(deg_to_rad(PITCH)) - q.z * sin(deg_to_rad(PITCH))
	return Vector2(q.x, -up) * UNIT


## Edge length of the sprite in local picture pixels.
static func side_px(id: String) -> float:
	return side_units(id) * UNIT


## Where the sprite's centre sits in local picture coordinates (origin = base centre of the piece, y grows down).
static func center_px(id: String) -> Vector2:
	var d: Vector2 = dims(id)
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


## Makes a mesh glow (lamp windows, bulbs): the emission follows its colour.
static func _emit(mi: MeshInstance3D, energy: float = 1.4) -> MeshInstance3D:
	var m := mi.material_override as StandardMaterial3D
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = energy
	return mi


## Glossy / metallic look (ornaments, water).
static func _shiny(mi: MeshInstance3D, rough: float, metal: float) -> MeshInstance3D:
	var m := mi.material_override as StandardMaterial3D
	m.roughness = rough
	m.metallic = metal
	return mi


## A ring lying flat (axis up). `mid` = radius of the ring's centre line, `tube` = radius of its cross section.
static func _ring(parent: Node3D, mid: float, tube: float, pos: Vector3, c: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = mid - tube
	m.outer_radius = mid + tube
	m.rings = 32
	m.ring_segments = 8
	return _add(parent, m, pos, c, rot)


## Point on the front (+z) of a ball at world (x, y): where eyes, buttons and flowers sit on its surface.
static func _front(center: Vector3, r: float, x: float, y: float) -> Vector3:
	var d2 := r * r - (x - center.x) * (x - center.x) - (y - center.y) * (y - center.y)
	return Vector3(x, y, center.z + sqrt(maxf(d2, 0.0)))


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
		"snowman":
			_snowman(root)
		"xmas_tree":
			_xmas_tree(root)
		"tree":
			_tree(root, Color("356B2B"), Color("5E9B45"))
		"maple":
			_tree(root, Color("B5381C"), Color("E8782A"))
		"bush":
			_bush(root)
		"lantern":
			_lantern(root)
		"campfire":
			_campfire(root)
		"string_lights":
			_string_lights(root)
		"fountain":
			_fountain(root)
		"pond":
			_pond(root)
		"stones":
			_stones(root)
		"butterfly_house":
			_butterfly_house(root)
		"butterfly_lamp":
			_butterfly_lamp(root)
		"flower_arch":
			_flower_arch(root)
		"moon_rabbit":
			_moon_rabbit(root)
		"primrose_bed":
			_primrose_bed(root)
		"moon_swing":
			_moon_swing(root)
		"sprout_cart":
			_sprout_cart(root)
		"sunflower_pot":
			_sunflower_pot(root)
		"glass_house":
			_glass_house(root)
		"pinwheels":
			_pinwheels(root)
		"rainbow_bridge":
			_rainbow_bridge(root)
		"carousel":
			_carousel(root)
		_:
			if Yard.is_flower(id):
				_flower(root, Yard.level_of(id))
	return root


## Bulbs of a lit piece: [[position, colour], ...]. The model and the 2D twinkle overlay both read this list.
static func bulbs(id: String) -> Array:
	var out: Array = []
	var cols := [Color("E5483B"), Color("FFD35A"), Color("56B4E9"), Color("7BD88F"), Color("F4A6B7")]
	if id == "xmas_tree":
		var counts := [6, 5, 4, 3]
		for i in XMAS_TIERS.size():
			var tr: Array = XMAS_TIERS[i]
			var rr: float = float(tr[0]) * (1.0 - 0.55) + 0.02
			for k in int(counts[i]):
				var a := TAU * (float(k) + 0.5 * float(i % 2)) / float(counts[i]) + float(i) * 0.7
				out.append([Vector3(sin(a) * rr, float(tr[2]) + 0.55 * float(tr[1]), cos(a) * rr), cols[(i + k) % 4]])
	elif id == "string_lights":
		for i in range(1, 8):
			var x := -0.72 + 0.18 * float(i)
			out.append([Vector3(x, _string_h(x) - 0.06, 0.0), cols[i % 5]])
	return out


static func _string_h(x: float) -> float:
	return 0.68 - 0.24 * (1.0 - pow(x / 0.72, 2.0))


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


# --- seasonal / garden pieces ------------------------------------------------------------------------------------------
static func _gift(r: Node3D, size: Vector3, pos: Vector3, c: Color, rib: Color, yaw: float) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = yaw
	r.add_child(g)
	_box(g, size, Vector3(0, size.y * 0.5, 0), c)
	_box(g, Vector3(size.x + 0.012, size.y + 0.012, 0.035), Vector3(0, size.y * 0.5, 0), rib)
	_box(g, Vector3(0.035, size.y + 0.012, size.z + 0.012), Vector3(0, size.y * 0.5, 0), rib)
	_ball(g, 0.035, Vector3(0, size.y + 0.02, 0), rib, Vector3(1.3, 0.8, 1.0))


static func _snowman(r: Node3D) -> void:
	var snow := Color("F6FAFF")
	var red := Color("C93A2B")
	var dark := Color("2B2B2B")
	var low := Vector3(0, 0.30, 0)
	var mid := Vector3(0, 0.84, 0)
	var head := Vector3(0, 1.25, 0)
	_ball(r, 0.32, low, snow)
	_ball(r, 0.24, mid, snow)
	_ball(r, 0.19, head, snow)
	_ring(r, 0.19, 0.055, Vector3(0, 1.045, 0), red)                                       # scarf
	_box(r, Vector3(0.095, 0.28, 0.035), Vector3(0.11, 0.91, 0.21), red, Vector3(0, 0, 7))   # scarf tail
	_box(r, Vector3(0.095, 0.03, 0.04), Vector3(0.115, 0.775, 0.215), Color("E5584A"), Vector3(0, 0, 7))
	for by in [0.95, 0.82, 0.69]:                                                          # coal buttons
		_ball(r, 0.025, _front(mid, 0.24, 0.0, by) + Vector3(0, 0, 0.004), dark)
	for ex in [-0.07, 0.07]:                                                               # eyes and cheeks
		_ball(r, 0.024, _front(head, 0.19, ex, 1.31) + Vector3(0, 0, 0.004), dark)
		_ball(r, 0.032, _front(head, 0.19, ex * 1.5, 1.2), Color("F7A6B2"), Vector3(1.0, 0.7, 0.5))
	for k in 5:                                                                            # coal smile
		var mx := -0.08 + 0.04 * float(k)
		_ball(r, 0.014, _front(head, 0.19, mx, 1.17 + 0.012 * pow(mx / 0.08, 2.0)), dark)
	_cyl(r, 0.0, 0.032, 0.22, Vector3(0, 1.235, 0.28), Color("F08A24"), 10, Vector3(90, 0, 0))   # carrot nose
	_cyl(r, 0.215, 0.215, 0.03, Vector3(0, 1.405, 0), Color("1E1E1E"), 20)                  # hat
	_cyl(r, 0.125, 0.13, 0.21, Vector3(0, 1.505, 0), dark, 20)
	_cyl(r, 0.132, 0.132, 0.05, Vector3(0, 1.44, 0), red, 20)
	for sx in [-1.0, 1.0]:                                                                 # stick arms
		var base := Vector3(0.22 * sx, 0.9, 0)
		var dir := Vector3(0.82 * sx, 0.57, 0)
		_cyl(r, 0.012, 0.016, 0.56, base + dir * 0.28, Color("5A3A1E"), 6, Vector3(0, 0, -55.0 * sx))
		_cyl(r, 0.008, 0.011, 0.15, base + dir * 0.4 + Vector3(0.02 * sx, 0.06, 0.0), Color("5A3A1E"), 6, Vector3(0, 0, -15.0 * sx))


const XMAS_TIERS := [   # surface radius at the foot, height, base height
	[0.62, 0.72, 0.18], [0.50, 0.62, 0.62], [0.38, 0.56, 1.0], [0.26, 0.5, 1.34],
]


static func _xmas_tree(r: Node3D) -> void:
	var green := [Color("2F7A3E"), Color("3F9150")]
	var gold := Color("E6B93A")
	_cyl(r, 0.07, 0.1, 0.24, Vector3(0, 0.12, 0), Color("6B4423"), 10)
	var ornaments := [Color("D8352B"), Color("F2C23A"), Color("4FA3E0"), Color("F08AAA")]
	for i in XMAS_TIERS.size():
		var tr: Array = XMAS_TIERS[i]
		var rad: float = tr[0]
		var h: float = tr[1]
		var base: float = tr[2]
		_cyl(r, 0.0, rad, h, Vector3(0, base + h * 0.5, 0), green[i % 2], 24)
		_ring(r, rad * 0.93, 0.045, Vector3(0, base + 0.03, 0), Color("F4F8FF"))           # snow on the hem
		var gr: float = rad * (1.0 - 0.36) + 0.012
		_ring(r, gr, 0.022, Vector3(0, base + 0.36 * h, 0), gold)                           # garland
		var n := 6 - i
		for k in n:                                                                       # glossy baubles
			var a := TAU * (float(k) + 0.25 * float(i)) / float(n) + float(i) * 1.1
			var rr: float = rad * (1.0 - 0.14) + 0.03
			_shiny(_ball(r, 0.058, Vector3(sin(a) * rr, base + 0.14 * h, cos(a) * rr), ornaments[(i + k) % 4]), 0.22, 0.75)
	for b in bulbs("xmas_tree"):                                                          # warm lights
		_emit(_ball(r, 0.032, b[0], b[1]), 2.0)
	var top := Vector3(0, 1.94, 0)                                                        # gold star
	for k in 5:
		var arm := Node3D.new()
		arm.position = top
		arm.rotation_degrees.z = float(k) * 72.0
		r.add_child(arm)
		_emit(_box(arm, Vector3(0.07, 0.3, 0.05), Vector3(0, 0.13, 0), Color("FFD35A"), Vector3(0, 0, 0)), 0.9)
	_emit(_ball(r, 0.07, top, Color("FFE27A")), 1.6)
	_gift(r, Vector3(0.24, 0.2, 0.24), Vector3(-0.5, 0, 0.36), Color("D8352B"), Color("F2C23A"), 20.0)
	_gift(r, Vector3(0.2, 0.15, 0.2), Vector3(0.5, 0, 0.3), Color("3C78C2"), Color("F4F8FF"), -15.0)
	_gift(r, Vector3(0.15, 0.14, 0.15), Vector3(0.22, 0, 0.56), Color("3E9D5A"), Color("F2C23A"), 35.0)


static func _tree(r: Node3D, dark: Color, light: Color) -> void:
	var bark := Color("7A5230")
	_cyl(r, 0.1, 0.17, 1.2, Vector3(0, 0.6, 0), bark, 12)
	_cyl(r, 0.17, 0.26, 0.16, Vector3(0, 0.08, 0), Color("6A4526"), 12)                    # root flare
	_cyl(r, 0.045, 0.06, 0.5, Vector3(-0.2, 1.22, 0.02), bark, 8, Vector3(0, 0, 40))        # branches
	_cyl(r, 0.045, 0.06, 0.5, Vector3(0.2, 1.24, -0.02), Color("5E4020"), 8, Vector3(0, 0, -40))
	var lumps := [   # x, y, z, radius, light mix
		Vector4(-0.48, 1.36, 0.05, 0.46), Vector4(0.48, 1.38, -0.1, 0.44), Vector4(0.0, 1.28, 0.12, 0.54),
		Vector4(-0.26, 1.78, -0.08, 0.48), Vector4(0.28, 1.74, 0.15, 0.46), Vector4(0.0, 2.06, 0.0, 0.4),
		Vector4(0.12, 1.5, -0.42, 0.4), Vector4(-0.12, 1.62, 0.4, 0.38),
	]
	var mixes := [0.35, 0.6, 0.5, 0.8, 0.45, 0.95, 0.3, 0.7]
	for i in lumps.size():
		var l: Vector4 = lumps[i]
		_ball(r, l.w, Vector3(l.x, l.y, l.z), dark.lerp(light, float(mixes[i])), Vector3(1.0, 0.9, 1.0))


static func _bush(r: Node3D) -> void:
	var lumps := [
		Vector4(-0.32, 0.28, 0.0, 0.3), Vector4(0.32, 0.28, 0.02, 0.3), Vector4(0.0, 0.44, -0.05, 0.36),
		Vector4(-0.12, 0.22, 0.18, 0.3), Vector4(0.14, 0.2, 0.2, 0.28), Vector4(0.0, 0.3, -0.2, 0.3),
	]
	for i in lumps.size():
		var l: Vector4 = lumps[i]
		_ball(r, l.w, Vector3(l.x, l.y, l.z), Color("356B2B").lerp(Color("6FAE4C"), 0.3 + 0.12 * float(i)), Vector3(1.0, 0.88, 1.0))
	var blooms := [[2, 0.2, 0.9], [1, 1.0, 0.7], [0, -0.9, 0.5], [3, 0.4, 0.8], [4, -0.3, 0.6], [2, -1.6, 0.5], [5, 2.6, 0.6]]
	for b in blooms:   # blossoms stuck on the surface of the lumps
		var l: Vector4 = lumps[int(b[0])]
		var az: float = b[1]
		var el: float = b[2]
		var c := Vector3(l.x, l.y, l.z) + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * (l.w * 0.97)
		_ball(r, 0.04, c, Color("F7B6C6"))
		_ball(r, 0.018, c + Vector3(sin(az), 0.0, cos(az)) * 0.03, Color("FFE28A"))


static func _lantern(r: Node3D) -> void:
	var iron := Color("3A2A1A")
	_cyl(r, 0.1, 0.15, 0.1, Vector3(0, 0.05, 0), iron, 12)
	_cyl(r, 0.035, 0.045, 0.7, Vector3(0, 0.45, 0), Color("4A3524"), 10)
	_box(r, Vector3(0.32, 0.04, 0.32), Vector3(0, 0.72, 0), iron)
	_emit(_box(r, Vector3(0.24, 0.34, 0.24), Vector3(0, 0.9, 0), Color("FFD76A")), 1.5)    # lit pane
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(r, Vector3(0.035, 0.38, 0.035), Vector3(0.125 * sx, 0.9, 0.125 * sz), iron)
	_box(r, Vector3(0.32, 0.04, 0.32), Vector3(0, 1.09, 0), iron)
	_cyl(r, 0.0, 0.25, 0.17, Vector3(0, 1.2, 0), iron, 4, Vector3(0, 45, 0))
	_ball(r, 0.035, Vector3(0, 1.3, 0), iron)
	_cyl(r, 0.01, 0.01, 0.3, Vector3(0.17, 0.95, 0), iron, 6, Vector3(0, 0, 90))            # side hook, so a turn shows


## A little house on a post with the tall slots butterflies slip through; live ones circle it (YardArt._overlay).
static func _butterfly_house(r: Node3D) -> void:
	var wall := Color("8FC7E8")
	var trim := Color("FBF3DF")
	_cyl(r, 0.24, 0.3, 0.06, Vector3(0, 0.03, 0), Color("6FA04F"), 16)
	_cyl(r, 0.05, 0.06, 0.62, Vector3(0, 0.34, 0), C_WOOD_D, 12)
	_box(r, Vector3(0.5, 0.05, 0.42), Vector3(0, 0.66, 0), C_WOOD)
	_box(r, Vector3(0.42, 0.52, 0.34), Vector3(0, 0.94, 0), wall)
	for sz in [-1.0, 1.0]:
		for x in [-0.11, 0.0, 0.11]:
			_box(r, Vector3(0.045, 0.24, 0.02), Vector3(x, 0.96, 0.172 * sz), Color("2F4A66"))
		_box(r, Vector3(0.36, 0.03, 0.03), Vector3(0, 0.8, 0.175 * sz), trim)
		_ball(r, 0.05, Vector3(0, 1.16, 0.172 * sz), Color("F07FB0"), Vector3(1, 1, 0.4))
		_ball(r, 0.022, Vector3(0, 1.16, 0.196 * sz), Color("FFD35A"))
	_cyl(r, 0.2, 0.2, 0.33, Vector3(0, 1.17, 0), wall, 3, Vector3(90, 0, 0))   # gable
	for sx in [-1.0, 1.0]:
		_box(r, Vector3(0.44, 0.05, 0.5), Vector3(0.16 * sx, 1.27, 0), Color("8E6BE8"), Vector3(0, 0, -42.0 * sx))
		_box(r, Vector3(0.44, 0.03, 0.52), Vector3(0.145 * sx, 1.25, 0), trim, Vector3(0, 0, -42.0 * sx))
	_cyl(r, 0.035, 0.035, 0.54, Vector3(0, 1.42, 0), Color("6C4FC0"), 10, Vector3(90, 0, 0))
	for k in 6:   # flowers round the foot of the post
		var a := TAU * float(k) / 6.0 + 0.3
		var at := Vector3(cos(a) * 0.21, 0.1, sin(a) * 0.21)
		_ball(r, 0.065, at, Color("5E9B45"), Vector3(1, 0.8, 1))
		_ball(r, 0.045, at + Vector3(0, 0.055, 0), [Color("F07FB0"), Color("FFD35A"), Color("FBF3DF")][k % 3], Vector3(1, 0.7, 1))


## A crook with a hanging butterfly whose wings are lit glass: it glows at night (Yard.LIGHT_AT).
static func _butterfly_lamp(r: Node3D) -> void:
	var iron := Color("4A3524")
	_cyl(r, 0.12, 0.18, 0.08, Vector3(-0.2, 0.04, 0), iron, 16)
	_cyl(r, 0.032, 0.042, 1.18, Vector3(-0.2, 0.64, 0), iron, 12)
	var prev := Vector3(-0.2, 1.2, 0)
	for i in range(1, 11):   # the crook
		var a := PI - PI * float(i) / 10.0
		var cur := Vector3(-0.02 + cos(a) * 0.18, 1.22 + sin(a) * 0.2, 0)
		var seg := cur - prev
		_cyl(r, 0.026, 0.026, seg.length() + 0.02, (prev + cur) * 0.5, iron, 8, Vector3(0, 0, rad_to_deg(atan2(seg.y, seg.x)) - 90.0))
		prev = cur
	_cyl(r, 0.008, 0.008, 0.1, Vector3(0.16, 1.18, 0), iron, 6)
	var c := Vector3(0.14, 0.98, 0)
	for sx in [-1.0, 1.0]:   # the wings fold back a little, so the piece never vanishes when it is seen from the side
		var wing := Node3D.new()
		wing.position = c
		wing.rotation_degrees = Vector3(0, 32.0 * sx, 0)
		r.add_child(wing)
		_ball(wing, 0.2, Vector3(0.17 * sx, 0.07, 0), Color("5B3FB0"), Vector3(1.0, 0.82, 0.2))
		_ball(wing, 0.135, Vector3(0.13 * sx, -0.16, 0), Color("5B3FB0"), Vector3(1.0, 0.9, 0.25))
		_emit(_ball(wing, 0.165, Vector3(0.17 * sx, 0.07, 0), Color("9A6BF0"), Vector3(1.0, 0.8, 0.32)), 0.45)
		_emit(_ball(wing, 0.1, Vector3(0.13 * sx, -0.16, 0), Color("F07FB0"), Vector3(1.0, 0.9, 0.42)), 0.45)
		_emit(_ball(wing, 0.07, Vector3(0.2 * sx, 0.09, 0), Color("FFE08A"), Vector3(1.0, 0.9, 0.85)), 0.5)
	_ball(r, 0.05, c + Vector3(0, -0.02, 0), iron, Vector3(0.9, 3.4, 0.9))
	_ball(r, 0.045, c + Vector3(0, 0.17, 0), iron)
	for k in 5:
		var b := TAU * float(k) / 5.0
		_ball(r, 0.06, Vector3(-0.2 + cos(b) * 0.17, 0.07, sin(b) * 0.17), Color("5E9B45"), Vector3(1, 0.8, 1))


## A rose arch to walk under: two posts, a round top, leaves and flowers all the way along.
static func _flower_arch(r: Node3D) -> void:
	var wood := Color("FBF3DF")
	var pts: Array = []
	for i in 6:
		pts.append(Vector3(-0.62, 0.18 * float(i), 0))
	for i in 13:
		var a := PI - PI * float(i) / 12.0
		pts.append(Vector3(cos(a) * 0.62, 0.95 + sin(a) * 0.58, 0))
	for i in 6:
		pts.append(Vector3(0.62, 0.9 - 0.18 * float(i), 0))
	for sz in [-0.14, 0.14]:
		for i in range(1, pts.size()):
			var seg: Vector3 = pts[i] - pts[i - 1]
			_cyl(r, 0.032, 0.032, seg.length() + 0.03, (pts[i] + pts[i - 1]) * 0.5 + Vector3(0, 0, sz), wood, 8, Vector3(0, 0, rad_to_deg(atan2(seg.y, seg.x)) - 90.0))
	for i in range(1, pts.size() - 1, 2):   # rungs between the two frames
		_cyl(r, 0.018, 0.018, 0.28, pts[i], wood, 6, Vector3(90, 0, 0))
	var cols := [Color("F07FB0"), Color("FBF3DF"), Color("F5A93B"), Color("E0559A")]
	for i in range(1, pts.size() - 1):
		var side := 1.0 if i % 2 == 0 else -1.0
		var out: Vector3 = (pts[i] - Vector3(0, 0.95, 0)).normalized() if pts[i].y > 0.95 else Vector3(signf(pts[i].x), 0, 0)
		_ball(r, 0.115, pts[i] + out * 0.03, Color("5E9B45") if i % 2 == 0 else Color("4A8A3A"), Vector3(1.0, 0.9, 1.35))
		for sz in [-1.0, 1.0]:
			var f: Vector3 = pts[i] + out * 0.05 + Vector3(0, 0.03 * side, 0.15 * sz)
			var col: Color = cols[(i + (1 if sz > 0.0 else 0)) % cols.size()]
			for k in 5:
				var a2 := TAU * float(k) / 5.0
				_ball(r, 0.036, f + Vector3(cos(a2) * 0.042, sin(a2) * 0.042, 0), col, Vector3(1, 1, 0.6))
			_ball(r, 0.026, f + Vector3(0, 0, 0.018 * sz), Color("FFD35A"))


## The rabbit of the moon with its mortar and pestle, in pale stone on a grassy base.
static func _moon_rabbit(r: Node3D) -> void:
	var fur := Color("F4F0E6")
	var pink := Color("F2AFC0")
	_cyl(r, 0.37, 0.4, 0.07, Vector3(0, 0.035, 0), Color("6FA04F"), 24)
	_ball(r, 0.21, Vector3(-0.14, 0.27, 0), fur, Vector3(1.0, 1.12, 0.95))               # body
	_ball(r, 0.17, Vector3(-0.1, 0.58, 0), fur, Vector3(1.0, 0.95, 0.95))                 # head
	for sz in [-1.0, 1.0]:
		_cyl(r, 0.042, 0.05, 0.27, Vector3(-0.15, 0.83, 0.075 * sz), fur, 12, Vector3(8.0 * sz, 0, 8))
		_ball(r, 0.043, Vector3(-0.168, 0.965, 0.094 * sz), fur)
		_ball(r, 0.03, Vector3(-0.108, 0.84, 0.077 * sz), pink, Vector3(0.6, 3.6, 0.9))   # inside of the ear
		_ball(r, 0.024, Vector3(0.035, 0.61, 0.075 * sz), Color("3A2A1A"))
		_ball(r, 0.03, Vector3(0.025, 0.55, 0.105 * sz), pink, Vector3(0.6, 0.6, 0.8))
		_ball(r, 0.075, Vector3(-0.02, 0.1, 0.13 * sz), fur, Vector3(1.4, 0.75, 0.9))      # feet
		_cyl(r, 0.036, 0.042, 0.3, Vector3(0.06, 0.42, 0.08 * sz), fur, 10, Vector3(0, 0, -68))
	_ball(r, 0.02, Vector3(0.066, 0.57, 0), pink)
	_ball(r, 0.075, Vector3(-0.35, 0.2, 0), Color.WHITE)                                   # tail
	_cyl(r, 0.13, 0.09, 0.2, Vector3(0.24, 0.17, 0), C_WOOD, 18)                          # mortar
	_cyl(r, 0.14, 0.13, 0.04, Vector3(0.24, 0.28, 0), C_WOOD_L, 18)
	_cyl(r, 0.1, 0.1, 0.02, Vector3(0.24, 0.302, 0), Color("FFF6DA"), 18)
	_cyl(r, 0.024, 0.024, 0.4, Vector3(0.21, 0.5, 0), C_WOOD_D, 10, Vector3(0, 0, 8))    # pestle
	_cyl(r, 0.05, 0.05, 0.13, Vector3(0.235, 0.36, 0), C_WOOD_L, 12, Vector3(0, 0, 8))


## A round stone bed full of evening primroses; they glow at night (Yard.LIGHT_AT).
static func _primrose_bed(r: Node3D) -> void:
	for k in 14:
		var a := TAU * float(k) / 14.0
		_ball(r, 0.12, Vector3(cos(a) * 0.5, 0.07, sin(a) * 0.42), Color("C4BDAF").lerp(Color("8C8474"), float((k * 5) % 4) * 0.2), Vector3(1.0, 0.72, 0.85))
	_cyl(r, 0.46, 0.48, 0.14, Vector3(0, 0.08, 0), Color("5A3A1E"), 24)
	var spots := primroses()
	for i in spots.size():
		var p: Vector3 = spots[i]
		_cyl(r, 0.014, 0.018, p.y - 0.1, Vector3(p.x, 0.1 + (p.y - 0.1) * 0.5, p.z), Color("4A8A3A"), 6)
		for sx in [-1.0, 1.0]:
			_ball(r, 0.07, Vector3(p.x + 0.055 * sx, 0.17 + 0.05 * float(i % 3), p.z), Color("5E9B45") if i % 2 == 0 else Color("4A8A3A"), Vector3(1.3, 0.45, 0.8))
		for k in 4:
			var b := TAU * float(k) / 4.0 + 0.4 * float(i)
			_emit(_ball(r, 0.068, p + Vector3(cos(b) * 0.062, 0.012, sin(b) * 0.062), Color("FFD84A"), Vector3(1.0, 0.45, 1.0)), 0.25)
		_ball(r, 0.03, p + Vector3(0, 0.03, 0), Color("B9C95A"))


## Flower heads of the bed (world units), read by the model and by the night glow.
static func primroses() -> Array:
	return [Vector3(0, 0.6, -0.08), Vector3(-0.2, 0.52, -0.14), Vector3(0.21, 0.5, -0.12), Vector3(-0.31, 0.4, 0.05), Vector3(0.32, 0.38, 0.07), Vector3(-0.12, 0.42, 0.14), Vector3(0.13, 0.4, 0.17), Vector3(0.0, 0.32, 0.27)]


## A crescent to sit in, hanging from a wooden frame; it glows at night (Yard.LIGHT_AT).
static func _moon_swing(r: Node3D) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_cyl(r, 0.035, 0.045, 1.62, Vector3(0.7 * sx, 0.77, 0.17 * sz), C_WOOD, 10, Vector3(-12.0 * sz, 0, 0))
		_cyl(r, 0.022, 0.022, 0.36, Vector3(0.7 * sx, 0.45, 0), C_WOOD_D, 8, Vector3(90, 0, 0))
		_ball(r, 0.055, Vector3(0.78 * sx, 1.54, 0), Color("8E6BE8"))
	_cyl(r, 0.045, 0.045, 1.56, Vector3(0, 1.54, 0), C_WOOD_D, 12, Vector3(0, 0, 90))
	var c := Vector3(0, 0.78, 0)
	for i in 61:   # the crescent lies on its back: thick in the middle, thin at both tips
		var a := lerpf(PI * 1.06, PI * 1.94, float(i) / 60.0)
		var fat := sin(PI * float(i) / 60.0)
		_emit(_ball(r, 0.045 + 0.095 * fat, c + Vector3(cos(a) * 0.44, sin(a) * 0.44, 0), Color("FFDF85"), Vector3(1.0, 1.0, 0.85)), 0.3)
	_ball(r, 0.17, c + Vector3(0, -0.29, 0), Color("8E6BE8"), Vector3(1.25, 0.4, 0.95))   # cushion
	for sx in [-1.0, 1.0]:
		var tip := c + Vector3(0.435 * sx, -0.06, 0)
		_cyl(r, 0.01, 0.01, 1.54 - tip.y, Vector3(tip.x, (1.54 + tip.y) * 0.5, 0), Color("E9DFC8"), 6)
		_ball(r, 0.05, tip + Vector3(0, 0.42, 0), Color("FFD84A"), Vector3(1.0, 1.0, 0.5))   # small star beads
	for x in [-0.45, -0.2, 0.05, 0.3, 0.52]:
		_ball(r, 0.075, Vector3(x, 1.59, 0.02), Color("5E9B45"), Vector3(1.4, 0.7, 1.0))
		_ball(r, 0.042, Vector3(x + 0.05, 1.63, 0.05), Color("FFD84A"), Vector3(1.0, 0.7, 1.0))


## A small wooden cart with rows of seedlings on it.
static func _sprout_cart(r: Node3D) -> void:
	_box(r, Vector3(0.9, 0.07, 0.56), Vector3(0, 0.33, 0), C_WOOD_D)
	for sz in [-1.0, 1.0]:
		_box(r, Vector3(0.96, 0.2, 0.05), Vector3(0, 0.44, 0.28 * sz), C_WOOD)
		_box(r, Vector3(0.98, 0.04, 0.065), Vector3(0, 0.55, 0.28 * sz), C_WOOD_L)
	for sx in [-1.0, 1.0]:
		_box(r, Vector3(0.05, 0.2, 0.56), Vector3(0.46 * sx, 0.44, 0), C_WOOD)
		_box(r, Vector3(0.065, 0.04, 0.58), Vector3(0.46 * sx, 0.55, 0), C_WOOD_L)
	_box(r, Vector3(0.87, 0.14, 0.5), Vector3(0, 0.44, 0), Color("5A3A1E"))
	for sz in [-1.0, 1.0]:   # wheels
		var c := Vector3(-0.2, 0.22, 0.35 * sz)
		_cyl(r, 0.22, 0.22, 0.05, c, C_WOOD_D, 22, Vector3(90, 0, 0))
		_cyl(r, 0.165, 0.165, 0.056, c, C_WOOD_L, 22, Vector3(90, 0, 0))
		for k in 3:
			_box(r, Vector3(0.34, 0.035, 0.062), c, C_WOOD_D, Vector3(0, 0, 60.0 * k + 15.0))
		_cyl(r, 0.05, 0.05, 0.085, c, Color("FFD35A"), 12, Vector3(90, 0, 0))
		_box(r, Vector3(0.045, 0.34, 0.045), Vector3(0.36, 0.17, 0.2 * sz), C_WOOD_D)   # rest at the front
		_cyl(r, 0.022, 0.022, 0.42, Vector3(0.63, 0.44, 0.2 * sz), C_WOOD, 8, Vector3(0, 0, -70))
	_cyl(r, 0.026, 0.026, 0.46, Vector3(0.82, 0.5, 0), C_WOOD_L, 10, Vector3(90, 0, 0))
	for i in 12:
		var x := -0.33 + 0.22 * float(i % 4)
		var z := -0.16 + 0.16 * float(i / 4)
		var h := 0.13 + 0.05 * float((i * 7) % 3)
		_cyl(r, 0.014, 0.018, h, Vector3(x, 0.51 + h * 0.5, z), Color("5E9B45"), 6)
		for s in [-1.0, 1.0]:
			_ball(r, 0.062, Vector3(x + 0.052 * s, 0.52 + h, z), Color("8CCB5A") if i % 2 == 0 else Color("6DB553"), Vector3(1.0, 0.4, 0.62))
		if i % 5 == 2:
			_ball(r, 0.045, Vector3(x, 0.56 + h, z), Color("FF9FB4"), Vector3(1, 1.15, 1))


## Three sunflowers in a blue pot.
static func _sunflower_pot(r: Node3D) -> void:
	_cyl(r, 0.3, 0.22, 0.36, Vector3(0, 0.18, 0), Color("4F8FC4"), 24)
	_cyl(r, 0.33, 0.33, 0.07, Vector3(0, 0.37, 0), Color("6BAAD9"), 24)
	_cyl(r, 0.278, 0.262, 0.05, Vector3(0, 0.17, 0), Color("FBF3DF"), 24)
	_cyl(r, 0.28, 0.28, 0.02, Vector3(0, 0.405, 0), Color("5A3A1E"), 24)
	for f in [[Vector3(0.02, 1.3, -0.05), 0.2, 0.0], [Vector3(-0.27, 0.98, 0.06), 0.165, 16.0], [Vector3(0.28, 0.86, 0.08), 0.155, -16.0]]:
		var top: Vector3 = f[0]
		var root := Vector3(top.x * 0.3, 0.4, 0)
		var d := top - root
		_cyl(r, 0.02, 0.026, d.length(), (top + root) * 0.5, Color("4A8A3A"), 8, Vector3(0, 0, -rad_to_deg(atan2(d.x, d.y))))
		for k in 2:
			var p := root + d * (0.35 + 0.25 * k)
			_ball(r, 0.12, p + Vector3(0.11 * (1.0 if k == 0 else -1.0), 0.02, 0.02), Color("5E9B45") if k == 0 else Color("6DB553"), Vector3(1.1, 0.35, 0.65))
		_sunflower_head(r, top, float(f[1]), float(f[2]))
	for k in 5:
		var a := TAU * float(k) / 5.0 + 0.5
		_ball(r, 0.09, Vector3(cos(a) * 0.2, 0.44, sin(a) * 0.2), Color("5E9B45"), Vector3(1.2, 0.6, 1.0))


## One head: a double ring of petals round a dark heart, tipped up towards the camera and turned by `side` degrees.
static func _sunflower_head(r: Node3D, at: Vector3, rad: float, side: float) -> void:
	var h := Node3D.new()
	h.position = at
	h.rotation_degrees = Vector3(62, side, 0)   # local up = where the flower looks
	r.add_child(h)
	for k in 24:
		var a := TAU * float(k) / 24.0
		var far := rad * (0.86 if k % 2 == 0 else 0.78)
		var petal := _ball(h, rad * 0.3, Vector3(cos(a) * far, -0.012 * float(k % 2), sin(a) * far), Color("FFD02E") if k % 2 == 0 else Color("F7AE1B"), Vector3(1.25, 0.22, 0.5))
		petal.rotation = Vector3(0, -a, 0)
	_ball(h, rad * 0.62, Vector3(0, 0.0, 0), Color("6A3E1C"), Vector3(1, 0.4, 1))
	_ball(h, rad * 0.4, Vector3(0, 0.022, 0), Color("8A5628"), Vector3(1, 0.45, 1))
	_ball(h, rad * 0.55, Vector3(0, -0.03, 0), Color("4A8A3A"), Vector3(1, 0.4, 1))


## A small glasshouse on a brick base, flowers inside; it is lit at night (Yard.LIGHT_AT).
static func _glass_house(r: Node3D) -> void:
	var frame := Color("FBF7EA")
	_box(r, Vector3(1.3, 0.2, 0.9), Vector3(0, 0.1, 0), Color("C98A66"))
	_box(r, Vector3(1.34, 0.05, 0.94), Vector3(0, 0.215, 0), Color("E9DCC2"))
	_box(r, Vector3(1.1, 0.06, 0.7), Vector3(0, 0.25, 0), Color("5A3A1E"))
	var heads := [Color("F07FB0"), Color("FFD35A"), Color("8E6BE8"), Color("FF8A5C"), Color("FBF3DF")]
	for i in 10:
		var p := Vector3(-0.42 + 0.21 * float(i % 5), 0.42 + 0.07 * float((i * 3) % 4), -0.17 + 0.32 * float(i / 5))
		_ball(r, 0.12, Vector3(p.x, 0.33, p.z), Color("5E9B45"), Vector3(1.0, 0.9, 1.0))
		_cyl(r, 0.012, 0.012, 0.2, p - Vector3(0, 0.08, 0), Color("4A8A3A"), 6)
		_ball(r, 0.075, p + Vector3(0, 0.03, 0), heads[(i * 2) % 5], Vector3(1, 0.8, 1))
	for sx in [-1.0, 1.0]:   # posts and rails
		for z in [-0.42, 0.42]:
			_box(r, Vector3(0.05, 0.62, 0.05), Vector3(0.62 * sx, 0.54, z), frame)
			_box(r, Vector3(0.035, 0.6, 0.035), Vector3(0.21 * sx, 0.54, z), frame)
		_box(r, Vector3(0.05, 0.05, 0.86), Vector3(0.62 * sx, 0.85, 0), frame)
		_box(r, Vector3(0.035, 0.6, 0.035), Vector3(0.62 * sx, 0.54, 0), frame)
		_glass(r, Vector3(0.012, 0.6, 0.82), Vector3(0.625 * sx, 0.55, 0))
	for sz in [-1.0, 1.0]:
		_box(r, Vector3(1.29, 0.05, 0.05), Vector3(0, 0.85, 0.42 * sz), frame)
		_glass(r, Vector3(1.2, 0.6, 0.012), Vector3(0, 0.55, 0.42 * sz))
		_glass(r, Vector3(1.24, 0.012, 0.56), Vector3(0, 1.03, 0.225 * sz), Vector3(40.0 * sz, 0, 0))   # roof
		for x in [-0.62, -0.21, 0.21, 0.62]:
			_box(r, Vector3(0.04, 0.035, 0.6), Vector3(x, 1.035, 0.225 * sz), frame, Vector3(40.0 * sz, 0, 0))
	_cyl(r, 0.035, 0.035, 1.34, Vector3(0, 1.225, 0), Color("6DB553"), 10, Vector3(0, 0, 90))
	for sx in [-1.0, 1.0]:
		_ball(r, 0.055, Vector3(0.68 * sx, 1.225, 0), Color("FFD35A"))
	for k in 6:   # flowers round the base
		var q := Vector3(-0.55 + 0.22 * float(k), 0.06, 0.5)
		_ball(r, 0.075, q, Color("5E9B45"), Vector3(1.2, 0.8, 0.9))
		_ball(r, 0.042, q + Vector3(0, 0.06, 0.02), heads[k % 5], Vector3(1, 0.7, 1))


## Three pinwheels on a flower mound, in the colours of the three secret puzzles.
static func _pinwheels(r: Node3D) -> void:
	_ball(r, 0.36, Vector3(0, 0.02, 0), Color("6DB553"), Vector3(1.2, 0.42, 0.95))
	var cols := [Color("8E6BE8"), Color("FFD35A"), Color("F0525A")]
	for i in 11:
		var a := TAU * float(i) / 11.0
		var p := Vector3(cos(a) * 0.36, 0.09, sin(a) * 0.28)
		_ball(r, 0.05, p, Color("5E9B45"), Vector3(1.2, 0.9, 1.0))
		_ball(r, 0.038, p + Vector3(0, 0.045, 0.01), cols[i % 3], Vector3(1, 0.75, 1))
	var i := 0
	for f in [[Vector3(-0.28, 0.82, 0.06), 0.2, 10.0], [Vector3(0.02, 1.12, -0.06), 0.25, 0.0], [Vector3(0.31, 0.7, 0.08), 0.18, -10.0]]:
		var top: Vector3 = f[0]
		var foot := Vector3(top.x * 0.5, 0.1, 0)
		var d := top - foot
		_cyl(r, 0.02, 0.024, d.length(), (top + foot) * 0.5, Color("FBF3DF"), 8, Vector3(0, 0, -rad_to_deg(atan2(d.x, d.y))))
		var h := Node3D.new()
		h.position = top + Vector3(0, 0, 0.05)
		h.rotation_degrees = Vector3(-12, f[2], 14.0 * float(i))
		r.add_child(h)
		var rad: float = f[1]
		for k in 6:
			var blade := Node3D.new()
			blade.rotation_degrees = Vector3(0, 0, 60.0 * k)
			h.add_child(blade)
			var c: Color = cols[i] if k % 2 == 0 else Color(cols[i]).lightened(0.5)
			_ball(blade, rad * 0.5, Vector3(rad * 0.14, rad * 0.58, 0.0), c, Vector3(0.62, 1.0, 0.2)).rotation_degrees = Vector3(0, 24, -20)
		for sz in [-1.0, 1.0]:
			_ball(h, rad * 0.2, Vector3(0, 0, rad * 0.1 * sz), Color("FFF6DF"), Vector3(1, 1, 0.6))
		i += 1


## A small arched bridge whose planks run in the colours of the rainbow; a cloud lies at both ends.
static func _rainbow_bridge(r: Node3D) -> void:
	var cols := [Color("F0525A"), Color("FF9A3C"), Color("FFD94A"), Color("6CC65A"), Color("4FA8E8"), Color("8E6BE8")]
	var n := 16
	var pts: Array = []
	for i in n + 1:
		var x := -0.82 + 1.64 * float(i) / float(n)
		pts.append(Vector3(x, 0.1 + 0.36 * cos(x / 0.82 * PI * 0.5), 0))
	for i in n:
		var mid: Vector3 = (pts[i] + pts[i + 1]) * 0.5
		var seg: Vector3 = pts[i + 1] - pts[i]
		var tilt := Vector3(0, 0, rad_to_deg(atan2(seg.y, seg.x)))
		for k in 6:
			_box(r, Vector3(seg.length() + 0.012, 0.05, 0.102), mid + Vector3(0, 0, -0.25 + 0.1 * float(k)), cols[k], tilt)
		for sz in [-1.0, 1.0]:
			_box(r, Vector3(seg.length() + 0.015, 0.11, 0.05), mid + Vector3(0, -0.01, 0.325 * sz), Color("FBF7EA"), tilt)
			_cyl(r, 0.024, 0.024, seg.length() + 0.02, mid + Vector3(0, 0.3, 0.325 * sz), Color("FBF7EA"), 8, tilt + Vector3(0, 0, 90))
	for i in range(0, n + 1, 4):
		for sz in [-1.0, 1.0]:
			_cyl(r, 0.024, 0.024, 0.3, pts[i] + Vector3(0, 0.15, 0.325 * sz), Color("FBF7EA"), 8)
			_ball(r, 0.045, pts[i] + Vector3(0, 0.32, 0.325 * sz), Color("FFD35A"))
	for sx in [-1.0, 1.0]:   # clouds
		for q in [[0.0, 0.1, 0.3, 0.15], [0.1, 0.09, 0.12, 0.14], [0.1, 0.09, -0.12, 0.14], [0.0, 0.1, -0.3, 0.15], [-0.08, 0.07, 0.42, 0.1], [-0.08, 0.07, -0.42, 0.1]]:
			_ball(r, q[3], Vector3((0.84 + q[0]) * sx, q[1], q[2]), Color("FDFBFF"), Vector3(1.05, 0.8, 1.0))


## A little merry-go-round: moons, butterflies and tulips hang under a striped roof. It is lit at night (Yard.LIGHT_AT).
static func _carousel(r: Node3D) -> void:
	var cream := Color("FBF3DF")
	var gold := Color("FFD35A")
	_cyl(r, 0.8, 0.84, 0.1, Vector3(0, 0.05, 0), Color("E58BA8"), 32)
	_cyl(r, 0.76, 0.76, 0.05, Vector3(0, 0.12, 0), cream, 32)
	_cyl(r, 0.13, 0.17, 1.1, Vector3(0, 0.66, 0), cream, 18)
	for k in 6:
		var pa := TAU * float(k) / 6.0
		_ball(r, 0.045, Vector3(cos(pa) * 0.145, 0.42 + 0.1 * float(k % 3), sin(pa) * 0.145), [Color("8E6BE8"), gold, Color("F0525A")][k % 3])
	for k in 6:
		var a := TAU * float(k) / 6.0 + 0.26
		var at := Vector3(cos(a) * 0.55, 0.5 + (0.07 if k % 2 == 0 else -0.05), sin(a) * 0.55)
		_cyl(r, 0.016, 0.016, 1.05, Vector3(at.x, 0.66, at.z), gold, 8)
		var seat := Node3D.new()
		seat.position = at
		seat.rotation_degrees = Vector3(0, 90.0 - rad_to_deg(a), 0)   # they look outwards
		r.add_child(seat)
		match k % 3:
			0:
				for i in 25:
					var m := lerpf(PI * 0.62, PI * 1.78, float(i) / 24.0)
					_ball(seat, 0.014 + 0.042 * sin(PI * float(i) / 24.0), Vector3(cos(m) * 0.13 + 0.03, sin(m) * 0.13, 0.03), Color("FFDF85"))
			1:
				for sx in [-1.0, 1.0]:
					_ball(seat, 0.1, Vector3(0.095 * sx, 0.055, 0.03), Color("8E6BE8"), Vector3(1.0, 1.0, 0.3))
					_ball(seat, 0.075, Vector3(0.075 * sx, -0.075, 0.03), Color("B79CF5"), Vector3(1.0, 1.0, 0.3))
				_ball(seat, 0.12, Vector3(0, 0, 0.05), Color("4B3390"), Vector3(0.2, 1.0, 0.25))
			2:
				_ball(seat, 0.1, Vector3(0, 0.02, 0.02), Color("C93440"), Vector3(0.7, 1.3, 0.7))
				for sx in [-1.0, 1.0]:
					_ball(seat, 0.1, Vector3(0.055 * sx, 0.0, 0.05), Color("F0525A"), Vector3(0.62, 1.2, 0.6))
				_ball(seat, 0.07, Vector3(0, -0.13, 0.03), Color("5E9B45"), Vector3(1.6, 0.4, 0.8))
	var stripes := [Color("8E6BE8"), cream, gold, cream, Color("F0525A"), cream]
	for k in 12:
		var a0 := TAU * float(k) / 12.0
		var a1 := TAU * float(k + 1) / 12.0
		_wedge(r, Vector3(0, 1.54, 0), 0.84, 1.19, a0, a1, stripes[k % 6])
		var am := (a0 + a1) * 0.5
		_ball(r, 0.115, Vector3(cos(am) * 0.8, 1.17, sin(am) * 0.8), stripes[k % 6], Vector3(1.0, 0.75, 1.0))   # scallops
	_cyl(r, 0.8, 0.8, 0.02, Vector3(0, 1.18, 0), Color("D9C79C"), 32)
	_ball(r, 0.07, Vector3(0, 1.56, 0), gold)
	_ball(r, 0.045, Vector3(0, 1.65, 0), Color("F0525A"))


## One coloured piece of a pointed roof: from `top` down to the circle (`rad`, `y`) between two angles.
static func _wedge(r: Node3D, top: Vector3, rad: float, y: float, a0: float, a1: float, c: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var p := lerpf(a0, a1, float(i) / 3.0)
		var q := lerpf(a0, a1, float(i + 1) / 3.0)
		for corner in [top, Vector3(cos(p) * rad, y, sin(p) * rad), Vector3(cos(q) * rad, y, sin(q) * rad)]:
			st.set_normal(Vector3(cos((p + q) * 0.5), 1.6, sin((p + q) * 0.5)).normalized())
			st.add_vertex(corner)
	var mi := _add(r, st.commit(), Vector3.ZERO, c)
	(mi.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED


static func _glass(r: Node3D, size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	var m := _box(r, size, pos, Color(0.72, 0.9, 0.98, 0.26), rot).material_override as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.15
	m.emission_enabled = true   # panes stay bright on the see-through picture
	m.emission = Color(0.72, 0.9, 0.98)
	m.emission_energy_multiplier = 0.55


static func _campfire(r: Node3D) -> void:   # flames are drawn live over it (YardArt._campfire_flames)
	for k in 10:
		var a := TAU * float(k) / 10.0
		_ball(r, 0.1, Vector3(cos(a) * 0.4, 0.06, sin(a) * 0.4), Color("B9B2A4").lerp(Color("7C7466"), float(k % 3) * 0.3), Vector3(1.0, 0.7, 0.85))
	_cyl(r, 0.055, 0.055, 0.72, Vector3(0, 0.16, 0), Color("7A5230"), 10, Vector3(0, 25, 72))
	_cyl(r, 0.055, 0.055, 0.72, Vector3(0, 0.2, 0), Color("8A6038"), 10, Vector3(0, -50, 72))
	_cyl(r, 0.05, 0.05, 0.6, Vector3(0, 0.12, 0), Color("5A3A1E"), 10, Vector3(75, 0, 0))
	_emit(_ball(r, 0.22, Vector3(0, 0.1, 0), Color("C8431F"), Vector3(1.0, 0.3, 1.0)), 1.2)   # embers


static func _string_lights(r: Node3D) -> void:
	for sx in [-0.72, 0.72]:
		_cyl(r, 0.03, 0.04, 0.72, Vector3(sx, 0.36, 0), Color("5A3A1E"), 8)
		_ball(r, 0.045, Vector3(sx, 0.73, 0), Color("3A2A1A"))
	var prev := Vector3(-0.72, _string_h(-0.72), 0.0)
	for i in range(1, 17):
		var x := -0.72 + 0.09 * float(i)
		var cur := Vector3(x, _string_h(x), 0.0)
		var mid := (prev + cur) * 0.5
		var seg := cur - prev
		_cyl(r, 0.008, 0.008, seg.length(), mid, Color("3A2A1A"), 5, Vector3(0, 0, rad_to_deg(atan2(seg.y, seg.x)) - 90.0))
		prev = cur
	for b in bulbs("string_lights"):
		var p: Vector3 = b[0]
		_cyl(r, 0.014, 0.014, 0.05, p + Vector3(0, 0.05, 0), Color("3A2A1A"), 5)
		_emit(_ball(r, 0.05, p, b[1]), 1.8)


static func _fountain(r: Node3D) -> void:   # spray and ripples are drawn live over it (YardArt._overlay)
	var stone := Color("B9B2A4")
	var dark := Color("7C7466")
	_cyl(r, 0.88, 0.9, 0.12, Vector3(0, 0.06, 0), dark, 28)
	_cyl(r, 0.84, 0.86, 0.2, Vector3(0, 0.2, 0), stone, 28)
	_shiny(_cyl(r, 0.74, 0.74, 0.02, Vector3(0, 0.3, 0), Color("6FB6DC"), 28), 0.12, 0.2)
	_cyl(r, 0.1, 0.14, 0.6, Vector3(0, 0.6, 0), stone, 14)
	_cyl(r, 0.42, 0.3, 0.12, Vector3(0, 0.92, 0), dark, 24)
	_cyl(r, 0.4, 0.28, 0.1, Vector3(0, 0.95, 0), stone, 24)
	_shiny(_cyl(r, 0.34, 0.34, 0.02, Vector3(0, 1.0, 0), Color("6FB6DC"), 24), 0.12, 0.2)
	_cyl(r, 0.045, 0.06, 0.26, Vector3(0, 1.13, 0), stone, 10)
	_ball(r, 0.07, Vector3(0, 1.28, 0), dark)


static func _pond(r: Node3D) -> void:
	for k in 16:
		var a := TAU * float(k) / 16.0
		_ball(r, 0.14, Vector3(cos(a) * 0.94, 0.07, sin(a) * 0.94), Color("B9B2A4").lerp(Color("8C8474"), float((k * 7) % 5) * 0.15), Vector3(1.0, 0.62, 0.85))
	_shiny(_cyl(r, 0.88, 0.88, 0.08, Vector3(0, 0.05, 0), Color("4E9CC8"), 32), 0.15, 0.1)
	_shiny(_cyl(r, 0.76, 0.76, 0.02, Vector3(0, 0.1, 0), Color("86CBEB"), 32), 0.08, 0.2)
	_cyl(r, 0.13, 0.13, 0.012, Vector3(0.42, 0.112, 0.16), Color("5E9B45"), 14)             # lily pad
	_ball(r, 0.036, Vector3(0.44, 0.128, 0.16), Color("F7B6C6"), Vector3(1.0, 0.7, 1.0))
	for i in 3:                                                                           # reeds
		_cyl(r, 0.008, 0.016, 0.55 + 0.06 * float(i), Vector3(-0.78 - 0.05 * float(i), 0.28, 0.04 + 0.08 * float(i)), Color("356B2B"), 6, Vector3(0, 0, -6.0 + 5.0 * float(i)))
	_cyl(r, 0.03, 0.03, 0.14, Vector3(-0.82, 0.62, 0.06), Color("6A4526"), 8)


static func _stones(r: Node3D) -> void:
	for p in [Vector4(-0.27, 0.07, 0.04, 0.2), Vector4(0.03, 0.09, -0.04, 0.25), Vector4(0.32, 0.06, 0.06, 0.17)]:
		_ball(r, p.w, Vector3(p.x, p.y, p.z), Color("B9B2A4").lerp(Color("8C8474"), fmod(p.x * 7.0, 1.0) * 0.3), Vector3(1.0, 0.5, 0.88))
		_ball(r, p.w * 0.55, Vector3(p.x + p.w * 0.35, p.y + p.w * 0.3, p.z + p.w * 0.1), Color("5E9B45"), Vector3(1.0, 0.3, 0.8))   # moss
	for gx in [-0.42, -0.1, 0.18, 0.44]:
		_cyl(r, 0.0, 0.02, 0.13, Vector3(gx, 0.065, 0.14), Color("5E9B45"), 5, Vector3(0, 0, 8.0 * sign(gx)))


# --- flowers -----------------------------------------------------------------------------------------------------------
## Per level: petal colour, petals per ring, rings, centre colour. Higher levels bloom bigger with more rings and, from
## level 7, a glowing heart. Levels differ by shape (ring count, petal count) as well as by colour.
const FLOWER_SPEC := [
	[Color("F6D54A"), 6, 1, Color("E8913A")], [Color("FFC93A"), 8, 1, Color("8A5A2B")],
	[Color("B79CED"), 8, 2, Color("FFD35A")], [Color("FF8FA3"), 10, 2, Color("FFD35A")],
	[Color("FF7FA0"), 12, 2, Color("FFE28A")], [Color("9F7FE0"), 12, 3, Color("FFD35A")],
	[Color("FFC93A"), 14, 3, Color("FF9A3A")], [Color("A987F0"), 14, 3, Color("FFE9A0")],
	[Color("FF86A8"), 16, 3, Color("FFF0B0")], [Color("FF7AA6"), 18, 3, Color("FFF4C0")],
]


static func flower_h(level: int) -> float:
	return 0.5 + 0.03 * float(clampi(level, 1, 10))


static func flower_r(level: int) -> float:
	return 0.2 + 0.024 * float(clampi(level, 1, 10))


static var _blade_meshes: Dictionary = {}


## A petal / leaf as a thin curved sheet (unit length along +z, pointed tip, slight cup and curl), shaded with vertex
## colours: `base` at the root fading to `tip`. Built once per shape and shared.
static func _blade_mesh(width: float, curl: float, cup: float, base: Color, tip: Color, pointy: float) -> ArrayMesh:
	var key := "%.2f|%.2f|%.2f|%s|%s|%.2f" % [width, curl, cup, base.to_html(), tip.to_html(), pointy]
	if _blade_meshes.has(key):
		return _blade_meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 8
	var cols := 4
	var grid: Array = []
	for i in rows + 1:
		var t := float(i) / float(rows)
		var w := width * pow(sin(PI * clampf(t * 0.94 + 0.03, 0.0, 1.0)), pointy) * (1.0 - 0.25 * t)
		var line: Array = []
		for j in cols + 1:
			var u := float(j) / float(cols) * 2.0 - 1.0
			var pos := Vector3(u * w, curl * t * t + cup * u * u * w, t)
			var shade := base.lerp(tip, smoothstep(0.0, 0.85, t))
			shade = shade.lightened(0.1 * absf(u) * t)   # lighter, thinner edges
			line.append([pos, shade])
		grid.append(line)
	for i in rows:
		for j in cols:
			var a: Array = grid[i][j]
			var b: Array = grid[i][j + 1]
			var c: Array = grid[i + 1][j + 1]
			var d: Array = grid[i + 1][j]
			for v in [a, b, c, a, c, d]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	st.generate_normals()
	var m := st.commit()
	_blade_meshes[key] = m
	return m


static func _soft_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.55
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	m.backlight_enabled = true
	m.backlight = Color(0.45, 0.32, 0.34)
	return m


## A petal or leaf of length `len` pointing along `azimuth`, lifted by `lift` degrees, rooted at `at`.
static func _blade(parent: Node3D, at: Vector3, azimuth: float, lift: float, len: float, mesh: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _soft_mat()
	var b := Basis(Vector3.UP, azimuth) * Basis(Vector3.RIGHT, -deg_to_rad(lift))
	mi.basis = b * Basis.from_scale(Vector3(len, len, len))
	mi.position = at
	parent.add_child(mi)
	return mi


static func _flower(r: Node3D, level: int) -> void:
	var lv := clampi(level, 1, 10)
	var spec: Array = FLOWER_SPEC[lv - 1]
	var col: Color = spec[0]
	var n: int = spec[1]
	var rings: int = spec[2]
	var heart: Color = spec[3]
	var h := flower_h(lv)
	var rad := flower_r(lv)
	var stem_c := Color("3C8A4C")
	# stem: two slightly bent segments so it is not a ruler
	var s1 := _cyl(r, 0.02, 0.03, h * 0.55, Vector3(0, h * 0.27, 0.0), stem_c, 8)
	s1.rotation_degrees.x = -4.0
	var s2 := _cyl(r, 0.016, 0.02, h * 0.5, Vector3(0, h * 0.78, -0.012), stem_c.lightened(0.08), 8)
	s2.rotation_degrees.x = 5.0
	var leaf_m := _blade_mesh(0.34, 0.25, 0.25, Color("2F7A44"), Color("6CC470"), 0.8)
	var leaves := [[0.26, 0.8], [0.42, 3.9], [0.16, 2.3]]
	for i in (3 if lv >= 5 else 2):
		var lf: Array = leaves[i]
		_blade(r, Vector3(0, h * float(lf[0]), 0), float(lf[1]), 40.0 + 10.0 * float(i), 0.16 + 0.35 * rad, leaf_m)
	var head := Node3D.new()
	head.position = Vector3(0, h, -0.01)
	head.rotation_degrees.x = 18.0   # the bloom faces slightly towards the viewer
	r.add_child(head)
	_ball(head, rad * 0.26, Vector3(0, -rad * 0.1, 0), Color("4E9C55"), Vector3(1.0, 0.65, 1.0))   # calyx behind the petals
	for j in rings:
		var len := rad * (1.05 - 0.2 * float(j))
		var base := col.lerp(Color("FFF4D8"), 0.55 - 0.12 * float(j))   # pale at the root, full colour at the tip
		var tip := col.darkened(0.04 * float(j)).lerp(Color.WHITE, 0.08 * float(j))
		var wd := clampf(3.4 / float(n), 0.2, 0.55) + 0.05 * float(j)
		var pm := _blade_mesh(wd, 0.22 - 0.05 * float(j), 0.35, base, tip, 0.65)
		for k in n:
			var a := TAU * (float(k) + 0.5 * float(j % 2)) / float(n)
			_blade(head, Vector3(0, 0.008 * float(j), 0), a, 28.0 + 20.0 * float(j), len, pm)
	# heart: a pollen cluster of small beads
	var core := _ball(head, rad * 0.2, Vector3(0, rad * 0.08, 0), heart.darkened(0.1), Vector3(1.0, 0.7, 1.0))
	for k in 9:
		var a := TAU * float(k) / 9.0 + 0.4
		var rr := rad * (0.14 if k < 6 else 0.05)
		var b := _ball(head, rad * 0.075, Vector3(cos(a) * rr, rad * 0.17, sin(a) * rr), heart.lightened(0.15))
		if lv >= 7:
			_emit(b, 0.9)
	if lv >= 7:
		_emit(core, 0.8)
	if lv >= 10:
		_emit(_ring(head, rad * 0.95, 0.012, Vector3(0, 0.03, 0), Color("FFD35A")), 1.5)
