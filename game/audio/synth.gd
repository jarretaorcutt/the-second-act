class_name Synth
extends RefCounted
## Sound made in code, as the art is drawn in code. A recipe (data/sounds.json) is
## a list of layers: an oscillator or noise with a pitch sweep, an envelope and
## filters. The same recipe and seed always give the same samples. See data/FX.md.

const RATE := 22050
const WAVES := ["sine", "square", "saw", "tri", "noise"]
const LAYER_KEYS := ["wave", "freq", "curve", "dur", "delay", "env", "vol", "lp", "hp", "vib", "fm", "am", "duty",
	"crush", "repeat", "note"]
const CUE_KEYS := ["layers", "gain", "variants", "pitch_jitter", "loop", "length", "drive", "echo", "bus", "note"]


## Seconds of sound a recipe makes (a loop: exactly its length).
static func length_of(recipe: Dictionary) -> float:
	if bool(recipe.get("loop", false)):
		return float(recipe["length"])
	var end := 0.0
	for l in recipe.get("layers", []):
		var layer: Dictionary = l
		var rep: Dictionary = layer.get("repeat", {})
		var last := float(layer.get("delay", 0.0)) + float(rep.get("every", 0.0)) * (int(rep.get("count", 1)) - 1) \
			+ float(rep.get("jitter", 0.0))
		end = maxf(end, last + float(layer.get("dur", 0.2)))
	var echo: Array = recipe.get("echo", [])
	if echo.size() == 3:
		end += float(echo[0]) * 4.0
	return end


