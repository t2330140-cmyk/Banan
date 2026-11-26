extends CharacterBody3D

const SOLDIER_SCRIPT := preload("res://scripts/soldier_model.gd")
const WEAPON_MODELS := preload("res://scripts/weapon_models.gd")
const ROCKET_SCRIPT := preload("res://scripts/rocket.gd")

signal health_changed(value: float)
signal died
signal respawned
signal downed_changed(is_down: bool, time_left: float)
signal final_death
signal ammo_changed(mag: int, reserve: int, reloading: bool)

const SPEED := 6.0
const JUMP_VELOCITY := 9.2        # високий, відчутний стрибок
const COYOTE_TIME := 0.12         # короткий запас після сходу з краю
const JUMP_BUFFER := 0.12         # запас раннього натискання перед приземленням
const GRAVITY := 26.0
const LOOK_SENS := 0.0032
const NET_RATE := 0.066
const FALL_LIMIT := -25.0
const MAP_LIMIT := WorldGen.PLAY_LIMIT # край карти — у передгір'ях
const USE_DISTANCE := 4.0         # як близько треба підійти до машини
const DOOR_USE_DISTANCE := 3.1    # як близько треба підійти до дверей

# ---- Зброя ----
# 1 — автомат, 2 — дробовик, 3 — снайперка, 4 — ракетниця. Q / колесо миші / кнопка ЗБРОЯ — наступна.
const WEAPON_ORDER := ["rifle", "shotgun", "sniper", "rpg"]
const WEAPONS := {
	"rifle": {
		"name": "АК-47", "mag": 30, "reserve_max": 150, "reserve_start": 120,
		"interval": 0.1, "reload": 2.1, "damage": 26.0, "pellets": 1, "head": 2.6,
		"spread": 0.006, "hip_spread": 0.0, "bloom": 0.007, "recoil": 0.014, "kick": 1.0,
		"auto": true, "aim_fov": 52.0, "falloff": [25.0, 70.0, 0.55], "pierce": 1,
		"sound": "shot", "db": -4.0,
	},
	"shotgun": {
		"name": "ДРОБОВИК", "mag": 6, "reserve_max": 42, "reserve_start": 30,
		"interval": 0.8, "reload": 2.4, "damage": 15.0, "pellets": 9, "head": 1.5,
		"spread": 0.075, "hip_spread": 0.0, "bloom": 0.0, "recoil": 0.05, "kick": 2.0,
		"auto": false, "aim_fov": 66.0, "falloff": [8.0, 28.0, 0.2], "pierce": 1,
		"sound": "shotgun", "db": -2.0,
	},
	"sniper": {
		"name": "СНАЙПЕРКА", "mag": 5, "reserve_max": 30, "reserve_start": 20,
		"interval": 1.2, "reload": 2.8, "damage": 115.0, "pellets": 1, "head": 3.0,
		"spread": 0.0015, "hip_spread": 0.045, "bloom": 0.0, "recoil": 0.07, "kick": 2.5,
		"auto": false, "aim_fov": 20.0, "falloff": [200.0, 300.0, 1.0], "pierce": 3,
		"sound": "sniper", "db": -1.0,
	},
	"rpg": {
		"name": "РАКЕТНИЦЯ", "mag": 1, "reserve_max": 6, "reserve_start": 3,
		"interval": 1.0, "reload": 2.6, "damage": 0.0, "pellets": 1, "head": 1.0,
		"spread": 0.004, "hip_spread": 0.0, "bloom": 0.0, "recoil": 0.08, "kick": 3.0,
		"auto": false, "aim_fov": 58.0, "falloff": [100.0, 200.0, 1.0], "pierce": 1,
		"sound": "rocket", "db": -2.0, "rocket": true,
	},
}
# Залишено для сумісності (HUD міг читати ці значення).
const MAG_SIZE := 30
const RESERVE_MAX := 150
const RANGE := 120.0
const MOVE_SPREAD := 0.03
const AIR_SPREAD := 0.05
const AIM_SPREAD_MULT := 0.3
const BLOOM_MAX := 0.045
const BLOOM_RECOVER := 0.1
const RECOIL_YAW := 0.006
const RECOIL_RECOVER := 5.0
const HIP_FOV := 78.0
const AIM_MOVE_MULT := 0.55
const HIP_GUN_POS := Vector3(0.22, -0.21, -0.42)
const AIM_GUN_POS := Vector3(0.0, -0.115, -0.3)
const SWITCH_TIME := 0.45

# ---- Звук ----
const STEP_LENGTH := 2.2          # метрів між кроками
const REMOTE_SHOT_DB := 0.0       # постріл друга (гучність на відстані 10 м)

# ---- Ліхтарик на зброї ----
const TORCH_RANGE := 30.0
const TORCH_ENERGY := 3.2
const TORCH_COLOR := Color(1.0, 0.95, 0.85)

# ---- Бонуси з аірдропів ----
const POWERUP_TIME := { "rapid": 20.0, "damage": 20.0, "infinite": 20.0, "speed": 15.0 }
const POWERUP_NAMES := {
	"rapid": "ШВИДКОСТРІЛЬНІСТЬ", "damage": "ПОДВІЙНА ШКОДА",
	"infinite": "НЕСКІНЧЕННІ ПАТРОНИ", "speed": "АДРЕНАЛІН",
}
const SPEED_BOOST := 1.4

var peer_id := 1
var display_name := "Гравець"
var color := Color("4ce58a")
var is_local := false
var alive := true
var health := 100.0
# ---- Поранений (лежить і чекає допомоги) ----
const DOWN_TIME := 60.0        # скільки секунд можна лежати, поки не помреш
const REVIVE_TIME := 3.0       # скільки секунд треба піднімати
const REVIVE_DIST := 2.6       # як близько треба підійти
const REVIVE_HEALTH := 25.0    # з яким здоров'ям встає піднятий
var downed := false
var down_left := 0.0
var dead_for_good := false
var _revive_target = null
var _revive_t := 0.0

var controls = null
const ECO := preload("res://scripts/economy.gd")
const SKINS := preload("res://scripts/skins.gd")
var armor_reduction := 0.0   # знає хост: скільки шкоди зрізає бронежилет
var _armor_sent := false
var hunger := 100.0   # ситість (лише свій гравець)
var thirst := 100.0   # вода
var _starve_acc := 0.0
const HUNGER_RATE := 100.0 / 600.0   # 10 хв до нуля
const THIRST_RATE := 100.0 / 420.0   # 7 хв до нуля
var camera: Camera3D = null
var yaw := 0.0
var pitch := -0.08

var weapon := "rifle"
var mag := MAG_SIZE
var reserve := 120
var reloading := false

# Машина, в якій сидимо (null — пішки), і номер сидіння (0 — водій).
var vehicle = null
var seat := -1

