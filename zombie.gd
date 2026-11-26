extends CharacterBody3D

# Види зомбі:
#  walker  — звичайний: середня швидкість і шкода.
#  runner  — бігун: швидкий, агресивний, нахилений вперед.
#  brute   — громило: великий, сильний, вибиває двері за 1 удар.
#  bloater — товстун: роздутий, вибухає впритул і при смерті.
#  spitter — плювака: плює кислотою по дузі.
#  tank    — БОС «Танк»: велетень із купою здоров'я та ударною хвилею.
#
# Зброя в руках: "", "machete", "axe", "pipe", "cleaver".
# Зони: "wave", "house" (надзвичайно агресивні в будинках), "forest" (засідки в лісах), "road".

signal died(zid: int, killer_peer: int)

const GRAVITY := 26.0
const FALL_LIMIT := -25.0
const HIT_COLOR := Color(0.95, 0.3, 0.22)
const VOICE_PITCH := { "walker": 1.0, "runner": 1.35, "brute": 0.68, "bloater": 0.82, "spitter": 1.2, "tank": 0.48 }

const TYPES := {
	"walker": {
		"health": 80.0, "speed": 3.25, "damage": 8.5, "stagger": 0.12, "cooldown": 1.05, "range": 1.75,
		"radius": 0.45, "height": 1.8, "lean": 0.0,
		"body": Color(0.42, 0.55, 0.32), "skin": Color(0.55, 0.66, 0.42), "eyes": Color(1.0, 0.82, 0.2),
	},
	"runner": {
		"health": 48.0, "speed": 5.35, "damage": 5.5, "stagger": 0.15, "cooldown": 0.72, "range": 1.55,
		"radius": 0.34, "height": 1.65, "lean": -0.32,
		"body": Color(0.62, 0.36, 0.3), "skin": Color(0.74, 0.7, 0.55), "eyes": Color(1.0, 0.2, 0.15),
	},
	"brute": {
		"health": 265.0, "speed": 2.15, "damage": 23.0, "stagger": 0.04, "cooldown": 1.6, "range": 2.45,
		"radius": 0.72, "height": 2.5, "lean": -0.08,
		"body": Color(0.3, 0.32, 0.42), "skin": Color(0.42, 0.5, 0.36), "eyes": Color(1.0, 0.5, 0.1),
	},
	"bloater": {
		"health": 110.0, "speed": 2.35, "damage": 0.0, "stagger": 0.05, "cooldown": 1.0, "range": 2.0,
		"radius": 0.62, "height": 1.9, "lean": 0.08,
		"body": Color(0.5, 0.56, 0.22), "skin": Color(0.62, 0.68, 0.34), "eyes": Color(0.7, 1.0, 0.2),
	},
	"spitter": {
		"health": 62.0, "speed": 3.5, "damage": 4.5, "stagger": 0.14, "cooldown": 1.0, "range": 1.65,
		"radius": 0.36, "height": 1.9, "lean": -0.12,
		"body": Color(0.4, 0.28, 0.46), "skin": Color(0.6, 0.62, 0.5), "eyes": Color(0.55, 1.0, 0.3),
	},
	"tank": {
		"health": 2200.0, "speed": 2.55, "damage": 35.0, "stagger": 0.0, "cooldown": 1.85, "range": 3.05,
		"radius": 1.0, "height": 3.4, "lean": -0.12,
		"body": Color(0.24, 0.2, 0.2), "skin": Color(0.46, 0.4, 0.36), "eyes": Color(1.0, 0.1, 0.05),
	},
}

const WEAPON_STATS := {
	"machete": { "range": 0.55, "dmg": 1.38, "cd": 0.92 },
	"axe": { "range": 0.45, "dmg": 1.50, "cd": 1.05 },
	"pipe": { "range": 0.40, "dmg": 1.25, "cd": 0.86 },
	"cleaver": { "range": 0.32, "dmg": 1.32, "cd": 0.82 },
}

