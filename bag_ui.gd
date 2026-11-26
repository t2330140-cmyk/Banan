extends Control

# Сумка гравця під час рейду (до 10 предметів) + вікно вибору луту з ящика.
# Предмети з сумки потрапляють в інвентар у меню лише після евакуації з бази.

const Loot := preload("res://scripts/loot.gd")

var game = null
var _bag_panel: PanelContainer
var _bag_list: VBoxContainer
var _bag_title: Label
var _loot_panel: PanelContainer
var _loot_list: VBoxContainer
var _loot_title: Label
var _crate = null
var bag_button: Button

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_panel = _make_panel(Vector2(-440, -250), Vector2(-20, 250))
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	_bag_panel.add_child(bv)
	_bag_title = Ui.label("СУМКА", 22, Style.ACCENT)
	bv.add_child(_bag_title)
	var bs := ScrollContainer.new()
	bs.custom_minimum_size = Vector2(380, 330)
	bv.add_child(bs)
	_bag_list = VBoxContainer.new()
	_bag_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bs.add_child(_bag_list)
	var hint := Ui.label("Повна сумка? Біжи на БАЗУ в ЗОНУ ВИХОДУ.\nЗагинеш — сумку втратиш!", 13, Style.MUTED)
	bv.add_child(hint)
	var close := Ui.button("ЗАКРИТИ")
	close.pressed.connect(func(): _bag_panel.visible = false)
	bv.add_child(close)
	_bag_panel.visible = false

	_loot_panel = _make_panel(Vector2(20, -230), Vector2(420, 230))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	_loot_panel.add_child(lv)
	_loot_title = Ui.label("ЯЩИК", 22, Style.PRIMARY)
	lv.add_child(_loot_title)
	var ls := ScrollContainer.new()
	ls.custom_minimum_size = Vector2(380, 280)
	lv.add_child(ls)
	_loot_list = VBoxContainer.new()
	_loot_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ls.add_child(_loot_list)
	var all := Ui.button("ВЗЯТИ ВСЕ", true)
	all.pressed.connect(_take_all)
	lv.add_child(all)
	_loot_panel.visible = false

	bag_button = Ui.button("СУМКА 0/10")
	bag_button.custom_minimum_size = Vector2(170, 56)
	add_child(bag_button)
	bag_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bag_button.offset_left = 85
	bag_button.offset_right = 255
	bag_button.offset_top = 14
	bag_button.offset_bottom = 70
	bag_button.pressed.connect(toggle_bag)

func _make_panel(tl: Vector2, br: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.stylebox(Color(Style.PANEL, 0.94), Style.RADIUS, Style.BORDER, 1))
	add_child(p)
	var right := tl.x < 0
	p.anchor_left = 1.0 if right else 0.0
	p.anchor_right = p.anchor_left
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	p.offset_left = tl.x
	p.offset_top = tl.y
	p.offset_right = br.x
	p.offset_bottom = br.y
	return p

# Прямокутники, по яких дотики не мають керувати гравцем.
func blocks_point(pos: Vector2) -> bool:
	for c in [_bag_panel, _loot_panel, bag_button]:
		if c.visible and c.get_global_rect().has_point(pos):
			return true
	return false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_TAB or event.physical_keycode == KEY_I):
		toggle_bag()
		get_viewport().set_input_as_handled()

func toggle_bag() -> void:
	_bag_panel.visible = not _bag_panel.visible
	if _bag_panel.visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		refresh()

func _item_row(item: Dictionary, btn_text: String, cb: Callable, accent := false) -> HBoxContainer:
	var row := HBoxContainer.new()
	var gold := str(item.get("cur", "")) == "gold"
	var l := Ui.label(str(item["name"]) + "\n" + Loot.price_text(item), 15, Style.ACCENT if gold else Style.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := Ui.button(btn_text, accent)
	b.custom_minimum_size = Vector2(120, 48)
	b.pressed.connect(cb)
	row.add_child(b)
	return row

func refresh() -> void:
	if game == null:
		return
	var bag: Array = game.bag
	bag_button.text = "СУМКА " + str(bag.size()) + "/" + str(game.BAG_MAX)
	_bag_title.text = "СУМКА  " + str(bag.size()) + "/" + str(game.BAG_MAX)
	for c in _bag_list.get_children():
		c.queue_free()
	if bag.is_empty():
		_bag_list.add_child(Ui.label("Порожньо", 15, Style.MUTED))
	for i in bag.size():
		_bag_list.add_child(_item_row(bag[i], "ВИКИНУТИ", game.drop_from_bag.bind(i)))
	_refresh_loot()

# ---- вікно ящика ----
func show_crate(crate) -> void:
	if _crate == crate and _loot_panel.visible:
		return
	_crate = crate
	_loot_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_loot()

func hide_crate() -> void:
	_crate = null
	_loot_panel.visible = false

func current_crate():
	return _crate

func _refresh_loot() -> void:
	if _crate == null or not is_instance_valid(_crate):
		_loot_panel.visible = false
		return
	_loot_title.text = str(Loot.TIER_NAMES.get(_crate.tier, "Ящик"))
	for c in _loot_list.get_children():
		c.queue_free()
	var full: bool = game.bag.size() >= game.BAG_MAX
	if full:
		_loot_list.add_child(Ui.label("Сумка повна! Викинь щось або евакуюйся.", 14, Style.DANGER))
	for i in _crate.contents.size():
		_loot_list.add_child(_item_row(_crate.contents[i], "ВЗЯТИ", game.take_from_crate.bind(_crate, i), true))

func _take_all() -> void:
	if _crate == null or not is_instance_valid(_crate):
		return
	var c = _crate
	while c.contents.size() > 0 and game.bag.size() < game.BAG_MAX:
		game.take_from_crate(c, 0, false)
	game.after_take(c)
