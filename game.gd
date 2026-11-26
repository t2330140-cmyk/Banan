extends Node3D

# Усі @export-змінні нижче видно в Інспекторі, коли відкрита сцена res://game.tscn.
# Карту (берег, дороги, машини, бочки, точки появи) редагуй у вузлі Map цієї сцени.

const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const ZOMBIE_SCRIPT := preload("res://scripts/zombie.gd")
const HUD_SCRIPT := preload("res://scripts/hud.gd")
const RADAR_SCRIPT := preload("res://scripts/radar.gd")
const TOUCH_SCRIPT := preload("res://scripts/touch_controls.gd")
const DAY_NIGHT_SCRIPT := preload("res://scripts/day_night.gd")
const BARREL_SCRIPT := preload("res://scripts/barrel.gd")
const AIRDROP_SCRIPT := preload("res://scripts/airdrop.gd")
const VEHICLE_SCRIPT := preload("res://scripts/vehicle.gd")
const WEATHER_SCRIPT := preload("res://scripts/weather.gd")
const FX := preload("res://scripts/fx.gd")
const LOADING_SCRIPT := preload("res://scripts/loading.gd")
const CRATE_SCRIPT := preload("res://scripts/loot_crate.gd")
const LOOT_TABLE := preload("res://scripts/loot.gd")
const BAG_UI_SCRIPT := preload("res://scripts/bag_ui.gd")

# ---- База: безпечна зона без зомбі + зона виходу (евакуація) ----
const BAG_MAX := 10
const BASE_RADIUS := 24.0
const EXIT_RADIUS := 3.0
const EXIT_TIME := 4.0
var bag := []                      # сумка в рейді, в інвентар іде лише після евакуації
var base_center := Vector3.ZERO
var exit_pos := Vector3.ZERO
var bag_ui = null
var _exit_timer := 0.0
var _evacuating := false
var _next_local_crate := -1

# ---- Небезпечні зони: жовта (сильні), червона (дуже сильні), чорна (смерть + великий будинок) ----
const ZONE_DEFS := [
	{ "name": "yellow", "title": "ЖОВТА ЗОНА", "radius": 75.0, "angle": 0.6, "dist": 0.5, "zombies": 26, "crates": 9 },
	{ "name": "red", "title": "ЧЕРВОНА ЗОНА", "radius": 62.0, "angle": 2.7, "dist": 0.55, "zombies": 26, "crates": 7 },
	{ "name": "black", "title": "ЧОРНА ЗОНА", "radius": 52.0, "angle": 4.6, "dist": 0.6, "zombies": 22, "crates": 4 },
]
const CRATE_PICKUP := 2.1
const CRATE_RESPAWN := 300.0       # скрині й ящики в зонах знову наповнюються через 5 хв
const WORLD_REFILL_EVERY := 120.0  # як часто далекі ліси/будинки знову заселяються
var zone_list := []                # [{name, title, center: Vector2, radius}]
var crates := {}
var _next_temp_crate := 100000
var _refill_timer := WORLD_REFILL_EVERY
var _current_zone := ""

@export var SPAWN_RADIUS := 26.0
const TICK := 0.1
@export var MAX_ZOMBIES := 45

# ---- Вибухи ----
@export var BARREL_RADIUS := 7.0
@export var BARREL_DAMAGE := 170.0
@export var BARREL_BURN_TIME := 2.6

# ---- Аірдропи ----
@export var FIRST_DROP := 40.0
@export var DROP_EVERY_MIN := 60.0
@export var DROP_EVERY_MAX := 90.0
@export var MAX_DROPS := 3
@export var PICKUP_DISTANCE := 2.4
# Що може бути в ящику (weight — як часто випадає).
const LOOT := {
	"rapid": { "name": "ШВИДКОСТРІЛЬНІСТЬ", "info": "20 с — стріляєш удвічі швидше", "weight": 3.0 },
	"damage": { "name": "ПОДВІЙНА ШКОДА", "info": "20 с — кулі б'ють удвічі сильніше", "weight": 3.0 },
	"infinite": { "name": "НЕСКІНЧЕННІ ПАТРОНИ", "info": "20 с — без перезарядки", "weight": 3.0 },
	"speed": { "name": "АДРЕНАЛІН", "info": "15 с — бігаєш швидше", "weight": 2.0 },
	"medkit": { "name": "АПТЕЧКА", "info": "здоров'я відновлено", "weight": 2.5 },
	"airstrike": { "name": "АВІАУДАР", "info": "ракети по зомбі навколо тебе!", "weight": 1.5 },
	"rockets": { "name": "РАКЕТИ", "info": "+3 ракети для ракетниці (клавіша 4)", "weight": 2.0 },
}

# ---- Особливі зомбі ----
@export var SPIT_DAMAGE := 14.0
const SPIT_FLIGHT := 0.9
@export var SPIT_RADIUS := 1.7
@export var STOMP_DAMAGE := 18.0
@export var STOMP_RADIUS := 6.5
@export var BLOATER_RADIUS := 5.0
@export var BLOATER_DAMAGE := 120.0
@export var BOSS_EVERY := 5             # кожна 5-та хвиля — бос «Танк»

# Хвиля закінчується, коли всіх зомбі вбито. Наступна — більше зомбі і нові види.

var seed_value := 0
var wave := 1
var team_kills := 0
var zombies := {}
var next_zid := 1
var zombies_alive := 0
var spawning := false
var is_loading_map := true

var noise: FastNoiseLite
var layout := {}
var hud = null
var controls = null
var local_player = null
var day_night = null
var weather = null
var barrels := []
var drops := {}
var vehicles := []
var doors := []
var house_spawns := []
var world_zombies := []         # сотні зомбі по лісах, будинках і дорогах (стримляться без лагів!)
var active_world_zombies := 0
var _stream_timer := 0.0
var boss_zid := -1

const STREAM_IN_DIST := 78.0
const STREAM_OUT_DIST := 98.0
const MAX_ACTIVE_WORLD := 44    # одночасно активних 3D-зомбі зі світу (із ~400+ на карті)
const MAX_ACTIVE_TOTAL := 64    # загальний ліміт 3D-зомбі для плавних 60 FPS на телефоні
const FOREST_ZOMBIE_TARGET := 180
const ROAD_ZOMBIE_TARGET := 65
var next_drop_id := 1
var _tick := 0.0
var _wave_token := 0
var _drop_timer := FIRST_DROP
var _time_sync := 0.0
var _pickup_timer := 0.0
var _ui_layer: CanvasLayer = null
var _loading_screen = null

# ---- Звук атмосфери ----
const WIND_DB := -13.0
var _wind: AudioStreamPlayer = null
var _wind_time := 0.0
var _wind_fade := 0.0

func setup(seed_to_use: int, wave_to_use: int) -> void:
	seed_value = seed_to_use
	wave = wave_to_use

func _ready() -> void:
	_show_loading_overlay("Завантаження світу...")
	var map = get_node_or_null("Map")
	if map != null and map.has_method("apply_to_worldgen"):
		map.apply_to_worldgen()
	noise = WorldGen.make_noise(seed_value)
	layout = WorldGen.build_layout(seed_value)
	if map != null and map.has_method("fill_layout"):
		map.fill_layout(layout)
		WorldGen.rebuild_grid(layout)
	_build_environment()
	_start_ambience()
	add_child(WorldGen.build_ground(seed_value))
	add_child(WorldGen.build_props(seed_value, layout))
	var town := WorldGen.build_town(seed_value, layout)
	add_child(town)
	doors = town.get_meta("doors", [])
	house_spawns = town.get_meta("house_spawns", [])
	day_night.bind_town(town)
	_init_base()
	_build_zones()
	_build_crates()
	_build_barrels()
	_build_vehicles()
	_build_ui()
	# Погода: дощ, злива, гроза, шторм (ламає дерева). Після рослин і інтерфейсу.
	weather = Node.new()
	weather.name = "Weather"
	weather.set_script(WEATHER_SCRIPT)
	add_child(weather)
	if multiplayer.is_server():
		multiplayer.peer_disconnected.connect(vehicle_eject)
	multiplayer.peer_disconnected.connect(_remove_left_player)
	day_night.phase_changed.connect(_on_phase_changed)
	hud.show_audio_status(Sfx.status_text(), Sfx.is_audio_broken())
	_spawn_players()
	if multiplayer.is_server():
		_populate_world_zombies()
		_stream_world_zombies()
	call_deferred("_finish_map_loading")

func _show_loading_overlay(message: String) -> void:
	is_loading_map = true
	if _ui_layer != null:
		_ui_layer.visible = false
	if _loading_screen == null:
		_loading_screen = CanvasLayer.new()
		_loading_screen.name = "LoadingScreen"
		_loading_screen.set_script(LOADING_SCRIPT)
		add_child(_loading_screen)
	_loading_screen.set_message(message)
	_loading_screen.set_active(true)

func _finish_map_loading() -> void:
	await get_tree().process_frame
	is_loading_map = false
	if _loading_screen != null and _loading_screen.has_method("set_active"):
		_loading_screen.set_active(false)
	if _ui_layer != null:
		_ui_layer.visible = true
	if hud != null:
		hud.set_wave(wave)
		controls.toast("Ти на БАЗІ — тут безпечно.\nЗбирай лут у сумку (макс. 10),\nповертайся в ЗОНУ ВИХОДУ і евакуюйся!", Style.ACCENT, 6.0)

func _process(delta: float) -> void:
	_update_wind(delta)
	_update_clock()
	_check_pickups(delta)
	_check_zone_enter()
	if local_player != null and is_instance_valid(local_player) and controls != null and not is_loading_map:
		_check_gates(delta)
	_check_exit(delta)
	if not multiplayer.is_server():
		return
	_tick += delta
	if _tick >= TICK:
		_tick = 0.0
		_broadcast_zombies()
		_broadcast_boss()
	_refill_timer -= delta
	if _refill_timer <= 0.0:
		_refill_timer = WORLD_REFILL_EVERY
		_replenish_world_zombies()
	_stream_timer += delta
	if _stream_timer >= 0.45:
		_stream_timer = 0.0
		_stream_world_zombies()
	_time_sync += delta
	if _time_sync >= 4.0:
		_time_sync = 0.0
		if multiplayer.get_peers().size() > 0:
			_daytime_rpc.rpc(day_night.t)
	_drop_timer -= delta
	if _drop_timer <= 0.0:
		_drop_timer = randf_range(DROP_EVERY_MIN, DROP_EVERY_MAX)
		launch_drop()

