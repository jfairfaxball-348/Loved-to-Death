extends Node
## Plays the synthesised sounds, never quite the same pitch twice.

const VOICES := 28

## Sounds keep their own luck. Which ones play depends on the clock, and that must not disturb the game's.
var _luck := RandomNumberGenerator.new()
var _sounds := {}
var _world: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _next := 0
var _next_flat := 0
var _music := {}
var _last := {}
var playing: StringName


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in ["Music", "Effects"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus)
		AudioServer.set_bus_send(i, "Master")
	var verb := AudioEffectReverb.new()
	verb.room_size = 0.72
	verb.damping = 0.6
	verb.wet = 0.16
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), verb)
	for f in ResourceLoader.list_directory("res://assets/audio"):
		if f.ends_with(".wav"):
			_sounds[StringName(f.get_basename())] = load("res://assets/audio/" + f)
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Effects"
		p.unit_size = 9.0
		p.max_distance = 60.0
		p.panning_strength = 0.6
		p.attenuation_filter_cutoff_hz = 20500
		add_child(p)
		_world.append(p)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Effects"
		add_child(p)
		_flat.append(p)


func has(id: StringName) -> bool:
	return _sounds.has(id)


func names() -> Array:
	return _sounds.keys()


func at(id: StringName, where: Vector3, db := 0.0, pitch := 1.0) -> void:
	if not _sounds.has(id):
		return
	# The same sound twice in one instant is only louder, not better.
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id, -1000)) < 28:
		return
	_last[id] = now
	var p := _world[_next]
	_next = (_next + 1) % VOICES
	p.stream = _sounds[id]
	p.global_position = where
	p.volume_db = db
	p.pitch_scale = pitch * _luck.randf_range(0.92, 1.09)
	p.play()


func ui(id: StringName, db := 0.0, pitch := 1.0) -> void:
	if not _sounds.has(id):
		return
	var p := _flat[_next_flat]
	_next_flat = (_next_flat + 1) % _flat.size()
	p.stream = _sounds[id]
	p.volume_db = db
	p.pitch_scale = pitch * _luck.randf_range(0.97, 1.03)
	p.play()


## Fade to a looping track, or to silence with an empty name.
func music(id: StringName, seconds := 2.0) -> void:
	if playing == id:
		return
	playing = id
	for k: StringName in _music:
		var old: AudioStreamPlayer = _music[k]
		if k != id and old.playing:
			var t := create_tween()
			t.tween_property(old, "volume_db", -60.0, maxf(0.05, seconds))
			t.tween_callback(old.stop)
	if id == &"" or not _sounds.has(id):
		return
	if not _music.has(id):
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		var s: AudioStreamWAV = _sounds[id]
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
		p.stream = s
		add_child(p)
		_music[id] = p
	var m: AudioStreamPlayer = _music[id]
	m.volume_db = -40.0
	m.play()
	create_tween().tween_property(m, "volume_db", -7.0, maxf(0.05, seconds))


func set_volume(k: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, k)))
	AudioServer.set_bus_mute(0, k <= 0.001)


func volume() -> float:
	return 0.0 if AudioServer.is_bus_mute(0) else db_to_linear(AudioServer.get_bus_volume_db(0))


## Stop everything, for leaving the game.
func silence() -> void:
	for p: Node in get_children():
		p.queue_free()
	_music.clear()
	_world.clear()
	_flat.clear()
	_sounds.clear()
