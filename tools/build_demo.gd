extends SceneTree
## Rebuilds demo/ball.tscn and demo/demo.tscn. Run: godot --headless --path . -s tools/build_demo.gd

const POOL: Rect2 = Rect2(-6.0, -44.0, 12.0, 8.0) # x, z of the water.
const HOLE: Rect2 = Rect2(-8.0, -46.0, 16.0, 12.0) # Left out of the ground, and filled by the pool's stone.
const TOP: float = 3.55
const DEEP: float = 2.2

var _root: Node3D


func _init() -> void:
	_build.call_deferred()


func _build() -> void:
	_build_ball()
	_root = Node3D.new()
	_root.name = "Demo"

	var sky_look: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_look.sky_top_color = Color(0.2, 0.42, 0.72)
	sky_look.sky_horizon_color = Color(0.68, 0.8, 0.9)
	sky_look.ground_horizon_color = sky_look.sky_horizon_color
	sky_look.ground_bottom_color = Color(0.2, 0.3, 0.35)
	sky_look.sky_curve = 0.12
	var sky: Sky = Sky.new()
	sky.sky_material = sky_look
	var air: Environment = Environment.new()
	air.background_mode = Environment.BG_SKY
	air.sky = sky
	air.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	air.tonemap_white = 4.0
	air.fog_enabled = true
	air.fog_light_color = Color(0.68, 0.8, 0.9)
	air.fog_density = 0.0004
	air.fog_sky_affect = 0.0
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = air
	_add(world, "WorldEnvironment")

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.set_script(load("res://demo/demo_sun.gd"))
	sun.rotation_degrees = Vector3(-42.0, 150.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	_add(sun, "Sun")

	var ground: DemoGround = DemoGround.new()
	ground.hole = HOLE
	_add(ground, "Ground")

	var sea: NoisyWater = NoisyWater.new()
	sea.apply_preset(NoisyWater.Preset.SEA)
	sea.wave_direction = -90.0 # In towards the beach.
	sea.terrain = ground
	_add(sea, "Sea")

	_build_pool()
	_build_things()

	var player: DemoPlayer = DemoPlayer.new()
	player.position = Vector3(4.0, 3.0, -14.0)
	player.rotation_degrees.y = 180.0
	_add(player, "Player")
	var body: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	body.shape = capsule
	body.position.y = 0.9
	_add(body, "Body", player)
	var camera: Camera3D = Camera3D.new()
	camera.position.y = 1.65
	camera.rotation.x = -0.15
	camera.fov = 70.0
	camera.near = 0.05
	camera.far = 4000.0
	_add(camera, "Camera3D", player)

	var layer: CanvasLayer = CanvasLayer.new()
	_add(layer, "HUD")
	var label: Label = Label.new()
	label.set_script(load("res://demo/demo_hud.gd"))
	label.position = Vector2(12.0, 8.0)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	_add(label, "Keys", layer)

	_save(_root, "res://demo/demo.tscn")
	quit()


func _build_ball() -> void:
	var ball: RigidBody3D = RigidBody3D.new()
	ball.name = "Ball"
	ball.set_script(load("res://addons/noisy_water/noisy_water_object.gd")) # Straight on the object.
	ball.set("floats", true)
	ball.set("buoyancy", 4.0)
	ball.mass = 0.5
	ball.continuous_cd = true
	var look: MeshInstance3D = MeshInstance3D.new()
	look.name = "Look"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.25
	sphere.height = 0.5
	var stripes: GradientTexture1D = GradientTexture1D.new()
	stripes.gradient = Gradient.new()
	stripes.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	stripes.gradient.offsets = PackedFloat32Array([0.0, 0.167, 0.333, 0.5, 0.667, 0.833])
	stripes.gradient.colors = PackedColorArray([Color(0.9, 0.2, 0.15), Color.WHITE, Color(0.15, 0.4, 0.85), Color.WHITE, Color(0.95, 0.75, 0.1), Color.WHITE])
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = stripes
	material.roughness = 0.5
	sphere.material = material
	look.mesh = sphere
	ball.add_child(look)
	look.owner = ball
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "Shape"
	var round_shape: SphereShape3D = SphereShape3D.new()
	round_shape.radius = 0.25
	shape.shape = round_shape
	ball.add_child(shape)
	shape.owner = ball
	_save(ball, "res://demo/ball.tscn")


func _build_pool() -> void:
	var tile: StandardMaterial3D = _tiles(Color(0.78, 0.9, 0.93), Color(0.6, 0.76, 0.82), 2.0)
	var stone: StandardMaterial3D = _tiles(Color(0.8, 0.77, 0.7), Color(0.62, 0.59, 0.53), 1.0)
	var basin: StaticBody3D = StaticBody3D.new()
	_add(basin, "Pool")
	var bottom: float = TOP - DEEP
	_box(basin, "Floor", AABB(Vector3(HOLE.position.x, bottom - 0.4, HOLE.position.y), Vector3(HOLE.size.x, 0.4, HOLE.size.y)), tile)
	# Walls run up to the paving; its edge hangs over them a little.
	var x0: float = POOL.position.x
	var x1: float = POOL.end.x
	var z0: float = POOL.position.y
	var z1: float = POOL.end.y
	for part: Array in [["West", HOLE.position.x, x0, HOLE.position.y, HOLE.end.y], ["East", x1, HOLE.end.x, HOLE.position.y, HOLE.end.y],
			["North", x0, x1, HOLE.position.y, z0], ["South", x0, x1, z1, HOLE.end.y]]:
		var from: Vector3 = Vector3(part[1], bottom, part[3])
		_box(basin, part[0] + "Wall", AABB(from, Vector3(part[2], TOP - 0.3, part[4]) - from), tile)
		from.y = TOP - 0.3
		_box(basin, part[0] + "Paving", AABB(from, Vector3(part[2], TOP + 0.03, part[4]) - from), stone)
	for i: int in 5:
		_box(basin, "Step%d" % (i + 1), AABB(Vector3(x0, bottom, z0), Vector3(0.45 * float(5 - i), 0.38 * float(i + 1), 2.4)), tile)

	var water: NoisyWater = NoisyWater.new()
	water.apply_preset(NoisyWater.Preset.POOL)
	water.preset = NoisyWater.Preset.POOL
	water.size = POOL.size
	water.position = Vector3(POOL.get_center().x, TOP - 0.2, POOL.get_center().y)
	_add(water, "PoolWater")

	for at: Vector2 in [Vector2(-1.5, -39.0), Vector2(2.5, -41.5)]:
		var ball: Node3D = load("res://demo/ball.tscn").instantiate()
		ball.position = Vector3(at.x, TOP + 0.3, at.y)
		_add(ball, "PoolBall")


func _build_things() -> void:
	var wood: StandardMaterial3D = _tiles(Color(0.55, 0.38, 0.22), Color(0.36, 0.24, 0.13), 2.0)
	for at: Vector3 in [Vector3(8.0, 0.6, 32.0), Vector3(-3.0, 0.6, 40.0)]:
		var crate: RigidBody3D = RigidBody3D.new()
		crate.position = at
		crate.rotation_degrees.y = at.x * 9.0
		crate.mass = 60.0
		_add(crate, "Crate")
		_box(crate, "Box", AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE), wood)
		# As a child node, for objects that have a script of their own.
		var link: NoisyWaterObject = NoisyWaterObject.new()
		link.floats = true
		link.buoyancy = 1.8
		_add(link, "InWater", crate)
	var ball: Node3D = load("res://demo/ball.tscn").instantiate()
	ball.position = Vector3(3.0, 1.0, 18.0)
	_add(ball, "BeachBall")

	var rock: StandardMaterial3D = _tiles(Color(0.45, 0.42, 0.39), Color(0.34, 0.32, 0.3), 0.6)
	var rocks: StaticBody3D = StaticBody3D.new()
	_add(rocks, "Rocks")
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = 11
	for i: int in 9:
		var ball_shape: SphereMesh = SphereMesh.new()
		ball_shape.radial_segments = 9
		ball_shape.rings = 5
		ball_shape.material = rock
		var stone: MeshInstance3D = MeshInstance3D.new()
		stone.mesh = ball_shape
		var at: Vector2 = Vector2(-18.0 + dice.randf_range(-7.0, 7.0), 20.0 + dice.randf_range(-7.0, 7.0))
		var ground: DemoGround = _root.get_node("Ground")
		stone.position = Vector3(at.x, ground.get_height(at.x, at.y) + 0.2, at.y)
		stone.scale = Vector3(dice.randf_range(1.2, 3.2), dice.randf_range(1.0, 2.2), dice.randf_range(1.2, 3.2))
		stone.rotation_degrees = Vector3(dice.randf_range(-20.0, 20.0), dice.randf_range(0.0, 360.0), dice.randf_range(-20.0, 20.0))
		_add(stone, "Rock", rocks)
		var shape: CollisionShape3D = CollisionShape3D.new()
		var points: PackedVector3Array = ball_shape.get_faces()
		for p: int in points.size():
			points[p] = stone.transform.basis * points[p]
		var hull: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		hull.points = points
		shape.shape = hull
		shape.position = stone.position
		_add(shape, "RockShape", rocks)


