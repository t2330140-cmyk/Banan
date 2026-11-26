extends Control

# Радар: вигляд острова згори (як на згенерованому знімку) — берег, дороги, гравець, зомбі, мітка.
const MAP_HALF := 700.0 * WorldGen.MAP_SCALE
const ZOMBIE_RADAR_RANGE := 60.0 # метрів
const MINI_SIZE := Vector2(224.0, 224.0)
const FULL_SIZE := Vector2(620.0, 620.0)
var game_ref: Node = null
var waypoint := Vector3.ZERO
var has_waypoint := false
var expanded := false
var _panel_rect := Rect2()
# ОПТИМІЗАЦІЯ: острів, дороги й берег (сотні ліній) малюються ОДИН раз — лише коли
# радар змінює розмір. 10 разів на секунду оновлюється тільки прозорий шар з позначками.
var _overlay: Control = null
static var _style: StyleBoxFlat = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = MINI_SIZE
	_overlay = Control.new()
	_overlay.name = "Markers"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_markers)
	resized.connect(queue_redraw)
	set_process(true)

var _redraw_timer := 0.0
var _drawn_foliage := -1
func _process(delta: float) -> void:
	# Дерева з'являються, коли світ побудовано, — тоді один раз перемальовуємо карту.
	if WorldGen.foliage_version != _drawn_foliage:
		_drawn_foliage = WorldGen.foliage_version
		queue_redraw()
	_redraw_timer -= delta
	if _redraw_timer <= 0.0:
		_redraw_timer = 0.1
		_overlay.queue_redraw()

# Сухі світлі галявини на острові (світові координати, як на знімку).
const DRY_PATCHES := [
	[Vector2(-400.0, -40.0), 70.0], [Vector2(-215.0, -305.0), 60.0], [Vector2(-70.0, -170.0), 75.0],
	[Vector2(130.0, -340.0), 65.0], [Vector2(290.0, -170.0), 55.0], [Vector2(390.0, -120.0), 45.0],
	[Vector2(20.0, 0.0), 80.0], [Vector2(220.0, 40.0), 60.0], [Vector2(-360.0, -330.0), 45.0],
	[Vector2(380.0, 330.0), 55.0], [Vector2(170.0, 230.0), 50.0], [Vector2(-470.0, 150.0), 40.0],
]

