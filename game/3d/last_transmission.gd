extends RefCounted
## A single sequence driven by active play time, with a spatial trigger for the roadside figure.

const MINIMUM_SECONDS := 300.0
const TRUCK_ID := "NH-19"

var elapsed := 0.0
var beat := 0
var deadline := 78.0
var figure_distance := -1.0

func update(delta: float, distance: float) -> String:
	elapsed += delta
	if beat == 3:
		if figure_distance - distance > 14.0 and elapsed < deadline:
			return ""
	elif elapsed < deadline:
		return ""
	match beat:
		0:
			return advance("static", 34.0)
		1:
			return advance("dispatch", 40.0)
		2:
			figure_distance = distance + 64.0
			return advance("figure", 53.0)
		3:
			figure_distance = -1.0
			return advance("vanish", 28.0)
		4:
			return advance("warning", 7.5)
		5:
			return advance("reflection", 1.25)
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
