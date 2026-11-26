extends Node3D

# Ракета з ракетниці. Летить прямо, вибухає при зіткненні.
# Шкоду рахує хост: ракета того, хто стріляв (report = true), повідомляє йому місце вибуху.

const FX := preload("res://scripts/fx.gd")
const SPEED := 45.0
const LIFE := 2.6

var dir := Vector3.FORWARD
var shooter_peer := 1
var report := false
var exclude: Array = []

var _life := 0.0
var _trail := 0.0

func _ready() -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.3, 0.32, 0.22)
	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.07
	cone.height = 0.25
	tip.mesh = cone
	tip.material_override = body_mat
	tip.rotation_degrees.x = -90.0
	tip.position.z = -0.25
	add_child(tip)
	var tube := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.045
	cyl.height = 0.35
	tube.mesh = cyl
	tube.material_override = body_mat
	tube.rotation_degrees.x = 90.0
	add_child(tube)
	var fire_mat := StandardMaterial3D.new()
	fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire_mat.albedo_color = Color(1.0, 0.7, 0.25)
	var flame := MeshInstance3D.new()
	var fs := SphereMesh.new()
	fs.radius = 0.07
	fs.height = 0.2
	flame.mesh = fs
	flame.material_override = fire_mat
	flame.position.z = 0.22
	add_child(flame)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.omni_range = 6.0
	light.light_energy = 2.5
	light.position.z = 0.3
	add_child(light)
	basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)

func _physics_process(delta: float) -> void:
	_life += delta
	var step := dir * SPEED * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + step)
	query.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_impact(hit.position)
		return
	global_position += step
	if _life > LIFE:
		_impact(global_position)
		return
	_trail -= delta
	if _trail <= 0.0:
		_trail = 0.04
		FX.smoke_puff(get_parent(), global_position - dir * 0.4, Color(0.75, 0.74, 0.72, 0.5), 0.35, 0.6, 1.2)

func _impact(pos: Vector3) -> void:
	set_physics_process(false)
	if report:
		var game = get_parent()
		if game != null and game.has_method("rocket_explosion"):
			if multiplayer.is_server():
				game.rocket_explosion(pos - dir * 0.3, shooter_peer)
			else:
				game.request_rocket_explosion.rpc_id(1, pos - dir * 0.3)
	queue_free()
