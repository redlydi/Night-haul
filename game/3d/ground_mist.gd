extends RefCounted

const CLOUD_MAP := preload("res://assets/3d/sky_clouds.jpg")
const MIST := preload("res://game/3d/ground_mist.gdshader")
const SLICES := [0.56, 1.32, 2.31]
const SECTIONS := 8

var material := ShaderMaterial.new()

func _init() -> void:
	material.shader = MIST
	material.set_shader_parameter("variation", CLOUD_MAP)
	material.render_priority = -5

func set_night_amount(amount: float) -> void:
	var tint := Color("#637386").lerp(Color("#33465b"), amount)
	material.set_shader_parameter("mist_color", tint)

func add_to_chunk(route: Node3D, chunk: Node3D, index: int, length: float) -> void:
	var edge: float = route.ROAD_EDGE
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for side in [-1.0, 1.0]:
		for layer in range(SLICES.size()):
			var alpha := 0.092 - layer * 0.023
			var high: float = SLICES[layer]
			for section in range(SECTIONS):
				var at := index * length + section * length / SECTIONS
				var next := at + length / SECTIONS
				var near := 0.6 + layer * 0.8
				var far := 23.0 + layer * 1.1
				var a: Vector3 = route.terrain(at, side * (edge + near)) + Vector3.UP * high
				var b: Vector3 = route.terrain(at, side * (edge + far)) + Vector3.UP * high
				var c: Vector3 = route.terrain(next, side * (edge + far)) + Vector3.UP * high
				var d: Vector3 = route.terrain(next, side * (edge + near)) + Vector3.UP * high
				var fade := Color(1.0, 1.0, 1.0, alpha)
				route.quad(surface, a, b, c, d, 0.0, at, 1.0, next, fade, fade)
	var mist := MeshInstance3D.new()
	mist.name = "DitchMist"
	mist.mesh = surface.commit()
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.visibility_range_end = 138.0
	mist.extra_cull_margin = 1.0
	chunk.add_child(mist)
