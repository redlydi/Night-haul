extends Node3D

const DriveModel := preload("res://game/drive.gd")
## Longitudinal metres follow the centreline. Positive lateral is driver's right.

const CHUNK := 68.0
const ROAD_EDGE := 6.90
const STRIDE := 16
const SIDES := [-1.0, 1.0]
const ASPHALT = preload("res://assets/3d/route_asphalt.jpg")
const ROUGHNESS = preload("res://assets/3d/route_roughness.jpg")
const SOIL = preload("res://assets/3d/route_soil.jpg")
const BARK = preload("res://assets/3d/route_bark.jpg")
const BEND = preload("res://assets/3d/route_bend.jpg")
const COUNTY = preload("res://assets/3d/route_county.jpg")
const PUDDLES = preload("res://game/route_puddles.gdshader")
const CHECKPOINT = preload("res://assets/3d/route_checkpoint.jpg")

var chunks: Dictionary = {}
var last_chunk := -1000
var asphalt: ShaderMaterial
var gravel: StandardMaterial3D
var soil: StandardMaterial3D
var bark: StandardMaterial3D
var galvanized: StandardMaterial3D
var white_post: StandardMaterial3D
var reflector: StandardMaterial3D
var road_signs: Array[StandardMaterial3D] = []
const FOREST_CLOSE := [
	preload("res://assets/3d/forest/scots_pine.glb"),
	preload("res://assets/3d/forest/silver_fir.glb"),
	preload("res://assets/3d/forest/open_fir.glb")
]
const FOREST_FAR := [
	preload("res://assets/3d/forest/scots_pine_far.glb"),
	preload("res://assets/3d/forest/silver_fir_far.glb"),
	preload("res://assets/3d/forest/open_fir_far.glb")
]
var pines: Array[Mesh] = []
var distant_pines: Array[Mesh] = []
var verge_grass: ArrayMesh
var post_mesh: BoxMesh
var reflector_mesh: BoxMesh
var rail_mesh: ArrayMesh
var guard_mesh: BoxMesh
var pole_mesh: CylinderMesh
var insulator_mesh: CylinderMesh
var transformer_mesh: CylinderMesh
var wire_mesh: CylinderMesh
var crossarm_mesh: BoxMesh
var wet_patch: ShaderMaterial

func _ready() -> void:
	asphalt = ShaderMaterial.new()
	asphalt.shader = preload("res://game/route_asphalt.gdshader")
	asphalt.set_shader_parameter("aggregate", ASPHALT)
	asphalt.set_shader_parameter("weather", ROUGHNESS)
	gravel = material(Color("#e5d9be"), preload("res://assets/3d/route_gravel.jpg"))
	gravel.vertex_color_use_as_albedo = true
	wet_patch = ShaderMaterial.new()
	wet_patch.shader = PUDDLES
	soil = material(Color.WHITE, SOIL)
	soil.vertex_color_use_as_albedo = true
	bark = material(Color.WHITE, BARK)
	bark.vertex_color_use_as_albedo = true
	galvanized = material(Color("#9b9b8f"), null, 0.55)
	galvanized.metallic = 0.28
	white_post = material(Color("#9b9685"), null, 0.84)
	reflector = material(Color("#b38048"), null, 0.63)
	reflector.emission_enabled = true
	reflector.emission = Color("#db973e")
	reflector.emission_energy_multiplier = 0.23
	for tex in [COUNTY, BEND, CHECKPOINT]:
		road_signs.append(material(Color.WHITE, tex, 0.83))
	for scene: PackedScene in FOREST_CLOSE:
		pines.append(forest_mesh(scene))
	for scene: PackedScene in FOREST_FAR:
		distant_pines.append(forest_mesh(scene))
	verge_grass = make_grass()
	post_mesh = box_mesh(Vector3(0.125, 0.81, 0.075), white_post)
	reflector_mesh = box_mesh(Vector3(0.102, 0.13, 0.055), reflector)
	rail_mesh = make_rail_profile()
	guard_mesh = box_mesh(Vector3(0.13, 0.86, 0.14), galvanized)
	pole_mesh = cylinder_mesh(0.100, 0.192, 10.15, bark)
	wire_mesh = cylinder_mesh(0.022, 0.022, 1.0, material(Color("#2b2b2c")))
	insulator_mesh = cylinder_mesh(0.07, 0.09, 0.23, material(Color("#796d55")))
	transformer_mesh = cylinder_mesh(0.29, 0.28, 0.91, galvanized)
	crossarm_mesh = box_mesh(Vector3(2.15, 0.105, 0.122), galvanized)
	stream_at(0.0)

