extends SceneTree
## Capture the production cab at the same road location in both lighting states.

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
	game.drive.distance = 4.0
	game.update_pose()
	game.update_cab()
	if DirAccess.make_dir_recursive_absolute(OUTPUT) != OK:
		push_error("Could not create the visual preview directory")
		quit(1)
		return
	var ignore := FileAccess.open(OUTPUT.path_join(".gdignore"), FileAccess.WRITE)
	if ignore != null:
		ignore.close()
	for time in ["dusk", "night"]:
		var distance: float = 0.0 if time == "dusk" else game.drive.CHECKPOINT_METRES
		game.update_time_of_day(distance)
		await process_frame
		await RenderingServer.frame_post_draw
		var calls := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var primitives := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		print("%s cab preview, %d draws and %d primitives" % [time, calls, primitives])
		var image := root.get_texture().get_image()
		if image.save_png(OUTPUT.path_join(time + ".png")) != OK:
			push_error("Could not save the " + time + " preview")
			quit(1)
			return
	game.shutdown_audio()
	await create_timer(0.15).timeout
	game.free()
	quit()
