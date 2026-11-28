extends Node3D
## Longitudinal metres follow the centreline. Positive lateral is driver's right.

const CHUNK := 68.0
const ROAD_EDGE := 3.64
const STRIDE := 16
const SIDES := [-1.0, 1.0]
const ASPHALT = preload("res://assets/3d/route_asphalt.jpg")
const ROUGHNESS = preload("res://assets/3d/route_roughness.jpg")
const SOIL = preload("res://assets/3d/route_soil.jpg")
const BARK = preload("res://assets/3d/route_bark.jpg")
const NEEDLES = preload("res://assets/3d/route_needles.png")
const BEND = preload("res://assets/3d/route_bend.jpg")
const COUNTY = preload("res://assets/3d/route_county.jpg")
const PUDDLES = preload("res://game/route_puddles.gdshader")
const CHECKPOINT = preload("res://assets/3d/route_checkpoint.jpg")

var chunks: Dictionary = {}
var last_chunk := -1000
var asphalt: StandardMaterial3D
var soil: StandardMaterial3D
var bark: StandardMaterial3D
var needles: StandardMaterial3D
var white_paint: StandardMaterial3D
var yellow_paint: StandardMaterial3D
var galvanized: StandardMaterial3D
var white_post: StandardMaterial3D
var reflector: StandardMaterial3D
var road_signs: Array[StandardMaterial3D] = []
var pines: Array[ArrayMesh] = []
var post_mesh: BoxMesh
var reflector_mesh: BoxMesh
var rail_mesh: BoxMesh
var guard_mesh: BoxMesh
var pole_mesh: CylinderMesh
var wire_mesh: CylinderMesh
var crossarm_mesh: BoxMesh
var wet_patch: ShaderMaterial

func _ready() -> void:
	asphalt = material(Color.WHITE, ASPHALT, 0.72)
	asphalt.roughness_texture = ROUGHNESS
	asphalt.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	asphalt.metallic = 0.12
	asphalt.vertex_color_use_as_albedo = true
	wet_patch = ShaderMaterial.new()
	wet_patch.shader = PUDDLES
	soil = material(Color.WHITE, SOIL)
	soil.vertex_color_use_as_albedo = true
	bark = material(Color.WHITE, BARK)
	bark.vertex_color_use_as_albedo = true
	needles = material(Color.WHITE, NEEDLES)
	needles.vertex_color_use_as_albedo = true
	needles.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	needles.alpha_scissor_threshold = 0.32
	needles.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	white_paint = material(Color("#908778"), null, 0.89)
	yellow_paint = material(Color("#a2773e"), null, 0.88)
	galvanized = material(Color("#4d5352"), null, 0.66)
	white_post = material(Color("#9b9685"), null, 0.84)
	reflector = material(Color("#b38048"), null, 0.63)
	reflector.emission_enabled = true
	reflector.emission = Color("#db973e")
	reflector.emission_energy_multiplier = 0.23
	for tex in [COUNTY, BEND, CHECKPOINT]:
		road_signs.append(material(Color.WHITE, tex, 0.83))
	for seed in [29, 463, 8021]:
		pines.append(make_pine(seed))
	post_mesh = box_mesh(Vector3(0.125, 0.81, 0.075), white_post)
	reflector_mesh = box_mesh(Vector3(0.102, 0.13, 0.055), reflector)
	rail_mesh = box_mesh(Vector3(0.055, 0.237, 1.0), galvanized)
	guard_mesh = box_mesh(Vector3(0.13, 0.86, 0.14), galvanized)
	pole_mesh = cylinder_mesh(0.075, 0.155, 8.15, bark)
	wire_mesh = cylinder_mesh(0.014, 0.014, 1.0, material(Color("#2b2b2c")))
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
	return centerline(distance) + Vector3(cos(yaw), 0.0, -sin(yaw)) * lateral

func terrain(distance: float, lateral: float) -> Vector3:
	var p := point(distance, lateral)
	var dist := absf(lateral)
	var verge := clampf((dist - ROAD_EDGE) / 4.8, 0.0, 1.0)
	var bank := smoothstep(7.7, 18.0, dist)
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
	make_markings(chunk, start)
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
	var verge := begin_surface(soil)
	var road_widths := [-ROAD_EDGE, -2.92, -1.12, 0.0, 1.12, 2.92, ROAD_EDGE]
	var ground_widths := [-74.0, -46.0, -27.0, -17.0, -11.0, -7.8, -5.25, -ROAD_EDGE,
		ROAD_EDGE, 5.25, 7.8, 11.0, 17.0, 27.0, 46.0, 74.0]
	for row in range(STRIDE):
		var s0 := start + CHUNK * float(row) / STRIDE
		var s1 := start + CHUNK * float(row + 1) / STRIDE
		for column in range(road_widths.size() - 1):
			var left: float = road_widths[column]
			var right: float = road_widths[column + 1]
			var tone := 0.80 if column in [0, 5] else (0.93 if column in [1, 4] else 0.99)
			var tint0 := Color(tone, tone, tone, 1.0).darkened(0.07 * (0.5 + 0.5 * sin(s0 * 0.096)))
			var tint1 := Color(tone, tone, tone, 1.0).darkened(0.07 * (0.5 + 0.5 * sin(s1 * 0.096)))
			quad(road, point(s0, left), point(s0, right), point(s1, right), point(s1, left),
				left / 3.2, s0 / 3.2, right / 3.2, s1 / 3.2, tint0, tint1)
		for column in range(ground_widths.size() - 1):
			if column == 7:
				continue
			var left: float = ground_widths[column]
			var right: float = ground_widths[column + 1]
			var tone := 0.91 if minf(absf(left), absf(right)) < 8.0 else 0.72
			var tint := Color(tone, tone, tone, 1.0)
			quad(verge, terrain(s0, left), terrain(s0, right), terrain(s1, right), terrain(s1, left),
				left / 4.2, s0 / 4.2, right / 4.2, s1 / 4.2, tint, tint)
	add_mesh(parent, road.commit())
	add_mesh(parent, verge.commit())

