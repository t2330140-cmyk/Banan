extends Node

# Погода: ясно → хмарно → дощ → злива → гроза → штормовий вітер.
# Хост вирішує, яка зараз погода, коли б'є блискавка і яке дерево ламає вітер,
# і розсилає це всім гравцям — у всіх однакова картина.
#
# Що робить погода:
#   • Дощ і злива — краплі навколо камери, шум дощу, густіший туман (гірше видно).
#   • Хмари — темніше небо, слабше сонце, без тіней.
#   • Сильний вітер — дерева гнуться і хитаються, вітер завиває голосніше.
#   • Гроза — блискавки зі спалахом і громом (звук запізнюється з відстанню).
#     Блискавка може влучити в дерево (воно падає) або вдарити гравця поруч.
#   • Шторм — вітер ламає дерева: вони тріщать і падають за вітром,
#     придавлюють гравців і зомбі та лишаються лежати як перешкода.

const FX := preload("res://scripts/fx.gd")

const STATES := {
	"clear":      { "name": "ЯСНО",   "rain": 0.0,  "wind": 0.12, "overcast": 0.0,  "weight": 3.0 },
	"cloudy":     { "name": "ХМАРНО", "rain": 0.0,  "wind": 0.3,  "overcast": 0.55, "weight": 2.5 },
	"rain":       { "name": "ДОЩ",    "rain": 0.45, "wind": 0.35, "overcast": 0.75, "weight": 2.0 },
	"heavy_rain": { "name": "ЗЛИВА",  "rain": 1.0,  "wind": 0.5,  "overcast": 0.9,  "weight": 1.3 },
	"storm":      { "name": "ГРОЗА",  "rain": 1.0,  "wind": 0.8,  "overcast": 1.0,  "weight": 1.0 },
	"windstorm":  { "name": "ШТОРМ",  "rain": 0.2,  "wind": 1.0,  "overcast": 0.7,  "weight": 1.0 },
}

const FIRST_CHANGE := 50.0          # перша зміна погоди — через 50 с після старту
const DURATION_MIN := 70.0
const DURATION_MAX := 150.0
const BLEND_TIME := 12.0            # за скільки секунд погода плавно перетікає в нову
const RESYNC_EVERY := 20.0

# Падіння дерев
const TREE_DAMAGE := 55.0
const TREE_ZOMBIE_DAMAGE := 400.0
const TREE_HIT_WIDTH := 1.7
const MAX_FALLEN := 90
# Блискавка
const LIGHTNING_DAMAGE := 40.0
const LIGHTNING_RADIUS := 4.0

var game = null
var state := "clear"
var rain := 0.0                     # 0..1 — сила дощу
var wind := 0.12                    # 0..1 — сила вітру
var overcast := 0.0                 # 0..1 — хмарність
var wind_angle := 0.0               # напрямок, КУДИ дме вітер (радіани в площині XZ)
var gust := 0.0                     # пориви 0..~1.2

var _flash := 0.0
var _time := 0.0
var _change_timer := FIRST_CHANGE
var _resync_timer := RESYNC_EVERY
var _tree_timer := 6.0
var _bolt_timer := 5.0
var _fx_timer := 0.0
var _fallen := 0

var _rain_fx: GPUParticles3D = null
var _rain_mat: ParticleProcessMaterial = null
var _drop_mat: StandardMaterial3D = null
var _rain_sound: AudioStreamPlayer = null
var _flash_rect: ColorRect = null
var _bolt_light: DirectionalLight3D = null

func _ready() -> void:
	game = get_parent()
	wind_angle = float(int(game.seed_value) % 628) / 100.0
	var st: Dictionary = STATES[state]
	rain = st["rain"]
	wind = st["wind"]
	overcast = st["overcast"]
	_build_rain()
	_build_flash()
	_rain_sound = AudioStreamPlayer.new()
	_rain_sound.name = "RainSound"
	_rain_sound.stream = Sfx.get_stream("rain")
	_rain_sound.volume_db = -80.0
	add_child(_rain_sound)
	_rain_sound.play()

