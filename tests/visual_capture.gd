extends SceneTree

const Story := preload("res://game/3d/last_transmission.gd")
## Render the production interior, radio tray, mirrors and VHS modes.

const OUTPUT := "res://build/visual-preview"

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var game = load("res://game/night.tscn").instantiate()
	root.add_child(game)
	game.start_run(false)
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
		["cab-dusk", 4.0, 0.0, Vector2.ZERO, 1],
		["driver-mirror", 74.0, 0.0, Vector2(0.34, -0.03), 1],
		["passenger-side", 120.0, 0.0, Vector2(-0.82, -0.15), 1],
		["radio", 154.0, 0.0, Vector2.ZERO, 1],
		["vhs-off", 3500.0, night_distance, Vector2.ZERO, 0],
		["vhs-subtle", 3500.0, night_distance, Vector2.ZERO, 1],
		["vhs-strong", 3500.0, night_distance, Vector2.ZERO, 2],
	]
	for shot in shots:
		var label: String = shot[0]
		game.drive.distance = shot[1]
		game.look_target = shot[3]
		game.look_live = shot[3]
		game.vhs_mode = shot[4]
		game.update_vhs()
		game.update_pose()
		game.update_time_of_day(shot[2])
		game.hud.radio_open = label == "radio"
		if game.radio.powered != game.hud.radio_open:
			game.radio.toggle_power()
		game.update_cab()
		await create_timer(0.13).timeout
		await RenderingServer.frame_post_draw
		var calls := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var primitives := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		print("%s cab preview, %d draws and %d primitives" % [label, calls, primitives])
		var image := root.get_texture().get_image()
		if image.save_png(OUTPUT.path_join(label + ".png")) != OK:
			push_error("Could not save the " + label + " preview")
			quit(1)
			return
	game.start_run()
	game.controls_hint = 0.0
	game.toggle_cab("ignition")
	game.vhs_mode = 1
	game.update_vhs()
	game.drive.distance = 1900.0
	game.update_pose()
	game.update_chapter(78.0)
	game.update_chapter(34.0)
	if not await capture_story_frame("chapter-dispatch"):
		return
	game.update_chapter(Story.DISPATCH_TO_FIGURE)
	if not await capture_story_frame("chapter-roadside"):
		return
	var at: float = game.chapter.figure_distance
	game.drive.distance = at - 20.0
	game.update_pose()
	if not await capture_story_frame("chapter-roadside-approach"):
		return
	game.update_chapter(Story.FIGURE_TIMEOUT)
	game.update_chapter(Story.VANISH_TO_WARNING)
	game.look_target = Vector2(0.47, 0.0)
	game.look_live = game.look_target
	game.update_chapter(Story.WARNING_TO_MIRROR)
	if not await capture_story_frame("chapter-reflection"):
		return
	game.shutdown_audio()
	game.mirrors.release_views()
	await create_timer(0.15).timeout
	game.free()
	quit()

func capture_story_frame(label: String) -> bool:
	await create_timer(0.18).timeout
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.save_png(OUTPUT.path_join(label + ".png")) == OK:
		return true
	push_error("Could not save " + label)
	quit(1)
	return false