var _ammo := {}
var _owned: Array = []      # зброя, куплена на ринку і взята в рейд
var _unarmed := false
var _fire_timer := 0.0
var _reload_timer := 0.0
var _switch_timer := 0.0
var _trigger_down := false
var _bloom := 0.0
var _recoil_left := 0.0
var _aiming := false
var _aim_blend := 0.0
var _bob_time := 0.0
var _gun: Node3D = null
var _models := {}
var _muzzle: Marker3D = null
var _flash_light: OmniLight3D = null
var _flash_mesh: MeshInstance3D = null
var _gun_kick := 0.0
var _flash_timer := 0.0
var _net_timer := 0.0
var _target_pos := Vector3.ZERO
var _target_yaw := 0.0
var _target_pitch := 0.0
var _model = null   # модель бійця, яку бачать інші гравці
var _col: CollisionShape3D = null
var _step_dist := 0.0
var _heard_health := 100.0
var _last_hurt_ms := 0
var _was_reloading := false
var flashlight_on := false
var _torch: SpotLight3D = null
var _torch_lens: StandardMaterial3D = null
var _remote_torch: SpotLight3D = null
var _buffs := {}
var _shake := 0.0
var _vehicle_yaw := 0.0
var _horn_down := false
var _coyote_timer := 0.0
var _jump_buffer := 0.0
var _was_on_floor := true
var _land_dip := 0.0
var _was_downed := false

func _ready() -> void:
	add_to_group("players")
	collision_mask = 3   # світ (1) і зомбі (2)
	for kind in WEAPON_ORDER:
		var w: Dictionary = WEAPONS[kind]
		_ammo[kind] = [int(w["mag"]), int(w["reserve_start"])]
	mag = int(_ammo[weapon][0])
	reserve = int(_ammo[weapon][1])
	_build_body()
	if is_local:
		_load_from_gear()
	_target_pos = global_position

# ---------- Зброя з ринку ----------
# Повертає в акаунт патрони, які залишились на руках (вийшов з рейду живим).
func _return_ammo() -> void:
	for kind in _owned:
		var left: int = int(_ammo[kind][0]) + int(_ammo[kind][1])
		if kind == weapon:
			left = mag + reserve
		if left > 0:
			ECO.add_gear(ECO.ammo_for(kind), left)
		_ammo[kind] = [0, 0]
	_owned = []

# Бере з собою куплену зброю і патрони до неї.
func _load_from_gear() -> void:
	_return_ammo()
	for kind in WEAPON_ORDER:
		var w: Dictionary = WEAPONS[kind]
		if not ECO.owns_weapon(kind):
			_ammo[kind] = [0, 0]
			continue
		_owned.append(kind)
		var ammo_name := ECO.ammo_for(kind)
		var total := mini(ECO.gear_count(ammo_name), int(w["mag"]) + int(w["reserve_max"]))
		if total > 0:
			ECO.add_gear(ammo_name, -total)
		var m := mini(total, int(w["mag"]))
		_ammo[kind] = [m, total - m]
	_unarmed = _owned.is_empty()
	if not _unarmed and not _owned.has(weapon):
		weapon = str(_owned[0])
	mag = int(_ammo[weapon][0])
	reserve = int(_ammo[weapon][1])
	reloading = false
	for k in _models:
		_models[k].visible = (not _unarmed) and k == weapon
	if not _models.is_empty():
		_attach_muzzle()
	_emit_ammo()

func _exit_tree() -> void:
	if is_local and alive:
		_return_ammo()

func _w() -> Dictionary:
	return WEAPONS[weapon]

func _build_body() -> void:
	_col = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	_col.shape = cap
	_col.position.y = 0.9
	add_child(_col)

	# Інших гравців показуємо моделлю людини з автоматом. Свого — не показуємо (вид від першої особи).
	if not is_local:
		_model = Node3D.new()
		_model.set_script(SOLDIER_SCRIPT)
		_model.color = color
		add_child(_model)
		# Просимо власника цього бійця надіслати свої скіни.
		if multiplayer.has_multiplayer_peer() and peer_id != multiplayer.get_unique_id():
			_ask_look.rpc_id(peer_id)
		# Ліхтарик друга — щоб уночі було видно, куди він світить.
		_remote_torch = SpotLight3D.new()
		_remote_torch.position = Vector3(0.18, 1.45, -0.45)
		_remote_torch.light_color = TORCH_COLOR
		_remote_torch.light_energy = 2.6
		_remote_torch.spot_range = 24.0
		_remote_torch.spot_angle = 24.0
		_remote_torch.shadow_enabled = false
		_remote_torch.visible = false
		add_child(_remote_torch)

	var name_label := Label3D.new()
	name_label.text = display_name
	name_label.position = Vector3(0, 2.3, 0)
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.modulate = color
	name_label.outline_modulate = Color(0, 0, 0, 0.8)
	name_label.outline_size = 10
	name_label.font_size = 48
	name_label.pixel_size = 0.008
	name_label.no_depth_test = true
	add_child(name_label)

	if is_local:
		camera = Camera3D.new()
		camera.position = Vector3(0, 1.6, 0)
		camera.fov = 78.0
		camera.far = WorldGen.VIEW_DISTANCE + 200.0 # дальність промальовки (збільшено втричі)
		camera.current = true
		add_child(camera)
		name_label.visible = false
		_build_gun()
		call_deferred("_emit_ammo")
		call_deferred("_broadcast_look")

func _physics_process(delta: float) -> void:
	if multiplayer.is_server() and downed:
		down_left -= delta
		if down_left <= 0.0:
			_finish_off()
	if not is_local:
		return
	if alive:
		_move(delta)
		_revive_tick(delta)
	elif downed and controls != null:
		controls.car_hint = ""
		controls.door_hint = ""
		controls.use_requested = false

	_net_timer += delta
	if _net_timer >= NET_RATE:
		_net_timer = 0.0
		if multiplayer.get_peers().size() > 0:
			_remote_state.rpc(global_position, yaw, pitch, _state_flags())

func _process(delta: float) -> void:
	if is_local:
		return
	if vehicle != null and is_instance_valid(vehicle):
		# Друг сидить у машині — тримаємо його точно на сидінні.
		global_position = vehicle.seat_position(seat)
		_target_pos = global_position
	else:
		var before := global_position
		global_position = global_position.lerp(_target_pos, minf(1.0, delta * 12.0))
		_remote_footsteps(before)
	rotation.y = lerp_angle(rotation.y, _target_yaw, minf(1.0, delta * 12.0))
	if _model != null:
		_model.aim_pitch = lerpf(_model.aim_pitch, _target_pitch, minf(1.0, delta * 12.0))
	if _remote_torch != null:
		_remote_torch.rotation.x = _model.aim_pitch if _model != null else _target_pitch

func _state_flags() -> int:
	var flags := 0
	if _aiming:
		flags |= 1
	if reloading:
		flags |= 2
	if alive:
		flags |= 4
	if flashlight_on:
		flags |= 8
	return flags

# ---------- Керування ----------