func _draw() -> void:
	var panel_size := size
	_panel_rect = Rect2(Vector2.ZERO, panel_size)
	# Рамка і глибоке море.
	draw_style_box(_panel_style(), _panel_rect)
	var inner := _panel_rect.grow(-8.0)
	draw_rect(inner, Color("0e3a57"), true)
	var k := inner.size.x / (MAP_HALF * 2.0)
	# Контур острова з word_gen.gd (той самий, що й 3D-берег).
	var poly := PackedVector2Array()
	for p in WorldGen.ISLAND_POLY:
		var wp: Vector2 = p
		poly.append(_world_to_panel(Vector3(wp.x, 0.0, wp.y), inner))
	var ring := poly.duplicate()
	ring.append(poly[0])
	# Мілина і прибій навколо берега.
	draw_polyline(ring, Color(0.16, 0.42, 0.55, 0.55), maxf(30.0 * k, 4.0), true)
	draw_polyline(ring, Color(0.32, 0.6, 0.7, 0.6), maxf(14.0 * k, 2.5), true)
	draw_polyline(ring, Color(0.85, 0.93, 0.95, 0.75), maxf(5.0 * k, 1.2), true)
	# Суша: трава.
	draw_colored_polygon(poly, Color("6b7a3a"))
	# Сухі галявини.
	for patch in DRY_PATCHES:
		var c: Vector2 = patch[0] * WorldGen.MAP_SCALE
		var r: float = patch[1] * WorldGen.MAP_SCALE
		var pc := _world_to_panel(Vector3(c.x, 0.0, c.y), inner)
		for layer in range(4):
			var f := 1.0 - float(layer) * 0.22
			draw_circle(pc, r * k * f, Color(0.74, 0.65, 0.42, 0.09))
	# Пагорби — м'які горизонталі, що повторюють берег усередині острова.
	var count := poly.size()
	var right_i := 0
	for i in count:
		if poly[i].x > poly[right_i].x:
			right_i = i
	var t_r := (poly[(right_i + 1) % count] - poly[(right_i - 1 + count) % count]).normalized()
	var orient := -1.0 if Vector2(-t_r.y, t_r.x).x > 0.0 else 1.0
	for level in range(1, 3):
		var offset := float(level) * 32.0 * k
		var contour := PackedVector2Array()
		for i in count:
			var t := (poly[(i + 4) % count] - poly[(i - 4 + count) % count]).normalized()
			contour.append(poly[i] + Vector2(-t.y, t.x) * orient * offset)
		contour.append(contour[0])
		draw_polyline(contour, Color(0.3, 0.36, 0.18, 0.24), 1.0, true)
	# Скелястий берег і піщана смуга.
	draw_polyline(ring, Color("4b4a40"), maxf(9.0 * k, 2.2), true)
	draw_polyline(ring, Color("c8b07a"), maxf(3.5 * k, 1.0), true)
	# Ліси, гаї й кущі — ті самі дерева, що стоять у світі.
	_draw_foliage(inner, k)
	# Дороги: темний край, сірий асфальт, круглі стики.
	var edge_w := 7.0 if expanded else 3.6
	var core_w := 4.2 if expanded else 2.0
	for segment in WorldGen.ROADS:
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		var pa := _world_to_panel(Vector3(a.x, 0, a.y), inner)
		var pb := _world_to_panel(Vector3(b.x, 0, b.y), inner)
		draw_line(pa, pb, Color("2a2c2c"), edge_w, true)
		draw_circle(pa, edge_w * 0.5, Color("2a2c2c"))
		draw_circle(pb, edge_w * 0.5, Color("2a2c2c"))
	for segment in WorldGen.ROADS:
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		var pa := _world_to_panel(Vector3(a.x, 0, a.y), inner)
		var pb := _world_to_panel(Vector3(b.x, 0, b.y), inner)
		draw_line(pa, pb, Color("7d7f7b"), core_w, true)
		draw_circle(pa, core_w * 0.5, Color("7d7f7b"))
		draw_circle(pb, core_w * 0.5, Color("7d7f7b"))

# Кольори крон на радарі: ялина, сосна, дуб, береза, клен, осінній клен.
const TREE_COLORS := [
	Color("24482a"), Color("34532e"), Color("426e26"), Color("8cab4a"), Color("528329"), Color("b8803a"),
]
const BUSH_COLOR := Color("3d6528")

func _draw_foliage(inner: Rect2, k: float) -> void:
	var list: Array = WorldGen.foliage_map
	if list.is_empty():
		return
	var min_r := 1.6 if expanded else 1.1
	var shadow := Color(0.04, 0.09, 0.03, 0.55)
	var off := Vector2(0.8, 0.9) if expanded else Vector2(0.5, 0.55)
	# Тінь під кронами — ліс виглядає об'ємним.
	for item in list:
		var kind: int = item[1]
		if kind >= 10:
			continue
		var wp: Vector2 = item[0]
		var r := maxf(float(item[2]) * k * 1.1, min_r)
		draw_circle(_map_point(wp, inner) + off, r, shadow)
	for item in list:
		var kind: int = item[1]
		var wp: Vector2 = item[0]
		var p := _map_point(wp, inner)
		if kind >= 10:
			# Кущі видно лише на великій карті.
			if expanded:
				draw_circle(p, maxf(float(item[2]) * k, 0.9), BUSH_COLOR)
			continue
		var r := maxf(float(item[2]) * k * 1.1, min_r)
		var col: Color = TREE_COLORS[kind]
		if expanded and kind <= 1:
			# Хвойні — гостра зірочка-крона.
			var star := PackedVector2Array()
			var rot := wp.x * 0.37
			for i in 14:
				var a := rot + TAU * float(i) / 14.0
				var rr := r * 1.2 if i % 2 == 0 else r * 0.62
				star.append(p + Vector2(cos(a), sin(a)) * rr)
			draw_colored_polygon(star, col)
			draw_circle(p, r * 0.3, col.lightened(0.2))
		else:
			draw_circle(p, r, col)
			if expanded:
				# Світла верхівка крони.
				draw_circle(p - Vector2(r, r) * 0.28, r * 0.48, col.lightened(0.22))

