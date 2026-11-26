extends Node

# Зміна дня і ночі.
# Повне коло триває CYCLE секунд: довгий день (6:00–20:00) і коротша, але небезпечна ніч.
# Вночі вмикаються вуличні ліхтарі та вікна, на небі з'являються зорі й місяць,
# а зомбі стають швидшими (game.gd → zombie_speed_mult).

signal phase_changed(is_night: bool)

const CYCLE := 360.0
const DAY_PART := 0.62
const START_TIME := 0.06            # ~7:20 ранку

const TOP_DAY := Color(0.3, 0.55, 0.92)
const TOP_NIGHT := Color(0.012, 0.02, 0.06)
const HORIZON_DAY := Color(0.72, 0.84, 0.95)
const HORIZON_DUSK := Color(0.98, 0.52, 0.28)
const HORIZON_NIGHT := Color(0.04, 0.06, 0.12)
const GROUND_DAY := Color(0.22, 0.27, 0.2)
const GROUND_NIGHT := Color(0.02, 0.025, 0.03)
const SUN_DAY := Color(1.0, 0.96, 0.88)
const SUN_DUSK := Color(1.0, 0.55, 0.3)

# Погода (керує weather.gd): 0 — ясно, 1 — суцільні грозові хмари.
const STORM_SKY := Color(0.34, 0.37, 0.41)
const STORM_HORIZON := Color(0.5, 0.53, 0.56)
var overcast := 0.0
var fog_mult := 1.0                 # дощ і злива згущують туман
var flash := 0.0                    # спалах блискавки (0..1)

var t := START_TIME
var darkness := 0.0                 # 0 — ясний день, 1 — глибока ніч
var is_night := false

var _env: Environment = null
var _sky: ProceduralSkyMaterial = null
var _sun: DirectionalLight3D = null
var _moon: DirectionalLight3D = null
var _stars_mat: StandardMaterial3D = null
var _lamps: Array = []
var _windows: StandardMaterial3D = null
var _sky_timer := 0.0

func setup(env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D, moon: DirectionalLight3D) -> void:
	_env = env
	_sky = sky
	_sun = sun
	_moon = moon
	_build_stars()
	_apply(0.0, true)

func bind_town(town: Node) -> void:
	if town.has_meta("lamps"):
		_lamps = town.get_meta("lamps")
	if town.has_meta("windows"):
		_windows = town.get_meta("windows")
	_update_lights(0.0, true)

func _process(delta: float) -> void:
	if _env == null:
		return
	t = fposmod(t + delta / CYCLE, 1.0)
	_apply(delta, false)

func sun_angle() -> float:
	if t < DAY_PART:
		return t / DAY_PART * PI
	return PI + (t - DAY_PART) / (1.0 - DAY_PART) * PI

# Хвилини від півночі для годинника на екрані.
func clock_minutes() -> int:
	var hours := 0.0
	if t < DAY_PART:
		hours = 6.0 + t / DAY_PART * 14.0
	else:
		hours = 20.0 + (t - DAY_PART) / (1.0 - DAY_PART) * 10.0
	return int(fposmod(hours, 24.0) * 60.0)

