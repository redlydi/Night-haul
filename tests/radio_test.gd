extends SceneTree

const RECEIVER_PATH := "res://game/3d/radio.gd"
const STATION_NAMES := ["Wild Country", "Midnight Blues", "Highway Rock", "Dispatch", "Unknown Signal"]
const FREQUENCIES := ["96.7 FM", "88.3 FM", "104.5 FM", "CB Channel 19", "66.6 FM"]

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if not ResourceLoader.exists(RECEIVER_PATH):
		fail("The offline receiver is missing")
		return
	var radio = load(RECEIVER_PATH).new()
	root.add_child(radio)
	var program := radio.get_node("Program") as AudioStreamPlayer
	var static_noise := radio.get_node("Static") as AudioStreamPlayer
	if radio.powered or program.playing or static_noise.playing:
		fail("The receiver should start off")
		return
	radio.toggle_power()
	if not radio.powered or not program.playing or not static_noise.playing:
		fail("Power should start both radio audio layers")
		return
	var tracks := {}
	for index in range(STATION_NAMES.size()):
		if radio.station_name != STATION_NAMES[index] or radio.frequency_text != FREQUENCIES[index]:
			fail("Tuner did not select %s on %s" % [STATION_NAMES[index], FREQUENCIES[index]])
			return
		var first_title: String = radio.track_title
		for track in range(3):
			if not program.playing or program.stream == null or program.stream.get_length() < 3.0:
				fail("%s is missing offline audio for %s" % [radio.station_name, radio.track_title])
				return
			if tracks.has(program.stream.resource_path) or radio.track_title.is_empty():
				fail("Each station entry needs an identifiable, distinct recording")
				return
			tracks[program.stream.resource_path] = true
			radio.step_track(1)
		if radio.track_title != first_title:
			fail("Track changes should wrap within the station")
			return
		radio.step_station(1)
	if radio.station_name != "Wild Country":
		fail("Tuning past the final station should return to Wild Country")
		return
	radio.step_station(-1)
	if radio.station_name != "Unknown Signal":
		fail("Tuning backward from the first station should reach Unknown Signal")
		return
	radio.update_reception(0.0, 0.0)
	var weak_signal: float = radio.signal_strength
	radio.update_reception(3.2, 0.0)
	if radio.signal_strength <= weak_signal:
		fail("The unknown signal should emerge farther along the route")
		return
	radio.step_station(1)
	radio.update_reception(0.0, 0.0)
	var clear_signal: float = radio.signal_strength
	radio.update_reception(0.0, 1.0)
	var rainy_signal: float = radio.signal_strength
	radio.update_reception(3.2, 1.0)
	if rainy_signal >= clear_signal or radio.signal_strength >= rainy_signal:
		fail("Storms and distance should weaken FM reception independently")
		return
	radio.adjust_volume(-2.0)
	await create_timer(0.15).timeout
	if radio.volume != 0.0 or program.volume_db > -65.0 or static_noise.volume_db > -65.0:
		fail("Minimum volume should silence program and interference")
		return
	radio.adjust_volume(2.0)
	if radio.volume != 1.0:
		fail("Volume should cap at full scale")
		return
	radio.set_suspended(true)
	if not program.stream_paused or not static_noise.stream_paused:
		fail("Pause should suspend both radio audio layers")
		return
	radio.set_suspended(false)
	var current_title: String = radio.track_title
	program.seek(program.stream.get_length() - 0.04)
	await create_timer(0.45).timeout
	if radio.track_title == current_title or not program.playing:
		fail("The playlist should advance after the recording ends")
		return
	radio.toggle_power()
	if radio.powered or program.playing or static_noise.playing:
		fail("Power-off should stop both radio audio layers")
		return
	radio.queue_free()
	await create_timer(0.18).timeout
	print("Night Haul radio checks: offline playlists, tuner, storm reception, volume, auto advance and pause passed")
	quit(0)

func fail(message: String) -> void:
	printerr(message)
	quit(1)
