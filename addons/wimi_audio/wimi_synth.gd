class_name WimiSynth
extends RefCounted
## Procedural audio: renders sounds into 16-bit AudioStreamWAVs from code, so
## a game needs no audio files to have feedback, and swapping a synth sound for
## a recording later changes a bank entry, never a call site.
##
## Three layers, from low to high:
##   - DSP on mono PackedFloat32Array buffers (-1..1): band-limited oscillators
##     with phase accumulation, pitch glide and harmonics; seeded filtered
##     noise; envelopes; one-pole, biquad and state-variable filters; echo;
##     soft limiting; loudness normalisation; click-free loops.
##   - to_wav() / decode_wav() / analyze(): buffers to and from AudioStreamWAV.
##   - Recipes: a sound described as data (a Dictionary or a WimiSynthRecipe),
##     rendered by render() and cached by stream(). See the README for the
##     recipe keys.
##
##   var click := WimiSynth.stream({"loudness_db": -26.0, "layers": [
##       {"wave": "sine", "freq": [1800.0, 1200.0], "length": 0.04, "decay": 90.0}]})
##
## Everything is static and deterministic: a recipe renders the same samples on
## every run (noise comes from a seeded RandomNumberGenerator).

enum Wave { SINE, SQUARE, TRIANGLE, SAW, NOISE }
enum Filter { LOWPASS, HIGHPASS, BANDPASS }

## Sample rate everything defaults to, Hz.
const DEFAULT_RATE := 32000
## The highest sample a normalised sound reaches: -1 dBFS.
const PEAK_LIMIT := 0.89
## Loudness a recipe is rendered at when it names neither "loudness_db" nor "peak".
const DEFAULT_LOUDNESS_DB := -24.0
## Window of the short-term loudness measure (the loudest RMS over any window
## this long), seconds.
const LOUDNESS_WINDOW := 0.05
## Fade at the end of every one-shot recipe, seconds, so none ends on a click.
const END_FADE := 0.008
## Material rendered past a crossfaded loop's end and faded into its start, seconds.
const LOOP_OVERLAP := 0.05
## Frames written after a loop's loop_end (see to_wav()).
const WRAP_GUARD := 8
## The 16-bit value to_wav() writes a sample of 1 as, unless told.
const FULL_SCALE := 32767.0
## Samples a wrapping filter runs over a buffer's end before its start, so it
## starts carrying what the end leaves.
const WARM := 4096
## Bump when a change here alters how recipes render: stale disk caches are
## then ignored (their file names carry the version).
const ENGINE_VERSION := 1

## Folder where stream() keeps rendered recipes between runs, e.g.
## "user://synth_cache". Empty (the default) keeps them in memory only.
static var disk_cache_dir: String = ""

static var _cache: Dictionary = {}


# --- buffers -------------------------------------------------------------------

## How many samples `seconds` hold at `rate`.
static func samples_for(seconds: float, rate: int = DEFAULT_RATE) -> int:
	return maxi(0, roundi(seconds * rate))


## `seconds` of silence.
static func silence(seconds: float, rate: int = DEFAULT_RATE) -> PackedFloat32Array:
	return _zeros(samples_for(seconds, rate))


## Every buffer in `parts` added together; as long as the longest.
static func mix(parts: Array) -> PackedFloat32Array:
	var n := 0
	for part: PackedFloat32Array in parts:
		n = maxi(n, part.size())
	var out := _zeros(n)
	for part: PackedFloat32Array in parts:
		for i in part.size():
			out[i] += part[i]
	return out


## Every buffer in `parts`, one after another.
static func concat(parts: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for part: PackedFloat32Array in parts:
		out.append_array(part)
	return out


## `buffer` after `seconds` of silence (a new buffer).
static func delay(buffer: PackedFloat32Array, seconds: float, rate: int = DEFAULT_RATE) -> PackedFloat32Array:
	var out := silence(seconds, rate)
	out.append_array(buffer)
	return out


## Multiplies `buffer` by `gain`, in place.
static func scale(buffer: PackedFloat32Array, gain: float) -> PackedFloat32Array:
	for i in buffer.size():
		buffer[i] *= gain
	return buffer


# --- sources -------------------------------------------------------------------

## `duration` seconds of `wave` (not NOISE) gliding from `from_hz` to `to_hz`
## (to_hz <= 0: a steady pitch), exponentially (an even musical slide) or
## linearly. The phase is accumulated sample by sample, so a glide never jumps.
## `harmonics` are the amplitudes of the 2nd, 3rd... partials relative to the
## fundamental (sines, skipped above 0.45 x rate). SQUARE and SAW are
## band-limited (PolyBLEP); `duty` is the square's high share. Sine, triangle
## and saw start at 0, so they need no attack to avoid a click. Peak about 1.
static func oscillator(duration: float, from_hz: float, to_hz: float = -1.0, wave: Wave = Wave.SINE,
		rate: int = DEFAULT_RATE, harmonics: PackedFloat32Array = PackedFloat32Array(),
		exponential_glide: bool = true, duty: float = 0.5) -> PackedFloat32Array:
	var n := samples_for(duration, rate)
	var out := _zeros(n)
	if n == 0:
		return out
	var f0 := maxf(from_hz, 0.001)
	var f1 := f0 if to_hz <= 0.0 else maxf(to_hz, 0.001)
	var ratio := pow(f1 / f0, 1.0 / float(n))
	var step := (f1 - f0) / float(n)
	var nyquist := rate * 0.45
	var width := clampf(duty, 0.01, 0.99)
	var f := f0
	var phase := 0.0
	for i in n:
		var dt := f / rate
		var s := 0.0
		match wave:
			Wave.SQUARE:
				s = 1.0 if phase < width else -1.0
				s += _poly_blep(phase, dt)
				s -= _poly_blep(fposmod(phase + 1.0 - width, 1.0), dt)
			Wave.TRIANGLE:
				s = 1.0 - 4.0 * absf(fposmod(phase + 0.75, 1.0) - 0.5)
			Wave.SAW:
				var shifted := fposmod(phase + 0.5, 1.0)
				s = 2.0 * shifted - 1.0 - _poly_blep(shifted, dt)
			_:
				s = sin(TAU * phase)
		for h in harmonics.size():
			var k := float(h + 2)
			if f * k < nyquist:
				s += harmonics[h] * sin(TAU * phase * k)
		out[i] = s
		phase += dt
		phase -= floorf(phase)
		f = f * ratio if exponential_glide else f + step
	return out


## `duration` seconds of seeded white noise (-1..1), optionally through a
## 2-pole low-pass whose cutoff sweeps `lowpass_from` -> `lowpass_to` Hz
## (lowpass_from 0: none; lowpass_to <= 0: no sweep) and a 1-pole high-pass at
## `highpass_hz` (0: none). The same seed gives the same noise.
static func noise(duration: float, rng_seed: int = 0, lowpass_from: float = 0.0, lowpass_to: float = -1.0,
		highpass_hz: float = 0.0, rate: int = DEFAULT_RATE) -> PackedFloat32Array:
	var n := samples_for(duration, rate)
	var out := _zeros(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var low_on := lowpass_from > 0.0
	var cutoff := lowpass_from
	var target := lowpass_from if lowpass_to <= 0.0 else lowpass_to
	var cutoff_step := pow(target / lowpass_from, 1.0 / float(maxi(n, 1))) if low_on else 1.0
	var k_hp := clampf(1.0 - exp(-TAU * highpass_hz / rate), 0.0, 1.0) if highpass_hz > 0.0 else 0.0
	var y1 := 0.0
	var y2 := 0.0
	var low := 0.0
	for i in n:
		var x := rng.randf_range(-1.0, 1.0)
		if low_on:
			var k := clampf(1.0 - exp(-TAU * cutoff / rate), 0.0, 1.0)
			cutoff *= cutoff_step
			y1 += k * (x - y1)
			y2 += k * (y1 - y2)
			x = y2
		if k_hp > 0.0:
			low += k_hp * (x - low)
			x -= low
		out[i] = x
	return out


## A loop of seeded noise between `low_hz` and `high_hz` (one-pole high- and
## low-pass) that wraps with no seam at all: both filters run round it twice,
## so its start already carries what its end leaves - no crossfade, and none of
## the dip in level a crossfade of noise leaves. Play it on a loop as is.
static func noise_bed(duration: float, rng_seed: int = 0, low_hz: float = 100.0, high_hz: float = 4000.0,
		rate: int = DEFAULT_RATE) -> PackedFloat32Array:
	var n := samples_for(duration, rate)
	var buffer := _zeros(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	for i in n:
		buffer[i] = rng.randf_range(-1.0, 1.0)
	var a_low := 1.0 - exp(-TAU * minf(low_hz, rate * 0.45) / rate)
	var a_high := 1.0 - exp(-TAU * minf(high_hz, rate * 0.45) / rate)
	var slow := 0.0
	var y := 0.0
	for pass_index in 2:
		for i in n:
			var x := buffer[i]
			slow += a_low * (x - slow)
			y += a_high * ((x - slow) - y)
			if pass_index == 1:
				buffer[i] = y
	return buffer


# --- envelopes (in place; each returns the buffer) ----------------------------

## A linear attack over `attack` seconds (0: none), then an exponential decay:
## `decay` is the inverse time constant, per second (0: held).
static func apply_attack_decay(buffer: PackedFloat32Array, attack: float, decay: float,
		rate: int = DEFAULT_RATE) -> PackedFloat32Array:
	var attack_n := float(maxi(1, samples_for(attack, rate)))
	var env := 1.0
	var env_step := exp(-decay / rate)
	for i in buffer.size():
		var a := 1.0 if attack <= 0.0 else minf(1.0, float(i) / attack_n)
		buffer[i] *= env * a
		env *= env_step
	return buffer


## Attack (s) up to 1, decay (s) down to `sustain` (0..1), held, and a release
## (s) down to 0 at the buffer's end.
static func apply_adsr(buffer: PackedFloat32Array, attack: float, decay: float, sustain: float, release: float,
		rate: int = DEFAULT_RATE) -> PackedFloat32Array:
	var n := buffer.size()
	var a_n := samples_for(attack, rate)
	var d_n := samples_for(decay, rate)
	var r_n := mini(samples_for(release, rate), n)
	var release_start := n - r_n
	for i in n:
		var g := sustain
		if i < a_n:
			g = float(i) / float(a_n)
		elif i < a_n + d_n:
			g = lerpf(1.0, sustain, float(i - a_n) / float(d_n))
		if r_n > 0 and i >= release_start:
			g *= float(n - 1 - i) / float(r_n)
		buffer[i] *= g
	return buffer


## Quarter-sine fades in over `fade_in` and out over `fade_out` seconds
## (smooth curves, so neither end clicks).
static func apply_fades(buffer: PackedFloat32Array, fade_in: float, fade_out: float,
		rate: int = DEFAULT_RATE) -> PackedFloat32Array:
	var n := buffer.size()
	var na := samples_for(fade_in, rate)
	var nr := samples_for(fade_out, rate)
	for i in mini(na, n):
		buffer[i] *= sin(PI * 0.5 * float(i) / float(na))
	for k in mini(nr, n):
		buffer[n - 1 - k] *= sin(PI * 0.5 * float(k) / float(nr))
	return buffer


## Amplitude flutter of `depth` (0..1) at `rate_hz`, starting at full level. A
## loop stays seamless when rate_hz x its length is a whole number.
static func apply_tremolo(buffer: PackedFloat32Array, rate_hz: float, depth: float,
		rate: int = DEFAULT_RATE) -> PackedFloat32Array:
	for i in buffer.size():
		buffer[i] *= 1.0 - depth * (0.5 - 0.5 * cos(TAU * rate_hz * float(i) / rate))
	return buffer


## A rising envelope, t^`power` over the whole buffer, smoothed to 0 over its
## last `tail` share (a wind-up, a charge).
static func apply_swell(buffer: PackedFloat32Array, power: float = 2.0, tail: float = 0.1) -> PackedFloat32Array:
	var n := buffer.size()
	for i in n:
		var t := float(i) / float(maxi(n, 1))
		buffer[i] *= pow(t, power) * (1.0 - smoothstep(1.0 - tail, 1.0, t))
	return buffer


# --- effects -------------------------------------------------------------------

## `buffer` followed by `taps` repeats `delay_seconds` apart, each `feedback`
## times the one before and a little darker (`damping`: one-pole smoothing,
## 0..1, lower is darker). A cheap sense of space for chimes. A new buffer.
static func echo(buffer: PackedFloat32Array, delay_seconds: float, feedback: float = 0.3, taps: int = 3,
		damping: float = 0.35, rate: int = DEFAULT_RATE) -> PackedFloat32Array:
	var d := samples_for(delay_seconds, rate)
	var out := _zeros(buffer.size() + d * taps)
	for i in buffer.size():
		out[i] = buffer[i]
	var tap := buffer.duplicate()
	var gain := 1.0
	for t in range(1, taps + 1):
		gain *= feedback
		var y := 0.0
		for i in tap.size():
			y += damping * (tap[i] - y)
			tap[i] = y
			out[i + d * t] += y * gain
	return out


## Rounds off whatever rises past `knee`, smoothly (tanh), so nothing goes over
## `ceiling`; below the knee the signal is untouched. In place.
static func soft_limit(buffer: PackedFloat32Array, knee: float = 0.6, ceiling: float = PEAK_LIMIT) -> PackedFloat32Array:
	var room := maxf(ceiling - knee, 0.0001)
	for i in buffer.size():
		var v := buffer[i]
		var a := absf(v)
		if a > knee:
			buffer[i] = signf(v) * (knee + room * tanh((a - knee) / room))
	return buffer


# --- filters (in place; each returns the buffer) ------------------------------
# `wrap` first runs a filter over the buffer's last WARM samples, so its state
# at the start carries what the end leaves: what a loop needs to have no seam.

## One-pole low-pass at `cutoff_hz`, `passes` times (6 dB/octave each).
static func lowpass(buffer: PackedFloat32Array, cutoff_hz: float, rate: int = DEFAULT_RATE, passes: int = 1,
		wrap: bool = false) -> PackedFloat32Array:
	var a := 1.0 - exp(-TAU * minf(cutoff_hz, rate * 0.45) / rate)
	var n := buffer.size()
	for _pass in passes:
		var y := 0.0
		if wrap:
			for i in range(n - mini(WARM, n), n):
				y += a * (buffer[i] - y)
		for i in n:
			y += a * (buffer[i] - y)
			buffer[i] = y
	return buffer


## One-pole high-pass at `cutoff_hz`.
static func highpass(buffer: PackedFloat32Array, cutoff_hz: float, rate: int = DEFAULT_RATE,
		wrap: bool = false) -> PackedFloat32Array:
	var a := 1.0 - exp(-TAU * minf(cutoff_hz, rate * 0.45) / rate)
	var n := buffer.size()
	var y := 0.0
	if wrap:
		for i in range(n - mini(WARM, n), n):
			y += a * (buffer[i] - y)
	for i in n:
		var x := buffer[i]
		y += a * (x - y)
		buffer[i] = x - y
	return buffer


## RBJ biquad: LOWPASS or HIGHPASS (Butterworth at the default q) or BANDPASS
## (0 dB at its centre `hz`, `q` sharp).
static func biquad(buffer: PackedFloat32Array, type: Filter, hz: float, q: float = 0.7071,
		rate: int = DEFAULT_RATE, wrap: bool = false) -> PackedFloat32Array:
	var w0 := TAU * clampf(hz, 1.0, rate * 0.45) / rate
	var alpha := sin(w0) / (2.0 * maxf(q, 0.01))
	var c := cos(w0)
	var a0 := 1.0 + alpha
	var b0 := (1.0 - c) / (2.0 * a0)
	var b1 := (1.0 - c) / a0
	var b2 := b0
	if type == Filter.HIGHPASS:
		b0 = (1.0 + c) / (2.0 * a0)
		b1 = -(1.0 + c) / a0
		b2 = b0
	elif type == Filter.BANDPASS:
		b0 = alpha / a0
		b1 = 0.0
		b2 = -b0
	var a1 := -2.0 * c / a0
	var a2 := (1.0 - alpha) / a0
	var n := buffer.size()
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	if wrap:
		for i in range(n - mini(WARM, n), n):
			var x := buffer[i]
			var y := b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
			x2 = x1
			x1 = x
			y2 = y1
			y1 = y
	for i in n:
		var x := buffer[i]
		var y := b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		buffer[i] = y
	return buffer


## Topology-preserving state-variable filter (stable however high it is
## tuned and while it moves): LOWPASS, HIGHPASS or BANDPASS (0 dB at the
## centre), its cutoff sweeping exponentially from `from_hz` to `to_hz` over the
## buffer (to_hz <= 0: fixed) - a whoosh, a wah, a voice's moving resonance.
static func svf(buffer: PackedFloat32Array, type: Filter, from_hz: float, to_hz: float = -1.0, q: float = 0.7071,
		rate: int = DEFAULT_RATE, wrap: bool = false) -> PackedFloat32Array:
	var n := buffer.size()
	if n == 0:
		return buffer
	var top := rate * 0.45
	var f0 := clampf(from_hz, 1.0, top)
	var f1 := f0 if to_hz <= 0.0 else clampf(to_hz, 1.0, top)
	var ratio := f1 / f0
	var k := 1.0 / maxf(q, 0.01)
	var ic1 := 0.0
	var ic2 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var a3 := 0.0
	if wrap:
		var g_end := tan(PI * f1 / rate)
		a1 = 1.0 / (1.0 + g_end * (g_end + k))
		a2 = g_end * a1
		a3 = g_end * a2
		for i in range(n - mini(WARM, n), n):
			var v3 := buffer[i] - ic2
			var v1 := a1 * ic1 + a2 * v3
			var v2 := ic2 + a2 * ic1 + a3 * v3
			ic1 = 2.0 * v1 - ic1
			ic2 = 2.0 * v2 - ic2
	for i in n:
		if (i & 31) == 0:
			var g := tan(PI * f0 * pow(ratio, float(i) / float(n)) / rate)
			a1 = 1.0 / (1.0 + g * (g + k))
			a2 = g * a1
			a3 = g * a2
		var x := buffer[i]
		var v3 := x - ic2
		var v1 := a1 * ic1 + a2 * v3
		var v2 := ic2 + a2 * ic1 + a3 * v3
		ic1 = 2.0 * v1 - ic1
		ic2 = 2.0 * v2 - ic2
		match type:
			Filter.LOWPASS:
				buffer[i] = v2
			Filter.HIGHPASS:
				buffer[i] = x - k * v1 - v2
			_:
				buffer[i] = k * v1
	return buffer


# --- loudness ------------------------------------------------------------------

## The largest absolute sample.
static func peak(buffer: PackedFloat32Array) -> float:
	var top := 0.0
	for v in buffer:
		top = maxf(top, absf(v))
	return top


## Short-term loudness: the loudest RMS over any `window_seconds` window
## (the whole buffer when it is shorter). Linear.
static func short_term_rms(buffer: PackedFloat32Array, rate: int = DEFAULT_RATE,
		window_seconds: float = LOUDNESS_WINDOW) -> float:
	var window := maxi(1, mini(samples_for(window_seconds, rate), buffer.size()))
	var acc := 0.0
	var best := 0.0
	for i in buffer.size():
		acc += buffer[i] * buffer[i]
		if i >= window:
			acc -= buffer[i - window] * buffer[i - window]
		if i >= window - 1:
			best = maxf(best, acc / window)
	return sqrt(maxf(best, 0.0))


## short_term_rms() in dBFS.
static func loudness_db(buffer: PackedFloat32Array, rate: int = DEFAULT_RATE) -> float:
	return linear_to_db(maxf(short_term_rms(buffer, rate), 0.000001))


## Scales `buffer` so its peak is `target`. Returns the gain applied.
static func normalize_peak(buffer: PackedFloat32Array, target: float = PEAK_LIMIT) -> float:
	var top := peak(buffer)
	if top <= 0.0:
		return 1.0
	var gain := target / top
	scale(buffer, gain)
	return gain


## Scales `buffer` to a short-term loudness of `target_db`, but never so far
## that its peak passes `peak_limit`: the mix is set by one loudness per sound
## instead of by volume offsets scattered over call sites. Returns the gain.
static func normalize_loudness(buffer: PackedFloat32Array, target_db: float = DEFAULT_LOUDNESS_DB,
		peak_limit: float = PEAK_LIMIT, rate: int = DEFAULT_RATE) -> float:
	var rms := short_term_rms(buffer, rate)
	if rms <= 0.0:
		return 1.0
	var gain := db_to_linear(target_db) / rms
	gain = minf(gain, peak_limit / maxf(peak(buffer), 0.000001))
	scale(buffer, gain)
	return gain


## Fades the last `seconds` linearly to 0 (a one-shot never ends on a click).
static func fade_tail(buffer: PackedFloat32Array, seconds: float = END_FADE,
		rate: int = DEFAULT_RATE) -> PackedFloat32Array:
	var n := buffer.size()
	var fade := mini(samples_for(seconds, rate), n)
	for k in fade:
		buffer[n - 1 - k] *= float(k) / float(fade)
	return buffer


# --- loops ---------------------------------------------------------------------

## `buffer` cut to `loop_samples`, with the material past the loop point
## crossfaded into its start over `fade_samples` (-1: all there is, up to the
## loop's length), so the end flows into the beginning without a click. Render
## a little more than the loop (LOOP_OVERLAP) for it to work with.
## `equal_power` keeps uncorrelated material (noise) from dipping mid-fade;
## linear suits material in phase with itself. A new buffer.
static func make_loop(buffer: PackedFloat32Array, loop_samples: int, fade_samples: int = -1,
		equal_power: bool = false) -> PackedFloat32Array:
	var loop_n := clampi(loop_samples, 0, buffer.size())
	var out := buffer.slice(0, loop_n)
	var fade := mini(buffer.size() - loop_n, loop_n)
	if fade_samples >= 0:
		fade = mini(fade, fade_samples)
	for i in fade:
		var t := float(i) / float(fade)
		var w_in := t
		var w_out := 1.0 - t
		if equal_power:
			w_in = sin(t * PI * 0.5)
			w_out = cos(t * PI * 0.5)
		out[i] = buffer[i] * w_in + buffer[loop_n + i] * w_out
	return out


## The first `loop_samples` of `buffer`, with everything after them added back
## from the start, as the loop's next pass would hear it: for loops of separate
## events (notes, drops) whose tails run past the loop's end. A new buffer.
static func wrap_tail(buffer: PackedFloat32Array, loop_samples: int) -> PackedFloat32Array:
	var loop_n := maxi(loop_samples, 1)
	var out := _zeros(loop_n)
	for i in buffer.size():
		out[i % loop_n] += buffer[i]
	return out


# --- streams -------------------------------------------------------------------

## `samples` as a 16-bit AudioStreamWAV (read as left/right interleaved when
## `stereo`). A `loop` plays all of it over and over in `loop_mode`:
## LOOP_FORWARD, or LOOP_PINGPONG (forward, then back, then forward...: noise
## played backwards is still noise, so a noise bed loops this way with no seam
## and no crossfade to dip its level) or LOOP_BACKWARD. With `guard`,
## WRAP_GUARD frames follow loop_end, because playback reads a frame past
## loop_end as it wraps or turns - without the guard that frame is whatever
## lies after the data, and every wrap can click: the loop's first frames for
## a forward or backward loop, its last ones mirrored for a ping-pong.
## `full_scale` is what a sample of 1 is written as (32767, 0 dBFS): a bank of
## sounds moving onto WimiSynth passes the scale it wrote at, and every sample
## stays as it was.
static func to_wav(samples: PackedFloat32Array, rate: int = DEFAULT_RATE, loop: bool = false, stereo: bool = false,
		guard: bool = true, loop_mode: AudioStreamWAV.LoopMode = AudioStreamWAV.LOOP_FORWARD,
		full_scale: float = FULL_SCALE) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * full_scale))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = stereo
	if loop and loop_mode != AudioStreamWAV.LOOP_DISABLED:
		var frames: int = (samples.size() >> 1) if stereo else samples.size()
		wav.loop_mode = loop_mode
		wav.loop_begin = 0
		wav.loop_end = frames
		if guard and frames > 0:
			var frame_bytes := 4 if stereo else 2
			var count := mini(WRAP_GUARD, frames)
			if loop_mode == AudioStreamWAV.LOOP_PINGPONG:
				for k in count:
					var at := (frames - 1 - k) * frame_bytes
					data.append_array(data.slice(at, at + frame_bytes))
			else:
				data.append_array(data.slice(0, count * frame_bytes))
	wav.data = data
	return wav


## The samples of a 16-bit `stream` (interleaved when stereo), -1..1. With
## `loop_only`, a looping stream stops at its loop_end (no wrap guard).
static func decode_wav(stream: AudioStreamWAV, loop_only: bool = true) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if stream == null or stream.format != AudioStreamWAV.FORMAT_16_BITS:
		return out
	var data := stream.data
	var count := data.size() >> 1
	if loop_only and stream.loop_mode != AudioStreamWAV.LOOP_DISABLED and stream.loop_end > 0:
		count = mini(count, stream.loop_end * (2 if stream.stereo else 1))
	out.resize(count)
	for i in count:
		out[i] = data.decode_s16(i * 2) / 32767.0
	return out


## Level table of a 16-bit stream: {"peak_db", "loudness_db" (short-term RMS),
## "clipped" (samples at full scale), "seconds", "loops"}.
static func analyze(stream: AudioStreamWAV) -> Dictionary:
	var samples := decode_wav(stream)
	var clipped := 0
	for v in samples:
		if absf(v) >= 0.999:
			clipped += 1
	var channels := 2 if stream.stereo else 1
	return {
		"peak_db": linear_to_db(maxf(peak(samples), 0.000001)),
		"loudness_db": linear_to_db(maxf(short_term_rms(samples, stream.mix_rate * channels), 0.000001)),
		"clipped": clipped,
		"seconds": float(samples.size()) / float(channels * stream.mix_rate),
		"loops": stream.loop_mode != AudioStreamWAV.LOOP_DISABLED,
	}


## Renders every recipe in `recipes` (name -> recipe) to `<dir>/<name>.wav`
## (no wrap guard, so a loop's file is exactly one loop). Returns one row per
## sound, sorted by name: analyze() plus "name", "path" and "error".
static func export_wavs(recipes: Dictionary, dir: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	# StringNames sort by address, not by text: sort the names as Strings.
	var keys_by_name: Dictionary = {}
	for key: Variant in recipes:
		keys_by_name[str(key)] = key
	var names: Array[String] = []
	names.assign(keys_by_name.keys())
	names.sort()
	for sound in names:
		var recipe := recipe_dict(recipes[keys_by_name[sound]])
		var wav := to_wav(render(recipe), int(recipe.get("rate", DEFAULT_RATE)), is_loop(recipe), false, false)
		var path := dir.path_join(sound.validate_filename() + ".wav")
		var row := analyze(wav)
		row["name"] = sound
		row["path"] = path
		row["error"] = wav.save_to_wav(path)
		rows.append(row)
	return rows


# --- recipes -------------------------------------------------------------------

## `recipe` (a Dictionary or a WimiSynthRecipe) as a Dictionary; {} otherwise.
static func recipe_dict(recipe: Variant) -> Dictionary:
	if recipe is Dictionary:
		return recipe
	if recipe is WimiSynthRecipe:
		return (recipe as WimiSynthRecipe).to_dict()
	return {}


## Whether a recipe loops (has a "loop" length).
static func is_loop(recipe: Dictionary) -> bool:
	return float(recipe.get("loop", 0.0)) > 0.0


## A short id of a recipe's contents: equal recipes share it.
static func fingerprint(recipe: Variant) -> String:
	return JSON.stringify(recipe_dict(recipe), "", true).md5_text().left(12)


## Renders `recipe` (Dictionary or WimiSynthRecipe) into mono samples: every
## layer rendered and mixed, the whole-sound filters, tremolo and echo, the
## loop made (or the tail faded), then normalised to its loudness. See the
## README for the keys.
static func render(recipe: Variant) -> PackedFloat32Array:
	var r := recipe_dict(recipe)
	var rate: int = int(r.get("rate", DEFAULT_RATE))
	var loop_seconds: float = float(r.get("loop", 0.0))
	var looping := loop_seconds > 0.0
	var wrap := looping and str(r.get("loop_mode", "crossfade")) == "wrap"
	var default_length: float = float(r.get("length", loop_seconds + LOOP_OVERLAP if looping else 0.25))
	var default_attack := 0.0 if looping and not wrap else 0.004
	var base_seed: int = int(r.get("seed", 1))
	var parts: Array[PackedFloat32Array] = []
	var layers: Array = r.get("layers", [])
	for index in layers.size():
		var layer: Dictionary = layers[index]
		var layer_seed := base_seed * 7919 + index * 104729
		var notes := _floats(layer.get("notes", []))
		if notes.is_empty():
			parts.append(render_layer(layer, rate, layer_seed, default_length, default_attack))
			continue
		var step: float = float(layer.get("step", 0.1))
		var start: float = float(layer.get("at", 0.0))
		for j in notes.size():
			var note := layer.duplicate()
			note.erase("notes")
			note["freq"] = notes[j]
			note["at"] = start + step * j
			parts.append(render_layer(note, rate, layer_seed + j, default_length, default_attack))
	var out := mix(parts)
	_apply_filters(out, r, rate, true)
	if r.has("tremolo"):
		var t := _floats(r["tremolo"])
		if t.size() >= 2:
			apply_tremolo(out, t[0], t[1], rate)
	if r.has("echo"):
		out = _apply_echo(out, r["echo"], rate)
	if looping:
		var loop_n := samples_for(loop_seconds, rate)
		if wrap:
			out = wrap_tail(out, loop_n)
		else:
			var fade_n := samples_for(float(r.get("loop_fade", LOOP_OVERLAP)), rate)
			out = make_loop(out, loop_n, fade_n, bool(r.get("loop_equal_power", false)))
	else:
		fade_tail(out, END_FADE, rate)
	if bool(r.get("normalize", true)):
		var limit: float = float(r.get("peak", PEAK_LIMIT))
		if r.has("loudness_db") or not r.has("peak"):
			normalize_loudness(out, float(r.get("loudness_db", DEFAULT_LOUDNESS_DB)), limit, rate)
		else:
			normalize_peak(out, limit)
	return out


## One recipe layer (see the README), `default_length` seconds unless it says,
## with noise seeded by `layer_seed` unless it names a "seed".
static func render_layer(layer: Dictionary, rate: int = DEFAULT_RATE, layer_seed: int = 0,
		default_length: float = 0.25, default_attack: float = 0.004) -> PackedFloat32Array:
	var length: float = float(layer.get("length", default_length))
	var wave := _wave_of(layer.get("wave", "sine"))
	var buffer: PackedFloat32Array
	if wave == Wave.NOISE:
		var lp := _floats(layer.get("lowpass", 0.0))
		buffer = noise(length, int(layer.get("seed", layer_seed)), lp[0] if lp.size() > 0 else 0.0,
			lp[1] if lp.size() > 1 else -1.0, float(layer.get("highpass", 0.0)), rate)
		_apply_filters(buffer, layer, rate, false)
	else:
		var freq := _floats(layer.get("freq", 440.0))
		if freq.is_empty():
			freq.append(440.0)
		buffer = oscillator(length, freq[0], freq[1] if freq.size() > 1 else -1.0, wave, rate,
			_floats(layer.get("harmonics", [])), str(layer.get("glide", "exp")) != "linear",
			float(layer.get("duty", 0.5)))
		_apply_filters(buffer, layer, rate, true)
	var adsr := _floats(layer.get("adsr", []))
	if adsr.size() >= 4:
		apply_adsr(buffer, adsr[0], adsr[1], adsr[2], adsr[3], rate)
	else:
		apply_attack_decay(buffer, float(layer.get("attack", default_attack)), float(layer.get("decay", 0.0)), rate)
	var tremolo := _floats(layer.get("tremolo", []))
	if tremolo.size() >= 2:
		apply_tremolo(buffer, tremolo[0], tremolo[1], rate)
	if layer.has("swell"):
		apply_swell(buffer, float(layer["swell"]))
	scale(buffer, float(layer.get("volume", 0.5)))
	if layer.has("echo"):
		buffer = _apply_echo(buffer, layer["echo"], rate)
	var at: float = float(layer.get("at", 0.0))
	if at > 0.0:
		buffer = delay(buffer, at, rate)
	return buffer


## The rendered stream of `recipe`, from memory, the disk cache (when
## disk_cache_dir is set) or freshly made. `key` names it in the disk cache:
## a new render of a key replaces that key's older files there.
static func stream(recipe: Variant, key: String = "") -> AudioStreamWAV:
	var r := recipe_dict(recipe)
	var label := key.validate_filename()
	var cache_key := fingerprint(r) if label == "" else "%s__%s" % [label, fingerprint(r)]
	var cached: AudioStreamWAV = _cache.get(cache_key)
	if cached != null:
		return cached
	var made: AudioStreamWAV = null
	var path := ""
	if disk_cache_dir != "":
		path = disk_cache_dir.path_join("%s_v%d.res" % [cache_key, ENGINE_VERSION])
		if ResourceLoader.exists(path):
			made = ResourceLoader.load(path, "AudioStreamWAV", ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamWAV
	if made == null:
		made = to_wav(render(r), int(r.get("rate", DEFAULT_RATE)), is_loop(r))
		if path != "":
			_save_cached(made, path, label)
	_cache[cache_key] = made
	return made


## Forgets every stream rendered so far (in memory).
static func clear_cache() -> void:
	_cache.clear()


## Deletes every cached render in disk_cache_dir.
static func clear_disk_cache() -> void:
	if disk_cache_dir == "":
		return
	for file in DirAccess.get_files_at(disk_cache_dir):
		if file.ends_with(".res"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(disk_cache_dir.path_join(file)))


# --- internals -----------------------------------------------------------------

static func _zeros(count: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(maxi(count, 0))
	out.fill(0.0)
	return out


static func _poly_blep(t: float, dt: float) -> float:
	if dt <= 0.0:
		return 0.0
	if t < dt:
		var x := t / dt
		return x + x - x * x - 1.0
	if t > 1.0 - dt:
		var x := (t - 1.0) / dt
		return x * x + x + x + 1.0
	return 0.0


static func _wave_of(value: Variant) -> Wave:
	if typeof(value) == TYPE_INT:
		match int(value):
			Wave.SQUARE:
				return Wave.SQUARE
			Wave.TRIANGLE:
				return Wave.TRIANGLE
			Wave.SAW:
				return Wave.SAW
			Wave.NOISE:
				return Wave.NOISE
		return Wave.SINE
	match str(value).to_lower():
		"square", "pulse":
			return Wave.SQUARE
		"triangle", "tri":
			return Wave.TRIANGLE
		"saw", "sawtooth":
			return Wave.SAW
		"noise":
			return Wave.NOISE
	return Wave.SINE


## A number or a list of numbers as floats.
static func _floats(value: Variant) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	match typeof(value):
		TYPE_INT, TYPE_FLOAT:
			out.append(float(value))
		TYPE_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY:
			for item: Variant in value:
				out.append(float(item))
	return out


## The "lowpass", "highpass" and "bandpass" keys of `spec` applied to
## `buffer`. A single cutoff is a biquad; a [from, to] pair sweeps an SVF.
## Bandpass is [hz, q] or [from, to, q]. `simple` false skips low/high-pass
## (a noise layer applies those as it is made).
static func _apply_filters(buffer: PackedFloat32Array, spec: Dictionary, rate: int, simple: bool) -> void:
	if simple and spec.has("lowpass"):
		var lp := _floats(spec["lowpass"])
		if lp.size() >= 2 and lp[0] != lp[1]:
			svf(buffer, Filter.LOWPASS, lp[0], lp[1], 0.7071, rate)
		elif lp.size() >= 1:
			biquad(buffer, Filter.LOWPASS, lp[0], 0.7071, rate)
	if simple and spec.has("highpass"):
		var hp := _floats(spec["highpass"])
		if hp.size() >= 1:
			biquad(buffer, Filter.HIGHPASS, hp[0], 0.7071, rate)
	if spec.has("bandpass"):
		var bp := _floats(spec["bandpass"])
		if bp.size() >= 3:
			svf(buffer, Filter.BANDPASS, bp[0], bp[1], bp[2], rate)
		elif bp.size() == 2:
			svf(buffer, Filter.BANDPASS, bp[0], -1.0, bp[1], rate)
		elif bp.size() == 1:
			svf(buffer, Filter.BANDPASS, bp[0], -1.0, 0.7071, rate)


## An "echo" spec - {"delay", "feedback", "taps", "damping"} or
## [delay, feedback, taps] - applied to `buffer`.
static func _apply_echo(buffer: PackedFloat32Array, spec: Variant, rate: int) -> PackedFloat32Array:
	var delay_s := 0.08
	var feedback := 0.3
	var taps := 3
	var damping := 0.35
	if spec is Dictionary:
		var e: Dictionary = spec
		delay_s = float(e.get("delay", delay_s))
		feedback = float(e.get("feedback", feedback))
		taps = int(e.get("taps", taps))
		damping = float(e.get("damping", damping))
	else:
		var values := _floats(spec)
		if values.size() >= 1:
			delay_s = values[0]
		if values.size() >= 2:
			feedback = values[1]
		if values.size() >= 3:
			taps = int(values[2])
	return echo(buffer, delay_s, feedback, taps, damping, rate)


## Saves a render to the disk cache, first deleting older renders of the same
## `label` (a recipe that changed, or an older ENGINE_VERSION).
static func _save_cached(made: AudioStreamWAV, path: String, label: String) -> void:
	var dir := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	if label != "":
		for file in DirAccess.get_files_at(dir):
			if file.begins_with(label + "__") and file != path.get_file():
				DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(file)))
	ResourceSaver.save(made, path)
