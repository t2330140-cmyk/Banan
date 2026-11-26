extends Control

# Керування:
#  • Телефон: ліва половина — джойстик руху, права — огляд пальцем.
#    Кнопка ВОГОНЬ (можна тягнути пальцем по ній, щоб водночас цілитися),
#    кнопка R — перезарядка, кнопка ПРИЦІЛ (вкл/викл), кнопка ЛІХТ — ліхтарик,
#    кнопка ЗБРОЯ — наступна зброя, кнопка АВТО — сісти в машину / вийти (з'являється біля машини).
#    За кермом (окремий «автомобільний» режим):
#      ліворуч знизу — стрілки ◀ ▶ (кермо), над ними ФАРИ (АВТО/УВІМК/ВИМК) і СИГНАЛ;
#      праворуч знизу — педалі ГАЗ і ГАЛЬМО (тримай гальмо на місці — їдеш назад),
#      коробка передач 1 / N і кнопка ВИЙТИ. Посередині — спідометр і тахометр.
#      Палець можна ковзати між стрілками й між педалями.
#  • ПК: WASD / стрілки — рух, клік — захопити мишку, ЛКМ — вогонь,
#    ПКМ (тримати) — приціл, R — перезарядка, F — ліхтарик, 1–4 / Q / колесо — зброя,
#    E — сісти/вийти з машини, H — сигнал, G — передача 1/N, L — фари, Esc — відпустити курсор.

var move_vector := Vector2.ZERO
var look_delta := Vector2.ZERO
var fire_pressed := false
var aim_pressed := false
var reload_requested := false
var flashlight_requested := false
var weapon_requested := -1      # 0..3 — конкретна зброя
var weapon_next_requested := 0  # +1 / -1 — наступна / попередня
var use_requested := false
var jump_requested := false
var door_requested := false
var horn_requested := false
var medkit_requested := false
var medkits_left := 0         # заповнює гравець
var food_requested := false
var energy_requested := false
var food_left := 0
var energy_left := 0
var survival_text := ""
var _food_center := Vector2.ZERO
var _energy_center := Vector2.ZERO
var _medkit_center := Vector2.ZERO
var weapon_text := ""
var car_hint := ""              # «СІСТИ» / «ВИЙТИ» / порожньо
var door_hint := ""             # «ВІДКРИТИ» / «ЗАКРИТИ» / порожньо
var driving := false
var scope_overlay := false
var boss_frac := -1.0           # здоров'я боса (0..1), -1 — боса немає
var boss_name := ""

# ---- Машина (заповнює гравець, коли сидить за кермом) ----
var gear_request := -1          # 0 — N, 1 — перша, 2 — перемкнути
var lights_requested := false
var car_speed := 0.0            # м/с
var car_gear := 1
var car_rpm := 0.0              # 0..1
var car_lights_mode := 0        # 0 — АВТО, 1 — УВІМК, 2 — ВИМК
var car_lights_lit := false
var car_max_speed := 17.0

# Заповнює гра — для підказок на екрані.
var flashlight_on := false
var buff_lines: Array = []    # активні бонуси з аірдропів
var clock_text := ""          # «ДЕНЬ 12:40»
var _toast_text := ""
var _toast_color := Color.WHITE
var _toast_timer := 0.0

# Заповнює гравець — для прицілу.
var crosshair_spread := 0.0   # радіани
var camera_fov := 78.0
var _hit_timer := 0.0
var _hit_head := false

const JOY_RADIUS := 104.0
const KNOB_RADIUS := 48.0
const FIRE_RADIUS := 84.0
const SMALL_RADIUS := 50.0
const JUMP_RADIUS := 56.0
# Картинки для кнопок лежать у res://ui/icons/. Якщо картинки немає — кнопка покаже текст.
const ICON_DIR := "res://ui/icons/"
const ICON_KEYS := ["fire", "reload", "aim", "light", "weapon", "car", "exit", "lights", "horn", "jump", "door"]
const FLASH_TIME := 0.16
const DEAD_ZONE := 0.12
const MAX_LOOK := 240.0
const TOP_BAR := 110.0
const FIRE_LOOK_SCALE := 0.7

var _joy_index := -1
var _joy_origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _joy_vector := Vector2.ZERO
var _look_index := -1
var _look_last := Vector2.ZERO
var _fire_index := -1
var _fire_last := Vector2.ZERO
var _home := Vector2.ZERO
var _fire_center := Vector2.ZERO
var _reload_center := Vector2.ZERO
var _aim_center := Vector2.ZERO
var _light_center := Vector2.ZERO
var _weapon_center := Vector2.ZERO
var _car_center := Vector2.ZERO
var _jump_center := Vector2.ZERO
var _door_center := Vector2.ZERO
var _touch_device := false
# Кнопки водія
const PEDAL_GROW := 14.0
var _left_rect := Rect2()
var _right_rect := Rect2()
var _gas_rect := Rect2()
var _brake_rect := Rect2()
var _gear_rect := Rect2()
var _exit_center := Vector2.ZERO
var radar: Control = null       # мінікарта: дотики по ній не керують гравцем