# Назва для годинника на екрані.
func label() -> String:
	return str(STATES[state]["name"])

func wind_dir() -> Vector2:
	return Vector2(cos(wind_angle), sin(wind_angle))

# Наскільки голосніше завиває вітер (дБ) — використовує game.gd.
func wind_db() -> float:
	return wind * 12.0 * (0.6 + 0.4 * gust) - 1.5

func _process(delta: float) -> void:
	_time += delta
	var st: Dictionary = STATES[state]
	var step := delta / BLEND_TIME
	rain = move_toward(rain, float(st["rain"]), step)
	wind = move_toward(wind, float(st["wind"]), step)
	overcast = move_toward(overcast, float(st["overcast"]), step)
	gust = clampf(0.6 + 0.35 * sin(_time * 0.7) * sin(_time * 0.23 + 1.0) + 0.15 * sin(_time * 1.9 + 0.4), 0.0, 1.2)
	_apply_visuals(delta)
	if multiplayer.is_server():
		_host_tick(delta)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if _rain_sound != null and not _rain_sound.playing:
			_rain_sound.play()

# ---------- Вигляд і звук ----------

func _apply_visuals(delta: float) -> void:
	var dn = game.day_night
	var darkness := 0.0
	if dn != null:
		dn.overcast = overcast
		dn.fog_mult = 1.0 + rain * 2.6 + overcast * 0.5
		dn.flash = _flash
		darkness = dn.darkness

	if _flash_rect != null:
		_flash_rect.visible = _flash > 0.01
		_flash_rect.color = Color(0.88, 0.92, 1.0, _flash * 0.42)
	if _bolt_light != null:
		_bolt_light.visible = _flash > 0.01
		_bolt_light.light_energy = _flash * 2.2

	# Рослини: сила гойдання + нахил за вітром.
	var mats: Array = WorldGen.foliage_materials
	if mats.size() >= 2:
		var strength := wind * (0.6 + 0.4 * gust)
		var lean := wind_dir() * maxf(0.0, wind - 0.4) * 1.2 * (0.45 + 0.55 * gust)
		var leaf: ShaderMaterial = mats[0]
		var grass: ShaderMaterial = mats[1]
		leaf.set_shader_parameter("wind", 0.11 * (1.0 + strength * 3.5))
		leaf.set_shader_parameter("speed", 1.1 * (1.0 + strength * 1.4))
		leaf.set_shader_parameter("lean", lean)
		grass.set_shader_parameter("wind", 0.09 * (1.0 + strength * 2.5))
		grass.set_shader_parameter("speed", 2.1 * (1.0 + strength * 1.2))
		grass.set_shader_parameter("lean", lean * 0.35)

	# Дощ ходить за камерою.
	var cam := get_viewport().get_camera_3d()
	var wd := wind_dir()
	if cam != null and _rain_fx != null:
		var fwd := -cam.global_transform.basis.z
		fwd.y = 0.0
		var ahead := fwd.normalized() * 5.0 if fwd.length() > 0.01 else Vector3.ZERO
		var upwind := -Vector3(wd.x, 0.0, wd.y) * wind * 7.0
		_rain_fx.global_position = cam.global_position + ahead + upwind + Vector3.UP * 13.0
	if _rain_fx != null:
		_rain_fx.emitting = rain > 0.02
		_rain_fx.amount_ratio = clampf(rain, 0.0, 1.0)

	# Параметри часток і кольору оновлюємо 4 рази на секунду — так дешевше.
	_fx_timer -= delta
	if _fx_timer <= 0.0:
		_fx_timer = 0.25
		if _rain_mat != null:
			var push := wind * 13.0 * (0.6 + 0.4 * gust)
			_rain_mat.gravity = Vector3(wd.x * push, -14.0, wd.y * push)
		if _drop_mat != null:
			var lit := 1.0 - darkness * 0.65
			_drop_mat.albedo_color = Color(0.72 * lit, 0.78 * lit, 0.88 * lit, lerpf(0.4, 0.22, darkness))

	if _rain_sound != null:
		_rain_sound.volume_db = -80.0 if rain < 0.01 else linear_to_db(rain) - 3.0

