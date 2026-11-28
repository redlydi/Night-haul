extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	if scene == null:
		fail("The main scene is missing")
		return
	var game = scene.instantiate()
	if not game is Node3D or not game.has_method("start_run"):
		game.free()
		fail("Night Haul needs a spatial main scene")
		return
	root.add_child(game)
	await process_frame
	if not game.camera is Camera3D or game.camera.get_viewport() != root:
		fail("Missing live 3D cabin camera")
		return
	var edge: float = game.route.ROAD_EDGE
	var pavement_width: float = game.route.point(45.0, -edge).distance_to(game.route.point(45.0, edge))
	if pavement_width < 13.0 or pavement_width > 14.5:
		fail("The pavement must remain within the requested width")
		return
	tap(0, game.hud.origin() + Vector2(480, 382))
	var origin: Vector3 = game.truck.position
	for frame in range(15):
		await physics_frame
	if game.truck.position.distance_to(origin) > 0.01:
		fail("An unstarted truck moved")
		return
	tap(0, game.project_control("ignition"))
	tap(0, game.project_control("lights"))
	tap(0, game.project_control("radio"))
	tap(0, game.project_control("wipe"))
	if not game.ignition or game.lamps or game.radio != 1 or game.wiper <= 0:
		fail("Physical cab controls did not take effect")
		return
	game.drag_look(Vector2(130, -30))
	var angle: Vector2 = game.look_target
	if angle.length() < 0.1:
		fail("Finger drag did not set a new camera angle")
		return
	# Look back at the road before simulating two simultaneous fingers.
	game.look_target = Vector2.ZERO
	game.look_live = Vector2.ZERO
	touch(1, game.hud.action_rect("right").get_center(), true)
	touch(2, game.hud.action_rect("gas").get_center(), true)
	for frame in range(90):
		await physics_frame
	if game.truck.position.distance_to(origin) < 1.4 or game.drive.lane < 0.25:
		fail("Throttle and steering should move the 3D truck concurrently")
		return
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	if not game.suspended or not game.held_actions.is_empty():
		fail("The truck did not pause and clear touch input")
		return
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if game.suspended:
		fail("Android Back did not resume the paused drive")
		return
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if not game.suspended:
		fail("Android Back did not pause the active drive")
		return
	var day_fog: Color = game.world_lighting.fog_light_color
	var day_energy: float = game.world_lighting.ambient_light_energy
	var night_distance: float = game.drive.CHECKPOINT_METRES * 0.8
	game.update_time_of_day(night_distance * 0.45)
	var middle_energy: float = game.world_lighting.ambient_light_energy
	game.update_time_of_day(night_distance)
	var night_energy: float = game.world_lighting.ambient_light_energy
	if not (day_energy > middle_energy and middle_energy > night_energy):
		fail("Ambient light must fade as the truck travels")
		return
	if day_fog.is_equal_approx(game.world_lighting.fog_light_color):
		fail("Distant haze should turn cooler at night")
		return
	game.update_time_of_day(0.0)
	if not is_equal_approx(game.world_lighting.ambient_light_energy, day_energy):
		fail("A new run should reset the lighting to dusk")
		return
	game.shutdown_audio()
	await create_timer(0.15).timeout
	game.free()
	await process_frame
	print("Night Haul spatial checks: ignition, lights, radio, wipers, look, world movement, pavement width, lighting transition and pause passed")
	quit(0)

func tap(index: int, point: Vector2) -> void:
	touch(index, point, true)
	touch(index, point, false)

func touch(index: int, point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)

func fail(message: String) -> void:
	push_error(message)
	quit(1)
