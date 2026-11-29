extends RefCounted
## Dimensions in metres, shared by streamed geometry and driving.

const CHUNK := 68.0
const PAVEMENT_EDGE := 14.0
const WHITE_LINE := 4.36
const LANE_ORIGIN := 2.12
const LANE_METRES := 1.65
const GRAVEL_WIDTH := 1.35
const RAIL_OFFSET := 0.64
const RAIL_FACE := 0.055

static func guardrail_side(index: int) -> float:
	if posmod(index, 6) in [0, 1, 3]:
		return -1.0 if posmod(index, 12) < 6 else 1.0
	return 0.0
