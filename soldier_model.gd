extends Node3D

# Процедурна модель бійця (людина з автоматом), зібрана з простих фігур — без файлів моделей.
# Анімує: ходьбу, нахил корпусу й автомата за прицілом, прицілювання з плеча,
# віддачу і спалах при пострілі, перезарядку та падіння при смерті.

var color := Color("4ce58a")
var aim_pitch := 0.0
var aiming := false
var reloading := false
var alive := true
var char_skin := ""
var ak_skin := ""
const SKINS := preload("res://scripts/skins.gd")
const WEAPON_MODELS := preload("res://scripts/weapon_models.gd")

const SKIN := Color(0.86, 0.68, 0.54)
const PANTS := Color(0.24, 0.27, 0.21)
const BOOTS := Color(0.12, 0.1, 0.08)
const HELMET := Color(0.3, 0.34, 0.25)
const VEST := Color(0.19, 0.21, 0.17)
const METAL := Color(0.13, 0.14, 0.15)
const POLYMER := Color(0.24, 0.21, 0.16)

const ARM_UPPER := 0.31
const ARM_FORE := 0.31
const SHOULDER_X := 0.23

# Положення автомата відносно лінії плечей.
const HIP_RIFLE_POS := Vector3(0.12, -0.17, -0.26)
const HIP_RIFLE_ROT := Vector3(-0.18, 0.12, 0.0)
const AIM_RIFLE_POS := Vector3(0.13, 0.05, -0.32)
const AIM_RIFLE_ROT := Vector3(0.0, 0.02, 0.0)

# Точки хвату на автоматі.
const GRIP_POINT := Vector3(0.0, -0.09, 0.1)
const GUARD_POINT := Vector3(0.0, -0.035, -0.24)
const MAG_POINT := Vector3(0.0, -0.17, -0.05)

var _upper: Node3D
var _aim: Node3D
var _head: Node3D
var _rifle: Node3D
var _hip_l: Node3D
var _hip_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _arms := {}
var _muzzle: Marker3D
var _flash_light: OmniLight3D
var _flash_mesh: MeshInstance3D

var _phase := 0.0
var _speed := 0.0
var _last_pos := Vector3.ZERO
var _aim_blend := 0.0
var _reload_blend := 0.0
var _kick := 0.0
var _flash_timer := 0.0
var _death := 0.0

func _ready() -> void:
	_build()
	_last_pos = global_position

# ---------- Побудова ----------