func _move(delta: float) -> void:
	var move_input := Vector2.ZERO
	var firing := false
	var want_reload := false
	_aiming = false
	var driving := vehicle != null and seat == 0
	if controls != null:
		move_input = controls.move_vector
		firing = controls.fire_pressed
		want_reload = controls.reload_requested
		controls.reload_requested = false
		_gear_tick()
		_aiming = controls.aim_pressed and not reloading and not driving and _switch_timer <= 0.0
		var sens := LOOK_SENS * (camera.fov / HIP_FOV if camera != null else 1.0)
		yaw -= controls.look_delta.x * sens
		pitch = clampf(pitch - controls.look_delta.y * sens, -1.2, 1.2)
		controls.look_delta = Vector2.ZERO
		if controls.flashlight_requested:
			controls.flashlight_requested = false
			toggle_flashlight()
		if controls.weapon_requested >= 0:
			switch_weapon(WEAPON_ORDER[clampi(controls.weapon_requested, 0, WEAPON_ORDER.size() - 1)])
			controls.weapon_requested = -1
		if controls.weapon_next_requested != 0:
			var idx := WEAPON_ORDER.find(weapon)
			switch_weapon(WEAPON_ORDER[posmod(idx + controls.weapon_next_requested, WEAPON_ORDER.size())])
			controls.weapon_next_requested = 0
		if controls.jump_requested:
			controls.jump_requested = false
			if vehicle == null:
				_jump_buffer = JUMP_BUFFER
		if controls.door_requested:
			controls.door_requested = false
			if vehicle == null:
				_use_door()
		if controls.use_requested:
			controls.use_requested = false
			_use_context()
		# Коробка передач і фари — лише для водія.
		if controls.gear_request != -1:
			if driving and is_instance_valid(vehicle):
				vehicle.set_gear(controls.gear_request)
			controls.gear_request = -1
		if controls.lights_requested:
			controls.lights_requested = false
			if driving and is_instance_valid(vehicle):
				vehicle.cycle_lights()
		_update_car_hint()

	if vehicle != null and is_instance_valid(vehicle):
		_ride(move_input, driving)
		if driving:
			# Водій не стріляє — кнопка вогню стає сигналом.
			var horn: bool = firing or (controls != null and controls.horn_requested)
			if horn and not _horn_down:
				vehicle.honk()
			_horn_down = horn
			if controls != null:
				controls.horn_requested = false
			firing = false
	else:
		_walk(delta, move_input)

	_update_weapon(delta, firing, want_reload)
	_update_buffs(delta)

	if camera != null:
		# М'яке просідання камери при приземленні + трясіння від вибухів.
		_land_dip = move_toward(_land_dip, 0.0, delta * 1.4)
		camera.position.y = 1.6 - _land_dip
		_shake = maxf(0.0, _shake - delta * 2.5)
		var s := _shake * _shake * 0.05
		camera.rotation = Vector3(pitch + randf_range(-s, s), yaw + randf_range(-s, s), randf_range(-s, s) * 0.5)

	if global_position.y < FALL_LIMIT:
		_rescue()

func _walk(delta: float, move_input: Vector2) -> void:
	var grounded := is_on_floor()
	if grounded:
		if not _was_on_floor and velocity.y < -4.5:
			_land_dip = clampf(-velocity.y * 0.012, 0.04, 0.14)
			Sfx.play(self, "step", -9.0)
		_coyote_timer = COYOTE_TIME
		if velocity.y < 0.0:
			velocity.y = -0.1
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		velocity.y -= GRAVITY * delta
	_was_on_floor = grounded

	if _jump_buffer > 0.0:
		_jump_buffer = maxf(0.0, _jump_buffer - delta)
		if _coyote_timer > 0.0:
			velocity.y = JUMP_VELOCITY
			_coyote_timer = 0.0
			_jump_buffer = 0.0
			_was_on_floor = false
			Sfx.play(self, "jump", -7.0)
	var dir := Vector3(move_input.x, 0.0, move_input.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	dir = dir.rotated(Vector3.UP, yaw)
	var speed := SPEED * (AIM_MOVE_MULT if _aiming else 1.0)
	if _buffs.has("speed"):
		speed *= SPEED_BOOST
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	move_and_slide()

	# Не даємо вийти за край карти.
	var island_pos := WorldGen.clamp_to_island(global_position.x, global_position.z, 10.0)
	global_position.x = island_pos.x
	global_position.z = island_pos.y
	_footsteps(delta)

func _ride(move_input: Vector2, driving: bool) -> void:
	# Погляд повертається разом із машиною.
	var vyaw: float = vehicle.yaw
	yaw += wrapf(vyaw - _vehicle_yaw, -PI, PI)
	_vehicle_yaw = vyaw
	velocity = Vector3.ZERO
	if driving:
		vehicle.drive_input = move_input
	global_position = vehicle.seat_position(seat)

func _nearest_vehicle():
	var best = null
	var best_dist := USE_DISTANCE
	for v in get_tree().get_nodes_in_group("vehicles"):
		var d: float = v.global_position.distance_to(global_position)
		if d < best_dist and v.free_seat() >= 0:
			best_dist = d
			best = v
	return best

func _use_vehicle() -> void:
	var game = get_parent()
	if game == null or not game.has_method("use_vehicle"):
		return
	var target = vehicle if vehicle != null else _nearest_vehicle()
	if target == null:
		return
	if multiplayer.is_server():
		game.use_vehicle(int(target.vid), peer_id)
	else:
		game.request_use_vehicle.rpc_id(1, int(target.vid))

func _nearest_door():
	var best = null
	var best_score := DOOR_USE_DISTANCE
	var eye := global_position + Vector3.UP * 1.35
	var fwd := -camera.global_transform.basis.z if camera != null else -global_transform.basis.z
	for dnode in get_tree().get_nodes_in_group("house_doors"):
		if not is_instance_valid(dnode):
			continue
		var dist: float = dnode.distance_to_point(eye)
		if dist > DOOR_USE_DISTANCE:
			continue
		var to_door: Vector3 = (dnode.center_world() - eye).normalized()
		var align := clampf(fwd.dot(to_door), -1.0, 1.0)
		var score := dist - align * 0.55
		if score < best_score:
			best_score = score
			best = dnode
	return best

func _use_door() -> void:
	var door = _nearest_door()
	if door == null:
		return
	var game = get_parent()
	if game != null and game.has_method("toggle_door"):
		if multiplayer.is_server():
			game.toggle_door(int(door.door_id), peer_id)
		else:
			game.request_toggle_door.rpc_id(1, int(door.door_id))
	else:
		door.toggle(true)

func _use_context() -> void:
	if vehicle != null:
		_use_vehicle()
		return
	var mate = _nearest_downed()
	if mate != null:
		_revive_target = mate
		_revive_t = 0.0
		return
	var veh = _nearest_vehicle()
	var door = _nearest_door()
	if door != null and (veh == null or door.distance_to_point(global_position + Vector3.UP * 1.2) < veh.global_position.distance_to(global_position)):
		_use_door()
	elif veh != null:
		_use_vehicle()

func _update_car_hint() -> void:
	if vehicle != null:
		controls.car_hint = "ВИЙТИ"
		controls.door_hint = ""
		controls.driving = seat == 0
		if is_instance_valid(vehicle):
			controls.car_speed = vehicle.speed
			controls.car_gear = vehicle.gear
			controls.car_rpm = vehicle.rpm
			controls.car_lights_mode = vehicle.lights_mode
			controls.car_lights_lit = vehicle.lights_lit
	elif _revive_target != null:
		controls.car_hint = "ПІДНІМАЮ %d%%" % int(_revive_t / REVIVE_TIME * 100.0)
		controls.door_hint = ""
		controls.driving = false
	elif _nearest_downed() != null:
		controls.car_hint = "ПІДНЯТИ"
		controls.door_hint = ""
		controls.driving = false
	else:
		controls.car_hint = "СІСТИ" if _nearest_vehicle() != null else ""
		var door = _nearest_door()
		controls.door_hint = ("ЗАКРИТИ" if bool(door.is_open) else "ВІДКРИТИ") if door != null else ""
		controls.driving = false

# Хост повідомив, де ми сидимо (або що вийшли).
func set_seat(v, index: int) -> void:
	if v == vehicle and index == seat:
		return
	var old = vehicle
	var old_seat := seat
	vehicle = v
	seat = index
	if _col != null:
		_col.set_deferred("disabled", v != null)
	if _model != null:
		_model.position.y = -0.4 if v != null else 0.0
	if v != null:
		_vehicle_yaw = v.yaw
		if is_local:
			# Сіли — дивимося вперед по ходу машини.
			yaw = v.yaw
			pitch = -0.08
		Sfx.play_at(get_parent(), "door", v.global_position + Vector3.UP, -2.0, 5.0, 40.0)
	elif old != null and is_instance_valid(old):
		if is_local:
			old.drive_input = Vector2.ZERO
			global_position = old.exit_position(old_seat)
			velocity = Vector3.ZERO
		_target_pos = global_position
		Sfx.play_at(get_parent(), "door", old.global_position + Vector3.UP, -2.0, 5.0, 40.0)

# ---------- Зброя ----------

func _build_gun() -> void:
	_gun = Node3D.new()
	_gun.position = HIP_GUN_POS
	camera.add_child(_gun)

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.13, 0.14, 0.15)
	metal.metallic = 0.6
	metal.roughness = 0.45

	for kind in WEAPON_ORDER:
		var skin_name := ""
		if kind == "rifle":
			skin_name = ECO.equipped_ak_skin()
		var model: Node3D = WEAPON_MODELS.build(kind, skin_name)
		model.visible = kind == weapon and not _unarmed
		_gun.add_child(model)
		_models[kind] = model

	# Руки від першої особи: тактичні рукави і кисті на рукоятці та цівці.
	var look: Dictionary = SKINS.get_look(ECO.equipped_char_skin())
	var skin := SKINS.mat(look["gloves"], 0.7, 0.0, look["glow_suit"])
	var sleeve := SKINS.mat(look["shirt"], 0.85, 0.0, look["glow_suit"])
	_gun_part(false, Vector3(0.06, 0.07, 0.1), Vector3(0.0, -0.1, 0.12), skin)       # права кисть
	_fp_segment(Vector3(0.0, -0.12, 0.16), Vector3(0.05, -0.26, 0.34), 0.075, sleeve) # правий рукав
	_gun_part(false, Vector3(0.07, 0.05, 0.11), Vector3(0.0, -0.045, -0.26), skin)   # ліва кисть
	_fp_segment(Vector3(-0.02, -0.07, -0.24), Vector3(-0.26, -0.26, 0.05), 0.075, sleeve) # лівий рукав

	# Тактичний ліхтарик під стволом (F або кнопка ЛІХТ).
	var torch_body := _gun_part(true, Vector3(0.022, 0.11, 0.022), Vector3(0, -0.035, -0.36), metal)
	torch_body.rotation_degrees.x = 90.0
	_torch_lens = StandardMaterial3D.new()
	_torch_lens.albedo_color = Color(0.85, 0.85, 0.8)
	_torch_lens.emission_enabled = true
	_torch_lens.emission = Color(1.0, 0.95, 0.8)
	_torch_lens.emission_energy_multiplier = 0.0
	var lens := _gun_part(true, Vector3(0.019, 0.01, 0.019), Vector3(0, -0.035, -0.417), _torch_lens)
	lens.rotation_degrees.x = 90.0
	_torch = SpotLight3D.new()
	_torch.position = Vector3(0, -0.035, -0.43)
	_torch.light_color = TORCH_COLOR
	_torch.light_energy = TORCH_ENERGY
	_torch.spot_range = TORCH_RANGE
	_torch.spot_angle = 26.0
	_torch.spot_attenuation = 1.2
	_torch.shadow_enabled = false # ОПТИМІЗАЦІЯ: тіні від ліхтарика дуже дорогі на телефоні
	_torch.visible = false
	_gun.add_child(_torch)

	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.75, 0.35)
	_flash_light.omni_range = 5.0
	_flash_light.light_energy = 0.0

	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.albedo_color = Color(1.0, 0.85, 0.45)
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var flash_sphere := SphereMesh.new()
	flash_sphere.radius = 0.05
	flash_sphere.height = 0.14
	_flash_mesh = MeshInstance3D.new()
	_flash_mesh.mesh = flash_sphere
	_flash_mesh.material_override = flash_mat
	_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_mesh.visible = false
	_attach_muzzle()