func mark(surface: SurfaceTool, near: float, far: float, center: float, width: float) -> void:
	var a := point(near, center - width * 0.5) + Vector3.UP * 0.016
	var b := point(near, center + width * 0.5) + Vector3.UP * 0.016
	var c := point(far, center + width * 0.5) + Vector3.UP * 0.016
	var d := point(far, center - width * 0.5) + Vector3.UP * 0.016
	quad(surface, a, b, c, d, 0.0, 0.0, 1.0, 1.0, Color.WHITE, Color.WHITE)

func make_markings(parent: Node3D, start: float) -> void:
	var edges := begin_surface(white_paint)
	var center := begin_surface(yellow_paint)
	for row in range(STRIDE):
		var s0 := start + CHUNK * float(row) / STRIDE
		var s1 := start + CHUNK * float(row + 1) / STRIDE
		for side: float in SIDES:
			mark(edges, s0, s1, side * 3.35, 0.09)
	# Fixed global intervals keep dash lengths constant across chunk boundaries.
	for segment in range(floori(start / 13.0), ceili((start + CHUNK) / 13.0)):
		var s0 := maxf(start, float(segment) * 13.0)
		var s1 := minf(start + CHUNK, float(segment) * 13.0 + 4.05)
		if s1 > s0:
			mark(center, s0, s1, 0.0, 0.112)
	add_mesh(parent, edges.commit())
	add_mesh(parent, center.commit())