func _mat(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _box(parent: Node3D, dims: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dims
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

func _build() -> void:
	var look: Dictionary = SKINS.get_look(char_skin)
	var custom := char_skin != ""
	var gs: float = look["glow_suit"]
	var skin := _mat(SKIN, 0.7)
	var gloves := SKINS.mat(look["gloves"], 0.7, 0.0, gs) if custom else skin
	var shirt := SKINS.mat(look["shirt"], 0.85, 0.0, gs) if custom else _mat(color.darkened(0.15))
	var pants := SKINS.mat(look["pants"], 0.85, 0.0, gs)
	var boots := SKINS.mat(look["boots"], 0.6, 0.3 if custom else 0.0)
	var helmet := SKINS.mat(look["helmet"], 0.5 if custom else 0.75, 0.5 if custom else 0.0)
	var vest := SKINS.mat(look["vest"], 0.7, 0.4 if custom else 0.0)
	var pack := SKINS.mat(look["pack"]) if custom else _mat(color.darkened(0.45))

	# Ноги
	_hip_l = _pivot(self, Vector3(-0.11, 0.98, 0.0))
	_hip_r = _pivot(self, Vector3(0.11, 0.98, 0.0))
	for hip in [_hip_l, _hip_r]:
		_box(hip, Vector3(0.15, 0.46, 0.17), Vector3(0, -0.23, 0), pants)
		var knee := _pivot(hip, Vector3(0, -0.46, 0))
		_box(knee, Vector3(0.13, 0.44, 0.15), Vector3(0, -0.22, 0), pants)
		_box(knee, Vector3(0.14, 0.09, 0.26), Vector3(0, -0.475, -0.04), boots)
		if hip == _hip_l:
			_knee_l = knee
		else:
			_knee_r = knee

	_box(self, Vector3(0.34, 0.18, 0.21), Vector3(0, 0.99, 0), pants) # таз

	# Корпус
	_upper = _pivot(self, Vector3(0, 1.0, 0))
	_box(_upper, Vector3(0.42, 0.52, 0.24), Vector3(0, 0.27, 0), shirt)
	_box(_upper, Vector3(0.44, 0.34, 0.28), Vector3(0, 0.25, 0), vest)          # бронежилет
	_box(_upper, Vector3(0.3, 0.12, 0.05), Vector3(0, 0.18, -0.16), vest)        # підсумки
	_box(_upper, Vector3(0.3, 0.36, 0.14), Vector3(0, 0.27, 0.2), pack) # рюкзак
	_box(_upper, Vector3(0.36, 0.05, 0.26), Vector3(0, 0.03, 0), _mat(BOOTS))   # пояс

	# Голова
	_head = _pivot(_upper, Vector3(0, 0.53, 0))
	_box(_head, Vector3(0.09, 0.08, 0.09), Vector3(0, 0.03, 0), skin)           # шия
	_sphere(_head, 0.12, Vector3(0, 0.16, 0), skin)
	var cap := _sphere(_head, 0.138, Vector3(0, 0.205, 0.01), helmet)
	cap.scale = Vector3(1.0, 0.72, 1.05)
	_box(_head, Vector3(0.2, 0.035, 0.05), Vector3(0, 0.15, -0.105), SKINS.mat(look["visor"], 0.3, 0.0, look["glow"])) # окуляри
	if bool(look["mask"]):
		_box(_head, Vector3(0.17, 0.09, 0.06), Vector3(0, 0.085, -0.11), helmet)                  # протигаз
		var filt := _sphere(_head, 0.045, Vector3(0, 0.06, -0.15), vest)                        # фільтр
		filt.scale = Vector3(1, 1, 0.7)

	# Лінія плечей: тут автомат і руки, нахиляються разом із прицілом.
	_aim = _pivot(_upper, Vector3(0, 0.47, 0))
	_rifle = _pivot(_aim, HIP_RIFLE_POS)
	_build_rifle()

	for side in [-1.0, 1.0]:
		var upper_arm := _box(_aim, Vector3(0.1, 0.1, 1.0), Vector3.ZERO, shirt)
		var fore_arm := _box(_aim, Vector3(0.085, 0.085, 1.0), Vector3.ZERO, shirt)
		var hand := _sphere(_aim, 0.05, Vector3.ZERO, gloves)
		_sphere(_aim, 0.075, Vector3(side * SHOULDER_X, -0.02, 0), shirt)        # плече
		_arms[side] = [upper_arm, fore_arm, hand]

func _build_rifle() -> void:
	var ak: Node3D = WEAPON_MODELS.build("rifle", ak_skin)
	_rifle.add_child(ak)
	_muzzle = ak.get_node("Muzzle")
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.75, 0.35)
	_flash_light.omni_range = 5.0
	_flash_light.light_energy = 0.0
	_muzzle.add_child(_flash_light)

	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.albedo_color = Color(1.0, 0.85, 0.45)
	_flash_mesh = _sphere(_muzzle, 0.06, Vector3.ZERO, flash_mat)
	_flash_mesh.scale = Vector3(1, 1, 2.2)
	_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_mesh.visible = false

# ---------- Зовнішні виклики ----------

func fire() -> void:
	_kick = 1.0
	_flash_timer = 0.05

func muzzle_position() -> Vector3:
	return _muzzle.global_position

# ---------- Анімація ----------

func _process(delta: float) -> void:
	var gp := global_position
	var v := (gp - _last_pos) / maxf(delta, 0.0001)
	v.y = 0.0
	_last_pos = gp
	_speed = lerpf(_speed, minf(v.length(), 10.0), minf(1.0, delta * 8.0))
	var walk := clampf(_speed / 6.0, 0.0, 1.0)
	if walk > 0.05 and alive:
		_phase += delta * (5.0 + _speed * 1.3)
	else:
		walk = 0.0

	var swing := sin(_phase) * 0.65 * walk
	_hip_l.rotation.x = lerpf(_hip_l.rotation.x, swing, minf(1.0, delta * 12.0))
	_hip_r.rotation.x = lerpf(_hip_r.rotation.x, -swing, minf(1.0, delta * 12.0))
	_knee_l.rotation.x = -maxf(0.0, -sin(_phase)) * 0.9 * walk
	_knee_r.rotation.x = -maxf(0.0, sin(_phase)) * 0.9 * walk
	_upper.position.y = 1.0 + absf(sin(_phase)) * 0.035 * walk

	_aim_blend = move_toward(_aim_blend, 1.0 if aiming and not reloading else 0.0, delta * 6.0)
	_reload_blend = move_toward(_reload_blend, 1.0 if reloading else 0.0, delta * 5.0)
	_kick = maxf(0.0, _kick - delta * 14.0)

	# Корпус трохи нахиляється, а плечі з автоматом — на решту кута.
	_upper.rotation.x = aim_pitch * 0.3 - walk * 0.08
	_aim.rotation.x = aim_pitch * 0.7
	_head.rotation.x = aim_pitch * 0.7
	_head.rotation.z = -0.18 * _aim_blend   # щока до приклада

	var pos := HIP_RIFLE_POS.lerp(AIM_RIFLE_POS, _aim_blend)
	var rot := HIP_RIFLE_ROT.lerp(AIM_RIFLE_ROT, _aim_blend)
	pos.y -= _reload_blend * 0.1
	rot.x -= _reload_blend * 0.5
	rot.z += _reload_blend * 0.45
	pos.z += _kick * 0.06
	rot.x += _kick * 0.12
	_rifle.position = pos
	_rifle.rotation = rot

	var right_hand := _rifle.transform * GRIP_POINT
	var left_target := GUARD_POINT.lerp(MAG_POINT, _reload_blend * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)))
	var left_hand := _rifle.transform * left_target
	_solve_arm(1.0, right_hand)
	_solve_arm(-1.0, left_hand)

	if _flash_timer > 0.0:
		_flash_timer -= delta
		_flash_light.light_energy = 3.0
		_flash_mesh.visible = true
		_flash_mesh.rotation.z = randf() * TAU
	else:
		_flash_light.light_energy = 0.0
		_flash_mesh.visible = false

	# Смерть — падає на спину.
	_death = move_toward(_death, 0.0 if alive else 1.0, delta * 3.0)
	rotation.x = _death * 1.45
	position.y = _death * 0.12

