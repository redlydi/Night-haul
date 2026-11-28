extends RefCounted

const Drive = preload("res://game/drive.gd")
const MIST = preload("res://assets/mist.png")
const WOODS = preload("res://assets/woods.png")
const CRAWLER = preload("res://assets/crawler.png")
const GRIP = preload("res://assets/grip.png")
const HORIZON := 235.0
const FAR := 230.0

var canvas: Node2D
var lane := 0.0
var metres := 0.0
var clock := 0.0
var shake := Vector2.ZERO

func paint(target: Node2D, drive: Drive, time: float, vibration: Vector2, bounds: Rect2) -> void:
	canvas = target
	lane = drive.lane
	metres = drive.distance
	clock = time
	shake = vibration
	var drift := (sin(metres * 0.002) * 16.0 - lane * 9.0)
	var width := maxf(bounds.size.x + 86.0, bounds.size.y * 16.0 / 9.0 + 86.0)
	var height := width * 9.0 / 16.0
	canvas.draw_rect(bounds, Color("#070d11"))
	canvas.draw_texture_rect(WOODS, Rect2(480 - width / 2 + drift + shake.x,
		HORIZON - height * 0.43 + shake.y, width, height), false)
	var last := FAR
	for row in range(1, 46):
		var depth := 1360.0 / (float(row) * 5.3 + 1360.0 / FAR)
		var light := exp(-depth / 51.0)
		var bit := fposmod(metres + depth, 6.4)
		var road_tint := Color("#172226").lerp(Color("#635c48"), light)
		var verge_tint := Color("#10191a").lerp(Color("#383827"), light)
		if bit < 3.2:
			road_tint = road_tint.darkened(0.027)
			verge_tint = verge_tint.darkened(0.09)
		band(last, depth, -10.0, -6.1, verge_tint.lerp(Color("#070d11"), 0.80))
		band(last, depth, 6.1, 10.0, verge_tint.lerp(Color("#070d11"), 0.80))
		band(last, depth, -6.1, 6.1, verge_tint.lerp(Color("#070d11"), 0.27))
		band(last, depth, -3.68, 3.68, road_tint.darkened(0.19))
		band(last, depth, -2.65, 2.65, road_tint)
		band(last, depth, -1.2, 1.2, road_tint.lightened(0.045 * light))
		var edge := Color("#25302e").lerp(Color("#a39a75"), light)
		band(last, depth, -3.37, -3.30, edge)
		band(last, depth, 3.30, 3.37, edge)
		if fposmod(metres + (depth + last) / 2.0, 19.0) < 7.1:
			band(last, depth, -0.06, 0.06, Color("#2c3028").lerp(Color("#b89953"), light))
		last = depth
	paint_gravel()
	paint_posts()
	canvas.draw_texture_rect(MIST, Rect2(-120 + sin(clock * 0.34) * 130, 198, 1120, 95), false)
	canvas.draw_texture_rect(MIST, Rect2(165 + cos(clock * 0.46) * 138, 204, 890, 80), false, Color(1, 1, 1, 0.6))
	paint_creature(drive)
	canvas = null

func project(x: float, z: float) -> Vector2:
	var depth := maxf(z, 4.5)
	var perspective := 287.0 / depth
	var bend := sin(metres * 0.0038) * minf(z * z * 0.0021, 43.0)
	return Vector2(480 + (x - lane * 1.83 + bend) * perspective, HORIZON + 1360.0 / depth) + shake

func band(far: float, near: float, left: float, right: float, tint: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([
		project(left, far), project(right, far), project(right, near), project(left, near)
	]), tint)

func paint_gravel() -> void:
	var first := floori(metres / 1.47)
	for i in range(80, 3, -1):
		var index := first + i
		var depth := index * 1.47 - metres
		var scale := 287.0 / depth
		var scatter := sin(index * 71.33)
		var x := scatter * (2.95 if i % 3 != 0 else 6.3)
		var point := project(x, depth)
		var light := exp(-depth / 37.0)
		var tint := Color(0.71, 0.66, 0.49, light * 0.21) if i % 2 == 0 else Color(0.04, 0.05, 0.04, light * 0.46)
		canvas.draw_line(point, point + Vector2(maxf(scale * 0.12, 1.0), maxf(scale * 0.02, 0.5)), tint, 1.0)

func paint_posts() -> void:
	for i in range(9, -1, -1):
		var depth := i * 21.0 + 6.0 + fposmod(-metres, 21.0)
		var scale := 287.0 / depth
		var brightness := exp(-depth / 45.0)
		for side in [-1.0, 1.0]:
			var base := project(side * 4.48, depth)
			var top := base - Vector2(0, scale * 0.76)
			canvas.draw_line(base, top, Color("#263331").lerp(Color("#9a8a64"), brightness), maxf(scale * 0.12, 1.0))
			canvas.draw_circle(top, maxf(scale * 0.095, 1.0), Color(0.96, 0.65, 0.34, brightness))

func paint_creature(drive: Drive) -> void:
	if drive.active:
		var point := project(drive.creature_x * 1.83, drive.creature_z)
		var size := clampf(1490.0 / drive.creature_z, 11.0, 228.0)
		var gait := sin(clock * 17.0) * size * 0.042
		var light := clampf(1.09 - drive.creature_z / 130.0, 0.26, 0.94)
		var sprite := Rect2(point.x - size * 0.4 + gait, point.y - size * 0.77, size * 0.8, size)
		canvas.draw_texture_rect(CRAWLER, sprite, false, Color(light, light, light * 0.95))
		if drive.creature_z > 22.0:
			for side in [-1, 1]:
				canvas.draw_circle(Vector2(sprite.get_center().x + side * size * 0.039, sprite.position.y + size * 0.49), maxf(0.8, size * 0.012), Color(0.88, 0.78, 0.59, 0.8))
	elif drive.jump > 0.0 or drive.grip > 0.0 or (drive.result == "shed" and drive.result_time > 2.8):
		var progress := pow(1.0 - drive.jump / 0.56, 1.25)
		var slip := clampf((3.2 - drive.result_time) / 0.4, 0.0, 1.0) if drive.result == "shed" else 0.0
		var size := lerpf(132.0, 585.0, progress)
		var center := Vector2(480 + sin(clock * 19.0) * 6 + slip * 330, lerpf(339.0, 223.0, progress) - sin(progress * PI) * 61 + slip * 310) + shake
		canvas.draw_texture_rect(GRIP, Rect2(center - Vector2(size, size * 0.89) / 2, Vector2(size, size * 0.89)), false, Color(0.73, 0.77, 0.76))
	elif drive.result == "flee" and drive.result_time > 2.3:
		var flight := (3.2 - drive.result_time) / 0.9
		var direction := -1.0 if drive.creature_x < 0.0 else 1.0
		var point := project(drive.creature_x * 1.83 + direction * flight * 10.0, maxf(drive.creature_z, 12.0) + flight * 22.0)
		var size := lerpf(64.0, 22.0, flight)
		canvas.draw_texture_rect(CRAWLER, Rect2(point - Vector2(size * 0.4, size * 0.75), Vector2(size * 0.8, size)), false, Color(0.46, 0.49, 0.46, 1.0 - flight))
