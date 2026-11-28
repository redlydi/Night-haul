extends Node2D

const Model = preload("res://game/drive.gd")
const Road = preload("res://game/road.gd")
const CAB = preload("res://assets/cab.png")
const CAB_TRIM = preload("res://assets/cab-trim.png")
const ENGINE = preload("res://assets/engine.wav")
const IMPACT = preload("res://assets/impact.wav")
const SHRIEK = preload("res://assets/shriek.wav")
const WIPER = preload("res://assets/wiper.wav")
const RADIO = preload("res://assets/radio.wav")
const AMBER := Color("#e0a768")
const PALE := Color("#e4ddd0")
const DIM := Color("#a5b0ad")
const STAGE := Vector2(960, 540)
const START_BUTTON := Rect2(330, 342, 300, 80)
const DASHBOARD := Rect2(214, 443, 462, 73)
const CAB_SEAMS := [290.0, 584.0] # Source columns between dashboard panels.
const BUTTONS := {
	"left": Rect2(24, 438, 78, 82), "right": Rect2(113, 438, 78, 82),
	"wipe": Rect2(689, 438, 76, 82), "brake": Rect2(775, 438, 76, 82), "gas": Rect2(861, 438, 76, 82),
}
const MESSAGES := {
	"flee": "It backed into the trees.",
	"dodge": "Something brushed the trailer.",
	"ram": "Impact. Keep the truck straight.",
	"claw": "The glass is giving way.",
	"shed": "It's off the glass.",
}

var drive := Model.new()
var road := Road.new()
var font: Font = ThemeDB.fallback_font
var contacts: Dictionary = {}
var mouse_action := ""
var screen := "title"
var suspended := false
var clock := 0.0
var wiper := 0.0
var jolt := 0.0
var result := ""
var touch_mode := false
var motor: AudioStreamPlayer
var effects: AudioStreamPlayer
var sweep: AudioStreamPlayer
var cracks: Array[PackedVector2Array] = []
var stage_origin := Vector2.ZERO
var canvas_bounds := Rect2(Vector2.ZERO, STAGE)
var safe_bounds := canvas_bounds
var title_drawn := false
var drive_drawn := false

func _ready() -> void:
	touch_mode = DisplayServer.is_touchscreen_available()
	Input.emulate_mouse_from_touch = false
	motor = player(ENGINE, -15.0)
	var loop := ENGINE.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	motor.stream = loop
	effects = player(RADIO, -7.0)
	sweep = player(WIPER, -11.0)
	build_cracks()
	update_layout()
	get_viewport().size_changed.connect(update_layout)
	print("Night Haul: main scene ready (", RenderingServer.get_current_rendering_method(), ")")

func update_layout() -> void:
	var view := get_viewport()
	var size := view.get_visible_rect().size
	var safe := Rect2(Vector2.ZERO, size)
	if OS.has_feature("android"):
		var screen_safe := Rect2(DisplayServer.get_display_safe_area())
		if screen_safe.has_area():
			safe = view.get_screen_transform().affine_inverse() * screen_safe
	fit_layout(size, safe)

func fit_layout(size: Vector2, safe: Rect2) -> void:
	stage_origin = (size - STAGE) / 2.0
	canvas_bounds = Rect2(-stage_origin, size)
	var clipped := Rect2(safe.position - stage_origin, safe.size).intersection(canvas_bounds)
	safe_bounds = clipped if clipped.has_area() else canvas_bounds

func control_rect(action: String) -> Rect2:
	var button: Rect2 = BUTTONS[action]
	var left := action == "left" or action == "right"
	button.position.x += safe_bounds.position.x if left else safe_bounds.end.x - STAGE.x
	button.position.y += safe_bounds.end.y - STAGE.y
	return button

func player(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	node.stream = stream
	node.volume_db = db
	add_child(node)
	return node

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		update_layout()
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		contacts.clear()
		mouse_action = ""
		if screen == "drive":
			suspended = true
			motor.stream_paused = true
			effects.stop()
			sweep.stop()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		touch_mode = true
		if event.pressed:
			press(event.position - stage_origin, event.index)
		else:
			contacts.erase(event.index)
	elif event is InputEventScreenDrag and contacts.has(event.index):
		contacts[event.index] = action_at(event.position - stage_origin)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press(event.position - stage_origin, -1)
		else:
			mouse_action = ""
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER] and (screen != "drive" or suspended):
			start()
		elif event.keycode == KEY_ESCAPE and screen == "drive":
			suspended = not suspended
			contacts.clear()
			mouse_action = ""
			motor.stream_paused = suspended

func press(point: Vector2, id: int) -> void:
	if screen != "drive" or suspended:
		if START_BUTTON.has_point(point):
			start()
		return
	if id == -1:
		mouse_action = action_at(point)
	else:
		contacts[id] = action_at(point)

func action_at(point: Vector2) -> String:
	for action in BUTTONS:
		if control_rect(action).has_point(point):
			return action
	return ""