var _lights_btn := Vector2.ZERO
var _horn_btn := Vector2.ZERO
var _gauge_center := Vector2.ZERO
var _left_idx := -1
var _right_idx := -1
var _gas_idx := -1
var _brake_idx := -1
var _horn_idx := -1
var _was_driving := false
var _sb := StyleBoxFlat.new()
var _icons := {}
var _flash := {}   # кнопка -> скільки ще секунд вона «підсвічена» після натискання
var _touch_aim := false
var _mouse_fire := false
var _mouse_aim := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_device = DisplayServer.is_touchscreen_available()
	_load_icons()
	resized.connect(_layout)
	_layout()

func _load_icons() -> void:
	for key in ICON_KEYS:
		var path: String = ICON_DIR + str(key) + ".png"
		if not ResourceLoader.exists(path):
			continue
		var tex: Texture2D = load(path)
		if tex != null:
			_icons[key] = tex

func _press(key: String) -> void:
	_flash[key] = FLASH_TIME

func _exit_tree() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _layout() -> void:
	_home = Vector2(JOY_RADIUS + 50.0, size.y - JOY_RADIUS - 44.0)
	_fire_center = Vector2(size.x - FIRE_RADIUS - 40.0, size.y - FIRE_RADIUS - 40.0)
	_reload_center = _fire_center + Vector2(-FIRE_RADIUS - SMALL_RADIUS - 20.0, 24.0)
	_aim_center = _fire_center + Vector2(-6.0, -FIRE_RADIUS - SMALL_RADIUS - 20.0)
	_light_center = _fire_center + Vector2(-120.0, -120.0)
	_weapon_center = _aim_center + Vector2(0.0, -SMALL_RADIUS * 2.0 - 16.0)
	_car_center = _light_center + Vector2(0.0, -SMALL_RADIUS * 2.0 - 16.0)
	_jump_center = _reload_center + Vector2(-SMALL_RADIUS - JUMP_RADIUS - 22.0, -6.0)
	_door_center = _car_center + Vector2(-SMALL_RADIUS * 2.0 - 18.0, 0.0)
	_medkit_center = _jump_center + Vector2(0.0, -JUMP_RADIUS - SMALL_RADIUS - 24.0)
	_food_center = _medkit_center + Vector2(-SMALL_RADIUS * 2.0 - 16.0, 0.0)
	_energy_center = _food_center + Vector2(0.0, -SMALL_RADIUS * 2.0 - 16.0)

	# Режим водія
	const M := 40.0
	const ARROW := 140.0
	_left_rect = Rect2(M, size.y - M - ARROW, ARROW, ARROW)
	_right_rect = Rect2(M + ARROW + 22.0, size.y - M - ARROW, ARROW, ARROW)
	_lights_btn = Vector2(M + SMALL_RADIUS + 4.0, _left_rect.position.y - 30.0 - SMALL_RADIUS)
	_horn_btn = _lights_btn + Vector2(SMALL_RADIUS * 2.0 + 28.0, 0.0)
	_gas_rect = Rect2(size.x - M - 120.0, size.y - M - 200.0, 120.0, 200.0)
	_brake_rect = Rect2(_gas_rect.position.x - 20.0 - 150.0, size.y - M - 140.0, 150.0, 140.0)
	_gear_rect = Rect2(_brake_rect.position.x - 20.0 - 84.0, size.y - M - 200.0, 84.0, 200.0)
	_exit_center = Vector2(_gas_rect.get_center().x, _gas_rect.position.y - 22.0 - SMALL_RADIUS)
	var left_edge := _right_rect.end.x + 90.0
	var right_edge := _gear_rect.position.x - 90.0
	_gauge_center = Vector2(clampf(size.x * 0.5, left_edge, maxf(left_edge, right_edge)), size.y - 92.0)
	queue_redraw()

func _process(delta: float) -> void:
	if driving != _was_driving:
		_was_driving = driving
		_reset_touches()
	if driving and (_left_idx != -1 or _right_idx != -1 or _gas_idx != -1 or _brake_idx != -1):
		var steer := 0.0
		if _left_idx != -1:
			steer -= 1.0
		if _right_idx != -1:
			steer += 1.0
		var pedal := 0.0
		if _brake_idx != -1:
			pedal = 1.0
		elif _gas_idx != -1:
			pedal = -1.0
		move_vector = Vector2(steer, pedal)
	elif _joy_index != -1:
		move_vector = _joy_vector
	else:
		move_vector = _keyboard_vector()
	fire_pressed = _fire_index != -1 or _mouse_fire
	aim_pressed = _touch_aim or _mouse_aim
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_mouse_fire = false
		_mouse_aim = false
	if _hit_timer > 0.0:
		_hit_timer -= delta
	if _toast_timer > 0.0:
		_toast_timer -= delta
	for key in _flash.keys():
		_flash[key] = float(_flash[key]) - delta
		if float(_flash[key]) <= 0.0:
			_flash.erase(key)
	queue_redraw()