const ZONE_MULT := {
	"road": { "hp": 0.35, "dmg": 0.45, "spd": 0.8 },
	"forest": { "hp": 1.8, "dmg": 1.35, "spd": 1.0 },
	"yellow": { "hp": 2.4, "dmg": 1.7, "spd": 1.08 },
	"red": { "hp": 3.8, "dmg": 2.3, "spd": 1.14 },
	"black": { "hp": 6.0, "dmg": 3.2, "spd": 1.2 },
}
const SPEED_BOOST := 1.4
const DAMAGE_BOOST := 1.7
const HEALTH_BOOST := 1.5
const COOLDOWN_MULT := 0.7
const FAR_RUSH_DIST := 68.0
const FAR_RUSH_MULT := 2.6
const SPIT_RANGE := 14.5
const SPIT_KEEP := 9.0
const SPIT_COOLDOWN := 2.7
const STOMP_RANGE := 6.5
const STOMP_COOLDOWN := 5.5
const SHIRTS := [
	Color(0.36, 0.44, 0.28), Color(0.46, 0.42, 0.35), Color(0.26, 0.33, 0.42),
	Color(0.50, 0.49, 0.45), Color(0.44, 0.22, 0.20),
]

# Спільний кеш сіток і матеріалів — десятки зомбі майже не навантажують відеокарту телефону!
static var _mesh_cache := {}
static var _mat_cache := {}
static var _next_groan_ms := 0

var zid := 0
var kind := "walker"
var weapon_kind := ""       # "", "machete", "axe", "pipe", "cleaver"
var zone := "wave"          # "wave", "house", "forest", "road"
var world_idx := -1         # індекс у світовому пулі (game.gd), -1 — хвильовий зомбі
var is_remote := false
var spread := Vector3.ZERO
var target = null
var hp_mult := 1.0
var health := 80.0
var saved_health := -1.0
var max_health := 80.0
var alive := true

var _stats: Dictionary = {}
var _cooldown := 0.0
var _special := 0.0
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _visual: Node3D
var _torso: MeshInstance3D = null
var _arms: Array = []
var _legs: Array = []
var _belly: Node3D = null
var _arm_z := 0.0
var _lunge := 0.0
var _walk_time := 0.0
var _moving := false
var _stagger := 0.0
var _flash := 0.0
var _body_mat: Material
var _col: CollisionShape3D
var _groan_timer := 0.0
var _detour := 0.0
var _detour_dir := Vector3.ZERO
var _alerted := true
var _alert_check := 0.0
var _ambush_boost := 0.0
var _flank_sign := 1.0
var _door_bash_cd := 0.0
var _near_dist_sq := 0.0
var _retarget_cd := 0.0

