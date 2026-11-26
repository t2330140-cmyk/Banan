extends Node3D

# Аірдроп: літак пролітає над картою і скидає ящик на парашуті.
# Місце падіння позначене червоним променем і димом. Підійди до ящика — і отримаєш бонус.
# Усі гравці бачать той самий політ (хост лише повідомляє, куди і з якого боку).

const FX := preload("res://scripts/fx.gd")
const PLANE_HEIGHT := 55.0
const PLANE_SPEED := 34.0
const PLANE_PATH := 150.0          # літак з'являється за 150 м до цілі
const FALL_SPEED := 4.2

var drop_id := 0
var target := Vector3.ZERO
var dir := Vector3.FORWARD
var landed := false
var claimed := false

var _time := 0.0
var _released := false
var _plane: Node3D = null
var _props: Array = []
var _crate: Node3D = null
var _chute: Node3D = null
var _beam_mat: StandardMaterial3D = null
var _beam: MeshInstance3D = null
var _beacon: OmniLight3D = null
var _label: Label3D = null
var _smoke_timer := 0.0

func _ready() -> void:
	_build_plane()
	_build_beam()

func crate_position() -> Vector3:
	return _crate.global_position if _crate != null else target

func _mat(color: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.7
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

# ---------- Літак ----------

func _build_plane() -> void:
	_plane = Node3D.new()
	add_child(_plane)
	var body := _mat(Color(0.36, 0.4, 0.3))
	var dark := _mat(Color(0.18, 0.2, 0.16))
	_box(_plane, Vector3(1.7, 1.7, 10.0), Vector3.ZERO, body)              # фюзеляж
	_box(_plane, Vector3(1.2, 0.8, 1.6), Vector3(0, 0.55, -4.4), _mat(Color(0.1, 0.12, 0.14)))  # кабіна
	_box(_plane, Vector3(16.0, 0.25, 2.4), Vector3(0, 0.3, -0.6), body)    # крила
	_box(_plane, Vector3(5.0, 0.2, 1.3), Vector3(0, 0.4, 4.4), body)       # хвіст
	_box(_plane, Vector3(0.22, 2.2, 1.6), Vector3(0, 1.4, 4.4), body)      # кіль
	for sx in [-3.6, 3.6]:
		_box(_plane, Vector3(0.8, 0.8, 2.2), Vector3(sx, 0.0, -1.2), dark) # двигуни
		var prop := _box(_plane, Vector3(2.6, 0.18, 0.06), Vector3(sx, 0.0, -2.35), dark)
		_props.append(prop)
	# Навігаційні вогні: червоний зліва, зелений справа
	_box(_plane, Vector3(0.3, 0.3, 0.3), Vector3(-8.0, 0.3, -0.6), _mat(Color(1.0, 0.15, 0.1), true))
	_box(_plane, Vector3(0.3, 0.3, 0.3), Vector3(8.0, 0.3, -0.6), _mat(Color(0.2, 1.0, 0.3), true))
	_plane.basis = Basis.looking_at(dir, Vector3.UP)
	_plane.position = _plane_pos()

	var sound := AudioStreamPlayer3D.new()
	sound.stream = Sfx.get_stream("plane")
	sound.unit_size = 45.0
	sound.max_distance = 420.0
	sound.volume_db = 2.0
	_plane.add_child(sound)
	sound.play()

func _plane_pos() -> Vector3:
	return target - dir * PLANE_PATH + Vector3.UP * PLANE_HEIGHT + dir * PLANE_SPEED * _time

# ---------- Промінь-маркер ----------

func _build_beam() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.25
	cyl.bottom_radius = 0.45
	cyl.height = 70.0
	cyl.radial_segments = 10
	_beam_mat = _mat(Color(1.0, 0.22, 0.12, 0.35), true)
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam = MeshInstance3D.new()
	_beam.mesh = cyl
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.position = target + Vector3.UP * 35.0
	add_child(_beam)

# ---------- Ящик з парашутом ----------

func _release() -> void:
	_released = true
	_crate = Node3D.new()
	add_child(_crate)
	_crate.position = _plane.position + Vector3.DOWN * 1.5
	var olive := _mat(Color(0.3, 0.35, 0.2))
	var strap := _mat(Color(0.12, 0.12, 0.1))
	_box(_crate, Vector3(1.3, 1.0, 1.3), Vector3.ZERO, olive)
	_box(_crate, Vector3(1.34, 1.04, 0.14), Vector3.ZERO, strap)
	_box(_crate, Vector3(0.14, 1.04, 1.34), Vector3.ZERO, strap)
	_box(_crate, Vector3(0.5, 0.02, 0.5), Vector3(0, 0.51, 0), _mat(Color(0.95, 0.95, 0.9)))

	_chute = Node3D.new()
	_crate.add_child(_chute)
	var dome := SphereMesh.new()
	dome.radius = 2.6
	dome.height = 1.8
	dome.is_hemisphere = true
	var cloth := MeshInstance3D.new()
	cloth.mesh = dome
	var cloth_mat := _mat(Color(0.95, 0.45, 0.12))
	cloth_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.material_override = cloth_mat
	cloth.position.y = 5.0
	_chute.add_child(cloth)
	var rope := _mat(Color(0.85, 0.85, 0.8))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var a := Vector3(sx * 0.6, 0.5, sz * 0.6)
			var b := Vector3(sx * 2.1, 5.0, sz * 2.1)
			var seg := b - a
			var line := _box(_chute, Vector3(0.03, 0.03, seg.length()), (a + b) * 0.5, rope)
			line.basis = Basis.looking_at(seg.normalized(), Vector3.UP if absf(seg.normalized().y) < 0.99 else Vector3.RIGHT)

	_beacon = OmniLight3D.new()
	_beacon.light_color = Color(1.0, 0.2, 0.1)
	_beacon.omni_range = 5.0
	_beacon.light_energy = 0.0
	_beacon.position.y = 0.9
	_crate.add_child(_beacon)

func _land() -> void:
	landed = true
	_crate.position.y = target.y + 0.5
	_crate.rotation = Vector3.ZERO
	Sfx.play_at(get_parent(), "impact_ground", _crate.global_position, 2.0, 8.0, 60.0, 0.6)
	if _chute != null:
		var t := _chute.create_tween()
		t.tween_property(_chute, "scale", Vector3(1.4, 0.05, 1.4), 0.8)
		t.tween_callback(_chute.queue_free)
		_chute = null

	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.3, 1.0, 1.3)
	col.shape = shape
	body.add_child(col)
	_crate.add_child(body)

	_label = Label3D.new()
	_label.text = "АІРДРОП"
	_label.position.y = 1.4
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = Color(1.0, 0.75, 0.25)
	_label.outline_modulate = Color(0, 0, 0, 0.8)
	_label.outline_size = 10
	_label.font_size = 48
	_label.pixel_size = 0.008
	_label.no_depth_test = true
	_crate.add_child(_label)

func _process(delta: float) -> void:
	_time += delta
	if _plane != null:
		_plane.position = _plane_pos()
		for p in _props:
			p.rotation.z += delta * 40.0
		if not _released and _time * PLANE_SPEED >= PLANE_PATH:
			_release()
		if _time * PLANE_SPEED >= PLANE_PATH * 2.2:
			_plane.queue_free()
			_plane = null

	if _crate != null and not landed:
		_crate.position.y -= FALL_SPEED * delta
		_crate.position.x = lerpf(_crate.position.x, target.x, minf(1.0, delta * 0.8))
		_crate.position.z = lerpf(_crate.position.z, target.z, minf(1.0, delta * 0.8))
		_crate.rotation.z = sin(_time * 1.3) * 0.1
		_crate.rotation.x = sin(_time * 0.9) * 0.07
		if _crate.position.y <= target.y + 0.5:
			_land()

	if _beacon != null:
		_beacon.light_energy = 2.5 if fmod(_time, 1.0) < 0.5 else 0.2
	if _beam_mat != null:
		_beam_mat.albedo_color.a = 0.25 + sin(_time * 3.0) * 0.1

	_smoke_timer -= delta
	if _smoke_timer <= 0.0:
		_smoke_timer = 0.3
		FX.smoke_puff(get_parent(), target + Vector3(0.9, 0.3, 0.9), Color(0.9, 0.15, 0.1, 0.55), 0.8, 5.0, 2.6)

# Ящик підібрали — коротка анімація і зникнення.
func open_and_free() -> void:
	set_process(false)
	if _beam != null:
		_beam.queue_free()
		_beam = null
	if _crate != null:
		var t := _crate.create_tween()
		t.tween_property(_crate, "scale", Vector3.ONE * 1.3, 0.1)
		t.tween_property(_crate, "scale", Vector3.ONE * 0.01, 0.25)
		t.tween_callback(queue_free)
	else:
		queue_free()
