extends Control

const STAGE := Vector2(960, 540)
const START := Rect2(335, 345, 290, 74)
const PAPER := Color("#e3dcc8")
const AMBER := Color("#e7ae74")
const SOFT := Color("#adbbb9")
const ACTION_RECTS := {
	"left": Rect2(26, 477, 72, 53),
	"right": Rect2(110, 477, 72, 53),
	"brake": Rect2(778, 477, 68, 53),
	"gas": Rect2(861, 477, 72, 53)
}
const DASH_LABELS := {"ignition": "IGN", "lights": "LAMPS", "radio": "RADIO", "wipe": "WIPER"}
const INCIDENTS := {
	"flee": "It backed into the trees.",
	"dodge": "Something brushed the trailer.",
	"ram": "Impact. Check the glass.",
	"claw": "The windshield is giving way.",
	"shed": "It's off the glass."
}

var game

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
	return Rect2(safe.get_center().x - 52, safe.end.y - 44, 104, 36)

func dash_at(point: Vector2, radius: float = 29.0) -> String:
	var best := radius
	var action := ""
	for name: String in DASH_LABELS:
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
		return
	var safe := safe_area()
	var focus: bool = game.look_target.length() < 0.45
	for name: String in DASH_LABELS:
		var marker: Vector2 = game.project_control(name)
		if marker.x == INF or not safe.grow(-16.0).has_point(marker):
			continue
		var show_tag: bool = not game.ignition or game.controls_hint > 0 or not focus or (name == "wipe" and game.drive.grip > 0.0)
		draw_circle(marker, 3.0, AMBER, false, 1.0, true)
		if show_tag:
			var caption: String = DASH_LABELS[name]
			if name == "radio" and game.radio > 0:
				caption = ["", "91.3", "CH 06"][game.radio]
			text_at(marker + Vector2(7, -6), caption, 11, PAPER)

	for action: String in ACTION_RECTS:
		var button := action_rect(action)
		var down: bool = game.held_actions.values().has(action)
		var tint := AMBER if down else Color(0.85, 0.84, 0.72, 0.70)
		var center := button.get_center()
		draw_style_underline(button, tint, down)
		match action:
			"left", "right":
				var dir := -1 if action == "left" else 1
				draw_polyline(PackedVector2Array([center + Vector2(-dir * 5, -8), center + Vector2(dir * 5, 0), center + Vector2(-dir * 5, 8)]), tint, 2.0, true)
			"brake":
				aligned(center + Vector2(0, 4), "BRAKE", 13, tint)
			"gas":
				aligned(center + Vector2(0, 4), "GAS", 13, tint)

	if game.look_target.length() > 0.36:
		var center := recenter_rect()
		draw_rect(center, Color(0.025, 0.042, 0.042, 0.63))
		aligned(center.get_center() + Vector2(0, 4), "CENTER VIEW", 11, SOFT)

	var status := ""
	if not game.ignition:
		status = "Turn the key on the dash"
	elif game.drive.grip > 0.0:
		status = "Clear the windshield"
	elif game.drive.result_time > 0.0 and INCIDENTS.has(game.drive.result):
		status = INCIDENTS[game.drive.result]
	elif game.controls_hint > 0:
		status = "Drag to look around the cab"
	if status != "":
		var center := Vector2(safe.get_center().x, safe.position.y + 43.0)
		var width := ThemeDB.fallback_font.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_rect(Rect2(center.x - width * 0.5 - 13, center.y - 21, width + 26, 29), Color(0.02, 0.035, 0.041, 0.82))
		aligned(center, status, 15, PAPER)

func draw_style_underline(rect: Rect2, tint: Color, down: bool) -> void:
	draw_rect(rect, Color(0.035, 0.048, 0.049, 0.50 if down else 0.28))
	draw_line(rect.end - Vector2(rect.size.x - 13, 5), rect.end - Vector2(13, 5), tint, 1.5)

func paint_card() -> void:
	var bounds := get_viewport().get_visible_rect()
	draw_rect(bounds, Color(0.014, 0.025, 0.032, 0.68))
	var base := origin()
	var title := "N I G H T   H A U L"
	var sub := "COUNTY ROAD 06    /    02:17 AM"
	var note := "A night delivery. One road through the woods."
	var button := "ENTER CAB"
	if game.suspended:
		title = "P A U S E D"
		note = "Your truck is waiting."
		button = "RESUME"
	elif game.screen == "end":
		title = "H A U L   C O M P L E T E" if game.drive.finished else "H A U L   L O S T"
		sub = "CHECKPOINT REACHED" if game.drive.finished else "WINDSHIELD FAILED"
		note = "%d / 5 encounters   ·   %d%% glass integrity" % [game.drive.encounters, int(game.drive.integrity)]
		button = "DRIVE AGAIN"
	aligned(base + Vector2(480, 152), sub, 14, AMBER)
	aligned(base + Vector2(480, 225), title, 45 if game.screen != "end" else 34, PAPER)
	aligned(base + Vector2(480, 276), note, 19, SOFT)
	var rect := Rect2(START.position + base, START.size)
	draw_rect(rect, Color(0.04, 0.06, 0.06, 0.94))
	draw_rect(rect, AMBER, false, 1.4)
	aligned(rect.get_center() + Vector2(0, 6), button, 18, AMBER)

func aligned(pos: Vector2, value: String, font_size: int, color: Color) -> void:
	var width := ThemeDB.fallback_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	text_at(pos - Vector2(width * 0.5, 0), value, font_size, color)

func text_at(pos: Vector2, value: String, font_size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
