extends RefCounted
## Adds small woodland props to each streamed road chunk.

const FERN_SCENE := preload("res://assets/3d/forest/undergrowth/roadside_fern.glb")
const SHRUB_SCENE := preload("res://assets/3d/forest/undergrowth/woodland_shrub.glb")
const STONE_SCENE := preload("res://assets/3d/forest/undergrowth/mossy_stones.glb")
const TRUNK_SCENE := preload("res://assets/3d/forest/undergrowth/fallen_trunk.glb")

var meshes := {}

func _init() -> void:
	for scene: PackedScene in [FERN_SCENE, SHRUB_SCENE, STONE_SCENE, TRUNK_SCENE]:
		var root := scene.instantiate()
		if root is MeshInstance3D:
			meshes[root.name] = root.mesh
		for instance: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			meshes[instance.name] = instance.mesh
		root.free()

func add_to_chunk(route: Node3D, chunk: Node3D, index: int, length_metres: float,
		edge: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 672175 + index * 11939
	var start := index * length_metres
	var cells := maxi(1, roundi(length_metres / 9.5))
	var cell_length := length_metres / cells
	for side: float in [-1.0, 1.0]:
		var ferns: Array[Transform3D] = []
		var shrubs: Array[Transform3D] = []
		var stones: Array[Transform3D] = []
		var boulders: Array[Transform3D] = []
		var trunks: Array[Transform3D] = []
		for cell in range(cells):
			var distance := start + (cell + rng.randf_range(0.24, 0.76)) * cell_length
			var verge := rng.randf_range(3.0, 7.8)
			if rng.randf() < 0.72:
				# Small colonies gather along the ditch rather than forming an even row.
				var patch_size := rng.randi_range(1, 3)
				for frond in range(patch_size):
					var patch_distance := distance + (float(frond) - (patch_size - 1) * 0.5) * 1.45
					var lateral := side * (edge + verge + rng.randf_range(-0.7, 1.0))
					ferns.append(_place(route, rng, patch_distance, lateral, rng.randf_range(1.25, 2.45), 0.09))
			if rng.randf() < 0.80:
				var lateral := side * (edge + verge + rng.randf_range(1.8, 6.6))
				shrubs.append(_place(route, rng, distance, lateral, rng.randf_range(0.73, 1.62), 0.13))
			if rng.randf() < 0.46:
				var lateral := side * (edge + rng.randf_range(3.4, 11.0))
				if rng.randf() < 0.69:
					stones.append(_place(route, rng, distance, lateral, rng.randf_range(0.39, 0.91), 0.07))
				else:
					boulders.append(_place(route, rng, distance, lateral, rng.randf_range(0.62, 1.17), 0.13))
		if rng.randf() < 0.66:
			var distance := start + length_metres * rng.randf_range(0.18, 0.82)
			var lateral := side * (edge + rng.randf_range(5.3, 12.0))
			trunks.append(_place_trunk(route, rng, distance, lateral))
		var suffix := "Left" if side < 0.0 else "Right"
		_add_batch(route, chunk, &"Fern", suffix, ferns, 56.0)
		_add_batch(route, chunk, &"Shrub", suffix, shrubs, 82.0)
		_add_batch(route, chunk, &"MossStone", suffix, stones, 73.0)
		_add_batch(route, chunk, &"MossBoulder", suffix, boulders, 91.0)
		_add_batch(route, chunk, &"FallenTrunk", suffix, trunks, 91.0)

func _place(route: Node3D, rng: RandomNumberGenerator, distance: float, lateral: float,
		scale: float, sink: float) -> Transform3D:
	var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale)
	var ground: Vector3 = route.terrain(distance, lateral)
	return Transform3D(basis, ground - Vector3.UP * sink)

func _place_trunk(route: Node3D, rng: RandomNumberGenerator, distance: float,
		lateral: float) -> Transform3D:
	var angle := rng.randf_range(0.0, TAU)
	var scale := rng.randf_range(0.82, 1.22)
	var along := sin(angle) * 1.6 * scale
	var across := cos(angle) * 1.6 * scale
	var top: Vector3 = route.terrain(distance + along, lateral + across)
	var bottom: Vector3 = route.terrain(distance - along, lateral - across)
	var axis := (top - bottom).normalized()
	var cross := axis.cross(Vector3.UP).normalized()
	var basis := Basis(axis, cross.cross(axis), cross).scaled(Vector3.ONE * scale)
	var ground: Vector3 = route.terrain(distance, lateral)
	return Transform3D(basis, ground - Vector3.UP * 0.13)

func _add_batch(route: Node3D, chunk: Node3D, mesh_name: StringName, suffix: String,
		transforms: Array[Transform3D], far_range: float) -> void:
	if transforms.is_empty():
		return
	var batch: MultiMeshInstance3D = route.forest_batch(chunk, meshes[mesh_name], transforms, 0.0, far_range)
	batch.name = str(mesh_name) + suffix
