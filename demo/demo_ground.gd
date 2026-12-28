@tool
class_name DemoGround
extends StaticBody3D
## The demo's beach. Its get_height() is all the water needs from a terrain.

const SQUARES: int = 150
const SQUARE: float = 2.0 ## Metres.

## Left out of the ground, for the pool (x, z in metres; whole squares).
@export var hole: Rect2 = Rect2(-8.0, -46.0, 16.0, 12.0)

var _bumps: FastNoiseLite = FastNoiseLite.new()


func _init() -> void:
	_bumps.seed = 4
	_bumps.frequency = 0.012
	_bumps.fractal_octaves = 3


func _ready() -> void:
	_build()


## The land is towards -z, and the sea bed falls away towards +z.
func get_height(x: float, z: float) -> float:
	var shore: float = 8.0 * sin(x * 0.021) + 5.0 * sin(x * 0.047 + 1.0)
	var out: float = z - shore
	var h: float = -out * 0.055 if out > -30.0 else 1.65 + (-30.0 - out) * 0.12
	if out > 45.0:
		h -= (out - 45.0) * 0.06
	h += _bumps.get_noise_2d(x, z) * lerpf(0.5, 5.0, smoothstep(25.0, 90.0, -out))
	# Headlands of rock at both ends of the beach.
	var side: float = smoothstep(62.0, 105.0, absf(x - 6.0))
	h += side * (9.0 + 9.0 * _bumps.get_noise_2d(x * 3.0, z * 3.0)) * smoothstep(70.0, 10.0, out)
	# Level ground round the pool.
	var off: Vector2 = Vector2(maxf(absf(x) - 11.0, 0.0), maxf(absf(z + 40.0) - 9.0, 0.0))
	h = lerpf(3.5, h, smoothstep(0.0, 14.0, off.length()))
	return maxf(h, -14.0)


func _build() -> void:
	var points: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colours: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()
	var middle: float = float(SQUARES) * SQUARE * 0.5
	for j: int in SQUARES + 1:
		for i: int in SQUARES + 1:
			var x: float = float(i) * SQUARE - middle
			var z: float = float(j) * SQUARE - middle
			var h: float = get_height(x, z)
			var normal: Vector3 = Vector3(get_height(x - 1.0, z) - get_height(x + 1.0, z), 2.0, get_height(x, z - 1.0) - get_height(x, z + 1.0)).normalized()
			points.append(Vector3(x, h, z))
			normals.append(normal)
			var sand: Color = Color(0.62, 0.52, 0.37).lerp(Color(0.8, 0.71, 0.54), smoothstep(0.1, 0.7, h)) # Darker where waves wet it.
			var grass: Color = Color(0.3, 0.42, 0.16).lerp(Color(0.4, 0.47, 0.2), _bumps.get_noise_2d(x * 5.0, z * 5.0) + 0.5)
			var ground: Color = sand.lerp(grass, smoothstep(2.0, 3.2, h + _bumps.get_noise_2d(x * 8.0, z * 8.0)))
			colours.append(ground.lerp(Color(0.42, 0.39, 0.36), smoothstep(0.9, 0.78, normal.y)))
	for j: int in SQUARES:
		for i: int in SQUARES:
			if hole.has_point(Vector2((float(i) + 0.5) * SQUARE - middle, (float(j) + 0.5) * SQUARE - middle)):
				continue
			var a: int = j * (SQUARES + 1) + i
			var c: int = a + SQUARES + 1
			indices.append_array(PackedInt32Array([a, a + 1, c + 1, a, c + 1, c]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	var grain: NoiseTexture2D = NoiseTexture2D.new()
	grain.seamless = true
	grain.noise = FastNoiseLite.new()
	(grain.noise as FastNoiseLite).frequency = 0.09
	grain.color_ramp = Gradient.new()
	grain.color_ramp.colors = PackedColorArray([Color(0.84, 0.84, 0.84), Color.WHITE])
	material.albedo_texture = grain
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(0.3, 0.3, 0.3)
	var visual: MeshInstance3D = MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	add_child(visual, false, Node.INTERNAL_MODE_BACK)
	if not Engine.is_editor_hint():
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = mesh.create_trimesh_shape()
		add_child(shape, false, Node.INTERNAL_MODE_BACK)
