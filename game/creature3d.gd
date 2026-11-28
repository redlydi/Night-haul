extends Node3D
## The crawler is built from original, tapered, vertex-painted surfaces.
## Negative Z faces the player. Body joints, jaw and feet are genuine 3D pivots.

const GRAIN := preload("res://assets/3d/creature_hide.png")
const HIDE := Color("#90928b")
const TENDON := Color("#a6a69b")
const BONE := Color("#d1cab9")
const CREVICE := Color("#252326")
const GUM := Color("#443537")
const TAU_STEPS := 12

var surface: StandardMaterial3D
var spine: Node3D
var head: Node3D
var jaw: Node3D
var crest: MeshInstance3D
var hunter := false
var limbs: Array[Dictionary] = []

func _ready() -> void:
	surface = StandardMaterial3D.new()
	surface.vertex_color_use_as_albedo = true
	surface.albedo_texture = GRAIN
	surface.uv1_triplanar = true
	surface.uv1_scale = Vector3(2.2, 1.8, 2.8)
	surface.roughness = 0.67
	spine = pivot(self, "Spine")
	var trunk := builder()
	loft(trunk, [
		ring(0, 1.19, -0.67, 0.045, 0.052), ring(0, 1.28, -0.54, 0.12, 0.105),
		ring(0, 1.27, -0.39, 0.24, 0.20), ring(0, 1.21, -0.15, 0.28, 0.24),
		ring(0, 1.04, 0.12, 0.19, 0.19), ring(0, 0.93, 0.34, 0.14, 0.12),
		ring(0, 0.91, 0.52, 0.21, 0.15), ring(0, 0.88, 0.66, 0.13, 0.11),
		ring(0, 0.85, 0.73, 0.025, 0.025),
	], HIDE)
	for side: float in [-1.0, 1.0]:
		loft(trunk, [
			ring(side * 0.12, 1.29, -0.54, 0.04, 0.06),
			ring(side * 0.19, 1.34, -0.38, 0.09, 0.16),
			ring(side * 0.22, 1.40, -0.17, 0.072, 0.10),
			ring(side * 0.14, 1.21, 0.03, 0.03, 0.04),
		], TENDON.darkened(0.12), 8)
		# Raised ridges follow each rib across the flank.
		for i in range(5):
			var z := -0.22 + i * 0.085
			var y := 1.37 - i * 0.046
			var x := side * (0.255 - i * 0.022)
			loft(trunk, [
				ring(x * 0.62, y + 0.063, z - 0.01, 0.017, 0.020),
				ring(x, y + 0.012, z - 0.045, 0.031, 0.028),
				ring(x * 1.04, y - 0.068, z + 0.006, 0.029, 0.025),
				ring(x * 0.76, y - 0.15, z + 0.081, 0.018, 0.018),
			], TENDON.darkened(0.09), 6)
	for i in range(7):
		var z := -0.38 + i * 0.137
		var y := 1.48 - i * 0.067
		loft(trunk, [
			ring(0, y, z - 0.035, 0.036, 0.032),
			ring(0, y + 0.018, z, 0.061 if i < 3 else 0.045, 0.078 if i < 3 else 0.057),
			ring(0, y - 0.003, z + 0.077, 0.024, 0.025),
		], BONE.darkened(0.22), 7)
	mesh(spine, trunk, "Ribcage")
	head = pivot(spine, "Skull")
	head.position = Vector3(0, 1.258, -0.62)
	build_head()
	build_crest()
	for rear in [false, true]:
		for side: float in [-1.0, 1.0]:
			limbs.append(build_leg(side, rear))
	animate("stalk", 0.0, 0.0)

func set_variant(index: int) -> void:
	var is_hunter := index == 1
	if is_hunter == hunter or not is_instance_valid(crest):
		return
	hunter = is_hunter
	crest.visible = hunter
	head.scale = Vector3(0.89, 1.08, 1.23) if hunter else Vector3.ONE
	surface.albedo_color = Color("#c8cdc2") if hunter else Color.WHITE