# Велике повідомлення посеред екрана (аірдроп, ніч, бонус). Другий рядок — дрібніше.
func toast(text: String, color := Style.ACCENT, duration := 3.0) -> void:
	_toast_text = text
	_toast_color = color
	_toast_timer = duration

# Сіли / вийшли з машини — відпускаємо всі пальці, щоб нічого не «залипло».
func _reset_touches() -> void:
	_joy_index = -1
	_joy_vector = Vector2.ZERO
	_fire_index = -1
	_touch_aim = false
	_left_idx = -1
	_right_idx = -1
	_gas_idx = -1
	_brake_idx = -1
	_horn_idx = -1
	move_vector = Vector2.ZERO

func show_hit(headshot: bool) -> void:
	_hit_timer = 0.18
	_hit_head = headshot

func _keyboard_vector() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	return v.limit_length(1.0)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if _skip_touch(event):
			return
		if event.pressed:
			_touch_start(event.index, event.position)
		else:
			_touch_end(event.index)
	elif event is InputEventScreenDrag:
		if _skip_touch(event):
			return
		_touch_move(event.index, event.position)
	elif event is InputEventMouseButton:
		_mouse_button(event)
	elif event is InputEventMouseMotion:
		if event.device != InputEvent.DEVICE_ID_EMULATION and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			look_delta += event.relative
	elif event is InputEventKey:
		if not event.pressed or event.echo:
			return
		if event.physical_keycode == KEY_ESCAPE and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.physical_keycode == KEY_R:
			reload_requested = true
		elif event.physical_keycode == KEY_F:
			flashlight_requested = true
		elif event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_4:
			weapon_requested = int(event.physical_keycode - KEY_1)
		elif event.physical_keycode == KEY_Q:
			weapon_next_requested = 1
		elif event.physical_keycode == KEY_SPACE:
			jump_requested = true
		elif event.physical_keycode == KEY_E:
			use_requested = true
		elif event.physical_keycode == KEY_H:
			horn_requested = true
		elif event.physical_keycode == KEY_G:
			gear_request = 2
		elif event.physical_keycode == KEY_L:
			lights_requested = true
		elif event.physical_keycode == KEY_X:
			medkit_requested = true
		elif event.physical_keycode == KEY_C:
			food_requested = true
		elif event.physical_keycode == KEY_V:
			energy_requested = true

# На ПК мишка може імітувати дотик — такі «дотики» ігноруємо, щоб не було подвійного керування.
func _skip_touch(event: InputEvent) -> bool:
	return not _touch_device and event.device == InputEvent.DEVICE_ID_EMULATION

var blocker = null  # вікно сумки / ящика: дотики по ньому не керують гравцем

func _on_blocker(pos: Vector2) -> bool:
	return blocker != null and is_instance_valid(blocker) and blocker.blocks_point(pos)

func _on_radar(pos: Vector2) -> bool:
	return radar != null and is_instance_valid(radar) and radar.get_global_rect().has_point(pos)

func _mouse_button(event: InputEventMouseButton) -> void:
	if _touch_device or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.position.y > TOP_BAR and not _on_radar(event.position) and not _on_blocker(event.position):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_fire = event.pressed
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		_mouse_aim = event.pressed
	elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		weapon_next_requested = -1
	elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		weapon_next_requested = 1

func _touch_start(index: int, pos: Vector2) -> void:
	if pos.y < TOP_BAR:
		return # верхня панель (кнопка «Вийти»)
	if _on_radar(pos) or _on_blocker(pos):
		return
	if driving:
		_drive_touch_start(index, pos)
		return
	if _fire_index == -1 and pos.distance_to(_fire_center) <= FIRE_RADIUS * 1.08:
		_fire_index = index
		_fire_last = pos
		return
	if pos.distance_to(_reload_center) <= SMALL_RADIUS * 1.15:
		reload_requested = true
		_press("reload")
		return
	if pos.distance_to(_aim_center) <= SMALL_RADIUS * 1.15:
		_touch_aim = not _touch_aim
		_press("aim")
		return
	if pos.distance_to(_light_center) <= SMALL_RADIUS * 1.15:
		flashlight_requested = true
		_press("light")
		return
	if medkits_left > 0 and pos.distance_to(_medkit_center) <= SMALL_RADIUS * 1.15:
		medkit_requested = true
		_press("medkit")
		return
	if food_left > 0 and pos.distance_to(_food_center) <= SMALL_RADIUS * 1.15:
		food_requested = true
		_press("food")
		return
	if energy_left > 0 and pos.distance_to(_energy_center) <= SMALL_RADIUS * 1.15:
		energy_requested = true
		_press("energy")
		return
	if pos.distance_to(_weapon_center) <= SMALL_RADIUS * 1.15:
		weapon_next_requested = 1
		_press("weapon")
		return
	if pos.distance_to(_jump_center) <= JUMP_RADIUS * 1.15:
		jump_requested = true
		_press("jump")
		return
	if car_hint != "" and pos.distance_to(_car_center) <= SMALL_RADIUS * 1.15:
		use_requested = true
		return
	var door_pos := _car_center if car_hint == "" else _door_center
	if door_hint != "" and pos.distance_to(door_pos) <= SMALL_RADIUS * 1.15:
		door_requested = true
		_press("door")
		return
	if _joy_index == -1 and pos.x < size.x * 0.5:
		_joy_index = index
		_joy_origin = pos
		_knob = pos
		_joy_vector = Vector2.ZERO
		return
	if _look_index == -1:
		_look_index = index
		_look_last = pos

