@tool
class_name NoisyWater
extends Node3D
## Water: a sea to the horizon, or a rectangle such as a pool. Works in every renderer, a web browser included.
##
## Add the node, choose a preset, and set the height with the node's own Y position. Point terrain at a node with
## get_height(x, z), such as a NoiseTerrain, and the waves run up its beaches. For ripples round an object, give it
## noisy_water_object.gd.

## The camera went under the surface, or came back up. For muffling sound, for example.
signal camera_submerged(under: bool)

enum Preset { SEA, POOL } ## Lake and stream are to follow; keep the numbers of these two.
enum Reflections { AUTO, ON, OFF }

const GROUP: StringName = &"noisy_water"
const OBJECT_GROUP: StringName = &"noisy_water_objects"

## What each preset sets. Anything not listed keeps its value.
const PRESETS: Dictionary[Preset, Dictionary] = {
	Preset.SEA: {
		"endless": true, "wave_height": 0.5, "wave_length": 36.0, "wave_spread": 40.0, "choppiness": 0.5,
		"shore_waves": 0.45, "foam": 1.0, "edge_foam": 0.22,
		"tint": Color(0.42, 0.8, 0.78), "clarity": 5.0, "deep_color": Color(0.03, 0.2, 0.27),
		"detail_strength": 0.4, "detail_size": 6.0, "refraction": 0.35, "caustics": 0.5,
		"underwater_color": Color(0.1, 0.42, 0.48), "visibility": 18.0, "dim_depth": 12.0,
	},
	Preset.POOL: {
		"endless": false, "wave_height": 0.0, "wave_length": 4.0, "wave_spread": 90.0, "choppiness": 0.2,
		"shore_waves": 0.0, "foam": 0.6, "edge_foam": 0.0,
		"tint": Color(0.6, 0.9, 0.95), "clarity": 6.0, "deep_color": Color(0.05, 0.38, 0.48),
		"detail_strength": 0.13, "detail_size": 2.5, "refraction": 0.25, "caustics": 0.6,
		"underwater_color": Color(0.3, 0.7, 0.8), "visibility": 35.0, "dim_depth": 14.0,
	},
}

## Choosing one in the inspector sets the look below, which you can then change. From code, call apply_preset().
@export var preset: Preset = Preset.SEA:
	set(value):
		preset = value
		if is_inside_tree() and is_node_ready():
			apply_preset(value)

@export_group("Shape")
## Reaches the horizon and follows the camera. Off: a rectangle of the size below, round this node.
@export var endless: bool = true:
	set(value):
		endless = value
		_shape_changed = true
## Metres along x and z, when not endless.
@export var size: Vector2 = Vector2(10.0, 5.0):
	set(value):
		size = value.max(Vector2(0.1, 0.1))
		_shape_changed = true

@export_group("Ground")
## A NoiseTerrain, or any node with a get_height(x, z) method. Gives waves that run up the beach and fade in shallow
## water. A NoiseTerrain's own water is turned off, and moves of its origin are followed. Empty is fine: any
## ground still gets foam at its edge. In the editor, the waves only follow terrains whose script is a @tool.
@export var terrain: Node3D:
	set(value):
		terrain = value
		_ground_changed = true
## Fill at the terrain's own sea_level. Off: at the height of this node.
@export var use_terrain_sea_level: bool = true:
	set(value):
		use_terrain_sea_level = value
		_ground_changed = true
## Without a terrain: find the ground by its collision shapes, with rays from above. Read once, as the camera comes near.
@export var read_colliders: bool = false:
	set(value):
		read_colliders = value
		_ground_changed = true
@export_flags_3d_physics var collider_mask: int = 1

@export_group("Waves")
## Metres from trough to crest of the larger swells.
@export_range(0.0, 3.0, 0.01, "or_greater") var wave_height: float = 0.5:
	set(value):
		wave_height = value
		_look_changed = true
## Metres from crest to crest of the longest swell.
@export_range(1.0, 200.0, 0.1, "or_greater") var wave_length: float = 36.0:
	set(value):
		wave_length = value
		_look_changed = true
## Where swells travel to, in degrees: 0 = +x, 90 = +z.
@export_range(-180.0, 180.0, 1.0) var wave_direction: float = 90.0:
	set(value):
		wave_direction = value
		_look_changed = true
