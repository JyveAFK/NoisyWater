extends Label
## Keys and frame rate. H hides it.

const KEYS: String = "Click: look round, then throw a ball    WASD: walk or swim    Shift: run
Space / C: jump, or swim up and down    1: beach    2: pool    H: hide this    Esc: free the mouse"

var _wait: float = 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.5
		text = "%s\n%d fps, %s" % [KEYS, Engine.get_frames_per_second(), RenderingServer.get_current_rendering_method()]


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_H:
		visible = not visible