# За кермом: стрілки, педалі, коробка, фари, сигнал, вийти. Решта екрана — огляд.
func _drive_touch_start(index: int, pos: Vector2) -> void:
	if pos.distance_to(_exit_center) <= SMALL_RADIUS * 1.15:
		use_requested = true
		return
	if _gear_rect.grow(10.0).has_point(pos):
		gear_request = 1 if pos.y < _gear_rect.get_center().y else 0
		return
	if pos.distance_to(_lights_btn) <= SMALL_RADIUS * 1.15:
		lights_requested = true
		_press("lights")
		return
	if pos.distance_to(_horn_btn) <= SMALL_RADIUS * 1.15:
		horn_requested = true
		_horn_idx = index
		return
	if _left_rect.grow(PEDAL_GROW).has_point(pos):
		_left_idx = index
		return
	if _right_rect.grow(PEDAL_GROW).has_point(pos):
		_right_idx = index
		return
	if _gas_rect.grow(PEDAL_GROW).has_point(pos):
		_gas_idx = index
		return
	if _brake_rect.grow(PEDAL_GROW).has_point(pos):
		_brake_idx = index
		return
	if _look_index == -1:
		_look_index = index
		_look_last = pos

func _touch_move(index: int, pos: Vector2) -> void:
	if driving and (index == _left_idx or index == _right_idx):
		# Ковзаємо пальцем між стрілками — кермо перемикається.
		var mid := (_left_rect.end.x + _right_rect.position.x) * 0.5
		if pos.x > mid and index == _left_idx:
			_left_idx = -1
			_right_idx = index
		elif pos.x < mid and index == _right_idx:
			_right_idx = -1
			_left_idx = index
		return
	if driving and (index == _gas_idx or index == _brake_idx):
		if index == _gas_idx and _brake_rect.grow(PEDAL_GROW).has_point(pos):
			_gas_idx = -1
			_brake_idx = index
		elif index == _brake_idx and _gas_rect.grow(PEDAL_GROW).has_point(pos):
			_brake_idx = -1
			_gas_idx = index
		return
	if index == _joy_index:
		var offset := pos - _joy_origin
		if offset.length() > JOY_RADIUS:
			offset = offset.normalized() * JOY_RADIUS
		_knob = _joy_origin + offset
		_joy_vector = offset / JOY_RADIUS
		if _joy_vector.length() < DEAD_ZONE:
			_joy_vector = Vector2.ZERO
	elif index == _look_index:
		_add_look(pos - _look_last)
		_look_last = pos
	elif index == _fire_index:
		_add_look((pos - _fire_last) * FIRE_LOOK_SCALE)
		_fire_last = pos

func _add_look(d: Vector2) -> void:
	look_delta += d
	if look_delta.length() > MAX_LOOK:
		look_delta = look_delta.normalized() * MAX_LOOK

func _touch_end(index: int) -> void:
	if index == _joy_index:
		_joy_index = -1
		_joy_vector = Vector2.ZERO
		move_vector = Vector2.ZERO
	elif index == _look_index:
		_look_index = -1
	elif index == _fire_index:
		_fire_index = -1
	if index == _left_idx:
		_left_idx = -1
	if index == _right_idx:
		_right_idx = -1
	if index == _gas_idx:
		_gas_idx = -1
	if index == _brake_idx:
		_brake_idx = -1
	if index == _horn_idx:
		_horn_idx = -1

func _draw() -> void:
	if scope_overlay:
		_draw_scope()
	else:
		_draw_crosshair()
	_draw_info()

	if driving:
		_draw_gauge()
		if _touch_device:
			_draw_drive_buttons()
		else:
			_shadow_text(Vector2(0.0, size.y - 18.0),
				"W — газ · S — гальмо / назад · A/D — кермо · G — передача 1/N · L — фари · H — сигнал · E — вийти",
				HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(1, 1, 1, 0.85))
		return

	if _joy_index != -1:
		draw_circle(_joy_origin, JOY_RADIUS, Color(0.05, 0.08, 0.07, 0.35))
		draw_arc(_joy_origin, JOY_RADIUS, 0.0, TAU, 40, Style.PRIMARY, 3.0, true)
		draw_circle(_knob, KNOB_RADIUS, Color(Style.PRIMARY, 0.8))
	elif _touch_device:
		draw_circle(_home, JOY_RADIUS, Color(0.05, 0.08, 0.07, 0.22))
		draw_arc(_home, JOY_RADIUS, 0.0, TAU, 40, Color(Style.PRIMARY, 0.55), 2.0, true)
		draw_circle(_home, KNOB_RADIUS, Color(Style.PRIMARY, 0.35))

	if _touch_device:
		var dark := Color(0.06, 0.08, 0.07, 0.55)
		_icon_button(_fire_center, FIRE_RADIUS, "fire", "ВОГОНЬ", Color(Style.DANGER, 0.5), Style.DANGER, _fire_index != -1)
		_icon_button(_reload_center, SMALL_RADIUS, "reload", "R", dark, Style.ACCENT, _flash.has("reload"))
		_icon_button(_aim_center, SMALL_RADIUS, "aim", "ПРИЦІЛ", Color(Style.PRIMARY, 0.5) if _touch_aim else dark, Style.PRIMARY, _touch_aim or _flash.has("aim"))
		_icon_button(_light_center, SMALL_RADIUS, "light", "ЛІХТ", Color(Style.ACCENT, 0.5) if flashlight_on else dark, Style.ACCENT, flashlight_on or _flash.has("light"))
		_icon_button(_weapon_center, SMALL_RADIUS, "weapon", "ЗБРОЯ", dark, Style.PRIMARY, _flash.has("weapon"))
		if medkits_left > 0:
			_icon_button(_medkit_center, SMALL_RADIUS, "medkit", "АПТ %d" % medkits_left, Color(Style.DANGER, 0.4), Style.DANGER, _flash.has("medkit"))
		if food_left > 0:
			_icon_button(_food_center, SMALL_RADIUS, "food", "ЇЖА %d" % food_left, Color(Style.PRIMARY, 0.4), Style.PRIMARY, _flash.has("food"))
		if energy_left > 0:
			_icon_button(_energy_center, SMALL_RADIUS, "energy", "ЕНЕРГ %d" % energy_left, Color(Style.ACCENT, 0.4), Style.ACCENT, _flash.has("energy"))
		var jump_active := _flash.has("jump")
		_icon_button(_jump_center, JUMP_RADIUS, "jump", "СТРИБОК", Color(Style.PRIMARY, 0.45) if jump_active else dark, Style.PRIMARY, jump_active)
		if car_hint != "":
			if car_hint == "СІСТИ":
				_icon_button(_car_center, SMALL_RADIUS, "car", "АВТО", Color(Style.PRIMARY, 0.45), Style.PRIMARY, true)
			elif car_hint.begins_with("ПІДН"):
				_icon_button(_car_center, SMALL_RADIUS, "door", car_hint, Color(Style.ACCENT, 0.5), Style.ACCENT, true)
			else:
				_icon_button(_car_center, SMALL_RADIUS, "exit", "ВИЙТИ", Color(Style.DANGER, 0.45), Style.DANGER, true)
		if door_hint != "":
			var door_pos := _car_center if car_hint == "" else _door_center
			var door_active := _flash.has("door")
			_icon_button(door_pos, SMALL_RADIUS, "door", door_hint, Color(Style.ACCENT, 0.5) if door_active else Color(Style.ACCENT, 0.34), Style.ACCENT, true)
			_shadow_text(door_pos + Vector2(-SMALL_RADIUS - 12.0, SMALL_RADIUS + 18.0), door_hint, HORIZONTAL_ALIGNMENT_CENTER, SMALL_RADIUS * 2.0 + 24.0, 14, Color(1, 1, 1, 0.92))
	elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		draw_string(
			ThemeDB.fallback_font,
			Vector2(0.0, size.y - 36.0),
			"Клікни, щоб грати · WASD — рух · Пробіл — стрибок · ЛКМ — вогонь · ПКМ — приціл · R — перезарядка · F — ліхтарик · 1–4/Q — зброя · E — двері / машина · X — аптечка · C — їжа/вода · V — енергетик · Esc — курсор",
			HORIZONTAL_ALIGNMENT_CENTER,
			size.x,
			17,
			Color(0.05, 0.07, 0.06, 0.9)
		)

