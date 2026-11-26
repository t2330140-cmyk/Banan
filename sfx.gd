class_name Sfx
extends RefCounted

# Усі звуки гри створюються кодом (синтез) під час запуску —
# жодних аудіофайлів імпортувати не потрібно.
#
#   Sfx.play(node, "shot")                 — звичайний звук (для себе: власні постріли, кроки)
#   Sfx.play_at(node, "shot", позиція)     — звук у 3D-світі (постріли друга, влучання)
#   Sfx.get_stream("groan")                — сам звук, щоб програти своїм плеєром

const RATE := 22050
const WIND_RATE := 16000

const NAMES := [
	"shot", "reload", "dry", "impact_flesh", "impact_ground", "step",
	"groan", "snarl", "zombie_death", "hurt", "wind", "wave_start", "wave_clear",
	"explosion", "plane", "pickup", "torch", "night",
	"shotgun", "sniper", "rocket", "engine", "horn", "switch", "door", "spit",
	"rain", "thunder", "tree_crack", "tree_fall", "door_open", "door_close", "jump", "door_bash", "slash",
]

# ---------- Кеш і відтворення ----------

static func _cache() -> Dictionary:
	if not Engine.has_meta("sfx_cache"):
		Engine.set_meta("sfx_cache", {})
	return Engine.get_meta("sfx_cache")

# Генерує всі звуки наперед, щоб у бою не було підвисань.
static func warm_up() -> void:
	for sound in NAMES:
		get_stream(sound)

# Те саме, але по одному звуку за кадр — щоб на телефоні гра не «замерзала» на старті.
static func warm_up_async(node: Node) -> void:
	for sound in NAMES:
		if not is_instance_valid(node) or not node.is_inside_tree():
			return
		get_stream(sound)
		await node.get_tree().process_frame

static func get_stream(sound: String) -> AudioStream:
	var cache := _cache()
	if not cache.has(sound):
		cache[sound] = _build(sound)
	return cache[sound]