# Спалах пострілу переїжджає на дуло поточної зброї.
func _attach_muzzle() -> void:
	var model: Node3D = _models.get(weapon)
	if model == null:
		return
	_muzzle = model.get_node("Muzzle")
	for node in [_flash_light, _flash_mesh]:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		_muzzle.add_child(node)
		node.position = Vector3.ZERO

func _fp_segment(a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var seg := b - a
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, width, seg.length())
	part.mesh = box
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.transform = Transform3D(Basis.looking_at(seg.normalized(), Vector3.UP), (a + b) * 0.5)
	_gun.add_child(part)

func _gun_part(cylinder: bool, dims: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	if cylinder:
		var cyl := CylinderMesh.new()
		cyl.top_radius = dims.x
		cyl.bottom_radius = dims.x
		cyl.height = dims.y
		cyl.radial_segments = 10
		part.mesh = cyl
	else:
		var box := BoxMesh.new()
		box.size = dims
		part.mesh = box
	part.material_override = mat
	part.position = pos
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gun.add_child(part)
	return part

func switch_weapon(kind: String) -> void:
	if kind == weapon or not WEAPONS.has(kind) or (is_local and not _owned.has(kind)):
		return
	_ammo[weapon] = [mag, reserve]
	weapon = kind
	mag = int(_ammo[kind][0])
	reserve = int(_ammo[kind][1])
	reloading = false
	_switch_timer = SWITCH_TIME
	_fire_timer = maxf(_fire_timer, SWITCH_TIME * 0.7)
	for k in _models:
		_models[k].visible = k == kind
	_attach_muzzle()
	_emit_ammo()
	Sfx.play(self, "switch", -6.0)

func current_spread() -> float:
	var w := _w()
	var horizontal := Vector2(velocity.x, velocity.z).length() / SPEED
	var s := float(w["spread"]) + MOVE_SPREAD * clampf(horizontal, 0.0, 1.0) + _bloom
	if not _aiming:
		s += float(w["hip_spread"])
	if not is_on_floor() and vehicle == null:
		s += AIR_SPREAD
	if _aiming:
		s *= AIM_SPREAD_MULT
	return s

func _update_weapon(delta: float, firing: bool, want_reload: bool) -> void:
	var w := _w()
	_fire_timer = maxf(0.0, _fire_timer - delta)
	_switch_timer = maxf(0.0, _switch_timer - delta)
	_bloom = maxf(0.0, _bloom - BLOOM_RECOVER * delta)

	# Віддача поступово повертає приціл назад.
	var back := _recoil_left * minf(1.0, delta * RECOIL_RECOVER)
	pitch -= back
	_recoil_left -= back

	# Напівавтоматична зброя: один постріл на одне натискання.
	var pull := firing and (bool(w["auto"]) or not _trigger_down)
	_trigger_down = firing

	if reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			var take := mini(int(w["mag"]) - mag, reserve)
			mag += take
			reserve -= take
			reloading = false
			_emit_ammo()
	elif _unarmed:
		pass
	elif want_reload:
		start_reload()
	elif pull and _fire_timer <= 0.0 and _switch_timer <= 0.0:
		if mag > 0:
			_fire_timer = float(w["interval"]) * (0.5 if _buffs.has("rapid") else 1.0)
			_shoot()
		elif reserve <= 0:
			# Патронів немає зовсім — сухе клацання.
			_fire_timer = 0.3
			Sfx.play(self, "dry", -6.0)
		else:
			start_reload()

	_animate_gun(delta)
	if controls != null:
		controls.crosshair_spread = current_spread()
		controls.camera_fov = camera.fov
		if _unarmed:
			controls.weapon_text = "БЕЗ ЗБРОЇ — купи на РИНКУ → ЗБРОЯ ТА СПОРЯДЖЕННЯ"
		else:
			controls.weapon_text = "%s  [%d]  •  %s" % [w["name"], WEAPON_ORDER.find(weapon) + 1, ECO.ammo_for(weapon)]
		controls.scope_overlay = weapon == "sniper" and _aim_blend > 0.85

func start_reload() -> void:
	if reloading or mag >= int(_w()["mag"]) or reserve <= 0:
		return
	reloading = true
	_reload_timer = float(_w()["reload"])
	_emit_ammo()
	Sfx.play(self, "reload", -5.0)

# Нова хвиля — поповнюємо запасні патрони всієї зброї (ракет — +2).
func refill_reserve() -> void:
	_ammo[weapon] = [mag, reserve]
	for kind in WEAPON_ORDER:
		if is_local and not _owned.has(kind):
			continue
		var w: Dictionary = WEAPONS[kind]
		var r: int = int(_ammo[kind][1])
		if kind == "rpg":
			r = mini(r + 2, int(w["reserve_max"]))
		else:
			r = int(w["reserve_max"])
		_ammo[kind][1] = r
	reserve = int(_ammo[weapon][1])
	_emit_ammo()

func _emit_ammo() -> void:
	ammo_changed.emit(mag, reserve, reloading)
	if _models.has("rpg"):
		var warhead = _models["rpg"].get_node_or_null("Warhead")
		if warhead != null:
			warhead.visible = weapon != "rpg" or mag > 0

func _spread_dir(cam_basis: Basis, spread: float) -> Vector3:
	var angle := spread * sqrt(randf())
	var theta := randf() * TAU
	return (-cam_basis.z + cam_basis.x * tan(angle) * cos(theta) + cam_basis.y * tan(angle) * sin(theta)).normalized()

func _ray_exclude() -> Array:
	var list := [get_rid()]
	if vehicle != null and is_instance_valid(vehicle):
		list.append(vehicle.get_rid())
	return list

func _shoot() -> void:
	var w := _w()
	if not _buffs.has("infinite"):
		mag -= 1
	_emit_ammo()

	var cam_basis := camera.global_transform.basis
	var from := camera.global_position
	var muzzle_pos := _muzzle.global_position
	var hit_any := false
	var first_end := from + (-cam_basis.z) * RANGE

	if w.get("rocket", false):
		var dir := _spread_dir(cam_basis, current_spread())
		_fire_rocket(muzzle_pos, dir, true)
		if multiplayer.get_peers().size() > 0:
			_remote_rocket.rpc(muzzle_pos, dir)
	else:
		var zombie_hits := {}
		var barrel_hits := {}
		var ends := []
		for i in int(w["pellets"]):
			var dir := _spread_dir(cam_basis, current_spread())
			ends.append(_trace(from, dir, w, zombie_hits, barrel_hits))
		var headshot_any := false
		for zid in zombie_hits:
			var entry: Array = zombie_hits[zid]
			_send_hit(int(zid), float(entry[0]), bool(entry[1]))
			headshot_any = headshot_any or bool(entry[1])
		for id in barrel_hits:
			_send_barrel_hit(int(id), float(barrel_hits[id]))
		hit_any = zombie_hits.size() > 0
		if controls != null and (hit_any or barrel_hits.size() > 0):
			controls.show_hit(headshot_any)
		first_end = ends[0]
		for i in mini(ends.size(), 3):
			_spawn_tracer(muzzle_pos, ends[i])

	# Віддача: ствол підкидає вгору і трохи вбік.
	var kick := float(w["recoil"]) * randf_range(0.8, 1.2) * (0.6 if _aiming else 1.0)
	pitch += kick
	_recoil_left += kick * 0.75
	yaw += randf_range(-1.0, 1.0) * RECOIL_YAW * float(w["kick"])
	_bloom = minf(BLOOM_MAX, _bloom + float(w["bloom"]))
	_gun_kick = float(w["kick"])
	_flash_timer = 0.045 if weapon != "shotgun" else 0.07
	Sfx.play(self, str(w["sound"]), float(w["db"]))
	# Постріл привертає зомбі у найближчих будинках і лісі!
	var game_ref = get_parent()
	if game_ref != null and game_ref.has_method("alert_zombies_near"):
		var noise_r := 62.0 if (weapon == "sniper" or weapon == "rpg" or weapon == "shotgun") else 44.0
		if multiplayer.is_server():
			game_ref.alert_zombies_near(global_position, noise_r)
		else:
			game_ref.request_noise_alert.rpc_id(1, global_position, noise_r)

	if multiplayer.get_peers().size() > 0 and not w.get("rocket", false):
		_remote_shot.rpc(muzzle_pos, first_end, hit_any, weapon)

# Одна куля/дробина. Снайперка прошиває до 3 зомбі.
func _trace(from: Vector3, dir: Vector3, w: Dictionary, zombie_hits: Dictionary, barrel_hits: Dictionary) -> Vector3:
	var space := get_world_3d().direct_space_state
	var to := from + dir * RANGE
	var exclude := _ray_exclude()
	var end_point := to
	var falloff_cfg: Array = w["falloff"]
	for n in int(w["pierce"]):
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return to
		end_point = hit.position
		var body = hit.collider
		if body != null and body.has_meta("zid") and body.get("alive") == true:
			var headshot: bool = body.has_method("is_headshot") and body.is_headshot(hit.position)
			var dist := from.distance_to(end_point)
			var falloff := 1.0
			var f0: float = falloff_cfg[0]
			var f1: float = falloff_cfg[1]
			if dist > f0:
				falloff = lerpf(1.0, float(falloff_cfg[2]), clampf((dist - f0) / (f1 - f0), 0.0, 1.0))
			var damage := float(w["damage"]) * falloff * (float(w["head"]) if headshot else 1.0)
			if _buffs.has("damage"):
				damage *= 2.0
			var zid := int(body.get_meta("zid"))
			if zombie_hits.has(zid):
				zombie_hits[zid][0] = float(zombie_hits[zid][0]) + damage
				zombie_hits[zid][1] = bool(zombie_hits[zid][1]) or headshot
			else:
				zombie_hits[zid] = [damage, headshot]
			_spawn_impact(end_point, hit.normal, true)
			exclude.append(body.get_rid())
			continue
		if body != null and body.has_meta("barrel_id"):
			# Влучив у бочку: перше влучання підпалює, друге — вибух.
			var id := int(body.get_meta("barrel_id"))
			barrel_hits[id] = float(barrel_hits.get(id, 0.0)) + float(w["damage"])
		_spawn_impact(end_point, hit.normal, false)
		return end_point
	return end_point

func _fire_rocket(from: Vector3, dir: Vector3, report: bool) -> void:
	var parent = get_parent()
	if parent == null:
		return
	var rocket := Node3D.new()
	rocket.set_script(ROCKET_SCRIPT)
	rocket.dir = dir
	rocket.shooter_peer = peer_id
	rocket.report = report
	rocket.exclude = _ray_exclude()
	parent.add_child(rocket)
	rocket.global_position = from

@rpc("any_peer", "call_remote", "unreliable")
func _remote_rocket(from: Vector3, dir: Vector3) -> void:
	if _model != null:
		_model.fire()
	Sfx.play_at(self, "rocket", from, REMOTE_SHOT_DB, 10.0, 150.0)
	_fire_rocket(from, dir, false)

func _animate_gun(delta: float) -> void:
	if _gun == null:
		return
	var w := _w()
	_aim_blend = move_toward(_aim_blend, 1.0 if _aiming else 0.0, delta * 6.0)
	camera.fov = lerpf(HIP_FOV, float(w["aim_fov"]), _aim_blend)
	_gun_kick = maxf(0.0, _gun_kick - delta * 14.0)
	# Снайперський приціл на весь екран — модель ховаємо.
	_gun.visible = not (weapon == "sniper" and _aim_blend > 0.85)

	var moving := Vector2(velocity.x, velocity.z).length() > 0.5 and is_on_floor()
	if moving:
		_bob_time += delta * 9.0
	var bob_amount := (0.012 if moving else 0.0) * (1.0 - _aim_blend * 0.8)
	var bob := Vector3(sin(_bob_time * 0.5) * bob_amount, -absf(sin(_bob_time)) * bob_amount, 0.0)

	var pos := HIP_GUN_POS.lerp(AIM_GUN_POS, _aim_blend) + bob
	pos.z += _gun_kick * 0.05
	var rot_x := _gun_kick * 0.07
	if reloading:
		var t := 1.0 - _reload_timer / float(w["reload"])
		var dip := sin(t * PI)
		pos.y -= dip * 0.12
		rot_x -= dip * 0.7
		_gun.rotation.z = dip * 0.5
	else:
		_gun.rotation.z = 0.0
	if _switch_timer > 0.0:
		# Зміна зброї: нова піднімається знизу.
		pos.y -= (_switch_timer / SWITCH_TIME) * 0.3
		rot_x -= (_switch_timer / SWITCH_TIME) * 0.6
	if vehicle != null and seat == 0:
		pos.y -= 0.25 # водій тримає кермо — зброя опущена
	_gun.position = pos
	_gun.rotation.x = rot_x

	if _flash_timer > 0.0:
		_flash_timer -= delta
		_flash_light.light_energy = 3.0
		_flash_mesh.visible = true
		_flash_mesh.scale = Vector3.ONE * (1.8 if weapon == "shotgun" or weapon == "rpg" else 1.0)
		_flash_mesh.rotation.z = randf() * TAU
	else:
		_flash_light.light_energy = 0.0
		_flash_mesh.visible = false

func _send_hit(zid: int, damage: float, headshot: bool) -> void:
	var game = get_parent()
	if game == null:
		return
	if multiplayer.is_server():
		game.apply_hit(zid, damage, peer_id, headshot)
	else:
		game.request_hit.rpc_id(1, zid, damage, headshot)

func _send_barrel_hit(id: int, damage: float) -> void:
	var game = get_parent()
	if game == null or not game.has_method("apply_barrel_hit"):
		return
	if multiplayer.is_server():
		game.apply_barrel_hit(id, damage, peer_id)
	else:
		game.request_barrel_hit.rpc_id(1, id, damage)

# ---------- Ліхтарик ----------

func toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	if _torch != null:
		_torch.visible = flashlight_on
	if _torch_lens != null:
		_torch_lens.emission_energy_multiplier = 6.0 if flashlight_on else 0.0
	if controls != null:
		controls.flashlight_on = flashlight_on
	Sfx.play(self, "torch", -4.0)

# ---------- Бонуси з аірдропів ----------

# Хост надсилає гравцю бонус, який той знайшов.
@rpc("authority", "call_remote", "reliable")
func grant_powerup(kind: String) -> void:
	apply_powerup(kind)

func apply_powerup(kind: String) -> void:
	if kind == "rockets":
		if is_local and not _owned.has("rpg"):
			return
		_ammo[weapon] = [mag, reserve]
		_ammo["rpg"][1] = mini(int(_ammo["rpg"][1]) + 3, int(WEAPONS["rpg"]["reserve_max"]))
		reserve = int(_ammo[weapon][1])
		_emit_ammo()
		return
	if not POWERUP_TIME.has(kind):
		return
	_buffs[kind] = float(POWERUP_TIME[kind])
	if kind == "infinite" and not _unarmed:
		mag = int(_w()["mag"])
		reserve = int(_w()["reserve_max"])
		reloading = false
		_emit_ammo()

func _update_buffs(delta: float) -> void:
	var lines := []
	for kind in _buffs.keys():
		var left: float = float(_buffs[kind]) - delta
		if left <= 0.0:
			_buffs.erase(kind)
			continue
		_buffs[kind] = left
		lines.append("%s  %d с" % [POWERUP_NAMES.get(kind, kind), ceili(left)])
	if controls != null:
		controls.buff_lines = lines

# Аптечка (рахує хост, бо здоров'я — на хості).
func heal_full() -> void:
	if not multiplayer.is_server() or not alive:
		return
	health = 100.0
	_push_health()

func add_shake(amount: float) -> void:
	_shake = minf(1.5, _shake + amount)

@rpc("any_peer", "call_remote", "unreliable")
func _remote_shot(from: Vector3, to: Vector3, hit_zombie: bool, kind: String = "rifle") -> void:
	# Трасер і спалах — від автомата в руках моделі друга.
	if _model != null:
		_model.fire()
		from = _model.muzzle_position()
	# Постріл друга чути з того місця, де він стоїть: що далі — то тихіше і глухіше.
	var w: Dictionary = WEAPONS.get(kind, WEAPONS["rifle"])
	Sfx.play_at(self, str(w["sound"]), from, REMOTE_SHOT_DB, 10.0, 200.0)
	_spawn_tracer(from, to)
	if from.distance_to(to) < RANGE - 0.5:
		_spawn_impact(to, (from - to).normalized(), hit_zombie)

func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var parent = get_parent()
	if parent == null or from.distance_to(to) < 0.3:
		return
	# Трасер — коротка яскрава «смужка» біля початку траєкторії, як справжня куля.
	var length := minf(from.distance_to(to), 6.0)
	var tracer := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.015, 0.015, length)
	tracer.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.45)
	tracer.material_override = mat
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(tracer)
	var dir := (to - from).normalized()
	tracer.global_position = from + dir * (length * 0.5 + 0.5)
	tracer.look_at(to, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	var tween := tracer.create_tween()
	tween.tween_property(tracer, "global_position", to - dir * length * 0.5, 0.05)
	tween.tween_callback(tracer.queue_free)

func _spawn_impact(point: Vector3, normal: Vector3, blood: bool) -> void:
	var parent = get_parent()
	if parent == null:
		return
	var puff := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.08 if blood else 0.1
	sphere.height = sphere.radius * 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	puff.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.6, 0.05, 0.04, 0.9) if blood else Color(0.55, 0.48, 0.38, 0.8)
	puff.material_override = mat
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(puff)
	puff.global_position = point + normal * 0.05
	var tween := puff.create_tween()
	tween.set_parallel(true)
	tween.tween_property(puff, "scale", Vector3.ONE * (2.2 if blood else 3.0), 0.25)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tween.chain().tween_callback(puff.queue_free)

	if blood:
		Sfx.play_at(parent, "impact_flesh", point, -3.0, 4.0, 45.0)
	else:
		Sfx.play_at(parent, "impact_ground", point, -10.0, 3.0, 35.0)

