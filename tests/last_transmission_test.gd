extends SceneTree

const Story := preload("res://game/3d/last_transmission.gd")
const EXPECTED := ["static", "dispatch", "figure", "vanish", "warning", "reflection", "silence", "restore"]

func _initialize() -> void:
	for speed in [0.0, 6.0, 31.0]:
		var story := Story.new()
		var events := []
		for tick in range(601):
			var distance := minf(tick * 0.5 * speed, 4364.0)
			var event := story.update(0.5, distance, speed)
			if event != "":
				events.append(event)
		if events != EXPECTED or not story.complete():
			push_error("Unexpected sequence with speed %s: %s" % [speed, events])
			quit(1)
			return
	print("Last Transmission: complete sequence at standstill, slow and fast speeds")
	quit(0)