func animate(state: String, time: float, progress: float) -> void:
	if not is_instance_valid(spine):
		return
	var amount := clampf(progress, 0.0, 1.0)
	var cycle := time * (9.5 if state == "flee" else (8.2 if hunter else 6.7))
	var bob := sin(cycle * 2.0) * 0.029
	spine.position = Vector3(sin(cycle) * 0.028, bob, 0)
	spine.rotation = Vector3(bob * 0.7, sin(cycle) * 0.04, sin(cycle) * 0.055)
	head.rotation = Vector3(-0.08 + sin(cycle + 0.9) * 0.10, sin(time * 2.4) * 0.12, 0.0)
	jaw.rotation.x = -0.035
	match state:
		"leap":
			spine.position = Vector3(0, sin(amount * PI * 0.76) * 0.38, 0)
			spine.rotation = Vector3(lerpf(-0.54, 0.12, amount), sin(amount * PI) * 0.10, -amount * 0.08)
			head.rotation = Vector3(0.13, 0.0, 0.04)
			jaw.rotation.x = -0.2 - 0.51 * amount
		"grip":
			spine.position = Vector3(0.033 * sin(time * 13.8), 0.16 + 0.045 * sin(time * 19.0), 0)
			spine.rotation = Vector3(-0.21 + sin(time * 11.0) * 0.12, sin(time * 7.0) * 0.12, sin(time * 8.0) * 0.14)
			head.rotation = Vector3(0.24 + sin(time * 17.0) * 0.14, sin(time * 13.0) * 0.16, sin(time * 8.0) * 0.21)
			jaw.rotation.x = -0.63 - sin(time * 24.0) * 0.09
		"shed", "hit":
			spine.position.y = maxf(0.0, sin(amount * PI) * 0.35)
			spine.rotation = Vector3(0.27 * amount, -0.34 * amount, -1.36 * amount)
			head.rotation = Vector3(0.35, -0.31, 0.33)
			jaw.rotation.x = -0.69 * (1.0 - amount)
		"flee":
			head.rotation = Vector3(-0.20, sin(time * 5.0) * 0.14, -0.08)
			jaw.rotation.x = -0.13 - cos(cycle) * 0.09
	for i in range(limbs.size()):
		pose_leg(limbs[i], state, cycle + i * PI - (0.68 if i >= 2 else 0.0), amount)

func pose_leg(leg: Dictionary, state: String, phase: float, amount: float) -> void:
	var side: float = leg.side
	var rear: bool = leg.rear
	var stride := 0.34 if state == "flee" else 0.23
	var kick := sin(phase)
	var lift := maxf(cos(phase), 0.0) * 0.13
	var attach := Vector3(side * (0.17 if rear else 0.21), 0.94 if rear else 1.25, 0.49 if rear else -0.29)
	var elbow := Vector3(side * (0.30 if rear else 0.39), 0.54 if rear else 0.70, 0.27 if rear else -0.13)
	var wrist := Vector3(side * (0.39 if rear else 0.49), 0.050 + lift, (0.56 if rear else -0.56) + kick * stride)
	elbow.z += kick * (0.12 if rear else 0.16)
	elbow.y += lift * 0.20
	if state in ["leap", "grip"]:
		var reach := smoothstep(0.0, 0.77, amount) if state == "leap" else 1.0
		if rear:
			elbow = elbow.lerp(Vector3(side * 0.37, 0.66, 0.88), reach)
			wrist = wrist.lerp(Vector3(side * 0.35, 0.31, 1.01), reach)
		else:
			var rake := sin(phase * 2.7) * 0.12 if state == "grip" else 0.0
			elbow = elbow.lerp(Vector3(side * 0.57, 1.41 + rake, -0.48), reach)
			wrist = wrist.lerp(Vector3(side * 0.67, 1.55 + rake * 1.75, -1.12), reach)
	elif state in ["shed", "hit"]:
		elbow += Vector3(side * 0.13, 0.29, 0.17 * side) * amount
		wrist += Vector3(side * 0.28, 0.18 + 0.40 * amount, 0.34 * side) * amount
	point_segment(leg.upper, attach, elbow)
	point_segment(leg.lower, elbow, wrist)
	var foot: Node3D = leg.foot
	foot.position = wrist
	foot.rotation = Vector3(-lift * 3.5, side * (0.18 if rear else 0.20), side * 0.10)
	if state in ["leap", "grip"] and not rear:
		foot.rotation = Vector3(-0.96 * (amount if state == "leap" else 1.0), side * 0.38, -side * 0.36)

func point_segment(node: Node3D, near: Vector3, far: Vector3) -> void:
	var delta := far - near
	node.position = near
	node.quaternion = Quaternion(Vector3.DOWN, delta.normalized())
	node.scale = Vector3(1.0, delta.length(), 1.0)