# ---------- Кроки ----------

func _footsteps(delta: float) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or hspeed < 0.5:
		return
	_step_dist += hspeed * delta
	if _step_dist >= STEP_LENGTH:
		_step_dist = 0.0
		Sfx.play(self, "step", -15.0 if _aiming else -12.0)

# Кроки друга чути поруч з ним.
func _remote_footsteps(before: Vector3) -> void:
	if _model == null or not _model.alive:
		return
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	if moved > 1.0:
		return # телепорт після відродження — не крок
	_step_dist += moved
	if _step_dist >= STEP_LENGTH:
		_step_dist = 0.0
		Sfx.play_at(self, "step", global_position, -6.0, 3.0, 25.0)

# Страховка: якщо гравець якось провалився під землю — повертаємо на поверхню.
func _rescue() -> void:
	var spot := global_position
	var parent = get_parent()
	if parent != null and parent.has_method("ground_height"):
		spot.y = parent.ground_height(spot.x, spot.z) + 2.0
	else:
		spot.y = 5.0
	global_position = spot
	velocity = Vector3.ZERO

@rpc("any_peer", "call_remote", "unreliable")
func _remote_state(pos: Vector3, new_yaw: float, new_pitch: float = 0.0, flags: int = 4) -> void:
	_target_pos = pos
	_target_yaw = new_yaw
	_target_pitch = new_pitch
	var now_reloading := (flags & 2) != 0
	if now_reloading and not _was_reloading:
		Sfx.play_at(self, "reload", global_position + Vector3.UP * 1.3, -6.0, 3.0, 25.0)
	_was_reloading = now_reloading
	flashlight_on = (flags & 8) != 0 and (flags & 4) != 0
	if _remote_torch != null:
		_remote_torch.visible = flashlight_on
	if _model != null:
		_model.aiming = (flags & 1) != 0
		_model.reloading = (flags & 2) != 0
		_model.alive = (flags & 4) != 0