func ground_height(x: float, z: float) -> float:
	return WorldGen.surface_height(noise, x, z)

# Вночі зомбі на чверть швидші.
func zombie_speed_mult() -> float:
	if day_night == null:
		return 1.0
	return 1.0 + 0.4 * day_night.darkness

# ---------- Світ: небо, сонце, місяць, зміна дня і ночі ----------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.3, 0.55, 0.92)
	sky_mat.sky_horizon_color = Color(0.72, 0.84, 0.95)
	sky_mat.ground_bottom_color = Color(0.22, 0.27, 0.2)
	sky_mat.ground_horizon_color = Color(0.66, 0.75, 0.8)
	sky_mat.sun_angle_max = 30.0
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.2, 0.24, 0.36) # нічне підсвічування — щоб було темно, але видно
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.82, 0.9)
	env.fog_density = 0.00127 # промальовка втричі далі: туман утричі рідший (було 0.0038)

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	# ОПТИМІЗАЦІЯ: 2 шари тіней замість 4. Перший (до ~27 м) — чіткий, другий тягнеться
	# втричі далі, ніж раніше (135 м замість 45), але з меншою деталізацією.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 135.0
	sun.directional_shadow_split_1 = 0.2
	sun.directional_shadow_fade_start = 0.85
	add_child(sun)

	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.62, 0.72, 1.0)
	moon.light_energy = 0.0
	moon.shadow_enabled = false
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 35.0
	add_child(moon)

	day_night = Node.new()
	day_night.name = "DayNight"
	day_night.set_script(DAY_NIGHT_SCRIPT)
	add_child(day_night)
	day_night.setup(env, sky_mat, sun, moon)

@rpc("authority", "call_remote", "unreliable")
func _daytime_rpc(value: float) -> void:
	if day_night != null:
		day_night.t = value

func _update_clock() -> void:
	if controls == null or day_night == null:
		return
	var minutes: int = day_night.clock_minutes()
	var label := "НІЧ" if day_night.is_night else "ДЕНЬ"
	var text := "%s  %02d:%02d" % [label, minutes / 60, minutes % 60]
	if weather != null:
		text += "  ·  " + weather.label()
	controls.clock_text = text

func _on_phase_changed(is_night: bool) -> void:
	if is_night:
		controls.toast("НАСТАЛА НІЧ\nЗомбі стали швидшими — увімкни ліхтарик", Style.DANGER, 5.0)
		Sfx.play(self, "night", -3.0)
	else:
		controls.toast("СВІТАНОК\nЗомбі сповільнюються", Style.ACCENT, 3.5)

# ---------- Звук: вітер ----------

func _start_ambience() -> void:
	Sfx.ensure_audio()
	_wind = AudioStreamPlayer.new()
	_wind.name = "Wind"
	_wind.stream = Sfx.get_stream("wind")
	_wind.volume_db = -80.0
	add_child(_wind)
	_wind.play()
	# Решту звуків готуємо у фоні, по одному за кадр.
	Sfx.warm_up_async(self)

# Android: після дзвінка, сповіщення чи згортання гри звук може «застрягнути» вимкненим.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		Sfx.ensure_audio()
		if _wind != null and not _wind.playing:
			_wind.play()

# Вітер то посилюється, то стихає — пориви.
func _update_wind(delta: float) -> void:
	if _wind == null:
		return
	_wind_time += delta
	_wind_fade = minf(1.0, _wind_fade + delta / 3.0)
	var gust := sin(_wind_time * 0.21) * 2.5 + sin(_wind_time * 0.53 + 1.3) * 1.5
	var storm_db := 0.0
	if weather != null:
		storm_db = weather.wind_db()
		_wind.pitch_scale = 1.0 + 0.25 * float(weather.wind)
	_wind.volume_db = WIND_DB + gust + storm_db + linear_to_db(maxf(_wind_fade, 0.001))

# ---------- Інтерфейс і гравці ----------

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "UI"
	_ui_layer.visible = not is_loading_map
	add_child(_ui_layer)

	hud = Control.new()
	hud.name = "Hud"
	hud.set_script(HUD_SCRIPT)
	_ui_layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.exit_pressed.connect(_on_exit)

	controls = Control.new()
	controls.name = "Touch"
	controls.set_script(TOUCH_SCRIPT)
	_ui_layer.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Радар острова у правому верхньому куті. Він сам є кнопкою: дотик відкриває велику карту.
	var radar := Control.new()
	radar.name = "IslandRadar"
	radar.set_script(RADAR_SCRIPT)
	radar.game_ref = self
	_ui_layer.add_child(radar)
	radar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	radar.offset_left = -244
	radar.offset_top = 20
	radar.offset_right = -20
	radar.offset_bottom = 244
	controls.radar = radar

	bag_ui = Control.new()
	bag_ui.name = "Bag"
	bag_ui.set_script(BAG_UI_SCRIPT)
	bag_ui.game = self
	_ui_layer.add_child(bag_ui)
	bag_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls.blocker = bag_ui
	bag_ui.refresh()

func _spawn_players() -> void:
	var ids: Array = Net.players.keys()
	ids.sort()
	if ids.is_empty():
		ids = [multiplayer.get_unique_id()]
	for id in ids:
		_spawn_player(int(id))

func _spawn_player(peer_id: int) -> void:
	var info: Dictionary = Net.players.get(peer_id, { "name": "Гравець", "seat": 1, "color": Style.PRIMARY })
	var player = CharacterBody3D.new()
	player.name = "P_" + str(peer_id)
	player.set_script(PLAYER_SCRIPT)
	player.peer_id = peer_id
	player.display_name = str(info.get("name", "Гравець"))
	player.color = info.get("color", Style.PRIMARY)
	player.is_local = peer_id == multiplayer.get_unique_id()

	var seat := int(info.get("seat", 1))
	var angle := TAU * float(seat - 1) / 5.0
	var pos := base_center + Vector3(cos(angle), 0.0, sin(angle)) * 6.0
	pos.y = ground_height(pos.x, pos.z) + 2.0
	player.position = pos

	add_child(player)
	if player.is_local:
		local_player = player
		player.controls = controls
		hud.bind_player(player)
		player.died.connect(_on_local_died)

func _player_by_peer(peer_id: int):
	return get_node_or_null("P_" + str(peer_id))

func _player_name(peer_id: int) -> String:
	var info: Dictionary = Net.players.get(peer_id, {})
	return str(info.get("name", "Гравець"))

# ---------- Хвилі (лише на хості) ----------

func _wave_title(value: int) -> String:
	var text := "ХВИЛЯ " + str(value)
	if value % BOSS_EVERY == 0:
		text += "\nБОС: ТАНК!"
	elif value == 2:
		text += "\nОБЕРЕЖНО: БІГУНИ"
	elif value == 3:
		text += "\nОБЕРЕЖНО: ГРОМИЛИ"
	elif value == 4:
		text += "\nОБЕРЕЖНО: ТОВСТУНИ ВИБУХАЮТЬ"
	elif value == 6:
		text += "\nОБЕРЕЖНО: ПЛЮВАКИ"
	return text

func start_wave() -> void:
	_wave_token += 1
	var token := _wave_token
	Account.reach_wave(wave)
	_sync_wave(wave)
	_sync_notice(_wave_title(wave))
	# Нова хвиля — на карті знову повно бочок.
	if _barrels_need_reset():
		_barrels_reset_rpc.rpc()
		_barrels_reset()
	await get_tree().create_timer(1.8).timeout
	if token != _wave_token:
		return
	_sync_notice("")

	spawning = true
	if wave % BOSS_EVERY == 0:
		_spawn_zombie("tank")
	if wave > 1:
		_replenish_world_zombies()
	var count := 16 + wave * 6
	for i in count:
		if token != _wave_token:
			return
		# Якщо зомбі забагато — чекаємо, поки когось уб'ють.
		while zombies_alive >= MAX_ZOMBIES:
			await get_tree().create_timer(0.5).timeout
			if token != _wave_token:
				return
		_spawn_zombie()
		await get_tree().create_timer(0.15).timeout
	spawning = false

	if zombies_alive <= 0:
		_finish_wave(token)

func _finish_wave(token: int) -> void:
	_sync_notice("ХВИЛЮ ВІДБИТО!")
	# Нагорода за хвилю — інколи прилітає додатковий аірдроп.
	if randf() < 0.5:
		launch_drop()
	await get_tree().create_timer(2.5).timeout
	if token != _wave_token:
		return
	_sync_notice("")
	wave += 1
	start_wave()

func _pick_kind() -> String:
	var r := randf()
	if wave >= 6 and r < 0.1:
		return "spitter"
	if wave >= 4 and r < 0.2:
		return "bloater"
	if wave >= 3 and r < 0.34:
		return "brute"
	if wave >= 2 and r < 0.58:
		return "runner"
	return "walker"

# ---------- Зомбі (в 10 разів більше по всій карті: ліси, будинки, дороги + хвилі, без лагів!) ----------

const ZOMBIE_WEAPONS := ["machete", "axe", "pipe", "cleaver"]

func _roll_weapon(rng: RandomNumberGenerator, kind: String, zone: String) -> String:
	if kind == "bloater" or kind == "spitter" or kind == "tank":
		return ""
	if zone == "road":
		return ""
	var chance := 0.68 if zone == "house" else (0.52 if zone == "forest" else 0.8)
	if rng.randf() > chance:
		return ""
	# Мачете трапляється найчастіше!
	var r := rng.randf()
	if r < 0.42:
		return "machete"
	if r < 0.66:
		return "axe"
	if r < 0.85:
		return "pipe"
	return "cleaver"