## How far, in degrees, the smaller swells stray from that direction.
@export_range(0.0, 180.0, 1.0) var wave_spread: float = 40.0:
	set(value):
		wave_spread = value
		_look_changed = true
## 0 = round waves, 1 = narrow crests and wide troughs.
@export_range(0.0, 1.0) var choppiness: float = 0.5:
	set(value):
		choppiness = value
		_look_changed = true
@export_range(0.0, 3.0) var wave_speed: float = 1.0:
	set(value):
		wave_speed = value
		_look_changed = true

@export_group("Shore")
## Height in metres of the waves that roll into the beach. Needs a terrain (or read_colliders). 0 = none.
@export_range(0.0, 2.0, 0.01, "or_greater") var shore_waves: float = 0.45:
	set(value):
		shore_waves = value
		_look_changed = true
## Seconds from one wave to the next. The water also runs further up the beach when this is longer.
@export_range(2.0, 20.0, 0.1) var shore_period: float = 7.0:
	set(value):
		shore_period = value
		_look_changed = true
## Water depth, in metres, where these waves begin.
@export_range(0.5, 10.0, 0.1) var shore_depth: float = 3.2:
	set(value):
		shore_depth = value
		_look_changed = true
@export_range(0.0, 2.0) var foam: float = 1.0:
	set(value):
		foam = value
		_look_changed = true
## Depth, in metres, up to which froth lies along everything the water touches. 0 = none.
@export_range(0.0, 2.0, 0.01) var edge_foam: float = 0.22:
	set(value):
		edge_foam = value
		_look_changed = true

@export_group("Look")
## What something white looks like through clarity metres of water.
@export_color_no_alpha var tint: Color = Color(0.42, 0.8, 0.78):
	set(value):
		tint = value
		_look_changed = true
@export_range(0.2, 50.0, 0.1, "or_greater") var clarity: float = 5.0:
	set(value):
		clarity = value
		_look_changed = true
## The water's own colour where it is too deep to see the ground.
@export_color_no_alpha var deep_color: Color = Color(0.03, 0.2, 0.27):
	set(value):
		deep_color = value
		_look_changed = true
## The small waves that only show in reflections.
@export_range(0.0, 1.5) var detail_strength: float = 0.4:
	set(value):
		detail_strength = value
		_look_changed = true
## Metres across one patch of small waves.
@export_range(0.5, 50.0, 0.1) var detail_size: float = 6.0:
	set(value):
		detail_size = value
		_look_changed = true
@export_range(0.0, 1.0) var roughness: float = 0.05:
	set(value):
		roughness = value
		_look_changed = true
## How much the view through the surface is bent.
@export_range(0.0, 1.0) var refraction: float = 0.35:
	set(value):
		refraction = value
		_look_changed = true
## Dancing lines of light on the ground under water.
@export_range(0.0, 2.0) var caustics: float = 0.5:
	set(value):
		caustics = value
		_look_changed = true
## Mirrors what is on the screen, as well as the sky. The dearest part of the water, so AUTO leaves it off in a browser
## and on phones.
@export var reflections: Reflections = Reflections.AUTO:
	set(value):
		reflections = value
		_look_changed = true

@export_group("Ripples")
## Ripples round objects that have noisy_water_object.gd. Costs nothing while nothing moves in the water.
@export var ripples: bool = true
## Metres round the camera that have ripples. A pool smaller than this is covered whole.
@export_range(8.0, 128.0, 1.0) var ripple_area: float = 32.0
## Grid squares along that length. More is sharper.
@export_range(64, 512, 1) var ripple_grid: int = 256
## Metres per second.
@export_range(0.2, 5.0, 0.05) var ripple_speed: float = 1.6

@export_group("Underwater")
## Haze and dimming while the camera is under the surface.
@export var underwater: bool = true
@export_color_no_alpha var underwater_color: Color = Color(0.1, 0.42, 0.48):
	set(value):
		underwater_color = value
		_look_changed = true
## Metres you can see under water.
@export_range(1.0, 200.0, 0.5, "or_greater") var visibility: float = 18.0:
	set(value):
		visibility = value
		_look_changed = true
## Metres down until about a third of the light is left.
@export_range(0.5, 200.0, 0.5, "or_greater") var dim_depth: float = 12.0:
	set(value):
		dim_depth = value
		_look_changed = true

