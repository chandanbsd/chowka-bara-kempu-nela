class_name Sounds
extends Node
## Plays the game's sounds, keeping a small pool so knocks can overlap.

var volume := 1.0:
	set(value):
		volume = value
		if _drone:
			_drone.volume_db = _db(0.10)
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _cache := {}
var _drone: AudioStreamPlayer


func _ready() -> void:
	# Many knocks at once can add up to more than a speaker can play.
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.5
		AudioServer.add_bus_effect(0, limiter)
	for i in 20:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_pool.append(player)
	_drone = AudioStreamPlayer.new()
	add_child(_drone)


func play(name: String, gain := 1.0, pitch := 1.0) -> void:
	if volume <= 0.0 or gain <= 0.01:
		return
	if not _cache.has(name):
		_cache[name] = load("res://assets/audio/%s.wav" % name)
	var player := _pool[_next]
	_next = (_next + 1) % _pool.size()
	player.stream = _cache[name]
	player.volume_db = _db(gain)
	player.pitch_scale = pitch
	player.play()


func knock(kind: String, force: float) -> void:
	play("%s_%d" % [kind, randi() % 6], clampf(force / 9.0, 0.05, 1.0) * (0.55 if kind == "shell" else 0.8), randf_range(0.93, 1.08))


func tap(seat: int, gain := 0.6) -> void:
	play("tap_%s_%d" % [Materials.KINDS[seat], randi() % 3], gain, randf_range(0.95, 1.06))


func start_drone() -> void:
	if _drone.playing:
		return
	var stream: AudioStreamWAV = load("res://assets/audio/tanpura.wav").duplicate()
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	_drone.stream = stream
	_drone.volume_db = -60.0
	_drone.play()
	create_tween().tween_property(_drone, "volume_db", _db(0.10), 3.0)


func stop_drone() -> void:
	var fade := create_tween()
	fade.tween_property(_drone, "volume_db", -60.0, 1.5)
	fade.tween_callback(_drone.stop)


func _db(gain: float) -> float:
	return linear_to_db(maxf(gain * volume, 0.0001))
