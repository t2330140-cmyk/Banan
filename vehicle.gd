extends CharacterBody3D

# Джип на 5 місць: водій, пасажир спереду і троє ззаду.
#  • Сісти / вийти — E або кнопка АВТО (треба стояти поруч).
#  • Водій кермує джойстиком / WASD, сигналить кнопкою ВОГОНЬ / H.
#  • Пасажири можуть стріляти прямо з машини!
#  • На швидкості джип збиває зомбі.
#  • Коробка передач: 1 — їдемо, N — нейтраль (газ лише крутить двигун, машина котиться).
#    Якщо розкрутити двигун на N і ввімкнути 1 — джип ривком рушає з місця.
#  • Фари: АВТО (самі вмикаються вночі) / УВІМК / ВИМК — промені світла, стопи, задній хід.
# Машину рахує той, хто за кермом, і розсилає її положення друзям.

const MAX_SPEED := 17.0
const REVERSE_SPEED := 6.0
const ACCEL := 8.0
const BRAKE := 16.0
const DRAG := 1.8
const STEER_RATE := 1.7
const NET_RATE := 0.066
const MAP_LIMIT := WorldGen.PLAY_LIMIT # край карти — у передгір'ях
const RAM_SPEED := 4.0
const RAM_DAMAGE := 9.0          # шкода = швидкість × RAM_DAMAGE
const NEUTRAL_DRAG := 0.8        # на N джип довго котиться
const GEAR_KICK := 5.0           # ривок, якщо ввімкнути 1 на високих обертах
const LIGHTS_AUTO := 0
const LIGHTS_ON := 1
const LIGHTS_OFF := 2
# Сидіння (позиція «ніг» гравця відносно машини; камера на 1.6 м вище).
const SEATS := [
	Vector3(-0.45, 0.15, -0.15), Vector3(0.45, 0.15, -0.15),
	Vector3(-0.6, 0.25, 1.05), Vector3(0.0, 0.25, 1.05), Vector3(0.6, 0.25, 1.05),
]
const PAINTS := [Color(0.33, 0.38, 0.22), Color(0.62, 0.14, 0.1), Color(0.18, 0.32, 0.55)]

var vid := 0
var paint_index := 0
var seats := [0, 0, 0, 0, 0]   # peer id у кожному сидінні (0 — вільне)
var speed := 0.0
var yaw := 0.0
var drive_input := Vector2.ZERO
var noise: FastNoiseLite = null
var gear := 1                    # 1 — перша, 0 — нейтраль (N)
var lights_mode := LIGHTS_AUTO
var lights_lit := false
var rpm := 0.0                   # оберти двигуна 0..1

var _visual: Node3D = null
var _wheels: Array = []
var _front_pivots: Array = []
var _engine: AudioStreamPlayer3D = null
var _headlights: Array = []
var _head_mat: StandardMaterial3D = null
var _brake_mat: StandardMaterial3D = null
var _reverse_mat: StandardMaterial3D = null
var _beam_mat: StandardMaterial3D = null
var _beams: Array = []
var _tail_light: OmniLight3D = null
var _remote_brake := 0.0
var _steer := 0.0
var _net_timer := 0.0
var _target_pos := Vector3.ZERO
var _target_yaw := 0.0
var _ram_cooldown := {}

func _ready() -> void:
	add_to_group("vehicles")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 1
	collision_mask = 1               # зомбі (шар 2) не зупиняють машину — їх збиваємо
	rotation.y = yaw
	_target_pos = position
	_target_yaw = yaw
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 1.1, 4.4)
	col.shape = shape
	col.position.y = 1.15
	add_child(col)
	_build_model()
	_engine = AudioStreamPlayer3D.new()
	_engine.stream = Sfx.get_stream("engine")
	_engine.unit_size = 8.0
	_engine.max_distance = 90.0
	_engine.volume_db = -6.0
	_engine.position = Vector3(0, 1.0, -1.5)
	add_child(_engine)

func driver_peer() -> int:
	return int(seats[0])

func driven_locally() -> bool:
	return driver_peer() != 0 and driver_peer() == multiplayer.get_unique_id()

func free_seat() -> int:
	for i in seats.size():
		if int(seats[i]) == 0:
			return i
	return -1

func seat_position(index: int) -> Vector3:
	return to_global(SEATS[clampi(index, 0, SEATS.size() - 1)])