func centerline(distance: float) -> Vector3:
	var x := 28.0 * (cos(distance * 0.015) - 1.0)
	x += 22.0 * (sin(distance * 0.008) - sin(distance * 0.015) * (8.0 / 15.0))
	x += 5.5 * (1.0 - cos(distance * 0.027))
	var y := 0.86 * sin(distance * 0.019) + 0.37 * sin(distance * 0.041)
	return Vector3(x, y, -distance)

func heading(distance: float) -> float:
	var delta := centerline(distance + 0.5) - centerline(distance - 0.5)
	return atan2(-delta.x, -delta.z)

func point(distance: float, lateral: float = 0.0) -> Vector3:
	var yaw := heading(distance)
	var surface := centerline(distance) + Vector3(cos(yaw), 0.0, -sin(yaw)) * lateral
	surface.y -= 0.019 * minf(absf(lateral), ROAD_EDGE)
	return surface

func terrain(distance: float, lateral: float) -> Vector3:
	var p := point(distance, lateral)
	var dist := absf(lateral)
	var verge := clampf((dist - ROAD_EDGE) / 4.8, 0.0, 1.0)
	var bank := smoothstep(10.5, 25.0, dist)
	var hills := 2.6 + 1.19 * sin(distance * 0.054 + lateral * 0.17)
	hills += 0.7 * cos(distance * 0.091 - lateral * 0.31)
	p.y += -0.52 * verge + bank * hills
	return p

func stream_at(distance: float) -> void:
	var target := floori(distance / CHUNK)
	if last_chunk == target:
		return
	last_chunk = target
	for index: int in chunks.keys():
		if index < target - 1 or index > target + 3:
			var chunk: Node3D = chunks[index]
			remove_child(chunk)
			chunk.queue_free()
			chunks.erase(index)
	for index in range(target - 1, target + 4):
		if not chunks.has(index):
			chunks[index] = build_chunk(index)

