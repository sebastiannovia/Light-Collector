extends Node

const SOUNDS: Dictionary = {
	&"boss_eye_target": preload("res://sound_effects/boss eye tail places target.mp3"),
	&"boss_eye_disappear": preload("res://sound_effects/boss eye tail target disappears.mp3"),
	&"boss_mouth_attack": preload("res://sound_effects/boss mouth tail attacks.mp3"),
	&"boss_tail_returns": preload("res://sound_effects/boss tail comes back.mp3"),
	&"boss_tail_dies": preload("res://sound_effects/boss tail dies.mp3"),
	&"boss_takes_damage": preload("res://sound_effects/boss takes damage.mp3"),
	&"boss_cave_opens": preload("res://sound_effects/boss_cave_opens.mp3"),
	&"building": preload("res://sound_effects/building_noise.mp3"),
	&"clay_collect": preload("res://sound_effects/clay collecting.mp3"),
	&"charger_attack": preload("res://sound_effects/charger_attack.mp3"),
	&"dash": preload("res://sound_effects/dash.mp3"),
	&"end_comic_music": preload("res://sound_effects/end_comic_background.mp3"),
	&"fishing_reel": preload("res://sound_effects/throw_fishing.mp3"),
	&"fishing_water": preload("res://sound_effects/fishing_touching_water.mp3"),
	&"flashback_1": preload("res://sound_effects/flashback_1.mp3"),
	&"flashback_2": preload("res://sound_effects/flashback_2.mp3"),
	&"flashback_3": preload("res://sound_effects/flashback_3.mp3"),
	&"flashback_4": preload("res://sound_effects/flashback_4.mp3"),
	&"jumper_attack": preload("res://sound_effects/jumper_attack.mp3"),
	&"lights_placing": preload("res://sound_effects/lights_placing.mp3"),
	&"mining": preload("res://sound_effects/mining.mp3"),
	&"monster_damage": preload("res://sound_effects/monster_taking_damage.mp3"),
	&"boss_crystal_tearing": preload("res://sound_effects/oss tearing crystal out (when 2nd panel of boss comic appears).mp3"),
	&"player_damage": preload("res://sound_effects/player_takes_damage.mp3"),
	&"pickup_variant_1": preload("res://sound_effects/pıck up items1.wav"),
	&"pickup_variant_2": preload("res://sound_effects/pıck up items2.mp3"),
	&"spinner_attack": preload("res://sound_effects/spinner_attack.mp3"),
	&"sword_attack": preload("res://sound_effects/sword_attack.wav"),
	&"tablet_insert": preload("res://sound_effects/when a tablet is placed into the wall (overlaps with other sounds).mp3"),
	&"tablet_pickup": preload("res://sound_effects/sound for picking up tablets.mp3"),
	&"plant_use": preload("res://sound_effects/using flower or mushrooms.mp3"),
	&"tree_shake": preload("res://sound_effects/tree shaking.mp3"),
	&"menu_open_close": preload("res://sound_effects/menu open and close.mp3"),
	&"ui_menu": preload("res://sound_effects/ui menu sounds.mp3"),
	&"footstep_grass": preload("res://sound_effects/walking on grass.mp3"),
	&"footstep_mud": preload("res://sound_effects/walking on mud.mp3"),
	&"footstep_path": preload("res://sound_effects/walking on paths or rock.mp3"),
	&"footstep_wood": preload("res://sound_effects/walking on wood.mp3"),
	&"tablet_4": preload("res://sound_effects/tablet_4_placing.mp3"),
	&"tablet_5": preload("res://sound_effects/tablet_5_placing.mp3"),
	&"text_writing": preload("res://sound_effects/text_being_writen.mp3"),
	&"fishing_cast": preload("res://sound_effects/throw_fishing.mp3"),
	&"wood_chopping": preload("res://sound_effects/wood_chopping.wav"),
}

const MUSIC: Dictionary = {
	&"day_theme": preload("res://music/Day theme test Light Collector.mp3"),
	&"night_theme": preload("res://music/Night theme test 1 Light Collector.mp3"),
	&"day_to_night": preload("res://music/Day to night jingle.mp3"),
	&"night_to_day": preload("res://music/Night to day jingle.mp3"),
	&"boss_theme": preload("res://music/Boss battle theme.mp3"),
	&"sad_theme": preload("res://music/Sad theme.mp3"),
}

const MUSIC_FADE_SECONDS := 1.5
const MUSIC_SILENCE_DB := -60.0

var _music_players: Array[AudioStreamPlayer] = []
var _music_index := -1
var _active_music_id: StringName = &""
var _music_tween: Tween
var _last_sfx: Dictionary = {}
var _world_music_id: StringName = &""
var _music_override_id: StringName = &""
var _day_night_cycle: DayNightCycle
var _footstep_player: AudioStreamPlayer
var _footstep_sound_id: StringName = &""
var _footstep_target_pitch := 1.0
var _last_bush_rustle_msec := 0
var _rng := RandomNumberGenerator.new()

