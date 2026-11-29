extends Node3D

const Drive := preload("res://game/drive.gd")
const Route := preload("res://game/route3d.gd")
const Cab := preload("res://game/cab3d.gd")
const Creature := preload("res://game/creature3d.gd")
const HUD := preload("res://game/3d/hud.gd")
const FILM := preload("res://game/3d/film.gdshader")
const SKY_SHADER := preload("res://game/3d/sky.gdshader")
const CLOUDS := preload("res://assets/3d/sky_clouds.jpg")
const RAIN_SHADER := preload("res://game/3d/rain.gdshader")
const ENGINE := preload("res://assets/engine.wav")
const IMPACT := preload("res://assets/impact.wav")
const SHRIEK := preload("res://assets/shriek.wav")
const WIPER := preload("res://assets/wiper.wav")
const RADIO_CLICK := preload("res://assets/radio.wav")
const RAIN_AUDIO := preload("res://assets/3d/rain_cab.wav")
const Radio := preload("res://game/3d/radio.gd")
const Mirrors := preload("res://game/3d/cab_mirrors.gd")
const MISSING_TRUCK := preload("res://assets/3d/story/missing-truck.ogg")
const DO_NOT_LOOK := preload("res://assets/3d/story/do-not-look.ogg")
const KEEP_DRIVING := preload("res://assets/3d/story/keep-driving.ogg")
const SHOULDER_RUSTLE := preload("res://assets/3d/story/shoulder-rustle.ogg")
const MIRROR_KNOCKS := preload("res://assets/3d/story/mirror-knocks.ogg")
const Story := preload("res://game/3d/last_transmission.gd")
const Figure := preload("res://game/3d/roadside_figure.gd")
const VHS_MODES := ["OFF", "SUBTLE", "STRONG"]
const SETTINGS_PATH := "user://settings.cfg"
const EYE := Vector3(-0.51, 2.02, 0.55)
const NEUTRAL_PITCH := -0.06
const LANE_ORIGIN := Route.RoadProfile.LANE_ORIGIN
const LANE_METRES := Route.RoadProfile.LANE_METRES
const WIPE_SECONDS := 0.8
const CLICK_KEYS := {
	KEY_I: "ignition", KEY_R: "radio", KEY_F: "lights", KEY_E: "wipe", KEY_L: "dome",
	KEY_BRACKETLEFT: "radio_tune_prev", KEY_BRACKETRIGHT: "radio_tune_next",
	KEY_COMMA: "radio_track_prev", KEY_PERIOD: "radio_track_next",
	KEY_MINUS: "radio_volume_down", KEY_EQUAL: "radio_volume_up"
}
const HOLD_KEYS := {
	"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"gas": [KEY_W, KEY_UP], "brake": [KEY_SPACE, KEY_S, KEY_DOWN]
}

var drive := Drive.new()
var route := Route.new()
var cab := Cab.new()
var creature := Creature.new()
var truck := Node3D.new()
var camera := Camera3D.new()
var hud := HUD.new()
var headlights: Array[SpotLight3D] = []
var world_lighting := Environment.new()
var sky_material := ShaderMaterial.new()
var sky_light := DirectionalLight3D.new()
var last_night_amount := -1.0
var rain_shader := ShaderMaterial.new()
var engine: AudioStreamPlayer
var rainfall: AudioStreamPlayer
var radio := Radio.new()
var mirrors := Mirrors.new()
var vhs_mode := 1
var vhs_tracking := 0.0
var vhs_label_time := 0.0
var station_display := ""
var station_lock_time := 0.0
var film := ColorRect.new()
var film_material := ShaderMaterial.new()
var dome_on := false
var coolant := 0.0
var chapter: RefCounted
var roadside := Figure.new()
var reflection := Figure.new()
var chapter_audio: AudioStreamPlayer
var chapter_voice: AudioStreamPlayer
var chapter_cue: AudioStreamPlayer
var lamp_drop := 0.0
var broadcast := ""
var broadcast_left := 0.0
var interference_target := 0.0
var chapter_started := false
var effects: AudioStreamPlayer
var shriek: AudioStreamPlayer3D
var switches: Dictionary = {}

