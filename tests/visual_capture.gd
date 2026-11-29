extends SceneTree
## Render both lighting states and inspect the upgraded route from the production cab.

const OUTPUT := "res://build/visual-preview"

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var game = load("res://game/night.tscn").instantiate()
	root.add_child(game)
	game.start_run()
	game.toggle_cab("ignition")
	game.set_physics_process(false)
	game.controls_hint = 0.0
	game.update_cab()
	if DirAccess.make_dir_recursive_absolute(OUTPUT) != OK:
		push_error("Could not create the visual preview directory")
		quit(1)
		return
	var ignore := FileAccess.open(OUTPUT.path_join(".gdignore"), FileAccess.WRITE)
	if ignore != null:
		ignore.close()
	var night_distance: float = game.drive.CHECKPOINT_METRES
	var shots := [
		["dusk", 4.0, 0.0, Vector2.ZERO],
		["oak-and-ditch", 119.0, 0.0, Vector2(-0.12, 0.02)],
		["four-hundred-metres", 392.0, 0.0, Vector2.ZERO],
		["night", 4.0, night_distance, Vector2.ZERO],
		["late-route", 3530.0, night_distance, Vector2.ZERO],
	]
	for shot in shots:
		var label: String = shot[0]
		game.drive.distance = shot[1]
		game.look_target = shot[3]
		game.look_live = shot[3]
		game.update_pose()
		game.update_time_of_day(shot[2])
		await process_frame
		await RenderingServer.frame_post_draw
		var calls := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var primitives := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		print("%s cab preview, %d draws and %d primitives" % [label, calls, primitives])
		var image := root.get_texture().get_image()
		if image.save_png(OUTPUT.path_join(label + ".png")) != OK:
			push_error("Could not save the " + label + " preview")
			quit(1)
			return
	game.shutdown_audio()
	await create_timer(0.15).timeout
	game.free()
	quit()