func material(tint: Color, texture: Texture2D = null, roughness: float = 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = texture
	m.roughness = roughness
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func box_mesh(size: Vector3, mat: Material) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	return mesh

func cylinder_mesh(top: float, bottom: float, height: float, mat: Material) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 7
	mesh.rings = 0
	mesh.material = mat
	return mesh

func build_chunk(index: int) -> Node3D:
	var chunk := Node3D.new()
	chunk.name = "Road_%d" % index
	add_child(chunk)
	var start := float(index) * CHUNK
	make_ground(chunk, start)
	make_puddles(chunk, index)
	make_forest(chunk, index)
	make_details(chunk, index)
	return chunk

func begin_surface(mat: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(mat)
	return surface

func vertex(surface: SurfaceTool, point_3d: Vector3, uv: Vector2, tint: Color, normal: Vector3) -> void:
	surface.set_uv(uv)
	surface.set_color(tint)
	surface.set_normal(normal)
	surface.add_vertex(point_3d)

func quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		u0: float, v0: float, u1: float, v1: float, t0: Color, t1: Color, normal: Vector3 = Vector3.UP) -> void:
	vertex(surface, a, Vector2(u0, v0), t0, normal)
	vertex(surface, c, Vector2(u1, v1), t1, normal)
	vertex(surface, b, Vector2(u1, v0), t0, normal)
	vertex(surface, a, Vector2(u0, v0), t0, normal)
	vertex(surface, d, Vector2(u0, v1), t1, normal)
	vertex(surface, c, Vector2(u1, v1), t1, normal)

func add_mesh(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func make_ground(parent: Node3D, start: float) -> void:
	var road := begin_surface(asphalt)
	var shoulder := begin_surface(gravel)
	var verge := begin_surface(soil)
	var widths := [0.0, ROAD_EDGE, 8.18, 10.5, 15.0, 23.0, 35.0, 55.0, 76.0]
	for row in range(STRIDE):
		var s0 := start + CHUNK * float(row) / STRIDE
		var s1 := start + CHUNK * float(row + 1) / STRIDE
		for side: float in SIDES:
			for band in range(widths.size() - 1):
				var near_width: float = side * widths[band]
				var far_width: float = side * widths[band + 1]
				var left := minf(near_width, far_width)
				var right := maxf(near_width, far_width)
				var a := terrain(s0, left)
				var b := terrain(s0, right)
				var c := terrain(s1, right)
				var d := terrain(s1, left)
				var normal := (b - a).cross(d - a).normalized()
				var surface := road if band == 0 else (shoulder if band == 1 else verge)
				var scale_uv := 1.0 if band == 0 else (2.8 if band == 1 else 4.2)
				quad(surface, a, b, c, d, left / scale_uv, s0 / scale_uv,
					right / scale_uv, s1 / scale_uv, Color.WHITE, Color.WHITE, normal)
	add_mesh(parent, road.commit())
	add_mesh(parent, shoulder.commit())
	add_mesh(parent, verge.commit())

func forest_mesh(scene: PackedScene) -> Mesh:
	var root := scene.instantiate()
	var instance := root as MeshInstance3D
	if instance == null:
		instance = root.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh := instance.mesh
	root.free()
	return mesh

func make_grass() -> ArrayMesh:
	var grass_mat := material(Color.WHITE)
	grass_mat.vertex_color_use_as_albedo = true
	var blades := begin_surface(grass_mat)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3807
	for blade in range(32):
		var angle := rng.randf() * TAU
		var outwards := Vector3(cos(angle), 0, sin(angle))
		var base := outwards * rng.randf_range(0.02, 0.44)
		var width := Vector3(-outwards.z, 0, outwards.x) * rng.randf_range(0.012, 0.032)
		var height := rng.randf_range(0.22, 0.80)
		var bend := base + Vector3.UP * height * 0.62 + outwards * 0.09
		var tip := base + Vector3.UP * height + outwards * rng.randf_range(0.15, 0.46)
		var shade := Color("#515c39").lerp(Color("#94865d"), rng.randf())
		quad(blades, base - width, base + width, bend + width * 0.65,
			bend - width * 0.65, 0, 0, 1, 1, shade.darkened(0.38), shade, outwards)
		vertex(blades, bend - width * 0.65, Vector2.ZERO, shade, outwards)
		vertex(blades, tip, Vector2.ZERO, shade.lightened(0.12), outwards)
		vertex(blades, bend + width * 0.65, Vector2.ZERO, shade, outwards)
	return blades.commit()

func forest_batch(parent: Node3D, mesh: Mesh, transforms: Array, near: float, far: float) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	var origin := Vector3.ZERO
	for transform: Transform3D in transforms:
		origin += transform.origin
	origin /= float(transforms.size())
	add_batch(parent, mesh, transforms, origin)
	var batch := parent.get_child(-1) as MultiMeshInstance3D
	batch.visibility_range_begin = near
	batch.visibility_range_end = far
	batch.visibility_range_begin_margin = 3.0
	batch.visibility_range_end_margin = 3.0
	return batch

func make_forest(parent: Node3D, index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71719 + index * 283
	var start := float(index) * CHUNK
	for side: float in SIDES:
		var variants: Array[Array] = [[], [], []]
		var background: Array[Array] = [[], [], []]
		var saplings: Array = []
		var tufts: Array = []
		for band in range(4):
			var spacing: float = [8.5, 7.8, 6.7, 5.8][band]
			var offset: float = [5.9, 13.0, 24.0, 38.0][band]
			for cell in range(floori(CHUNK / spacing)):
				if rng.randf() < 0.14:
					continue
				var distance := start + (cell + rng.randf()) * spacing
				var lateral := side * (ROAD_EDGE + offset + rng.randf_range(-1.8, 4.4))
				var species := rng.randi_range(0, pines.size() - 1)
				var height := rng.randf_range(13.0, 24.0)
				var scale_y := height / pines[species].get_aabb().size.y
				var width := scale_y * rng.randf_range(0.84, 1.25)
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(width, scale_y, width))
				var xform := Transform3D(basis, terrain(distance, lateral) - Vector3.UP * 0.17)
				if band < 2:
					variants[species].append(xform)
				else:
					background[species].append(xform)
		for cell in range(48):
			var distance := start + (cell + rng.randf()) * CHUNK / 48.0
			var lateral := side * (ROAD_EDGE + rng.randf_range(1.35, 7.0))
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.56, 1.32))
			tufts.append(Transform3D(basis, terrain(distance, lateral)))
			if cell % 4 == 0:
				lateral += side * rng.randf_range(1.0, 4.0)
				var size := rng.randf_range(0.08, 0.24)
				var young := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size * 1.48, size, size * 1.48))
				saplings.append(Transform3D(young, terrain(distance, lateral)))
		for species in range(pines.size()):
			var detailed := forest_batch(parent, pines[species], variants[species], 0.0, 73.0)
			if detailed != null:
				var simple := forest_batch(parent, distant_pines[species], variants[species], 73.0, 185.0)
				# Godot measures the LOD threshold from the bounds' centre.
				var bounds := detailed.multimesh.get_aabb().merge(simple.multimesh.get_aabb())
				detailed.multimesh.custom_aabb = bounds
				simple.multimesh.custom_aabb = bounds
			forest_batch(parent, distant_pines[species], background[species], 0.0, 200.0)
		forest_batch(parent, distant_pines[1], saplings, 0.0, 90.0)
		forest_batch(parent, verge_grass, tufts, 0.0, 70.0)