func held(action: String, keys: Array) -> bool:
	for key in keys:
		if Input.is_physical_key_pressed(key):
			return true
	return mouse_action == action or contacts.values().has(action)

func start() -> void:
	contacts.clear()
	mouse_action = ""
	if suspended:
		suspended = false
		motor.stream_paused = false
		return
	drive.reset()
	result = ""
	jolt = 0.0
	wiper = 0.0
	screen = "drive"
	drive_drawn = false
	motor.play()
	play_effect(RADIO)

func _physics_process(dt: float) -> void:
	if screen != "drive" or suspended:
		return
	var steer := float(held("right", [KEY_D, KEY_RIGHT])) - float(held("left", [KEY_A, KEY_LEFT]))
	var wipe := held("wipe", [KEY_E])
	if wipe and wiper <= 0.0:
		wiper = 0.64
		sweep.play()
	wiper = maxf(0.0, wiper - dt)
	jolt = maxf(0.0, jolt - dt * 1.7)
	var previous := drive.encounters
	drive.step(dt, steer, held("brake", [KEY_S, KEY_DOWN, KEY_SPACE]), held("gas", [KEY_W, KEY_UP]), wiper > 0.0)
	motor.pitch_scale = lerpf(0.71, 1.44, drive.speed / 110.0)
	motor.volume_db = lerpf(-22.0, -11.0, drive.speed / 110.0)
	if drive.encounters != previous:
		play_effect(RADIO)
	if drive.result != result:
		result = drive.result
		match result:
			"latch":
				play_effect(SHRIEK)
				jolt = 0.27
			"ram", "claw":
				play_effect(IMPACT)
				jolt = 0.65
	if drive.finished or drive.failed:
		screen = "end"
		motor.stop()
		contacts.clear()

func play_effect(sample: AudioStream) -> void:
	effects.stream = sample
	effects.play()

func _process(dt: float) -> void:
	clock += dt
	queue_redraw()

func _draw() -> void:
	draw_set_transform(stage_origin)
	var speed_factor := drive.speed / 110.0 if screen == "drive" and not suspended else 0.0
	var shake := Vector2(sin(clock * 30.0), cos(clock * 43.0)) * (speed_factor * 0.75 + jolt * 8.0)
	road.paint(self, drive, clock, shake, canvas_bounds)
	draw_glass()
	paint_cab()
	paint_dashboard()
	if screen == "drive" and not suspended:
		paint_controls()
		if not drive_drawn:
			drive_drawn = true
			print("Night Haul: drive drawn")
	else:
		paint_card()
		if screen == "title" and not title_drawn:
			title_drawn = true
			print("Night Haul: title drawn at ", canvas_bounds.size)

func paint_cab() -> void:
	var extra := maxf(stage_origin.x, 0.0)
	if extra < 0.5:
		draw_texture_rect(CAB, Rect2(Vector2.ZERO, STAGE), false)
		return
	var pixel_scale := STAGE.x / CAB.get_width()
	var x := -extra
	var previous := 0.0
	var trim_x := 0.0
	var trim_width := CAB_TRIM.get_width() / 2.0
	# Keep the wheel, gauges and glovebox at their original proportions.
	# Only the trim and clear windshield between parts gain width.
	for seam: float in CAB_SEAMS + [float(CAB.get_width())]:
		var width := (seam - previous) * pixel_scale
		draw_texture_rect_region(CAB, Rect2(x, 0, width, STAGE.y),
			Rect2(previous, 0, seam - previous, CAB.get_height()))
		x += width
		if seam < CAB.get_width():
			draw_texture_rect_region(CAB_TRIM, Rect2(x, 0, extra, STAGE.y),
				Rect2(trim_x, 0, trim_width, CAB_TRIM.get_height()))
			x += extra
			trim_x += trim_width
		previous = seam

func draw_glass() -> void:
	if drive.integrity < 100.0:
		var count := ceili((100.0 - drive.integrity) / 100.0 * cracks.size())
		for i in range(count):
			draw_polyline(cracks[i], Color(0.02, 0.035, 0.04, 0.89), 3.1, true)
			draw_polyline(cracks[i], Color(0.64, 0.77, 0.76, 0.68), 1.0, true)
	if wiper > 0.0:
		var angle := lerpf(-2.86, -0.68, sin(wiper / 0.64 * PI))
		var pivot := Vector2(510, 421)
		var tip := pivot + Vector2.from_angle(angle) * 290
		draw_line(pivot, tip, Color("#101416"), 6.0, true)
		draw_line(pivot.lerp(tip, 0.45), tip, Color("#272c2b"), 3.0, true)
	if jolt > 0.36:
		draw_rect(Rect2(15, 34, 930, 365), Color(0.38, 0.10, 0.035, jolt * 0.24))

func build_cracks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4615
	for i in range(19):
		var origin := Vector2(590, 208) if i % 3 != 0 else Vector2(321, 266)
		var direction := Vector2.from_angle(i * 2.39)
		var path := PackedVector2Array([origin])
		for j in range(1, 7):
			var point := origin + direction * float(j * i * 3 + j * 9)
			point += direction.orthogonal() * rng.randf_range(-13, 13)
			if not Rect2(30, 47, 900, 345).has_point(point):
				break
			path.append(point)
		if path.size() > 1:
			cracks.append(path)