func _ready() -> void:
	add_to_group("zombies")
	set_meta("zid", zid)
	collision_layer = 2
	collision_mask = 3
	_stats = (TYPES.get(kind, TYPES["walker"]) as Dictionary).duplicate()
	_stats["speed"] = float(_stats["speed"]) * SPEED_BOOST
	_stats["damage"] = float(_stats["damage"]) * DAMAGE_BOOST
	_stats["health"] = float(_stats["health"]) * HEALTH_BOOST
	_stats["cooldown"] = float(_stats["cooldown"]) * COOLDOWN_MULT
	_stats["stagger"] = float(_stats["stagger"]) * 0.5

	# Зомбі в будинках — найагресивніші, швидші й сильніші!
	if zone == "house":
		_stats["speed"] = float(_stats["speed"]) * 1.18
		_stats["damage"] = float(_stats["damage"]) * 1.15
		_stats["cooldown"] = float(_stats["cooldown"]) * 0.88
	elif zone == "forest":
		_stats["speed"] = float(_stats["speed"]) * 1.08

	# Сила залежить від місця: дороги — слабкі, ліси — сильніші, зони — ще сильніші.
	var zm: Dictionary = ZONE_MULT.get(zone, {})
	if not zm.is_empty():
		_stats["health"] = float(_stats["health"]) * float(zm["hp"])
		_stats["damage"] = float(_stats["damage"]) * float(zm["dmg"])
		_stats["speed"] = float(_stats["speed"]) * float(zm["spd"])

	# Бонуси від зброї в руках (мачете, сокира, труба, тесак)
	if weapon_kind != "" and WEAPON_STATS.has(weapon_kind):
		var ws: Dictionary = WEAPON_STATS[weapon_kind]
		_stats["range"] = float(_stats["range"]) + float(ws["range"])
		_stats["damage"] = float(_stats["damage"]) * float(ws["dmg"])
		_stats["cooldown"] = float(_stats["cooldown"]) * float(ws["cd"])

	max_health = float(_stats["health"]) * hp_mult
	health = saved_health if (saved_health > 0.0 and saved_health <= max_health) else max_health

	_alerted = zone == "wave"
	_flank_sign = 1.0 if (zid % 2 == 0) else -1.0
	_build_body()
	_net_pos = global_position
	_net_yaw = rotation.y
	_cooldown = randf_range(0.15, 0.7)
	_special = randf_range(0.8, 2.2)
	_groan_timer = randf_range(1.5, 7.0)

