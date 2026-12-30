extends SceneTree
## Checks what can be checked without a screen. Fails with an exit code.
## Run: godot --headless --path . --fixed-fps 60 -s tools/water_test.gd

const LEVEL: float = 5.0


## Stands in for a NoiseTerrain: its own water, a sea level, start-up stages, canyons and a moving origin.
class FakeSettings:
	extends Resource
	var sea_level: float = LEVEL
	var tide: float = 0.0
	var canyon_strength: float = 1.0

	func height(x: float, z: float) -> float:
		var h: float = LEVEL - 20.0 + (x + z * 0.5) * 0.05 + 3.0 * sin(x * 0.02)
		if canyon_strength > 0.0 and absf(x - 900.0) < 60.0:
			h = minf(h, LEVEL + 7.0)
		return h

	func thread_copy() -> FakeSettings:
		var copy: FakeSettings = FakeSettings.new()
		copy.sea_level = sea_level
		copy.tide = tide
		copy.canyon_strength = canyon_strength
		return copy


class FakeTerrain:
	extends Node3D
	signal origin_shifted(offset: Vector3)
	var settings: FakeSettings = FakeSettings.new()
	var water: bool = true
	var start_stage: int = 1
	var origin: Vector2 = Vector2.ZERO
	var asked_early: bool = false

	func get_height(x: float, z: float) -> float:
		asked_early = asked_early or start_stage < 2
		return settings.height(x + origin.x, z + origin.y)

	func get_origin() -> Vector2:
		return origin

	func shift(offset: Vector3, camera: Camera3D) -> void:
		origin += Vector2(offset.x, offset.z)
		camera.global_position -= offset
		origin_shifted.emit(offset)


## As a NoiseTerrain does it: the sheet of water is made some time after the start, and only if water is on.
class SheetTerrain:
	extends FakeTerrain
	var _water_node: MeshInstance3D

	func make_water() -> void:
		if water:
			_water_node = MeshInstance3D.new()
			add_child(_water_node)


