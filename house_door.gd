class_name HouseDoor
extends Node3D

# Інтерактивні двері покинутого будинку (оптимізовані: 1-2 об'єкти + плавний розмах + вибивання зомбі).

const SWING_SPEED := 7.5
const VIEW_DIST := 260.0
const OPEN_RAD := 1.62   # ~93 градуси

var door_id := 0
var is_open := false
var open_angle := OPEN_RAD
var door_width := 1.15
var door_height := 2.22
var is_exterior := true

var _pivot: Node3D = null
var _col: CollisionShape3D = null
var _angle := 0.0
var _target_angle := 0.0
var _leaf_w := 1.0
var _bash_hits := 0
var _shake_t := 0.0

func build(mats: Dictionary, w: float, h: float, wall_t: float, exterior: bool, swing_dir: float, start_open := false, with_glass := false, wood_mat: Material = null) -> void:
	door_width = w
	door_height = h
	is_exterior = exterior
	open_angle = OPEN_RAD * (1.0 if swing_dir >= 0.0 else -1.0)
	add_to_group("house_doors")

	var trim_mat: Material = mats.get("door_frame", mats["wood"])
	var leaf_mat: Material = wood_mat if wood_mat != null else (mats.get("door_ext", mats["wood"]) if exterior else mats.get("door_int", mats["wood"]))
	var inset_mat: Material = mats.get("door_panel", mats["plank"])
	var metal_mat: Material = mats["metal"]

	# ---- Оптимізована дверна коробка (об'єднана в 1 сітку) ----
	var jamb_w := 0.07
	var frame_d := wall_t + 0.05
	var fst := SurfaceTool.new()
	fst.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_box(fst, Vector3(jamb_w, h, frame_d), Vector3(-w * 0.5 + jamb_w * 0.5, h * 0.5, 0.0))
	_st_box(fst, Vector3(jamb_w, h, frame_d), Vector3(w * 0.5 - jamb_w * 0.5, h * 0.5, 0.0))
	_st_box(fst, Vector3(w + 0.14, 0.09, frame_d + 0.02), Vector3(0.0, h - 0.035, 0.0))
	_st_box(fst, Vector3(w, 0.03, frame_d + 0.04), Vector3(0.0, 0.015, 0.0))
	var fmi := MeshInstance3D.new()
	fmi.mesh = fst.commit()
	fmi.material_override = trim_mat
	fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fmi.visibility_range_end = VIEW_DIST
	add_child(fmi)

	# ---- Петля і дверне полотно ----
	_leaf_w = maxf(0.65, w - jamb_w * 2.0 - 0.01)
	var leaf_h := h - 0.09
	var leaf_t := 0.065 if exterior else 0.05

	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	_pivot.position = Vector3(-w * 0.5 + jamb_w + 0.005, 0.0, 0.0)
	add_child(_pivot)

	var cx := _leaf_w * 0.5
	var cy := leaf_h * 0.5 + 0.025

	# Основне полотно дверей (1 сітка)
	var lst := SurfaceTool.new()
	lst.begin(Mesh.PRIMITIVE_TRIANGLES)
	if with_glass and exterior:
		var lower_h := leaf_h * 0.56
		_st_box(lst, Vector3(_leaf_w, lower_h, leaf_t), Vector3(cx, lower_h * 0.5 + 0.025, 0.0))
		_st_box(lst, Vector3(_leaf_w, 0.18, leaf_t), Vector3(cx, leaf_h - 0.065, 0.0))
		var sw := 0.17
		var wh := leaf_h - lower_h - 0.18
		var wy := 0.025 + lower_h + wh * 0.5
		_st_box(lst, Vector3(sw, wh, leaf_t), Vector3(sw * 0.5, wy, 0.0))
		_st_box(lst, Vector3(sw, wh, leaf_t), Vector3(_leaf_w - sw * 0.5, wy, 0.0))
		# Коса дошка поперек розбитого віконця дверей
		_st_box_rot(lst, Vector3(_leaf_w * 0.88, 0.12, 0.03), Vector3(cx, wy, leaf_t * 0.55), Vector3(0.0, 0.0, 0.28))
	else:
		_st_box(lst, Vector3(_leaf_w, leaf_h, leaf_t), Vector3(cx, cy, 0.0))
	var lmi := MeshInstance3D.new()
	lmi.mesh = lst.commit()
	lmi.material_override = leaf_mat
	lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lmi.visibility_range_end = VIEW_DIST
	_pivot.add_child(lmi)

	# Філенки (1 сітка)
	var pst := SurfaceTool.new()
	pst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pw := _leaf_w - 0.28
	_st_box(pst, Vector3(pw, leaf_h * 0.30, leaf_t + 0.016), Vector3(cx, leaf_h * 0.25, 0.0))
	if not (with_glass and exterior):
		_st_box(pst, Vector3(pw, leaf_h * 0.30, leaf_t + 0.016), Vector3(cx, leaf_h * 0.72, 0.0))
	var pmi := MeshInstance3D.new()
	pmi.mesh = pst.commit()
	pmi.material_override = inset_mat
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pmi.visibility_range_end = 120.0
	_pivot.add_child(pmi)

	# Металеві ручки і петлі (1 сітка)
	var hst := SurfaceTool.new()
	hst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := _leaf_w - 0.13
	var hy := 1.02
	for side in [-1.0, 1.0]:
		var pz: float = side * (leaf_t * 0.5 + 0.008)
		_st_box(hst, Vector3(0.05, 0.16, 0.014), Vector3(hx, hy, pz))
		_st_box(hst, Vector3(0.11, 0.025, 0.05), Vector3(hx - 0.035, hy + 0.02, pz + side * 0.035))
	for py in [0.36, leaf_h - 0.34]:
		_st_box(hst, Vector3(0.032, 0.11, leaf_t + 0.024), Vector3(0.0, py, 0.0))
	var hmi := MeshInstance3D.new()
	hmi.mesh = hst.commit()
	hmi.material_override = metal_mat
	hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hmi.visibility_range_end = 90.0
	_pivot.add_child(hmi)

	# Фізична колізія дверного полотна
	var body := StaticBody3D.new()
	body.name = "DoorBody"
	body.set_meta("door_id", door_id)
	_col = CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(_leaf_w, leaf_h, 0.09)
	_col.shape = shape
	_col.position = Vector3(cx, cy, 0.0)
	body.add_child(_col)
	_pivot.add_child(body)

	is_open = start_open
	_target_angle = open_angle if is_open else 0.0
	_angle = _target_angle
	_pivot.rotation.y = _angle
	set_process(false)