static func play(parent: Node, sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.stream = get_stream(sound)
	p.volume_db = volume_db
	p.pitch_scale = pitch
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

static func play_at(parent: Node, sound: String, pos: Vector3, volume_db := 0.0, unit_size := 6.0, max_distance := 60.0, pitch := 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = get_stream(sound)
	p.volume_db = volume_db
	p.unit_size = unit_size
	p.max_distance = max_distance
	p.pitch_scale = pitch
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

# ---------- Перевірка аудіо ----------

# Знімає можливе «вимкнення» головної шини (буває після дзвінка чи згортання гри на Android).
static func ensure_audio() -> void:
	if AudioServer.bus_count == 0:
		return
	AudioServer.set_bus_mute(0, false)
	if AudioServer.get_bus_volume_db(0) < -40.0:
		AudioServer.set_bus_volume_db(0, 0.0)

# Короткий рядок про стан звуку — показується на екрані на початку гри.
static func status_text() -> String:
	var driver := AudioServer.get_driver_name()
	var device := AudioServer.get_output_device()
	var vol := AudioServer.get_bus_volume_db(0) if AudioServer.bus_count > 0 else -80.0
	var muted := AudioServer.is_bus_mute(0) if AudioServer.bus_count > 0 else true
	var text := "ЗВУК: %s · %s · %d Гц · %.0f дБ%s" % [
		driver, device, int(AudioServer.get_mix_rate()), vol, " · ВИМКНЕНО" if muted else ""]
	if driver == "Dummy":
		text += "\nТелефон не дав грі звук. Закрий дзвінок/Discord/музику і перезапусти гру."
	return text

static func is_audio_broken() -> bool:
	return AudioServer.get_driver_name() == "Dummy"

# ---------- Збирання звуків ----------

static func _build(sound: String) -> AudioStream:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	match sound:
		"shot":
			return _variants([_gunshot(rng, 1.0), _gunshot(rng, 0.85), _gunshot(rng, 1.15)], 1.06, 1.0)
		"reload":
			return _reload(rng)
		"dry":
			var dry := _buffer(0.12)
			_click(dry, rng, 0.0, 0.7, 2900.0, 4600.0)
			return _wav(_finish(dry, 0.6))
		"impact_flesh":
			return _variants([_impact_flesh(rng), _impact_flesh(rng), _impact_flesh(rng)], 1.12, 2.0)
		"impact_ground":
			return _variants([_impact_ground(rng), _impact_ground(rng), _impact_ground(rng)], 1.15, 2.0)
		"step":
			return _variants([_step(rng), _step(rng), _step(rng), _step(rng)], 1.1, 2.0)
		"groan":
			return _variants([
				_voice(rng, 1.5, [100.0, 92.0, 80.0], [[450.0, 800.0], [720.0, 1100.0]], 26.0, 0.55, 0.3),
				_voice(rng, 1.2, [115.0, 105.0, 95.0], [[350.0, 900.0], [650.0, 1050.0]], 31.0, 0.5, 0.35),
				_voice(rng, 1.8, [90.0, 98.0, 72.0], [[500.0, 850.0], [760.0, 1200.0]], 22.0, 0.6, 0.28),
			], 1.08, 2.0)
		"snarl":
			return _variants([
				_voice(rng, 0.55, [170.0, 235.0, 140.0], [[600.0, 1100.0], [800.0, 1300.0]], 38.0, 0.7, 0.5),
				_voice(rng, 0.6, [155.0, 215.0, 120.0], [[650.0, 1150.0], [780.0, 1250.0]], 34.0, 0.7, 0.55),
			], 1.08, 1.5)
		"zombie_death":
			return _variants([
				_voice(rng, 1.3, [135.0, 95.0, 50.0], [[750.0, 1150.0], [380.0, 850.0]], 11.0, 0.65, 0.4),
				_voice(rng, 1.1, [150.0, 100.0, 55.0], [[700.0, 1100.0], [420.0, 800.0]], 13.0, 0.6, 0.45),
			], 1.06, 1.0)
		"hurt":
			return _variants([_hurt(rng, 150.0), _hurt(rng, 135.0), _hurt(rng, 165.0)], 1.05, 1.0)
		"wind":
			return _wind(rng)
		"wave_start":
			return _wav(_wave_start(rng))
		"wave_clear":
			return _wav(_wave_clear())
		"explosion":
			return _variants([_explosion(rng), _explosion(rng)], 1.08, 1.5)
		"plane":
			return _plane()
		"pickup":
			return _wav(_pickup())
		"torch":
			var tb := _buffer(0.09)
			_click(tb, rng, 0.0, 0.5, 3400.0, 5600.0)
			return _wav(_finish(tb, 0.5))
		"night":
			return _wav(_night_sting())
		"shotgun":
			return _variants([_wav(_shotgun(rng)), _wav(_shotgun(rng))], 1.05, 1.0)
		"sniper":
			return _wav(_sniper(rng))
		"rocket":
			return _wav(_rocket(rng))
		"engine":
			return _engine()
		"horn":
			return _wav(_horn())
		"switch":
			var sb := _buffer(0.3)
			_click(sb, rng, 0.0, 0.6, 2100.0, 3500.0)
			_click(sb, rng, 0.14, 0.8, 1800.0, 3000.0)
			return _wav(_finish(sb, 0.6))
		"door":
			var db := _buffer(0.35)
			_click(db, rng, 0.0, 1.0, 900.0, 1500.0)
			_scrape(db, rng, 0.03, 0.12, 0.4)
			return _wav(_finish(db, 0.7))
		"spit":
			return _wav(_spit(rng))
		"rain":
			return _rain(rng)
		"thunder":
			return _variants([_thunder(rng), _thunder(rng)], 1.1, 1.5)
		"tree_crack":
			return _tree_crack(rng)
		"tree_fall":
			return _tree_fall(rng)
		"door_open":
			return _door_open(rng)
		"door_close":
			return _door_close(rng)
		"jump":
			return _jump(rng)
		"door_bash":
			return _door_bash(rng)
		"slash":
			return _slash(rng)
	push_warning("Sfx: невідомий звук " + sound)
	return _wav(_buffer(0.05))

static func _variants(list: Array, pitch: float, volume: float) -> AudioStreamRandomizer:
	var r := AudioStreamRandomizer.new()
	r.random_pitch = pitch
	r.random_volume_offset_db = volume
	for i in list.size():
		r.add_stream(i, list[i])
	return r

# ---------- Допоміжне ----------

static func _buffer(seconds: float, rate := RATE) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * rate))
	b.fill(0.0)
	return b

# М'яке обмеження, нормалізація гучності і короткий фейд у кінці (щоб не клацало).
static func _finish(b: PackedFloat32Array, peak: float, drive := 1.0) -> PackedFloat32Array:
	var n := b.size()
	var top := 0.0001
	if drive != 1.0:
		var norm := tanh(drive)
		for i in n:
			b[i] = tanh(b[i] * drive) / norm
	for i in n:
		top = maxf(top, absf(b[i]))
	var k := peak / top
	var fade := mini(n, int(RATE * 0.01))
	for i in n:
		var v := b[i] * k
		var left := n - 1 - i
		if left < fade:
			v *= float(left) / float(fade)
		b[i] = v
	return b