func _roll_world_kind(rng: RandomNumberGenerator, zone: String) -> String:
	var r := rng.randf()
	if zone == "house":
		if r < 0.40:
			return "runner"
		if r < 0.56:
			return "brute"
		if r < 0.64:
			return "bloater"
		return "walker"
	if zone == "forest":
		if r < 0.34:
			return "runner"
		if r < 0.48:
			return "brute"
		if r < 0.58:
			return "spitter"
		if r < 0.66:
			return "bloater"
		return "walker"
	if zone == "yellow":
		if r < 0.35:
			return "runner"
		if r < 0.6:
			return "brute"
		return "walker"
	if zone == "red" or zone == "black":
		if r < 0.3:
			return "runner"
		if r < 0.65:
			return "brute"
		if r < 0.78:
			return "spitter"
		return "walker"
	# Дороги й галявини — слабкі зомбі, їх легко вбити
	if r < 0.15:
		return "runner"
	return "walker"

# Заселяємо сотні зомбі по всій карті: у кожному будинку, густо в лісах і вздовж доріг.
func _populate_world_zombies() -> void:
	world_zombies.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 3571 + 444

	# 1. Будинки: 2-3 агресивних озброєних зомбі всередині кімнат кожного будинку (~170+ зомбі)
	for sp in house_spawns:
		var wp: Vector3 = sp
		if rng.randf() < 0.88:
			var kind := _roll_world_kind(rng, "house")
			world_zombies.append({
				"pos": wp,
				"home": wp,
				"kind": kind,
				"weapon": _roll_weapon(rng, kind, "house"),
				"zone": "house",
				"alive": true,
				"health": -1.0,
				"zid": -1,
			})

	# 2. Ліси: зграї по 3-5 зомбі прямо серед дерев (~180 зомбі в лісах!)
	var tree_spots := []
	for item in WorldGen.foliage_map:
		if int(item[1]) < 10:
			var p2: Vector2 = item[0]
			if p2.distance_to(Vector2(base_center.x, base_center.z)) > BASE_RADIUS + 20.0:
				tree_spots.append(p2)
	var forest_added := 0
	if tree_spots.size() > 0:
		var packs := FOREST_ZOMBIE_TARGET / 4
		for _p in packs:
			var anchor: Vector2 = tree_spots[rng.randi() % tree_spots.size()]
			var pack_n := rng.randi_range(3, 5)
			for _j in pack_n:
				if forest_added >= FOREST_ZOMBIE_TARGET:
					break
				var off := Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(-10.0, 10.0))
				var pt := WorldGen.clamp_to_island(anchor.x + off.x, anchor.y + off.y, 12.0)
				if WorldGen.is_blocked(layout, pt.x, pt.y, 0.8):
					continue
				var pos := Vector3(pt.x, ground_height(pt.x, pt.y) + 0.15, pt.y)
				var kind := _roll_world_kind(rng, "forest")
				world_zombies.append({
					"pos": pos,
					"home": pos,
					"kind": kind,
					"weapon": _roll_weapon(rng, kind, "forest"),
					"zone": "forest",
					"alive": true,
					"health": -1.0,
					"zid": -1,
				})
				forest_added += 1

	# 3. Дороги й галявини: бродячі зомбі по всьому острову (~65 зомбі)
	var lim := WorldGen.PLAY_LIMIT - 16.0
	var road_added := 0
	var tries := ROAD_ZOMBIE_TARGET * 6
	while road_added < ROAD_ZOMBIE_TARGET and tries > 0:
		tries -= 1
		var rx := rng.randf_range(-lim, lim)
		var rz := rng.randf_range(-lim, lim)
		var pt := WorldGen.clamp_to_island(rx, rz, 14.0)
		if Vector2(pt.x - base_center.x, pt.y - base_center.z).length() < BASE_RADIUS + 14.0:
			continue
		if WorldGen.is_blocked(layout, pt.x, pt.y, 1.0):
			continue
		var pos := Vector3(pt.x, ground_height(pt.x, pt.y) + 0.15, pt.y)
		var kind := _roll_world_kind(rng, "road")
		world_zombies.append({
			"pos": pos,
			"home": pos,
			"kind": kind,
			"weapon": _roll_weapon(rng, kind, "road"),
			"zone": "road",
			"alive": true,
			"health": -1.0,
			"zid": -1,
		})
		road_added += 1

	# 4. Небезпечні зони: жовта, червона, чорна
	for zd in zone_list:
		var zname: String = zd["name"]
		var c: Vector2 = zd["center"]
		var rad: float = zd["radius"]
		var need: int = 0
		for d in ZONE_DEFS:
			if d["name"] == zname:
				need = int(d["zombies"])
		var added := 0
		var ztries := need * 8
		while added < need and ztries > 0:
			ztries -= 1
			var off := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * rad * 0.9
			var pt := c + off
			if WorldGen.is_blocked(layout, pt.x, pt.y, 0.8):
				continue
			if zname == "black" and pt.distance_to(c) < 15.0:
				continue
			var pos := Vector3(pt.x, ground_height(pt.x, pt.y) + 0.15, pt.y)
			var kind := _roll_world_kind(rng, zname)
			world_zombies.append({
				"pos": pos, "home": pos, "kind": kind,
				"weapon": _roll_weapon(rng, kind, zname),
				"zone": zname, "alive": true, "health": -1.0, "zid": -1,
			})
			added += 1

# З новою хвилею частина далеких лісів і будинків знову наповнюється зомбі.
func _replenish_world_zombies() -> void:
	var players := get_tree().get_nodes_in_group("players")
	for entry in world_zombies:
		if bool(entry["alive"]) or int(entry["zid"]) != -1:
			continue
		var home: Vector3 = entry["home"]
		var far := true
		for p in players:
			if p.global_position.distance_squared_to(home) < 95.0 * 95.0:
				far = false
				break
		if far and randf() < 0.45:
			entry["alive"] = true
			entry["pos"] = home
			entry["health"] = -1.0

# Динамічний стримінг світових зомбі: тримаємо ~400+ зомбі на карті без просідань FPS!
func _stream_world_zombies() -> void:
	if not multiplayer.is_server():
		return
	var players := []
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p.get("alive") == true:
			players.append(p)
	if players.is_empty():
		return

	var out_sq := STREAM_OUT_DIST * STREAM_OUT_DIST
	var in_sq := STREAM_IN_DIST * STREAM_IN_DIST

	# 1. Деспавнимо далеких світових зомбі назад у легкий пул (зберігаючи їхнє здоров'я й позицію).
	for i in world_zombies.size():
		var entry: Dictionary = world_zombies[i]
		var wzid: int = int(entry["zid"])
		if wzid == -1:
			continue
		var z = zombies.get(wzid)
		if z == null or not is_instance_valid(z) or not bool(z.alive):
			entry["zid"] = -1
			active_world_zombies = maxi(0, active_world_zombies - 1)
			continue
		var zp: Vector3 = z.global_position
		var best_sq := INF
		for p in players:
			best_sq = minf(best_sq, zp.distance_squared_to(p.global_position))
		if best_sq > out_sq:
			entry["pos"] = zp
			entry["health"] = float(z.health)
			entry["zid"] = -1
			active_world_zombies = maxi(0, active_world_zombies - 1)
			if multiplayer.get_peers().size() > 0:
				_zombie_despawn_rpc.rpc(wzid)
			zombies.erase(wzid)
			z.queue_free()

	# 2. Матеріалізуємо найближчих зомбі (будинки, ліси, дороги) в межах STREAM_IN_DIST.
	var budget := mini(MAX_ACTIVE_WORLD - active_world_zombies, MAX_ACTIVE_TOTAL - zombies.size())
	if budget <= 0:
		return
	var candidates := []
	for i in world_zombies.size():
		var entry: Dictionary = world_zombies[i]
		if not bool(entry["alive"]) or int(entry["zid"]) != -1:
			continue
		var ep: Vector3 = entry["pos"]
		if in_base(ep, 12.0):
			continue
		var best_sq := INF
		for p in players:
			best_sq = minf(best_sq, ep.distance_squared_to(p.global_position))
		if best_sq <= in_sq:
			candidates.append([best_sq, i])
	if candidates.is_empty():
		return
	candidates.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var to_spawn := mini(budget, mini(candidates.size(), 8))
	for k in to_spawn:
		var idx: int = int(candidates[k][1])
		var entry: Dictionary = world_zombies[idx]
		var zid := next_zid
		next_zid += 1
		var pos: Vector3 = entry["pos"]
		var kind: String = str(entry["kind"])
		var wkind: String = str(entry["weapon"])
		var zone_name: String = str(entry["zone"])
		entry["zid"] = zid
		active_world_zombies += 1
		_create_zombie(zid, pos, kind, false, wkind, zone_name, idx, float(entry["health"]))
		if multiplayer.get_peers().size() > 0:
			_spawn_zombie_rpc.rpc(zid, pos, kind, wkind, zone_name)

@rpc("authority", "call_remote", "reliable")
func _zombie_despawn_rpc(zid: int) -> void:
	var z = zombies.get(zid)
	if z != null and is_instance_valid(z):
		z.queue_free()
	zombies.erase(zid)

# Постріл або двері привертають увагу найближчих зомбі в будинках і лісах!
@rpc("any_peer", "call_remote", "unreliable")
func request_noise_alert(pos: Vector3, radius: float) -> void:
	if not multiplayer.is_server():
		return
	alert_zombies_near(pos, clampf(radius, 5.0, 80.0))

func alert_zombies_near(pos: Vector3, radius: float) -> void:
	if not multiplayer.is_server():
		return
	var r_sq := radius * radius
	for z in zombies.values():
		if is_instance_valid(z) and bool(z.alive) and z.global_position.distance_squared_to(pos) <= r_sq:
			z.alert(4.0)