func paint_dashboard() -> void:
	if screen != "drive":
		return
	var row_y := safe_bounds.end.y - STAGE.y
	var panel := Rect2(DASHBOARD.position + Vector2(0, row_y), DASHBOARD.size)
	if panel.intersects(control_rect("right")) or panel.intersects(control_rect("wipe")):
		row_y -= 88
	draw_set_transform(stage_origin + Vector2(0, row_y))
	draw_rect(DASHBOARD, Color(0.026, 0.035, 0.033, 0.94))
	draw_rect(DASHBOARD, Color("#4a4032"), false)
	label(Vector2(229, 479), "%03d" % roundi(drive.speed), 29, AMBER)
	label(Vector2(233, 500), "KM/H", 12, DIM)
	label(Vector2(328, 469), "WINDSHIELD", 12, DIM)
	draw_rect(Rect2(328, 479, 112, 5), Color("#2c302a"))
	draw_rect(Rect2(328, 479, 112 * drive.integrity / 100.0, 5), AMBER if drive.integrity > 39.0 else Color("#ea7458"))
	var time_left := maxi(0, ceili(Model.DURATION - drive.elapsed))
	label(Vector2(486, 469), "TO CHECKPOINT", 12, DIM)
	label(Vector2(487, 499), "%02d:%02d" % [time_left / 60, time_left % 60], 26, PALE)
	draw_set_transform(stage_origin)
	if suspended:
		return
	if drive.grip > 0.0:
		status("WIPE THE GLASS", Color("#f0a074"))
	elif drive.result_time > 0.0 and MESSAGES.has(drive.result):
		status(MESSAGES[drive.result], PALE)
	elif drive.elapsed < 8.0:
		status("DISPATCH  /  CHECKPOINT IN FOUR MINUTES", DIM)
	elif drive.elapsed > 224.0:
		status("DISPATCH  /  YOU'RE ALMOST THROUGH", DIM)

func status(value: String, tint: Color) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_rect(Rect2(468 - width / 2, 55, width + 24, 31), Color(0.025, 0.04, 0.042, 0.88))
	center(value, 76, 17, tint)

func paint_controls() -> void:
	var captions := {"wipe": "WIPE", "brake": "BRAKE", "gas": "GAS"}
	for name in BUTTONS:
		var rect := control_rect(name)
		var down: bool = mouse_action == name or contacts.values().has(name)
		draw_rect(rect, Color(0.07, 0.10, 0.10, 0.92 if touch_mode or down else 0.74))
		draw_rect(rect, AMBER if down else Color("#5b6055"), false, 2.0)
		if name in ["left", "right"]:
			var p := rect.get_center()
			var sign_x := -1.0 if name == "left" else 1.0
			draw_polyline(PackedVector2Array([
				p + Vector2(-sign_x * 5, -11), p + Vector2(sign_x * 6, 0), p + Vector2(-sign_x * 5, 11)
			]), AMBER if down else PALE, 3.0, true)
			continue
		var caption: String = captions[name]
		var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		label(Vector2(rect.get_center().x - width / 2, rect.get_center().y + 6), caption, 17, AMBER if down else PALE)

func paint_card() -> void:
	draw_rect(canvas_bounds, Color(0.016, 0.029, 0.037, 0.77))
	var headline := "N I G H T   H A U L"
	var sub := "COUNTY ROAD 06   /   02:17 AM"
	var note := "Reach the checkpoint before the glass gives out."
	var cta := "START HAUL"
	if suspended:
		headline = "P A U S E D"
		sub = "COUNTY ROAD 06"
		note = "Your truck is waiting."
		cta = "RESUME"
	elif screen == "end":
		headline = "H A U L   C O M P L E T E" if drive.finished else "H A U L   L O S T"
		sub = "CHECKPOINT REACHED" if drive.finished else "WINDSHIELD FAILED"
		note = "%d / 5 encounters  •  %d%% glass integrity" % [drive.encounters, int(drive.integrity)]
		cta = "DRIVE AGAIN"
	center(sub, 136, 16, AMBER)
	center(headline, 213, 48 if screen != "end" else 39, PALE)
	center(note, 267, 21, DIM)
	draw_rect(START_BUTTON, Color("#161d1c"))
	draw_rect(START_BUTTON, AMBER, false, 2.0)
	center(cta, 390, 22, AMBER)
	if screen == "title":
		center("Tap controls to steer, brake, accelerate or wipe.", 462, 17, DIM)
		center("Keyboard   A / D steer   ·   W gas   ·   Space brake   ·   E wipe", 489, 15, DIM)

func center(value: String, y: float, size: int, tint: Color) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	label(Vector2(480.0 - width / 2.0, y), value, size, tint)

func label(point: Vector2, value: String, size: int, tint: Color) -> void:
	draw_string(font, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)