const FOOTSTEP_SOUNDS: Dictionary = {
	&"grass": &"footstep_grass",
	&"mud": &"footstep_mud",
	&"path": &"footstep_path",
	&"wood": &"footstep_wood",
}
const FOOTSTEP_VOLUME_DB: Dictionary = {
	&"grass": -6.0,
	&"mud": -10.0,
	&"path": -6.0,
	&"wood": -18.0,
}
const FOOTSTEP_PITCH_MULTIPLIER: Dictionary = {
	&"grass": 1.0,
	&"mud": 1.0,
	&"path": 1.05,
	&"wood": 1.2,
}
const PICKUP_VARIANTS: Array[StringName] = [&"pickup_variant_1", &"pickup_variant_2"]


func _process(delta: float) -> void:
	if get_tree().paused:
		stop_footsteps()
	elif is_instance_valid(_footstep_player) and _footstep_player.playing:
		_footstep_player.pitch_scale = move_toward(_footstep_player.pitch_scale, _footstep_target_pitch, delta * 2.5)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_footstep_player = AudioStreamPlayer.new()
	_footstep_player.name = "Footsteps"
	_footstep_player.bus = "SFX"
	add_child(_footstep_player)
	for index in 2:
		var player := AudioStreamPlayer.new()
		player.name = "MusicPlayer%d" % index
		player.bus = "Master"
		add_child(player)
		_music_players.append(player)
	_world_music_id = &"day_theme"
	call_deferred("_start_default_music")


func _start_default_music() -> void:
	if _music_index < 0 and _music_override_id.is_empty() and not _world_music_id.is_empty():
		play_music(_world_music_id, -6.0, true)


func update_footsteps(surface: StringName, moving: bool, speed_ratio := 1.0) -> void:
	if not moving or get_tree().paused:
		stop_footsteps()
		return
	var sound_id: StringName = FOOTSTEP_SOUNDS.get(surface, &"footstep_grass")
	var stream := SOUNDS.get(sound_id) as AudioStream
	if not stream:
		stop_footsteps()
		return
	var normalized_speed := clampf(speed_ratio, 0.55, 1.25)
	_footstep_target_pitch = lerpf(0.78, 1.06, inverse_lerp(0.55, 1.25, normalized_speed)) * float(FOOTSTEP_PITCH_MULTIPLIER.get(surface, 1.0))
	if _footstep_sound_id == sound_id and _footstep_player.playing:
		return
	_footstep_player.stop()
	_footstep_player.stream = stream
	_footstep_player.volume_db = float(FOOTSTEP_VOLUME_DB.get(surface, -12.0))
	_footstep_player.pitch_scale = _footstep_target_pitch
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_footstep_player.play()
	_footstep_sound_id = sound_id


func stop_footsteps() -> void:
	if is_instance_valid(_footstep_player) and _footstep_player.playing:
		_footstep_player.stop()
	_footstep_sound_id = &""


func play_item_pickup(_item_id: StringName) -> void:
	play_sfx(PICKUP_VARIANTS[_rng.randi_range(0, PICKUP_VARIANTS.size() - 1)], -4.0)


func play_sfx(sound_id: StringName, volume_db := 0.0, pitch_scale := 1.0) -> void:
	if not SOUNDS.has(sound_id):
		push_warning("Unknown sound effect: %s" % sound_id)
		return
	var now := Time.get_ticks_msec()
	if _last_sfx.has(sound_id) and now - int(_last_sfx[sound_id]) < 90:
		return
	_last_sfx[sound_id] = now
	var player := AudioStreamPlayer.new()
	player.name = "SFX_%s" % String(sound_id)
	var sfx_stream := SOUNDS[sound_id] as AudioStream
	if sfx_stream is AudioStreamMP3:
		var one_shot_stream := (sfx_stream as AudioStreamMP3).duplicate() as AudioStreamMP3
		one_shot_stream.loop = false
		player.stream = one_shot_stream
	else:
		player.stream = sfx_stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.bus = "SFX"
	player.add_to_group("sfx_%s" % String(sound_id))
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


func play_bush_rustle() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_bush_rustle_msec < 260:
		return
	_last_bush_rustle_msec = now
	play_sfx(&"tree_shake", -12.0, _rng.randf_range(0.94, 1.06))


func stop_sfx(sound_id: StringName) -> void:
	for player in get_tree().get_nodes_in_group("sfx_%s" % String(sound_id)):
		if player is AudioStreamPlayer:
			(player as AudioStreamPlayer).stop()
			player.queue_free()


