extends Node

var music: AudioStreamPlayer
var effects: Array[AudioStreamPlayer] = []
var sounds: Dictionary = {}
var effect_level := 0.7
var next_effect := 0

func _ready() -> void:
	music = AudioStreamPlayer.new()
	music.stream = _make_sound("music")
	add_child(music)
	set_music_level(0.45)
	music.play()
	for kind in ["fire", "sonar", "hit", "sink", "bomb", "alarm", "bomber", "bomb_drop", "charge_drop", "charge_blast", "torpedo_run"]:
		sounds[kind] = _make_sound(kind)
	for i in range(4):
		var player := AudioStreamPlayer.new()
		add_child(player)
		effects.append(player)

func set_music_level(value: float) -> void:
	music.volume_db = linear_to_db(clampf(value, 0.0, 1.0))

func _exit_tree() -> void:
	music.stop()
	for player in effects:
		player.stop()

func set_effect_level(value: float) -> void:
	effect_level = clampf(value, 0.0, 1.0)

func play_effect(kind: String) -> void:
	if not sounds.has(kind):
		push_error("Unknown sound effect: %s" % kind)
		return
	var player := effects[next_effect]
	next_effect = (next_effect + 1) % effects.size()
	player.stream = sounds[kind]
	player.volume_db = linear_to_db(effect_level)
	player.play()

func _make_sound(kind: String) -> AudioStreamWAV:
	var rate := 22050
	var duration := 4.0 if kind == "music" else (2.0 if kind == "bomber" or kind == "torpedo_run" else (0.9 if kind == "bomb_drop" else (1.8 if kind == "sink" or kind == "bomb" or kind == "charge_blast" else (0.65 if kind == "sonar" or kind == "alarm" else 0.3))))
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = 989
	var filtered_noise := 0.0
	var rumble := 0.0
	for i in count:
		var t := float(i) / rate
		var sample := 0.0
		if kind == "music":
			sample = 0.12 * (sin(TAU * 55.0 * t) + 0.5 * sin(TAU * 82.5 * t) + 0.35 * sin(TAU * 110.0 * t))
			sample *= minf(1.0, minf(t * 3.0, (duration - t) * 3.0))
		elif kind == "sonar":
			sample = 0.4 * sin(TAU * 720.0 * t) * exp(-t * 6.0)
		elif kind == "fire":
			filtered_noise = lerpf(filtered_noise, noise_rng.randf_range(-1.0, 1.0), 0.2)
			sample = (0.4 * sin(TAU * (200.0 * t - 170.0 * t * t)) + 0.4 * filtered_noise) * exp(-t * 9.0)
		elif kind == "torpedo_run":
			filtered_noise = lerpf(filtered_noise, noise_rng.randf_range(-1.0, 1.0), 0.08)
			sample = 0.16 * sin(TAU * 120.0 * t) + 0.10 * sin(TAU * 240.0 * t) + 0.3 * filtered_noise
		elif kind == "charge_drop":
			filtered_noise = lerpf(filtered_noise, noise_rng.randf_range(-1.0, 1.0), 0.25)
			sample = (0.35 * filtered_noise + 0.25 * sin(TAU * (190.0 * t - 200.0 * t * t))) * exp(-t * 9.0)
		elif kind == "bomber":
			filtered_noise = lerpf(filtered_noise, noise_rng.randf_range(-1.0, 1.0), 0.1)
			var engine := sin(TAU * 80.0 * t) + 0.4 * sin(TAU * 160.0 * t)
			sample = (engine * 0.2 + filtered_noise * 0.45) * (0.8 + 0.2 * sin(TAU * 20.0 * t))
		elif kind == "bomb_drop":
			filtered_noise = lerpf(filtered_noise, noise_rng.randf_range(-1.0, 1.0), 0.25)
			var whistle := sin(TAU * (1100.0 * t - 350.0 * t * t))
			sample = (whistle * 0.17 + filtered_noise * 0.12) * sin(PI * t / duration)
		elif kind == "sink" or kind == "bomb" or kind == "charge_blast":
			var noise := noise_rng.randf_range(-1.0, 1.0)
			filtered_noise = lerpf(filtered_noise, noise, 0.16)
			rumble = lerpf(rumble, noise, 0.015)
			var bass := sin(TAU * (65.0 * t - 12.0 * t * t)) * exp(-t * 3.5)
			var crack := noise * exp(-t * 28.0)
			var echo := filtered_noise * (exp(-absf(t - 0.18) * 12.0) + 0.5 * exp(-absf(t - 0.38) * 9.0))
			sample = (0.55 * bass + 0.32 * crack + 0.65 * filtered_noise * exp(-t * 2.5) + 0.6 * echo + 1.8 * rumble * exp(-t * 1.8)) * minf(1.0, t * 700.0)
		elif kind == "alarm":
			sample = 0.18 * sin(TAU * 420.0 * t) * (1.0 if int(t * 8) % 2 == 0 else 0.0)
		else:
			var frequency := 75.0 if kind == "hit" else 110.0
			sample = 0.42 * (sin(TAU * frequency * t) + 0.35 * sin(TAU * frequency * 2.37 * t)) * exp(-t * 10.0)
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	if kind == "music" or kind == "bomber" or kind == "torpedo_run":
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream
