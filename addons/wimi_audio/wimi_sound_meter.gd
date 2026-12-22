class_name WimiSoundMeter
extends RefCounted
## Measures sounds for whoever can't hear them: length, peak, loudness, where the
## energy sits, the ends, a loop's seam, and whether one sound speaks over what plays
## along with it. For a game's test of its sounds as a set, and for a table printed
## while they are made; ears still have the last word.
##
##   var bell := WimiSoundMeter.measure(load("res://assets/sfx/bell.wav"))
##   check(bell["clipped"] == 0 and bell["end"] < 0.001)
##   # The bell rings over the crash that may play at any moment of it, by 4 dB or more:
##   check(WimiSoundMeter.over(bell["clear"], crash["clear"]) >= 4.0)
##   print(WimiSoundMeter.table({"bell": bell, "crash": crash}))

## Where the ear is sharpest and speech lives: a call to the player has to win here.
const CLEAR_LOW := 1000.0
const CLEAR_HIGH := 4000.0
## What a laptop or a phone gives back starts about here.
const SMALL_SPEAKER := 200.0
## Levels are taken over this many seconds, one every STEP.
const WINDOW := 0.05
const STEP := 0.025
## In over(): nothing ties the two sounds together, so the worst moment is taken.
const ANY := INF
const NOTHING := -120.0
const FFT := 2048


## A stream's samples as heard with both ears together: one channel.
static func mono(stream: AudioStreamWAV) -> PackedFloat32Array:
	var all := WimiSynth.decode_wav(stream)
	if not stream.stereo:
		return all
	var out := PackedFloat32Array()
	out.resize(all.size() >> 1)
	for i in out.size():
		out[i] = (all[i * 2] + all[i * 2 + 1]) * 0.5
	return out


static func db(linear: float) -> float:
	return linear_to_db(maxf(linear, 0.000001))


## Everything about one 16-bit sound. WimiSynth.analyze()'s "seconds", "peak_db",
## "loudness_db", "clipped" and "loops", and:
## - "rms_db": all of it; "clear_db": the loudest moment between 1 and 4 kHz;
##   "small_db": the same over 200 Hz, what small speakers give back;
## - "levels", "clear" and "small": levels() of the whole sound and of those two bands;
## - "centroid": the balance point of its spectrum, in Hz; "dc": its offset;
## - "start" and "end": the first sample, and the largest of the last millisecond (a
##   one-shot that starts or ends far from 0 clicks);
## - "seam": a loop's step from its last sample to its first, over its usual step (far
##   above 1 clicks each time round).
static func measure(stream: AudioStreamWAV) -> Dictionary:
	var out := WimiSynth.analyze(stream)
	var m := mono(stream)
	if m.is_empty():
		push_error("WimiSoundMeter: an empty sound, or not a 16-bit one")
		return {}
	var rate := stream.mix_rate
	var sum := 0.0
	var power := 0.0
	var steps := 0.0
	for i in m.size():
		sum += m[i]
		power += m[i] * m[i]
		if i > 0:
			steps += absf(m[i] - m[i - 1])
	var n := float(m.size())
	out["rms_db"] = db(sqrt(power / n))
	out["dc"] = sum / n
	out["levels"] = levels(m, rate)
	out["clear"] = levels(clear_band(m, rate), rate)
	out["clear_db"] = db(top(out["clear"]))
	out["small"] = levels(WimiSynth.biquad(m.duplicate(), WimiSynth.Filter.HIGHPASS, SMALL_SPEAKER, 0.7071, rate), rate)
	out["small_db"] = db(top(out["small"]))
	out["centroid"] = centroid(m, rate)
	out["start"] = absf(m[0])
	out["end"] = WimiSynth.peak(m.slice(maxi(0, m.size() - maxi(1, int(rate / 1000.0)))))
	out["seam"] = absf(m[0] - m[m.size() - 1]) / maxf(steps / n, 0.000001)
	return out


## Many sounds at once, on every core: name -> AudioStreamWAV in, name -> measure() out.
static func measure_all(streams: Dictionary) -> Dictionary:
	var names := streams.keys()
	var made: Array[Dictionary] = []
	made.resize(names.size())
	var one := func(index: int) -> void: made[index] = measure(streams[names[index]] as AudioStreamWAV)
	if not names.is_empty():
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, names.size()))
	var out := {}
	for i in names.size():
		out[names[i]] = made[i]
	return out


## What of `m` lies between 1 and 4 kHz (24 dB an octave each side). A new buffer.
static func clear_band(m: PackedFloat32Array, rate: int) -> PackedFloat32Array:
	var out := m.duplicate()
	for _pass in 2:
		WimiSynth.biquad(out, WimiSynth.Filter.HIGHPASS, CLEAR_LOW, 0.7071, rate)
		WimiSynth.biquad(out, WimiSynth.Filter.LOWPASS, CLEAR_HIGH, 0.7071, rate)
	return out


