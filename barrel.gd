extends StaticBody3D

# Вибухова бочка. Перше влучання — підпалює (за ~2.5 с бахне сама), друге — вибух одразу.
# Вибух шкодить зомбі, трохи — гравцям (обережно!) і підриває сусідні бочки ланцюжком.

const FX := preload("res://scripts/fx.gd")
const MAX_HP := 30.0

var barrel_id := 0
var hp := MAX_HP
var intact := true
var burning := false
var burn_serial := 0

var _col: CollisionShape3D = null
var _fire: Node3D = null
var _fire_light: OmniLight3D = null
var _smoke_timer := 0.0
var _time := 0.0

func _ready() -> void:
	set_meta("barrel_id", barrel_id)
	_col = CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.42
	shape.height = 1.1
	_col.shape = shape
	_col.position.y = 0.55
	add_child(_col)

	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.7, 0.12, 0.08)
	red.metallic = 0.4
	red.roughness = 0.55
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.35, 0.06, 0.04)
	dark.metallic = 0.5
	dark.roughness = 0.5
	var yellow := StandardMaterial3D.new()
	yellow.albedo_color = Color(0.95, 0.75, 0.1)
	yellow.roughness = 0.6

	_cyl(0.4, 1.1, 0.55, red)
	_cyl(0.41, 0.06, 0.2, dark)
	_cyl(0.41, 0.06, 0.9, dark)
	_cyl(0.405, 0.2, 0.55, yellow)   # смуга «небезпечно»
	_cyl(0.36, 0.03, 1.11, dark)     # кришка

	_fire = Node3D.new()
	_fire.position.y = 1.15
	_fire.visible = false
	add_child(_fire)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color(1.0, 0.55, 0.12)
	for i in 3:
		var flame := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.18 - i * 0.03
		cone.height = 0.6 - i * 0.1
		flame.mesh = cone
		flame.material_override = flame_mat
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.position = Vector3(randf_range(-0.12, 0.12), 0.25, randf_range(-0.12, 0.12))
		_fire.add_child(flame)
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color(1.0, 0.55, 0.2)
	_fire_light.omni_range = 6.0
	_fire_light.light_energy = 2.0
	_fire.add_child(_fire_light)

func _cyl(radius: float, height: float, y: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 14
	mi.mesh = cyl
	mi.material_override = mat
	mi.position.y = y
	add_child(mi)

func set_burning(value: bool) -> void:
	burning = value
	if value:
		burn_serial += 1
	_fire.visible = value

func set_intact(value: bool) -> void:
	intact = value
	visible = value
	_col.set_deferred("disabled", not value)
	if value:
		hp = MAX_HP
	set_burning(false)

func _process(delta: float) -> void:
	if not burning:
		return
	_time += delta
	_fire.scale = Vector3.ONE * (1.0 + sin(_time * 23.0) * 0.12 + randf_range(-0.05, 0.05))
	_fire_light.light_energy = 2.0 + sin(_time * 31.0) * 0.6
	_smoke_timer -= delta
	if _smoke_timer <= 0.0:
		_smoke_timer = 0.3
		FX.smoke_puff(get_parent(), global_position + Vector3.UP * 1.4, Color(0.15, 0.14, 0.13, 0.6), 0.5, 3.0, 1.8)