func take_damage(amount: float) -> void:
	if not multiplayer.is_server() or not alive:
		return
	var g = get_parent()
	if g != null and g.has_method("in_base") and g.in_base(global_position):
		return # на базі зомбі не можуть поранити
	health = maxf(0.0, health - amount * (1.0 - armor_reduction))
	_push_health()
	if health <= 0.0:
		# Не вмирає одразу — падає і чекає, поки друг підніме (DOWN_TIME секунд).
		# Поки лежить, alive = false, тож зомбі його не чіпають.
		alive = false
		if multiplayer.get_peers().is_empty():
			# Граєш сам — нікому піднімати: одразу смерть і вихід у меню.
			_push_alive(false)
			var g0 = get_parent()
			if g0 != null and g0.has_method("vehicle_eject"):
				g0.vehicle_eject(peer_id)
			_finish_off()
			return
		downed = true
		down_left = DOWN_TIME
		_push_alive(false)
		_set_downed.rpc(true, DOWN_TIME)
		var game = get_parent()
		if game != null and game.has_method("vehicle_eject"):
			game.vehicle_eject(peer_id)

func _push_health() -> void:
	if peer_id == multiplayer.get_unique_id():
		_apply_health(health)
	else:
		_sync_health.rpc_id(peer_id, health)