static func _shared_mat(key: String, color: Color, rough := 0.9, metallic := 0.0, glow := 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	_mat_cache[key] = m
	return m

static func _shared_box(size: Vector3) -> BoxMesh:
	var key := "b_%d_%d_%d" % [int(round(size.x * 100.0)), int(round(size.y * 100.0)), int(round(size.z * 100.0))]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var b := BoxMesh.new()
	b.size = size
	_mesh_cache[key] = b
	return b

static func _shared_ball(radius: float, squash := 1.0) -> SphereMesh:
	var key := "s_%d_%d" % [int(round(radius * 100.0)), int(round(squash * 100.0))]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0 * squash
	s.radial_segments = 8
	s.rings = 5
	_mesh_cache[key] = s
	return s

static func _shared_capsule(radius: float, height: float) -> CapsuleMesh:
	var key := "c_%d_%d" % [int(round(radius * 100.0)), int(round(height * 100.0))]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = height
	c.radial_segments = 8
	c.rings = 4
	_mesh_cache[key] = c
	return c

func _part(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D = null, cast_shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.visibility_range_end = 135.0
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else _visual).add_child(mi)
	return mi

func _build_body() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = zid * 7919 + 17
	var radius: float = _stats["radius"]
	var height: float = _stats["height"]

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = height
	col.shape = cap
	col.position.y = height * 0.5
	add_child(col)
	_col = col

	_visual = Node3D.new()
	_visual.rotation.x = float(_stats["lean"])
	add_child(_visual)

	# Кешовані спільні матеріали (0 нових матеріалів на кожного зомбі!)
	var shirt_idx := rng.randi() % SHIRTS.size()
	var body_key := "body_%s_%d" % [kind, shirt_idx if (kind == "walker" or kind == "runner") else 0]
	var bcol: Color = _stats["body"]
	if kind == "walker" or kind == "runner":
		bcol = (SHIRTS[shirt_idx] as Color).lerp(bcol, 0.35)
	_body_mat = _shared_mat(body_key, bcol, 0.9)
	var skin_mat := _shared_mat("skin_" + kind, _stats["skin"], 0.88)
	var pants_mat := _shared_mat("pants_%d" % (zid % 3), Color(0.18, 0.2, 0.23).lerp(Color(0.28, 0.24, 0.18), float(zid % 3) * 0.45), 0.95)
	var dark_mat := _shared_mat("dark", Color(0.08, 0.05, 0.05), 0.7)
	var blood_mat := _shared_mat("blood", Color(0.45, 0.04, 0.03), 0.45)
	var hip := height * 0.46

	# Ноги
	var leg_mesh := _shared_box(Vector3(radius * 0.42, hip, radius * 0.45))
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * radius * 0.44, hip, 0.0)
		_visual.add_child(pivot)
		_part(leg_mesh, pants_mat, Vector3(0, -hip * 0.5, 0), pivot)
		_legs.append(pivot)

	# Тулуб (єдина частина, що кидає тінь)
	_torso = _part(_shared_capsule(radius * 0.92, height * 0.5), _body_mat, Vector3(0, hip + height * 0.2, 0), null, true)
	# Пляма крові на грудях
	_part(_shared_box(Vector3(radius * 0.45, radius * 0.4, 0.02)), blood_mat, Vector3(0.0, hip + height * 0.22, -radius * 0.93))

	# Голова й очі
	var head_r := radius * (0.45 if kind == "tank" else 0.62)
	var head_y := height - head_r
	if kind == "spitter":
		head_y += 0.05
		_part(_shared_ball(head_r * 0.55), _shared_mat("acid", Color(0.5, 1.0, 0.25), 0.4, 0.0, 1.5), Vector3(0, head_y - head_r * 1.05, -head_r * 0.35))
	_part(_shared_ball(head_r), skin_mat, Vector3(0, head_y, 0))
	var eye_mat := _shared_mat("eye_" + kind, _stats["eyes"], 0.4, 0.0, 2.2)
	var eye_mesh := _shared_ball(head_r * 0.20)
	for side in [-1.0, 1.0]:
		_part(eye_mesh, eye_mat, Vector3(side * head_r * 0.38, head_y + head_r * 0.08, -head_r * 0.85))

	# Особливості видів
	if kind == "bloater":
		_belly = Node3D.new()
		_belly.position = Vector3(0, hip + height * 0.12, -radius * 0.25)
		_visual.add_child(_belly)
		_part(_shared_ball(radius * 1.15, 0.95), _body_mat, Vector3.ZERO, _belly)
		var pus := _shared_mat("pus", Color(0.85, 0.9, 0.2), 0.5, 0.0, 1.2)
		for i in 3:
			var ang := -0.7 + float(i) * 0.7
			_part(_shared_ball(radius * 0.16), pus, Vector3(sin(ang), 0.1, -cos(ang)) * radius * 1.08, _belly)
	elif kind == "tank":
		var plate := _shared_mat("tank_plate", Color(0.3, 0.28, 0.26), 0.6, 0.3)
		for side in [-1.0, 1.0]:
			_part(_shared_box(Vector3(radius * 0.8, radius * 0.35, radius * 0.9)), plate, Vector3(side * radius * 0.85, height * 0.8, 0))
	elif kind == "brute":
		_part(_shared_box(Vector3(radius * 1.8, radius * 0.3, radius * 0.6)), dark_mat, Vector3(0, hip + 0.05, 0))

	# Витягнуті руки (шарнір у плечі — щоб ефектно замахуватися мачете/сокирою!)
	var arm_scale := 1.5 if kind == "tank" else 1.0
	var arm_len := height * 0.42
	var arm_mesh := _shared_box(Vector3(radius * 0.38 * arm_scale, radius * 0.38 * arm_scale, arm_len))
	_arm_z = -arm_len * 0.45
	for side in [-1.0, 1.0]:
		var arm_pivot := Node3D.new()
		arm_pivot.position = Vector3(side * (radius + 0.05), height * 0.66, 0.0)
		_visual.add_child(arm_pivot)
		_part(arm_mesh, skin_mat if kind != "spitter" else _body_mat, Vector3(0.0, 0.0, _arm_z), arm_pivot)
		_arms.append(arm_pivot)

	# 3D-зброя у правій руці (мачете, сокира, труба, тесак)
	if weapon_kind != "" and _arms.size() >= 2:
		_attach_weapon(_arms[1], -arm_len * 0.92, radius)