func _build_rain() -> void:
	_rain_fx = GPUParticles3D.new()
	_rain_fx.name = "Rain"
	_rain_fx.amount = 2400
	_rain_fx.lifetime = 1.1
	_rain_fx.preprocess = 1.0
	_rain_fx.local_coords = false
	_rain_fx.emitting = false
	_rain_fx.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	_rain_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_rain_mat = ParticleProcessMaterial.new()
	_rain_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_rain_mat.emission_box_extents = Vector3(22.0, 1.0, 22.0)
	_rain_mat.direction = Vector3(0, -1, 0)
	_rain_mat.spread = 2.0
	_rain_mat.initial_velocity_min = 20.0
	_rain_mat.initial_velocity_max = 25.0
	_rain_mat.gravity = Vector3(0, -14.0, 0)
	_rain_fx.process_material = _rain_mat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.03, 0.85)
	_drop_mat = StandardMaterial3D.new()
	_drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drop_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_drop_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	_drop_mat.billboard_keep_scale = true
	_drop_mat.albedo_color = Color(0.72, 0.78, 0.88, 0.4)
	quad.material = _drop_mat
	_rain_fx.draw_pass_1 = quad
	add_child(_rain_fx)

func _build_flash() -> void:
	var layer := CanvasLayer.new()
	layer.name = "LightningFlash"
	layer.layer = 4
	add_child(layer)
	_flash_rect = ColorRect.new()
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(0.88, 0.92, 1.0, 0.0)
	_flash_rect.visible = false
	layer.add_child(_flash_rect)
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_bolt_light = DirectionalLight3D.new()
	_bolt_light.name = "LightningLight"
	_bolt_light.light_color = Color(0.8, 0.86, 1.0)
	_bolt_light.light_energy = 0.0
	_bolt_light.shadow_enabled = false
	_bolt_light.visible = false
	_bolt_light.basis = Basis.looking_at(Vector3(0.2, -1.0, 0.3).normalized(), Vector3.FORWARD)
	add_child(_bolt_light)

# ---------- Хост: розклад погоди, дерев і блискавок ----------

func _host_tick(delta: float) -> void:
	_change_timer -= delta
	if _change_timer <= 0.0:
		_change_timer = randf_range(DURATION_MIN, DURATION_MAX)
		var next := _pick_next()
		var ang := wind_angle + randf_range(-0.8, 0.8)
		_weather_rpc.rpc(next, ang)
		_set_weather(next, ang)

	_resync_timer -= delta
	if _resync_timer <= 0.0:
		_resync_timer = RESYNC_EVERY
		if multiplayer.get_peers().size() > 0:
			_weather_rpc.rpc(state, wind_angle)

	if (state == "storm" or state == "windstorm") and wind > 0.6:
		_tree_timer -= delta
		if _tree_timer <= 0.0:
			_tree_timer = randf_range(3.5, 8.0) if state == "windstorm" else randf_range(10.0, 20.0)
			_break_random_tree()

	if state == "storm" and overcast > 0.8:
		_bolt_timer -= delta
		if _bolt_timer <= 0.0:
			_bolt_timer = randf_range(5.0, 14.0)
			_strike()

func _pick_next() -> String:
	var total := 0.0
	for key in STATES:
		if key != state:
			total += float(STATES[key]["weight"])
	var r := randf() * total
	for key in STATES:
		if key == state:
			continue
		r -= float(STATES[key]["weight"])
		if r <= 0.0:
			return key
	return "clear"

@rpc("authority", "call_remote", "reliable")
func _weather_rpc(next: String, ang: float) -> void:
	_set_weather(next, ang)

func _set_weather(next: String, ang: float) -> void:
	if not STATES.has(next):
		return
	var changed := next != state
	state = next
	wind_angle = ang
	if changed:
		_announce()

