extends Node3D

func _ready() -> void:
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("#151a1c")
	cloth.roughness = 0.97
	var skin := cloth.duplicate() as StandardMaterial3D
	skin.albedo_color = Color("#4d4742")
	if name == "MirrorFigure":
		cloth.emission_enabled = true
		cloth.emission = Color("#485661")
		cloth.emission_energy_multiplier = 0.23
		skin.emission_enabled = true
		skin.emission = Color("#89989a")
		skin.emission_energy_multiplier = 0.32
	part(Vector3(0, 1.23, 0), 0.24, 0.66, Vector3(1, 1, 0.66), cloth)
	part(Vector3(-0.015, 1.72, -0.02), 0.113, 0.255, Vector3(0.87, 1, 0.91), skin)
	for side in [-1.0, 1.0]:
		part(Vector3(side * 0.107, 0.46, 0), 0.095, 0.9, Vector3(1, 1, 0.94), cloth)
		var arm := part(Vector3(side * 0.231, 1.10, 0.02), 0.065, 0.66, Vector3.ONE, cloth)
		arm.rotation.z = side * 0.081

func part(at: Vector3, radius: float, height: float, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 4
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.layers = 1 << 2 if name == "MirrorFigure" else 1
	node.scale = dimensions
	node.position = at
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