func _attach_weapon(hand_pivot: Node3D, z_tip: float, radius: float) -> void:
	var grip_mat := _shared_mat("w_grip", Color(0.16, 0.11, 0.08), 0.9)
	var steel_mat := _shared_mat("w_steel", Color(0.28, 0.30, 0.33), 0.38, 0.78)
	var edge_mat := _shared_mat("w_edge", Color(0.76, 0.78, 0.82), 0.22, 0.9)
	var rust_mat := _shared_mat("w_rust", Color(0.38, 0.21, 0.13), 0.72, 0.55)
	var blood_mat := _shared_mat("blood", Color(0.45, 0.04, 0.03), 0.45)

	var holder := Node3D.new()
	holder.position = Vector3(0.0, -0.02, z_tip)
	hand_pivot.add_child(holder)

	match weapon_kind:
		"machete":
			# Довге тактичне мачете з кривавим вістрям
			_part(_shared_box(Vector3(0.045, 0.16, 0.05)), grip_mat, Vector3(0.0, -0.04, 0.0), holder)
			_part(_shared_box(Vector3(0.09, 0.03, 0.09)), steel_mat, Vector3(0.0, 0.05, 0.0), holder)
			var blade := _part(_shared_box(Vector3(0.022, 0.66, 0.095)), steel_mat, Vector3(0.0, 0.39, -0.04), holder)
			blade.rotation.x = -0.10
			var edge := _part(_shared_box(Vector3(0.024, 0.64, 0.022)), edge_mat, Vector3(0.0, 0.39, -0.088), holder)
			edge.rotation.x = -0.10
			var tip_b := _part(_shared_box(Vector3(0.026, 0.22, 0.092)), blood_mat, Vector3(0.0, 0.60, -0.06), holder)
			tip_b.rotation.x = -0.10
		"axe":
			# Важка пожежна/лісорубна сокира
			_part(_shared_box(Vector3(0.05, 0.72, 0.055)), grip_mat, Vector3(0.0, 0.24, 0.0), holder)
			_part(_shared_box(Vector3(0.055, 0.20, 0.22)), steel_mat, Vector3(0.0, 0.56, -0.08), holder)
			_part(_shared_box(Vector3(0.032, 0.22, 0.04)), edge_mat, Vector3(0.0, 0.56, -0.19), holder)
			_part(_shared_box(Vector3(0.06, 0.14, 0.08)), blood_mat, Vector3(0.0, 0.55, -0.15), holder)
		"pipe":
			# Іржава металева труба з коліном
			_part(_shared_box(Vector3(0.06, 0.66, 0.06)), rust_mat, Vector3(0.0, 0.24, 0.0), holder)
			_part(_shared_box(Vector3(0.075, 0.09, 0.16)), rust_mat, Vector3(0.0, 0.55, -0.05), holder)
			_part(_shared_box(Vector3(0.065, 0.12, 0.065)), blood_mat, Vector3(0.0, 0.54, -0.11), holder)
		"cleaver":
			# Широкий м'ясницький тесак
			_part(_shared_box(Vector3(0.045, 0.16, 0.05)), grip_mat, Vector3(0.0, -0.03, 0.0), holder)
			_part(_shared_box(Vector3(0.022, 0.36, 0.16)), steel_mat, Vector3(0.0, 0.24, -0.05), holder)
			_part(_shared_box(Vector3(0.025, 0.35, 0.025)), edge_mat, Vector3(0.0, 0.24, -0.13), holder)
			_part(_shared_box(Vector3(0.027, 0.18, 0.10)), blood_mat, Vector3(0.0, 0.32, -0.08), holder)
	if radius > 0.6:
		holder.scale = Vector3.ONE * 1.35

# Реакція на постріл або відкриття дверей поблизу — зомбі прокидається і кидається в бій!
func alert(boost_time := 3.5) -> void:
	if not _alerted:
		_alerted = true
		_ambush_boost = maxf(_ambush_boost, boost_time)
		_say("snarl", -2.0)

