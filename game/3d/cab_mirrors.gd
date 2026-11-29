extends Node3D

const MIRROR_SHADER := preload("res://game/3d/cab_mirror.gdshader")
const EXTERIOR_LAYER := 1
const REFRESH_SECONDS := 0.05

class RearView:
	var glass: MeshInstance3D
	var bounds: AABB
	var viewport: SubViewport
	var camera: Camera3D
	var material: ShaderMaterial
	var pose: Transform3D
	var refresh_in := 0.0

var driver_camera: Camera3D
var views: Array[RearView] = []

func install(cab: Node3D, main_camera: Camera3D) -> void:
	driver_camera = main_camera
	if DisplayServer.get_name() == "headless":
		return
	for mirror_name in ["LeftMirrorGlass", "RightMirrorGlass"]:
		var glass := cab.find_child(mirror_name, true, false) as MeshInstance3D
		if glass == null:
			push_warning("Missing side mirror mesh: " + mirror_name)
			continue
		var view := RearView.new()
		view.glass = glass
		view.bounds = glass.get_aabb()
		view.viewport = SubViewport.new()
		view.viewport.name = mirror_name + "Feed"
		view.viewport.size = Vector2i(144, 256)
		view.viewport.world_3d = get_world_3d()
		view.viewport.gui_disable_input = true
		view.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(view.viewport)
		view.camera = Camera3D.new()
		view.camera.cull_mask = EXTERIOR_LAYER | (1 << 2)
		view.camera.fov = 68.0
		view.camera.near = 0.18
		view.camera.far = 74.0
		view.viewport.add_child(view.camera)
		view.camera.make_current()
		var center := to_local(glass.to_global(view.bounds.get_center()))
		var direction := Vector3(-signf(center.x) * 0.055, -0.17, 1.0)
		view.pose = Transform3D(Basis.looking_at(direction), center)
		view.material = ShaderMaterial.new()
		view.material.shader = MIRROR_SHADER
		view.material.set_shader_parameter("rear_view", view.viewport.get_texture())
		view.material.set_shader_parameter("panel_center", Vector2(view.bounds.get_center().x, view.bounds.get_center().y))
		view.material.set_shader_parameter("panel_size", Vector2(view.bounds.size.x, view.bounds.size.y))
		glass.material_override = view.material
		views.append(view)

func update_views(active: bool, delta: float) -> void:
	for view in views:
		if not active or not shows_glass(view):
			view.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			view.refresh_in = 0.0
			continue
		view.refresh_in -= delta
		if view.refresh_in <= 0.0:
			view.refresh_in = REFRESH_SECONDS
			view.camera.global_transform = global_transform * view.pose
			view.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			view.material.set_shader_parameter("feed_ready", true)

func shows_glass(view: RearView) -> bool:
	var glass := view.glass
	if not glass.is_visible_in_tree():
		return false
	var local_eye := glass.to_local(driver_camera.global_position)
	if local_eye.z <= view.bounds.end.z:
		return false
	var projected := Rect2()
	var points_seen := 0
	for x in [view.bounds.position.x, view.bounds.end.x]:
		for y in [view.bounds.position.y, view.bounds.end.y]:
			var point := glass.to_global(Vector3(x, y, view.bounds.end.z))
			if driver_camera.is_position_behind(point):
				continue
			var pixel := driver_camera.unproject_position(point)
			projected = Rect2(pixel, Vector2.ZERO) if points_seen == 0 else projected.expand(pixel)
			points_seen += 1
	return points_seen > 0 and driver_camera.get_viewport().get_visible_rect().intersects(projected)

func release_views() -> void:
	for view in views:
		view.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if is_instance_valid(view.glass):
			view.glass.material_override = null
		view.material.set_shader_parameter("rear_view", null)
	views.clear()

func figure_position() -> Vector3:
	for view in views:
		if shows_glass(view):
			return view.pose * Vector3(0.0, -0.88, -4.2)
	if not views.is_empty():
		return views[0].pose * Vector3(0.0, -0.88, -4.2)
	return Vector3(-1.35, -0.25, 5.6)
