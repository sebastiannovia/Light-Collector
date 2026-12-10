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
	&"charger_attack": preload("res://sound_effects/charger_attack.mp3"),
	&"dash": preload("res://sound_effects/dash.mp3"),
	&"end_comic_music": preload("res://sound_effects/end_comic_background.mp3"),
	&"fishing_reel": preload("res://sound_effects/fishing_reel_in.mp3"),
	&"fishing_water": preload("res://sound_effects/fishing_touching_water.mp3"),
	&"flashback_1": preload("res://sound_effects/flashback_1.mp3"),
	&"flashback_2": preload("res://sound_effects/flashback_2.mp3"),
	&"flashback_3": preload("res://sound_effects/flashback_3.mp3"),
	&"flashback_4": preload("res://sound_effects/flashback_4.mp3"),
	&"item_pickup": preload("res://sound_effects/item_pickup.mp3"),
	&"jumper_attack": preload("res://sound_effects/jumper_attack.mp3"),
	&"lights_placing": preload("res://sound_effects/lights_placing.mp3"),
	&"mining": preload("res://sound_effects/mining.mp3"),
	&"monster_damage": preload("res://sound_effects/monster_taking_damage.mp3"),
	&"boss_crystal_tearing": preload("res://sound_effects/oss tearing crystal out (when 2nd panel of boss comic appears).mp3"),
	&"player_damage": preload("res://sound_effects/player_takes_damage.mp3"),
	&"spinner_attack": preload("res://sound_effects/spinner_attack.mp3"),
	&"sword_attack": preload("res://sound_effects/sword_attack.wav"),
	&"tablet_4": preload("res://sound_effects/tablet_4_placing.mp3"),
	&"tablet_5": preload("res://sound_effects/tablet_5_placing.mp3"),
	&"text_writing": preload("res://sound_effects/text_being_writen.mp3"),
	&"fishing_cast": preload("res://sound_effects/throw_fishing.mp3"),
	&"wood_chopping": preload("res://sound_effects/wood_chopping.wav"),
}

var _music_player: AudioStreamPlayer
var _last_sfx: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = "Master"
	add_child(_music_player)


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
	player.stream = SOUNDS[sound_id]
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.bus = "Master"
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


func play_music(sound_id: StringName, volume_db := -12.0, loop := true) -> void:
	if not SOUNDS.has(sound_id):
		push_warning("Unknown music track: %s" % sound_id)
		return
	if _music_player.playing and _music_player.stream == SOUNDS[sound_id]:
		return
	_music_player.stop()
	_music_player.stream = SOUNDS[sound_id]
	if _music_player.stream is AudioStreamMP3:
		(_music_player.stream as AudioStreamMP3).loop = loop
	_music_player.volume_db = volume_db
	_music_player.play()


func stop_music() -> void:
	if is_instance_valid(_music_player):
		_music_player.stop()
		_music_player.stream = null