var _failed: int = 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_terrain()
	await _test_own_water()
	await _test_found_terrain()
	await _test_beach()
	await _test_floating()
	await _test_colliders()
	_test_finding()
	_test_presets()
	await _test_warnings()
	print("water_test: ", "all passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))


func _check(ok: bool, what: String) -> void:
	print("  ok    " if ok else "  FAILED ", what)
	if not ok:
		_failed += 1


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _test_terrain() -> void:
	print("Terrain")
	var camera: Camera3D = Camera3D.new()
	root.add_child(camera)
	camera.global_position = Vector3(-300.0, 20.0, 40.0)
	camera.make_current()
	var terrain: FakeTerrain = FakeTerrain.new()
	root.add_child(terrain)
	var sea: NoisyWater = NoisyWater.new()
	sea.terrain = terrain
	root.add_child(sea)
	await _frames(5)
	_check(not terrain.water, "the terrain's own water is turned off")
	_check(not terrain.asked_early, "no heights are asked for before the terrain is ready")
	_check(is_equal_approx(sea.get_level(), LEVEL), "the level is the terrain's sea level")
	terrain.start_stage = 3
	await _wait_for_ground(sea)
	_check(_worst_depth(sea, terrain, camera) < 0.05, "depths match the ground (%.3f m off at most)" % _worst_depth(sea, terrain, camera))

	for i: int in 400: # A walk that turns often, over the edges of the map several times.
		camera.global_position += Vector3(3.0 * cos(float(i) * 0.05) + 1.0, 0.0, -2.0 * sin(float(i) * 0.11) - 0.7)
		await process_frame
	await _frames(10)
	_check(_worst_depth(sea, terrain, camera) < 0.05, "and still do after moving (%.3f m)" % _worst_depth(sea, terrain, camera))

	var at: Vector3 = camera.global_position + Vector3(12.0, 0.0, 7.0)
	var before: PackedFloat32Array = PackedFloat32Array()
	for i: int in 30:
		before.append(sea.get_water_height(at + Vector3(float(i) * 4.0, 0.0, float(i))))
	var offset: Vector3 = Vector3(4096.0, 0.0, -8192.0)
	terrain.shift(offset, camera)
	var worst: float = 0.0
	for i: int in 30:
		worst = maxf(worst, absf(before[i] - sea.get_water_height(at - offset + Vector3(float(i) * 4.0, 0.0, float(i)))))
	_check(worst < 0.01, "waves stay in place when the origin moves (%.4f m)" % worst)
	_check(sea._near.ready, "and the ground is not read again")

	for i: int in 120: # Two seconds of a tide that comes in.
		terrain.settings.tide = float(i) * 0.01
		await process_frame
	await _frames(2)
	_check(is_equal_approx(sea.get_level(), LEVEL + terrain.settings.tide), "the level follows the tide")
	_check(sea._near.ready and _worst_depth(sea, terrain, camera) < 0.05, "and the depths too, without reading the ground again (%.3f m)" % _worst_depth(sea, terrain, camera))
	terrain.settings.tide = 0.0
	await _frames(2)

	camera.global_position = Vector3(900.0 - terrain.origin.x, 40.0, -terrain.origin.y)
	sea.use_terrain_sea_level = false
	sea.global_position.y = LEVEL + 12.0
	await _wait_for_ground(sea)
	_check(is_equal_approx(sea.get_level(), LEVEL + 12.0), "another height can be chosen")
	_check(sea.get_water_depth(900.0 - terrain.origin.x, -terrain.origin.y) < -1.5, "a canyon below that height stays dry")
	_check(sea.get_water_depth(820.0 - terrain.origin.x - 350.0, -terrain.origin.y) > 0.0, "but the sea does not")
	for node: Node in [sea, terrain, camera]:
		node.free()


func _test_own_water() -> void:
	print("The terrain's own water")
	var terrain: SheetTerrain = SheetTerrain.new()
	root.add_child(terrain)
	var sea: NoisyWater = NoisyWater.new()
	sea.terrain = terrain
	root.add_child(sea)
	await _frames(3)
	terrain.make_water()
	await _frames(2)
	_check(terrain.water and not terrain._water_node.visible, "is hidden, once it has been made")
	sea.hide()
	_check(terrain._water_node.visible, "comes back at once when the node is hidden")
	sea.show()
	_check(not terrain._water_node.visible, "and goes when it is shown")
	var other: NoisyWater = NoisyWater.new()
	other.terrain = terrain
	root.add_child(other)
	await _frames(2)
	sea.hide()
	await _frames(2)
	_check(not terrain._water_node.visible, "stays hidden while another NoisyWater is there")
	other.free()
	_check(terrain._water_node.visible, "and comes back when that is removed")
	sea.show()
	sea.terrain = null
	await _frames(2)
	_check(terrain._water_node.visible, "or when the node is given no terrain")
	sea.free()
	terrain.free()

	var simple: FakeTerrain = FakeTerrain.new()
	root.add_child(simple)
	sea = NoisyWater.new()
	sea.terrain = simple
	root.add_child(sea)
	await _frames(2)
	sea.hide()
	_check(simple.water, "a terrain with only a setting gets it back")
	sea.free()
	simple.water = false
	sea = NoisyWater.new()
	sea.terrain = simple
	root.add_child(sea)
	await _frames(2)
	sea.hide()
	await _frames(2)
	_check(not simple.water, "but not if it was off to begin with")
	sea.free()
	simple.free()

	simple = FakeTerrain.new()
	root.add_child(simple)
	sea = NoisyWater.new()
	sea.terrain = simple
	root.add_child(sea)
	await _frames(2)
	simple.free()
	await _frames(2)
	_check(sea._land == null and is_zero_approx(sea.get_level()) and sea._near == null, "a terrain can be deleted")
	sea.free()


## This project has no NoiseTerrain, so a script with that name is made here.
func _test_found_terrain() -> void:
	print("Finding the terrain")
	var script: GDScript = GDScript.new()
	script.source_code = "class_name NoiseTerrain\nextends Node3D\nfunc get_height(_x: float, _z: float) -> float:\n\treturn -7.0\n"
	script.reload()
	var terrain: Node3D = Node3D.new()
	terrain.set_script(script)
	var sea: NoisyWater = NoisyWater.new()
	_check(sea._is_noise_terrain(terrain) and not sea._is_noise_terrain(sea), "a NoiseTerrain is known by its name")
	_check(sea._has_heights(terrain) and not sea._has_heights(sea), "and get_height() is found in its script")
	root.add_child(sea)
	await _frames(2)
	_check(sea._land == null and sea.terrain == null, "none is made up where there is none")
	sea.free()
	terrain.free()


func _test_warnings() -> void:
	print("Warnings on the node")
	var sea: NoisyWater = NoisyWater.new()
	root.add_child(sea)
	_check(sea._get_configuration_warnings().size() == 1, "no terrain")
	sea.shore_waves = 0.0
	_check(sea._get_configuration_warnings().is_empty(), "none if no waves should run up the beach")
	sea.terrain = Node3D.new()
	_check(sea._get_configuration_warnings().size() == 1, "a terrain without get_height()")
	sea.terrain.free()
	var terrain: FakeTerrain = FakeTerrain.new()
	sea.terrain = terrain
	_check(sea._get_configuration_warnings().is_empty(), "none with a good terrain")
	sea.terrain = null
	sea.apply_preset(NoisyWater.Preset.POOL)
	_check(sea._get_configuration_warnings().is_empty(), "none for a pool")
	sea.free()
	terrain.free()
	await process_frame


func _wait_for_ground(sea: NoisyWater) -> void:
	await process_frame
	await process_frame
	for i: int in 2000:
		if sea._near.ready and sea._far.ready:
			return
		await process_frame
	_check(false, "the ground was read in time")


func _worst_depth(sea: NoisyWater, terrain: FakeTerrain, camera: Camera3D) -> float:
	var worst: float = 0.0
	for i: int in 400:
		var x: float = camera.global_position.x + sin(float(i)) * float(i) * 0.2
		var z: float = camera.global_position.z + cos(float(i)) * float(i) * 0.2
		worst = maxf(worst, absf(sea.get_water_depth(x, z) - (sea.get_level() - terrain.get_height(x, z))))
	return worst


## The edge of the water on a beach must move at a speed that looks real, whatever the settings.
func _test_beach() -> void:
	print("Beach")
	var camera: Camera3D = Camera3D.new()
	root.add_child(camera)
	camera.global_position = Vector3(0.0, 3.0, 0.0)
	camera.make_current()
	var ground: DemoGround = DemoGround.new()
	root.add_child(ground)
	var sea: NoisyWater = NoisyWater.new()
	sea.terrain = ground
	root.add_child(sea)
	await _wait_for_ground(sea)
	for period: float in [2.5, 7.0, 12.0]:
		sea.shore_period = period
		await process_frame
		var fastest: float = 0.0
		var high: float = -INF
		var low: float = INF
		var last: float = NAN
		for i: int in ceili(period * 20.0): # Two waves.
			await _frames(6)
			var z: float = 30.0
			while z > -20.0 and sea.get_water_height(Vector3(4.0, 0.0, z)) > ground.get_height(4.0, z):
				z -= 0.05
			if not is_nan(last):
				fastest = maxf(fastest, absf(z - last) / 0.1)
			last = z
			high = maxf(high, z)
			low = minf(low, z)
		_check(fastest < 4.0 and high - low > 0.4, "every %.1f s: moves %.1f m, at most %.1f m/s" % [period, high - low, fastest])
	# Round the pointed headland, waves must not be squeezed into steep, narrow ridges.
	# Measured before the depth was smoothed: 0.82. After: 0.51.
	camera.global_position = Vector3(110.0, 3.0, 50.0)
	sea.shore_period = 7.0
	await _wait_for_ground(sea)
	var steepest: float = 0.0
	for i: int in 12:
		await _frames(35)
		for x: int in range(95, 135):
			for z: int in range(35, 70):
				if sea.get_water_depth(float(x), float(z)) > 0.6:
					var here: float = sea.get_water_height(Vector3(float(x), 0.0, float(z)))
					var east: float = sea.get_water_height(Vector3(float(x) + 0.5, 0.0, float(z))) - here
					var south: float = sea.get_water_height(Vector3(float(x), 0.0, float(z) + 0.5)) - here
					steepest = maxf(steepest, Vector2(east, south).length() / 0.5)
	_check(steepest < 0.65, "waves round a sharp point are not too steep (%.2f)" % steepest)
	for node: Node in [sea, ground, camera]:
		node.free()


func _test_floating() -> void:
	print("Floating")
	var pool: NoisyWater = NoisyWater.new()
	pool.apply_preset(NoisyWater.Preset.POOL)
	pool.position.y = 2.0
	root.add_child(pool)
	var bodies: Array[RigidBody3D] = []
	for push: float in [2.0, 4.0]:
		var body: RigidBody3D = RigidBody3D.new()
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = SphereShape3D.new()
		body.add_child(shape)
		body.position = Vector3(push - 3.0, 3.0, 0.0)
		var link: NoisyWaterObject = NoisyWaterObject.new()
		link.floats = true
		link.radius = 0.5
		link.buoyancy = push
		body.add_child(link)
		root.add_child(body)
		bodies.append(body)
	await _frames(900)
	_check(absf(bodies[0].position.y - 2.0) < 0.05, "buoyancy 2 floats half under (%.2f m from it)" % (bodies[0].position.y - 2.0))
	_check(absf(bodies[1].position.y - 2.25) < 0.05, "buoyancy 4 floats a quarter under (%.2f m from it)" % (bodies[1].position.y - 2.25))
	_check(bodies[1].linear_velocity.length() < 0.05, "and comes to rest")
	_check(not pool.is_under_water(Vector3(0.0, 2.1, 0.0)) and pool.is_under_water(Vector3(0.0, 1.9, 0.0)), "is_under_water()")
	for body: RigidBody3D in bodies:
		body.free()
	pool.free()


func _test_colliders() -> void:
	print("Ground from collision shapes")
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(400.0, 2.0, 400.0)
	shape.shape = box
	body.add_child(shape)
	body.position.y = -4.0
	root.add_child(body)
	var camera: Camera3D = Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	await physics_frame
	await physics_frame
	var sea: NoisyWater = NoisyWater.new()
	sea.read_colliders = true
	root.add_child(sea)
	await _wait_for_ground(sea)
	_check(absf(sea.get_water_depth(3.0, 5.0) - 3.0) < 0.05, "depth over a box (%.2f m)" % sea.get_water_depth(3.0, 5.0))
	for node: Node in [sea, body, camera]:
		node.free()


func _test_finding() -> void:
	print("Finding the water")
	var sea: NoisyWater = NoisyWater.new()
	var pool: NoisyWater = NoisyWater.new()
	pool.apply_preset(NoisyWater.Preset.POOL)
	root.add_child(sea)
	root.add_child(pool)
	pool.global_position = Vector3(50.0, 3.0, 0.0)
	pool.rotation.y = PI * 0.5
	_check(NoisyWater.find_at(self, Vector3(51.0, 3.0, 4.0)) == pool, "a pool comes before the sea, turned as it is")
	_check(NoisyWater.find_at(self, Vector3(54.0, 3.0, 1.0)) == sea, "the sea is everywhere else")
	sea.free()
	pool.free()


func _test_presets() -> void:
	print("Presets")
	var water: NoisyWater = NoisyWater.new()
	for which: NoisyWater.Preset in NoisyWater.PRESETS:
		water.apply_preset(which)
		var same: bool = water.preset == which
		for key: String in NoisyWater.PRESETS[which]:
			same = same and water.get(key) == NoisyWater.PRESETS[which][key]
		_check(same, "%s sets everything it lists" % NoisyWater.Preset.keys()[which])
	water.apply_preset(NoisyWater.Preset.SEA)
	var fresh: NoisyWater = NoisyWater.new()
	var differs: PackedStringArray = PackedStringArray()
	for key: String in NoisyWater.PRESETS[NoisyWater.Preset.SEA]:
		if fresh.get(key) != water.get(key):
			differs.append(key)
	_check(differs.is_empty(), "a new node starts as the sea %s" % ", ".join(differs))
	water.free()
	fresh.free()
