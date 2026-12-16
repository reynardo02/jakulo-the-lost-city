extends RefCounted
## Affenschreie, zur Laufzeit erzeugt (kein Audio-Asset nötig): eine Kette kurzer, schriller
## "Ah-ah-ah"-Rufe. Jeder Ruf steigt schnell an und fällt wieder, mit Obertönen und etwas
## Heiserkeit. Die erzeugten Clips werden zwischengespeichert.

const RATE := 22050

static var _cache := {}


## Schrei beim Aufwachen: `calls` Rufe, die immer höher und lauter werden.
static func scream(variant: int) -> AudioStreamWAV:
	var key := "scream%d" % variant
	if not _cache.has(key):
		_cache[key] = _make(3 + variant % 2, 900.0 + 90.0 * variant, 0.16, 731 + variant)
	return _cache[key]


## Kurzer Kreischer beim Werfen.
static func shriek(variant: int) -> AudioStreamWAV:
	var key := "shriek%d" % variant
	if not _cache.has(key):
		_cache[key] = _make(1, 1150.0 + 120.0 * variant, 0.2, 911 + variant)
	return _cache[key]


static func _make(calls: int, base: float, call_len: float, seed_value: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var gap := call_len * 0.45
	var total := calls * (call_len + gap) + 0.15
	var count := int(total * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var noise_lp := 0.0
	var peak := 0.0
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / RATE
		var k := int(t / (call_len + gap))
		var local := t - k * (call_len + gap)
		var value := 0.0
		if k < calls and local < call_len:
			var u := local / call_len
			# Tonhöhe: schnell hoch, dann wieder runter; spätere Rufe höher
			var rise := 1.0 + 0.12 * k
			var f := base * rise * (0.75 + 0.75 * sin(PI * minf(u * 1.3, 1.0)))
			f *= 1.0 + 0.04 * sin(TAU * 38.0 * t)   # Kehlkopf-Vibrato
			phase += TAU * f / RATE
			var tone := sin(phase) + 0.55 * sin(phase * 2.0) + 0.3 * sin(phase * 3.0) + 0.12 * sin(phase * 5.0)
			noise_lp = lerpf(noise_lp, rng.randf_range(-1.0, 1.0), 0.35)
			var env := minf(u / 0.08, 1.0) * pow(1.0 - u, 0.6) * (0.75 + 0.25 * k / maxf(calls - 1, 1))
			value = (tone * 0.8 + noise_lp * 0.5) * env
		samples[i] = value
		peak = maxf(peak, absf(value))
	var gain := 0.85 / maxf(peak, 0.001)
	for i in count:
		data.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