func build_leg(side: float, rear: bool) -> Dictionary:
	var upper := builder()
	var widths := Vector2(0.134, 0.091) if rear else Vector2(0.118, 0.091)
	loft(upper, [
		ring(0, 0.08, 0, 0.056, 0.058), ring(0, -0.06, 0.005, widths.x, widths.y),
		ring(side * 0.022, -0.34, 0.026, widths.x * 0.87, widths.y * 1.04),
		ring(0, -0.72, 0.016, 0.061, 0.066), ring(0, -0.96, 0.008, 0.058, 0.052),
		ring(0, -1.04, 0, 0.034, 0.030),
	], HIDE.darkened(0.06), 11)

	var lower := builder()
	loft(lower, [
		ring(0, 0.066, 0, 0.032, 0.033), ring(0, -0.04, 0, 0.071, 0.066),
		ring(side * 0.013, -0.21, -0.012, 0.064, 0.050),
		ring(side * 0.019, -0.59, -0.010, 0.042, 0.039),
		ring(0, -0.88, 0.005, 0.026, 0.025), ring(0, -0.993, 0, 0.039, 0.034),
		ring(0, -1.05, 0, 0.025, 0.028),
	], HIDE, 10)
	loft(lower, [
		ring(side * 0.018, -0.15, -0.052, 0.020, 0.017),
		ring(side * 0.026, -0.35, -0.050, 0.019, 0.015),
		ring(side * 0.016, -0.79, -0.022, 0.011, 0.014),
		ring(0, -1.0, -0.026, 0.012, 0.010),
	], TENDON, 6)

	var hand := builder()
	var hand_scale := 0.68 if rear else 1.0
	loft(hand, [
		ring(0, 0.022, 0.045, 0.024, 0.028), ring(0, 0.014, -0.031, 0.059, 0.039),
		ring(0, -0.008, -0.092, 0.087 * hand_scale, 0.036),
		ring(0, -0.008, -0.128, 0.054 * hand_scale, 0.021),
	], TENDON.darkened(0.09), 9)
	var digits := 3 if rear else 4
	for i in range(digits):
		var fan := (i - (digits - 1.0) / 2.0) / (digits - 1.0) * 2.0
		var reach := (0.22 - absf(fan) * 0.047) * hand_scale
		loft(hand, [
			ring(fan * 0.055 * hand_scale, -0.008, -0.090, 0.019, 0.021),
			ring(fan * 0.084 * hand_scale, 0.010, -0.146, 0.019, 0.018),
			ring(fan * 0.107 * hand_scale, -0.005, -0.098 - reach * 0.57, 0.012, 0.013),
			ring(fan * 0.118 * hand_scale, -0.027, -0.097 - reach * 0.80, 0.010, 0.009),
		], HIDE.darkened(0.12), 6)
		loft(hand, [
			ring(fan * 0.118 * hand_scale, -0.025, -0.084 - reach * 0.80, 0.012, 0.010),
			ring(fan * 0.123 * hand_scale, -0.027, -0.094 - reach * 0.91, 0.009, 0.008),
			ring(fan * 0.127 * hand_scale, -0.055, -0.097 - reach, 0.001, 0.001),
		], BONE.darkened(0.18), 5)
	return {
		"upper": mesh(spine, upper, "UpperLimb"), "lower": mesh(spine, lower, "LowerLimb"),
		"foot": mesh(spine, hand, "Claws"), "side": side, "rear": rear,
	}