const _SEGMENTS: int = 224 # Mesh points round one ring of the endless surface.
const _REACH: float = 40000.0 # Metres to its edge.
const _BEACH_SLOPE: float = 0.06 # The beach that shore waves are timed for.
const _DRAWN_EARLY: int = -100 # Before other see-through things (spray, smoke), which it would otherwise paint over.
const _DRAWN_LATE: int = 100 # Underwater haze goes over every other see-through thing.
const _FAR_BUDGET: int = 500 # Microseconds a frame for reading the ground.
const _NEAR_BUDGET: int = 1000
const _START_BUDGET: int = 3000

static var _detail_texture: NoiseTexture2D
static var _lace_texture: NoiseTexture2D

var _waves: NoisyWaterWaves = NoisyWaterWaves.new()
var _surface: MeshInstance3D
var _material: ShaderMaterial
var _haze: MeshInstance3D
var _haze_material: ShaderMaterial
var _near: NoisyWaterGroundMap
var _far: NoisyWaterGroundMap
var _ripples: NoisyWaterRipples
var _clock: float = 0.0
var _origin_x: float = 0.0 # Scene to world position, as moved by the terrain's floating origin.
var _origin_z: float = 0.0
var _read_level: float = 0.0 # The level the ground maps were read for.
var _shape_changed: bool = true
var _ground_changed: bool = true
var _look_changed: bool = true
var _under: bool = false
var _hooked: Node3D
var _uncut: Object # A copy of the terrain's settings without canyons (see _read_terrain()).
var _tone: Vector3 = Vector3(-1.0, 0.0, 0.0)


func _ready() -> void:
	add_to_group(GROUP)
	process_priority = 1000 # After the camera and the terrain have moved.
	_waves.depth_at = get_water_depth
	_material = ShaderMaterial.new()
	_material.shader = preload("shaders/water.gdshader")
	_material.render_priority = _DRAWN_EARLY
	_material.set_shader_parameter("detail_normal", _get_detail_texture())
	_material.set_shader_parameter("lace", _get_lace_texture())
	_surface = MeshInstance3D.new()
	_surface.material_override = _material
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_surface, false, Node.INTERNAL_MODE_BACK)
	if not Engine.is_editor_hint():
		_make_haze()
	_update_changes()


func _process(delta: float) -> void:
	_clock += delta
	_update(delta)


## Sets the look of a preset. Every setting it touches can be changed afterwards.
func apply_preset(which: Preset) -> void:
	if preset != which:
		preset = which # Comes back here through the setter once the node is in the scene.
		if is_inside_tree() and is_node_ready():
			return
	var values: Dictionary = PRESETS[which]
	for key: String in values:
		set(key, values[key])
	notify_property_list_changed()


## Scene height of the water without waves.
func get_level() -> float:
	if use_terrain_sea_level and terrain != null:
		var settings: Variant = terrain.get("settings")
		if settings is Object:
			var level: Variant = settings.get("sea_level")
			if level is float:
				return level
	return global_position.y


## Scene height of the water at a position, waves included. Ripples are not: those are only known to the graphics card.
func get_water_height(at: Vector3) -> float:
	return get_level() + _waves.height(at.x, at.z)


func is_under_water(at: Vector3) -> bool:
	return covers(at) and at.y < get_water_height(at)


## True if this water lies over or under a position.
func covers(at: Vector3) -> bool:
	if endless:
		return true
	var local: Vector3 = to_local(at)
	return absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.y * 0.5


## Metres of water without waves over the ground at scene x and z, below 0 on land. Without a terrain it is always deep.
func get_water_depth(x: float, z: float) -> float:
	var depth: float = 60.0
	if _far != null and _far.ready:
		depth = lerpf(depth, _far.depth(x + _origin_x, z + _origin_z), _map_weight(_far, x, z))
	if _near != null and _near.ready:
		depth = lerpf(depth, _near.depth(x + _origin_x, z + _origin_z), _map_weight(_near, x, z))
	return depth


## Reads the ground again. Call it after changing the terrain's shape.
func refresh_ground() -> void:
	_ground_changed = true


## A splash, for something without a noisy_water_object.gd such as a bullet or a raindrop. strength: metres the water is pushed down.
func add_ripple(at: Vector3, radius: float = 0.3, strength: float = 0.05) -> void:
	if _ripples != null:
		var spot: Vector2 = Vector2(at.x, at.z)
		_ripples.push(spot, 0.0, spot, strength, radius)