# Кругла кнопка з картинкою. active — натиснута або увімкнена: яскравий обідок і легке «просідання».
func _icon_button(center: Vector2, radius: float, icon: String, fallback_text: String, fill: Color, glow: Color, active: bool) -> void:
	var r := radius * (0.94 if active else 1.0)
	draw_circle(center + Vector2(0, 4), r + 2.0, Color(0, 0, 0, 0.35))
	if active:
		draw_circle(center, r + 7.0, Color(glow, 0.22))
	draw_circle(center, r, Color(fill, minf(fill.a + 0.25, 0.9)) if active else fill)
	draw_circle(center, r * 0.8, Color(1, 1, 1, 0.07))
	draw_arc(center, r, 0.0, TAU, 56, Color(glow, 0.95) if active else Color(1, 1, 1, 0.75), 4.0 if active else 3.0, true)
	draw_arc(center, r - 7.0, 0.0, TAU, 56, Color(1, 1, 1, 0.16), 1.5, true)
	if _icons.has(icon):
		var tex: Texture2D = _icons[icon]
		var s := r * 1.6
		draw_texture_rect(tex, Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, 1.0 if active else 0.92))
	else:
		var font_size := int(clampf(radius * 0.3, 12.0, 22.0))
		_shadow_text(center + Vector2(-radius, font_size * 0.35), fallback_text, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, font_size, Color(1, 1, 1, 0.97))

func _round_button(center: Vector2, radius: float, text: String, fill: Color, font_size: int) -> void:
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 40, Color(1, 1, 1, 0.7), 2.5, true)
	draw_string(
		ThemeDB.fallback_font,
		center + Vector2(-radius, font_size * 0.35),
		text,
		HORIZONTAL_ALIGNMENT_CENTER,
		radius * 2.0,
		font_size,
		Color(1, 1, 1, 0.95)
	)

# Перехрестя розходиться разом із реальним розкидом зброї.
func _draw_crosshair() -> void:
	var center := size * 0.5
	var px_per_rad := (size.y * 0.5) / tan(deg_to_rad(camera_fov) * 0.5)
	var gap := clampf(crosshair_spread * px_per_rad, 3.0, 80.0)
	var line_len := 9.0
	var col := Color(1, 1, 1, 0.9)
	var shadow := Color(0, 0, 0, 0.55)
	if aim_pressed:
		draw_circle(center, 2.5, shadow)
		draw_circle(center, 1.6, col)
	else:
		for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			var a: Vector2 = center + d * gap
			var b: Vector2 = center + d * (gap + line_len)
			draw_line(a, b, shadow, 4.0, true)
			draw_line(a, b, col, 2.0, true)
	if _hit_timer > 0.0:
		var hc := Color(1.0, 0.25, 0.2, 0.95) if _hit_head else Color(1, 1, 1, 0.95)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var dn: Vector2 = d.normalized()
			draw_line(center + dn * 8.0, center + dn * 16.0, hc, 2.5, true)