var screen := "title"
var ignition := false
var lamps := true
var wiper := 0.0
var controls_hint := 0.0
var suspended := false
var look_target := Vector2.ZERO
var look_live := Vector2.ZERO
var held_actions: Dictionary = {}
var overlay_touches: Dictionary = {}
var look_touches: Dictionary = {}
var clock := 0.0
var bump := 0.0
var result := ""
var title_drawn := false
var drive_drawn := false
var departure_logged := false
var last_creature_point := Vector3.ZERO

func _ready() -> void:
	Input.emulate_mouse_from_touch = false
	get_tree().quit_on_go_back = false
	add_environment()
	add_child(route)
	route.stream_at(0.0)
	add_child(truck)
	truck.add_child(cab)
	switches = cab.interaction_points()
	truck.add_child(camera)
	camera.position = EYE
	camera.rotation.x = NEUTRAL_PITCH
	camera.fov = 61.0
	camera.near = 0.045
	camera.far = 195.0
	camera.current = true
	camera.cull_mask &= ~(1 << 2)
	truck.add_child(mirrors)
	mirrors.install(cab, camera)
	add_lights()
	add_rain()
	add_child(creature)
	creature.hide()
	shriek = AudioStreamPlayer3D.new()
	shriek.stream = SHRIEK
	shriek.max_distance = 36.0
	shriek.volume_db = -3.0
	creature.add_child(shriek)
	engine = audio(loop(ENGINE), -24.0)
	rainfall = audio(loop(RAIN_AUDIO), -17.0)
	add_child(radio)
	chapter_audio = audio(loop_story_static(), -22.0)
	chapter_voice = audio(null, -7.0)
	chapter_cue = audio(null, -12.0)
	add_child(roadside)
	roadside.hide()
	reflection.name = "MirrorFigure"
	truck.add_child(reflection)
	reflection.position = Vector3(-1.35, -0.25, 5.6)
	reflection.hide()
	effects = audio(null, -7.0)
	add_overlay()
	update_pose()
	update_cab()
	print("Night Haul: main scene ready (", RenderingServer.get_current_rendering_method(), ")")

func _exit_tree() -> void:
	mirrors.release_views()

func add_environment() -> void:
	var atmosphere := Sky.new()
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter("cloud_density", CLOUDS)
	atmosphere.sky_material = sky_material
	atmosphere.radiance_size = Sky.RADIANCE_SIZE_32
	world_lighting.background_mode = Environment.BG_SKY
	world_lighting.sky = atmosphere
	world_lighting.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world_lighting.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	world_lighting.fog_enabled = true
	world_lighting.fog_mode = Environment.FOG_MODE_DEPTH
	world_lighting.fog_depth_curve = 1.63
	world_lighting.fog_sky_affect = 0.14
	var world := WorldEnvironment.new()
	world.environment = world_lighting
	add_child(world)
	sky_light.light_cull_mask = 1
	sky_light.rotation_degrees = Vector3(-24.0, -34.0, 0)
	add_child(sky_light)

func update_time_of_day(distance: float) -> void:
	var night_amount := smoothstep(0.03, 0.76, distance / Drive.CHECKPOINT_METRES)
	if is_equal_approx(night_amount, last_night_amount):
		return
	last_night_amount = night_amount
	cab.set_night_level(night_amount)
	sky_material.set_shader_parameter("night_amount", night_amount)
	route.mist.set_night_amount(night_amount)
	var water_horizon := Color("#637081").lerp(Color("#26364d"), night_amount)
	var water_zenith := Color("#3b435c").lerp(Color("#101827"), night_amount)
	route.set_wet_sky(water_horizon, water_zenith)
	world_lighting.ambient_light_color = Color("#89929f").lerp(Color("#566a85"), night_amount)
	world_lighting.ambient_light_energy = lerpf(0.46, 0.20, night_amount)
	world_lighting.fog_light_color = Color("#343e4b").lerp(Color("#132031"), night_amount)
	world_lighting.fog_density = lerpf(0.92, 1.0, night_amount)
	world_lighting.fog_depth_begin = lerpf(26.0, 18.0, night_amount)
	world_lighting.fog_depth_end = lerpf(160.0, 110.0, night_amount)
	sky_light.light_color = Color("#c3b7bb").lerp(Color("#7893b4"), night_amount)
	sky_light.light_energy = lerpf(0.24, 0.09, night_amount)

