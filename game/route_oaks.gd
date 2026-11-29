extends RefCounted

const OAK := preload("res://assets/3d/forest/rain_oak.glb")
const OAK_FAR := preload("res://assets/3d/forest/rain_oak_far.glb")
const RoadProfile := preload("res://game/route_profile.gd")
const LOD_DISTANCE := 56.0
const VIEW_DISTANCE := 168.0
const CROWN_CLEARANCE := 9.5

## Route distance, setback from pavement, height variation and yaw in radians.
const LANDMARKS := [
	Vector4(61.0, -8.0, 1.04, 1.1),
	Vector4(164.0, 8.7, 0.96, 3.8),
	Vector4(318.0, -8.2, 1.07, 0.5),
	Vector4(675.0, 10.6, 1.01, 4.3),
	Vector4(1016.0, -9.5, 0.97, 2.1),
	Vector4(1398.0, 8.3, 1.06, 2.7),
	Vector4(1752.0, -10.1, 1.00, 5.3),
	Vector4(2168.0, 9.6, 0.95, 0.4),
	Vector4(2484.0, -6.8, 1.03, 2.4),
	Vector4(2855.0, 9.9, 1.08, 1.3),
	Vector4(3190.0, -8.7, 0.98, 4.9),
	Vector4(3572.0, 8.5, 1.01, 3.4),
	Vector4(3936.0, -8.1, 1.04, 5.7),
	Vector4(4229.0, 6.9, 0.97, 4.0),
]

static var close_mesh: Mesh
static var far_mesh: Mesh
static var lod_bounds: AABB

static func add_to_chunk(route: Node3D, chunk: Node3D, index: int, length: float) -> void:
	for site: Vector4 in LANDMARKS:
		if floori(site.x / length) != index:
			continue
		if close_mesh == null:
			close_mesh = _imported_mesh(OAK)
			far_mesh = _imported_mesh(OAK_FAR)
			lod_bounds = close_mesh.get_aabb().merge(far_mesh.get_aabb())
		var oak := Node3D.new()
		oak.name = "RainOak_%d" % int(site.x)
		oak.position = route.terrain(site.x, _lateral(site)) - Vector3.UP * 0.14
		oak.rotation.y = site.w
		oak.scale = Vector3.ONE * site.z
		chunk.add_child(oak)
		_add_lod(oak, close_mesh, 0.0, LOD_DISTANCE)
		_add_lod(oak, far_mesh, LOD_DISTANCE, VIEW_DISTANCE)

static func has_landmark_near(distance: float, lateral: float) -> bool:
	for site: Vector4 in LANDMARKS:
		if absf(distance - site.x) > CROWN_CLEARANCE:
			continue
		if Vector2(distance - site.x, lateral - _lateral(site)).length_squared() < CROWN_CLEARANCE * CROWN_CLEARANCE:
			return true
	return false

static func _lateral(site: Vector4) -> float:
	return site.y + signf(site.y) * RoadProfile.PAVEMENT_EDGE

static func _imported_mesh(scene: PackedScene) -> Mesh:
	var imported := scene.instantiate()
	var instance := imported as MeshInstance3D
	if instance == null:
		instance = imported.find_child("RainOak", true, false) as MeshInstance3D
	var mesh := instance.mesh
	imported.free()
	return mesh

static func _add_lod(parent: Node3D, mesh: Mesh, begin: float, end: float) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.custom_aabb = lod_bounds
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_begin = begin
	instance.visibility_range_end = end
	parent.add_child(instance)