func add_batch(parent: Node3D, mesh: Mesh, transforms: Array, origin := Vector3.ZERO) -> void:
	if transforms.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for index in range(transforms.size()):
		var transform: Transform3D = transforms[index]
		transform.origin -= origin
		batch.set_instance_transform(index, transform)
	var node := MultiMeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.multimesh = batch
	node.position = origin
	parent.add_child(node)

func make_details(parent: Node3D, index: int) -> void:
	var start := float(index) * CHUNK
	var posts: Array[Transform3D] = []
	var plates: Array[Transform3D] = []
	for near in [14.0, 46.0]:
		var s: float = start + near
		var basis := Basis(Vector3.UP, heading(s))
		for side: float in SIDES:
			var pos := terrain(s, side * 7.54)
			posts.append(Transform3D(basis, pos + Vector3.UP * 0.39))
			plates.append(Transform3D(basis, pos + basis * Vector3(0.0, 0.66, 0.056)))
	add_batch(parent, post_mesh, posts)
	add_batch(parent, reflector_mesh, plates)
	make_utility_span(parent, index)
	if posmod(index, 6) in [0, 1, 3]:
		make_guardrail(parent, start, -1.0 if posmod(index, 12) < 6 else 1.0)
	if index == 0:
		make_sign(parent, 27.0, 8.65, 0, Vector2(2.2, 1.1), 1.41)
	elif index == floori((DriveModel.CHECKPOINT_METRES - 32.0) / CHUNK):
		make_sign(parent, DriveModel.CHECKPOINT_METRES - 32.0, 8.9, 2, Vector2(2.8, 1.2), 1.75)
	elif index > 0 and index % 3 == 1:
		make_sign(parent, start + 24.0, 8.38, 1, Vector2(1.0, 1.0), 1.84)