# Текст з тінню, щоб читався і вдень, і вночі.
func _shadow_text(pos: Vector2, text: String, align: HorizontalAlignment, width: float, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	draw_string(font, pos + Vector2(2, 2), text, align, width, font_size, Color(0, 0, 0, 0.75 * color.a))
	draw_string(font, pos, text, align, width, font_size, color)

# Оптичний приціл снайперки: чорне коло навколо і тонке перехрестя.
func _draw_scope() -> void:
	var center := size * 0.5
	var r := minf(size.x, size.y) * 0.42
	var cover := size.length()
	draw_arc(center, r + cover * 0.5, 0.0, TAU, 96, Color(0, 0, 0, 1), cover, true)
	draw_arc(center, r, 0.0, TAU, 96, Color(0, 0, 0, 1), 6.0, true)
	var line := Color(0, 0, 0, 0.9)
	draw_line(center - Vector2(r, 0), center + Vector2(r, 0), line, 1.5, true)
	draw_line(center - Vector2(0, r), center + Vector2(0, r), line, 1.5, true)
	for i in range(1, 5):
		var d := r * 0.12 * i
		draw_line(center + Vector2(-6, d), center + Vector2(6, d), line, 1.5, true)
	draw_circle(center, 2.0, Color(1.0, 0.2, 0.15, 0.95))
	if _hit_timer > 0.0:
		draw_arc(center, 14.0, 0.0, TAU, 24, Color(1.0, 0.25, 0.2, 0.9) if _hit_head else Color(1, 1, 1, 0.9), 2.0, true)

func _draw_info() -> void:
	if weapon_text != "" and not driving:
		_shadow_text(Vector2(0.0, size.y - 70.0), weapon_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color(1, 1, 1, 0.85))
	if not _touch_device and not scope_overlay:
		if door_hint != "":
			_shadow_text(Vector2(0.0, size.y * 0.5 + 56.0), door_hint + " ДВЕРІ — E", HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Style.ACCENT)
		elif car_hint != "":
			_shadow_text(Vector2(0.0, size.y * 0.5 + 56.0), car_hint + " — E", HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Style.PRIMARY)
	if boss_frac >= 0.0:
		var w := minf(420.0, size.x * 0.6)
		var top := Vector2((size.x - w) * 0.5, TOP_BAR + 40.0)
		_shadow_text(Vector2(0.0, top.y - 8.0), boss_name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Style.DANGER)
		draw_rect(Rect2(top, Vector2(w, 14.0)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(top + Vector2(2, 2), Vector2((w - 4.0) * boss_frac, 10.0)), Style.DANGER)
	if clock_text != "":
		_shadow_text(Vector2(size.x - 236.0, 274.0), clock_text, HORIZONTAL_ALIGNMENT_RIGHT, 220.0, 18, Color(1, 1, 1, 0.9))
	if survival_text != "":
		_shadow_text(Vector2(16.0, size.y * 0.5 - 40.0), survival_text, HORIZONTAL_ALIGNMENT_LEFT, 420.0, 17, Color(1, 1, 1, 0.9))
	for i in buff_lines.size():
		_shadow_text(Vector2(16.0, TOP_BAR + 24.0 + i * 24.0), str(buff_lines[i]), HORIZONTAL_ALIGNMENT_LEFT, 420.0, 18, Style.ACCENT)
	if _toast_timer > 0.0 and _toast_text != "":
		var alpha := clampf(_toast_timer / 0.5, 0.0, 1.0)
		var lines := _toast_text.split("\n")
		var y := size.y * 0.3
		for i in lines.size():
			var big := i == 0
			var col := Color(_toast_color, alpha) if big else Color(1, 1, 1, 0.9 * alpha)
			_shadow_text(Vector2(0.0, y), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, 30 if big else 18, col)
			y += 38.0 if big else 26.0

# ---------- Режим водія: малювання ----------

func _panel(rect: Rect2, fill: Color, border: Color, radius := 18, border_w := 3) -> void:
	_sb.bg_color = fill
	_sb.border_color = border
	_sb.set_border_width_all(border_w)
	_sb.set_corner_radius_all(radius)
	_sb.shadow_color = Color(0, 0, 0, 0.35)
	_sb.shadow_size = 6
	_sb.shadow_offset = Vector2(0, 3)
	draw_style_box(_sb, rect)

func _pressed_rect(rect: Rect2, pressed: bool) -> Rect2:
	# Натиснута кнопка трохи «просідає».
	return rect.grow(-4.0) if pressed else rect

func _arrow(rect: Rect2, dir: float, pressed: bool) -> void:
	var r := _pressed_rect(rect, pressed)
	var fill := Color(Style.PRIMARY, 0.7) if pressed else Color(0.06, 0.08, 0.07, 0.55)
	_panel(r, fill, Color(1, 1, 1, 0.85 if pressed else 0.6), 22)
	var c := r.get_center()
	var s := r.size.x * 0.26
	var tri := PackedVector2Array([
		c + Vector2(dir * s, 0.0),
		c + Vector2(-dir * s * 0.75, -s),
		c + Vector2(-dir * s * 0.75, s),
	])
	draw_colored_polygon(PackedVector2Array([tri[0] + Vector2(2, 3), tri[1] + Vector2(2, 3), tri[2] + Vector2(2, 3)]), Color(0, 0, 0, 0.4))
	draw_colored_polygon(tri, Color(1, 1, 1, 0.95))

func _pedal(rect: Rect2, title: String, sub: String, base: Color, pressed: bool) -> void:
	var r := _pressed_rect(rect, pressed)
	_panel(r, Color(base, 0.82 if pressed else 0.5), Color(1, 1, 1, 0.85 if pressed else 0.6), 16)
	# Рифлення педалі
	var lines := int(r.size.y / 22.0)
	for i in lines:
		var y := r.position.y + 16.0 + i * 20.0
		if y > r.end.y - (34.0 if sub == "" else 56.0):
			break
		draw_line(Vector2(r.position.x + 16.0, y), Vector2(r.end.x - 16.0, y), Color(0, 0, 0, 0.28), 4.0, true)
	_shadow_text(Vector2(r.position.x, r.end.y - 30.0 + (0.0 if sub == "" else -10.0)), title, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 21, Color(1, 1, 1, 0.97))
	if sub != "":
		_shadow_text(Vector2(r.position.x, r.end.y - 14.0), sub, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, Color(1, 1, 1, 0.8))

func _draw_gearbox() -> void:
	var r := _gear_rect
	_panel(r, Color(0.05, 0.06, 0.06, 0.6), Color(1, 1, 1, 0.6), 18)
	var top := Vector2(r.get_center().x, r.position.y + 54.0)
	var bottom := Vector2(r.get_center().x, r.end.y - 54.0)
	draw_line(top, bottom, Color(0, 0, 0, 0.6), 10.0, true) # проріз куліси
	var font := ThemeDB.fallback_font
	var col_1: Color = Style.PRIMARY if car_gear == 1 else Color(1, 1, 1, 0.55)
	var col_n: Color = Style.ACCENT if car_gear == 0 else Color(1, 1, 1, 0.55)
	draw_string(font, Vector2(r.position.x, r.position.y + 24.0), "1", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, col_1)
	draw_string(font, Vector2(r.position.x, r.end.y - 10.0), "N", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, col_n)
	var knob := top if car_gear == 1 else bottom
	draw_circle(knob + Vector2(1, 3), 17.0, Color(0, 0, 0, 0.45))
	draw_circle(knob, 17.0, Color(0.12, 0.12, 0.13, 0.95))
	draw_arc(knob, 17.0, 0.0, TAU, 28, Color(1, 1, 1, 0.8), 2.5, true)
	draw_string(font, knob + Vector2(-17.0, 6.0), "1" if car_gear == 1 else "N", HORIZONTAL_ALIGNMENT_CENTER, 34.0, 17, col_1 if car_gear == 1 else col_n)

func _draw_drive_buttons() -> void:
	_arrow(_left_rect, -1.0, _left_idx != -1)
	_arrow(_right_rect, 1.0, _right_idx != -1)
	var mode_text: String = ["АВТО", "УВІМК", "ВИМК"][clampi(car_lights_mode, 0, 2)]
	var dark := Color(0.06, 0.08, 0.07, 0.55)
	_icon_button(_lights_btn, SMALL_RADIUS, "lights", "ФАРИ", Color(Style.ACCENT, 0.5) if car_lights_lit else dark, Style.ACCENT, car_lights_lit or _flash.has("lights"))
	_shadow_text(_lights_btn + Vector2(-SMALL_RADIUS - 10.0, SMALL_RADIUS + 20.0), mode_text, HORIZONTAL_ALIGNMENT_CENTER, SMALL_RADIUS * 2.0 + 20.0, 14, Color(1, 1, 1, 0.85))
	_icon_button(_horn_btn, SMALL_RADIUS, "horn", "СИГНАЛ", dark, Style.ACCENT, _horn_idx != -1)

	_pedal(_gas_rect, "ГАЗ", "", Style.PRIMARY, _gas_idx != -1)
	_pedal(_brake_rect, "ГАЛЬМО", "тримай — назад", Style.DANGER, _brake_idx != -1)
	_draw_gearbox()
	_icon_button(_exit_center, SMALL_RADIUS, "exit", "ВИЙТИ", Color(Style.DANGER, 0.45), Style.DANGER, false)

# Спідометр зі стрілкою + тахометр (оберти) + передача.
func _draw_gauge() -> void:
	var c := _gauge_center if _touch_device else Vector2(size.x * 0.5, size.y - 96.0)
	const R := 64.0
	const A0 := PI * 0.8
	const A1 := PI * 2.2
	draw_circle(c, R + 12.0, Color(0.03, 0.04, 0.04, 0.55))
	draw_arc(c, R + 12.0, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 2.0, true)
	# Шкала обертів (зовнішня тонка дуга, червона зона в кінці)
	draw_arc(c, R + 4.0, A0, A1, 40, Color(1, 1, 1, 0.12), 5.0, true)
	var rpm_end := lerpf(A0, A1, clampf(car_rpm, 0.0, 1.0))
	var rpm_col: Color = Style.DANGER if car_rpm > 0.85 else Style.ACCENT
	if car_rpm > 0.01:
		draw_arc(c, R + 4.0, A0, rpm_end, 32, Color(rpm_col, 0.9), 5.0, true)
	# Поділки швидкості
	var kmh := absf(car_speed) * 3.6
	var max_kmh := car_max_speed * 3.6
	for i in 7:
		var a := lerpf(A0, A1, float(i) / 6.0)
		var d := Vector2(cos(a), sin(a))
		draw_line(c + d * (R - 12.0), c + d * (R - 3.0), Color(1, 1, 1, 0.7), 2.0, true)
	var frac := clampf(kmh / max_kmh, 0.0, 1.0)
	var na := lerpf(A0, A1, frac)
	var nd := Vector2(cos(na), sin(na))
	draw_line(c, c + nd * (R - 8.0), Color(0, 0, 0, 0.5), 6.0, true)
	draw_line(c, c + nd * (R - 8.0), Style.DANGER, 3.0, true)
	draw_circle(c, 6.0, Color(0.9, 0.9, 0.9, 0.95))
	var font := ThemeDB.fallback_font
	draw_string(font, c + Vector2(-R, 34.0), str(int(round(kmh))), HORIZONTAL_ALIGNMENT_CENTER, R * 2.0, 24, Color(1, 1, 1, 0.97))
	draw_string(font, c + Vector2(-R, 50.0), "км/год" if car_speed >= -0.3 else "км/год · НАЗАД", HORIZONTAL_ALIGNMENT_CENTER, R * 2.0, 11, Color(1, 1, 1, 0.75))
	# Передача
	var gear_col: Color = Style.ACCENT if car_gear == 0 else Style.PRIMARY
	draw_string(font, c + Vector2(-R, -16.0), "N" if car_gear == 0 else ("R" if car_speed < -0.3 else "1"), HORIZONTAL_ALIGNMENT_CENTER, R * 2.0, 22, gear_col)
	if car_lights_lit:
		draw_string(font, c + Vector2(-R, -36.0), "ФАРИ", HORIZONTAL_ALIGNMENT_CENTER, R * 2.0, 10, Style.ACCENT)
