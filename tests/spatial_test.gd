extends SceneTree

const Story := preload("res://game/3d/last_transmission.gd")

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
	if not await check_road(game.route):
		return
	game.route.stream_at(0.0)
	tap(0, game.hud.free_drive_rect().get_center())
	var origin: Vector3 = game.truck.position
	for frame in range(15):
		await physics_frame
	if game.truck.position.distance_to(origin) > 0.01:
		fail("An unstarted truck moved")
		return
	tap(0, game.hud.control_rect("ignition").get_center())
	tap(0, game.project_control("lights"))
	tap(0, game.project_control("radio"))
	tap(0, game.project_control("wipe"))
	if not game.ignition or game.lamps or not game.radio.powered or game.wiper <= 0:
		fail("Physical cab controls did not take effect")
		return
	var original_station: String = game.radio.frequency_text
	game.toggle_cab("radio_tune_next")
	if game.radio.frequency_text == original_station:
		fail("The radio control did not tune a different station")
		return
	var original_volume: float = game.radio.volume
	game.toggle_cab("radio_volume_down")
	if game.radio.volume >= original_volume:
		fail("The volume control did not attenuate playback")
		return
	game.vhs_mode = 0
	game.update_vhs()
	if game.film.visible:
		fail("VHS OFF must skip the full screen pass")
		return
	game.vhs_mode = 2
	game.update_vhs()
	if not game.film.visible or game.film_material.get_shader_parameter("strength") < 0.7:
		fail("VHS STRONG did not update the shader")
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
	if day_fog.b <= day_fog.r:
		fail("Dusk distance fog must be cooler than the residual horizon light")
		return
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
	game.set_suspended(false)
	game.set_physics_process(false)
	game.start_run()
	game.toggle_cab("ignition")
	if game.cab.dome_light.visible:
		fail("The dome light must remain off at night")
		return
	game.toggle_cab("dome")
	if not game.cab.dome_light.visible:
		fail("The dome switch must illuminate the cabin independently")
		return
	game.toggle_cab("dome")
	game.update_chapter(78.0)
	game.update_chapter(34.0)
	if not game.broadcast.contains("NH-19") or not game.chapter_voice.playing:
		fail("The missing truck transmission did not play")
		return
	game.toggle_cab("radio_tune_next")
	game.toggle_cab("radio")
	game.update_chapter(Story.DISPATCH_TO_FIGURE)
	if not game.roadside.visible or not is_zero_approx(game.drive.distance):
		fail("The stationary player must still see the roadside figure")
		return
	game.update_chapter(Story.FIGURE_TIMEOUT)
	game.update_chapter(Story.VANISH_TO_WARNING)
	if game.roadside.visible or not game.broadcast.contains("зеркало") or not game.chapter_voice.playing:
		fail("The warning must play after the figure vanishes even with the radio off")
		return
	game.update_chapter(Story.WARNING_TO_MIRROR)
	if not game.reflection.visible or game.vhs_tracking <= 0.0:
		fail("The reflection and tracking loss must start together")
		return
	game.update_chapter(Story.MIRROR_SECONDS)
	if game.reflection.visible:
		fail("The mirror figure must disappear after the brief reflection")
		return
	game.shutdown_audio()
	await create_timer(0.15).timeout
	game.free()
	await process_frame
	print("Night Haul spatial checks: ignition, lights, radio, wipers, look, world movement, pavement width, lighting transition and pause passed")
	quit(0)

func check_road(route: Node3D) -> bool:
	for index in [0, 5, 6, 18, 46, 64]:
		var distance: float = (float(index) + 0.5) * route.CHUNK
		route.stream_at(distance)
		await physics_frame
		await physics_frame
		var chunk: Node3D = route.chunks[index]
		var pavement := chunk.get_node("Pavement") as MeshInstance3D
		var surface := pavement.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = surface[Mesh.ARRAY_TEX_UV]
		var left_edges := {}
		var right_edges := {}
		for i in range(uv.size()):
			if is_equal_approx(uv[i].x, -14.0):
				left_edges[uv[i].y] = vertices[i]
			elif is_equal_approx(uv[i].x, 14.0):
				right_edges[uv[i].y] = vertices[i]
		if left_edges.size() < 16 or left_edges.size() != right_edges.size():
			fail("Both 14 m pavement edges must exist throughout chunk %d" % index)
			return false
		for row: float in left_edges:
			var right: Vector3 = right_edges[row]
			if absf(right.distance_to(left_edges[row]) - 28.0) > 0.003:
				fail("The baked width must be 28 m at distance %.1f" % row)
				return false
		for lateral in [-13.5, 0.0, 13.5]:
			var ground: Vector3 = route.point(distance, lateral)
			var ray := PhysicsRayQueryParameters3D.create(ground + Vector3.UP, ground + Vector3.DOWN)
			var hit := route.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty() or hit.collider.name != "RoadGround":
				fail("Ground collision is missing under the pavement in chunk %d" % index)
				return false
	return true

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
