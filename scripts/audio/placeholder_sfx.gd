class_name PlaceholderSfx
extends RefCounted

## Temporary procedural placeholder SFX synthesized ONCE at startup (zero runtime allocations).
## Only used when an Inspector AudioStream slot is left empty — drop your own .wav/.ogg into any slot to override!

const SAMPLE_RATE: int = 22050


static func create_shoot_sfx() -> AudioStreamWAV:
	return _make_wav(0.11, func(t: float, rng: RandomNumberGenerator) -> float:
		var freq: float = lerpf(520.0, 140.0, pow(t, 0.45))
		var tone: float = sin(TAU * freq * t * 0.11) * exp(-t * 16.0) * 0.55
		var snap: float = rng.randf_range(-1.0, 1.0) * exp(-t * 32.0) * 0.45
		return tone + snap
	, 101)


static func create_explode_sfx() -> AudioStreamWAV:
	var lp: Array[float] = [0.0]
	return _make_wav(0.45, func(t: float, rng: RandomNumberGenerator) -> float:
		var freq: float = lerpf(115.0, 28.0, pow(t, 0.5))
		var boom: float = sin(TAU * freq * t * 0.45) * exp(-t * 6.5) * 0.72
		var white: float = rng.randf_range(-1.0, 1.0)
		lp[0] = lerpf(lp[0], white, 0.18)
		var rumble: float = lp[0] * exp(-t * 5.2) * 0.65
		return boom + rumble
	, 202)


static func create_dash_sfx() -> AudioStreamWAV:
	var lp: Array[float] = [0.0]
	return _make_wav(0.24, func(t: float, rng: RandomNumberGenerator) -> float:
		var white: float = rng.randf_range(-1.0, 1.0)
		lp[0] = lerpf(lp[0], white, lerpf(0.08, 0.45, sin(t * PI)))
		var env: float = sin(t * PI) * exp(-t * 3.5)
		var whistle: float = sin(TAU * lerpf(620.0, 260.0, t) * t * 0.24) * env * 0.22
		return lp[0] * env * 0.8 + whistle
	, 303)


static func create_air_wind_loop() -> AudioStreamWAV:
	var lp: Array[float] = [0.0]
	var wav: AudioStreamWAV = _make_wav(0.8, func(t: float, rng: RandomNumberGenerator) -> float:
		var white: float = rng.randf_range(-1.0, 1.0)
		lp[0] = lerpf(lp[0], white, 0.12)
		var fade: float = sin(t * PI)
		return lp[0] * (0.35 + 0.25 * fade)
	, 404)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(SAMPLE_RATE * 0.8)
	return wav


static func create_xp_chime() -> AudioStreamWAV:
	return _make_wav(0.14, func(t: float, _rng: RandomNumberGenerator) -> float:
		var freq: float = 880.0 if t < 0.45 else 1174.66
		var env: float = exp(-t * 14.0)
		return (sin(TAU * freq * t * 0.14) * 0.5 + sin(TAU * freq * 2.0 * t * 0.14) * 0.18) * env
	, 505)


static func create_level_up_fanfare() -> AudioStreamWAV:
	return _make_wav(0.48, func(t: float, _rng: RandomNumberGenerator) -> float:
		var freq: float = 523.25
		if t > 0.62:
			freq = 1046.5
		elif t > 0.32:
			freq = 659.25
		var env: float = exp(-fmod(t, 0.32) * 5.0) * (1.0 - t * 0.35)
		return (sin(TAU * freq * t * 0.48) * 0.55 + sin(TAU * freq * 1.5 * t * 0.48) * 0.2) * env
	, 606)


static func create_hurt_sfx() -> AudioStreamWAV:
	var lp: Array[float] = [0.0]
	return _make_wav(0.2, func(t: float, rng: RandomNumberGenerator) -> float:
		var freq: float = lerpf(190.0, 55.0, t)
		var thud: float = sin(TAU * freq * t * 0.2) * exp(-t * 12.0) * 0.7
		lp[0] = lerpf(lp[0], rng.randf_range(-1.0, 1.0), 0.35)
		return thud + lp[0] * exp(-t * 18.0) * 0.35
	, 707)


static func create_heal_sfx() -> AudioStreamWAV:
	return _make_wav(0.26, func(t: float, _rng: RandomNumberGenerator) -> float:
		var freq: float = 587.33 if t < 0.45 else 880.0
		var env: float = exp(-t * 8.0)
		return (sin(TAU * freq * t * 0.26) * 0.52 + sin(TAU * freq * 1.5 * t * 0.26) * 0.2) * env
	, 808)


static func create_mechanism_lock_sfx() -> AudioStreamWAV:
	var lp: Array[float] = [0.0]
	return _make_wav(0.85, func(t: float, rng: RandomNumberGenerator) -> float:
		# Phase A (0..0.55): heavy rotating gear rumble | Phase B (0.55..1.0): gigantic metallic SNAP-LOCK clunk!
		var white: float = rng.randf_range(-1.0, 1.0)
		lp[0] = lerpf(lp[0], white, 0.14)
		var out: float = 0.0
		if t < 0.55:
			var grind: float = sin(TAU * 42.0 * t * 0.85) * 0.25 + lp[0] * 0.35
			out = grind * sin((t / 0.55) * PI)
		else:
			var st: float = (t - 0.55) / 0.45
			var clunk_freq: float = lerpf(150.0, 34.0, pow(st, 0.35))
			var thud: float = sin(TAU * clunk_freq * st * 0.4) * exp(-st * 7.5) * 0.85
			var clang: float = sin(TAU * 410.0 * st * 0.4) * exp(-st * 16.0) * 0.32
			out = thud + clang + lp[0] * exp(-st * 11.0) * 0.45
		return out
	, 909)


static func create_hologram_morph_sfx() -> AudioStreamWAV:
	return _make_wav(1.35, func(t: float, _rng: RandomNumberGenerator) -> float:
		var freq: float = lerpf(180.0, 640.0, pow(t, 0.7))
		var env: float = sin(t * PI) * 0.65
		var shimmer: float = sin(TAU * freq * t * 1.35) * 0.45 + sin(TAU * (freq * 1.505) * t * 1.35) * 0.35
		return shimmer * env
	, 1010)


static func create_nade_throw_sfx() -> AudioStreamWAV:
	var lp: Array[float] = [0.0]
	return _make_wav(0.18, func(t: float, rng: RandomNumberGenerator) -> float:
		var freq: float = lerpf(320.0, 120.0, t)
		var pop: float = sin(TAU * freq * t * 0.18) * exp(-t * 14.0) * 0.55
		lp[0] = lerpf(lp[0], rng.randf_range(-1.0, 1.0), 0.3)
		return pop + lp[0] * sin(t * PI) * 0.4
	, 1111)


static func create_ult_spin_sfx() -> AudioStreamWAV:
	return _make_wav(0.32, func(t: float, _rng: RandomNumberGenerator) -> float:
		var freq: float = lerpf(260.0, 820.0, pow(t, 0.6))
		var env: float = sin(t * PI) * 0.7
		return (sin(TAU * freq * t * 0.32) * 0.55 + sin(TAU * freq * 1.5 * t * 0.32) * 0.25) * env
	, 1212)


static func _make_wav(duration: float, sample_fn: Callable, seed_val: int) -> AudioStreamWAV:
	var count: int = maxi(1, int(float(SAMPLE_RATE) * duration))
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var s: float = clampf(float(sample_fn.call(t, rng)), -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 32767.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