func add_lights() -> void:
	for side in [-1.0, 1.0]:
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(0.87 * side, 0.83, -2.13)
		lamp.rotation_degrees = Vector3(-6.3, side * 2.2, 0.0)
		lamp.light_color = Color("#ffdeb0")
		lamp.light_energy = 6.2 if side > 0 else 5.3
		lamp.light_specular = 0.84
		lamp.light_cull_mask = 1
		lamp.spot_range = 86.0
		lamp.spot_attenuation = 0.37
		lamp.spot_angle = 23.0
		lamp.spot_angle_attenuation = 0.65
		lamp.shadow_enabled = false
		truck.add_child(lamp)
		headlights.append(lamp)

func add_rain() -> void:
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.use_custom_data = true
	var streak := QuadMesh.new()
	streak.size = Vector2(0.010, 0.28)
	drops.mesh = streak
	drops.instance_count = 320
	drops.custom_aabb = AABB(Vector3(-14.0, 0.0, -30.0), Vector3(28.0, 7.0, 31.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 6623
	for i in range(drops.instance_count):
		drops.set_instance_transform(i, Transform3D.IDENTITY)
		drops.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = drops
	batch.layers = Cab.INTERIOR_LAYER
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_shader.shader = RAIN_SHADER
	batch.material_override = rain_shader
	truck.add_child(batch)

func add_overlay() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(film)
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	film_material.shader = FILM
	film.material = film_material
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) == OK:
		vhs_mode = clampi(int(settings.get_value("video", "vhs", 1)), 0, 2)
	update_vhs()
	hud.game = self
	layer.add_child(hud)

func cycle_vhs() -> void:
	vhs_mode = (vhs_mode + 1) % VHS_MODES.size()
	vhs_label_time = 2.0
	update_vhs()
	var settings := ConfigFile.new()
	settings.load(SETTINGS_PATH)
	settings.set_value("video", "vhs", vhs_mode)
	settings.save(SETTINGS_PATH)
	print("Night Haul: VHS ", VHS_MODES[vhs_mode])

func update_vhs() -> void:
	film.visible = vhs_mode != 0
	film_material.set_shader_parameter("strength", [0.0, 0.42, 0.92][vhs_mode])

func audio(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player

func loop_story_static() -> AudioStreamOggVorbis:
	var stream := Radio.INTERFERENCE.duplicate() as AudioStreamOggVorbis
	stream.loop = true
	return stream

func loop(source: AudioStreamWAV) -> AudioStreamWAV:
	var stream := source.duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream

func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			begin_touch(event.index, event.position)
		else:
			end_touch(event.index, event.position, not event.canceled)
	elif event is InputEventScreenDrag:
		move_touch(event.index, event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			begin_touch(-1, event.position)
		else:
			end_touch(-1, event.position, true)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		move_touch(-1, event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER] and (screen != "drive" or suspended):
			start_run()
		elif event.keycode == KEY_F2 and screen != "drive":
			start_run(false)
		elif event.keycode == KEY_ESCAPE and screen == "drive":
			set_suspended(not suspended)
		elif event.keycode == KEY_C:
			look_target = Vector2.ZERO
		elif event.keycode == KEY_V:
			cycle_vhs()
		elif CLICK_KEYS.has(event.keycode):
			toggle_cab(CLICK_KEYS[event.keycode])

func begin_touch(id: int, point: Vector2) -> void:
	var control := hud.control_at(point)
	if control != "":
		overlay_touches[id] = control
		return
	if screen != "drive" or suspended:
		if not suspended and hud.free_drive_rect().has_point(point):
			start_run(false)
			return
		if Rect2(HUD.START.position + hud.origin(), HUD.START.size).has_point(point):
			start_run()
		return
	var action := hud.action_at(point)
	if action != "" and hud.dash_at(point, 15.0) == "":
		held_actions[id] = action
	else:
		look_touches[id] = 0.0

func move_touch(id: int, delta: Vector2) -> void:
	if look_touches.has(id):
		look_touches[id] += delta.length()
		drag_look(delta)

func end_touch(id: int, point: Vector2, activate: bool) -> void:
	var initial: String = overlay_touches.get(id, "")
	overlay_touches.erase(id)
	if initial != "" and activate and hud.control_at(point) == initial:
		if initial == "center":
			look_target = Vector2.ZERO
		else:
			toggle_cab(initial)
	if activate and look_touches.has(id) and look_touches[id] < 16.0:
		if look_target.length() > 0.36 and hud.recenter_rect().has_point(point):
			look_target = Vector2.ZERO
		else:
			toggle_cab(hud.dash_at(point))
	look_touches.erase(id)
	held_actions.erase(id)

func drag_look(delta: Vector2) -> void:
	look_target.x = clampf(look_target.x - delta.x * 0.0052, -1.17, 1.12)
	look_target.y = clampf(look_target.y - delta.y * 0.0050, -0.72, 0.26)

func project_control(action: String) -> Vector2:
	if not switches.has(action):
		return Vector2(INF, INF)
	var point := cab.to_global(switches[action]) as Vector3
	if camera.is_position_behind(point):
		return Vector2(INF, INF)
	return camera.unproject_position(point)

func held(action: String) -> bool:
	if held_actions.values().has(action):
		return true
	for key in HOLD_KEYS[action]:
		if Input.is_physical_key_pressed(key):
			return true
	return false

func start_run(with_story: bool = true) -> void:
	if suspended:
		set_suspended(false)
		return
	drive.reset()
	chapter = Story.new() if with_story else null
	chapter_started = false
	broadcast = ""
	broadcast_left = 0.0
	interference_target = 0.0
	radio.story_interference = 0.0
	roadside.hide()
	reflection.hide()
	lamp_drop = 0.0
	drive.speed = 0.0
	result = ""
	bump = 0.0
	ignition = false
	if radio.powered:
		radio.toggle_power()
	if chapter != null:
		radio.station_index = 0
	hud.radio_open = false
	dome_on = false
	cab.set_dome_light(false)
	coolant = 0.0
	vhs_tracking = 0.0
	lamps = true
	wiper = 0
	look_target = Vector2.ZERO
	look_live = Vector2.ZERO
	departure_logged = false
	controls_hint = 9.0
	drive_drawn = false
	screen = "drive"
	rainfall.play()
	update_pose()

func toggle_cab(action: String) -> void:
	if action == "vhs":
		cycle_vhs()
		return
	if screen != "drive" or suspended or action == "":
		return
	match action:
		"ignition":
			ignition = not ignition
			if ignition:
				engine.play()
				if chapter != null and not chapter_started:
					chapter_started = true
					if not radio.powered:
						radio.toggle_power()
						print("Night Haul: radio playing")
				print("Night Haul: ignition on")
			else:
				engine.stop()
			play_effect(RADIO_CLICK)
		"lights":
			lamps = not lamps
			play_effect(RADIO_CLICK)
		"radio", "radio_power":
			radio.toggle_power()
			if action == "radio":
				hud.radio_open = true
			if radio.powered:
				print("Night Haul: radio playing")
			play_effect(RADIO_CLICK)
		"radio_menu":
			hud.radio_open = not hud.radio_open
		"radio_tune_next":
			radio.step_station(1)
			if radio.powered:
				print("Night Haul: radio tuned ", radio.frequency_text)
		"radio_tune_prev":
			radio.step_station(-1)
		"radio_track_next":
			radio.step_track(1)
		"radio_track_prev":
			radio.step_track(-1)
		"radio_volume_up":
			radio.adjust_volume(0.1)
		"radio_volume_down":
			radio.adjust_volume(-0.1)
		"dome":
			dome_on = not dome_on
			cab.set_dome_light(dome_on)
		"wipe":
			wiper = WIPE_SECONDS
			play_effect(WIPER)

func set_suspended(pause: bool) -> void:
	suspended = pause
	radio.set_suspended(pause)
	held_actions.clear()
	overlay_touches.clear()
	look_touches.clear()
	for player in [engine, rainfall, effects, shriek, chapter_audio, chapter_voice, chapter_cue]:
		if is_instance_valid(player):
			player.stream_paused = pause

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if screen == "drive":
			set_suspended(not suspended)
		else:
			get_tree().quit()
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and screen == "drive":
		set_suspended(true)

func shutdown_audio() -> void:
	if radio.powered:
		radio.toggle_power()
	for player in [engine, rainfall, effects, shriek, chapter_audio, chapter_voice, chapter_cue]:
		if is_instance_valid(player):
			player.stop()

func play_effect(stream: AudioStream) -> void:
	effects.stream = stream
	effects.play()

func _physics_process(dt: float) -> void:
	if screen != "drive" or suspended:
		return
	var steering := float(held("right")) - float(held("left"))
	wiper = maxf(0.0, wiper - dt)
	coolant = move_toward(coolant, 0.68 + drive.speed * 0.001 if ignition else 0.0, dt * 0.029)
	radio.update_reception(drive.distance / 1000.0, 0.64)
	rainfall.volume_db = move_toward(rainfall.volume_db, -22.0 if radio.powered else -17.0, dt * 11.0)
	lamp_drop = move_toward(lamp_drop, 0.0, dt * 1.7)
	if chapter_started:
		update_chapter(dt)
		if drive.finished and not chapter.complete():
			drive.speed = 0.0
	bump = move_toward(bump, 0.0, dt * 1.9)
	controls_hint = maxf(controls_hint - dt, 0.0)
	if not drive.finished and (chapter == null or not chapter.complete()) and not ignition and drive.speed <= 0.01 and not drive.active and drive.grip <= 0 and drive.jump <= 0:
		update_cab(dt)
		return
	drive.step(dt, steering, held("brake") or not ignition, held("gas") and ignition, wiper > 0.0, chapter == null, 54.0 if chapter != null else Drive.CRUISE_SPEED)
	if drive.distance > 2.0 and not departure_logged:
		departure_logged = true
		print("Night Haul: truck underway")
	if ignition:
		engine.pitch_scale = lerpf(0.60, 1.37, drive.speed / 110.0)
		engine.volume_db = lerpf(-30.0, -17.0, drive.speed / 110.0) - (3.0 if radio.powered else 0.0)
	if drive.result != result:
		result = drive.result
		if result in ["latch", "claw"]:
			vhs_tracking = 0.65
		match result:
			"latch":
				shriek.play()
				bump = 0.24
			"ram", "claw":
				play_effect(IMPACT)
				bump = 0.65
	update_pose()
	update_cab(dt)
	var run_complete := drive.finished if chapter == null else bool(chapter.complete())
	if run_complete or drive.failed:
		screen = "end"
		shutdown_audio()
		held_actions.clear()
		overlay_touches.clear()
		look_touches.clear()

func update_chapter(dt: float) -> void:
	broadcast_left = maxf(0.0, broadcast_left - dt)
	radio.story_interference = move_toward(radio.story_interference, interference_target, dt * 0.35)
	match chapter.update(dt, drive.distance, drive.speed / 3.6):
		"static":
			interference_target = 0.38
			chapter_audio.volume_db = -29.0
			chapter_audio.play()
		"dispatch":
			interference_target = 1.0
			chapter_audio.volume_db = -22.0
			transmit("Диспетчер: на трассе 06 пропал грузовик. Номер %s. Это твой номер." % Story.TRUCK_ID,
				12.0, MISSING_TRUCK)
		"figure":
			var at: float = chapter.figure_distance
			roadside.position = route.terrain(at, clampf(LANE_ORIGIN + drive.lane * LANE_METRES + 4.6, 5.5, 11.2))
			roadside.rotation.y = route.heading(at) - PI * 0.38
			roadside.scale = Vector3.ONE * 1.19
			roadside.show()
			play_chapter_cue(SHOULDER_RUSTLE)
			interference_target = 0.54
			chapter_audio.volume_db = -31.0
		"vanish":
			roadside.hide()
			lamp_drop = 0.46
		"warning":
			interference_target = 1.0
			chapter_audio.volume_db = -23.0
			transmit("Неизвестный голос: не смотри в зеркало.", 7.0, DO_NOT_LOOK)
		"reflection":
			reflection.position = mirrors.figure_position()
			reflection.show()
			play_chapter_cue(MIRROR_KNOCKS)
			vhs_tracking = 0.8
			chapter_audio.volume_db = -23.0
		"silence":
			reflection.hide()
			chapter_audio.stop()
		"restore":
			interference_target = 0.0
			transmit("Диспетчер: NH-19, если слышишь меня, продолжай ехать.", 6.0, KEEP_DRIVING)

func play_chapter_cue(stream: AudioStream) -> void:
	chapter_cue.stream = stream
	chapter_cue.play()

func transmit(line: String, seconds: float, voice: AudioStream) -> void:
	chapter_voice.stream = voice
	chapter_voice.play()
	broadcast = line
	broadcast_left = seconds
	print("Night Haul transmission: ", line)

func _process(dt: float) -> void:
	if not is_node_ready():
		return
	if not suspended:
		clock += dt
	vhs_label_time = maxf(0.0, vhs_label_time - dt)
	look_live = look_live.lerp(look_target, 1.0 - exp(-dt * 16.0))
	var rumble := (drive.speed / 110.0) * 0.007 if ignition else 0.0
	camera.position = EYE + Vector3(sin(clock * 19.0) * rumble, sin(clock * 26.0) * (rumble + bump * 0.034), 0.0)
	camera.rotation = Vector3(NEUTRAL_PITCH + look_live.y, look_live.x, sin(clock * 31.0) * bump * 0.018)
	mirrors.update_views(screen == "drive" and not suspended, dt)
	if vhs_mode != 0:
		vhs_tracking = move_toward(vhs_tracking, 0.0, dt * 0.77)
		film_material.set_shader_parameter("tracking", vhs_tracking)
	update_creature()
	hud.queue_redraw()
	if screen == "title" and not title_drawn:
		title_drawn = true
		print("Night Haul: title drawn at ", get_viewport().get_visible_rect().size)
	elif screen == "drive" and not drive_drawn:
		drive_drawn = true
		print("Night Haul: drive drawn")

func update_pose() -> void:
	truck.position = route.point(drive.distance, LANE_ORIGIN + drive.lane * LANE_METRES)
	update_time_of_day(Drive.CHECKPOINT_METRES if chapter != null else drive.distance)
	truck.rotation.y = float(route.heading(drive.distance)) + drive.yaw_offset
	route.stream_at(drive.distance)
	rain_shader.set_shader_parameter("travel_rate", drive.speed / 3.6)
	rain_shader.set_shader_parameter("road_distance", drive.distance)

func update_cab(delta: float = 0.0) -> void:
	for index in range(headlights.size()):
		var lamp := headlights[index]
		lamp.visible = lamps
		lamp.light_energy = (5.3 if index == 0 else 6.2) * (1.0 - lamp_drop)
	rain_shader.set_shader_parameter("lamp_amount", float(lamps))
	var wipe_phase := 1.0 - wiper / WIPE_SECONDS if wiper > 0.0 else 0.0
	cab.update_cab(drive.speed, drive.steering, wipe_phase, ignition, int(radio.powered), lamps,
		drive.integrity, 0.67 - drive.distance * 0.000004, coolant, delta)
	var station_label := "%s  %s" % [radio.frequency_text, radio.station_name] if radio.powered else ""
	if station_display != station_label:
		station_display = station_label
		station_lock_time = 0.28 if radio.powered else 0.0
	station_lock_time = maxf(0.0, station_lock_time - delta)
	var display_text := radio.frequency_text + "  ..." if station_lock_time > 0.0 and delta > 0.0 else station_display
	cab.set_radio_display(display_text)

func update_creature() -> void:
	creature.hide()
	var state := ""
	var phase := 0.0
	var on_glass := truck.to_global(Vector3(-0.07, 0.84, -2.96))
	if drive.active:
		creature.position = route.point(drive.distance + drive.creature_z, LANE_ORIGIN + drive.creature_x * LANE_METRES)
		last_creature_point = creature.position
		state = "stalk"
	elif drive.jump > 0.0:
		phase = 1.0 - drive.jump / 0.56
		creature.position = last_creature_point.lerp(on_glass, phase)
		creature.position.y += sin(phase * PI) * 0.95
		state = "leap"
	elif drive.grip > 0.0:
		creature.position = on_glass
		phase = 1.0 - drive.grip / 1.65
		state = "grip"
	elif drive.result in ["flee", "shed", "ram", "dodge", "claw"] and drive.result_time > 2.2:
		phase = 3.2 - drive.result_time
		var side := -1.0 if drive.creature_x < 0.0 else 1.0
		var basis := Basis(Vector3.UP, truck.rotation.y)
		state = "flee" if drive.result in ["flee", "dodge"] else "shed"
		if drive.result == "ram":
			state = "hit"
		var start := on_glass if drive.result in ["shed", "claw"] else last_creature_point
		creature.position = start + basis * Vector3(side * phase * 4.5, -phase * 0.92, 0.0)
	if state == "":
		return
	creature.show()
	var aim: Vector3 = camera.global_position - creature.position
	aim.y = 0.0
	if state == "flee":
		aim = Basis(Vector3.UP, truck.rotation.y) * Vector3(1.0 if drive.creature_x >= 0.0 else -1.0, 0.0, -0.7)
	if aim.length_squared() > 0.001:
		creature.look_at(creature.position + aim.normalized(), Vector3.UP)
	creature.set_variant(1 if drive.encounters in [2, 5] else 0)
	creature.animate(state, clock, phase)
