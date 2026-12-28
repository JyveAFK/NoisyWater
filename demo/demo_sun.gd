extends DirectionalLight3D
## The Compatibility renderer (web) adds a sun with shadows on top of the finished colours, which comes out far too bright.
## So there the shadows are off.


func _ready() -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		shadow_enabled = false