func _announce() -> void:
	var controls = game.controls
	if controls == null:
		return
	match state:
		"clear":
			controls.toast("РОЗПОГОДЖУЄТЬСЯ", Style.PRIMARY, 3.0)
		"cloudy":
			controls.toast("НАБІГАЮТЬ ХМАРИ", Style.MUTED, 3.0)
		"rain":
			controls.toast("ПОЧАВСЯ ДОЩ", Style.ACCENT, 3.0)
		"heavy_rain":
			controls.toast("ЗЛИВА\nВидимість погіршилась", Style.ACCENT, 4.0)
		"storm":
			controls.toast("ГРОЗА\nСтережись блискавок і падаючих дерев!", Style.DANGER, 5.0)
		"windstorm":
			controls.toast("ШТОРМОВИЙ ВІТЕР\nДерева ламаються — тримайся подалі від лісу!", Style.DANGER, 5.0)

func _alive_players() -> Array:
	var list := []
	for p in get_tree().get_nodes_in_group("players"):
		if p.get("alive") == true:
			list.append(p)
	return list

func _break_random_tree() -> void:
	if _fallen >= MAX_FALLEN:
		return
	var players := _alive_players()
	if players.is_empty():
		return
	var center: Vector3 = players[randi() % players.size()].global_position
	var list: Array = WorldGen.tree_list
	var candidates := []
	for i in list.size():
		var t: Dictionary = list[i]
		if t["fallen"]:
			continue
		var p: Vector3 = t["pos"]
		var d := Vector2(p.x - center.x, p.z - center.z).length()
		if d > 12.0 and d < 80.0:
			candidates.append(i)
	if candidates.is_empty():
		return
	var idx: int = candidates[randi() % candidates.size()]
	var ang := wind_angle + randf_range(-0.45, 0.45)
	_tree_fall_rpc.rpc(idx, ang)
	_tree_fall(idx, ang)

func _strike() -> void:
	var players := _alive_players()
	var center := Vector3.ZERO
	if not players.is_empty():
		center = players[randi() % players.size()].global_position
	var a := randf() * TAU
	var dist := randf_range(25.0, 160.0)
	if randf() < 0.12:
		dist = randf_range(6.0, 20.0)         # зрідка — зовсім поруч
	var x := center.x + cos(a) * dist
	var z := center.z + sin(a) * dist
	var pos := Vector3(x, game.ground_height(x, z), z)

	# Блискавка любить дерева.
	var tree_idx := -1
	if randf() < 0.55:
		var best := 14.0
		var list: Array = WorldGen.tree_list
		for i in list.size():
			var t: Dictionary = list[i]
			if t["fallen"]:
				continue
			var p: Vector3 = t["pos"]
			var d := Vector2(p.x - x, p.z - z).length()
			if d < best:
				best = d
				tree_idx = i
		if tree_idx >= 0:
			pos = list[tree_idx]["pos"]
	var fall_ang := wind_angle + randf_range(-0.6, 0.6)
	_lightning_rpc.rpc(pos, tree_idx, fall_ang)
	_lightning(pos, tree_idx, fall_ang)

	for p in players:
		var d: float = p.global_position.distance_to(pos)
		if d < LIGHTNING_RADIUS:
			p.take_damage(LIGHTNING_DAMAGE * (1.0 - 0.5 * d / LIGHTNING_RADIUS))
	for zid in game.zombies.keys():
		var zombie = game.zombies.get(zid)
		if zombie == null or not is_instance_valid(zombie) or zombie.get("alive") != true:
			continue
		if zombie.global_position.distance_to(pos) < LIGHTNING_RADIUS:
			game.apply_hit(int(zid), 250.0, 1, false)

# ---------- Блискавка ----------

@rpc("authority", "call_remote", "reliable")
func _lightning_rpc(pos: Vector3, tree_idx: int, fall_ang: float) -> void:
	_lightning(pos, tree_idx, fall_ang)