func _push_alive(value: bool) -> void:
	if peer_id == multiplayer.get_unique_id():
		_apply_alive(value)
	else:
		_sync_alive.rpc_id(peer_id, value)

@rpc("authority", "call_remote", "reliable")
func _sync_health(value: float) -> void:
	_apply_health(value)

@rpc("authority", "call_remote", "reliable")
func _sync_alive(value: bool) -> void:
	_apply_alive(value)

@rpc("authority", "call_remote", "reliable")
func _respawn(spot: Vector3) -> void:
	global_position = spot
	velocity = Vector3.ZERO
	_target_pos = spot

func _apply_health(value: float) -> void:
	# Звук болю, коли зомбі б'є (не частіше ніж раз на 0.35 с).
	if value < _heard_health - 0.01:
		var now := Time.get_ticks_msec()
		if value <= 0.0:
			Sfx.play(self, "hurt", 0.0, 0.7)
		elif now - _last_hurt_ms > 350:
			_last_hurt_ms = now
			Sfx.play(self, "hurt", -3.0)
	_heard_health = value
	health = value
	health_changed.emit(health)

# Остаточна смерть (ніхто не підняв). Викликається у власника гравця.
func _lose_everything() -> void:
	died.emit()
	if true: # (лише у власника)
		if peer_id == multiplayer.get_unique_id():
			# загинув — патрони на руках згоріли, зброю і спорядження втрачено
			for k in _owned:
				_ammo[k] = [0, 0]
			_owned = []
			mag = 0
			reserve = 0
			ECO.lose_equipped()
			_armor_sent = false
			hunger = 100.0
			thirst = 100.0

func _apply_alive(value: bool) -> void:
	alive = value
	if value:
		if is_local and _was_downed:
			_emit_ammo() # підняли — зброя та патрони залишаються
		elif is_local:
			_load_from_gear() # після смерті — лише те, що є в акаунті
		else:
			var w := _w()
			mag = int(w["mag"])
			reserve = maxi(reserve, int(w["reserve_start"]))
			reloading = false
			_emit_ammo()
		_was_downed = false
		respawned.emit()

func _respawn_host() -> void:
	if not is_inside_tree():
		return
	var parent = get_parent()
	var spot := Vector3(randf_range(-8.0, 8.0), 0.0, randf_range(-8.0, 8.0))
	if parent != null and parent.has_method("base_spawn"):
		spot = parent.base_spawn()
	elif parent != null and parent.has_method("ground_height"):
		spot.y = parent.ground_height(spot.x, spot.z) + 2.0
	else:
		spot.y = global_position.y + 2.0

	health = 100.0
	alive = true
	_push_health()
	_push_alive(true)

	if peer_id == multiplayer.get_unique_id():
		global_position = spot
		velocity = Vector3.ZERO
		_target_pos = spot
	else:
		_respawn.rpc_id(peer_id, spot)


# ---------- Спорядження: бронежилет і аптечки (лише свій гравець) ----------
func _gear_tick() -> void:
	if not _armor_sent:
		_armor_sent = true
		var r: float = ECO.armor_reduction()
		if multiplayer.is_server():
			armor_reduction = r
		else:
			_set_armor.rpc_id(1, r)
		if r > 0.0:
			controls.toast("Бронежилет: -%d%% шкоди" % int(r * 100.0))
	controls.medkits_left = ECO.equipped_medkits()
	_survival_tick()
	if controls.medkit_requested:
		controls.medkit_requested = false
		if not alive or health >= 100.0:
			return
		if ECO.use_medkit():
			if multiplayer.is_server():
				_heal(ECO.MEDKIT_HEAL)
			else:
				_req_heal.rpc_id(1, ECO.MEDKIT_HEAL)
			controls.toast("Аптечка: +%d HP" % int(ECO.MEDKIT_HEAL), Style.PRIMARY)

@rpc("any_peer", "call_remote", "reliable")
func _set_armor(r: float) -> void:
	if multiplayer.get_remote_sender_id() == peer_id:
		armor_reduction = clampf(r, 0.0, 0.45)