## Renders a recipe to samples in -1..1. Variant `seed_value` 0 is the recipe as
## written; other seeds shift the pitch by up to `pitch_jitter` semitones.
static func render(recipe: Dictionary, seed_value: int = 0) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 104729
	var pitch := 1.0
	var jitter := float(recipe.get("pitch_jitter", 0.0))
	if jitter > 0.0 and seed_value != 0:
		pitch = pow(2.0, rng.randf_range(-jitter, jitter) / 12.0)
	var loop := bool(recipe.get("loop", false))
	var length := length_of(recipe)
	var fade := minf(1.0, length * 0.25) if loop else 0.0
	var n := int(ceil((length + fade) * RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	for l in recipe.get("layers", []):
		var layer: Dictionary = l
		var rep: Dictionary = layer.get("repeat", {})
		var count := int(rep.get("count", 1))
		for k in count:
			var start := float(layer.get("delay", 0.0)) + float(rep.get("every", 0.0)) * k
			if rep.has("jitter"):
				start += rng.randf_range(0.0, float(rep["jitter"]))
			var dur := float(layer.get("dur", length + fade if loop else 0.2))
			_layer(out, layer, start, dur, pitch, rng)
	var echo: Array = recipe.get("echo", [])
	if echo.size() == 3:
		_echo(out, float(echo[0]), float(echo[1]), float(echo[2]))
	var drive := float(recipe.get("drive", 0.0))
	if drive > 0.0:
		var norm := tanh(drive)
		for i in n:
			out[i] = tanh(out[i] * drive) / norm
	if loop:
		var body := int(length * RATE)
		var xf := n - body
		for i in xf:
			var w := float(i) / xf
			out[i] = out[i] * w + out[body + i] * (1.0 - w)
		out.resize(body)
	var peak := 0.0
	for v in out:
		peak = maxf(peak, absf(v))
	if peak > 0.0:
		var g := float(recipe.get("gain", 0.5)) / peak
		for i in out.size():
			out[i] *= g
	return out


static func _pair(v: Variant, scale_by: float = 1.0) -> Vector2:
	if v is Array:
		var a: Array = v
		return Vector2(float(a[0]), float(a[a.size() - 1])) * scale_by
	return Vector2(float(v), float(v)) * scale_by


static func _layer(out: PackedFloat32Array, layer: Dictionary, start: float, dur: float, pitch: float, rng: RandomNumberGenerator) -> void:
	var wave := WAVES.find(String(layer.get("wave", "sine")))
	var fr := _pair(layer.get("freq", 440.0), pitch)
	var expo := String(layer.get("curve", "exp")) == "exp" and fr.x > 0.0 and fr.y > 0.0
	var ratio := log(fr.y / fr.x) if expo else 0.0
	var env: Array = layer.get("env", [0.005, 0.05, 0.6, 0.1])
	var ea := maxf(float(env[0]), 0.0005)
	var ed := maxf(float(env[1]), 0.0005)
	var es := float(env[2])
	var er := maxf(float(env[3]), 0.0005)
	var rel_at := maxf(ea + ed, dur - er)
	var vol := float(layer.get("vol", 1.0))
	var lp := _pair(layer.get("lp", 0.0))
	var lp_ratio := log(lp.y / lp.x) if lp.x > 0.0 and lp.y > 0.0 else 0.0
	var hp := _pair(layer.get("hp", 0.0))
	var vib: Array = layer.get("vib", [])
	var vib_rate := float(vib[0]) if vib.size() == 2 else 0.0
	var vib_depth := float(vib[1]) / 12.0 if vib.size() == 2 else 0.0
	var fm: Array = layer.get("fm", [])
	var fm_ratio := float(fm[0]) if fm.size() == 2 else 0.0
	var fm_index := float(fm[1]) if fm.size() == 2 else 0.0
	var am: Array = layer.get("am", [])
	var am_rate := float(am[0]) if am.size() == 2 else 0.0
	var am_depth := float(am[1]) if am.size() == 2 else 0.0
	var duty := float(layer.get("duty", 0.5))
	var crush := float(layer.get("crush", 0.0))
	var phase := rng.randf()
	var mod_phase := 0.0
	var hold := 0.0
	var held := 0.0
	var lp1 := 0.0
	var lp2 := 0.0
	var hp_y := 0.0
	var hp_x := 0.0
	var i0 := int(start * RATE)
	var ns := int(dur * RATE)
	var inv_rate := 1.0 / RATE
	for i in ns:
		var idx := i0 + i
		if idx >= out.size():
			break
		var t := i * inv_rate
		var u := t / dur
		var f := fr.x * exp(ratio * u) if expo else lerpf(fr.x, fr.y, u)
		if vib_depth != 0.0:
			f *= pow(2.0, vib_depth * sin(TAU * vib_rate * t))
		var v := 0.0
		if wave == 4:
			if f <= 0.0 or f >= RATE:
				held = rng.randf_range(-1.0, 1.0)
			else:
				hold += f * inv_rate
				if hold >= 1.0:
					hold -= floorf(hold)
					held = rng.randf_range(-1.0, 1.0)
			v = held
		else:
			phase += f * inv_rate
			phase -= floorf(phase)
			var p := phase
			if fm_index != 0.0:
				mod_phase += f * fm_ratio * inv_rate
				mod_phase -= floorf(mod_phase)
				p += fm_index * sin(TAU * mod_phase) / TAU
				p -= floorf(p)
			match wave:
				0:
					v = sin(TAU * p)
				1:
					v = 1.0 if p < duty else -1.0
				2:
					v = 2.0 * p - 1.0
				_:
					v = 4.0 * absf(p - 0.5) - 1.0
		if crush > 0.0:
			v = roundf(v * crush) / crush
		if lp.x > 0.0:
			var fc := lp.x * exp(lp_ratio * u) if lp_ratio != 0.0 else lp.x
			var al := 1.0 - exp(-TAU * minf(fc, RATE * 0.45) * inv_rate)
			lp1 += al * (v - lp1)
			lp2 += al * (lp1 - lp2)
			v = lp2
		if hp.x > 0.0:
			var fh := lerpf(hp.x, hp.y, u)
			var rc := 1.0 / (TAU * fh)
			var ah := rc / (rc + inv_rate)
			var y := ah * (hp_y + v - hp_x)
			hp_x = v
			hp_y = y
			v = y
		if am_depth != 0.0:
			v *= 1.0 - am_depth * (0.5 + 0.5 * sin(TAU * am_rate * t))
		var tt := minf(t, rel_at)
		var e := es
		if tt < ea:
			e = tt / ea
		elif tt < ea + ed:
			e = 1.0 - (1.0 - es) * (tt - ea) / ed
		if t > rel_at:
			e *= maxf(0.0, 1.0 - (t - rel_at) / er)
		out[idx] += v * e * e * vol


static func _echo(out: PackedFloat32Array, delay_s: float, feedback: float, mix: float) -> void:
	var d := int(delay_s * RATE)
	if d <= 0:
		return
	var wet := PackedFloat32Array()
	wet.resize(out.size())
	for i in out.size():
		var back := wet[i - d] if i >= d else 0.0
		wet[i] = out[i] + back * feedback
	for i in out.size():
		out[i] = lerpf(out[i], wet[i], mix)


## Samples as a playable stream (16-bit mono).
static func to_stream(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = samples.size()
	return s


## Problems in one recipe: unknown keys, waves or impossible values.
static func validate(cue: String, recipe: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	for k in recipe:
		if not String(k) in CUE_KEYS:
			errs.append("sound %s: unknown key '%s'" % [cue, k])
	var layers: Array = recipe.get("layers", [])
	if layers.is_empty():
		errs.append("sound %s: no layers" % cue)
	if bool(recipe.get("loop", false)) and float(recipe.get("length", 0.0)) <= 0.0:
		errs.append("sound %s: a loop needs a length" % cue)
	for l in layers:
		var layer: Dictionary = l
		for k in layer:
			if not String(k) in LAYER_KEYS:
				errs.append("sound %s: unknown layer key '%s'" % [cue, k])
		if not String(layer.get("wave", "sine")) in WAVES:
			errs.append("sound %s: unknown wave '%s'" % [cue, layer["wave"]])
		var f := _pair(layer.get("freq", 440.0))
		if f.x < 0.0 or f.y < 0.0 or f.x > RATE / 2.0 or f.y > RATE / 2.0:
			errs.append("sound %s: frequency out of range" % cue)
		if layer.has("env") and (layer["env"] as Array).size() != 4:
			errs.append("sound %s: env is [attack, decay, sustain, release]" % cue)
	return errs