func _process(delta: float) -> void:
	if is_remote:
		_moving = global_position.distance_squared_to(_net_pos) > 0.0025
		global_position = global_position.lerp(_net_pos, minf(1.0, delta * 10.0))
		rotation.y = lerp_angle(rotation.y, _net_yaw, minf(1.0, delta * 10.0))
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0 and _torso != null:
			_torso.material_override = _body_mat
	# Звук лише для близьких зомбі й із глобальним обмеженням (щоб телефон не лагав від 40 плеєрів)
	if _alerted and _near_dist_sq < 36.0 * 36.0:
		_groan_timer -= delta
		if _groan_timer <= 0.0:
			_groan_timer = randf_range(3.5, 8.0) if kind == "runner" else randf_range(5.0, 12.0)
			_say("groan", 1.5 if kind == "tank" else -5.0)
	# ОПТИМІЗАЦІЯ: анімація кінцівок лише в радіусі 48 м від гравця
	if _near_dist_sq < 48.0 * 48.0 or _lunge > 0.01:
		_animate(delta)

func _say(sound: String, volume_db: float) -> void:
	if not is_inside_tree():
		return
	var now := Time.get_ticks_msec()
	if sound == "groan" and now < _next_groan_ms:
		return
	if sound == "groan":
		_next_groan_ms = now + 420
	var pitch := float(VOICE_PITCH.get(kind, 1.0)) * randf_range(0.92, 1.08)
	Sfx.play_at(get_parent(), sound, global_position + Vector3.UP * 1.5, volume_db, 5.0, 42.0, pitch)

@rpc("authority", "call_local", "unreliable")
func _attack_fx() -> void:
	_lunge = 1.0
	if weapon_kind != "":
		Sfx.play_at(get_parent(), "slash", global_position + Vector3.UP * 1.4, -2.5, 4.0, 26.0, randf_range(0.9, 1.15))
	elif randf() < 0.7:
		_say("snarl", 2.0 if kind == "tank" else -2.0)

func _animate(delta: float) -> void:
	if _visual == null:
		return
	var speed: float = _stats["speed"]
	if _moving:
		_walk_time += delta * speed * 2.2
	var sway := sin(_walk_time) * 0.08 if _moving else 0.0
	_visual.rotation.z = lerpf(_visual.rotation.z, sway, minf(1.0, delta * 10.0))
	_lunge = maxf(0.0, _lunge - delta * 3.8)
	for i in _arms.size():
		var arm: Node3D = _arms[i]
		var swing := sin(_walk_time + PI * i) * 0.18 if _moving else 0.0
		if i == 1 and weapon_kind != "":
			# Потужний замах і рубаючий удар мачете / сокирою!
			var chop := sin(_lunge * PI) * 1.45 if _lunge > 0.01 else 0.0
			arm.rotation.x = 0.25 + swing + chop
		else:
			arm.rotation.x = swing + _lunge * 0.85
	for i in _legs.size():
		var leg: Node3D = _legs[i]
		var step := sin(_walk_time + PI * i) * 0.45 if _moving else 0.0
		leg.rotation.x = lerpf(leg.rotation.x, step, minf(1.0, delta * 12.0))
	if _belly != null:
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.05
		_belly.scale = Vector3(pulse, pulse * 0.97, pulse)

func set_target(pos: Vector3, yaw: float = 0.0) -> void:
	_net_pos = pos
	_net_yaw = yaw

