extends SceneTree
## Runs from the exported resource pack as well as the source tree.

func _initialize() -> void:
	call_deferred("probe")

func probe() -> void:
	var receiver = load("res://game/3d/radio.gd").new()
	root.add_child(receiver)
	var capture := AudioEffectCapture.new()
	var master := AudioServer.get_bus_index("Master")
	AudioServer.add_bus_effect(master, capture)
	var program := receiver.get_node("Program") as AudioStreamPlayer
	var noise := receiver.get_node("Static") as AudioStreamPlayer
	receiver.update_reception(0.0, 0.64)
	receiver.toggle_power()
	noise.stop()
	await create_timer(0.8).timeout
	var rms := await capture_rms(capture)
	receiver.update_reception(2.8, 0.64)
	await create_timer(0.7).timeout
	var weak := await capture_rms(capture)
	receiver.story_interference = 1.0
	await create_timer(0.15).timeout
	var interrupted := await capture_rms(capture)
	receiver.toggle_power()
	AudioServer.remove_bus_effect(master, AudioServer.get_bus_effect_count(master) - 1)
	receiver.queue_free()
	await create_timer(0.18).timeout
	capture = null
	print("Night Haul radio Master RMS: %.1f dB, weak %.1f dB, interrupted %.1f dB" % [rms, weak, interrupted])
	if rms < -30.0 or weak < -30.0 or interrupted > -58.0:
		push_error("Decoded music must reach Master at an audible level and duck during the story")
		quit(1)
		return
	quit()

func capture_rms(capture: AudioEffectCapture) -> float:
	capture.clear_buffer()
	var squares := 0.0
	var sample_count := 0
	for block in range(26):
		await create_timer(0.05).timeout
		var frames := capture.get_buffer(capture.get_frames_available())
		for sample in frames:
			squares += sample.length_squared() * 0.5
		sample_count += frames.size()
	return linear_to_db(sqrt(squares / max(1, sample_count)))