func _apply(delta: float, force: bool) -> void:
	var a := sun_angle()
	var e := sin(a)                                    # висота сонця над горизонтом
	var sdir := Vector3(cos(a), sin(a), 0.35).normalized()
	_sun.basis = Basis.looking_at(-sdir, Vector3.UP)
	_moon.basis = Basis.looking_at(sdir, Vector3.UP)  # місяць — з протилежного боку неба

	var day := smoothstep(-0.04, 0.22, e)
	var night := smoothstep(-0.04, 0.22, -e)
	_sun.light_energy = 1.3 * day * (1.0 - 0.78 * overcast)
	_sun.light_color = SUN_DUSK.lerp(SUN_DAY, smoothstep(0.0, 0.4, e))
	_sun.visible = day > 0.001
	_sun.shadow_enabled = day > 0.02 and overcast < 0.75   # під хмарами тіні розмиті — вимикаємо
	_moon.light_energy = 0.34 * night * (1.0 - 0.7 * overcast)
	_moon.visible = night > 0.001
	_moon.shadow_enabled = night > 0.02 and not _sun.shadow_enabled

	darkness = 1.0 - smoothstep(-0.12, 0.2, e)
	var dusk := clampf(1.0 - absf(e) / 0.3, 0.0, 1.0)
	var horizon := HORIZON_DAY.lerp(HORIZON_NIGHT, darkness).lerp(HORIZON_DUSK, dusk * 0.7 * (1.0 - darkness * 0.6))
	var night_dim := 1.0 - darkness * 0.85
	horizon = horizon.lerp(STORM_HORIZON * night_dim, overcast * 0.85)

	_env.ambient_light_sky_contribution = lerpf(1.0, 0.25, darkness)
	_env.ambient_light_energy = lerpf(0.9, 0.75, darkness) * (1.0 - 0.25 * overcast) + flash * 2.5
	_env.fog_light_color = horizon.lerp(Color(0.85, 0.88, 1.0), flash)
	_env.fog_density = lerpf(0.00127, 0.0045, darkness) * fog_mult # промальовка втричі далі (було 0.0038 → 0.013)

	# Небо перемальовується недешево — оновлюємо 4 рази на секунду.
	_sky_timer -= delta
	if force or _sky_timer <= 0.0:
		_sky_timer = 0.25
		_sky.sky_top_color = TOP_DAY.lerp(TOP_NIGHT, darkness).lerp(STORM_SKY * night_dim, overcast * 0.9)
		_sky.sky_horizon_color = horizon
		_sky.ground_horizon_color = horizon.darkened(0.15)
		_sky.ground_bottom_color = GROUND_DAY.lerp(GROUND_NIGHT, darkness)

	if _stars_mat != null:
		_stars_mat.albedo_color.a = smoothstep(0.55, 0.95, darkness) * (1.0 - smoothstep(0.2, 0.6, overcast))

	_update_lights(delta, force)

	if not is_night and darkness > 0.7:
		is_night = true
		if not force:
			phase_changed.emit(true)
	elif is_night and darkness < 0.3:
		is_night = false
		if not force:
			phase_changed.emit(false)

func _update_lights(delta: float, force: bool) -> void:
	for lamp in _lamps:
		if not is_instance_valid(lamp):
			continue
		var threshold: float = lamp.get_meta("threshold", 0.5)
		var level: float = lamp.get_meta("level", 0.0)
		var want := 1.0 if darkness > threshold else 0.0
		level = want if force else move_toward(level, want, delta * 1.5)
		lamp.set_meta("level", level)
		var shown := level
		# Деякі ліхтарі старі — блимають.
		if lamp.get_meta("flicker", false) and level > 0.5 and randf() < 0.08:
			shown = randf_range(0.0, 0.35)
		var light: SpotLight3D = lamp.get_meta("light")
		var mat: StandardMaterial3D = lamp.get_meta("mat")
		light.visible = shown > 0.02
		light.light_energy = shown * 2.6
		mat.emission_energy_multiplier = shown * 4.0
	if _windows != null:
		_windows.emission_energy_multiplier = smoothstep(0.3, 0.8, darkness) * 2.2

func _build_stars() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 1.6)
	_stars_mat = StandardMaterial3D.new()
	_stars_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stars_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stars_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_stars_mat.albedo_color = Color(1, 1, 1, 0)
	_stars_mat.set("disable_fog", true) # Godot 4.2+: туман не ховає зорі
	quad.material = _stars_mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = 350
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in mm.instance_count:
		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.08, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
		var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
		var basis := Basis.looking_at(dir, up).scaled(Vector3.ONE * rng.randf_range(0.5, 1.6))
		mm.set_instance_transform(i, Transform3D(basis, dir * 420.0))

	var node := MultiMeshInstance3D.new()
	node.name = "Stars"
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(node)