func _spawn_zombie(forced_kind: String = "") -> void:
	var zid := next_zid
	next_zid += 1
	var kind := forced_kind if forced_kind != "" else _pick_kind()
	if kind == "tank":
		boss_zid = zid
	var rng := RandomNumberGenerator.new()
	rng.seed = zid * 977 + wave * 31
	var wkind := _roll_weapon(rng, kind, "wave")
	var pos := Vector3.ZERO
	var players := get_tree().get_nodes_in_group("players")
	var lim := WorldGen.PLAY_LIMIT - 8.0
	for attempt in 14:
		if players.size() > 0 and attempt < 10:
			var anchor: Vector3 = players[randi() % players.size()].global_position
			var ang := randf() * TAU
			var dist := randf_range(34.0, 72.0)
			pos = Vector3(anchor.x + cos(ang) * dist, 0.0, anchor.z + sin(ang) * dist)
		else:
			pos = Vector3(randf_range(-lim, lim), 0.0, randf_range(-lim, lim))
		var on_land := WorldGen.clamp_to_island(pos.x, pos.z, 12.0)
		pos.x = on_land.x
		pos.z = on_land.y
		var too_close := false
		for player in players:
			if Vector2(player.global_position.x - pos.x, player.global_position.z - pos.z).length() < 24.0:
				too_close = true
		if not too_close and not WorldGen.is_blocked(layout, pos.x, pos.z, 1.0):
			break
	pos.y = ground_height(pos.x, pos.z) + 0.4
	_create_zombie(zid, pos, kind, false, wkind, "wave", -1, -1.0)
	if multiplayer.get_peers().size() > 0:
		_spawn_zombie_rpc.rpc(zid, pos, kind, wkind, "wave")

@rpc("authority", "call_remote", "reliable")
func _spawn_zombie_rpc(zid: int, pos: Vector3, kind: String, weapon_kind := "", zone_name := "wave") -> void:
	_create_zombie(zid, pos, kind, true, weapon_kind, zone_name, -1, -1.0)

func _create_zombie(zid: int, pos: Vector3, kind: String, remote: bool, weapon_kind := "", zone_name := "wave", world_idx := -1, saved_hp := -1.0):
	var zombie = CharacterBody3D.new()
	zombie.name = "Z_" + str(zid)
	zombie.set_script(ZOMBIE_SCRIPT)
	zombie.zid = zid
	zombie.kind = kind
	zombie.weapon_kind = weapon_kind
	zombie.zone = zone_name
	zombie.world_idx = world_idx
	zombie.is_remote = remote
	zombie.hp_mult = 1.0 + (wave - 1) * 0.1
	zombie.saved_health = saved_hp
	zombie.spread = Vector3(randf_range(-1.6, 1.6), 0.0, randf_range(-1.6, 1.6))
	zombie.position = pos
	add_child(zombie)
	zombies[zid] = zombie
	if not remote:
		if world_idx < 0:
			zombies_alive += 1
		zombie.died.connect(_on_zombie_died)
	return zombie

func _broadcast_zombies() -> void:
	if multiplayer.get_peers().is_empty():
		return
	var payload := []
	for zid in zombies:
		var zombie = zombies[zid]
		if is_instance_valid(zombie):
			var p: Vector3 = zombie.global_position
			payload.append([zid, p.x, p.y, p.z, zombie.rotation.y])
	if payload.size() > 0:
		_zombie_state.rpc(payload)

@rpc("authority", "call_remote", "unreliable")
func _zombie_state(payload: Array) -> void:
	for entry in payload:
		var zombie = zombies.get(int(entry[0]))
		if zombie != null and is_instance_valid(zombie):
			zombie.set_target(Vector3(entry[1], entry[2], entry[3]), float(entry[4]))

@rpc("any_peer", "call_remote", "reliable")
func request_hit(zid: int, damage: float, headshot: bool) -> void:
	if not multiplayer.is_server():
		return
	apply_hit(zid, clampf(damage, 0.0, 700.0), multiplayer.get_remote_sender_id(), headshot)

func apply_hit(zid: int, damage: float, from_peer: int, headshot: bool = false) -> void:
	var zombie = zombies.get(zid)
	if zombie == null or not is_instance_valid(zombie):
		return
	zombie.take_damage(damage, from_peer, headshot)

func _on_zombie_died(zid: int, _killer_peer: int) -> void:
	if not multiplayer.is_server():
		return
	var dead = zombies.get(zid)
	var is_world := false
	if dead != null and is_instance_valid(dead):
		var widx: int = int(dead.world_idx)
		if widx >= 0 and widx < world_zombies.size():
			is_world = true
			world_zombies[widx]["alive"] = false
			world_zombies[widx]["zid"] = -1
			active_world_zombies = maxi(0, active_world_zombies - 1)
		if str(dead.zone) == "forest":
			_spawn_temp_crate(dead.global_position, "forest")
		if dead.kind == "bloater":
			explode.call_deferred(dead.global_position + Vector3.UP * 1.0, BLOATER_RADIUS, BLOATER_DAMAGE, _killer_peer, true)
			_goo_fx_rpc.rpc(dead.global_position)
			_goo_fx(dead.global_position)
		if zid == boss_zid:
			boss_zid = -1
			_sync_notice("ТАНК ЗНИЩЕНО!")
			get_tree().create_timer(2.0).timeout.connect(_clear_boss_notice)
			launch_drop()
	if multiplayer.get_peers().size() > 0:
		_zombie_dead_rpc.rpc(zid)
	_remove_zombie(zid)
	if not is_world:
		zombies_alive = maxi(0, zombies_alive - 1)

	team_kills += 1
	if multiplayer.get_peers().size() > 0:
		_kills_rpc.rpc(team_kills)
	_apply_kills(team_kills)

	if not is_world and zombies_alive <= 0 and not spawning:
		_finish_wave(_wave_token)

@rpc("authority", "call_remote", "reliable")
func _zombie_dead_rpc(zid: int) -> void:
	_remove_zombie(zid)

func _remove_zombie(zid: int) -> void:
	var zombie = zombies.get(zid)
	if zombie != null and is_instance_valid(zombie):
		zombie.play_death()
	zombies.erase(zid)

@rpc("authority", "call_remote", "reliable")
func _kills_rpc(value: int) -> void:
	_apply_kills(value)

func _apply_kills(value: int) -> void:
	if value > team_kills:
		Account.add_kills(value - team_kills)
	team_kills = value
	if hud != null:
		hud.set_kills(value)

func _clear_boss_notice() -> void:
	_sync_notice("")

# ---------- Бос, плювака, товстун ----------

func _broadcast_boss() -> void:
	var frac := -1.0
	if boss_zid >= 0:
		var boss = zombies.get(boss_zid)
		if boss != null and is_instance_valid(boss):
			frac = boss.health_fraction()
	if multiplayer.get_peers().size() > 0:
		_boss_rpc.rpc(frac)
	_apply_boss(frac)

@rpc("authority", "call_remote", "unreliable")
func _boss_rpc(frac: float) -> void:
	_apply_boss(frac)

func _apply_boss(frac: float) -> void:
	if controls != null:
		controls.boss_frac = frac
		controls.boss_name = "ТАНК"

func zombie_spit(from: Vector3, to: Vector3) -> void:
	if not multiplayer.is_server():
		return
	to.y = ground_height(to.x, to.z) + 0.2
	_spit_fx_rpc.rpc(from, to)
	_spit_fx(from, to)
	get_tree().create_timer(SPIT_FLIGHT).timeout.connect(_spit_land.bind(to))

func _spit_land(pos: Vector3) -> void:
	for player in get_tree().get_nodes_in_group("players"):
		if player.get("alive") == true and player.global_position.distance_to(pos) < SPIT_RADIUS:
			player.take_damage(SPIT_DAMAGE)

@rpc("authority", "call_remote", "unreliable")
func _spit_fx_rpc(from: Vector3, to: Vector3) -> void:
	_spit_fx(from, to)

func _spit_fx(from: Vector3, to: Vector3) -> void:
	FX.spit(self, from, to, SPIT_FLIGHT)

func tank_stomp(pos: Vector3) -> void:
	if not multiplayer.is_server():
		return
	_stomp_fx_rpc.rpc(pos)
	_stomp_fx(pos)
	for player in get_tree().get_nodes_in_group("players"):
		if player.get("alive") != true:
			continue
		var d: float = player.global_position.distance_to(pos)
		if d < STOMP_RADIUS:
			player.take_damage(STOMP_DAMAGE * (1.0 - 0.5 * d / STOMP_RADIUS))

@rpc("authority", "call_remote", "unreliable")
func _stomp_fx_rpc(pos: Vector3) -> void:
	_stomp_fx(pos)

func _stomp_fx(pos: Vector3) -> void:
	FX.shockwave(self, pos, STOMP_RADIUS)
	if local_player != null and is_instance_valid(local_player):
		var d: float = local_player.global_position.distance_to(pos)
		if d < 25.0:
			local_player.add_shake((1.0 - d / 25.0) * 1.2)

@rpc("authority", "call_remote", "unreliable")
func _goo_fx_rpc(pos: Vector3) -> void:
	_goo_fx(pos)

func _goo_fx(pos: Vector3) -> void:
	for i in 6:
		FX.smoke_puff(self, pos + Vector3(randf_range(-1.0, 1.0), 1.0, randf_range(-1.0, 1.0)), Color(0.55, 0.7, 0.15, 0.7), 1.2, 2.0, 1.6)

# ---------- Ракетниця ----------

@rpc("any_peer", "call_remote", "reliable")
func request_rocket_explosion(pos: Vector3) -> void:
	if not multiplayer.is_server():
		return
	rocket_explosion(pos, multiplayer.get_remote_sender_id())

func rocket_explosion(pos: Vector3, peer_id: int) -> void:
	explode(pos, 6.5, 230.0, peer_id, true)

# ---------- Машини (лише хост розсаджує гравців) ----------

func _build_vehicles() -> void:
	var list: Array = layout.get("vehicles", [])
	for i in list.size():
		var spot: Dictionary = list[i]
		var v = CharacterBody3D.new()
		v.name = "Vehicle_" + str(i)
		v.set_script(VEHICLE_SCRIPT)
		v.vid = i
		v.paint_index = int(spot["color"])
		v.yaw = float(spot["yaw"])
		v.noise = noise
		var x: float = spot["x"]
		var z: float = spot["z"]
		v.position = Vector3(x, WorldGen.surface_height(noise, x, z), z)
		add_child(v)
		vehicles.append(v)

@rpc("any_peer", "call_remote", "reliable")
func request_use_vehicle(vid: int) -> void:
	if not multiplayer.is_server():
		return
	use_vehicle(vid, multiplayer.get_remote_sender_id())