func build_head() -> void:
	var shell := builder()
	loft(shell, [
		ring(0, -0.187, -0.447, 0.026, 0.021), ring(0, -0.164, -0.408, 0.074, 0.039),
		ring(0, -0.092, -0.321, 0.079, 0.069), ring(0, -0.029, -0.214, 0.093, 0.11),
		ring(0, 0.027, -0.123, 0.157, 0.155), ring(0, 0.049, 0.005, 0.162, 0.163),
		ring(0, 0.029, 0.092, 0.122, 0.105), ring(0, 0.006, 0.142, 0.061, 0.065),
	], BONE)
	for side: float in [-1.0, 1.0]:
		# The shape reads as a bone plate above a deep ocular recess.
		loft(shell, [
			ring(side * 0.045, -0.013, -0.338, 0.027, 0.024),
			ring(side * 0.094, 0.048, -0.234, 0.060, 0.034),
			ring(side * 0.133, 0.100, -0.155, 0.059, 0.046),
			ring(side * 0.13, 0.071, -0.047, 0.040, 0.036),
		], BONE.lightened(0.14), 8)
		loft(shell, [
			ring(side * 0.064, -0.162, -0.313, 0.038, 0.022),
			ring(side * 0.114, -0.103, -0.214, 0.052, 0.035),
			ring(side * 0.147, -0.049, -0.093, 0.040, 0.037),
			ring(side * 0.109, -0.039, 0.012, 0.033, 0.026),
		], BONE.darkened(0.13), 8)
		loft(shell, [
			ring(side * 0.105, -0.015, -0.250, 0.014, 0.014),
			ring(side * 0.118, 0.002, -0.219, 0.048, 0.035),
			ring(side * 0.138, 0.030, -0.140, 0.038, 0.035),
			ring(side * 0.131, 0.038, -0.097, 0.019, 0.015),
		], CREVICE, 9)
		# Short swept crest and hollow nasal channels.
		loft(shell, [
			ring(side * 0.12, 0.124, -0.056, 0.044, 0.051),
			ring(side * 0.17, 0.158, 0.008, 0.045, 0.039),
			ring(side * 0.207, 0.191, 0.098, 0.023, 0.025),
			ring(side * 0.219, 0.198, 0.156, 0.003, 0.003),
		], TENDON, 8)
		loft(shell, [
			ring(side * 0.022, -0.175, -0.438, 0.012, 0.012),
			ring(side * 0.041, -0.147, -0.408, 0.019, 0.018),
			ring(side * 0.048, -0.124, -0.366, 0.012, 0.014),
			ring(side * 0.047, -0.105, -0.349, 0.003, 0.004),
		], CREVICE, 6)
		for tooth in range(5):
			var z := -0.398 + tooth * 0.033
			var x := side * (0.05 + tooth * 0.006)
			var y := -0.177 + tooth * 0.013
			loft(shell, [
				ring(x, y, z, 0.010, 0.012), ring(x, y - 0.024, z - 0.001, 0.007, 0.008),
				ring(x + side * 0.004, y - (0.047 if tooth == 1 else 0.031), z + 0.006, 0.001, 0.002),
			], BONE.lightened(0.20), 5)
	mesh(head, shell, "Cranium")

	var iris := builder()
	for side: float in [-1.0, 1.0]:
		loft(iris, [
			ring(side * 0.133, -0.003, -0.248, 0.006, 0.007),
			ring(side * 0.134, -0.002, -0.241, 0.016, 0.011),
			ring(side * 0.137, 0.001, -0.234, 0.011, 0.008),
		], Color("#ffe1a1"), 8)
	var glints := mesh(head, iris, "ReflectiveEyes")
	var reflect := surface.duplicate() as StandardMaterial3D
	reflect.emission_enabled = true
	reflect.emission = Color("#d7be83")
	reflect.emission_energy_multiplier = 0.57
	glints.material_override = reflect

	jaw = pivot(head, "Jaw")
	jaw.position = Vector3(0, -0.115, -0.019)
	var lower := builder()
	loft(lower, [
		ring(0, -0.083, -0.404, 0.025, 0.017), ring(0, -0.089, -0.359, 0.064, 0.027),
		ring(0, -0.066, -0.212, 0.089, 0.025), ring(0, -0.020, -0.075, 0.096, 0.039),
		ring(0, 0.012, 0.008, 0.058, 0.022),
	], GUM)
	for side: float in [-1.0, 1.0]:
		loft(lower, [
			ring(side * 0.032, -0.093, -0.385, 0.019, 0.019),
			ring(side * 0.072, -0.103, -0.299, 0.024, 0.024),
			ring(side * 0.099, -0.077, -0.153, 0.027, 0.026),
			ring(side * 0.102, -0.026, -0.003, 0.025, 0.035),
		], BONE.darkened(0.20), 8)
		for tooth in range(5):
			var z := -0.355 + tooth * 0.034
			var x := side * (0.060 + tooth * 0.007)
			var y := -0.078 + tooth * 0.007
			loft(lower, [
				ring(x, y, z, 0.012, 0.013), ring(x, y + 0.013, z, 0.008, 0.010),
				ring(x - side * 0.005, y + 0.024, z + 0.006, 0.002, 0.002),
			], BONE, 5)
	mesh(jaw, lower, "Mandible")

