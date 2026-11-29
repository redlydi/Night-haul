extends RefCounted
## Speeds are km/h and distances are metres. Checkpoint progress depends on motion.

const RoadProfile := preload("res://game/route_profile.gd")
const DURATION := 238.0
const CRUISE_SPEED := 66.0
const CHECKPOINT_METRES := DURATION * CRUISE_SPEED / 3.6
const CUES := [26.0, 72.0, 119.0, 169.0, 213.0]
const POSITIONS := [0.0, -0.9, 0.85, 0.0, -0.65]
const DISTANCES := [103.0, 91.0, 108.0, 95.0, 110.0]
const TRUCK_HALF_WIDTH := 1.28
const TRUCK_NOSE := 3.2
const TRUCK_REAR := 2.5

var elapsed := 0.0
var distance := 0.0
var speed := 65.0
var lane := 0.0
var steering := 0.0
var yaw_offset := 0.0
var integrity := 100.0
var encounters := 0
var active := false
var creature_x := 0.0
var creature_z := 0.0
var jump := 0.0
var grip := 0.0
var result := ""
var result_time := 0.0
var failed := false
var finished := false

func reset() -> void:
	elapsed = 0.0
	distance = 0.0
	speed = 65.0
	lane = 0.0
	steering = 0.0
	yaw_offset = 0.0
	integrity = 100.0
	encounters = 0
	active = false
	creature_x = 0.0
	creature_z = 0.0
	jump = 0.0
	grip = 0.0
	result = ""
	result_time = 0.0
	failed = false
	finished = false

func spawn(index: int, x: float, z: float) -> void:
	encounters = index + 1
	creature_x = x
	creature_z = z
	active = true
	result = ""

func step(dt: float, steer: float, brake: bool, throttle: bool, wipe: bool, encounters_enabled: bool = true, cruise_target: float = CRUISE_SPEED) -> void:
	if failed or finished:
		return
	result_time = maxf(result_time - dt, 0.0)
	var target := 0.0 if brake else (110.0 if throttle else cruise_target)
	speed = move_toward(speed, target, (53.0 if brake else 19.0) * dt)
	steering = move_toward(steering, steer, dt * (4.6 if steer != 0.0 else 3.3))
	var rolling := clampf(speed / 26.0, 0.0, 1.0)
	yaw_offset = move_toward(yaw_offset, -steering * lerpf(0.22, 0.135, speed / 110.0) * rolling, dt * 0.86)
	var lateral_speed := -sin(yaw_offset) * (speed / 3.6)
	distance += speed / 3.6 * dt
	move_across_road(lateral_speed * dt, dt)
	elapsed = distance * 3.6 / CRUISE_SPEED
	if encounters_enabled and encounters < CUES.size() and elapsed >= CUES[encounters]:
		spawn(encounters, POSITIONS[encounters], DISTANCES[encounters])
	if active:
		approach(dt, brake)
	elif jump > 0.0:
		jump = maxf(jump - dt, 0.0)
		if jump == 0.0:
			grip = 1.65
	elif grip > 0.0:
		if wipe:
			grip = 0.0
			report("shed")
		else:
			grip = maxf(grip - dt, 0.0)
			if grip == 0.0:
				damage(39.0)
				report("claw")
	finished = distance >= CHECKPOINT_METRES and not failed

func move_across_road(travel: float, dt: float) -> void:
	var next_lateral := RoadProfile.LANE_ORIGIN + lane * RoadProfile.LANE_METRES + travel
	var edge := RoadProfile.PAVEMENT_EDGE
	var side := signf(next_lateral)
	# A rail remains in contact until the rear clears its final segment.
	var front_chunk := floori((distance + TRUCK_NOSE) / RoadProfile.CHUNK)
	var rear_chunk := floori((distance - TRUCK_REAR) / RoadProfile.CHUNK)
	var guarded := side != 0.0 and (side == RoadProfile.guardrail_side(front_chunk)
		or side == RoadProfile.guardrail_side(rear_chunk))
	var body_reach := TRUCK_HALF_WIDTH + absf(sin(yaw_offset)) * TRUCK_NOSE
	var verge_limit := RoadProfile.RAIL_OFFSET - RoadProfile.RAIL_FACE if guarded else RoadProfile.GRAVEL_WIDTH
	var limit := edge + verge_limit - body_reach
	var lateral := clampf(next_lateral, -limit, limit)
	lane = (lateral - RoadProfile.LANE_ORIGIN) / RoadProfile.LANE_METRES
	var rail_penetration := absf(next_lateral) - limit
	if guarded and (rail_penetration > 0.001 or (side * travel > 0.0 and rail_penetration > -0.12)):
		speed = move_toward(speed, minf(speed, 14.0), 47.0 * dt)
		yaw_offset = move_toward(yaw_offset, 0.0, 1.7 * dt)
	elif absf(lateral) + 0.96 > edge:
		speed = move_toward(speed, minf(speed, 41.0), 25.0 * dt)

func approach(dt: float, brake: bool) -> void:
	creature_z -= (speed / 3.6 + 6.0) * dt
	var stalks := encounters in [2, 5]
	if stalks and creature_z < 48.0 and creature_z > 13.0:
		creature_x = move_toward(creature_x, lane, 0.42 * dt)
	var separation := absf(creature_x - lane)
	if not stalks and creature_z < 29.0 and brake and speed <= 23.0:
		active = false
		report("flee")
	elif creature_z <= 6.0:
		active = false
		if separation > 0.67:
			report("dodge")
		elif speed >= 87.0:
			damage(17.0)
			speed *= 0.76
			report("ram")
		else:
			jump = 0.56
			report("latch")

func damage(amount: float) -> void:
	integrity = maxf(integrity - amount, 0.0)
	failed = integrity <= 0.0

func report(outcome: String) -> void:
	result = outcome
	result_time = 3.2
