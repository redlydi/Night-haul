extends RefCounted
## A single sequence driven by active play time, with a spatial trigger for the roadside figure.

const MINIMUM_SECONDS := 300.0
const DISPATCH_TO_FIGURE := 17.0
const FIGURE_TIMEOUT := 36.0
const VANISH_TO_WARNING := 9.0
const WARNING_TO_MIRROR := 2.5
const MIRROR_SECONDS := 5.4
const TRUCK_ID := "NH-19"

var elapsed := 0.0
var beat := 0
var deadline := 78.0
var figure_distance := -1.0

func update(delta: float, distance: float, speed_mps: float = 0.0) -> String:
	elapsed += delta
	if beat == 3:
		if figure_distance - distance > 9.0 and elapsed < deadline:
			return ""
	elif elapsed < deadline:
		return ""
	match beat:
		0:
			return advance("static", 34.0)
		1:
			return advance("dispatch", DISPATCH_TO_FIGURE)
		2:
			figure_distance = distance + 40.0 + clampf(speed_mps, 0.0, 31.0) * 1.2
			return advance("figure", FIGURE_TIMEOUT)
		3:
			figure_distance = -1.0
			return advance("vanish", VANISH_TO_WARNING)
		4:
			return advance("warning", WARNING_TO_MIRROR)
		5:
			return advance("reflection", MIRROR_SECONDS)
		6:
			return advance("silence", 11.0)
		7:
			return advance("restore", 0.0)
	return ""

func advance(event: String, delay: float) -> String:
	beat += 1
	deadline = elapsed + delay
	return event

func complete() -> bool:
	return beat >= 8 and elapsed >= MINIMUM_SECONDS