## The water at a position: a rectangle there, or else the endless one. Null if there is none.
static func find_at(tree: SceneTree, at: Vector3) -> NoisyWater:
	var found: NoisyWater = null
	for node: Node in tree.get_nodes_in_group(GROUP):
		var water: NoisyWater = node as NoisyWater
		if water == null or not water.is_visible_in_tree() or not water.covers(at):
			continue
		if found == null or (found.endless and not water.endless):
			found = water
	return found


# ---------------------------------------------------------------- per frame

func _update(delta: float) -> void:
	_update_changes()
	var camera: Camera3D = _get_camera()
	var eye: Vector3 = camera.global_position if camera != null else global_position
	var level: float = get_level()
	var origin: Vector2 = Vector2(_origin_x, _origin_z)
	_waves.set_time(_clock, origin)
	_surface.global_transform = Transform3D(Basis.IDENTITY, Vector3(eye.x, level, eye.z)) if endless \
			else Transform3D(global_basis.orthonormalized(), Vector3(global_position.x, level, global_position.z))
	_update_ground(eye, level)
	_material.set_shader_parameter("waves", _waves.waves)
	_material.set_shader_parameter("shore", _waves.shore)
	_material.set_shader_parameter("world_wrap", _waves.world_wrap)
	var drift: Vector4 = Vector4(fposmod(_clock * 0.021, 1.0), fposmod(_clock * 0.034, 1.0), fposmod(_clock * 0.043, 1.0), fposmod(_clock * 0.031, 1.0))
	_material.set_shader_parameter("surface_time", drift)
	if _haze_material != null:
		_haze_material.set_shader_parameter("surface_time", drift)
		_haze_material.set_shader_parameter("world_wrap", _waves.world_wrap)
	_update_ripples(eye, level, delta)
	_update_haze(camera, level)


func _update_changes() -> void:
	if _shape_changed:
		_shape_changed = false
		_surface.mesh = _make_endless_mesh() if endless else _make_flat_mesh()
		_surface.custom_aabb = AABB(Vector3(-_REACH, -20.0, -_REACH), Vector3(_REACH * 2.0, 40.0, _REACH * 2.0)) if endless \
				else AABB(Vector3(-size.x * 0.5, -5.0, -size.y * 0.5), Vector3(size.x, 10.0, size.y))
		_material.set_shader_parameter("endless", endless)
		if _ripples != null:
			_ripples.queue_free()
			_ripples = null
	if _ground_changed:
		_ground_changed = false
		_connect_ground()
	if _look_changed:
		_look_changed = false
		_waves.set_swell(wave_height, wave_length, wave_direction, wave_spread, choppiness, wave_speed)
		_waves.set_shore(shore_waves, shore_period, shore_depth, _BEACH_SLOPE)
		_material.set_shader_parameter("swash_reach", _waves.swash_reach)
		_material.set_shader_parameter("wave_sharpness", _waves.sharpness)
		for key: String in ["tint", "clarity", "deep_color", "underwater_color", "detail_strength", "refraction",
				"caustics", "foam", "edge_foam"]:
			_material.set_shader_parameter(key, get(key))
		_material.set_shader_parameter("surface_roughness", roughness)
		# Rounded, so the pattern fits where the world position wraps.
		_material.set_shader_parameter("detail_size", NoisyWaterWaves.WRAP / (maxf(roundf(NoisyWaterWaves.WRAP / detail_size / 8.0), 1.0) * 8.0))
		_material.set_shader_parameter("reflect_scene", reflections == Reflections.ON
				or (reflections == Reflections.AUTO and not OS.has_feature("web") and not OS.has_feature("mobile")))
		if _haze_material != null:
			for key: String in ["underwater_color", "visibility", "dim_depth", "caustics"]:
				_haze_material.set_shader_parameter(key, get(key))


func _get_camera() -> Camera3D:
	if Engine.is_editor_hint():
		# By name, because exported games do not know EditorInterface.
		return Engine.get_singleton(&"EditorInterface").get_editor_viewport_3d(0).get_camera_3d()
	return get_viewport().get_camera_3d()


