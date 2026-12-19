extends Node
## Dynamic Reactive Audio (#6):
## Procedural engine loop + reactive bass/rhythm groove that speeds up with velocity,
## muffles smoothly when airborne (cinematic air-time feel), and punches back in on landing.
## Includes SFX for coin combo, landing, fuel, stunt, nitro jet, crate smash, rewind, shield, and count-up.

const SAMPLE_RATE := 22050
var _engine := AudioStreamPlayer.new()
var _music := AudioStreamPlayer.new()
var _nitro := AudioStreamPlayer.new()
var _coin := AudioStreamPlayer.new()
var _landing := AudioStreamPlayer.new()
var _fuel := AudioStreamPlayer.new()
var _stunt := AudioStreamPlayer.new()
var _warn := AudioStreamPlayer.new()
var _crate := AudioStreamPlayer.new()
var _rewind := AudioStreamPlayer.new()
var _shield := AudioStreamPlayer.new()

var _coin_combo := 0
var _last_coin_time := 0.0
var _air_muffle := 0.0
var _sfx_db_off := 0.0
var _music_db_off := 0.0


func _ready() -> void:
	_engine.stream = _wave("engine", 2205)
	_music.stream = _wave("music", 44100)
	_nitro.stream = _wave("nitro", 4410)
	_coin.stream = _wave("coin", 3000)
	_landing.stream = _wave("landing", 3500)
	_fuel.stream = _wave("fuel", 5500)
	_stunt.stream = _wave("stunt", 6500)
	_warn.stream = _wave("warn", 2600)
	_crate.stream = _wave("crate", 4200)
	_rewind.stream = _wave("rewind", 9000)
	_shield.stream = _wave("shield", 5000)

	for player: AudioStreamPlayer in [_engine, _music, _nitro, _coin, _landing, _fuel, _stunt, _warn, _crate, _rewind, _shield]:
		add_child(player)
	_engine.volume_db = -24.0
	_music.volume_db = -21.0
	_nitro.volume_db = -14.0
	_coin.volume_db = -16.0
	_landing.volume_db = -14.0
	_fuel.volume_db = -13.0
	_stunt.volume_db = -12.0
	_warn.volume_db = -18.0
	_crate.volume_db = -12.0
	_rewind.volume_db = -11.0
	_shield.volume_db = -12.0
	var s := Career.data()
	var sv := float(s.get("sfx_vol", 1.0))
	var mv := float(s.get("music_vol", 0.85))
	_sfx_db_off = -60.0 if sv <= 0.02 else linear_to_db(sv)
	_music_db_off = -60.0 if mv <= 0.02 else linear_to_db(mv)
	for p: AudioStreamPlayer in [_coin, _landing, _fuel, _stunt, _warn, _crate, _rewind, _shield, _nitro]:
		p.volume_db += _sfx_db_off
	_engine.play()
	if mv > 0.02:
		_music.play()