## RMS of every WINDOW of `m`, a new one each STEP.
static func levels(m: PackedFloat32Array, rate: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var window := maxi(2, int(rate * WINDOW))
	var at := 0
	while at == 0 or at + window <= m.size() + (window >> 1):
		var sum := 0.0
		for i in range(at, mini(at + window, m.size())):
			sum += m[i] * m[i]
		out.append(sqrt(sum / window))
		at += (window >> 1)
	return out


static func top(values: PackedFloat32Array) -> float:
	var out := 0.0
	for v in values:
		out = maxf(out, v)
	return out


## By how much (dB) `call` speaks over `other` played along with it: the call's best
## moment against what is there right then. Both are levels(), of the band that counts
## ("clear" for a call to the player). `other_db`: how much louder or softer the game
## plays the other. `at`: seconds from the call's start to the other's, below 0 when the
## other came first; ANY: the other's loudest moment, whenever that is. `bed`: the
## loudest level of what always plays under both (an ambience), linear.
static func over(call: PackedFloat32Array, other: PackedFloat32Array, other_db: float = 0.0, at: float = ANY, bed: float = 0.0) -> float:
	var gain := db_to_linear(other_db)
	var worst := top(other) * gain
	var best := NOTHING
	for k in call.size():
		var there := worst
		if at != ANY:
			var o := k - roundi(at / STEP)
			there = maxf(_at(other, o), _at(other, o + 1)) * gain
		best = maxf(best, db(call[k]) - db(sqrt(there * there + bed * bed)))
	return best


## A cue made of several sounds, each at its own second: by how much (dB) each stands
## over all the others together, somewhere in the loud part of it (6 dB under its top at
## most). `parts`: [name, seconds, levels()] each; name -> dB comes back.
static func apart(parts: Array[Array]) -> Dictionary:
	var out: Dictionary = {}
	for part in parts:
		var own: PackedFloat32Array = part[2]
		var loud := top(own) * 0.5
		var best := NOTHING
		for k in own.size():
			if own[k] < loud:
				continue
			var there := 0.0
			for other in parts:
				if not is_same(other, part):
					var theirs := _at(other[2], k + roundi((float(part[1]) - float(other[1])) / STEP))
					there += theirs * theirs
			best = maxf(best, db(own[k]) - db(sqrt(there)))
		out[part[0]] = best
	return out


## Rows of measure() (by name) as text, for a tool to print.
static func table(measured: Dictionary) -> String:
	var lines := PackedStringArray(["%-16s %5s %6s %6s %6s %7s %7s %6s %4s %7s %7s %7s %5s" % ["sound", "s", "peak", "loud", "rms",
		">200 Hz", "1-4 kHz", "centre", "clip", "dc", "start", "end", "seam"]])
	for key: Variant in measured:
		var r: Dictionary = measured[key]
		if r.is_empty():
			lines.append("%-16s can't be read" % key)
			continue
		lines.append("%-16s %5.2f %6.1f %6.1f %6.1f %7.1f %7.1f %6.0f %4d %7.4f %7.4f %7.4f %5s" % [key, r["seconds"], r["peak_db"], r["loudness_db"],
			r["rms_db"], r["small_db"], r["clear_db"], r["centroid"], r["clipped"], r["dc"], r["start"], r["end"], "%.1f" % r["seam"] if r["loops"] else "-"])
	return "\n".join(lines)


## The balance point of the sound's spectrum (Hz), all its 2048-sample frames together,
## the loud ones counting most.
static func centroid(m: PackedFloat32Array, rate: int) -> float:
	var weight := 0.0
	var total := 0.0
	var at := 0
	while at < m.size():
		var re := PackedFloat32Array()
		var im := PackedFloat32Array()
		re.resize(FFT)
		im.resize(FFT)
		im.fill(0.0)
		for i in FFT:
			re[i] = (m[at + i] if at + i < m.size() else 0.0) * (0.5 - 0.5 * cos(TAU * i / FFT))
		_fft(re, im)
		for k in FFT >> 1:
			var p := re[k] * re[k] + im[k] * im[k]
			weight += p * k * rate / FFT
			total += p
		at += FFT
	return weight / maxf(total, 1e-12)


static func _fft(re: PackedFloat32Array, im: PackedFloat32Array) -> void:
	var n := re.size()
	var j := 0
	for i in range(1, n):
		var bit := n >> 1
		while j & bit:
			j ^= bit
			bit >>= 1
		j ^= bit
		if i < j:
			var t := re[i]
			re[i] = re[j]
			re[j] = t
			t = im[i]
			im[i] = im[j]
			im[j] = t
	var span := 2
	while span <= n:
		var wr := cos(-TAU / span)
		var wi := sin(-TAU / span)
		var half := span >> 1
		for start in range(0, n, span):
			var cr := 1.0
			var ci := 0.0
			for k in half:
				var a := start + k
				var b := a + half
				var xr := re[b] * cr - im[b] * ci
				var xi := re[b] * ci + im[b] * cr
				re[b] = re[a] - xr
				im[b] = im[a] - xi
				re[a] += xr
				im[a] += xi
				var next := cr * wr - ci * wi
				ci = cr * wi + ci * wr
				cr = next
		span <<= 1


static func _at(values: PackedFloat32Array, index: int) -> float:
	return values[index] if index >= 0 and index < values.size() else 0.0