static func _wav(samples: PackedFloat32Array, rate := RATE, stereo := false, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = stereo
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size() / 2 if stereo else samples.size()
	return wav

static func _coef(freq: float, rate := RATE) -> float:
	return 1.0 - exp(-TAU * freq / float(rate))

# ---------- Зброя ----------

static func _gunshot(rng: RandomNumberGenerator, tone: float) -> AudioStreamWAV:
	var b := _buffer(0.6)
	var a_hi := _coef(5000.0)
	var a_mid := _coef(1100.0 * tone)
	var a_low := _coef(260.0)
	var lp_hi := 0.0
	var lp_mid := 0.0
	var lp_low := 0.0
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		lp_hi += (w - lp_hi) * a_hi
		lp_mid += (w - lp_mid) * a_mid
		lp_low += (lp_mid - lp_low) * a_low
		var crack := (w - lp_mid) * exp(-t / 0.005) * 1.1         # різкий «ляск»
		var body := lp_hi * exp(-t / 0.03) * 0.9                  # основний вибух
		var freq := 46.0 + 140.0 * exp(-t / 0.016)
		phase += TAU * freq / RATE
		var thump := sin(phase) * exp(-t / 0.075) * 0.95          # удар у груди
		var tail := lp_low * exp(-t / 0.17) * 3.2                  # відлуння
		b[i] = (crack + body + thump + tail) * minf(1.0, t / 0.0005)
	return _wav(_finish(b, 0.97, 1.8))

# Металевий клац: короткий шум + два дзвінкі тони.
static func _click(b: PackedFloat32Array, rng: RandomNumberGenerator, at: float, strength: float, f1: float, f2: float) -> void:
	var start := int(at * RATE)
	var a := _coef(1800.0)
	var lp := 0.0
	var n := int(0.09 * RATE)
	for j in n:
		var i := start + j
		if i >= b.size():
			break
		var t := float(j) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * a
		var s := (w - lp) * exp(-t / 0.0025) * 0.9
		s += sin(TAU * f1 * t) * exp(-t / 0.022) * 0.45
		s += sin(TAU * f2 * t) * exp(-t / 0.012) * 0.3
		b[i] += s * strength

static func _scrape(b: PackedFloat32Array, rng: RandomNumberGenerator, at: float, dur: float, strength: float) -> void:
	var start := int(at * RATE)
	var a1 := _coef(3500.0)
	var a2 := _coef(900.0)
	var l1 := 0.0
	var l2 := 0.0
	var n := int(dur * RATE)
	for j in n:
		var i := start + j
		if i >= b.size():
			break
		var w := rng.randf_range(-1.0, 1.0)
		l1 += (w - l1) * a1
		l2 += (w - l2) * a2
		var env := sin(PI * float(j) / n)
		b[i] += (l1 - l2) * env * strength * (0.6 + 0.4 * sin(float(j) * 0.02))

static func _reload(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var b := _buffer(2.0)
	_click(b, rng, 0.10, 0.55, 2600.0, 4100.0)   # кнопка магазину
	_scrape(b, rng, 0.16, 0.16, 0.35)            # магазин виходить
	_scrape(b, rng, 0.82, 0.12, 0.3)             # новий магазин заходить
	_click(b, rng, 0.95, 1.0, 1700.0, 3100.0)    # клац магазину
	_scrape(b, rng, 1.45, 0.1, 0.4)              # затвор назад
	_click(b, rng, 1.55, 0.8, 2200.0, 3600.0)
	_click(b, rng, 1.72, 1.0, 1900.0, 3300.0)    # затвор вперед
	return _wav(_finish(b, 0.8))

# ---------- Влучання і кроки ----------

static func _impact_flesh(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var b := _buffer(0.3)
	var a := _coef(rng.randf_range(500.0, 800.0))
	var lp := 0.0
	var phase := 0.0
	var f0 := rng.randf_range(95.0, 125.0)
	for i in b.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * a
		phase += TAU * (55.0 + f0 * exp(-t / 0.03)) / RATE
		var thud := sin(phase) * exp(-t / 0.06)
		var squelch := lp * exp(-t / 0.045) * 2.2 * (0.7 + 0.3 * sin(t * TAU * 38.0))
		b[i] = (thud + squelch) * minf(1.0, t / 0.001)
	return _wav(_finish(b, 0.9, 1.4))

static func _impact_ground(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var b := _buffer(0.22)
	var a := _coef(rng.randf_range(1200.0, 2200.0))
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * a
		var grit := 1.0 if rng.randf() < 0.3 else 0.4
		b[i] = lp * exp(-t / 0.028) * grit + sin(TAU * 160.0 * t) * exp(-t / 0.02) * 0.4
	return _wav(_finish(b, 0.85))

static func _step(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var b := _buffer(0.16)
	var a1 := _coef(rng.randf_range(350.0, 500.0))
	var a2 := _coef(2400.0)
	var l1 := 0.0
	var l2 := 0.0
	var grain := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		l1 += (w - l1) * a1
		l2 += (w - l2) * a2
		if rng.randf() < 0.012:
			grain = 1.0
		grain *= 0.993
		var thud := l1 * exp(-t / 0.03) * 2.0
		var crunch := (w - l2) * grain * exp(-t / 0.05) * 0.35 # трава/земля
		b[i] = (thud + crunch) * minf(1.0, t / 0.003)
	return _wav(_finish(b, 0.8))

# ---------- Голоси ----------

# Хрипкий «голос»: пилкоподібна хвиля + шум, пропущені через фільтри-форманти (як голосовий тракт).
# pitch — три точки висоти тону (початок, середина, кінець), vowels — форманти [F1, F2] від і до.
static func _voice(rng: RandomNumberGenerator, dur: float, pitch: Array, vowels: Array, growl_rate: float, growl_depth: float, breath: float) -> AudioStreamWAV:
	var b := _buffer(dur)
	var n := b.size()
	var phase := 0.0
	var jitter := 0.0
	var growl_phase := rng.randf() * TAU
	var growl_step := TAU * growl_rate / RATE
	var vib_step := TAU * 5.5 / RATE
	var s1_low := 0.0
	var s1_band := 0.0
	var s2_low := 0.0
	var s2_band := 0.0
	var s3_low := 0.0
	var s3_band := 0.0
	var dark := 0.0
	var a_dark := _coef(1700.0)
	var va: Array = vowels[0]
	var vb: Array = vowels[1]
	var p0: float = pitch[0]
	var p1: float = pitch[1]
	var p2: float = pitch[2]
	var c1 := 0.0
	var c2 := 0.0
	var c3 := 2.0 * sin(PI * 2500.0 / RATE)
	var f0 := p0
	var env := 0.0
	for i in n:
		if i % 32 == 0:
			# Повільні параметри оновлюємо не щосемпла — так значно швидше.
			var x := float(i) / n
			f0 = lerpf(p0, p1, x * 2.0) if x < 0.5 else lerpf(p1, p2, (x - 0.5) * 2.0)
			var m := sin(PI * x)
			c1 = 2.0 * sin(PI * lerpf(va[0], vb[0], m) / RATE)
			c2 = 2.0 * sin(PI * lerpf(va[1], vb[1], m) / RATE)
			env = minf(1.0, x / 0.12) * minf(1.0, (1.0 - x) / 0.3)
		jitter += (rng.randf_range(-1.0, 1.0) - jitter) * 0.002
		phase += f0 * (1.0 + jitter * 1.2 + sin(float(i) * vib_step) * 0.015) / RATE
		if phase >= 1.0:
			phase -= 1.0
		var src := (2.0 * phase - 1.0) * (1.0 - breath) + rng.randf_range(-1.0, 1.0) * breath * 1.6
		growl_phase += growl_step * (1.0 + jitter)
		src *= 1.0 - growl_depth * (0.5 + 0.5 * sin(growl_phase))
		# Три state-variable фільтри (смуга) — форманти голосу.
		s1_low += c1 * s1_band
		s1_band += c1 * (src - s1_low - 0.18 * s1_band)
		s2_low += c2 * s2_band
		s2_band += c2 * (src - s2_low - 0.22 * s2_band)
		s3_low += c3 * s3_band
		s3_band += c3 * (src - s3_low - 0.35 * s3_band)
		dark += (s1_band + s2_band * 0.55 + s3_band * 0.1 - dark) * a_dark
		b[i] = dark * env
	return _wav(_finish(b, 0.9, 1.6))

static func _hurt(rng: RandomNumberGenerator, f0: float) -> AudioStreamWAV:
	var grunt: AudioStreamWAV = _voice(rng, 0.3, [f0, f0 * 0.95, f0 * 0.75], [[600.0, 1250.0], [520.0, 1100.0]], 0.0, 0.0, 0.25)
	var b := _buffer(0.35)
	var data := grunt.data
	for i in b.size():
		var t := float(i) / RATE
		var g := 0.0
		if i * 2 + 1 < data.size():
			g = data.decode_s16(i * 2) / 32767.0
		b[i] = g * 0.8 + sin(TAU * (50.0 + 70.0 * exp(-t / 0.02)) * t) * exp(-t / 0.05) * 0.7
	return _wav(_finish(b, 0.85))

# ---------- Атмосфера ----------

# Вітер: шум через фільтр, частота якого «дихає» поривами, + тихе завивання.
# Петля безшовна: кінець плавно переходить у початок.
static func _wind(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var loop_sec := 8.0
	var n := int(loop_sec * WIND_RATE)
	var cross := int(0.6 * WIND_RATE)
	var raw := PackedFloat32Array()
	raw.resize(n + cross)
	var low := 0.0
	var band := 0.0
	var w_low := 0.0
	var w_band := 0.0
	var rumble := 0.0
	var p1 := rng.randf() * TAU
	var p2 := rng.randf() * TAU
	var p3 := rng.randf() * TAU
	var gust := 0.0
	var c := 0.0
	var cw := 0.0
	for i in raw.size():
		if i % 32 == 0:
			var x := float(i % n) / n
			gust = 0.55 + 0.25 * sin(TAU * x + p1) + 0.14 * sin(TAU * 3.0 * x + p2) + 0.06 * sin(TAU * 7.0 * x + p3)
			c = 2.0 * sin(PI * (250.0 + 650.0 * gust) / WIND_RATE)
			cw = 2.0 * sin(PI * (380.0 + 420.0 * gust) / WIND_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		# Основне шипіння вітру
		low += c * band
		band += c * (w - low - 0.9 * band)
		# Завивання — вузька смуга, що «пливе» разом з поривами
		w_low += cw * w_band
		w_band += cw * (w - w_low - 0.04 * w_band)
		rumble += (w - rumble) * 0.008
		raw[i] = (band * 0.5 + w_band * gust * 0.06 + rumble * 4.0) * gust
	# Склеюємо кінець з початком
	var mono := PackedFloat32Array()
	mono.resize(n)
	var top := 0.0001
	for i in n:
		var v := raw[i]
		if i < cross:
			var k := float(i) / cross
			v = raw[i] * k + raw[n + i] * (1.0 - k)
		mono[i] = v
		top = maxf(top, absf(v))
	# Стерео: праве вухо чує той самий вітер, але зі зсувом — звучить об'ємно.
	var shift := n / 3
	var gain := 0.8 / top
	var st := PackedFloat32Array()
	st.resize(n * 2)
	for i in n:
		st[i * 2] = mono[i] * gain
		st[i * 2 + 1] = mono[(i + shift) % n] * gain
	return _wav(st, WIND_RATE, true, true)

static func _wave_start(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buffer(3.2)
	var n := b.size()
	var low := 0.0
	var band := 0.0
	var ph1 := 0.0
	var ph2 := 0.0
	var ph3 := 0.0
	var boom := 0.0
	var swell := 0.0
	var c := 0.0
	for i in n:
		var t := float(i) / RATE
		if i % 32 == 0:
			swell = minf(1.0, t / 0.9) * minf(1.0, (1.0 - float(i) / n) / 0.45)
			c = 2.0 * sin(PI * (180.0 + 700.0 * swell) / RATE)
		ph1 += 55.0 / RATE
		ph2 += 55.6 / RATE
		ph3 += 82.4 / RATE
		if ph1 >= 1.0: ph1 -= 1.0
		if ph2 >= 1.0: ph2 -= 1.0
		if ph3 >= 1.0: ph3 -= 1.0
		var src := 2.0 * (ph1 + ph2 + ph3) - 3.0
		low += c * band
		band += c * (src - low - 0.5 * band)
		var hit := 0.0
		if t < 2.5:
			boom += (rng.randf_range(-1.0, 1.0) - boom) * 0.02
			hit = (sin(TAU * 38.0 * t) * 0.8 + boom * 3.0) * exp(-t / 0.5)
		b[i] = low * swell * 0.35 + hit
	return _finish(b, 0.85, 1.3)

static func _wave_clear() -> PackedFloat32Array:
	var b := _buffer(1.8)
	var notes := [[440.0, 0.0], [554.4, 0.14], [659.3, 0.28], [880.0, 0.42]]
	for note in notes:
		var start := int(float(note[1]) * RATE)
		for h in [[1.0, 1.0], [2.0, 0.35], [3.0, 0.12]]:
			# Синус через рекурсивний осцилятор — швидко і точно.
			var w := TAU * float(note[0]) * float(h[0]) / RATE
			var k := 2.0 * cos(w)
			var y1 := 0.0
			var y2 := -sin(w)
			var amp: float = h[1]
			var decay := exp(-1.0 / (0.45 * RATE))
			var env := 1.0
			for i in range(start, mini(b.size(), start + int(1.35 * RATE))):
				var y := k * y1 - y2
				y2 = y1
				y1 = y
				env *= decay
				var j := i - start
				var att := minf(1.0, j / 220.0)
				b[i] += y * amp * env * att
	return _finish(b, 0.7)

# ---------- Вибух, літак, бонус, ніч ----------

static func _explosion(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var b := _buffer(2.2)
	var a1 := _coef(900.0)
	var a2 := _coef(180.0)
	var l1 := 0.0
	var l2 := 0.0
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		l1 += (w - l1) * a1
		l2 += (l1 - l2) * a2
		var crack := (w - l1) * exp(-t / 0.012) * 0.9          # тріск
		var blast := l1 * exp(-t / 0.12) * 2.2                 # вибухова хвиля
		var rumble := l2 * exp(-t / 0.6) * 7.0                 # гуркіт
		phase += TAU * (30.0 + 70.0 * exp(-t / 0.08)) / RATE
		var boom := sin(phase) * exp(-t / 0.35)               # удар у груди
		b[i] = (crack + blast + rumble + boom) * minf(1.0, t / 0.002)
	return _wav(_finish(b, 0.98, 2.2))

# Гул гвинтового літака. Усі частоти кратні 0.5 Гц — петля 2 с без клацань.
static func _plane() -> AudioStreamWAV:
	var b := _buffer(2.0)
	for i in b.size():
		var t := float(i) / RATE
		var saw1 := 2.0 * fposmod(72.0 * t, 1.0) - 1.0
		var saw2 := 2.0 * fposmod(73.5 * t, 1.0) - 1.0
		var hum := sin(TAU * 36.0 * t)
		var chop := 0.6 + 0.4 * sin(TAU * 18.0 * t)
		b[i] = (saw1 * 0.35 + saw2 * 0.3) * chop + hum * 0.5
	# Простий фільтр, щоб гул був глухішим (теж циклічний — двічі проходимо петлю).
	var a := _coef(600.0)
	var lp := 0.0
	var out := PackedFloat32Array()
	out.resize(b.size())
	for pass_i in 2:
		for i in b.size():
			lp += (b[i] - lp) * a
			out[i] = lp
	var top := 0.0001
	for i in out.size():
		top = maxf(top, absf(out[i]))
	for i in out.size():
		out[i] = out[i] / top * 0.8
	return _wav(out, RATE, false, true)

static func _pickup() -> PackedFloat32Array:
	var b := _buffer(0.6)
	var notes := [[660.0, 0.0], [880.0, 0.08], [1320.0, 0.16]]
	for note in notes:
		var start := int(float(note[1]) * RATE)
		var f: float = note[0]
		for j in range(0, mini(b.size() - start, int(0.4 * RATE))):
			var t := float(j) / RATE
			b[start + j] += (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * exp(-t / 0.12) * minf(1.0, t / 0.004)
	return _finish(b, 0.7)

# Тривожний низький гул, коли настає ніч.
static func _night_sting() -> PackedFloat32Array:
	var b := _buffer(3.0)
	var n := b.size()
	var ph1 := 0.0
	var ph2 := 0.0
	for i in n:
		var x := float(i) / n
		var f := lerpf(110.0, 55.0, x)
		ph1 += TAU * f / RATE
		ph2 += TAU * f * 1.5 / RATE
		var env := minf(1.0, x / 0.15) * minf(1.0, (1.0 - x) / 0.4)
		var trem := 0.75 + 0.25 * sin(TAU * 5.0 * x * 3.0)
		b[i] = (sin(ph1) + 0.5 * sin(ph2) + 0.25 * sin(ph1 * 2.0)) * env * trem
	return _finish(b, 0.75, 1.2)

# ---------- Нова зброя, машина ----------

# Той самий постріл, що й у автомата, але з налаштуваннями тону, хвоста і луни.
static func _shot_buffer(rng: RandomNumberGenerator, tone: float, seconds: float, tail: float, power: float) -> PackedFloat32Array:
	var b := _buffer(seconds)
	var a_hi := _coef(5000.0 * tone)
	var a_mid := _coef(1100.0 * tone)
	var a_low := _coef(260.0 * tone)
	var lp_hi := 0.0
	var lp_mid := 0.0
	var lp_low := 0.0
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		lp_hi += (w - lp_hi) * a_hi
		lp_mid += (w - lp_mid) * a_mid
		lp_low += (lp_mid - lp_low) * a_low
		var crack := (w - lp_mid) * exp(-t / 0.005) * 1.1
		var body := lp_hi * exp(-t / 0.03) * 0.9 * power
		var freq := 40.0 + 140.0 * tone * exp(-t / 0.016)
		phase += TAU * freq / RATE
		var thump := sin(phase) * exp(-t / (0.075 * power)) * 0.95
		var tl := lp_low * exp(-t / tail) * 3.2
		b[i] = (crack + body + thump + tl) * minf(1.0, t / 0.0005)
	return b

static func _shotgun(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _shot_buffer(rng, 0.62, 1.1, 0.22, 1.5)
	_click(b, rng, 0.55, 0.35, 1400.0, 2400.0)   # помпа назад
	_scrape(b, rng, 0.58, 0.08, 0.15)
	_click(b, rng, 0.7, 0.4, 1600.0, 2700.0)     # помпа вперед
	return _finish(b, 0.97, 1.9)

static func _sniper(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _shot_buffer(rng, 1.25, 1.6, 0.3, 1.3)
	# Луна, що котиться по містечку
	var delay := int(0.28 * RATE)
	for i in range(b.size() - 1, delay, -1):
		b[i] += b[i - delay] * 0.35
	_click(b, rng, 0.9, 0.3, 1900.0, 3200.0)      # затвор
	return _finish(b, 0.97, 1.7)

static func _rocket(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buffer(1.2)
	var lp := 0.0
	var low := 0.0
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		var a := _coef(lerpf(3000.0, 700.0, minf(1.0, t / 1.0)))
		lp += (w - lp) * a
		low += (lp - low) * 0.05
		phase += TAU * (60.0 + 40.0 * exp(-t / 0.05)) / RATE
		var pop := sin(phase) * exp(-t / 0.06)
		var whoosh := lp * minf(1.0, t / 0.03) * exp(-t / 0.5)
		b[i] = pop + whoosh * 1.4 + low * 2.0 * exp(-t / 0.4)
	return _finish(b, 0.9, 1.5)

# Мотор джипа — петля 1 с (частоти кратні 1 Гц), висоту тону змінює швидкість.
static func _engine() -> AudioStreamWAV:
	var b := _buffer(1.0)
	for i in b.size():
		var t := float(i) / RATE
		var saw1 := 2.0 * fposmod(42.0 * t, 1.0) - 1.0
		var saw2 := 2.0 * fposmod(84.0 * t, 1.0) - 1.0
		var chop := 0.55 + 0.45 * sin(TAU * 21.0 * t)
		b[i] = (saw1 * 0.5 + saw2 * 0.25) * chop + sin(TAU * 21.0 * t) * 0.3
	var a := _coef(500.0)
	var lp := 0.0
	var out := PackedFloat32Array()
	out.resize(b.size())
	for pass_i in 2:
		for i in b.size():
			lp += (b[i] - lp) * a
			out[i] = lp
	var top := 0.0001
	for i in out.size():
		top = maxf(top, absf(out[i]))
	for i in out.size():
		out[i] = out[i] / top * 0.8
	return _wav(out, RATE, false, true)

static func _horn() -> PackedFloat32Array:
	var b := _buffer(0.7)
	var n := b.size()
	for i in n:
		var t := float(i) / RATE
		var sq1 := 1.0 if fposmod(415.0 * t, 1.0) < 0.5 else -1.0
		var sq2 := 1.0 if fposmod(520.0 * t, 1.0) < 0.5 else -1.0
		var env := minf(1.0, t / 0.02) * minf(1.0, (0.7 - t) / 0.08)
		b[i] = (sq1 + sq2) * 0.5 * env
	var a := _coef(2200.0)
	var lp := 0.0
	for i in n:
		lp += (b[i] - lp) * a
		b[i] = lp
	return _finish(b, 0.75)

static func _spit(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buffer(0.35)
	var lp := 0.0
	var a := _coef(1800.0)
	for i in b.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * a
		var gurgle := 0.6 + 0.4 * sin(TAU * 45.0 * t)
		b[i] = lp * gurgle * exp(-t / 0.08) * minf(1.0, t / 0.004) + sin(TAU * (300.0 - 600.0 * t) * t) * exp(-t / 0.05) * 0.4
	return _finish(b, 0.8, 1.3)

# ---------- Погода ----------

# Шум дощу: шелест + окремі краплі. Петля 4 с, ліве і праве вухо — різні.
static func _rain_mono(rng: RandomNumberGenerator, n: int, cross: int) -> PackedFloat32Array:
	var raw := PackedFloat32Array()
	raw.resize(n + cross)
	var a1 := _coef(2600.0, WIND_RATE)
	var a2 := _coef(380.0, WIND_RATE)
	var low := 0.0
	var low2 := 0.0
	var drop := 0.0
	for i in raw.size():
		var w := rng.randf_range(-1.0, 1.0)
		low += (w - low) * a1
		low2 += (w - low2) * a2
		if rng.randf() < 0.03:
			drop = rng.randf_range(0.25, 1.0)
		drop *= 0.9
		raw[i] = (low - low2) * 0.7 + (w - low) * 0.22 + w * drop * 0.45 + low2 * 0.6
	var mono := PackedFloat32Array()
	mono.resize(n)
	var top := 0.0001
	for i in n:
		var v := raw[i]
		if i < cross:
			var k := float(i) / cross
			v = raw[i] * k + raw[n + i] * (1.0 - k)
		mono[i] = v
		top = maxf(top, absf(v))
	var gain := 0.75 / top
	for i in n:
		mono[i] *= gain
	return mono

static func _rain(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(4.0 * WIND_RATE)
	var cross := int(0.4 * WIND_RATE)
	var l := _rain_mono(rng, n, cross)
	var r := _rain_mono(rng, n, cross)
	var st := PackedFloat32Array()
	st.resize(n * 2)
	for i in n:
		st[i * 2] = l[i]
		st[i * 2 + 1] = r[i]
	return _wav(st, WIND_RATE, true, true)

# Грім: тріск блискавки і довгий перекотистий гуркіт.
static func _thunder(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var b := _buffer(4.5)
	var a1 := _coef(700.0)
	var a2 := _coef(130.0)
	var a3 := _coef(55.0)
	var l1 := 0.0
	var l2 := 0.0
	var l3 := 0.0
	var bumps := []
	for k in 5:
		bumps.append(Vector3(rng.randf_range(0.1, 2.8), rng.randf_range(0.4, 1.0), rng.randf_range(0.25, 0.7)))
	for i in b.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		l1 += (w - l1) * a1
		l2 += (l1 - l2) * a2
		l3 += (l2 - l3) * a3
		var env := exp(-t / 1.5) * 0.6
		for bp in bumps:
			var dt: float = t - bp.x
			if dt > 0.0:
				env += bp.y * exp(-dt / bp.z) * minf(1.0, dt / 0.05)
		var crack := (w - l1) * exp(-t / 0.04) * 0.8 + l1 * exp(-t / 0.25) * 1.2
		b[i] = (crack + l2 * env * 5.0 + l3 * env * 9.0) * minf(1.0, t / 0.003)
	return _wav(_finish(b, 0.98, 1.6))

# Дерево тріщить і скрипить перед падінням.
static func _tree_crack(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var b := _buffer(1.5)
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := 105.0 + 35.0 * sin(t * 3.0) + rng.randf_range(-8.0, 8.0)
		phase += f / RATE
		var saw := fposmod(phase, 1.0) * 2.0 - 1.0
		var env := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(1.0, 1.5, t))
		b[i] = saw * env * 0.16 * (0.6 + 0.4 * rng.randf())
	var at := 0.05
	while at < 1.35:
		_click(b, rng, at, rng.randf_range(0.35, 0.9), rng.randf_range(900.0, 1600.0), rng.randf_range(2200.0, 4200.0))
		at += rng.randf_range(0.02, 0.12) * maxf(0.15, 1.35 - at)
	_click(b, rng, 1.2, 2.2, 600.0, 1900.0)    # головний «трісь!»
	return _wav(_finish(b, 0.9))

# Удар повалено дерева об землю: гуп + шелест гілок.
static func _tree_fall(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var b := _buffer(1.6)
	var a1 := _coef(3000.0)
	var a2 := _coef(160.0)
	var l1 := 0.0
	var l2 := 0.0
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		l1 += (w - l1) * a1
		l2 += (l1 - l2) * a2
		var rustle := (w - l2) * exp(-t / 0.45) * 0.35
		phase += TAU * (55.0 + 40.0 * exp(-t / 0.06)) / RATE
		var boom := sin(phase) * exp(-t / 0.28)
		var rumble := l2 * exp(-t / 0.4) * 5.0
		b[i] = (rustle + boom + rumble) * minf(1.0, t / 0.003)
	for k in 14:
		_click(b, rng, rng.randf_range(0.0, 0.5), rng.randf_range(0.3, 0.8), 700.0, 2500.0)
	return _wav(_finish(b, 0.95, 1.5))


# Двері будинку відчиняються: клацання ручки + м'який скрип дерев'яних петель.
static func _door_open(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var b := _buffer(0.42)
	_click(b, rng, 0.0, 0.9, 1300.0, 2600.0)
	_scrape(b, rng, 0.05, 0.24, 0.28)
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		if t > 0.06 and t < 0.36:
			var u := (t - 0.06) / 0.30
			var freq := 210.0 + 75.0 * sin(u * PI * 1.4)
			phase += TAU * freq / RATE
			var env := sin(u * PI) * 0.22
			b[i] += (sin(phase) * 0.65 + sin(phase * 2.02) * 0.35) * env
	return _wav(_finish(b, 0.72))

# Двері будинку зачиняються: легкий помах + глухий дерев'яний стукіт + защіпка.
static func _door_close(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var b := _buffer(0.32)
	_scrape(b, rng, 0.0, 0.10, 0.2)
	var phase := 0.0
	var a := _coef(650.0)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		if t >= 0.11:
			var dt := t - 0.11
			var w := rng.randf_range(-1.0, 1.0)
			lp += (w - lp) * a
			phase += TAU * (82.0 + 55.0 * exp(-dt / 0.025)) / RATE
			b[i] += (sin(phase) * exp(-dt / 0.045) * 0.95 + lp * exp(-dt / 0.03) * 1.4)
	_click(b, rng, 0.12, 0.8, 1050.0, 1950.0)
	return _wav(_finish(b, 0.8))

# Стрибок гравця: легкий поштовх і шелест екіпірування.
static func _jump(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var b := _buffer(0.20)
	var a1 := _coef(1400.0)
	var a2 := _coef(320.0)
	var l1 := 0.0
	var l2 := 0.0
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		l1 += (w - l1) * a1
		l2 += (w - l2) * a2
		phase += TAU * (110.0 + 90.0 * (t / 0.20)) / RATE
		var whoosh := (l1 - l2) * sin(minf(1.0, t / 0.16) * PI) * 0.65
		var thump := sin(phase) * exp(-t / 0.045) * 0.4
		b[i] = whoosh + thump
	return _wav(_finish(b, 0.65))


# Зомбі б'є в зачинені двері: важкий глухий удар по дереву + тріск.
static func _door_bash(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var b := _buffer(0.38)
	var a1 := _coef(900.0)
	var a2 := _coef(190.0)
	var l1 := 0.0
	var l2 := 0.0
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		l1 += (w - l1) * a1
		l2 += (l1 - l2) * a2
		phase += TAU * (65.0 + 70.0 * exp(-t / 0.025)) / RATE
		var slam := sin(phase) * exp(-t / 0.075) * 1.1
		var rattle := (l1 - l2) * exp(-t / 0.09) * 1.3
		var low := l2 * exp(-t / 0.14) * 3.0
		b[i] = (slam + rattle + low) * minf(1.0, t / 0.002)
	_click(b, rng, 0.015, 1.1, 800.0, 1900.0)
	return _wav(_finish(b, 0.92, 1.5))

# Змах мачете/сокири зомбі: гострий свист повітря + металевий відблиск.
static func _slash(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var b := _buffer(0.24)
	var a1 := _coef(3800.0)
	var a2 := _coef(950.0)
	var l1 := 0.0
	var l2 := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var w := rng.randf_range(-1.0, 1.0)
		l1 += (w - l1) * a1
		l2 += (l1 - l2) * a2
		var env := sin(minf(1.0, t / 0.22) * PI)
		var ring := sin(TAU * (1850.0 - t * 2400.0) * t) * exp(-t / 0.06) * 0.22
		b[i] = (l1 - l2) * env * 1.3 + ring
	return _wav(_finish(b, 0.8))
