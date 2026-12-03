extends Node

const SAMPLE_RATE := 16000
const NOTES := [60, 64, 67, 69, 67, 64, 62, 67, 65, 69, 72, 69, 67, 64, 62, 64]
const EFFECTS := {"hook": [392.0, 524.0], "release": [510.0, 710.0], "land": [150.0, 100.0],
	"token": [659.0, 988.0], "rescue": [380.0, 180.0], "win": [523.0, 1046.0], "click": [360.0, 410.0]}

var sound_on := true
var music_on := true
var play_music := false
var _effect_player: AudioStreamPlayer
var _music_player: AudioStreamPlayer
var _effects := {}
var _songs := {}

func _ready() -> void:
	_effect_player = AudioStreamPlayer.new()
	_effect_player.max_polyphony = 3
	_effect_player.volume_db = -7.0
	add_child(_effect_player)
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -12.0
	add_child(_music_player)

func sync_settings(settings: Dictionary) -> void:
	sound_on = settings.sound
	music_on = settings.music
	if not sound_on:
		_effect_player.stop()
	_set_music()

func music(in_course: bool) -> void:
	play_music = in_course
	_set_music()

func effect(key: String) -> void:
	if not sound_on or not EFFECTS.has(key):
		return
	if not _effects.has(key):
		var notes: Array = EFFECTS[key]
		var frames := int(SAMPLE_RATE * (0.34 if key == "win" else 0.15))
		var data := PackedByteArray()
		data.resize(frames * 2)
		var angle := 0.0
		for frame in range(frames):
			var u := float(frame) / frames
			angle += TAU * lerpf(notes[0], notes[1], u) / SAMPLE_RATE
			var envelope := smoothstep(0.0, 0.05, u) * pow(1.0 - u, 2.0)
			data.encode_s16(frame * 2, int((sin(angle) + 0.2 * sin(2.0 * angle)) * envelope * 7000.0))
		_effects[key] = _wave(data)
	_effect_player.stream = _effects[key]
	_effect_player.play()

func _set_music() -> void:
	if not music_on:
		_music_player.stop()
		return
	if not _songs.has(play_music):
		_songs[play_music] = _song(play_music)
	if _music_player.stream != _songs[play_music] or not _music_player.playing:
		_music_player.stream = _songs[play_music]
		_music_player.play()

func _song(in_course: bool) -> AudioStreamWAV:
	var phrase := NOTES if in_course else [60, 67, 64, 67, 62, 65, 69, 65, 60, 67, 72, 67, 59, 62, 67, 62]
	var beat_frames := int(SAMPLE_RATE * (0.55 if in_course else 0.64))
	var total := phrase.size() * beat_frames
	var data := PackedByteArray()
	data.resize(total * 2)
	for note in range(phrase.size()):
		var pitch := 440.0 * pow(2.0, (float(phrase[note]) - 69.0) / 12.0)
		for frame in range(beat_frames):
			var u := float(frame) / beat_frames
			var angle := TAU * float(frame) * pitch / SAMPLE_RATE
			var envelope := smoothstep(0.0, 0.04, u) * pow(1.0 - u, 2.8)
			var melody := sin(angle) + 0.35 * sin(angle * 2.0) + 0.15 * sin(angle * 3.0)
			var bass := sin(angle * 0.25) * 0.48 if note % 2 == 0 else 0.0
			data.encode_s16((note * beat_frames + frame) * 2, int(4100.0 * envelope * (melody + bass)))
	var wav := _wave(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = total
	return wav

func _wave(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav
