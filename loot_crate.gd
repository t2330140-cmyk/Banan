extends Node3D

# Ящик / скриня з лутом. Підійди впритул — відкриється вікно, де вибираєш, що взяти в сумку.

const Loot := preload("res://scripts/loot.gd")

var crate_id := 0
var tier := "house"
var opened := false
var claimed := false
var temporary := false   # ящик із лісового зомбі / викинуті речі зникають, коли порожні
var contents := []       # предмети всередині (видно лише тому, хто відкрив)
var local_only := false  # викинуті речі існують лише у цього гравця

var _lid: MeshInstance3D = null
var _body: MeshInstance3D = null
var _label: Label3D = null
var _light: OmniLight3D = null
var _t := 0.0

func _mat(color: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.75
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 1.2
	return m

func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi

func _ready() -> void:
	var col: Color = Loot.COLORS.get(tier, Color("8c6b3f"))
	var trim := Color("2a2a2a") if tier != "black" else Color("d4af37")
	var s := 0.9 if tier == "house" or tier == "forest" else 1.1
	_body = _box(Vector3(1.0, 0.6, 0.7) * s, Vector3(0, 0.3 * s, 0), _mat(col))
	_box(Vector3(1.04, 0.1, 0.74) * s, Vector3(0, 0.1 * s, 0), _mat(trim))
	_lid = _box(Vector3(1.04, 0.16, 0.74) * s, Vector3(0, 0.68 * s, 0), _mat(col.darkened(0.15)))
	_box(Vector3(0.16, 0.18, 0.04) * s, Vector3(0, 0.55 * s, 0.37 * s), _mat(trim, tier == "black"))
	if tier == "drop":
		s = 0.55
	if tier in ["yellow", "red", "black", "forest"]:
		_light = OmniLight3D.new()
		_light.light_color = col if tier != "black" else Color("b388ff")
		_light.light_energy = 1.4
		_light.omni_range = 4.0
		_light.position = Vector3(0, 1.2, 0)
		add_child(_light)
	_label = Label3D.new()
	_label.text = Loot.TIER_NAMES.get(tier, "Ящик")
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 40
	_label.outline_size = 10
	_label.pixel_size = 0.008
	_label.position = Vector3(0, 1.45, 0)
	_label.visibility_range_end = 22.0
	add_child(_label)
	_apply_state()

func crate_position() -> Vector3:
	return global_position

func set_opened(v: bool) -> void:
	opened = v
	claimed = v
	if is_inside_tree():
		_apply_state()

func _apply_state() -> void:
	if _lid != null:
		_lid.rotation.x = -1.1 if opened else 0.0
		_lid.position.z = -0.25 if opened else 0.0
	if _label != null:
		_label.visible = (not opened) or contents.size() > 0
	if _light != null:
		_light.visible = not opened

func _process(delta: float) -> void:
	if _label == null or not _label.visible:
		return
	_t += delta
	_label.position.y = 1.45 + sin(_t * 2.5) * 0.06