func _update_ripples(eye: Vector3, level: float, delta: float) -> void:
	if not ripples or Engine.is_editor_hint():
		_material.set_shader_parameter("ripples_on", false)
		return
	var turned: Rect2 = Transform2D(-global_rotation.y, Vector2.ZERO) * Rect2(-size * 0.5, size)
	var whole: bool = not endless and maxf(turned.size.x, turned.size.y) <= ripple_area
	if _ripples == null:
		_ripples = NoisyWaterRipples.new()
		var square_on: bool = absf(sin(global_rotation.y * 2.0)) < 0.01
		_ripples.setup(turned.size if whole else Vector2(ripple_area, ripple_area), ripple_grid, whole and square_on)
		add_child(_ripples, false, Node.INTERNAL_MODE_BACK)
		_material.set_shader_parameter("ripple_texture", _ripples.get_texture())
		_material.set_shader_parameter("ripple_edge_fade", not whole)
	if not _ripples.is_due(delta):
		return
	_ripples.wave_speed = ripple_speed
	var centre: Vector2 = Vector2(global_position.x, global_position.z) if whole else Vector2(eye.x, eye.z)
	var objects: Array[NoisyWaterObject] = []
	for node: Node in get_tree().get_nodes_in_group(OBJECT_GROUP):
		var object: NoisyWaterObject = node as NoisyWaterObject
		if object != null and object.current_water() == self and object.ripple_strength > 0.0:
			objects.append(object)
	if objects.size() * 2 > NoisyWaterRipples.MOST_PUSHES:
		# More than fit in one step: the nearest go first.
		objects.sort_custom(func(a: NoisyWaterObject, b: NoisyWaterObject) -> bool:
			return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
	for object: NoisyWaterObject in objects:
		var at: Vector3 = object.global_position
		if whole or maxf(absf(at.x - eye.x), absf(at.z - eye.z)) < ripple_area * 0.5:
			object.push_ripples(_ripples, level + _waves.height(at.x, at.z))
	_ripples.advance(centre, Vector2(_origin_x, _origin_z))
	_material.set_shader_parameter("ripples_on", not _ripples.is_asleep())
	_material.set_shader_parameter("ripple_area", Vector4(_ripples.area.position.x, _ripples.area.position.y, _ripples.area.size.x, _ripples.area.size.y))


func _update_haze(camera: Camera3D, level: float) -> void:
	if _haze == null or camera == null:
		return
	_update_tone(camera)
	var eye: Vector3 = camera.global_position
	var near: bool = underwater and covers(eye) and eye.y < level + _waves.highest() + camera.near * 2.0
	_haze.visible = near
	var under: bool = false
	if near:
		const STEP: float = 0.25
		var here: float = level + _waves.height(eye.x, eye.z)
		_haze.global_position = eye
		_haze_material.set_shader_parameter("surface_here", Vector3(here, (level + _waves.height(eye.x + STEP, eye.z) - here) / STEP,
				(level + _waves.height(eye.x, eye.z + STEP) - here) / STEP))
		under = eye.y < here
	if under != _under:
		_under = under
		camera_submerged.emit(under)


## Compatibility shows the water a screen that already went through the tonemapper: tells the shaders which one to undo.
func _update_tone(camera: Camera3D) -> void:
	var tone: Vector3 = Vector3(0.0, 1.0, 1.0)
	var environment: Environment = camera.environment
	if environment == null:
		environment = camera.get_world_3d().environment
	if environment != null and not environment.glow_enabled and not environment.adjustment_enabled:
		match environment.tonemap_mode:
			Environment.TONE_MAPPER_REINHARDT:
				tone = Vector3(1.0, environment.tonemap_exposure, environment.tonemap_white)
			Environment.TONE_MAPPER_FILMIC:
				tone = Vector3(2.0, environment.tonemap_exposure, environment.tonemap_white)
	if tone != _tone:
		_tone = tone
		_material.set_shader_parameter("screen_tone", tone)


# ---------------------------------------------------------------- ground

func _connect_ground() -> void:
	if is_instance_valid(_hooked) and _hooked.has_signal(&"origin_shifted") and _hooked.is_connected(&"origin_shifted", _on_origin_shifted):
		_hooked.disconnect(&"origin_shifted", _on_origin_shifted)
	_hooked = terrain
	_near = null
	_far = null
	_uncut = null
	_material.set_shader_parameter("ground_near_area", Vector4.ZERO)
	_material.set_shader_parameter("ground_far_area", Vector4.ZERO)
	_material.set_shader_parameter("dry_holes", false)
	if Engine.is_editor_hint():
		# Most terrains only work while the game runs. One with a @tool script can be read here too.
		if terrain == null or not terrain.has_method(&"get_height") or not (terrain.get_script() as Script).is_tool():
			return
	elif terrain != null:
		if not terrain.has_method(&"get_height"):
			push_warning("%s: terrain has no get_height(x, z), so the water cannot read its ground." % get_path())
			return
		if terrain.has_signal(&"origin_shifted"):
			terrain.connect(&"origin_shifted", _on_origin_shifted)
		if terrain.has_method(&"get_origin"):
			var origin: Vector2 = terrain.call(&"get_origin")
			_origin_x = origin.x
			_origin_z = origin.y
		if terrain.get("water") is bool:
			terrain.set("water", false)
			var sheet: Variant = terrain.get("_water_node") # Made already, if this node came later than the terrain.
			if sheet is Node3D:
				(sheet as Node3D).hide()
	elif not read_colliders:
		return
	var read: Callable = _read_terrain if terrain != null else _read_colliders
	_near = NoisyWaterGroundMap.new(2.0, read)
	_far = NoisyWaterGroundMap.new(64.0, read)
	_material.set_shader_parameter("ground_near", _near.texture)
	_material.set_shader_parameter("ground_far", _far.texture)


func _update_ground(eye: Vector3, level: float) -> void:
	if _near == null or not _is_ground_ready():
		return
	if not is_equal_approx(level, _read_level):
		_read_level = level
		_near.refresh()
		_far.refresh()
	_find_dry_holes(level)
	_far.follow(eye.x + _origin_x, eye.z + _origin_z, _FAR_BUDGET if _far.ready else _START_BUDGET)
	_near.follow(eye.x + _origin_x, eye.z + _origin_z, _NEAR_BUDGET if _near.ready else _START_BUDGET)
	_material.set_shader_parameter("ground_far_area", _area_of(_far))
	_material.set_shader_parameter("ground_near_area", _area_of(_near))


func _area_of(map: NoisyWaterGroundMap) -> Vector4:
	var centre: Vector2 = map.centre()
	return Vector4(centre.x - _origin_x, centre.y - _origin_z, map.size(), 1.0 if map.ready else 0.0)


## As ground_weight() in waves.gdshaderinc.
func _map_weight(map: NoisyWaterGroundMap, x: float, z: float) -> float:
	var centre: Vector2 = map.centre()
	var away: float = maxf(absf(x + _origin_x - centre.x), absf(z + _origin_z - centre.y)) / map.size()
	return 1.0 - smoothstep(0.38, 0.46, away)


## A NoiseTerrain can be asked for heights once its noises are prepared, which is when its second stage starts.
func _is_ground_ready() -> bool:
	if terrain == null:
		return true
	var stage: Variant = terrain.get("start_stage")
	return not (stage is int) or stage >= 2


## A NoiseTerrain keeps its canyon floors a few metres above its sea level, and dry. Filled higher than that, they
## would flood, so there the map is given the height of the land they are cut into, and the shader leaves the water out.
func _find_dry_holes(level: float) -> void:
	if _uncut != null or terrain == null:
		return
	var settings: Variant = terrain.get("settings")
	if not (settings is Object) or not settings.has_method(&"thread_copy") or not (settings.get("canyon_strength") is float):
		return
	if float(settings.get("canyon_strength")) <= 0.0 or level <= float(settings.get("sea_level")):
		return
	_uncut = settings.call(&"thread_copy")
	_uncut.set("canyon_strength", 0.0)
	_near.refresh()
	_far.refresh()
	_material.set_shader_parameter("dry_holes", true)


func _read_terrain(world_x: float, world_z: float) -> float:
	var ground: float = terrain.call(&"get_height", world_x - _origin_x, world_z - _origin_z)
	if _uncut != null and ground < _read_level:
		var uncut: float = _uncut.call(&"height", world_x, world_z)
		if uncut > _read_level:
			ground = maxf(uncut, _read_level + 4.0)
	return _read_level - ground


func _read_colliders(world_x: float, world_z: float) -> float:
	var from: Vector3 = Vector3(world_x - _origin_x, _read_level + NoisyWaterGroundMap.MOST, world_z - _origin_z)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * NoisyWaterGroundMap.MOST * 2.0, collider_mask)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return NoisyWaterGroundMap.MOST
	return _read_level - (hit.position as Vector3).y