func make_pine(seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var trunk := begin_surface(bark)
	var foliage := begin_surface(needles)
	var height := rng.randf_range(7.9, 9.7)
	var lean := rng.randf_range(-0.25, 0.25)
	var rings := [Vector2(0.0, 0.245), Vector2(0.20, 0.157), Vector2(0.53, 0.112), Vector2(0.77, 0.065), Vector2(0.99, 0.015)]
	for i in range(rings.size() - 1):
		var ring0: Vector2 = rings[i]
		var ring1: Vector2 = rings[i + 1]
		for side in range(7):
			var a := TAU * float(side) / 7.0
			var b := TAU * float(side + 1) / 7.0
			var d0 := Vector3(cos(a), 0, sin(a))
			var d1 := Vector3(cos(b), 0, sin(b))
			var c0 := Vector3(lean * ring0.x, height * ring0.x, 0.0)
			var c1 := Vector3(lean * ring1.x, height * ring1.x, 0.0)
			quad(trunk, c0 + d0 * ring0.y, c0 + d1 * ring0.y,
				c1 + d1 * ring1.y, c1 + d0 * ring1.y, float(side) / 7.0,
				ring0.x * 3.0, float(side + 1) / 7.0, ring1.x * 3.0, Color.WHITE, Color.WHITE,
				(d0 + d1).normalized())
	for tier in range(10):
		var percent := float(tier) / 10.0
		var base_y := lerpf(1.45, height - 0.15, percent)
		var radius := lerpf(3.47, 0.25, pow(percent, 0.76)) * rng.randf_range(0.83, 1.16)
		var arms := 6 if tier < 5 else (5 if tier < 8 else 4)
		var phase := rng.randf_range(0.0, TAU)
		for arm in range(arms):
			var theta := TAU * float(arm) / arms + phase + rng.randf_range(-0.19, 0.19)
			var axis := Vector3(cos(theta), 0.0, sin(theta))
			var cross := Vector3(-axis.z, 0.0, axis.x)
			var near := Vector3(lean * percent, base_y + rng.randf_range(-0.36, 0.36), 0.0)
			var far := near + axis * radius * rng.randf_range(0.71, 1.13) + Vector3.UP * rng.randf_range(-0.62, 0.57)
			var spread := radius * rng.randf_range(0.25, 0.41)
			var tone := rng.randf_range(0.74, 1.0)
			var tint := Color(tone, tone, tone, 1.0)
			quad(foliage, near - cross * spread, near + cross * spread,
				far + cross * spread + Vector3.UP * spread * 0.27, far - cross * spread - Vector3.UP * spread * 0.27,
				0.0, 1.0, 1.0, 0.0, tint.darkened(0.13), tint)
			quad(foliage, near - Vector3.UP * spread * 0.49, near + Vector3.UP * spread * 0.49,
				far + Vector3.UP * spread * 0.63, far - Vector3.UP * spread * 0.34,
				0.0, 1.0, 1.0, 0.0, tint.darkened(0.1), tint, cross)
	var mesh := trunk.commit()
	foliage.commit(mesh)
	return mesh

func make_forest(parent: Node3D, index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71719 + index * 283
	var start := float(index) * CHUNK
	var variants: Array[Array] = [[], [], []]
	for side: float in SIDES:
		for band_index in range(4):
			var step: float = [7.8, 6.27, 5.15, 4.22][band_index]
			var base_x: float = [8.6, 16.5, 28.4, 44.2][band_index]
			for cell in range(roundi(CHUNK / step)):
				if rng.randf() < 0.12:
					continue
				var s := start + (float(cell) + rng.randf()) * step
				var lateral := side * (base_x + rng.randf_range(-1.35, 4.8 + band_index * 3.2))
				if absf(lateral) < 10.0 and int(s) % 134 < 16:
					continue
				var pos := terrain(s, lateral)
				pos.y -= 0.17
				var scale := rng.randf_range(0.55, 1.37)
				var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(
					Vector3(scale * rng.randf_range(0.72, 1.04), scale, scale))
				variants[rng.randi_range(0, pines.size() - 1)].append(Transform3D(basis, pos))
	for variant in range(pines.size()):
		add_batch(parent, pines[variant], variants[variant])

func add_batch(parent: Node3D, mesh: Mesh, transforms: Array) -> void:
	if transforms.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for index in range(transforms.size()):
		batch.set_instance_transform(index, transforms[index])
	var node := MultiMeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.multimesh = batch
	parent.add_child(node)

func make_details(parent: Node3D, index: int) -> void:
	var start := float(index) * CHUNK
	var posts: Array[Transform3D] = []
	var plates: Array[Transform3D] = []
	for near in [14.0, 46.0]:
		var s: float = start + near
		var basis := Basis(Vector3.UP, heading(s))
		for side: float in SIDES:
			var pos := terrain(s, side * 4.43)
			posts.append(Transform3D(basis, pos + Vector3.UP * 0.39))
			plates.append(Transform3D(basis, pos + Vector3(0.0, 0.66, 0.052)))
	add_batch(parent, post_mesh, posts)
	add_batch(parent, reflector_mesh, plates)
	make_utility_span(parent, index)
	if posmod(index, 6) in [2, 3]:
		make_guardrail(parent, start, 1.0 if posmod(index, 12) < 6 else -1.0)
	if index == 0:
		make_sign(parent, 24.0, 5.2, 0, Vector2(2.2, 1.1), 1.41)
	elif index == 63:
		make_sign(parent, start + 47.0, 5.3, 2, Vector2(2.8, 1.2), 1.75)
	elif index > 0 and index % 3 == 1:
		make_sign(parent, start + 24.0, 4.96, 1, Vector2(1.0, 1.0), 1.84)

func make_puddles(parent: Node3D, index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 49733 + index
	var surface := begin_surface(wet_patch)
	var start := float(index) * CHUNK
	for i in range(8):
		var s := start + 3.0 + i * 8.2 + rng.randf_range(-1.3, 1.3)
		var x := rng.randf_range(-3.09, 3.09)
		var radius_x := rng.randf_range(0.16, 0.42)
		var radius_z := rng.randf_range(0.38, 1.42)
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
	var here := terrain(s, -6.25)
	var there := terrain(next_s, -6.25)
	var pole := add_mesh(parent, pole_mesh)
	pole.position = here + Vector3.UP * 4.06
	var crossarm := add_mesh(parent, crossarm_mesh)
	crossarm.position = here + Vector3.UP * 7.75
	crossarm.rotation.y = heading(s)
	var cables: Array[Transform3D] = []
	for wire in [-0.84, 0.0, 0.84]:
		var a := here + Vector3.UP * 7.79 + Basis(Vector3.UP, heading(s)) * Vector3(wire, 0.0, 0.0)
		var b := there + Vector3.UP * 7.79 + Basis(Vector3.UP, heading(next_s)) * Vector3(wire, 0.0, 0.0)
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

func make_guardrail(parent: Node3D, start: float, side: float) -> void:
	var rails: Array[Transform3D] = []
	var posts: Array[Transform3D] = []
	for segment in range(17):
		var s := start + float(segment) * 4.0
		var a := terrain(s, side * 4.83)
		var b := terrain(s + 4.0, side * 4.83)
		var yaw := heading(s + 2.0)
		var rail_basis := Basis(Vector3.UP, yaw)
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
