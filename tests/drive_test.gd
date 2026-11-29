extends SceneTree

var failures := 0

func _initialize() -> void:
	var model := load("res://game/drive.gd") as Script
	if model == null:
		push_error("Drive simulation is missing")
		quit(1)
		return
	var drive = model.new()
	for scenario in [
		["flee", 18.0, 0.0, true],
		["ram", 101.0, 0.0, false],
		["dodge", 70.0, 1.7, false],
		["latch", 65.0, 0.0, false],
	]:
		drive.reset()
		drive.spawn(0, 0.0, 1.0)
		drive.speed = scenario[1]
		drive.lane = scenario[2]
		drive.step(0.1, 0.0, scenario[3], false, false)
		check(drive.result == scenario[0], "Encounter outcome: " + scenario[0])
	drive.reset()
	drive.spawn(0, 0.0, 1.0)
	drive.step(0.1, 0.0, false, false, false)
	drive.step(0.6, 0.0, false, false, false)
	drive.step(1.0, 0.0, false, false, true)
	check(drive.result == "shed" and drive.integrity == 100.0, "Wipers remove an attached creature")
	drive.reset()
	drive.spawn(1, 0.0, 1.0)
	drive.step(0.1, 0.0, false, false, false)
	drive.step(1.0, 0.0, false, false, false)
	drive.step(1.7, 0.0, false, false, false)
	check(drive.integrity < 100.0, "Ignoring a creature damages the glass")
	drive.reset()
	for frame in range(120):
		drive.step(1.0 / 60.0, -1.0, false, false, false)
	check(drive.lane <= -2.5, "Steering reaches the centre of the oncoming lane")
	drive.reset()
	for frame in range(180):
		drive.step(1.0 / 60.0, 1.0, false, false, false)
	check(drive.lane > 4.5 and drive.speed >= 65.0, "The paved shoulder supports steering at cruise speed")
	drive.reset()
	drive.lane = -8.5
	for frame in range(120):
		drive.step(1.0 / 60.0, -1.0, false, false, false)
	check(drive.lane > -9.5 and drive.lane < -8.5 and drive.speed < 59.0, "The left guardrail deflects the truck and scrubs speed")
	drive.reset()
	drive.lane = 6.8
	for frame in range(120):
		drive.step(1.0 / 60.0, 1.0, false, false, false)
	check(drive.lane > 6.8 and drive.lane < 7.3 and drive.speed < 59.0, "The unguarded gravel verge limits travel and reduces grip")
	var profile := preload("res://game/route_profile.gd")
	for boundary in [Vector2(profile.CHUNK * 2.0 - 1.5, -1.0),
			Vector2(profile.CHUNK * 6.0 - 2.5, 1.0)]:
		drive.reset()
		drive.distance = boundary.x
		drive.lane = (boundary.y * 14.0 - profile.LANE_ORIGIN) / profile.LANE_METRES
		drive.move_across_road(0.0, 1.0 / 60.0)
		var lateral: float = profile.LANE_ORIGIN + drive.lane * profile.LANE_METRES
		check(absf(lateral) < 13.4 and drive.speed < 64.5,
			"The guardrail affects a parallel cab across the chunk boundary")
	drive.reset()
	for frame in range(60 * 240):
		drive.step(1.0 / 60.0, 0.0, false, true, true)
	check(drive.encounters == 5 and drive.finished, "A complete haul ends after five encounters")
	check(absf(drive.distance - 4363.33) < 1.0, "The checkpoint is in the same place with the gas held")
	drive.reset()
	for frame in range(60 * 300):
		drive.step(1.0 / 60.0, 0.0, true, false, false)
	check(not drive.finished and drive.elapsed < 2.0, "Parking does not reach the checkpoint")
	drive.spawn(1, 0.0, 1.0)
	drive.step(0.1, 0.0, true, false, false)
	check(drive.result == "latch", "The stalking variant attacks a stopped truck")
	drive.reset()
	drive.integrity = 1.0
	drive.speed = 110.0
	drive.spawn(3, 0.0, 1.0)
	drive.step(0.1, 0.0, false, true, false)
	check(drive.failed and not drive.finished, "Fatal glass damage fails the haul")
	print("Night Haul drive checks: ", failures, " failures")
	quit(1 if failures else 0)

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