func _wave(kind: String, samples: int) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7482
	var previous := 0.0
	var bass_notes := [110.0, 110.0, 130.8, 146.8, 110.0, 110.0, 164.8, 146.8]
	for i in samples:
		var t := float(i) / SAMPLE_RATE
		var fraction := float(i) / samples
		var value := 0.0
		match kind:
			"engine":
				var phase := TAU * 50.0 * t
				value = 0.46 * sin(phase) + 0.21 * sin(2.0 * phase + 0.4) + 0.10 * sin(4.0 * phase)
			"music":
				# 2-second punchy procedural synth bassline + kick pulse
				var step := int(fraction * 8.0) % 8
				var local_f := fmod(fraction * 8.0, 1.0)
				var bf: float = float(bass_notes[step])
				var bass := (0.45 * sin(TAU * bf * t) + 0.22 * sin(TAU * bf * 2.0 * t)) * exp(-3.5 * local_f)
				var kick := sin(TAU * (115.0 * exp(-9.0 * local_f)) * local_f * 0.25) * exp(-12.0 * local_f) if (step % 2 == 0) else 0.0
				value = bass * 0.55 + kick * 0.45
			"nitro":
				previous = lerpf(previous, rng.randf_range(-1.0, 1.0), 0.35)
				value = previous * 0.65 + 0.35 * sin(TAU * 130.0 * t)
			"coin":
				value = sin(TAU * (780.0 * t + 1400.0 * t * t)) * exp(-6.0 * fraction)
			"fuel":
				var freq := 520.0 if fraction < 0.45 else 780.0
				value = (sin(TAU * freq * t) + 0.35 * sin(TAU * freq * 1.5 * t)) * exp(-3.5 * fraction)
			"stunt":
				var f := 440.0 if fraction < 0.33 else (554.0 if fraction < 0.66 else 659.0)
				value = (0.7 * sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * exp(-2.8 * fraction)
			"warn":
				value = sin(TAU * 880.0 * t) * (1.0 if fraction < 0.5 else 0.0) * exp(-4.0 * fraction)
			"crate":
				previous = lerpf(previous, rng.randf_range(-1.0, 1.0), 0.55)
				value = (previous * 0.7 + 0.4 * sin(TAU * 160.0 * t)) * exp(-7.5 * fraction)
			"rewind":
				# Rising reverse tape whoosh
				var rf := lerpf(240.0, 960.0, fraction * fraction)
				value = (0.65 * sin(TAU * rf * t) + 0.25 * sin(TAU * rf * 1.5 * t)) * sin(fraction * PI)
			"shield":
				var sf := lerpf(320.0, 740.0, fraction)
				value = sin(TAU * sf * t) * exp(-4.0 * fraction)
			_:
				previous = lerpf(previous, rng.randf_range(-1.0, 1.0), 0.09)
				value = (sin(TAU * 68.0 * t) * 0.45 + previous) * exp(-6.0 * fraction)
		if kind not in ["engine", "music", "nitro"]:
			value *= clampf(fraction * 60.0, 0.0, 1.0)
		bytes.encode_s16(i * 2, roundi(clampf(value, -1.0, 1.0) * 30000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = bytes
	if kind in ["engine", "music", "nitro"]:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples
	return stream


func update_engine(speed_ratio: float, throttle: bool, climb: float, delta: float, airborne: bool = false, nitro_on: bool = false) -> void:
	if not _engine.playing:
		_engine.play()
	if not _music.playing:
		_music.play()
	var load_factor := clampf(-climb, 0.0, 0.65) if throttle else 0.0
	var target := 0.82 + speed_ratio * 1.85 + (0.28 if throttle else 0.0) + load_factor * 0.55 + (0.45 if nitro_on else 0.0)
	_engine.pitch_scale = lerpf(_engine.pitch_scale, target, 1.0 - exp(-5.0 * delta))
	_engine.volume_db = (-20.0 + 6.0 * load_factor if throttle else -27.0) + _sfx_db_off

	# Reactive Music (#6): speeds up subtly with velocity, muffles/ducks when airborne
	_air_muffle = lerpf(_air_muffle, 1.0 if airborne else 0.0, 1.0 - exp(-6.0 * delta))
	var target_music_pitch := lerpf(0.95 + clampf(speed_ratio, 0.0, 1.2) * 0.22, 0.82, _air_muffle)
	_music.pitch_scale = lerpf(_music.pitch_scale, target_music_pitch, 1.0 - exp(-4.0 * delta))
	_music.volume_db = lerpf(-21.0 + clampf(speed_ratio, 0.0, 1.0) * 4.0, -31.0, _air_muffle) + _music_db_off

	if nitro_on:
		if not _nitro.playing:
			_nitro.play()
	else:
		if _nitro.playing:
			_nitro.stop()


func coin() -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now - _last_coin_time < 0.65:
		_coin_combo = mini(_coin_combo + 1, 8)
	else:
		_coin_combo = 0
	_last_coin_time = now
	_coin.pitch_scale = 1.0 + _coin_combo * 0.06
	_coin.play()


func fuel_refill() -> void:
	_fuel.play()


func stunt() -> void:
	_stunt.play()


func warn_fuel() -> void:
	if not _warn.playing:
		_warn.play()


func crate_smash() -> void:
	_crate.play()


func rewind_whoosh() -> void:
	_rewind.play()


func shield_bounce() -> void:
	_shield.play()


func landing(impact: float) -> void:
	_landing.volume_db = lerpf(-24.0, -11.0, clampf(impact / 550.0, 0.0, 1.0))
	_landing.play()


func stop_engine() -> void:
	_engine.stop()
	_music.stop()
	_nitro.stop()


func _exit_tree() -> void:
	for player: AudioStreamPlayer in [_engine, _music, _nitro, _landing, _coin, _fuel, _stunt, _warn, _crate, _rewind, _shield]:
		player.stop()
		player.stream = null