func _lightning(pos: Vector3, tree_idx: int, fall_ang: float) -> void:
	var tw := create_tween()
	_flash = 1.0
	tw.tween_property(self, "_flash", 0.2, 0.07)
	tw.tween_property(self, "_flash", 0.9, 0.05)
	tw.tween_property(self, "_flash", 0.0, 0.55)
	_spawn_bolt(pos)
	FX.smoke_puff(game, pos + Vector3.UP * 0.6, Color(0.2, 0.2, 0.22, 0.7), 1.3, 3.0, 2.2)

	var listener := pos + Vector3(9999, 0, 0)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		listener = cam.global_position
	var d := listener.distance_to(pos)
	var delay := clampf(d / 343.0, 0.05, 3.0)    # звук летить повільніше за світло
	var vol := lerpf(5.0, -12.0, clampf(d / 260.0, 0.0, 1.0))
	get_tree().create_timer(delay).timeout.connect(_play_thunder.bind(vol))
	var lp = game.local_player
	if lp != null and is_instance_valid(lp) and d < 45.0:
		lp.add_shake((1.0 - d / 45.0) * 0.9)

	if tree_idx >= 0:
		_tree_fall(tree_idx, fall_ang)

func _play_thunder(vol: float) -> void:
	Sfx.play(self, "thunder", vol, randf_range(0.9, 1.1))

func _spawn_bolt(pos: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	var side := Vector3.RIGHT
	if cam != null:
		var to_cam := cam.global_position - pos
		to_cam.y = 0.0
		if to_cam.length() > 0.1:
			side = to_cam.normalized().cross(Vector3.UP)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := pos + Vector3(randf_range(-25.0, 25.0), 150.0, randf_range(-25.0, 25.0))
	var pts := [top]
	var segs := 16
	for i in range(1, segs):
		var k := float(i) / segs
		var p: Vector3 = top.lerp(pos, k)
		p += Vector3(randf_range(-4.0, 4.0), randf_range(-2.0, 2.0), randf_range(-4.0, 4.0)) * (1.0 - k * 0.6)
		pts.append(p)
	pts.append(pos)
	_bolt_strip(im, pts, side, 0.55)
	# Одне-два відгалуження.
	for b in randi_range(1, 2):
		var start_i := randi_range(3, segs - 5)
		var br := [pts[start_i]]
		var dir := Vector3(randf_range(-1.0, 1.0), -1.0, randf_range(-1.0, 1.0)).normalized()
		for j in 5:
			br.append((br[-1] as Vector3) + dir * randf_range(5.0, 9.0) + Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0)))
		_bolt_strip(im, br, side, 0.28)
	im.surface_end()

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.92, 0.95, 1.0, 1.0)
	mat.set("disable_fog", true)
	var mi := MeshInstance3D.new()
	mi.name = "Bolt"
	mi.mesh = im
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.15, 0.08)
	tw.tween_property(mat, "albedo_color:a", 1.0, 0.05)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(mi.queue_free)

func _bolt_strip(im: ImmediateMesh, pts: Array, side: Vector3, width: float) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var wa := side * width * (1.0 - float(i) / pts.size() * 0.5)
		var wb := side * width * (1.0 - float(i + 1) / pts.size() * 0.5)
		im.surface_add_vertex(a - wa)
		im.surface_add_vertex(a + wa)
		im.surface_add_vertex(b + wb)
		im.surface_add_vertex(a - wa)
		im.surface_add_vertex(b + wb)
		im.surface_add_vertex(b - wb)

# ---------- Падіння дерева ----------

@rpc("authority", "call_remote", "reliable")
func _tree_fall_rpc(idx: int, ang: float) -> void:
	_tree_fall(idx, ang)

func _hide_instance(item: Array) -> void:
	if item.size() < 6:
		return
	var node = item[4]
	if node == null or not is_instance_valid(node):
		return
	var i: int = item[5]
	var p: Vector3 = item[0]
	node.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), p - node.position))