func _physics_process(delta: float) -> void:
	if is_remote or not alive:
		return

	_cooldown = maxf(0.0, _cooldown - delta)
	_special = maxf(0.0, _special - delta)
	_stagger = maxf(0.0, _stagger - delta)
	_ambush_boost = maxf(0.0, _ambush_boost - delta)
	_door_bash_cd = maxf(0.0, _door_bash_cd - delta)
	_retarget_cd -= delta

	if _retarget_cd <= 0.0 or target == null or not is_instance_valid(target) or target.get("alive") != true:
		_retarget_cd = 0.45
		target = _nearest_player()

	_near_dist_sq = global_position.distance_squared_to(target.global_position) if target != null else 99999.0

	# Засідка в будинку чи лісі: поки гравець далеко — зомбі чатує без зайвого навантаження на фізику!
	if not _alerted:
		_moving = false
		_alert_check -= delta
		if _alert_check <= 0.0:
			_alert_check = 0.35
			if target != null:
				var wake_r := 26.0 if zone == "house" else (38.0 if zone == "forest" else 32.0)
				if _near_dist_sq <= wake_r * wake_r:
					alert(4.0 if zone == "forest" else 3.0)
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
			velocity.x = 0.0
			velocity.z = 0.0
			move_and_slide()
		return

	var speed: float = _stats["speed"]
	if _ambush_boost > 0.0:
		speed *= 1.22 # різкий ривок із засідки
	if _stagger > 0.0:
		speed *= 0.18
	var game = get_parent()
	if game != null and game.has_method("zombie_speed_mult"):
		speed *= game.zombie_speed_mult()
	var attack_range: float = _stats["range"]

	if target != null and _near_dist_sq > FAR_RUSH_DIST * FAR_RUSH_DIST:
		speed *= FAR_RUSH_MULT

	# ОПТИМІЗАЦІЯ: далекі хвильові зомбі (>52 м) рухаються по рельєфу без дорогого move_and_slide!
	if target != null and _near_dist_sq > 52.0 * 52.0:
		var flat: Vector3 = target.global_position - global_position
		flat.y = 0.0
		if flat.length_squared() > 0.01:
			var dir := flat.normalized()
			global_position.x += dir.x * speed * delta
			global_position.z += dir.z * speed * delta
			if game != null and game.has_method("ground_height"):
				global_position.y = game.ground_height(global_position.x, global_position.z) + 0.05
			_face(dir, delta)
			_moving = true
		return

	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= GRAVITY * delta

	if target != null:
		if target.get("vehicle") != null:
			attack_range += 1.35
		var to_target: Vector3 = target.global_position - global_position
		to_target.y = 0.0
		var dist := to_target.length()
		var stand := false

		if kind == "spitter" and dist < SPIT_RANGE and dist > attack_range:
			if _special <= 0.0 and game != null and game.has_method("zombie_spit"):
				_special = SPIT_COOLDOWN * randf_range(0.85, 1.2)
				_attack_fx.rpc()
				var lead: Vector3 = target.global_position + target.velocity * 0.6
				game.zombie_spit(global_position + Vector3.UP * (float(_stats["height"]) - 0.2), lead)
			stand = dist < SPIT_KEEP

		if kind == "tank" and dist < STOMP_RANGE and _special <= 0.0 and game != null and game.has_method("tank_stomp"):
			_special = STOMP_COOLDOWN
			_attack_fx.rpc()
			game.tank_stomp(global_position)

		if dist > attack_range and not stand:
			# Розумне оточення: на середній відстані зомбі обходять гравця з флангів, а не біжать ланцюжком!
			var goal: Vector3 = target.global_position
			if dist > 4.5 and dist < 24.0:
				var right := Vector3(-to_target.z, 0.0, to_target.x).normalized()
				goal += right * (_flank_sign * minf(3.2, dist * 0.24)) + spread * 0.5
			elif dist >= 24.0:
				goal += spread
			var to_goal := goal - global_position
			to_goal.y = 0.0
			var dir := to_goal.normalized() if to_goal.length() > 0.05 else to_target.normalized()
			if _detour > 0.0:
				_detour -= delta
				dir = (_detour_dir + dir * 0.3).normalized()
			velocity.x = dir.x * speed
			velocity.z = dir.z * speed
			_face(dir, delta)
		else:
			velocity.x = 0.0
			velocity.z = 0.0
			if dist > 0.05:
				_face(to_target / dist, delta)
			var y_diff := absf(target.global_position.y - global_position.y)
			if dist <= attack_range and y_diff < 2.2 and _cooldown <= 0.0:
				if kind == "bloater":
					alive = false
					died.emit(zid, 0)
					return
				if target.has_method("take_damage"):
					_cooldown = float(_stats["cooldown"])
					_attack_fx.rpc()
					target.take_damage(float(_stats["damage"]))
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()
	_moving = Vector2(velocity.x, velocity.z).length() > 0.3
	_check_obstacle()

	if global_position.y < FALL_LIMIT:
		if game != null and game.has_method("ground_height"):
			global_position.y = game.ground_height(global_position.x, global_position.z) + 1.6
			velocity = Vector3.ZERO