func _tiles(colour: Color, line: Color, per_metre: float) -> StandardMaterial3D:
	var image: Image = Image.create_empty(64, 64, true, Image.FORMAT_RGB8)
	image.fill(colour)
	image.fill_rect(Rect2i(0, 0, 64, 3), line)
	image.fill_rect(Rect2i(0, 0, 3, 64), line)
	image.generate_mipmaps()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_triplanar = true
	material.uv1_world_triplanar = colour.b > 0.6 # Loose things carry their pattern with them.
	material.uv1_scale = Vector3.ONE * per_metre
	material.roughness = 0.8
	return material


func _box(body: Node3D, title: String, box: AABB, material: Material) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box.size
	mesh.material = material
	var look: MeshInstance3D = MeshInstance3D.new()
	look.mesh = mesh
	look.position = box.get_center()
	_add(look, title, body)
	var solid: BoxShape3D = BoxShape3D.new()
	solid.size = box.size
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = solid
	shape.position = box.get_center()
	_add(shape, title + "Shape", body)


func _add(node: Node, title: String, parent: Node = null) -> void:
	node.name = title
	(parent if parent != null else _root).add_child(node, true)
	node.owner = _root


func _save(root_node: Node, path: String) -> void:
	var scene: PackedScene = PackedScene.new()
	var packed: int = scene.pack(root_node)
	print(path, " pack: ", packed, " save: ", ResourceSaver.save(scene, path))
	root_node.free()