# Сісти (на перше вільне місце, водійське — першим) або вийти, якщо вже сидиш.
func use_vehicle(vid: int, peer_id: int) -> void:
	if not multiplayer.is_server() or vid < 0 or vid >= vehicles.size():
		return
	var player = _player_by_peer(peer_id)
	if player == null or player.get("alive") != true:
		return
	for v in vehicles:
		var idx: int = v.seats.find(peer_id)
		if idx >= 0:
			v.seats[idx] = 0
			_sync_seats(v)
			return
	var target = vehicles[vid]
	if target.global_position.distance_to(player.global_position) > 6.0:
		return
	var free: int = target.free_seat()
	if free < 0:
		return
	target.seats[free] = peer_id
	_sync_seats(target)

func vehicle_eject(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	for v in vehicles:
		var idx: int = v.seats.find(peer_id)
		if idx >= 0:
			v.seats[idx] = 0
			_sync_seats(v)

func _sync_seats(v) -> void:
	var copy: Array = v.seats.duplicate()
	_seats_rpc.rpc(int(v.vid), copy)
	_apply_seats(int(v.vid), copy)

@rpc("authority", "call_remote", "reliable")
func _seats_rpc(vid: int, new_seats: Array) -> void:
	_apply_seats(vid, new_seats)

func _apply_seats(vid: int, new_seats: Array) -> void:
	if vid < 0 or vid >= vehicles.size():
		return
	var was_driver: bool = local_player != null and local_player.vehicle != null and local_player.seat == 0
	vehicles[vid].seats = new_seats.duplicate()
	for player in get_tree().get_nodes_in_group("players"):
		var found = null
		var idx := -1
		for v in vehicles:
			var i: int = v.seats.find(player.peer_id)
			if i >= 0:
				found = v
				idx = i
				break
		player.set_seat(found, idx)
	if controls != null and local_player != null and local_player.vehicle != null and local_player.seat == 0 and not was_driver:
		controls.toast("ТИ ЗА КЕРМОМ\nГаз — вперед, гальмо — назад, ВОГОНЬ — сигнал", Style.PRIMARY, 3.0)


# ---------- Інтерактивні двері будинків (синхронізація між гравцями) ----------

@rpc("any_peer", "call_remote", "reliable")
func request_toggle_door(door_id: int) -> void:
	if not multiplayer.is_server():
		return
	toggle_door(door_id, multiplayer.get_remote_sender_id())

func toggle_door(door_id: int, peer_id: int) -> void:
	if not multiplayer.is_server() or door_id < 0 or door_id >= doors.size():
		return
	var door = doors[door_id]
	if door == null or not is_instance_valid(door):
		return
	var player = _player_by_peer(peer_id)
	if player == null or player.get("alive") != true:
		return
	if door.distance_to_point(player.global_position + Vector3.UP * 1.1) > 4.8:
		return
	var new_state := not bool(door.is_open)
	if multiplayer.get_peers().size() > 0:
		_door_state_rpc.rpc(door_id, new_state)
	_apply_door_state(door_id, new_state)

@rpc("authority", "call_remote", "reliable")
func _door_state_rpc(door_id: int, open: bool) -> void:
	_apply_door_state(door_id, open)

func zombie_bash_door(door_id: int, power := 1) -> void:
	if not multiplayer.is_server() or door_id < 0 or door_id >= doors.size():
		return
	var door = doors[door_id]
	if door == null or not is_instance_valid(door) or bool(door.is_open):
		return
	var opened: bool = door.zombie_bash(power)
	if multiplayer.get_peers().size() > 0:
		_door_bash_rpc.rpc(door_id, power)
	if opened and multiplayer.get_peers().size() > 0:
		_door_state_rpc.rpc(door_id, true)

@rpc("authority", "call_remote", "unreliable")
func _door_bash_rpc(door_id: int, power: int) -> void:
	if door_id >= 0 and door_id < doors.size():
		var door = doors[door_id]
		if door != null and is_instance_valid(door):
			door.zombie_bash(power)

func _apply_door_state(door_id: int, open: bool) -> void:
	if door_id < 0 or door_id >= doors.size():
		return
	var door = doors[door_id]
	if door != null and is_instance_valid(door):
		door.set_open(open, true)
		if multiplayer.is_server():
			alert_zombies_near(door.center_world(), 18.0)

# ---------- Вибухові бочки ----------

func _build_barrels() -> void:
	var list: Array = layout["barrels"]
	for i in list.size():
		var barrel = StaticBody3D.new()
		barrel.name = "Barrel_" + str(i)
		barrel.set_script(BARREL_SCRIPT)
		barrel.barrel_id = i
		var bp: Vector3 = list[i]
		barrel.position = Vector3(bp.x, WorldGen.surface_height(noise, bp.x, bp.z), bp.z)
		add_child(barrel)
		barrels.append(barrel)

@rpc("any_peer", "call_remote", "reliable")
func request_barrel_hit(id: int, damage: float) -> void:
	if not multiplayer.is_server():
		return
	apply_barrel_hit(id, clampf(damage, 0.0, 120.0), multiplayer.get_remote_sender_id())

func apply_barrel_hit(id: int, damage: float, from_peer: int) -> void:
	if not multiplayer.is_server() or id < 0 or id >= barrels.size():
		return
	var barrel = barrels[id]
	if not barrel.intact:
		return
	barrel.hp -= damage
	if barrel.hp <= 0.0:
		_explode_barrel(id, from_peer)
	elif not barrel.burning:
		_barrel_burn_rpc.rpc(id)
		_barrel_burn(id)
		var serial: int = barrel.burn_serial
		# Підпалена бочка вибухає сама за кілька секунд — тікай або підмани зомбі!
		get_tree().create_timer(BARREL_BURN_TIME).timeout.connect(_burn_out.bind(id, serial, from_peer))

func _burn_out(id: int, serial: int, from_peer: int) -> void:
	var barrel = barrels[id]
	if barrel.intact and barrel.burning and barrel.burn_serial == serial:
		_explode_barrel(id, from_peer)

@rpc("authority", "call_remote", "reliable")
func _barrel_burn_rpc(id: int) -> void:
	_barrel_burn(id)

func _barrel_burn(id: int) -> void:
	if id >= 0 and id < barrels.size():
		barrels[id].set_burning(true)

func _explode_barrel(id: int, from_peer: int) -> void:
	if id < 0 or id >= barrels.size():
		return
	var barrel = barrels[id]
	if not barrel.intact:
		return
	_barrel_gone_rpc.rpc(id)
	_barrel_gone(id)
	explode(barrel.global_position + Vector3.UP * 0.6, BARREL_RADIUS, BARREL_DAMAGE, from_peer, true)

@rpc("authority", "call_remote", "reliable")
func _barrel_gone_rpc(id: int) -> void:
	_barrel_gone(id)

func _barrel_gone(id: int) -> void:
	if id >= 0 and id < barrels.size():
		barrels[id].set_intact(false)

@rpc("authority", "call_remote", "reliable")
func _barrels_reset_rpc() -> void:
	_barrels_reset()

func _barrels_need_reset() -> bool:
	for barrel in barrels:
		if not barrel.intact or barrel.burning:
			return true
	return false

func _barrels_reset() -> void:
	for barrel in barrels:
		if not barrel.intact or barrel.burning:
			barrel.set_intact(true)

# Вибух (лише на хості рахується шкода; ефект бачать усі).
func explode(pos: Vector3, radius: float, damage: float, killer: int, hurt_players: bool) -> void:
	if not multiplayer.is_server():
		return
	_explosion_fx_rpc.rpc(pos, radius)
	_explosion_fx(pos, radius)
	for zid in zombies.keys():
		var zombie = zombies.get(zid)
		if zombie == null or not is_instance_valid(zombie) or zombie.get("alive") != true:
			continue
		var d: float = zombie.global_position.distance_to(pos)
		if d < radius:
			apply_hit(int(zid), damage * (1.0 - 0.6 * d / radius), killer, false)
	if hurt_players:
		for player in get_tree().get_nodes_in_group("players"):
			if player.get("alive") != true:
				continue
			var d: float = player.global_position.distance_to(pos)
			if d < radius * 0.75:
				player.take_damage(5.0 + 30.0 * (1.0 - d / (radius * 0.75)))
	# Ланцюгова реакція: сусідні бочки вибухають слідом.
	for i in barrels.size():
		var barrel = barrels[i]
		if barrel.intact and barrel.global_position.distance_to(pos) < radius * 0.85:
			get_tree().create_timer(randf_range(0.15, 0.35)).timeout.connect(_explode_barrel.bind(i, killer))

@rpc("authority", "call_remote", "unreliable")
func _explosion_fx_rpc(pos: Vector3, radius: float) -> void:
	_explosion_fx(pos, radius)

func _explosion_fx(pos: Vector3, radius: float) -> void:
	FX.explosion(self, pos, radius)
	if local_player != null and is_instance_valid(local_player):
		var d: float = local_player.global_position.distance_to(pos)
		if d < 35.0:
			local_player.add_shake((1.0 - d / 35.0) * clampf(radius / 6.0, 0.6, 1.4))

# ---------- Аірдропи ----------

func launch_drop() -> void:
	if not multiplayer.is_server() or drops.size() >= MAX_DROPS:
		return
	# Скидаємо неподалік від випадкового живого гравця.
	var center := Vector3.ZERO
	var alive_players := []
	for player in get_tree().get_nodes_in_group("players"):
		if player.get("alive") == true:
			alive_players.append(player)
	if alive_players.size() > 0:
		center = alive_players[randi() % alive_players.size()].global_position
	var target := Vector3.ZERO
	for attempt in 15:
		var off := Vector2.from_angle(randf() * TAU) * randf_range(12.0, 26.0)
		var x := clampf(center.x + off.x, -WorldGen.PLAY_LIMIT, WorldGen.PLAY_LIMIT)
		var z := clampf(center.z + off.y, -WorldGen.PLAY_LIMIT, WorldGen.PLAY_LIMIT)
		target = Vector3(x, 0.0, z)
		if not WorldGen.is_blocked(layout, x, z, 2.0):
			break
	target.y = WorldGen.surface_height(noise, target.x, target.z)
	var id := next_drop_id
	next_drop_id += 1
	var angle := randf() * TAU
	_drop_spawn_rpc.rpc(id, target, angle)
	_spawn_drop(id, target, angle)

@rpc("authority", "call_remote", "reliable")
func _drop_spawn_rpc(id: int, target: Vector3, angle: float) -> void:
	_spawn_drop(id, target, angle)

func _spawn_drop(id: int, target: Vector3, angle: float) -> void:
	var drop = Node3D.new()
	drop.name = "Drop_" + str(id)
	drop.set_script(AIRDROP_SCRIPT)
	drop.drop_id = id
	drop.target = target
	drop.dir = Vector3(cos(angle), 0.0, sin(angle))
	add_child(drop)
	drops[id] = drop
	if controls != null and not is_loading_map:
		controls.toast("ЛІТАК СКИДАЄ АІРДРОП!\nБіжи до червоного променя", Style.ACCENT, 4.0)

# Кожен гравець сам перевіряє, чи стоїть біля ящика, і просить хоста віддати бонус.
func _check_pickups(delta: float) -> void:
	_pickup_timer -= delta
	if _pickup_timer > 0.0:
		return
	_pickup_timer = 0.25
	if local_player == null or not is_instance_valid(local_player) or not local_player.alive:
		return
	var near_loot = null
	for cid in crates:
		var crate = crates[cid]
		if not is_instance_valid(crate):
			continue
		var tc: Vector3 = crate.crate_position() - local_player.global_position
		var close := Vector2(tc.x, tc.z).length() < CRATE_PICKUP + 0.6 and absf(tc.y) < 2.5
		if not close:
			continue
		if crate.contents.size() > 0:
			near_loot = crate
		elif not crate.claimed and not crate.opened:
			crate.claimed = true
			if multiplayer.is_server():
				_open_crate(int(cid), multiplayer.get_unique_id())
			else:
				request_crate.rpc_id(1, int(cid))
	if bag_ui != null:
		if near_loot != null:
			bag_ui.show_crate(near_loot)
		elif bag_ui.current_crate() != null:
			bag_ui.hide_crate()
	for id in drops:
		var drop = drops[id]
		if not is_instance_valid(drop) or not drop.landed or drop.claimed:
			continue
		var to: Vector3 = drop.crate_position() - local_player.global_position
		if Vector2(to.x, to.z).length() < PICKUP_DISTANCE:
			drop.claimed = true
			if multiplayer.is_server():
				_take_drop(int(id), multiplayer.get_unique_id())
			else:
				request_drop.rpc_id(1, int(id))
			break

@rpc("any_peer", "call_remote", "reliable")
func request_drop(id: int) -> void:
	if not multiplayer.is_server():
		return
	_take_drop(id, multiplayer.get_remote_sender_id())

func _roll_loot() -> String:
	var total := 0.0
	for kind in LOOT:
		total += float(LOOT[kind]["weight"])
	var r := randf() * total
	for kind in LOOT:
		r -= float(LOOT[kind]["weight"])
		if r <= 0.0:
			return kind
	return "medkit"

func _take_drop(id: int, peer_id: int) -> void:
	if not drops.has(id):
		return
	var loot := _roll_loot()
	_drop_taken_rpc.rpc(id, peer_id, loot)
	_drop_taken(id, peer_id, loot)
	var player = _player_by_peer(peer_id)
	if player == null:
		return
	match loot:
		"medkit":
			player.heal_full()
		"airstrike":
			airstrike(player.global_position, peer_id)
		_:
			if peer_id == multiplayer.get_unique_id():
				player.apply_powerup(loot)
			else:
				player.grant_powerup.rpc_id(peer_id, loot)

@rpc("authority", "call_remote", "reliable")
func _drop_taken_rpc(id: int, peer_id: int, loot: String) -> void:
	_drop_taken(id, peer_id, loot)

func _drop_taken(id: int, peer_id: int, loot: String) -> void:
	var drop = drops.get(id)
	drops.erase(id)
	if drop != null and is_instance_valid(drop):
		Sfx.play_at(self, "pickup", drop.crate_position(), 0.0, 8.0, 50.0)
		drop.open_and_free()
	var info: Dictionary = LOOT.get(loot, { "name": loot, "info": "" })
	if controls == null or is_loading_map:
		return
	if peer_id == multiplayer.get_unique_id():
		Sfx.play(self, "pickup", -2.0)
		controls.toast(str(info["name"]) + "\n" + str(info["info"]), Style.PRIMARY, 3.5)
	else:
		controls.toast(_player_name(peer_id) + " знайшов: " + str(info["name"]), Style.MUTED, 2.5)

# Авіаудар: серія вибухів по найближчих зомбі. Гравцям не шкодить.
func airstrike(center: Vector3, peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	var targets := []
	for zid in zombies:
		var zombie = zombies[zid]
		if is_instance_valid(zombie) and zombie.get("alive") == true and zombie.global_position.distance_to(center) < 32.0:
			targets.append(zombie.global_position)
	targets.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(center) < b.distance_to(center))
	targets = targets.slice(0, 9)
	while targets.size() < 6:
		var off := Vector2.from_angle(randf() * TAU) * randf_range(9.0, 20.0)
		var x := center.x + off.x
		var z := center.z + off.y
		targets.append(Vector3(x, ground_height(x, z), z))
	await get_tree().create_timer(1.2).timeout
	for p in targets:
		var pos: Vector3 = p
		explode(pos + Vector3.UP * 0.3, 6.0, 240.0, peer_id, false)
		await get_tree().create_timer(0.22).timeout

# ---------- Синхронізація HUD ----------

func _sync_wave(value: int) -> void:
	_wave_rpc.rpc(value)
	_apply_wave(value)

@rpc("authority", "call_remote", "reliable")
func _wave_rpc(value: int) -> void:
	_apply_wave(value)

func _apply_wave(value: int) -> void:
	wave = value
	if hud != null:
		hud.set_wave(value)
	# Нова хвиля — поповнюємо запасні патрони.
	if local_player != null and is_instance_valid(local_player):
		local_player.refill_reserve()

func _sync_notice(text: String) -> void:
	_notice_rpc.rpc(text)
	_apply_notice(text)

@rpc("authority", "call_remote", "reliable")
func _notice_rpc(text: String) -> void:
	_apply_notice(text)

func _apply_notice(text: String) -> void:
	if is_loading_map:
		return
	if text.begins_with("ХВИЛЯ"):
		Sfx.play(self, "wave_start", -5.0)
	elif text.begins_with("ХВИЛЮ ВІДБИТО"):
		Sfx.play(self, "wave_clear", -6.0)
	if hud == null:
		return
	if text == "":
		hud.clear_notice()
	else:
		hud.show_notice(text)

func _on_exit() -> void:
	_wave_token += 1
	Net.leave()
	var main := get_tree().get_first_node_in_group("main")
	if main != null and main.has_method("show_menu"):
		main.show_menu()
	queue_free()


# ---------- Зони, будинок у чорній зоні, скрині та ящики з лутом ----------

func _build_zones() -> void:
	zone_list.clear()
	for d in ZONE_DEFS:
		var ang: float = float(d["angle"]) + float(seed_value % 628) / 100.0
		var dist: float = WorldGen.PLAY_LIMIT * float(d["dist"])
		var pt := WorldGen.clamp_to_island(cos(ang) * dist, sin(ang) * dist, float(d["radius"]) * 0.6)
		zone_list.append({ "name": d["name"], "title": d["title"], "center": pt, "radius": float(d["radius"]) })
	for z in zone_list:
		add_child(_zone_ring(z))
	_build_zone_houses()

func _zone_ring(z: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Zone_" + str(z["name"])
	var col: Color = LOOT_TABLE.COLORS[z["name"]]
	if z["name"] == "black":
		col = Color("3a2350")
	var c: Vector2 = z["center"]
	var r: float = z["radius"]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var posts := 40
	for i in posts:
		var a := TAU * float(i) / float(posts)
		var p := c + Vector2.from_angle(a) * r
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.25, 3.2, 0.25)
		mi.mesh = bm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(p.x, ground_height(p.x, p.y) + 1.6, p.y)
		root.add_child(mi)
	return root

# Величезна будівля в центрі кожної зони. Вхід — броньовані ворота, відчиняються лише ПЕРЕПУСТКОЮ.
const ZONE_HOUSES := {
	"yellow": { "title": "СКЛАД «ЖОВТИЙ»", "w": 26.0, "d": 18.0, "h": 6.0, "wall": "6b6340", "light": "ffd23a", "pass": "Перепустка в жовту зону" },
	"red": { "title": "БУНКЕР «ЧЕРВОНИЙ»", "w": 30.0, "d": 20.0, "h": 7.0, "wall": "4a2a26", "light": "ff4433", "pass": "Перепустка в червону зону" },
	"black": { "title": "ЧОРНИЙ МАЄТОК", "w": 36.0, "d": 24.0, "h": 9.0, "wall": "2b2b30", "light": "b388ff", "pass": "Перепустка в чорну зону" },
}
const ECO := preload("res://scripts/economy.gd")
var _gates := []          # [{zone, pass, pos: Vector3, body, shape, open}]
var _gate_msg_cd := 0.0

func _build_zone_houses() -> void:
	for z in zone_list:
		if ZONE_HOUSES.has(z["name"]):
			_build_zone_house(z, ZONE_HOUSES[z["name"]])

func _build_zone_house(bz: Dictionary, cfg: Dictionary) -> void:
	var c: Vector2 = bz["center"]
	var base := ground_height(c.x, c.y)
	var house := StaticBody3D.new()
	house.name = "ZoneHouse_" + str(bz["name"])
	house.position = Vector3(c.x, base, c.y)
	add_child(house)
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(str(cfg["wall"]))
	wall.roughness = 0.95
	var floor_m := StandardMaterial3D.new()
	floor_m.albedo_color = Color("1a1714")
	var roof_m := StandardMaterial3D.new()
	roof_m.albedo_color = Color("151518")
	var W: float = cfg["w"]
	var D: float = cfg["d"]
	var H: float = cfg["h"]
	var T := 0.5
	var door := 3.0
	_mansion_box(house, Vector3(W, 0.4, D), Vector3(0, 0.0, 0), floor_m)
	_mansion_box(house, Vector3(W + 1.0, 0.5, D + 1.0), Vector3(0, H + 0.25, 0), roof_m)
	_mansion_box(house, Vector3(W, H, T), Vector3(0, H * 0.5, -D * 0.5), wall)
	_mansion_box(house, Vector3(T, H, D), Vector3(-W * 0.5, H * 0.5, 0), wall)
	_mansion_box(house, Vector3(T, H, D), Vector3(W * 0.5, H * 0.5, 0), wall)
	var side := (W - door) * 0.5
	_mansion_box(house, Vector3(side, H, T), Vector3(-(door + side) * 0.5, H * 0.5, D * 0.5), wall)
	_mansion_box(house, Vector3(side, H, T), Vector3((door + side) * 0.5, H * 0.5, D * 0.5), wall)
	_mansion_box(house, Vector3(door, H - 3.2, T), Vector3(0, 3.2 + (H - 3.2) * 0.5, D * 0.5), wall)
	# внутрішні перегородки з проходами — кімнати
	_mansion_box(house, Vector3(W * 0.35, H, T), Vector3(-W * 0.325, H * 0.5, -1.0), wall)
	_mansion_box(house, Vector3(W * 0.35, H, T), Vector3(W * 0.325, H * 0.5, -1.0), wall)
	_mansion_box(house, Vector3(T, H, D * 0.4), Vector3(-W * 0.18, H * 0.5, -D * 0.3), wall)
	_mansion_box(house, Vector3(T, H, D * 0.4), Vector3(W * 0.18, H * 0.5, -D * 0.3), wall)
	# укриття-ящики всередині
	for i in 4:
		var sx := (-0.3 + 0.2 * float(i)) * W
		_mansion_box(house, Vector3(1.4, 1.2, 1.4), Vector3(sx, 0.8, D * 0.22), floor_m)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(str(cfg["light"]))
	lamp.light_energy = 2.0
	lamp.omni_range = maxf(W, D) * 0.7
	lamp.position = Vector3(0, H - 1.0, 0)
	house.add_child(lamp)
	var sign_lbl := Label3D.new()
	sign_lbl.text = str(cfg["title"])
	sign_lbl.font_size = 96
	sign_lbl.outline_size = 16
	sign_lbl.modulate = Color(str(cfg["light"]))
	sign_lbl.position = Vector3(0, H + 1.6, D * 0.5)
	house.add_child(sign_lbl)
	# Броньовані ворота
	var gate := StaticBody3D.new()
	gate.position = Vector3(0, 1.6, D * 0.5 + 0.05)
	house.add_child(gate)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("3c3f44")
	gm.metallic = 0.8
	gm.roughness = 0.4
	var gmi := MeshInstance3D.new()
	var gbm := BoxMesh.new()
	gbm.size = Vector3(door, 3.2, 0.25)
	gmi.mesh = gbm
	gmi.material_override = gm
	gate.add_child(gmi)
	var gcs := CollisionShape3D.new()
	var gsh := BoxShape3D.new()
	gsh.size = gbm.size
	gcs.shape = gsh
	gate.add_child(gcs)
	var glamp := OmniLight3D.new()
	glamp.light_color = Color(1, 0.15, 0.1)
	glamp.light_energy = 1.5
	glamp.omni_range = 4.0
	glamp.position = Vector3(0, 1.9, 0.4)
	gate.add_child(glamp)
	var glbl := Label3D.new()
	glbl.text = "ВХІД ЗА ПЕРЕПУСТКОЮ"
	glbl.font_size = 40
	glbl.outline_size = 10
	glbl.position = Vector3(0, 0.4, 0.2)
	gate.add_child(glbl)
	_gates.append({ "zone": bz["name"], "pass": cfg["pass"], "pos": house.position + Vector3(0, 0, D * 0.5 + 1.2),
		"body": gate, "shape": gcs, "light": glamp, "label": glbl, "open": false })
	bz["house_pos"] = house.position
	bz["house_r"] = maxf(W, D) * 0.6 + 4.0
	var slots := []
	for fx in [-0.38, -0.12, 0.12, 0.38]:
		slots.append(Vector3(fx * W, 0.2, -D * 0.4))
	for fx in [-0.4, 0.4]:
		slots.append(Vector3(fx * W, 0.2, D * 0.3))
	slots.append(Vector3(0, 0.2, -D * 0.44))
	if bz["name"] == "black":
		slots.append(Vector3(-0.25 * W, 0.2, 0.1 * D))
		slots.append(Vector3(0.25 * W, 0.2, 0.1 * D))
	bz["house_slots"] = slots

# Ворота відчиняються лише для гравця з перепусткою (і лише на його екрані).
func _check_gates(delta: float) -> void:
	_gate_msg_cd = maxf(0.0, _gate_msg_cd - delta)
	var lp: Vector3 = local_player.global_position
	for g in _gates:
		if bool(g["open"]):
			continue
		var gp: Vector3 = g["pos"]
		if Vector2(lp.x - gp.x, lp.z - gp.z).length() > 3.2:
			continue
		var pass_name: String = g["pass"]
		if ECO.gear_count(pass_name) > 0:
			ECO.add_gear(pass_name, -1)
			_set_gate(g, true)
			controls.toast("ПЕРЕПУСТКУ ВИКОРИСТАНО\nВорота відчинено. Всередині — найкращий лут!", Style.PRIMARY, 4.0)
		elif _gate_msg_cd <= 0.0:
			_gate_msg_cd = 4.0
			controls.toast("ЗАЧИНЕНО\nПотрібна: " + pass_name + " (є на РИНКУ)", Style.DANGER, 3.0)

func _set_gate(g: Dictionary, open: bool) -> void:
	g["open"] = open
	(g["shape"] as CollisionShape3D).set_deferred("disabled", open)
	var body: Node3D = g["body"]
	var tw := create_tween()
	tw.tween_property(body, "position:y", 1.6 + (3.3 if open else 0.0), 1.2).set_trans(Tween.TRANS_SINE)
	(g["light"] as OmniLight3D).light_color = Color(0.2, 1, 0.3) if open else Color(1, 0.15, 0.1)
	(g["label"] as Label3D).text = "ВІДЧИНЕНО" if open else "ВХІД ЗА ПЕРЕПУСТКОЮ"

func _close_all_gates() -> void:
	for g in _gates:
		if bool(g["open"]):
			_set_gate(g, false)

func _mansion_box(body: StaticBody3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	body.add_child(cs)

# Однакові на всіх гравцях (з одного seed), тому їх не треба пересилати мережею.
func _build_crates() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 17
	var id := 1
	# Скрині в будинках (в одній з кімнат кожного будинку)
	for i in house_spawns.size():
		if i % 3 != 1:
			continue
		if rng.randf() > 0.75:
			continue
		var sp: Vector3 = house_spawns[i]
		_add_crate(id, sp + Vector3(rng.randf_range(-0.6, 0.6), -0.1, rng.randf_range(-0.6, 0.6)), "house", false)
		id += 1
	# Ящики в зонах
	for z in zone_list:
		var zname: String = z["name"]
		var c: Vector2 = z["center"]
		var rad: float = z["radius"]
		var count := 0
		for d in ZONE_DEFS:
			if d["name"] == zname:
				count = int(d["crates"])
		var placed := 0
		var tries := count * 10
		while placed < count and tries > 0:
			tries -= 1
			var pt := c + Vector2.from_angle(rng.randf() * TAU) * (sqrt(rng.randf()) * rad * 0.85)
			if z.has("house_r") and pt.distance_to(c) < float(z["house_r"]):
				continue
			if WorldGen.is_blocked(layout, pt.x, pt.y, 1.0):
				continue
			_add_crate(id, Vector3(pt.x, ground_height(pt.x, pt.y), pt.y), zname, false)
			id += 1
			placed += 1
		if z.has("house_slots"):
			var hp: Vector3 = z["house_pos"]
			for slot in z["house_slots"]:
				_add_crate(id, hp + (slot as Vector3), zname, false)
				id += 1

func _add_crate(id: int, pos: Vector3, tier: String, temporary: bool) -> void:
	var crate := Node3D.new()
	crate.name = "Crate_" + str(id)
	crate.set_script(CRATE_SCRIPT)
	crate.crate_id = id
	crate.tier = tier
	crate.temporary = temporary
	crate.position = pos
	add_child(crate)
	crates[id] = crate

func _spawn_temp_crate(pos: Vector3, tier: String) -> void:
	if not multiplayer.is_server():
		return
	var id := _next_temp_crate
	_next_temp_crate += 1
	var p := Vector3(pos.x, ground_height(pos.x, pos.z), pos.z)
	_add_crate(id, p, tier, true)
	if multiplayer.get_peers().size() > 0:
		_temp_crate_rpc.rpc(id, p, tier)

@rpc("authority", "call_remote", "reliable")
func _temp_crate_rpc(id: int, pos: Vector3, tier: String) -> void:
	_add_crate(id, pos, tier, true)

@rpc("any_peer", "call_remote", "reliable")
func request_crate(id: int) -> void:
	if not multiplayer.is_server():
		return
	_open_crate(id, multiplayer.get_remote_sender_id())

func _open_crate(id: int, peer_id: int) -> void:
	var crate = crates.get(id)
	if crate == null or not is_instance_valid(crate) or crate.opened:
		return
	var player = _player_by_peer(peer_id)
	if player != null and crate.crate_position().distance_to(player.global_position) > 6.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var items: Array = LOOT_TABLE.roll_many(str(crate.tier), rng)
	if multiplayer.get_peers().size() > 0:
		_crate_opened_rpc.rpc(id, peer_id, items)
	_crate_opened(id, peer_id, items)
	if not bool(crate.temporary):
		get_tree().create_timer(CRATE_RESPAWN).timeout.connect(_respawn_crate.bind(id))

func _respawn_crate(id: int) -> void:
	if multiplayer.get_peers().size() > 0:
		_crate_reset_rpc.rpc(id)
	_crate_reset(id)

@rpc("authority", "call_remote", "reliable")
func _crate_reset_rpc(id: int) -> void:
	_crate_reset(id)

func _crate_reset(id: int) -> void:
	var crate = crates.get(id)
	if crate != null and is_instance_valid(crate):
		crate.contents = []
		crate.set_opened(false)
		if bag_ui != null and bag_ui.current_crate() == crate:
			bag_ui.hide_crate()

@rpc("authority", "call_remote", "reliable")
func _crate_opened_rpc(id: int, peer_id: int, items: Array) -> void:
	_crate_opened(id, peer_id, items)

func _crate_opened(id: int, peer_id: int, items: Array) -> void:
	var crate = crates.get(id)
	if crate == null or not is_instance_valid(crate):
		return
	crate.set_opened(true)
	Sfx.play_at(self, "pickup", crate.crate_position(), 0.0, 8.0, 40.0)
	if peer_id != multiplayer.get_unique_id():
		if bool(crate.temporary):
			crates.erase(id)
			get_tree().create_timer(1.2).timeout.connect(crate.queue_free)
		return
	crate.contents = items.duplicate(true)
	crate.set_opened(true)
	if bool(crate.temporary):
		# незабраний лут із зомбі зникає через 2 хвилини
		get_tree().create_timer(120.0).timeout.connect(_expire_crate.bind(id))

func _expire_crate(id: int) -> void:
	var crate = crates.get(id)
	if crate == null or not is_instance_valid(crate):
		return
	crates.erase(id)
	if bag_ui != null and bag_ui.current_crate() == crate:
		bag_ui.hide_crate()
	crate.queue_free()

# ---------- Сумка ----------

func take_from_crate(crate, index: int, refresh := true) -> void:
	if crate == null or not is_instance_valid(crate) or index < 0 or index >= crate.contents.size():
		return
	if bag.size() >= BAG_MAX:
		if controls != null:
			controls.toast("Сумка повна! (" + str(BAG_MAX) + "/" + str(BAG_MAX) + ")\nЙди на базу евакуюватись", Style.DANGER, 2.5)
		return
	var item: Dictionary = crate.contents[index]
	crate.contents.remove_at(index)
	bag.append(item)
	if controls != null:
		var gold := str(item.get("cur", "")) == "gold"
		controls.toast(("★ РІДКІСНА ЗНАХІДКА! ★\n" if gold else "У сумку: ") + str(item["name"]) + " — " + LOOT_TABLE.price_text(item), Style.ACCENT if gold else Style.PRIMARY, 2.5)
		if bag.size() >= BAG_MAX:
			controls.toast("Сумка повна! Повертайся на БАЗУ в ЗОНУ ВИХОДУ", Style.ACCENT, 4.0)
	if refresh:
		after_take(crate)

func after_take(crate) -> void:
	if crate != null and is_instance_valid(crate) and crate.contents.is_empty():
		crate.set_opened(true)
		if bool(crate.temporary):
			for k in crates.keys():
				if crates[k] == crate:
					crates.erase(k)
			if bag_ui != null:
				bag_ui.hide_crate()
			crate.queue_free()
	if bag_ui != null:
		bag_ui.refresh()

func drop_from_bag(index: int) -> void:
	if index < 0 or index >= bag.size() or local_player == null or not is_instance_valid(local_player):
		return
	var item: Dictionary = bag[index]
	bag.remove_at(index)
	# Викинуте лягає на землю поруч — можна підняти назад (бачиш лише ти).
	var fwd: Vector3 = -local_player.global_transform.basis.z
	fwd.y = 0.0
	var p: Vector3 = local_player.global_position + fwd.normalized() * 1.4 + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
	p.y = ground_height(p.x, p.z)
	var id := _next_local_crate
	_next_local_crate -= 1
	_add_crate(id, p, "drop", true)
	var c = crates[id]
	c.local_only = true
	c.contents = [item]
	c.set_opened(true)
	get_tree().create_timer(180.0).timeout.connect(_expire_crate.bind(id))
	if bag_ui != null:
		bag_ui.refresh()

func _on_local_died() -> void:
	_close_all_gates() # загинув — перепустку треба нову
	if bag.is_empty():
		return
	bag.clear()
	if bag_ui != null:
		bag_ui.refresh()
	if controls != null:
		controls.toast("Тебе вбили — сумку втрачено!", Style.DANGER, 4.0)

# ---------- База і евакуація ----------

func _init_base() -> void:
	var map = get_node_or_null("Map")
	if map != null and map.has_method("player_spawn"):
		var custom = map.player_spawn(1)
		if custom != null:
			base_center = custom
	base_center.y = ground_height(base_center.x, base_center.z)
	var ex := base_center + Vector3(10.0, 0.0, 0.0)
	for a in 8:
		var t := base_center + Vector3(cos(a * TAU / 8.0), 0.0, sin(a * TAU / 8.0)) * 10.0
		if not WorldGen.is_blocked(layout, t.x, t.z, 2.5):
			ex = t
			break
	ex.y = ground_height(ex.x, ex.z)
	exit_pos = ex
	_build_base()

func in_base(pos: Vector3, extra := 0.0) -> bool:
	return Vector2(pos.x - base_center.x, pos.z - base_center.z).length() < BASE_RADIUS + extra

func base_spawn() -> Vector3:
	var p := base_center + Vector3(randf_range(-5.0, 5.0), 0.0, randf_range(-5.0, 5.0))
	p.y = ground_height(p.x, p.z) + 2.0
	return p

func _build_base() -> void:
	var root := Node3D.new()
	root.name = "Base"
	add_child(root)
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.3, 0.95, 0.5, 0.6)
	green.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color("8a7a55")
	sand.roughness = 1.0
	# межа бази: зелені стовпчики + мішки з піском
	for i in 48:
		var a := TAU * float(i) / 48.0
		var p := Vector3(cos(a), 0.0, sin(a)) * BASE_RADIUS + base_center
		p.y = ground_height(p.x, p.z)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		if i % 2 == 0:
			bm.size = Vector3(0.2, 2.6, 0.2)
			mi.material_override = green
			mi.position = p + Vector3(0, 1.3, 0)
		else:
			bm.size = Vector3(2.4, 0.7, 0.9)
			mi.material_override = sand
			mi.position = p + Vector3(0, 0.35, 0)
			mi.rotation.y = -a + PI * 0.5
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	var lbl := Label3D.new()
	lbl.text = "БАЗА — БЕЗПЕЧНО"
	lbl.font_size = 80
	lbl.outline_size = 14
	lbl.modulate = Color("4ce58a")
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = base_center + Vector3(0, 6.0, 0)
	root.add_child(lbl)
	# зона виходу
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = EXIT_RADIUS
	cyl.bottom_radius = EXIT_RADIUS
	cyl.height = 0.12
	pad.mesh = cyl
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.3, 1.0, 0.55, 0.55)
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.emission_enabled = true
	pm.emission = Color("4ce58a")
	pm.emission_energy_multiplier = 1.5
	pad.material_override = pm
	pad.position = exit_pos + Vector3(0, 0.08, 0)
	root.add_child(pad)
	var beam := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.25
	bc.bottom_radius = 0.25
	bc.height = 12.0
	beam.mesh = bc
	beam.material_override = green
	beam.position = exit_pos + Vector3(0, 6.0, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	var light := OmniLight3D.new()
	light.light_color = Color("4ce58a")
	light.light_energy = 2.0
	light.omni_range = 8.0
	light.position = exit_pos + Vector3(0, 2.0, 0)
	root.add_child(light)
	var el := Label3D.new()
	el.text = "ЗОНА ВИХОДУ"
	el.font_size = 64
	el.outline_size = 12
	el.modulate = Color("ffffff")
	el.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	el.position = exit_pos + Vector3(0, 3.2, 0)
	root.add_child(el)

func _check_exit(delta: float) -> void:
	if _evacuating or local_player == null or not is_instance_valid(local_player) or not local_player.alive or hud == null:
		return
	var d := Vector2(local_player.global_position.x - exit_pos.x, local_player.global_position.z - exit_pos.z).length()
	if d > EXIT_RADIUS or local_player.get("vehicle") != null:
		if _exit_timer > 0.0:
			_exit_timer = 0.0
			hud.clear_notice()
		return
	_exit_timer += delta
	var left := ceili(EXIT_TIME - _exit_timer)
	hud.show_notice("ЕВАКУАЦІЯ... " + str(maxi(left, 0)) + "\nСумка: " + str(bag.size()) + "/" + str(BAG_MAX))
	if _exit_timer >= EXIT_TIME:
		_evacuate()

func _evacuate() -> void:
	_evacuating = true
	var silver := 0
	var gold := 0
	for item in bag:
		Account.add_item(item)
		if str(item.get("cur", "")) == "gold":
			gold += int(item.get("price", 0))
		else:
			silver += int(item.get("price", 0))
	var n := bag.size()
	bag.clear()
	Account.save_now()
	hud.show_notice("ЕВАКУЙОВАНО!\n" + str(n) + " предм. в інвентарі")
	if controls != null:
		controls.toast("Вартість: " + str(silver) + " срібних" + ((" + " + str(gold) + " золотих") if gold > 0 else ""), Style.ACCENT, 3.0)
	await get_tree().create_timer(1.6).timeout
	_on_exit()

func _check_zone_enter() -> void:
	if local_player == null or not is_instance_valid(local_player) or controls == null or is_loading_map:
		return
	var p := Vector2(local_player.global_position.x, local_player.global_position.z)
	var now := ""
	for z in zone_list:
		if p.distance_to(z["center"]) < float(z["radius"]):
			now = z["name"]
			if _current_zone != now:
				controls.toast("ТИ ВХОДИШ У " + str(z["title"]) + "!", Style.DANGER, 3.0)
	_current_zone = now


# Гравець вийшов (або помер і пішов у меню) — прибираємо його тіло.
func _remove_left_player(peer_id: int) -> void:
	var p = _player_by_peer(peer_id)
	if p != null and is_instance_valid(p) and p != local_player:
		p.queue_free()