func make_puddles(parent: Node3D, index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 49733 + index
	var surface := begin_surface(wet_patch)
	var start := float(index) * CHUNK
	for i in range(8):
		var s := start + 3.0 + i * 8.2 + rng.randf_range(-1.3, 1.3)
		var x := rng.randf_range(-6.35, 6.35)
		var radius_x := rng.randf_range(0.16, 0.42)
		var radius_z := rng.randf_range(0.55, 2.18)
		var center := point(s, x) + Vector3.UP * 0.023
		var rim := PackedVector3Array()
		var ring_uvs := PackedVector2Array()
		for side in range(7):
			var angle := TAU * side / 7.0
			var irregular := rng.randf_range(0.65, 1.12)
			ring_uvs.append(Vector2(0.5, 0.5) + Vector2(cos(angle), sin(angle)) * 0.5)
			rim.append(point(s + sin(angle) * radius_z * irregular,
				x + cos(angle) * radius_x * irregular) + Vector3.UP * 0.023)
		for side in range(7):
			vertex(surface, center, Vector2(0.5, 0.5), Color.WHITE, Vector3.UP)
			vertex(surface, rim[side], ring_uvs[side], Color.WHITE, Vector3.UP)
			vertex(surface, rim[(side + 1) % 7], ring_uvs[(side + 1) % 7], Color.WHITE, Vector3.UP)
	add_mesh(parent, surface.commit())

func make_utility_span(parent: Node3D, index: int) -> void:
	var s := float(index) * CHUNK + 32.0
	var next_s := s + CHUNK
	var here := terrain(s, 8.53)
	var there := terrain(next_s, 8.53)
	var pole := add_mesh(parent, pole_mesh)
	pole.position = here + Vector3.UP * 5.06
	var crossarm := add_mesh(parent, crossarm_mesh)
	crossarm.position = here + Vector3.UP * 9.75
	crossarm.rotation.y = heading(s)
	var insulators: Array[Transform3D] = []
	for offset: float in [-0.84, 0.0, 0.84]:
		insulators.append(Transform3D(Basis.IDENTITY, here + Vector3.UP * 9.87 +
			Basis(Vector3.UP, heading(s)) * Vector3.RIGHT * offset))
	add_batch(parent, insulator_mesh, insulators)
	if posmod(index, 5) == 0:
		var tank := add_mesh(parent, transformer_mesh)
		tank.position = here + Vector3.UP * 8.54 + Vector3.RIGHT * 0.39
	var cables: Array[Transform3D] = []
	for wire in [-0.84, 0.0, 0.84]:
		var a := here + Vector3.UP * 9.99 + Basis(Vector3.UP, heading(s)) * Vector3(wire, 0.0, 0.0)
		var b := there + Vector3.UP * 9.99 + Basis(Vector3.UP, heading(next_s)) * Vector3(wire, 0.0, 0.0)
		for section in range(12):
			var t0 := section / 12.0
			var t1 := (section + 1.0) / 12.0
			var p0 := a.lerp(b, t0) - Vector3.UP * (8.55 * t0 * (1.0 - t0))
			var p1 := a.lerp(b, t1) - Vector3.UP * (8.55 * t1 * (1.0 - t1))
			var direction := p1 - p0
			var basis := Basis(Quaternion(Vector3.UP, direction.normalized()))
			basis.y *= direction.length() + 0.018
			cables.append(Transform3D(basis, (p0 + p1) * 0.5))
	add_batch(parent, wire_mesh, cables)

func make_rail_profile() -> ArrayMesh:
	var surface := begin_surface(galvanized)
	# Folded W-beam rail. The two rolled ridges catch separate headlight highlights.
	var profile := [Vector2(-0.04, -0.16), Vector2(0.055, -0.094),
		Vector2(-0.025, 0.0), Vector2(0.055, 0.094), Vector2(-0.04, 0.16)]
	for i in range(profile.size() - 1):
		var lo: Vector2 = profile[i]
		var hi: Vector2 = profile[i + 1]
		var normal := Vector3(hi.y - lo.y, lo.x - hi.x, 0.0).normalized()
		quad(surface, Vector3(lo.x, lo.y, -0.5), Vector3(hi.x, hi.y, -0.5),
			Vector3(hi.x, hi.y, 0.5), Vector3(lo.x, lo.y, 0.5),
			0, 0, 1, 1, Color.WHITE, Color.WHITE, normal)
	return surface.commit()

func make_guardrail(parent: Node3D, start: float, side: float) -> void:
	var rails: Array[Transform3D] = []
	var posts: Array[Transform3D] = []
	for segment in range(17):
		var s := start + float(segment) * 4.0
		var a := terrain(s, side * 7.68)
		var b := terrain(s + 4.0, side * 7.68)
		var yaw := heading(s + 2.0)
		var rail_basis := Basis.looking_at((b - a).normalized(), Vector3.UP)
		if side > 0.0:
			rail_basis = rail_basis.rotated(rail_basis.y, PI)
		rail_basis.z *= a.distance_to(b) + 0.056
		rails.append(Transform3D(rail_basis, (a + b) * 0.5 + Vector3.UP * 0.68))
		posts.append(Transform3D(Basis(Vector3.UP, yaw), a + Vector3.UP * 0.39))
	add_batch(parent, rail_mesh, rails)
	add_batch(parent, guard_mesh, posts)

func make_sign(parent: Node3D, distance: float, lateral: float, kind: int, size: Vector2, height: float) -> void:
	var post := Node3D.new()
	parent.add_child(post)
	post.position = terrain(distance, lateral)
	post.rotation.y = heading(distance)
	var sign_post := add_mesh(post, box_mesh(Vector3(0.072, height + 0.21, 0.067), galvanized))
	sign_post.position.y = (height + 0.21) / 2.0
	var plate := add_mesh(post, box_mesh(Vector3(size.x + 0.028, size.y + 0.028, 0.04), galvanized))
	plate.position.y = height
	var front := QuadMesh.new()
	front.size = size
	front.material = road_signs[kind]
	var face := add_mesh(post, front)
	face.position = Vector3(0.0, height, 0.025)
	if kind == 1:
		plate.rotation.z = PI / 4.0
		face.rotation.z = PI / 4.0
