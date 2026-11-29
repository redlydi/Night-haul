extends Node3D
## Articulated truck interior. The glTF contains the cab shell and named mechanical pivots.
## Forward is -Z and road level is Y=0. Every control is in the physical cab.

const CAB := preload("res://assets/3d/cab_night.glb")
const GLASS := preload("res://game/cab_glass.gdshader")
const INTERIOR_LAYER := 2
const GLASS_TILT := 0.435
const SWITCHES := {
	"ignition": Vector3(0.101, 1.46, -0.479),
	"radio": Vector3(0.378, 1.615, -0.585),
	"lights": Vector3(0.311, 1.464, -0.528),
	"wipe": Vector3(0.512, 1.464, -0.528),
	"dome": Vector3(0.101, 2.552, -0.885),
}

var wheel: Node3D
var left_wiper: Node3D
var right_wiper: Node3D
var speed_needle: Node3D
var rpm_needle: Node3D
var fuel_needle: Node3D
var temperature_needle: Node3D
var light_rocker: Node3D
var wiper_rocker: Node3D
var dome_rocker: Node3D
var radio_display: Label3D
var glass_material: ShaderMaterial
var dash_light: OmniLight3D
var cabin_fill: OmniLight3D
var dark_trim: Array[Dictionary] = []
var night_level := -1.0
var dome_light: OmniLight3D
var dome_diffuser: StandardMaterial3D
var gauge_faces: Array[StandardMaterial3D] = []
var gauges_powered := true
var lamps: Dictionary = {}
var wipe_elapsed := 20.0
var last_wipe_phase := 0.0
var prior_wipe := Vector2(1.0, 20.0)

func _ready() -> void:
	var model := CAB.instantiate()
	add_child(model)
	wheel = model.find_child("WheelPivot", true, false) as Node3D
	left_wiper = model.find_child("LeftWiper", true, false) as Node3D
	right_wiper = model.find_child("RightWiper", true, false) as Node3D
	speed_needle = model.find_child("SpeedNeedle", true, false) as Node3D
	rpm_needle = model.find_child("RpmNeedle", true, false) as Node3D
	fuel_needle = model.find_child("FuelNeedle", true, false) as Node3D
	temperature_needle = model.find_child("TemperatureNeedle", true, false) as Node3D
	light_rocker = model.find_child("LightsRocker", true, false) as Node3D
	wiper_rocker = model.find_child("WipeRocker", true, false) as Node3D
	dome_rocker = model.find_child("DomeRocker", true, false) as Node3D
	shade_interior(model)
	make_windshield()
	radio_display = Label3D.new()
	radio_display.name = "Radio display"
	radio_display.position = Vector3(0.378, 1.614, -0.586)
	radio_display.font_size = 33
	radio_display.pixel_size = 0.00068
	radio_display.outline_size = 0
	radio_display.double_sided = false
	radio_display.modulate = Color("#98d2b1")
	radio_display.layers = INTERIOR_LAYER
	add_child(radio_display)
	cabin_fill = cabin_light(Vector3(-0.320, 2.29, 0.42), Color("#bac9db"), 0.09, 2.58)
	dash_light = cabin_light(Vector3(-0.35, 1.99, -0.324), Color("#f5bb7c"), 0.14, 0.92)
	dome_light = cabin_light(Vector3(-0.016, 2.49, -0.82), Color("#ffd89f"), 2.6, 2.75)
	set_dome_light(false)
	for key in ["ignition", "lights", "wipe"]:
		var at: Vector3 = SWITCHES[key]
		lamps[key] = switch_lamp(Vector3(at.x + 0.042, at.y - 0.008, -0.564))
	update_cab(0, 0, 0, false, 0, false, 100)

