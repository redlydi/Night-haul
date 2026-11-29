extends Node3D

func _ready() -> void:
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("#212627")
	cloth.emission_enabled = true
	cloth.emission = Color("#66787e")
	cloth.emission_energy_multiplier = 0.17
	cloth.roughness = 0.97
	var skin := cloth.duplicate() as StandardMaterial3D
	skin.albedo_color = Color("#4d4742")
	if name == "MirrorFigure":
		cloth.emission_enabled = true
		cloth.emission = Color("#6b7d80")
		cloth.emission_energy_multiplier = 0.48
		skin.emission_enabled = true
		skin.emission = Color("#89989a")
		skin.emission_energy_multiplier = 0.67
	part(Vector3(0, 1.22, 0), 0.273, 0.79, Vector3(1, 1, 0.68), cloth)
	part(Vector3(0, 0.86, 0.025), 0.247, 0.47, Vector3(1.0, 1.0, 0.75), cloth)
	part(Vector3(-0.015, 1.55, -0.01), 0.103, 0.22, Vector3.ONE, cloth)
	part(Vector3(-0.015, 1.72, -0.02), 0.113, 0.255, Vector3(0.87, 1, 0.91), skin)
	for side in [-1.0, 1.0]:
		part(Vector3(side * 0.107, 0.46, 0), 0.095, 0.9, Vector3(1, 1, 0.94), cloth)
		var arm := part(Vector3(side * 0.267, 1.14, 0.02), 0.065, 0.66, Vector3.ONE, cloth)
		arm.rotation.z = 0.13 if side > 0.0 else -0.34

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
