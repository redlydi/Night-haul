extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene := load("res://game/night.tscn") as PackedScene
	if scene == null:
		push_error("Main scene did not load")
		quit(1)
		return
	var game = scene.instantiate()
	root.add_child(game)
	await process_frame
	if not game.has_method("fit_layout"):
		fail("The main scene needs a responsive layout")
		return
	game.fit_layout(Vector2(960, 540), Rect2(0, 0, 960, 540))
	if game.control_rect("left").position != Vector2(24, 438):
		fail("The 16:9 layout changed the standard button position")
		return
	var safe := Rect2(64, 0, 1090, 526)
	game.fit_layout(Vector2(1200, 540), safe)
	for name in ["left", "right", "wipe", "brake", "gas"]:
		var button: Rect2 = game.control_rect(name)
		if not safe.encloses(Rect2(button.position + Vector2(120, 0), button.size)):
			fail("The wide layout put a button outside the safe area")
			return
	touch(0, Vector2(600, 382), true)
	await physics_frame
	if game.screen != "drive":
		fail("Touch did not start the haul")
		return
	touch(0, Vector2(600, 382), false)
	touch(1, Vector2(192, 464), true)
	touch(2, Vector2(1003, 464), true)
	for frame in range(30):
		await physics_frame
	if game.drive.lane < 0.20 or game.drive.speed > 55:
		fail("Steering and braking did not work simultaneously")
		return
	touch(1, Vector2(192, 464), false)
	touch(2, Vector2(1003, 464), false)
	game.drive.grip = 1.65
	touch(3, Vector2(915, 464), true)
	for frame in range(3):
		await physics_frame
	if game.drive.result != "shed":
		fail("Touch wiper did not remove the creature")
		return
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var paused_time: float = game.drive.elapsed
	for frame in range(4):
		await physics_frame
	if game.drive.elapsed != paused_time or not game.contacts.is_empty():
		fail("Backgrounding did not pause and clear touch state")
		return
	touch(4, Vector2(600, 382), true)
	if game.suspended:
		fail("Resume button did not resume the haul")
		return
	game.motor.stop()
	await create_timer(0.12).timeout
	game.free()
	await process_frame
	print("Night Haul scene checks: touch, multitouch, wipers, background pause and resume passed")
	quit(0)

func touch(index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)

func fail(message: String) -> void:
	push_error(message)
	quit(1)
