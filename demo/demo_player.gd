class_name DemoPlayer
extends CharacterBody3D
## First-person walking and swimming. Click to look round, Esc to let go of the mouse.

@export var walk_speed: float = 4.5
@export var swim_speed: float = 3.0
@export var jump_speed: float = 4.5
@export var throw_speed: float = 9.0

@onready var _camera: Camera3D = $Camera3D

var _thrown: Array[RigidBody3D] = []


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_throw_ball()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation.y -= event.relative.x * 0.0025
		_camera.rotation.x = clampf(_camera.rotation.x - event.relative.y * 0.0025, -1.5, 1.5)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_1:
				_go_to(Vector3(4.0, 3.0, -14.0), 180.0)
			KEY_2:
				_go_to(Vector3(0.0, 4.5, -32.5), 0.0)


func _physics_process(delta: float) -> void:
	var move: Vector2 = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): move.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): move.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): move.x += 1.0
	move = move.limit_length()
	var up: bool = Input.is_physical_key_pressed(KEY_SPACE)
	var down: bool = Input.is_physical_key_pressed(KEY_C)

	var water: NoisyWater = NoisyWater.find_at(get_tree(), global_position)
	var chest: Vector3 = global_position + Vector3.UP * 1.1
	if water != null and water.is_under_water(chest):
		var way: Vector3 = _camera.global_basis * Vector3(move.x, 0.0, move.y) * swim_speed
		if up: way.y += swim_speed
		if down: way.y -= swim_speed
		velocity = velocity.lerp(way, 1.0 - exp(-4.0 * delta))
		if up and is_on_wall():
			velocity.y = jump_speed * 1.3 # Out over the edge of the pool.
	else:
		var walk: Vector3 = global_basis * Vector3(move.x, 0.0, move.y) * walk_speed * (2.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
		velocity.x = walk.x
		velocity.z = walk.z
		velocity.y -= 9.8 * delta
		if up and is_on_floor():
			velocity.y = jump_speed
	move_and_slide()


func _go_to(at: Vector3, degrees: float) -> void:
	global_position = at
	velocity = Vector3.ZERO
	rotation.y = deg_to_rad(degrees)
	_camera.rotation.x = -0.15


func _throw_ball() -> void:
	var ball: RigidBody3D = load("res://demo/ball.tscn").instantiate()
	get_parent().add_child(ball)
	ball.global_position = _camera.global_position - _camera.global_basis.z * 0.8
	ball.linear_velocity = -_camera.global_basis.z * throw_speed
	_thrown.append(ball)
	if _thrown.size() > 10:
		_thrown.pop_front().queue_free()
