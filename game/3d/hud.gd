extends Control

const STAGE := Vector2(960, 540)
const START := Rect2(335, 345, 290, 74)
const PAPER := Color("#e3dcc8")
const AMBER := Color("#e7ae74")
const SOFT := Color("#adbbb9")
const ICON := Color(0.90, 0.89, 0.81, 0.84)
const EDGE_MARGIN := 12.0
const BUTTON_SIZE := 48.0
const BUTTON_GAP := 5.0
const RADIO_SIZE := Vector2(254, 182)
const ACTION_RECTS := {
	"left": Rect2(12, 472, 64, 56),
	"right": Rect2(83, 472, 64, 56),
	"brake": Rect2(813, 472, 64, 56),
	"gas": Rect2(884, 472, 64, 56)
}
const LEFT_CONTROLS := ["ignition", "lights", "wipe"]
const RIGHT_CONTROLS := ["dome", "radio_menu", "vhs"]
const PHYSICAL_CONTROLS := ["ignition", "lights", "radio", "wipe", "dome"]
const RADIO_ROWS := [
	["radio_tune_prev", "radio_tune_next"],
	["radio_track_prev", "radio_track_next"],
	["radio_volume_down", "radio_volume_up"]
]
const INCIDENTS := {
	"flee": "It backed into the trees.",
	"dodge": "Something brushed the trailer.",
	"ram": "Impact. Check the glass.",
	"claw": "The windshield is giving way.",
	"shed": "It's off the glass."
}