func play_music(sound_id: StringName, volume_db := -12.0, loop := true, fade_seconds := MUSIC_FADE_SECONDS) -> void:
	var stream: AudioStream = MUSIC.get(sound_id, SOUNDS.get(sound_id))
	if not stream:
		push_warning("Unknown music track: %s" % sound_id)
		return
	if _music_index >= 0 and _active_music_id == sound_id and _music_players[_music_index].playing:
		return
	if _music_tween and _music_tween.is_running():
		_music_tween.kill()

	var next_index := 0 if _music_index < 0 else 1 - _music_index
	var next_player := _music_players[next_index]
	next_player.stop()
	next_player.stream = stream
	if next_player.stream is AudioStreamMP3:
		(next_player.stream as AudioStreamMP3).loop = loop
	next_player.volume_db = MUSIC_SILENCE_DB
	next_player.play()

	_music_tween = create_tween()
	_music_tween.set_parallel(true)
	_music_tween.tween_property(next_player, "volume_db", volume_db, maxf(0.0, fade_seconds))
	for index in _music_players.size():
		if index == next_index:
			continue
		var old_player := _music_players[index]
		if old_player.playing:
			_music_tween.tween_property(old_player, "volume_db", MUSIC_SILENCE_DB, maxf(0.0, fade_seconds))
			_music_tween.tween_callback(_stop_player.bind(old_player)).set_delay(maxf(0.0, fade_seconds))
	_music_index = next_index
	_active_music_id = sound_id


func play_music_cue(sound_id: StringName, volume_db := -12.0, fade_seconds := 0.35) -> void:
	var stream: AudioStream = MUSIC.get(sound_id, SOUNDS.get(sound_id))
	if not stream:
		push_warning("Unknown music cue: %s" % sound_id)
		return
	var player := AudioStreamPlayer.new()
	player.name = "MusicCue_%s" % String(sound_id)
	player.stream = stream
	player.volume_db = MUSIC_SILENCE_DB
	player.bus = "Master"
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()
	var fade := create_tween()
	fade.tween_property(player, "volume_db", volume_db, maxf(0.0, fade_seconds))


func start_world_music() -> void:
	if is_instance_valid(_day_night_cycle):
		_world_music_id = &"night_theme" if _day_night_cycle.is_night else &"day_theme"
	elif _world_music_id.is_empty():
		_world_music_id = &"day_theme"
	_music_override_id = &""
	play_music(_world_music_id, -6.0, true)


func play_boss_music() -> void:
	_music_override_id = &"boss_theme"
	play_music(_music_override_id, -5.0, true)


func play_sad_theme() -> void:
	_music_override_id = &"sad_theme"
	play_music(_music_override_id, -5.0, false)
	if _music_index >= 0:
		var player := _music_players[_music_index]
		if not player.finished.is_connected(_on_active_music_finished):
			player.finished.connect(_on_active_music_finished)


func leave_boss_music() -> void:
	if _music_override_id == &"sad_theme":
		return
	_music_override_id = &""
	resume_music_context()


func bind_day_night(cycle: DayNightCycle) -> void:
	if not is_instance_valid(cycle):
		return
	if is_instance_valid(_day_night_cycle) and _day_night_cycle.night_changed.is_connected(_on_night_changed):
		_day_night_cycle.night_changed.disconnect(_on_night_changed)
	_day_night_cycle = cycle
	_day_night_cycle.night_changed.connect(_on_night_changed)
	_world_music_id = &"night_theme" if cycle.is_night else &"day_theme"
	if _music_override_id.is_empty():
		play_music(_world_music_id, -6.0, true)


func resume_music_context() -> void:
	var sound_id := _music_override_id if not _music_override_id.is_empty() else _world_music_id
	if not sound_id.is_empty():
		play_music(sound_id, -6.0 if sound_id in [&"day_theme", &"night_theme"] else -5.0, sound_id != &"sad_theme")


func _on_night_changed(is_night: bool) -> void:
	_world_music_id = &"night_theme" if is_night else &"day_theme"
	if _music_override_id.is_empty():
		play_music_cue(&"day_to_night" if is_night else &"night_to_day", -10.0, 0.45)
		play_music(_world_music_id, -6.0, true)


func _on_active_music_finished() -> void:
	if _active_music_id != &"sad_theme":
		return
	_music_override_id = &""
	_music_index = -1
	_active_music_id = &""
	resume_music_context()


func stop_music(fade_seconds := MUSIC_FADE_SECONDS) -> void:
	if _music_tween and _music_tween.is_running():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.set_parallel(true)
	for player in _music_players:
		if player.playing:
			_music_tween.tween_property(player, "volume_db", MUSIC_SILENCE_DB, maxf(0.0, fade_seconds))
			_music_tween.tween_callback(_stop_player.bind(player)).set_delay(maxf(0.0, fade_seconds))
	_music_index = -1
	_active_music_id = &""


func _stop_player(player: AudioStreamPlayer) -> void:
	if is_instance_valid(player):
		player.stop()