# Куди висадити гравця: ліві сидіння — ліворуч, праві — праворуч, середнє — ззаду.
func exit_position(index: int) -> Vector3:
	var local: Vector3 = SEATS[clampi(index, 0, SEATS.size() - 1)]
	var side := -2.3 if local.x < -0.1 else (2.3 if local.x > 0.1 else 0.0)
	var back := 3.2 if side == 0.0 else local.z
	var p := to_global(Vector3(side, 0.0, back))
	if noise != null:
		p.y = WorldGen.surface_height(noise, p.x, p.z) + 0.4
	return p

# ---------- Модель: відкритий армійський джип ----------

func _mat(color: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	(parent if parent != null else _visual).add_child(mi)
	return mi

func _build_model() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var paint := _mat(PAINTS[paint_index % PAINTS.size()], 0.6, 0.2)
	var dark := _mat(Color(0.08, 0.08, 0.08), 0.8)
	var metal := _mat(Color(0.25, 0.26, 0.27), 0.4, 0.7)
	var seat_mat := _mat(Color(0.22, 0.16, 0.11), 0.9)
	var glass := _mat(Color(0.6, 0.75, 0.85, 0.22), 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_box(Vector3(2.0, 0.5, 4.4), Vector3(0, 0.7, 0), paint)              # рама
	_box(Vector3(1.9, 0.36, 1.35), Vector3(0, 1.1, -1.5), paint)         # капот
	_box(Vector3(1.7, 0.42, 0.08), Vector3(0, 0.95, -2.22), dark)        # решітка
	_box(Vector3(2.1, 0.16, 0.25), Vector3(0, 0.55, -2.25), metal)       # бампер
	_box(Vector3(2.1, 0.16, 0.25), Vector3(0, 0.55, 2.25), metal)
	for sx in [-0.98, 0.98]:
		_box(Vector3(0.08, 0.45, 2.9), Vector3(sx, 1.15, 0.6), paint)    # борти
		_box(Vector3(0.36, 0.12, 1.1), Vector3(sx * 1.0, 1.0, -1.4), paint)  # крила над колесами
		_box(Vector3(0.36, 0.12, 1.1), Vector3(sx * 1.0, 1.0, 1.4), paint)
	_box(Vector3(2.0, 0.45, 0.08), Vector3(0, 1.15, 2.0), paint)         # задній борт
	_box(Vector3(1.9, 0.22, 0.3), Vector3(0, 1.2, -0.72), dark)          # приладова панель

	# Лобове скло і дуга безпеки
	for sx in [-0.9, 0.9]:
		_box(Vector3(0.06, 0.8, 0.06), Vector3(sx, 1.68, -0.82), metal)
		_box(Vector3(0.07, 1.0, 0.07), Vector3(sx, 1.78, 0.45), metal)
	_box(Vector3(1.86, 0.06, 0.06), Vector3(0, 2.08, -0.82), metal)
	_box(Vector3(1.86, 0.07, 0.07), Vector3(0, 2.28, 0.45), metal)
	_box(Vector3(1.76, 0.72, 0.02), Vector3(0, 1.68, -0.82), glass)

	# Сидіння
	for i in 2:
		var s: Vector3 = SEATS[i]
		_box(Vector3(0.55, 0.14, 0.5), Vector3(s.x, 0.98, s.z + 0.05), seat_mat)
		_box(Vector3(0.55, 0.6, 0.12), Vector3(s.x, 1.3, s.z + 0.32), seat_mat)
	_box(Vector3(1.8, 0.14, 0.55), Vector3(0, 1.0, 1.1), seat_mat)
	_box(Vector3(1.8, 0.6, 0.12), Vector3(0, 1.32, 1.42), seat_mat)

	# Кермо
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.18
	wheel_mesh.bottom_radius = 0.18
	wheel_mesh.height = 0.04
	var steering := MeshInstance3D.new()
	steering.mesh = wheel_mesh
	steering.material_override = dark
	steering.position = Vector3(-0.45, 1.38, -0.5)
	steering.rotation_degrees.x = 60.0
	_visual.add_child(steering)

	# Запаска ззаду
	var spare_mesh := CylinderMesh.new()
	spare_mesh.top_radius = 0.38
	spare_mesh.bottom_radius = 0.38
	spare_mesh.height = 0.25
	var spare := MeshInstance3D.new()
	spare.mesh = spare_mesh
	spare.material_override = dark
	spare.position = Vector3(0, 1.2, 2.18)
	spare.rotation_degrees.x = 90.0
	_visual.add_child(spare)

	# Колеса (передні повертаються)
	var tire := CylinderMesh.new()
	tire.top_radius = 0.42
	tire.bottom_radius = 0.42
	tire.height = 0.3
	tire.radial_segments = 14
	for sx in [-0.95, 0.95]:
		for sz in [-1.4, 1.4]:
			var pivot := Node3D.new()
			pivot.position = Vector3(sx, 0.42, sz)
			_visual.add_child(pivot)
			var spin := Node3D.new()
			pivot.add_child(spin)
			var w := MeshInstance3D.new()
			w.mesh = tire
			w.material_override = dark
			w.rotation.z = PI * 0.5
			spin.add_child(w)
			_box(Vector3(0.32, 0.12, 0.12), Vector3.ZERO, metal, spin)  # диск — щоб було видно обертання
			_wheels.append(spin)
			if sz < 0.0:
				_front_pivots.append(pivot)

	# Фари і стоп-сигнали
	_head_mat = _mat(Color(0.9, 0.9, 0.8), 0.2)
	_head_mat.emission_enabled = true
	_head_mat.emission = Color(1.0, 0.95, 0.8)
	_head_mat.emission_energy_multiplier = 0.0
	_brake_mat = _mat(Color(0.5, 0.05, 0.05), 0.3)
	_brake_mat.emission_enabled = true
	_brake_mat.emission = Color(1.0, 0.1, 0.05)
	_brake_mat.emission_energy_multiplier = 0.0
	_reverse_mat = _mat(Color(0.8, 0.8, 0.8), 0.3)
	_reverse_mat.emission_enabled = true
	_reverse_mat.emission = Color(1.0, 1.0, 0.95)
	_reverse_mat.emission_energy_multiplier = 0.0
	# Промінь світла від фар (видно вночі, як у тумані).
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color = Color(1.0, 0.93, 0.75, 0.0)
	_beam_mat.disable_receive_shadows = true
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 2.6       # «верх» циліндра дивиться вперед — там промінь ширший
	beam_mesh.bottom_radius = 0.14
	beam_mesh.height = 13.0
	beam_mesh.radial_segments = 12
	beam_mesh.rings = 1
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false
	for sx in [-0.68, 0.68]:
		_box(Vector3(0.3, 0.2, 0.06), Vector3(sx, 1.0, -2.27), _head_mat)
		_box(Vector3(0.25, 0.14, 0.06), Vector3(sx, 1.05, 2.05), _brake_mat)
		_box(Vector3(0.12, 0.1, 0.06), Vector3(sx * 0.62, 0.86, 2.05), _reverse_mat) # фара заднього ходу
		var light := SpotLight3D.new()
		light.position = Vector3(sx, 1.0, -2.35)
		light.rotation_degrees.x = -7.0
		light.light_color = Color(1.0, 0.95, 0.82)
		light.light_energy = 6.0
		light.spot_range = 48.0
		light.spot_angle = 33.0
		light.spot_attenuation = 0.9
		light.spot_angle_attenuation = 0.85
		light.shadow_enabled = false
		light.visible = false
		_visual.add_child(light)
		_headlights.append(light)
		var beam := MeshInstance3D.new()
		beam.mesh = beam_mesh
		beam.material_override = _beam_mat
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = Vector3(sx, 0.55, -2.35 - 6.4)
		beam.rotation_degrees.x = -94.0   # вісь — уперед і трохи донизу
		beam.visible = false
		_visual.add_child(beam)
		_beams.append(beam)
	# Червоне світіння ззаду (габарити / стопи)
	_tail_light = OmniLight3D.new()
	_tail_light.position = Vector3(0, 1.0, 2.5)
	_tail_light.light_color = Color(1.0, 0.12, 0.06)
	_tail_light.light_energy = 0.0
	_tail_light.omni_range = 4.5
	_tail_light.shadow_enabled = false
	_tail_light.visible = false
	_visual.add_child(_tail_light)

# ---------- Рух ----------

func _physics_process(delta: float) -> void:
	if driven_locally():
		_drive(delta)
		_net_timer += delta
		if _net_timer >= NET_RATE:
			_net_timer = 0.0
			if multiplayer.get_peers().size() > 0:
				_state.rpc(global_position, yaw, speed, _steer, gear, lights_mode, rpm, drive_input.y)
	elif driver_peer() != 0:
		global_position = global_position.lerp(_target_pos, minf(1.0, delta * 12.0))
		yaw = lerp_angle(yaw, _target_yaw, minf(1.0, delta * 12.0))
		rotation.y = yaw
	else:
		speed = move_toward(speed, 0.0, DRAG * 4.0 * delta)
		drive_input = Vector2.ZERO
		rpm = move_toward(rpm, 0.0, delta)
	_animate(delta)

# ---------- Коробка передач і фари (викликає водій) ----------

# want: 0 — N, 1 — перша, 2 — перемкнути.
func set_gear(want: int) -> void:
	var new_gear := (1 - gear) if want == 2 else clampi(want, 0, 1)
	if new_gear == gear:
		return
	if new_gear == 1 and speed > -0.5:
		# «Кинули зчеплення» на високих обертах — ривок уперед.
		speed = minf(MAX_SPEED, speed + rpm * GEAR_KICK)
	gear = new_gear
	Sfx.play_at(get_parent(), "door", global_position + Vector3.UP, -12.0, 3.0, 20.0) # клац важеля

func cycle_lights() -> void:
	lights_mode = (lights_mode + 1) % 3

func _drive(delta: float) -> void:
	var throttle := -drive_input.y
	var steer_in := -drive_input.x
	if gear == 0:
		# Нейтраль: газ лише крутить двигун, гальмо гальмує, інакше котимося.
		rpm = move_toward(rpm, maxf(throttle, 0.0), delta * (2.2 if throttle > 0.05 else 1.1))
		if throttle < -0.05:
			speed = move_toward(speed, 0.0, BRAKE * delta)
		else:
			speed = move_toward(speed, 0.0, NEUTRAL_DRAG * delta)
	elif throttle > 0.05:
		if speed < -0.5:
			speed = move_toward(speed, 0.0, BRAKE * delta)
		else:
			speed = move_toward(speed, MAX_SPEED * throttle, ACCEL * delta)
	elif throttle < -0.05:
		if speed > 0.5:
			speed = move_toward(speed, 0.0, BRAKE * delta)
		else:
			speed = move_toward(speed, -REVERSE_SPEED, ACCEL * 0.7 * delta)
	else:
		speed = move_toward(speed, 0.0, DRAG * delta)
	if gear == 1:
		var want_rpm := clampf(absf(speed) / MAX_SPEED * 0.85 + maxf(throttle, 0.0) * 0.15, 0.0, 1.0)
		rpm = move_toward(rpm, want_rpm, delta * 2.5)

	_steer = move_toward(_steer, steer_in, delta * 4.0)
	var grip := clampf(absf(speed) / 6.0, 0.0, 1.0)
	yaw += _steer * STEER_RATE * grip * signf(speed) * delta
	rotation.y = yaw
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	velocity = fwd * speed
	move_and_slide()

	# Удар у стіну, дерево-будинок чи іншу машину — гасимо швидкість.
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if absf(n.y) < 0.6 and fwd.dot(n) * signf(speed) < -0.4:
			if absf(speed) > 6.0:
				Sfx.play_at(get_parent(), "impact_ground", global_position + Vector3.UP, 4.0, 8.0, 60.0, 0.5)
			speed *= 0.3
			break

	var island_pos := WorldGen.clamp_to_island(global_position.x, global_position.z, 14.0)
	global_position.x = island_pos.x
	global_position.z = island_pos.y
	if noise != null:
		global_position.y = WorldGen.surface_height(noise, global_position.x, global_position.z)
	_ram_zombies(delta)

# Збиваємо зомбі передом (і задом, якщо їдемо назад).
func _ram_zombies(delta: float) -> void:
	for zid in _ram_cooldown.keys():
		_ram_cooldown[zid] = float(_ram_cooldown[zid]) - delta
		if float(_ram_cooldown[zid]) <= 0.0:
			_ram_cooldown.erase(zid)
	if absf(speed) < RAM_SPEED:
		return
	var game = get_parent()
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if zombie.get("alive") != true:
			continue
		var local := to_local(zombie.global_position)
		if absf(local.x) > 1.4 or absf(local.z) > 2.8 or local.y < -1.5 or local.y > 2.5:
			continue
		var zid := int(zombie.zid)
		if _ram_cooldown.has(zid):
			continue
		_ram_cooldown[zid] = 0.7
		var damage := absf(speed) * RAM_DAMAGE
		speed *= 0.9 if zombie.kind != "tank" else 0.2
		Sfx.play_at(get_parent(), "impact_flesh", zombie.global_position + Vector3.UP, 2.0, 6.0, 50.0, 0.8)
		if game == null:
			continue
		if multiplayer.is_server():
			game.apply_hit(zid, damage, driver_peer(), false)
		else:
			game.request_hit.rpc_id(1, zid, damage, false)

@rpc("any_peer", "call_remote", "unreliable")
func _state(pos: Vector3, new_yaw: float, new_speed: float, steer: float, new_gear: int, new_lights: int, new_rpm: float, brake: float) -> void:
	if multiplayer.get_remote_sender_id() != driver_peer():
		return
	_target_pos = pos
	_target_yaw = new_yaw
	speed = new_speed
	_steer = steer
	gear = new_gear
	lights_mode = new_lights
	rpm = new_rpm
	_remote_brake = brake

# ---------- Анімація, фари, звук ----------

func _animate(delta: float) -> void:
	for w in _wheels:
		w.rotation.x -= speed / 0.42 * delta
	for p in _front_pivots:
		p.rotation.y = _steer * 0.5

	# Нахил кузова за рельєфом
	if noise != null:
		var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var right := Vector3(cos(yaw), 0.0, -sin(yaw))
		var p := global_position
		var hf := WorldGen.surface_height(noise, p.x + fwd.x * 1.6, p.z + fwd.z * 1.6)
		var hb := WorldGen.surface_height(noise, p.x - fwd.x * 1.6, p.z - fwd.z * 1.6)
		var hr := WorldGen.surface_height(noise, p.x + right.x * 0.9, p.z + right.z * 0.9)
		var hl := WorldGen.surface_height(noise, p.x - right.x * 0.9, p.z - right.z * 0.9)
		_visual.rotation.x = lerp_angle(_visual.rotation.x, atan2(hf - hb, 3.2), minf(1.0, delta * 8.0))
		_visual.rotation.z = lerp_angle(_visual.rotation.z, atan2(hr - hl, 1.8), minf(1.0, delta * 8.0))
		_visual.position.y = (hf + hb + hl + hr) * 0.25 - p.y

	var has_driver := driver_peer() != 0
	var darkness := 0.0
	var game = get_parent()
	if game != null and game.get("day_night") != null:
		darkness = game.day_night.darkness
	var lights_on := has_driver and (lights_mode == LIGHTS_ON or (lights_mode == LIGHTS_AUTO and darkness > 0.35))
	lights_lit = lights_on
	for l in _headlights:
		l.visible = lights_on
		l.light_energy = lerpf(2.5, 6.0, darkness)
	# Промінь видно лише в сутінках і вночі; вдень він «розчиняється».
	var beam_alpha := 0.085 * smoothstep(0.15, 0.7, darkness)
	_beam_mat.albedo_color.a = beam_alpha
	for b in _beams:
		b.visible = lights_on and beam_alpha > 0.004
	_head_mat.emission_energy_multiplier = 4.0 if lights_on else 0.0
	var brake_in := drive_input.y if driven_locally() else _remote_brake
	var braking := has_driver and (brake_in > 0.1 or absf(speed) < 0.3)
	_brake_mat.emission_energy_multiplier = 3.0 if braking else (0.8 if lights_on else 0.0)
	_reverse_mat.emission_energy_multiplier = 3.0 if has_driver and speed < -0.3 else 0.0
	_tail_light.visible = has_driver and (braking or lights_on)
	_tail_light.light_energy = 1.4 if braking else 0.5

	if has_driver:
		if not _engine.playing:
			_engine.play()
		_engine.pitch_scale = 0.6 + maxf(absf(speed) / MAX_SPEED, rpm) * 1.1
	elif _engine.playing:
		_engine.stop()

func honk() -> void:
	Sfx.play_at(get_parent(), "horn", global_position + Vector3.UP, 4.0, 15.0, 120.0)
	if multiplayer.get_peers().size() > 0:
		_honk_rpc.rpc()

@rpc("any_peer", "call_remote", "unreliable")
func _honk_rpc() -> void:
	Sfx.play_at(get_parent(), "horn", global_position + Vector3.UP, 4.0, 15.0, 120.0)