# Проста «двокісткова» IK: плече → лікоть → кисть.
func _solve_arm(side: float, hand: Vector3) -> void:
	var parts: Array = _arms[side]
	var shoulder := Vector3(side * SHOULDER_X, -0.02, 0.0)
	var to := hand - shoulder
	var dir := to.normalized()
	var d := clampf(to.length(), 0.1, ARM_UPPER + ARM_FORE - 0.002)
	hand = shoulder + dir * d
	var x := (ARM_UPPER * ARM_UPPER - ARM_FORE * ARM_FORE + d * d) / (2.0 * d)
	var h := sqrt(maxf(0.0, ARM_UPPER * ARM_UPPER - x * x))
	var bend := Vector3(side * 0.8, -1.0, 0.25)
	bend = (bend - dir * bend.dot(dir)).normalized()
	var elbow := shoulder + dir * x + bend * h
	_place(parts[0], shoulder, elbow)
	_place(parts[1], elbow, hand)
	parts[2].position = hand

func _place(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var seg := b - a
	var length := seg.length()
	if length < 0.001:
		return
	var n := seg / length
	var up := Vector3.UP if absf(n.y) < 0.98 else Vector3.FORWARD
	mi.transform = Transform3D(Basis.looking_at(n, up) * Basis.from_scale(Vector3(1, 1, length)), (a + b) * 0.5)

# Змінити вигляд на льоту (коли скін прийшов по мережі).
func set_look(new_char: String, new_ak: String) -> void:
	if new_char == char_skin and new_ak == ak_skin:
		return
	char_skin = new_char
	ak_skin = new_ak
	if not is_inside_tree():
		return
	var keep_pos := position
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_arms.clear()
	_build()
	position = keep_pos
