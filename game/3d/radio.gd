extends Node
## Offline cabin receiver. Distance is driven route kilometres; weather is 0–1.

signal display_changed

const INTERFERENCE := preload("res://assets/3d/radio/tuner-static.ogg")
const DISPATCH := 3
const UNKNOWN_SIGNAL := 4
const TUNE_SECONDS := 0.24
const STATIONS := [
	{
		"name": "Wild Country", "frequency": "96.7 FM", "range_km": 3.5,
		"tracks": [
			["Bama Country", preload("res://assets/3d/radio/bama-country.ogg")],
			["Guts and Bourbon", preload("res://assets/3d/radio/guts-and-bourbon.ogg")],
			["River Valley Breakdown", preload("res://assets/3d/radio/river-valley-breakdown.ogg")],
		],
	},
	{
		"name": "Midnight Blues", "frequency": "88.3 FM", "range_km": 4.1,
		"tracks": [
			["Nile's Blues", preload("res://assets/3d/radio/niles-blues.ogg")],
			["Porch Blues", preload("res://assets/3d/radio/porch-blues.ogg")],
			["Dirt Rhodes", preload("res://assets/3d/radio/dirt-rhodes.ogg")],
		],
	},
	{
		"name": "Highway Rock", "frequency": "104.5 FM", "range_km": 3.2,
		"tracks": [
			["Riptide", preload("res://assets/3d/radio/riptide.ogg")],
			["Feelin Good", preload("res://assets/3d/radio/feelin-good.ogg")],
			["Sax, Rock, and Roll", preload("res://assets/3d/radio/sax-rock-and-roll.ogg")],
		],
	},
	{
		"name": "Dispatch", "frequency": "CB Channel 19", "range_km": 5.6,
		"tracks": [
			["County Road Advisory", preload("res://assets/3d/radio/dispatch-advisory.ogg")],
			["Driver Check-In", preload("res://assets/3d/radio/dispatch-check-in.ogg")],
			["Checkpoint Relay", preload("res://assets/3d/radio/dispatch-checkpoint.ogg")],
		],
	},
	{
		"name": "Unknown Signal", "frequency": "66.6 FM", "range_km": 3.9,
		"tracks": [
			["Unidentified Caller", preload("res://assets/3d/radio/unknown-caller.ogg")],
			["After the Mile Marker", preload("res://assets/3d/radio/unknown-marker.ogg")],
			["Open Carrier", preload("res://assets/3d/radio/unknown-carrier.ogg")],
		],
	},
]

var powered := false
var volume := 0.82
var signal_strength := 1.0
var station_index := 0
var station_name: String:
	get:
		return STATIONS[station_index].name
var frequency_text: String:
	get:
		return STATIONS[station_index].frequency
var track_title: String:
	get:
		return _selected_track()[0]

var _track_indices: Array[int] = []
var _playheads: Array[float] = []
var _program := AudioStreamPlayer.new()
var _static := AudioStreamPlayer.new()
var _highpass := AudioEffectHighPassFilter.new()
var _lowpass := AudioEffectLowPassFilter.new()
var _bus_name: StringName
var _distance_km := 0.0
var _weather := 0.0
var story_interference := 0.0
var _mixed_signal := 1.0
var _tune_remaining := 0.0
var _suspended := false
var _mix_confirmed := false

func _init() -> void:
	_track_indices.resize(STATIONS.size())
	_track_indices.fill(0)
	_playheads.resize(STATIONS.size())
	_playheads.fill(0.0)

func _ready() -> void:
	_bus_name = StringName("Night Haul Radio %s" % get_instance_id())
	var bus := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, _bus_name)
	AudioServer.set_bus_send(bus, &"Master")
	_highpass.resonance = 0.9
	_lowpass.resonance = 0.9
	AudioServer.add_bus_effect(bus, _highpass)
	AudioServer.add_bus_effect(bus, _lowpass)
	_program.name = "Program"
	_program.bus = _bus_name
	_program.finished.connect(_on_track_finished)
	add_child(_program)
	_static.name = "Static"
	var loop := INTERFERENCE.duplicate() as AudioStreamOggVorbis
	loop.loop = true
	_static.stream = loop
	add_child(_static)
	_apply_mix()
	set_process(false)