func build_crest() -> void:
	var spikes := builder()
	for side: float in [-1.0, 1.0]:
		loft(spikes, [
			ring(side * 0.115, 0.105, -0.037, 0.046, 0.043),
			ring(side * 0.175, 0.186, 0.001, 0.061, 0.044),
			ring(side * 0.23, 0.285, 0.086, 0.039, 0.031),
			ring(side * 0.26, 0.341, 0.211, 0.023, 0.020),
			ring(side * 0.288, 0.374, 0.292, 0.003, 0.002),
		], BONE.darkened(0.19), 8)
		loft(spikes, [
			ring(side * 0.174, 0.203, 0.046, 0.041, 0.031),
			ring(side * 0.224, 0.267, 0.020, 0.022, 0.018),
			ring(side * 0.248, 0.296, -0.045, 0.003, 0.004),
		], TENDON, 7)
	crest = mesh(head, spikes, "HunterCrest")
	crest.hide()

func pivot(parent: Node3D, node_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	parent.add_child(node)
	return node

func ring(x: float, y: float, z: float, width: float, height: float) -> Array:
	return [Vector3(x, y, z), width, height]

func builder() -> SurfaceTool:
	var result := SurfaceTool.new()
	result.begin(Mesh.PRIMITIVE_TRIANGLES)
	return result

func mesh(parent: Node3D, geometry: SurfaceTool, node_name: String) -> MeshInstance3D:
	geometry.index()
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = geometry.commit()
	node.material_override = surface
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

# Cross-sections are oriented around the local centerline. Painting each vertex
# with several deterministic wavelengths gives the hide variation under a lamp.
func loft(geometry: SurfaceTool, rings: Array, tint: Color, segments: int = TAU_STEPS) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for i in range(rings.size()):
		var center: Vector3 = rings[i][0]
		var before: Vector3 = rings[maxi(i - 1, 0)][0]
		var after: Vector3 = rings[mini(i + 1, rings.size() - 1)][0]
		var tangent := (after - before).normalized()
		var lateral := (Vector3.RIGHT - tangent * tangent.x).normalized()
		var vertical := tangent.cross(lateral).normalized()
		for j in range(segments):
			var angle := TAU * j / segments
			var wave := 1.0 + 0.085 * sin(j * 3.8 + i * 1.38)
			var normal := (lateral * cos(angle) + vertical * sin(angle)).normalized()
			var point: Vector3 = center + (lateral * (cos(angle) * rings[i][1]) + vertical * (sin(angle) * rings[i][2])) * wave
			var mottled := 0.87 + normal.y * 0.10 + sin(point.dot(Vector3(38.3, 59.8, 21.4))) * 0.07
			mottled += sin(point.dot(Vector3(101.3, 211.5, 167.6))) * 0.045 + cos(angle * 3.0 + i * 0.71) * 0.044
			points.append(point)
			normals.append(normal)
			colors.append(Color(tint.r * mottled, tint.g * mottled, tint.b * mottled, 1))
	for i in range(rings.size() - 1):
		for j in range(segments):
			var a := i * segments + j
			var b := i * segments + (j + 1) % segments
			var c := a + segments
			var d := b + segments
			triangle(geometry, points, normals, colors, a, b, c)
			triangle(geometry, points, normals, colors, b, d, c)
	for j in range(1, segments - 1):
		var last := (rings.size() - 1) * segments
		cap(geometry, points, colors, 0, j, j + 1, (rings[0][0] - rings[1][0]).normalized())
		cap(geometry, points, colors, last, last + j, last + j + 1, (rings[-1][0] - rings[-2][0]).normalized())

func triangle(geometry: SurfaceTool, points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, a: int, b: int, c: int) -> void:
	var backwards := (points[b] - points[a]).cross(points[c] - points[a]).dot(normals[a] + normals[b] + normals[c]) > 0.0
	for index in [a, c if backwards else b, b if backwards else c]:
		geometry.set_normal(normals[index])
		geometry.set_color(colors[index])
		geometry.add_vertex(points[index])

func cap(geometry: SurfaceTool, points: PackedVector3Array, colors: PackedColorArray, a: int, b: int, c: int, normal: Vector3) -> void:
	var backwards := (points[b] - points[a]).cross(points[c] - points[a]).dot(normal) > 0.0
	for index in [a, c if backwards else b, b if backwards else c]:
		geometry.set_normal(normal)
		geometry.set_color(colors[index])
		geometry.add_vertex(points[index])