# Розумний обхід перешкод + ВИБИВАННЯ ЗАЧИНЕНИХ ДВЕРЕЙ!
func _check_obstacle() -> void:
	if target == null or not is_instance_valid(target):
		return
	var game = get_parent()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		var other = c.get_collider()
		if absf(n.y) > 0.5:
			continue
		# Уперся в зачинені двері будинку — б'є по них і вибиває!
		if other != null and other.has_meta("door_id"):
			if _door_bash_cd <= 0.0 and game != null and game.has_method("zombie_bash_door"):
				_door_bash_cd = 0.85 if zone == "house" else 1.05
				var power := 3 if (kind == "tank" or kind == "brute") else (2 if weapon_kind != "" else 1)
				_attack_fx.rpc()
				game.zombie_bash_door(int(other.get_meta("door_id")), power)
			return
		if _detour > 0.0 or (other is CharacterBody3D and not other.is_in_group("vehicles")):
			continue
		var to_t: Vector3 = target.global_position - global_position
		to_t.y = 0.0
		var tangent := Vector3(n.z, 0.0, -n.x).normalized()
		var along := tangent.dot(to_t.normalized())
		if absf(along) < 0.2:
			tangent *= _flank_sign
		elif along < 0.0:
			tangent = -tangent
		_detour_dir = (tangent + Vector3(n.x, 0.0, n.z) * 0.25).normalized()
		_detour = 0.65
		return

func is_headshot(point: Vector3) -> bool:
	var height: float = _stats["height"]
	return point.y - global_position.y > height * 0.74

func take_damage(amount: float, from_peer: int = 1, _headshot := false) -> void:
	if not alive or is_remote:
		return
	alert(3.0)
	health -= amount
	_stagger = float(_stats["stagger"])
	_flash = 0.1
	if _torso != null:
		_torso.material_override = _shared_mat("hit_flash", HIT_COLOR, 0.6)
	if health <= 0.0:
		alive = false
		died.emit(zid, from_peer)

func health_fraction() -> float:
	return clampf(health / maxf(max_health, 1.0), 0.0, 1.0)

func play_death() -> void:
	alive = false
	is_remote = true
	set_physics_process(false)
	set_process(false)
	remove_from_group("zombies")
	if _col != null:
		_col.set_deferred("disabled", true)
	if kind == "bloater":
		queue_free()
		return
	_say("zombie_death", 3.5 if kind == "tank" else -1.0)
	var tween := create_tween()
	tween.tween_property(self, "rotation:x", deg_to_rad(80.0), 0.45 if kind != "tank" else 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_interval(1.0)
	tween.tween_property(self, "position:y", position.y - float(_stats["height"]) * 0.8, 0.7)
	tween.tween_callback(queue_free)

func _face(dir: Vector3, delta: float) -> void:
	var yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * 10.0))

func _nearest_player():
	var best = null
	var best_dist := INF
	var game = get_parent()
	var has_base: bool = game != null and game.has_method("in_base")
	for player in get_tree().get_nodes_in_group("players"):
		if player.get("alive") != true:
			continue
		if has_base and game.in_base(player.global_position):
			continue # гравці на базі в безпеці
		var d: float = global_position.distance_squared_to(player.global_position)
		if d < best_dist:
			best_dist = d
			best = player
	return best