func shade_interior(model: Node3D) -> void:
	var interior_materials: Dictionary = {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = INTERIOR_LAYER
		for surface in range(mesh.get_surface_override_material_count()):
			var source := mesh.get_active_material(surface) as StandardMaterial3D
			if source == null:
				continue
			if not interior_materials.has(source):
				var tuned := source.duplicate() as StandardMaterial3D
				tuned.disable_ambient_light = true
				var powered_dial := source.resource_name.begins_with("Nighttime")
				tuned.emission_energy_multiplier *= 0.85 if powered_dial else 0.32
				if powered_dial:
					gauge_faces.append(tuned)
				elif mesh.name == "DomeLens":
					dome_diffuser = tuned
				else:
					dark_trim.append({"material": tuned, "color": tuned.albedo_color,
						"emission": tuned.emission_energy_multiplier})
				interior_materials[source] = tuned
			mesh.set_surface_override_material(surface, interior_materials[source])

func set_night_level(amount: float) -> void:
	if absf(night_level - amount) < 0.01 and amount < 1.0:
		return
	night_level = amount
	cabin_fill.light_energy = lerpf(0.09, 0.013, amount)
	for trim in dark_trim:
		var material: StandardMaterial3D = trim.material
		var tint: Color = trim.color
		var brightness := lerpf(0.88, 0.42, amount)
		material.albedo_color = Color(tint.r * brightness, tint.g * brightness, tint.b * brightness, tint.a)
		material.emission_energy_multiplier = trim.emission * lerpf(0.78, 0.07, amount)

func interaction_points() -> Dictionary:
	return SWITCHES

func set_dome_light(enabled: bool) -> void:
	dome_light.visible = enabled
	dome_rocker.rotation.x = 0.18 if enabled else -0.18
	dome_diffuser.emission_energy_multiplier = 1.35 if enabled else 0.07

func set_radio_display(line: String) -> void:
	if radio_display.text != line:
		radio_display.text = line

func update_cab(speed: float, steering: float, wiper_phase: float, ignition: bool, radio: int,
		lamps_on: bool, integrity: float, fuel_ratio: float = 0.72,
		engine_temperature_ratio: float = 0.0, delta: float = 0.0) -> void:
	wheel.basis = Basis(Vector3.RIGHT, -0.25) * Basis(Vector3.BACK, -steering * 1.75)
	var sweep := sin(clampf(wiper_phase, 0.0, 1.0) * PI)
	left_wiper.basis = Basis(Vector3.RIGHT, GLASS_TILT) * Basis(Vector3.BACK, -0.05 - sweep * 1.60)
	right_wiper.basis = Basis(Vector3.RIGHT, GLASS_TILT) * Basis(Vector3.BACK, -0.03 - sweep * 1.41)
	speed_needle.rotation.z = dial_angle(speed / 120.0)
	var rpm_ratio := 0.0
	if ignition:
		var gear_speed := 24.0
		var gear_ratio := clampf(speed / gear_speed, 0.0, 1.0) if speed < gear_speed else fposmod(speed, gear_speed) / gear_speed
		rpm_ratio = lerpf(0.155 if speed < gear_speed else 0.34, 0.63, gear_ratio)
	rpm_needle.rotation.z = dial_angle(rpm_ratio)
	fuel_needle.rotation.z = dial_angle(fuel_ratio if ignition else 0.0)
	temperature_needle.rotation.z = dial_angle(engine_temperature_ratio if ignition else 0.0)
	if gauges_powered != ignition:
		gauges_powered = ignition
		for face in gauge_faces:
			face.emission_energy_multiplier = 0.85 if ignition else 0.015
	dash_light.light_energy = lerpf(0.17, 0.05, clampf(night_level, 0.0, 1.0)) if ignition else 0.014
	radio_display.visible = radio > 0
	light_rocker.rotation.x = 0.22 if lamps_on else -0.22
	wiper_rocker.rotation.x = 0.22 if wiper_phase > 0.0 else -0.22
	lamps["ignition"].visible = ignition
	lamps["lights"].visible = lamps_on
	lamps["wipe"].visible = wiper_phase > 0.0
	update_glass_wake(wiper_phase, delta)
	glass_material.set_shader_parameter("speed", speed / 120.0)
	glass_material.set_shader_parameter("damage", (100.0 - integrity) / 100.0)
	glass_material.set_shader_parameter("headlamps", 1.0 if lamps_on else 0.0)

func update_glass_wake(wiper_phase: float, delta: float) -> void:
	if wiper_phase > 0.0 and (last_wipe_phase == 0.0 or wiper_phase < last_wipe_phase):
		prior_wipe = Vector2(last_wipe_phase if last_wipe_phase > 0.0 else 1.0, wipe_elapsed)
	prior_wipe.y = minf(prior_wipe.y + delta, 20.0)
	if wiper_phase > 0.0:
		wipe_elapsed = wiper_phase * 0.8
	else:
		wipe_elapsed = minf(wipe_elapsed + delta, 20.0)
	glass_material.set_shader_parameter("wiper_phase", wiper_phase)
	glass_material.set_shader_parameter("wipe_elapsed", wipe_elapsed)
	glass_material.set_shader_parameter("prior_wipe", prior_wipe)
	last_wipe_phase = wiper_phase

func dial_angle(ratio: float) -> float:
	return deg_to_rad(225.0 - 270.0 * clampf(ratio, 0.0, 1.0))

func cabin_light(at: Vector3, tint: Color, energy: float, distance: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_cull_mask = INTERIOR_LAYER
	light.light_energy = energy
	light.omni_range = distance
	light.omni_attenuation = 1.9
	light.shadow_enabled = false
	add_child(light)
	return light

func switch_lamp(at: Vector3) -> MeshInstance3D:
	var light := MeshInstance3D.new()
	var badge := QuadMesh.new()
	badge.size = Vector2(0.009, 0.008)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#db8743")
	light.mesh = badge
	light.material_override = material
	light.position = at
	light.layers = INTERIOR_LAYER
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(light)
	return light

func make_windshield() -> void:
	var windshield := MeshInstance3D.new()
	windshield.name = "Rain glass"
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := [
		Vector3(-1.112, 1.697, -1.478), Vector3(1.112, 1.697, -1.478),
		Vector3(1.015, 2.597, -1.056), Vector3(-1.015, 2.597, -1.056),
	]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in [0, 1, 2, 0, 2, 3]:
		builder.set_uv(uvs[i])
		builder.add_vertex(points[i])
	windshield.mesh = builder.commit()
	glass_material = ShaderMaterial.new()
	glass_material.shader = GLASS
	windshield.material_override = glass_material
	windshield.layers = INTERIOR_LAYER
	windshield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(windshield)