func _on_origin_shifted(offset: Vector3) -> void:
	_origin_x += offset.x
	_origin_z += offset.z
	for node: Node in get_tree().get_nodes_in_group(OBJECT_GROUP):
		var object: NoisyWaterObject = node as NoisyWaterObject
		if object != null and object.current_water() == self:
			object.shift_ripples(Vector2(offset.x, offset.z))
	_update(0.0) # The camera has just been moved: not one frame at the old place.


# ---------------------------------------------------------------- making things

## Rings round the camera, each a little wider than the last, so squares stay square from centimetres to kilometres.
func _make_endless_mesh() -> ArrayMesh:
	var growth: float = 1.0 + TAU / float(_SEGMENTS)
	var points: PackedVector3Array = PackedVector3Array([Vector3.ZERO])
	var indices: PackedInt32Array = PackedInt32Array()
	var radius: float = 0.4
	var ring: int = 0
	while true:
		for i: int in _SEGMENTS:
			var angle: float = TAU * float(i) / float(_SEGMENTS)
			points.append(Vector3(cos(angle) * radius, 0.0, sin(angle) * radius))
		for i: int in _SEGMENTS:
			var next: int = (i + 1) % _SEGMENTS
			var a: int = 1 + ring * _SEGMENTS + i
			var b: int = 1 + ring * _SEGMENTS + next
			if ring == 0:
				indices.append_array(PackedInt32Array([0, a, b]))
			else:
				indices.append_array(PackedInt32Array([a - _SEGMENTS, a, b, a - _SEGMENTS, b, b - _SEGMENTS]))
		if radius >= _REACH:
			break
		# Past a kilometre there are no waves to bend, so the rings can be far apart.
		radius = minf(radius * (growth if radius < 1000.0 else 1.5), _REACH)
		ring += 1
	return _build_mesh(points, indices)