func _tree_fall(idx: int, ang: float) -> void:
	var list: Array = WorldGen.tree_list
	if idx < 0 or idx >= list.size():
		return
	var t: Dictionary = list[idx]
	if t["fallen"]:
		return
	t["fallen"] = true
	_fallen += 1
	_hide_instance(t["near"])
	_hide_instance(t["far"])
	var col = t["col"]
	if col != null and is_instance_valid(col):
		col.set_deferred("disabled", true)

	var kind: int = t["kind"]
	var pos: Vector3 = t["pos"]
	var s: float = t["s"]
	var sy: float = t["sy"]
	var mesh: Mesh = WorldGen.tree_meshes[kind]
	var dir := Vector3(cos(ang), 0.0, sin(ang))
	var height := maxf(4.0, mesh.get_aabb().end.y * sy)

	# Копія дерева (один екземпляр MultiMesh — щоб працював той самий матеріал з відтінком).
	var pivot := Node3D.new()
	pivot.name = "FallingTree"
	game.add_child(pivot)
	pivot.global_position = pos
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, float(t["yaw"])) * Basis.from_scale(Vector3(s, sy, s)), Vector3.ZERO))
	mm.set_instance_color(0, Color.WHITE)
	mm.set_instance_custom_data(0, t["tint"])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = WorldGen.foliage_materials[0]
	pivot.add_child(mi)

	Sfx.play_at(game, "tree_crack", pos + Vector3.UP * 3.0, 3.0, 10.0, 90.0)

	# Обертання навколо осі UP×dir нахиляє верхівку саме в бік dir.
	var axis := Vector3.UP.cross(dir).normalized()
	var tilt := func(a: float) -> void:
		if is_instance_valid(pivot):
			pivot.basis = Basis(axis, a)
	var tw := pivot.create_tween()
	tw.tween_interval(0.6)
	tw.tween_method(tilt, 0.0, 0.07, 0.35)                     # хитнулося
	tw.tween_method(tilt, 0.07, 0.03, 0.25)
	tw.tween_method(tilt, 0.03, deg_to_rad(84.0), 1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_tree_landed.bind(pos, dir, height, kind, s))
	tw.tween_method(tilt, deg_to_rad(84.0), deg_to_rad(79.0), 0.14).set_ease(Tween.EASE_OUT)
	tw.tween_method(tilt, deg_to_rad(79.0), deg_to_rad(85.0), 0.22).set_ease(Tween.EASE_IN)

func _tree_landed(pos: Vector3, dir: Vector3, height: float, kind: int, s: float) -> void:
	var mid := pos + dir * height * 0.5
	Sfx.play_at(game, "tree_fall", mid, 5.0, 12.0, 110.0)
	for i in 5:
		var p := pos + dir * height * randf_range(0.25, 0.95) + Vector3.UP * 0.5
		FX.smoke_puff(game, p, Color(0.55, 0.5, 0.42, 0.55), 1.4, 1.2, 1.8)
	var lp = game.local_player
	if lp != null and is_instance_valid(lp):
		var d: float = lp.global_position.distance_to(mid)
		if d < 30.0:
			lp.add_shake((1.0 - d / 30.0) * 0.8)

	# Повалений стовбур лишається лежати — через нього не пройти й не проїхати.
	var r: float = float(WorldGen.KIND_TRUNK_R[kind]) * s
	var body := StaticBody3D.new()
	body.name = "FallenTrunk"
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(r * 2.0, r * 2.0, height * 0.65)
	cs.shape = box
	body.add_child(cs)
	game.add_child(body)
	body.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), pos + dir * height * 0.33 + Vector3.UP * (r + 0.25))

	if multiplayer.is_server():
		_crush(pos, dir, height)

func _crush(pos: Vector3, dir: Vector3, height: float) -> void:
	var a := Vector2(pos.x, pos.z)
	var b := a + Vector2(dir.x, dir.z) * height * 0.95
	for p in _alive_players():
		var gp: Vector3 = p.global_position
		if WorldGen.dist_to_segment(Vector2(gp.x, gp.z), a, b) < TREE_HIT_WIDTH:
			p.take_damage(TREE_DAMAGE)
	for zid in game.zombies.keys():
		var zombie = game.zombies.get(zid)
		if zombie == null or not is_instance_valid(zombie) or zombie.get("alive") != true:
			continue
		var zp: Vector3 = zombie.global_position
		if WorldGen.dist_to_segment(Vector2(zp.x, zp.z), a, b) < TREE_HIT_WIDTH + 0.3:
			game.apply_hit(int(zid), TREE_ZOMBIE_DAMAGE, 1, false)