static func _st_box(st: SurfaceTool, size: Vector3, pos: Vector3) -> void:
	_st_box_rot(st, size, pos, Vector3.ZERO)

static func _st_box_rot(st: SurfaceTool, size: Vector3, pos: Vector3, rot: Vector3) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var basis := Basis.from_euler(rot)
	var faces := [
		[Vector3(0, 0, 1), Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)],
		[Vector3(0, 0, -1), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz)],
		[Vector3(1, 0, 0), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz)],
		[Vector3(-1, 0, 0), Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz)],
		[Vector3(0, 1, 0), Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz)],
		[Vector3(0, -1, 0), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)],
	]
	for f in faces:
		var n: Vector3 = basis * (f[0] as Vector3)
		var p0: Vector3 = pos + basis * (f[1] as Vector3)
		var p1: Vector3 = pos + basis * (f[2] as Vector3)
		var p2: Vector3 = pos + basis * (f[3] as Vector3)
		var p3: Vector3 = pos + basis * (f[4] as Vector3)
		for p in [p0, p2, p1, p0, p3, p2]:
			st.set_normal(n)
			st.add_vertex(p)

func center_world() -> Vector3:
	return to_global(Vector3(0.0, 1.1, 0.0))

func leaf_world() -> Vector3:
	if _pivot == null:
		return center_world()
	return _pivot.to_global(Vector3(_leaf_w * 0.5, 1.1, 0.0))

func distance_to_point(p: Vector3) -> float:
	return minf(center_world().distance_to(p), leaf_world().distance_to(p))

func set_open(open: bool, play_sound := true) -> void:
	if is_open == open:
		return
	is_open = open
	_bash_hits = 0
	_target_angle = open_angle if is_open else 0.0
	set_process(true)
	if play_sound and is_inside_tree():
		var snd := "door_open" if is_open else "door_close"
		Sfx.play_at(self, snd, center_world(), -3.0, 4.0, 26.0)

# Зомбі таранить зачинені двері: на 2-3 удар вони з гуркотом розчиняються!
func zombie_bash(power := 1) -> bool:
	if is_open:
		return false
	_bash_hits += power
	_shake_t = 0.22
	set_process(true)
	if is_inside_tree():
		Sfx.play_at(self, "door_bash", center_world(), -1.5, 5.0, 34.0)
	if _bash_hits >= 3:
		set_open(true, false)
		return true
	return false

func toggle(play_sound := true) -> void:
	set_open(not is_open, play_sound)

func _process(delta: float) -> void:
	if _pivot == null:
		set_process(false)
		return
	var diff := _target_angle - _angle
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)
		_pivot.rotation.y = _angle + sin(_shake_t * 55.0) * 0.06
		if absf(diff) <= 0.005 and _shake_t <= 0.0:
			_pivot.rotation.y = _angle
			set_process(false)
		return
	if absf(diff) <= 0.005:
		_angle = _target_angle
		_pivot.rotation.y = _angle
		if _col != null:
			_col.disabled = false
		set_process(false)
		return
	if _col != null:
		_col.disabled = absf(diff) > 0.14
	var step := minf(absf(diff), maxf(absf(diff) * SWING_SPEED, 1.8) * delta)
	_angle += signf(diff) * step
	_pivot.rotation.y = _angle