func _make_flat_mesh() -> ArrayMesh:
	var square: float = maxf(0.12, maxf(size.x, size.y) / 200.0)
	var nx: int = maxi(ceili(size.x / square), 1)
	var nz: int = maxi(ceili(size.y / square), 1)
	var points: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for j: int in nz + 1:
		for i: int in nx + 1:
			points.append(Vector3((float(i) / float(nx) - 0.5) * size.x, 0.0, (float(j) / float(nz) - 0.5) * size.y))
	for j: int in nz:
		for i: int in nx:
			var a: int = j * (nx + 1) + i
			var c: int = a + nx + 1
			indices.append_array(PackedInt32Array([a, a + 1, c + 1, a, c + 1, c]))
	return _build_mesh(points, indices)


func _build_mesh(points: PackedVector3Array, indices: PackedInt32Array) -> ArrayMesh:
	var normals: PackedVector3Array = PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _make_haze() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_haze_material = ShaderMaterial.new()
	_haze_material.shader = preload("shaders/underwater.gdshader")
	_haze_material.render_priority = _DRAWN_LATE
	_haze_material.set_shader_parameter("lace", _get_lace_texture())
	_haze = MeshInstance3D.new()
	_haze.mesh = quad
	_haze.material_override = _haze_material
	_haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_haze.custom_aabb = AABB(Vector3(-1000.0, -1000.0, -1000.0), Vector3(2000.0, 2000.0, 2000.0)) # Always in view.
	_haze.visible = false
	add_child(_haze, false, Node.INTERNAL_MODE_BACK)


## Small waves, shared by every water in the game.
static func _get_detail_texture() -> NoiseTexture2D:
	if _detail_texture == null:
		var noise: FastNoiseLite = FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.02
		noise.fractal_octaves = 4
		_detail_texture = _make_texture(noise)
		_detail_texture.as_normal_map = true
		_detail_texture.bump_strength = 6.0
	return _detail_texture


## A net of thin bright lines, for foam and for light on the ground under water.
static func _get_lace_texture() -> NoiseTexture2D:
	if _lace_texture == null:
		var noise: FastNoiseLite = FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		noise.frequency = 0.035
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 12.0
		noise.domain_warp_frequency = 0.02
		noise.domain_warp_fractal_type = FastNoiseLite.DOMAIN_WARP_FRACTAL_NONE
		_lace_texture = _make_texture(noise)
		_lace_texture.invert = true
	return _lace_texture


static func _make_texture(noise: FastNoiseLite) -> NoiseTexture2D:
	var texture: NoiseTexture2D = NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.generate_mipmaps = true
	texture.noise = noise
	return texture