@rpc("any_peer", "call_remote", "reliable")
func _req_heal(amount: float) -> void:
	if multiplayer.get_remote_sender_id() == peer_id:
		_heal(minf(amount, ECO.MEDKIT_HEAL))

func _heal(amount: float) -> void:
	if not multiplayer.is_server() or not alive:
		return
	health = minf(100.0, health + amount)
	_push_health()


# ---------- Голод і спрага (як у DayZ / Rust) ----------
func _survival_tick() -> void:
	var dt := get_physics_process_delta_time()
	var g = get_parent()
	var safe: bool = g != null and g.has_method("in_base") and g.in_base(global_position)
	if alive and not safe:
		var mult := 1.6 if _buffs.has("speed") else 1.0
		hunger = maxf(0.0, hunger - HUNGER_RATE * dt * mult)
		thirst = maxf(0.0, thirst - THIRST_RATE * dt * mult)
		if hunger <= 0.0 or thirst <= 0.0:
			_starve_acc += dt
			if _starve_acc >= 2.0:
				_starve_acc = 0.0
				var dmg := 3.0 * (2.0 if hunger <= 0.0 and thirst <= 0.0 else 1.0)
				if multiplayer.is_server():
					_starve(dmg)
				else:
					_req_starve.rpc_id(1, dmg)
	var warn := ""
	if hunger < 25.0 or thirst < 25.0:
		warn = "  ⚠"
	controls.survival_text = "ЇЖА %d%%   ВОДА %d%%%s" % [int(hunger), int(thirst), warn]
	controls.food_left = ECO.supply_count("Консерва") + ECO.supply_count("Пляшка води")
	controls.energy_left = ECO.supply_count("Енергетик")
	if controls.food_requested:
		controls.food_requested = false
		# їмо те, чого бракує найбільше
		var order := ["Пляшка води", "Консерва"] if thirst <= hunger else ["Консерва", "Пляшка води"]
		for item in order:
			if ECO.use_supply(item):
				_consume(item)
				break
	if controls.energy_requested:
		controls.energy_requested = false
		if alive and ECO.use_supply("Енергетик"):
			_consume("Енергетик")

func _consume(item: String) -> void:
	var d: Dictionary = ECO.SUPPLIES[item]
	hunger = minf(100.0, hunger + float(d["food"]))
	thirst = minf(100.0, thirst + float(d["water"]))
	if bool(d["speed"]):
		_buffs["speed"] = float(POWERUP_TIME["speed"])
	controls.toast(item + "!", Style.PRIMARY, 1.5)

@rpc("any_peer", "call_remote", "reliable")
func _req_starve(amount: float) -> void:
	if multiplayer.get_remote_sender_id() == peer_id:
		_starve(minf(amount, 6.0))

func _starve(amount: float) -> void:
	if not multiplayer.is_server() or not alive:
		return
	# голод бронежилет не зрізає
	var keep := armor_reduction
	armor_reduction = 0.0
	take_damage(amount)
	armor_reduction = keep

# ---------- Скіни (видно іншим гравцям) ----------
func _broadcast_look() -> void:
	if not is_local or not multiplayer.has_multiplayer_peer():
		return
	_set_look.rpc(ECO.equipped_char_skin(), ECO.equipped_ak_skin())

@rpc("any_peer", "call_remote", "reliable")
func _ask_look() -> void:
	if is_local:
		_set_look.rpc_id(multiplayer.get_remote_sender_id(), ECO.equipped_char_skin(), ECO.equipped_ak_skin())

@rpc("any_peer", "call_remote", "reliable")
func _set_look(char_skin: String, ak_skin: String) -> void:
	if multiplayer.get_remote_sender_id() != peer_id:
		return
	if not SKINS.CHAR_SKINS.has(char_skin):
		char_skin = ""
	if not WEAPON_MODELS.AK_SKINS.has(ak_skin):
		ak_skin = ""
	if _model != null and _model.has_method("set_look"):
		_model.set_look(char_skin, ak_skin)


# ---------- Поранений: падіння, підйом, остаточна смерть ----------

# Хост розсилає всім: гравець упав / встав (і скільки часу лишилось).
@rpc("authority", "call_local", "reliable")
func _set_downed(value: bool, time_left: float) -> void:
	downed = value
	down_left = time_left
	if value:
		_was_downed = true
		if is_local:
			_revive_target = null
	downed_changed.emit(value, time_left)

# Найближчий друг, що лежить поранений.
func _nearest_downed():
	if vehicle != null or not alive:
		return null
	var best = null
	var best_d := REVIVE_DIST
	for p in get_tree().get_nodes_in_group("players"):
		if p == self or not is_instance_valid(p) or p.get("downed") != true:
			continue
		var d: float = p.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = p
	return best

# Свій гравець піднімає друга: треба стояти поруч REVIVE_TIME секунд.
func _revive_tick(delta: float) -> void:
	if _revive_target == null:
		return
	var t = _revive_target
	if not is_instance_valid(t) or t.get("downed") != true or vehicle != null \
			or t.global_position.distance_to(global_position) > REVIVE_DIST + 0.4:
		_revive_target = null
		_revive_t = 0.0
		return
	_revive_t += delta
	if _revive_t >= REVIVE_TIME:
		_revive_target = null
		_revive_t = 0.0
		if multiplayer.is_server():
			revive_by(t, peer_id)
		else:
			t._req_revive.rpc_id(1)
		if controls != null:
			controls.toast("Ти підняв " + str(t.display_name) + "!", Style.PRIMARY, 2.0)

@rpc("any_peer", "call_remote", "reliable")
func _req_revive() -> void:
	if not multiplayer.is_server():
		return
	var g = get_parent()
	var helper = g.get_node_or_null("P_" + str(multiplayer.get_remote_sender_id())) if g != null else null
	if helper != null:
		revive_by(helper, int(helper.peer_id))

# Хост: підняти гравця (перевіряє, що помічник живий і поруч).
func revive_by(helper, _helper_peer: int) -> void:
	if not multiplayer.is_server() or not downed:
		return
	if helper == null or not is_instance_valid(helper) or helper.get("alive") != true:
		return
	if helper.global_position.distance_to(global_position) > REVIVE_DIST + 1.5:
		return
	downed = false
	_set_downed.rpc(false, 0.0)
	health = REVIVE_HEALTH
	alive = true
	_push_health()
	_push_alive(true)

# Хост: час вийшов, ніхто не підняв — гравець помирає остаточно.
func _finish_off() -> void:
	downed = false
	dead_for_good = true
	_set_downed.rpc(false, 0.0)
	if peer_id == multiplayer.get_unique_id():
		_final_death()
	else:
		_final_death_rpc.rpc_id(peer_id)

@rpc("authority", "call_remote", "reliable")
func _final_death_rpc() -> void:
	_final_death()

# У власника: втрачає спорядження, бачить екран смерті й виходить у меню.
func _final_death() -> void:
	dead_for_good = true
	_lose_everything()
	final_death.emit()
	if multiplayer.is_server() and not multiplayer.get_peers().is_empty():
		return # хост лишається спостерігати, щоб гра не зупинилась для інших
	get_tree().create_timer(4.0).timeout.connect(func():
		var g = get_parent()
		if g != null and is_instance_valid(g) and g.has_method("_on_exit"):
			g._on_exit())