var game
var radio_open := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func safe_area() -> Rect2:
	var viewport := get_viewport()
	var bounds := viewport.get_visible_rect()
	if OS.has_feature("android"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if safe.has_area():
			var inside := (viewport.get_screen_transform().affine_inverse() * safe).intersection(bounds)
			if inside.has_area():
				return inside
	return bounds

func origin() -> Vector2:
	return (get_viewport().get_visible_rect().size - STAGE) * 0.5

func action_rect(action: String) -> Rect2:
	var safe := safe_area()
	var rect: Rect2 = ACTION_RECTS[action]
	rect.position.x += safe.position.x if action in ["left", "right"] else safe.end.x - STAGE.x
	rect.position.y += safe.end.y - STAGE.y
	return rect

func action_at(point: Vector2) -> String:
	for action: String in ACTION_RECTS:
		if action_rect(action).has_point(point):
			return action
	return ""

func recenter_rect() -> Rect2:
	var safe := safe_area()
	return Rect2(safe.get_center().x - BUTTON_SIZE * 0.5, safe.end.y - EDGE_MARGIN - BUTTON_SIZE, BUTTON_SIZE, BUTTON_SIZE)

func control_rect(action: String) -> Rect2:
	var safe := safe_area()
	var step := BUTTON_SIZE + BUTTON_GAP
	var index := LEFT_CONTROLS.find(action)
	if index >= 0:
		return Rect2(safe.position + Vector2(EDGE_MARGIN + index * step, EDGE_MARGIN), Vector2.ONE * BUTTON_SIZE)
	index = RIGHT_CONTROLS.find(action)
	if index >= 0:
		var x := safe.end.x - EDGE_MARGIN - BUTTON_SIZE - (RIGHT_CONTROLS.size() - 1 - index) * step
		return Rect2(x, safe.position.y + EDGE_MARGIN, BUTTON_SIZE, BUTTON_SIZE)
	if action == "center":
		return recenter_rect()
	var tray := radio_rect()
	if action == "radio_power":
		return Rect2(tray.end.x - BUTTON_SIZE, tray.position.y, BUTTON_SIZE, 44)
	for row in range(RADIO_ROWS.size()):
		index = RADIO_ROWS[row].find(action)
		if index >= 0:
			var x := tray.position.x if index == 0 else tray.end.x - BUTTON_SIZE
			return Rect2(x, tray.position.y + 46 + row * 44, BUTTON_SIZE, 44)
	return Rect2()

func radio_rect() -> Rect2:
	var safe := safe_area()
	return Rect2(Vector2(safe.end.x - EDGE_MARGIN - RADIO_SIZE.x, safe.position.y + EDGE_MARGIN + BUTTON_SIZE + 8), RADIO_SIZE)

func control_at(point: Vector2) -> String:
	if is_instance_valid(game) and (game.screen != "drive" or game.suspended):
		return "vhs" if control_rect("vhs").has_point(point) else ""
	for action: String in LEFT_CONTROLS + RIGHT_CONTROLS:
		if control_rect(action).has_point(point):
			return action
	if is_instance_valid(game) and game.look_target.length() > 0.36 and recenter_rect().has_point(point):
		return "center"
	if radio_open:
		if control_rect("radio_power").has_point(point):
			return "radio_power"
		for row in RADIO_ROWS:
			for action: String in row:
				if control_rect(action).has_point(point):
					return action
		if radio_rect().has_point(point):
			return "radio_panel"
	return ""

func dash_at(point: Vector2, radius: float = 29.0) -> String:
	var best := radius
	var action := ""
	for name: String in PHYSICAL_CONTROLS:
		var pos: Vector2 = game.project_control(name)
		if pos.x == INF:
			continue
		var distance := pos.distance_to(point)
		if distance < best:
			best = distance
			action = name
	return action

func _draw() -> void:
	if not is_instance_valid(game):
		return
	if game.screen != "drive" or game.suspended:
		paint_card()
		paint_vhs()
		return
	var safe := safe_area()
	var active_controls := {
		"ignition": game.ignition,
		"lights": game.lamps,
		"wipe": game.wiper > 0.0,
		"dome": game.dome_on,
		"radio_menu": radio_open or game.radio.powered,
	}
	for action: String in LEFT_CONTROLS + RIGHT_CONTROLS:
		if action != "vhs":
			paint_button(control_rect(action), action, active_controls[action])
	paint_vhs()
	for action: String in ACTION_RECTS:
		paint_button(action_rect(action), action, game.held(action))
	if game.look_target.length() > 0.36:
		paint_button(recenter_rect(), "center", false)
	if radio_open:
		paint_radio()
	if game.broadcast_left > 0.0:
		var caption := Rect2(safe.get_center().x - 320.0, safe.end.y - 107.0, 640.0, 33.0)
		draw_rect(caption, Color(0.02, 0.029, 0.037, 0.88))
		aligned(caption.get_center() + Vector2(0, 5), game.broadcast, 16, PAPER)

	var status := ""
	if not game.ignition:
		status = "Tap the key to start"
	elif game.drive.grip > 0.0:
		status = "Tap the wiper to clear the windshield"
	elif game.drive.result_time > 0.0 and INCIDENTS.has(game.drive.result):
		status = INCIDENTS[game.drive.result]
	elif game.controls_hint > 0:
		status = "Drag to look around the cab"
	if status != "":
		var center := Vector2(safe.get_center().x, safe.position.y + 43.0)
		var width := ThemeDB.fallback_font.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		if width + 26.0 > safe.size.x - 2.0 * (EDGE_MARGIN + LEFT_CONTROLS.size() * (BUTTON_SIZE + BUTTON_GAP)):
			center.y += 46.0
		draw_rect(Rect2(center.x - width * 0.5 - 13, center.y - 19, width + 26, 26), Color(0.02, 0.035, 0.041, 0.68))
		aligned(center, status, 15, PAPER)

func paint_button(rect: Rect2, action: String, active: bool) -> void:
	var center := rect.get_center()
	var tint := AMBER if active else ICON
	draw_circle(center, 18.0, Color(0.012, 0.024, 0.030, 0.70 if active else 0.54), true, -1.0, true)
	draw_circle(center, 18.0, Color(tint, 0.56 if active else 0.35), false, 1.0, true)
	paint_icon(center, action, tint)

func paint_vhs() -> void:
	var rect := control_rect("vhs")
	var center := rect.get_center()
	paint_button(rect, "vhs", game.vhs_mode != 0)
	for bar in range(2):
		var start := center + Vector2(-6 + bar * 7, 11)
		draw_line(start, start + Vector2(5, 0), AMBER if bar < game.vhs_mode else Color(ICON, 0.24), 1.0, true)
	if game.vhs_label_time <= 0.0:
		return
	var label := "VHS  %s" % game.VHS_MODES[game.vhs_mode]
	var width := ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var left := control_rect("dome").position.x if game.screen == "drive" and not game.suspended else rect.position.x
	var alpha := minf(1.0, game.vhs_label_time * 5.0)
	var toast := Rect2(left - width - 19, center.y - 12, width + 15, 24)
	draw_rect(toast, Color(0.02, 0.035, 0.041, 0.72 * alpha))
	aligned(toast.get_center() + Vector2(0, 4), label, 12, Color(PAPER, alpha))

func paint_radio() -> void:
	var tray := radio_rect()
	draw_rect(tray, Color(0.02, 0.035, 0.041, 0.91))
	draw_rect(tray, Color(ICON, 0.28), false, 1.0)
	text_at(tray.position + Vector2(16, 27), "RADIO", 13, AMBER)
	paint_button(control_rect("radio_power"), "radio_power", game.radio.powered)
	var meter_origin := Vector2(tray.end.x - 79, tray.position.y + 29)
	for bar in range(4):
		var foot := meter_origin + Vector2(bar * 5, 0)
		var tint := AMBER if game.radio.powered and game.radio.signal_strength > bar * 0.25 else Color(ICON, 0.24)
		draw_line(foot, foot - Vector2(0, 3 + bar * 3), tint, 1.5, true)
	var labels: Array[String] = [
		game.radio.station_name,
		game.radio.track_title if game.radio.powered else "Off",
		"VOL  %d%%" % roundi(game.radio.volume * 100.0)
	]
	for index in range(RADIO_ROWS.size()):
		var left: String = RADIO_ROWS[index][0]
		var right: String = RADIO_ROWS[index][1]
		var left_rect := control_rect(left)
		var y := left_rect.position.y
		draw_line(Vector2(tray.position.x + 13, y), Vector2(tray.end.x - 13, y), Color(ICON, 0.16), 1.0)
		paint_button(left_rect, left, false)
		paint_button(control_rect(right), right, false)
		var label_center := Vector2(tray.get_center().x, left_rect.get_center().y)
		if index == 0:
			aligned(label_center + Vector2(0, 13), game.radio.frequency_text, 11, SOFT)
			label_center.y -= 6.0
		var label := labels[index]
		var width := ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var available := tray.size.x - 2.0 * BUTTON_SIZE - 8.0
		text_at(label_center + Vector2(-minf(width, available) * 0.5, 4), label, 12, PAPER, int(available))

func paint_icon(center: Vector2, action: String, tint: Color) -> void:
	match action:
		"left", "right", "radio_tune_prev", "radio_tune_next":
			var direction := -1.0 if action in ["left", "radio_tune_prev"] else 1.0
			chevron(center, direction, tint)
		"radio_track_prev", "radio_track_next":
			var direction := -1.0 if action == "radio_track_prev" else 1.0
			chevron(center - Vector2(direction * 2, 0), direction, tint)
			stroke(center, [Vector2(direction * 7, -6), Vector2(direction * 7, 6)], tint)
		"radio_volume_down", "radio_volume_up":
			stroke(center, [Vector2(-6, 0), Vector2(6, 0)], tint)
			if action == "radio_volume_up":
				stroke(center, [Vector2(0, -6), Vector2(0, 6)], tint)
		"ignition":
			draw_circle(center + Vector2(-4, -4), 4.2, tint, false, 1.4, true)
			stroke(center, [Vector2(-1, -1), Vector2(8, 8), Vector2(10, 6)], tint)
			stroke(center, [Vector2(5, 5), Vector2(7, 3)], tint)
		"lights":
			stroke(center, [Vector2(0, -7), Vector2(4, -6), Vector2(7, -3), Vector2(8, 0), Vector2(7, 3), Vector2(4, 6), Vector2(0, 7), Vector2(0, -7)], tint)
			for y in [-5, 0, 5]:
				stroke(center, [Vector2(-9, y + 2), Vector2(-4, y)], tint)
		"wipe":
			stroke(center, [Vector2(-9, -4), Vector2(-6, 6), Vector2(6, 6), Vector2(9, -4), Vector2(4, -6), Vector2(-4, -6), Vector2(-9, -4)], tint)
			stroke(center, [Vector2(-2, 6), Vector2(4, -2)], tint)
		"dome":
			stroke(center, [Vector2(-8, 1), Vector2(-5, -5), Vector2(5, -5), Vector2(8, 1), Vector2(-8, 1)], tint)
			for x in [-6, 0, 6]:
				stroke(center, [Vector2(x, 4), Vector2(x * 1.25, 7)], tint)
		"radio_menu":
			draw_rect(Rect2(center - Vector2(9, 5), Vector2(18, 13)), tint, false, 1.4)
			stroke(center, [Vector2(-6, -5), Vector2(6, -10)], tint)
			draw_circle(center + Vector2(4, 2), 2.2, tint, false, 1.3, true)
			stroke(center, [Vector2(-6, 1), Vector2(-1, 1)], tint)
		"radio_power":
			draw_arc(center, 7.0, -0.91, 4.05, 20, tint, 1.4, true)
			stroke(center, [Vector2(0, -9), Vector2(0, -1)], tint)
		"vhs":
			draw_rect(Rect2(center - Vector2(10, 6), Vector2(20, 12)), tint, false, 1.4)
			draw_circle(center + Vector2(-4, -1), 2.0, tint, false, 1.1, true)
			draw_circle(center + Vector2(4, -1), 2.0, tint, false, 1.1, true)
			stroke(center, [Vector2(-4, 6), Vector2(-3, 3), Vector2(3, 3), Vector2(4, 6)], tint)
		"brake":
			draw_rect(Rect2(center - Vector2(9, 6), Vector2(18, 12)), tint, false, 1.4)
			for y in [-2, 2]:
				stroke(center, [Vector2(-5, y), Vector2(5, y)], tint)
		"gas":
			stroke(center, [Vector2(-7, 9), Vector2(-2, -9), Vector2(6, -9), Vector2(3, 9), Vector2(-7, 9)], tint)
			for y in [-4, 0, 4]:
				stroke(center, [Vector2(-1, y), Vector2(2, y)], tint)
		"center":
			draw_circle(center, 6.0, tint, false, 1.3, true)
			for direction in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
				stroke(center, [direction * 5.0, direction * 10.0], tint)

func chevron(center: Vector2, direction: float, tint: Color) -> void:
	stroke(center, [Vector2(-direction * 4, -7), Vector2(direction * 3, 0), Vector2(-direction * 4, 7)], tint, 1.8)

func stroke(center: Vector2, points: Array, tint: Color, width: float = 1.4) -> void:
	var line := PackedVector2Array()
	for point: Vector2 in points:
		line.append(point + center)
	draw_polyline(line, tint, width, true)

func free_drive_rect() -> Rect2:
	return Rect2(Vector2(375, 430) + origin(), Vector2(210, 44))

func paint_card() -> void:
	var bounds := get_viewport().get_visible_rect()
	draw_rect(bounds, Color(0.014, 0.025, 0.032, 0.68))
	var base := origin()
	var title := "N I G H T   H A U L"
	var sub := "COUNTY ROAD 06    /    NH-19"
	var note := "Последняя передача"
	var button := "ENTER CAB"
	if game.suspended:
		title = "P A U S E D"
		note = "Your truck is waiting."
		button = "RESUME"
	elif game.screen == "end":
		title = "ПОСЛЕДНЯЯ ПЕРЕДАЧА" if game.chapter != null else ("H A U L   C O M P L E T E" if game.drive.finished else "H A U L   L O S T")
		sub = "NH-19    /    END OF TRANSMISSION" if game.chapter != null else ("CHECKPOINT REACHED" if game.drive.finished else "WINDSHIELD FAILED")
		note = "Конец первой главы" if game.chapter != null else "%d / 5 encounters   ·   %d%% glass integrity" % [game.drive.encounters, int(game.drive.integrity)]
		button = "DRIVE AGAIN"
	aligned(base + Vector2(480, 152), sub, 14, AMBER)
	aligned(base + Vector2(480, 225), title, 45 if game.screen != "end" else 34, PAPER)
	aligned(base + Vector2(480, 276), note, 19, SOFT)
	var rect := Rect2(START.position + base, START.size)
	draw_rect(rect, Color(0.04, 0.06, 0.06, 0.94))
	draw_rect(rect, AMBER, false, 1.4)
	aligned(rect.get_center() + Vector2(0, 6), button, 18, AMBER)

	if not game.suspended:
		var free_drive := free_drive_rect()
		draw_rect(free_drive, Color(0.02, 0.04, 0.044, 0.58))
		aligned(free_drive.get_center() + Vector2(0, 5), "FREE DRIVE", 13, SOFT)

func aligned(pos: Vector2, value: String, font_size: int, color: Color) -> void:
	var width := ThemeDB.fallback_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	text_at(pos - Vector2(width * 0.5, 0), value, font_size, color)

func text_at(pos: Vector2, value: String, font_size: int, color: Color, width: int = -1) -> void:
	draw_string(ThemeDB.fallback_font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, color)
