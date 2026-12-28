extends SceneTree
## Renders pictures of the demo to user://shots, or to --out=folder. Needs a display:
## godot --path . --fixed-fps 60 -s tools/screenshot.gd -- --only=beach,pool
## "--view=name:x:y:z:pitch:yaw" takes your own view instead (repeatable). "--seconds=6" is how long the water runs first.
## "--drawn=40" is how many frames are drawn before each picture: ripples only move in drawn frames.
## "--reflections=on" or "off" sets the screen reflections. "--no-text" hides the keys.

var _views: Array = [
	["beach", Vector3(4.0, 2.6, -8.0), Vector3(-8.0, 180.0, 0.0)],
	["along", Vector3(22.0, 1.7, 4.0), Vector3(-9.0, 100.0, 0.0)],
	["above", Vector3(0.0, 26.0, -22.0), Vector3(-30.0, 180.0, 0.0)],
	["pool", Vector3(5.0, 5.3, -33.6), Vector3(-22.0, 25.0, 0.0)],
	["splash", Vector3(3.0, 5.0, -36.3), Vector3(-28.0, 30.0, 0.0)], # The balls are dropped and pushed first.
	["pool_under", Vector3(4.5, 2.4, -37.0), Vector3(-4.0, 60.0, 0.0)],
	["sea_under", Vector3(3.0, -2.6, 46.0), Vector3(6.0, 10.0, 0.0)],
	["waterline", Vector3(4.5, 3.42, -37.0), Vector3(-3.0, 60.0, 0.0)],
]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = "user://shots"
	var seconds: float = 6.0
	var drawn: int = 40
	var only: PackedStringArray = PackedStringArray()
	var custom: Array = []
	var reflections: String = ""
	var text: bool = true
	for a: String in OS.get_cmdline_user_args():
		var value: String = a.get_slice("=", 1)
		if a.begins_with("--out="):
			out = value
		elif a.begins_with("--seconds="):
			seconds = float(value)
		elif a.begins_with("--drawn="):
			drawn = int(value)
		elif a.begins_with("--only="):
			only = value.split(",")
		elif a.begins_with("--reflections="):
			reflections = value
		elif a == "--no-text":
			text = false
		elif a.begins_with("--view="):
			var v: PackedStringArray = value.split(":")
			custom.append([v[0], Vector3(float(v[1]), float(v[2]), float(v[3])), Vector3(float(v[4]), float(v[5]), 0.0)])
	if not custom.is_empty():
		_views = custom
	elif not only.is_empty():
		_views = _views.filter(func(view: Array) -> bool: return view[0] in only)
	DirAccess.make_dir_recursive_absolute(out)

	var scene: Node = load("res://demo/demo.tscn").instantiate()
	(scene.get_node("HUD") as CanvasLayer).visible = text
	root.add_child(scene)
	if reflections != "":
		for water: NoisyWater in [scene.get_node("Sea"), scene.get_node("PoolWater")]:
			water.reflections = NoisyWater.Reflections.ON if reflections == "on" else NoisyWater.Reflections.OFF
	(scene.get_node("Player") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var camera: Camera3D = scene.get_node("Player/Camera3D")
	camera.top_level = true
	for view: Array in _views:
		camera.global_position = view[1]
		camera.global_rotation_degrees = view[2]
		# Nothing is drawn while the water runs, which saves most of the time without a graphics card.
		RenderingServer.render_loop_enabled = false
		for i: int in roundi(seconds * 60.0):
			await process_frame
		RenderingServer.render_loop_enabled = true
		if view[0] == "splash":
			for title: String in ["PoolBall", "PoolBall2"]:
				var ball: RigidBody3D = scene.get_node(title)
				ball.global_position = Vector3(0.0, 4.6, -39.5) if title == "PoolBall" else Vector3(2.5, 3.5, -40.5)
				ball.linear_velocity = Vector3(-2.0, 0.0, 0.0)
		for i: int in drawn:
			await process_frame
		await RenderingServer.frame_post_draw
		var path: String = out.path_join("%s_%s.png" % [view[0], RenderingServer.get_current_rendering_method()])
		print(path, " ", root.get_texture().get_image().save_png(path))
	quit()