func _exit_tree() -> void:
	var bus := AudioServer.get_bus_index(_bus_name)
	if bus >= 0:
		AudioServer.remove_bus(bus)

func toggle_power() -> void:
	if powered:
		_store_playhead()
		_program.stop()
		_static.stop()
	powered = not powered
	if powered:
		_mixed_signal = signal_strength
		_tune_remaining = TUNE_SECONDS
		_play_current()
		_static.play()
		_static.stream_paused = _suspended
		_apply_mix()
	set_process(powered)
	display_changed.emit()

func step_station(direction: int) -> void:
	if not powered or direction == 0:
		return
	_store_playhead()
	station_index = posmod(station_index + signi(direction), STATIONS.size())
	update_reception(_distance_km, _weather)
	_tune_remaining = TUNE_SECONDS
	_play_current()
	_apply_mix()
	display_changed.emit()

func step_track(direction: int) -> void:
	if not powered or direction == 0:
		return
	var tracks: Array = STATIONS[station_index].tracks
	_track_indices[station_index] = posmod(_track_indices[station_index] + signi(direction), tracks.size())
	_playheads[station_index] = 0.0
	_play_current()
	display_changed.emit()

func adjust_volume(delta: float) -> void:
	volume = clampf(volume + delta, 0.0, 1.0)
	if powered:
		_apply_mix()
	display_changed.emit()

func set_suspended(paused: bool) -> void:
	_suspended = paused
	_program.stream_paused = paused
	_static.stream_paused = paused

func update_reception(distance_km: float, weather_strength: float) -> void:
	_distance_km = maxf(distance_km, 0.0)
	_weather = clampf(weather_strength, 0.0, 1.0)
	var range_km: float = STATIONS[station_index].range_km
	var coverage := 1.0 - smoothstep(0.45, range_km, _distance_km) * 0.68
	if station_index == UNKNOWN_SIGNAL:
		coverage = lerpf(0.22, 0.82, smoothstep(0.25, range_km, _distance_km))
	# Break up reception through the terrain without making it flicker frame to frame.
	var shadow := (0.5 + 0.5 * sin(_distance_km * 17.0 + station_index * 2.7))
	var fading := shadow * smoothstep(0.35, 2.8, _distance_km) * (0.10 + 0.13 * _weather)
	var storm_loss := 0.12 if station_index == DISPATCH else 0.24
	signal_strength = clampf(coverage - fading - _weather * storm_loss, 0.06, 1.0)

func _process(delta: float) -> void:
	if _suspended:
		return
	_mixed_signal = move_toward(_mixed_signal, signal_strength, delta * 2.8)
	_tune_remaining = maxf(0.0, _tune_remaining - delta)
	_apply_mix()
	if OS.is_debug_build() and not _mix_confirmed and story_interference < 0.1:
		var bus := AudioServer.get_bus_index(_bus_name)
		if AudioServer.get_bus_peak_volume_left_db(bus, 0) > -29.0:
			_mix_confirmed = true
			print("Night Haul: radio signal reached mix")

func _selected_track() -> Array:
	return STATIONS[station_index].tracks[_track_indices[station_index]]

func _play_current() -> void:
	_program.stream = _selected_track()[1]
	_program.play(_playheads[station_index])
	_program.stream_paused = _suspended

func _store_playhead() -> void:
	_playheads[station_index] = _program.get_playback_position()

func _on_track_finished() -> void:
	step_track(1)

func _apply_mix() -> void:
	var tuning := _tune_remaining / TUNE_SECONDS
	var clarity := _mixed_signal * (1.0 - tuning * 0.74)
	var is_voice := station_index == DISPATCH or station_index == UNKNOWN_SIGNAL
	_highpass.cutoff_hz = 230.0 if is_voice else 70.0
	_lowpass.cutoff_hz = lerpf(2150.0, 3900.0 if is_voice else 7300.0, clarity)
	var station_gain := lerpf(0.76, 1.0, clarity) * lerpf(1.0, 0.46, tuning)
	_program.volume_db = linear_to_db(maxf(0.0001, volume * station_gain * (1.0 - story_interference)))
	var interference := maxf(1.0 - clarity, story_interference)
	_static.volume_db = linear_to_db(maxf(0.0001, volume * (pow(interference, 2.1) * 0.17 + 0.005)))