func _map_point(wp: Vector2, rect: Rect2) -> Vector2:
	return _world_to_panel(Vector3(wp.x, 0.0, wp.y), rect)

# Динамічний шар: мітка, зомбі, гравець, підписи (малюється на _overlay).
func _draw_markers() -> void:
	var o := _overlay
	var panel_size := size
	var inner := Rect2(Vector2.ZERO, panel_size).grow(-8.0)
	# Небезпечні зони (жовта, червона, чорна).
	if game_ref != null and is_instance_valid(game_ref) and game_ref.get("zone_list") != null:
		for z in game_ref.zone_list:
			var c2: Vector2 = z["center"]
			var cp := _world_to_panel(Vector3(c2.x, 0.0, c2.y), inner)
			var ep := _world_to_panel(Vector3(c2.x + float(z["radius"]), 0.0, c2.y), inner)
			var rr := maxf(cp.distance_to(ep), 3.0)
			var zc := Color("ffd23a")
			if z["name"] == "red":
				zc = Color("e8402f")
			elif z["name"] == "black":
				zc = Color("111114")
			o.draw_circle(cp, rr, Color(zc.r, zc.g, zc.b, 0.38))
			o.draw_arc(cp, rr, 0, TAU, 40, Color(zc.r, zc.g, zc.b, 0.95) if z["name"] != "black" else Color("b388ff"), 2.0)
			if expanded:
				o.draw_string(ThemeDB.fallback_font, cp + Vector2(-rr, -rr - 4), str(z["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	# База (безпечна) і зона виходу.
	if game_ref != null and is_instance_valid(game_ref) and game_ref.get("base_center") != null:
		var bc: Vector3 = game_ref.base_center
		var bp := _world_to_panel(bc, inner)
		var be := _world_to_panel(bc + Vector3(float(game_ref.BASE_RADIUS), 0, 0), inner)
		var br := maxf(bp.distance_to(be), 4.0)
		o.draw_circle(bp, br, Color(0.3, 0.9, 0.5, 0.3))
		o.draw_arc(bp, br, 0, TAU, 32, Color("4ce58a"), 2.0)
		var xp := _world_to_panel(game_ref.exit_pos, inner)
		o.draw_circle(xp, 4.0 if not expanded else 6.0, Color.WHITE)
		if expanded:
			o.draw_string(ThemeDB.fallback_font, bp + Vector2(-br, -br - 4), "БАЗА / ВИХІД", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("4ce58a"))
	# Waypoint marker.
	if has_waypoint:
		var wp := _world_to_panel(waypoint, inner)
		o.draw_circle(wp, 7.0 if expanded else 5.0, Color("ffd34e"))
		o.draw_arc(wp, 11.0 if expanded else 8.0, 0, TAU, 32, Color("fff1a6"), 2.0)
	# Zombies as red dots.
	# Радар бачить зомбі лише поблизу гравця.
	var me = game_ref.get("local_player") if game_ref != null and is_instance_valid(game_ref) else null
	if me != null and is_instance_valid(me) and game_ref.get("zombies") != null:
		for zombie in game_ref.zombies.values():
			if is_instance_valid(zombie) and zombie is Node3D and zombie.global_position.distance_to(me.global_position) <= ZOMBIE_RADAR_RANGE:
				o.draw_circle(_world_to_panel(zombie.global_position, inner), 3.5 if expanded else 2.5, Color("ef514b"))
	# Player marker and heading.
	if game_ref != null and is_instance_valid(game_ref):
		var player = game_ref.get("local_player")
		if player != null and is_instance_valid(player):
			var pp := _world_to_panel(player.global_position, inner)
			o.draw_circle(pp, 6.5 if expanded else 5.0, Color("66e5ff"))
			o.draw_arc(pp, 9.0 if expanded else 7.0, 0, TAU, 24, Color.WHITE, 1.5)
	# Header/footer labels.
	var font := ThemeDB.fallback_font
	var fs := 15 if expanded else 12
	o.draw_string(font, Vector2(14, 22), "РАДАР ОСТРОВА", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if has_waypoint and game_ref != null and is_instance_valid(game_ref):
		var player = game_ref.get("local_player")
		if player != null and is_instance_valid(player):
			var dist := int(Vector2(player.global_position.x - waypoint.x, player.global_position.z - waypoint.z).length())
			o.draw_string(font, Vector2(14, panel_size.y - 13), "МІТКА • %d м" % dist, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 1, Color("ffe18a"))
	elif expanded:
		o.draw_string(font, Vector2(14, panel_size.y - 13), "НАТИСНИ, ЩОБ ПОСТАВИТИ МІТКУ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2, Color("d5e2e4"))
	else:
		o.draw_string(font, Vector2(14, panel_size.y - 13), "НАТИСНИ — ВЕЛИКА КАРТА", HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2, Color("d5e2e4"))
	# Хрестик, щоб закрити велику карту.
	if expanded:
		var cr := _close_rect()
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.75, 0.2, 0.18, 0.92)
		box.border_color = Color.WHITE
		box.set_border_width_all(2)
		box.set_corner_radius_all(10)
		o.draw_style_box(box, cr)
		var m := cr.grow(-17.0)
		o.draw_line(m.position, m.end, Color.WHITE, 5.0, true)
		o.draw_line(Vector2(m.end.x, m.position.y), Vector2(m.position.x, m.end.y), Color.WHITE, 5.0, true)

func _panel_style() -> StyleBoxFlat:
	if _style != null:
		return _style
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.055, 0.065, 0.94)
	style.border_color = Color("9caa9d")
	style.set_border_width_all(3)
	style.set_corner_radius_all(9)
	_style = style
	return style

func _world_to_panel(pos: Vector3, rect: Rect2) -> Vector2:
	return Vector2(rect.position.x + (pos.x / (MAP_HALF * 2.0) + 0.5) * rect.size.x, rect.position.y + (pos.z / (MAP_HALF * 2.0) + 0.5) * rect.size.y)

func _panel_to_world(point: Vector2, rect: Rect2) -> Vector3:
	return Vector3(((point.x - rect.position.x) / rect.size.x - 0.5) * MAP_HALF * 2.0, 0.0, ((point.y - rect.position.y) / rect.size.y - 0.5) * MAP_HALF * 2.0)

const MINI_TOP := 20.0
const CLOSE_SIZE := 56.0
var _last_tap_ms := -1000

# Хрестик у кутку великої карти.
func _close_rect() -> Rect2:
	return Rect2(size.x - CLOSE_SIZE - 12.0, 12.0, CLOSE_SIZE, CLOSE_SIZE)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_tap(event.position)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and has_waypoint:
			has_waypoint = false
			accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		_tap(event.position)
		accept_event()

# Мала карта — це кнопка: дотик відкриває велику. На великій дотик ставить мітку, хрестик закриває.
func _tap(pos: Vector2) -> void:
	# Один дотик може прийти двічі (дотик + імітована мишка) — другий пропускаємо.
	var now := Time.get_ticks_msec()
	if now - _last_tap_ms < 250:
		return
	_last_tap_ms = now
	if not expanded:
		toggle_expanded()
	elif _close_rect().grow(6.0).has_point(pos):
		toggle_expanded()
	else:
		waypoint = _panel_to_world(pos, Rect2(Vector2.ZERO, size).grow(-8.0))
		has_waypoint = true

func toggle_expanded() -> void:
	expanded = not expanded
	if expanded:
		var vp_size := get_viewport_rect().size
		var target_size := Vector2(
			minf(FULL_SIZE.x, vp_size.x - 32.0),
			minf(FULL_SIZE.y, vp_size.y - 32.0)
		)
		var side := minf(target_size.x, target_size.y)
		var final_size := Vector2(side, side)

		anchor_left = 0.5
		anchor_top = 0.5
		anchor_right = 0.5
		anchor_bottom = 0.5

		custom_minimum_size = final_size
		size = final_size
		offset_left = -final_size.x * 0.5
		offset_top = -final_size.y * 0.5
		offset_right = final_size.x * 0.5
		offset_bottom = final_size.y * 0.5
		z_index = 50
	else:
		anchor_left = 1.0
		anchor_top = 0.0
		anchor_right = 1.0
		anchor_bottom = 0.0

		custom_minimum_size = MINI_SIZE
		size = MINI_SIZE
		offset_left = -244.0
		offset_top = MINI_TOP
		offset_right = -20.0
		offset_bottom = MINI_TOP + MINI_SIZE.y
		z_index = 5
	queue_redraw()
	if _overlay != null:
		_overlay.queue_redraw()
