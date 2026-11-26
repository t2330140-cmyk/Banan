extends CanvasLayer

signal open_lobby
signal ready_for_raid

var _name_field: LineEdit
var _status: Label
var _home: Control
var _browser: Control
var _lobby_list: VBoxContainer
var _search_label: Label
var _sections: Dictionary = {}

# Валюта гри: срібло — звичайна, золото — донатна.
const WEAPON_MODELS := preload("res://scripts/weapon_models.gd")
const SKINS := preload("res://scripts/skins.gd")
const COIN_DIR := "res://ui/icons/"
const DONATE := "ДОНАТ"
const INVENTORY := "ІНВЕНТАР"
const LOOT_TABLE := preload("res://scripts/loot.gd")
var _inv_list: VBoxContainer
var _inv_total: Label
const AD_REWARD := 5
const ECO := preload("res://scripts/economy.gd")
const MARKET := "РИНОК"
const CASES := "КЕЙСИ"
const CRAFT := "КРАФТ"
var _market_list: VBoxContainer
var _inv_scroll: ScrollContainer
var _equip_list: VBoxContainer
var _equip_btn: Button
var _equip_mode := false
var _market_status: Label
var _arms_mode := false
var _from_lobby := false  # прийшли з лобі без зброї/патронів
var _arms_btn: Button
var _craft_list: VBoxContainer
var _craft_status: Label
var _case_status: Label
var _case_strip: HBoxContainer
var _case_window: Control
var _case_busy := false
# Набори золота: [кількість, ціна]. Ціни зміниш тут.
const GOLD_PACKS := [[100, "39 ₴"], [550, "179 ₴"], [1200, "349 ₴"], [2500, "699 ₴"]]
var _silver: int = 0
var _gold: int = 0
var _silver_labels: Array[Label] = []
var _gold_labels: Array[Label] = []
var _donate_status: Label

func _ready() -> void:
	_build()
	Net.players_changed.connect(_on_players_changed)
	Net.notice.connect(show_notice)
	Net.lobbies_changed.connect(_refresh_lobbies)
	visibility_changed.connect(_on_visibility_changed)
	Account.changed.connect(_sync_account)
	_sync_account()

func _build() -> void:
	# Увесь інтерфейс лежить в одному кореневому вузлі, щоб main.gd
	# міг показувати/ховати меню, не ламаючи внутрішні екрани.
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	Ui.add_backdrop(root, 0.35)

	_build_top_bar(root)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(620, 0)
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	_home = _build_home()
	box.add_child(_home)

	_browser = _build_browser()
	_browser.visible = false
	box.add_child(_browser)

	for key in SECTIONS.keys():
		var section := _build_section(key, SECTIONS[key])
		section.visible = false
		root.add_child(section)
		_sections[key] = section

	var inv_screen := _build_inventory()
	inv_screen.visible = false
	root.add_child(inv_screen)
	_sections[INVENTORY] = inv_screen

	for key in [MARKET, CASES, CRAFT]:
		var scr: Control = _build_market() if key == MARKET else (_build_cases() if key == CASES else _build_craft())
		scr.visible = false
		root.add_child(scr)
		_sections[key] = scr

	var donate := _build_donate()
	donate.visible = false
	root.add_child(donate)
	_sections[DONATE] = donate

	_status = Ui.label("", Style.FONT_TEXT, Style.ACCENT)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)

func _build_top_bar(root: Control) -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 18)
	root.add_child(margin)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	margin.add_child(bar)

	bar.add_child(Ui.dot(Style.PRIMARY))

	var caption := Ui.label("НІКНЕЙМ", 13, Style.MUTED)
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(caption)

	_name_field = Ui.field("Твоє ім'я")
	_name_field.text = "Гравець"
	_name_field.max_length = 14
	_name_field.custom_minimum_size = Vector2(260, Style.BUTTON_HEIGHT)
	bar.add_child(_name_field)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)

	bar.add_child(_coin_chip("coin_silver", false, false))
	bar.add_child(_coin_chip("coin_gold", true, true))

func _coin_icon(icon: String, size: float) -> Control:
	var path: String = COIN_DIR + icon + ".png"
	if not ResourceLoader.exists(path):
		# Картинки немає — показуємо кольорову крапку.
		return Ui.dot(Style.ACCENT if icon == "coin_gold" else Style.MUTED)
	var rect := TextureRect.new()
	rect.texture = load(path)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(size, size)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

func _coin_chip(icon: String, is_gold: bool, with_plus: bool) -> Control:
	var panel := PanelContainer.new()
	var box := Ui.stylebox(Style.PANEL, 28, Style.ACCENT.darkened(0.45) if is_gold else Style.BORDER, 1)
	box.set_content_margin_all(6)
	box.content_margin_right = 6.0 if with_plus else 18.0
	panel.add_theme_stylebox_override("panel", box)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	panel.add_child(line)

	line.add_child(_coin_icon(icon, 44))

	var amount := Ui.label("0", 20, Style.ACCENT if is_gold else Style.TEXT)
	amount.custom_minimum_size = Vector2(56, 0)
	amount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(amount)
	if is_gold:
		_gold_labels.append(amount)
	else:
		_silver_labels.append(amount)

	if with_plus:
		var plus := Ui.button("+", true)
		plus.custom_minimum_size = Vector2(44, 44)
		plus.add_theme_font_size_override("font_size", 26)
		for state in ["normal", "hover", "pressed"]:
			var sb: StyleBoxFlat = plus.get_theme_stylebox(state).duplicate()
			sb.set_corner_radius_all(22)
			sb.set_content_margin_all(0)
			plus.add_theme_stylebox_override(state, sb)
		plus.pressed.connect(_show_section.bind(DONATE))
		line.add_child(plus)
	_refresh_wallet()
	return panel

func _refresh_wallet() -> void:
	for l in _silver_labels:
		l.text = str(_silver)
	for l in _gold_labels:
		l.text = str(_gold)

func _build_home() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)

	var logo := Ui.title("МЕРТВА ЗОНА")
	logo.add_theme_font_size_override("font_size", 72)
	logo.add_theme_color_override("font_outline_color", Style.PRIMARY.darkened(0.6))
	logo.add_theme_constant_override("outline_size", 10)
	logo.add_theme_color_override("font_shadow_color", Color(Style.PRIMARY, 0.45))
	logo.add_theme_constant_override("shadow_offset_x", 0)
	logo.add_theme_constant_override("shadow_offset_y", 4)
	logo.add_theme_constant_override("shadow_outline_size", 18)
	box.add_child(logo)
	logo.ready.connect(func():
		var tw := logo.create_tween().set_loops()
		tw.tween_property(logo, "modulate", Color(1, 1, 1, 0.82), 1.6).set_trans(Tween.TRANS_SINE)
		tw.tween_property(logo, "modulate", Color(1, 1, 1, 1), 1.6).set_trans(Tween.TRANS_SINE)
	)

	var subtitle := Ui.label("Кооп-виживання проти зомбі", Style.FONT_TEXT, Style.MUTED)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)

	box.add_child(Ui.divider())

	# Головна дія — велика кнопка, друга — поруч вужча.
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	box.add_child(buttons)

	var host_button := Ui.button("▶  СТВОРИТИ ЛОБІ", true)
	host_button.custom_minimum_size = Vector2(0, 84)
	host_button.add_theme_font_size_override("font_size", 24)
	host_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_button.size_flags_stretch_ratio = 1.6
	host_button.pressed.connect(_on_host)
	buttons.add_child(host_button)
	Ui.breathe(host_button)

	var browse_button := Ui.button("ДОСТУПНІ ЛОБІ")
	browse_button.custom_minimum_size = Vector2(0, 84)
	browse_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	browse_button.pressed.connect(_show_browser)
	buttons.add_child(browse_button)

	# Плитки розділів сіткою 3×2.
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	box.add_child(grid)
	var tiles := [
		[INVENTORY, "Твій лут", Style.PRIMARY],
		[MARKET, "Зброя і патрони", Style.PRIMARY],
		[CASES, "Випробуй удачу", Style.ACCENT],
		[CRAFT, "Створюй речі", Style.PRIMARY],
		["ПОВІДОМЛЕННЯ", "Новини", Style.MUTED],
		["", "", Style.MUTED],
	]
	for t in tiles:
		if str(t[0]) == "":
			continue
		var tile := Ui.tile(str(t[0]), str(t[1]), t[2])
		tile.pressed.connect(_show_section.bind(str(t[0])))
		grid.add_child(tile)

	# Порада дня, що змінюється кожні кілька секунд.
	var tip := Ui.label("", 13, Style.MUTED)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(tip)
	tip.ready.connect(func(): _cycle_tip(tip, 0))
	return box

const TIPS := [
	"ПОРАДА: стріляй у голову — зомбі падають швидше",
	"ПОРАДА: вибухові бочки — найкращі друзі в оточенні",
	"ПОРАДА: перед рейдом перевір патрони у «Ринку»",
	"ПОРАДА: тримайтесь разом — поодинці зомбі оточують",
	"ПОРАДА: продавай зайвий лут в «Інвентарі» за срібло",
	"ПОРАДА: кейси можуть дати рідкісний скін на АК",
]

func _cycle_tip(tip: Label, i: int) -> void:
	if not is_instance_valid(tip):
		return
	tip.text = TIPS[i % TIPS.size()]
	tip.modulate.a = 0.0
	var tw := tip.create_tween()
	tw.tween_property(tip, "modulate:a", 1.0, 0.5)
	tw.tween_interval(5.0)
	tw.tween_property(tip, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): _cycle_tip(tip, i + 1))

const SECTIONS := {
	"ПОВІДОМЛЕННЯ": "Нових повідомлень немає.",
}

func _build_section(heading_text: String, body_text: String) -> Control:
	var box := _section_frame(heading_text, null)

	var panel := Ui.panel()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(panel)

	var body := Ui.label(body_text, Style.FONT_TEXT, Style.MUTED)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(body)
	return box.get_meta("screen")

func _section_frame(heading_text: String, right: Control) -> VBoxContainer:
	# Повноекранний екран розділу: перекриває все меню, зокрема верхню панель.
	# Повертає контейнер для вмісту; сам екран лежить у meta "screen".
	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	Ui.add_backdrop(screen, 0.78)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 32)
	screen.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	margin.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	box.add_child(header)

	var back_button := Ui.button("← НАЗАД")
	back_button.custom_minimum_size = Vector2(160, Style.BUTTON_HEIGHT)
	back_button.pressed.connect(_show_home)
	header.add_child(back_button)

	var heading := Ui.label(heading_text, 32)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(heading)

	if right == null:
		right = Control.new()
		right.custom_minimum_size = Vector2(160, 0)
	header.add_child(right)
	box.set_meta("screen", screen)
	return box

func _build_donate() -> Control:
	var wallet := HBoxContainer.new()
	wallet.add_theme_constant_override("separation", 10)
	wallet.add_child(_coin_chip("coin_silver", false, false))
	wallet.add_child(_coin_chip("coin_gold", true, false))
	var box := _section_frame(DONATE, wallet)

	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 18)
	box.add_child(content)

	# Ліворуч — безкоштовне золото за рекламу.
	var ad_panel := Ui.panel()
	ad_panel.custom_minimum_size = Vector2(340, 0)
	content.add_child(ad_panel)
	var ad := VBoxContainer.new()
	ad.alignment = BoxContainer.ALIGNMENT_CENTER
	ad.add_theme_constant_override("separation", 12)
	ad_panel.add_child(ad)
	ad.add_child(_centered(Ui.label("БЕЗКОШТОВНО", 13, Style.PRIMARY)))
	ad.add_child(_centered(_coin_icon("coin_gold", 150)))
	ad.add_child(_centered(Ui.label("+" + str(AD_REWARD) + " золотих", 28, Style.ACCENT)))
	ad.add_child(_centered(Ui.label("за перегляд реклами", Style.FONT_TEXT, Style.MUTED)))
	var ad_button := Ui.button("▶  ДИВИТИСЬ РЕКЛАМУ", true)
	ad_button.custom_minimum_size = Vector2(0, 64)
	ad_button.pressed.connect(_on_watch_ad)
	ad.add_child(ad_button)

	# Праворуч — набори золота.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	content.add_child(grid)
	for pack in GOLD_PACKS:
		grid.add_child(_gold_pack(int(pack[0]), str(pack[1])))

	_donate_status = Ui.label("", Style.FONT_TEXT, Style.ACCENT)
	_donate_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_donate_status)
	return box.get_meta("screen")

func _centered(node: Control) -> Control:
	node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return node

func _gold_pack(amount: int, price: String) -> Control:
	var panel := Ui.panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	panel.add_child(line)

	line.add_child(_coin_icon("coin_gold", 84))

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override("separation", 2)
	line.add_child(texts)
	texts.add_child(Ui.label(str(amount), 32, Style.ACCENT))
	texts.add_child(Ui.label("золотих монет", 13, Style.MUTED))

	var buy := Ui.button(price, true)
	buy.custom_minimum_size = Vector2(130, 60)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.pressed.connect(_on_buy_gold.bind(amount))
	line.add_child(buy)
	return panel

# Оплату й рекламу ще не підключено: сюди потім додаються Google Play Billing та AdMob,
# які після успіху викликають _add_gold().
func _on_watch_ad() -> void:
	_donate_status.text = "Реклама ще не підключена — скоро!"

func _on_buy_gold(_amount: int) -> void:
	_donate_status.text = "Покупки ще не підключені — скоро!"

func _add_gold(amount: int) -> void:
	Account.add_gold(amount)

# Нікнейм і монети беруться з акаунта та зберігаються автоматично.
func _sync_account() -> void:
	_silver = Account.silver
	_gold = Account.gold
	if _name_field != null:
		_name_field.text = Account.nickname
		_name_field.editable = false
	_refresh_wallet()
	_refresh_inventory()
	_refresh_equip()
	_refresh_eco()

func _show_section(key: String) -> void:
	show_notice("")
	_donate_status.text = ""
	_home.visible = false
	_browser.visible = false
	for k in _sections.keys():
		_sections[k].visible = (k == key)

func _build_browser() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	box.add_child(header)

	var heading := Ui.label("ДОСТУПНІ ЛОБІ", 28)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(heading)

	var back_button := Ui.button("НАЗАД")
	back_button.custom_minimum_size = Vector2(140, Style.BUTTON_HEIGHT)
	back_button.pressed.connect(_show_home)
	header.add_child(back_button)

	_search_label = Ui.label("", 13, Style.MUTED)
	_search_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_search_label)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	_lobby_list = VBoxContainer.new()
	_lobby_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_lobby_list)
	return box

func show_notice(text: String) -> void:
	_status.text = text

func _show_home() -> void:
	Net.stop_search()
	_browser.visible = false
	for k in _sections.keys():
		_sections[k].visible = false
	_home.visible = true

func _show_browser() -> void:
	show_notice("")
	_home.visible = false
	_browser.visible = true
	if Net.start_search():
		_refresh_lobbies()
	else:
		_clear_lobby_list()
		_search_label.text = "Не вдалося почати пошук. Закрий інші копії гри на цьому пристрої й спробуй ще раз"

func _on_visibility_changed() -> void:
	if _home == null:
		return
	# Меню щоразу відкривається з головного екрана, а пошук зупиняється.
	_show_home()

func _clear_lobby_list() -> void:
	for child in _lobby_list.get_children():
		child.queue_free()

func _refresh_lobbies() -> void:
	if _browser == null or not _browser.visible:
		return
	_clear_lobby_list()

	var addresses: Array = Net.lobbies.keys()
	addresses.sort()
	if addresses.is_empty():
		_search_label.text = "Шукаю лобі у твоїй Wi-Fi мережі… Попроси друга натиснути «Створити лобі»"
		return

	_search_label.text = "Знайдено лобі: " + str(addresses.size()) + ". Натисни «Увійти»"
	for address in addresses:
		var info: Dictionary = Net.lobbies[address]
		_lobby_list.add_child(_lobby_row(str(address), info))

func _lobby_row(address: String, info: Dictionary) -> Control:
	var count: int = int(info.get("count", 1))
	var limit: int = int(info.get("max", Net.MAX_PLAYERS))
	var is_full: bool = count >= limit

	var panel := Ui.panel()
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	panel.add_child(line)

	line.add_child(Ui.dot(Style.MUTED if is_full else Style.PRIMARY))

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override("separation", 2)
	line.add_child(texts)

	texts.add_child(Ui.label("Лобі гравця " + str(info.get("name", "?")), Style.FONT_BUTTON))
	texts.add_child(Ui.label("Гравців: " + str(count) + " з " + str(limit), 13, Style.MUTED))

	var join_button := Ui.button("ЗАПОВНЕНЕ" if is_full else "УВІЙТИ", not is_full)
	join_button.custom_minimum_size = Vector2(150, Style.BUTTON_HEIGHT)
	join_button.disabled = is_full
	join_button.pressed.connect(_on_join.bind(address))
	line.add_child(join_button)
	return panel

func _player_name() -> String:
	var value := _name_field.text.strip_edges()
	if value.length() < 2:
		show_notice("Нікнейм — мінімум 2 символи")
		return ""
	return value.substr(0, 14)

func _on_host() -> void:
	var player_name := _player_name()
	if player_name == "":
		return
	if Net.host_game(player_name):
		open_lobby.emit()

func _on_join(address: String) -> void:
	var player_name := _player_name()
	if player_name == "":
		return
	show_notice("Підключення…")
	Net.join_game(address, player_name)

func _on_players_changed() -> void:
	if Net.players.size() > 0 and not Net.is_host:
		open_lobby.emit()


# ---------- Інвентар: усе, що знайшов у ящиках і скринях ----------
func _build_inventory() -> Control:
	var sell_all := Ui.button("ПРОДАТИ ВСЕ", true)
	sell_all.custom_minimum_size = Vector2(200, Style.BUTTON_HEIGHT)
	sell_all.pressed.connect(_on_sell_all)
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	_equip_btn = Ui.button("СПОРЯДЖЕННЯ")
	_equip_btn.custom_minimum_size = Vector2(220, Style.BUTTON_HEIGHT)
	_equip_btn.pressed.connect(_toggle_equip)
	right.add_child(_equip_btn)
	right.add_child(sell_all)
	var box := _section_frame(INVENTORY, right)

	_inv_total = Ui.label("", Style.FONT_TEXT, Style.MUTED)
	box.add_child(_inv_total)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	_inv_list = VBoxContainer.new()
	_inv_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_inv_list)
	_inv_scroll = scroll

	_equip_list = _scroll_list(box)
	_equip_list.get_parent().visible = false
	return box.get_meta("screen")

func _toggle_equip() -> void:
	_equip_mode = not _equip_mode
	_equip_btn.text = "← ПРЕДМЕТИ" if _equip_mode else "СПОРЯДЖЕННЯ"
	_inv_scroll.visible = not _equip_mode
	_equip_list.get_parent().visible = _equip_mode
	_refresh_equip()

func _refresh_equip() -> void:
	if _equip_list == null:
		return
	for c in _equip_list.get_children():
		c.queue_free()
	if _equip_mode:
		_inv_total.text = "Вдягни те, що береш у рейд. Загинеш — вдягнене втратиш."
	var cur: String = ECO.equipped_armor()
	_equip_list.add_child(Ui.label("БРОНЕЖИЛЕТ: " + (cur if cur != "" else "немає"), Style.FONT_BUTTON, Style.ACCENT))
	var any_armor := false
	for a in ECO.ARMOR.keys():
		var n: int = ECO.gear_count(a)
		if n <= 0:
			continue
		any_armor = true
		var on: bool = cur == a
		var sub := "-%d%% шкоди • у тебе: %d" % [int(float(ECO.ARMOR[a]) * 100.0), n]
		_equip_list.add_child(_item_row(a, sub, Style.ACCENT if on else Style.PRIMARY,
			"ЗНЯТИ" if on else "ВДЯГНУТИ", true, ECO.set_armor.bind("" if on else a)))
	if not any_armor:
		_equip_list.add_child(Ui.label("Немає бронежилетів — купи на РИНКУ або скрафть.", Style.FONT_TEXT, Style.MUTED))

	var have: int = ECO.gear_count(ECO.MEDKIT)
	var taken: int = ECO.equipped_medkits()
	_equip_list.add_child(Ui.label("АПТЕЧКИ: %d / %d" % [taken, ECO.MAX_MEDKITS], Style.FONT_BUTTON, Style.ACCENT))
	if have <= 0:
		_equip_list.add_child(Ui.label("Немає аптечок — купи на РИНКУ або скрафть.", Style.FONT_TEXT, Style.MUTED))
	else:
		var sub2 := "+%d HP кожна • у тебе: %d • у рейді: кнопка АПТ або X" % [int(ECO.MEDKIT_HEAL), have]
		var row := _item_row(ECO.MEDKIT, sub2, Style.PRIMARY, "+ ВЗЯТИ", taken < mini(have, ECO.MAX_MEDKITS), ECO.change_medkits.bind(1))
		var minus := Ui.button("− ПРИБРАТИ", taken > 0)
		minus.custom_minimum_size = Vector2(170, 48)
		minus.disabled = taken <= 0
		minus.pressed.connect(ECO.change_medkits.bind(-1))
		row.get_child(0).add_child(minus)
		_equip_list.add_child(row)

	# Шолом
	var hn: int = ECO.gear_count(ECO.HELMET)
	var hon: bool = ECO.helmet_on()
	_equip_list.add_child(Ui.label("ШОЛОМ: " + ("вдягнено" if hon else "немає"), Style.FONT_BUTTON, Style.ACCENT))
	if hn <= 0:
		_equip_list.add_child(Ui.label("Немає шолома — купи на РИНКУ, скрафть або вибий з кейса.", Style.FONT_TEXT, Style.MUTED))
	else:
		_equip_list.add_child(_item_row(ECO.HELMET, "-10%% шкоди • у тебе: %d" % hn, Style.ACCENT if hon else Style.PRIMARY,
			"ЗНЯТИ" if hon else "ВДЯГНУТИ", true, ECO.set_helmet.bind(not hon)))

	# Припаси
	_equip_list.add_child(Ui.label("ПРИПАСИ (у рейді: кнопки ЇЖА / ЕНЕРГ або C / V)", Style.FONT_BUTTON, Style.ACCENT))
	var any_sup := false
	for k in ECO.SUPPLIES.keys():
		var own: int = ECO.gear_count(k)
		if own <= 0:
			continue
		any_sup = true
		var t: int = ECO.supply_count(k)
		var r := _item_row("%s  %d/%d" % [k, t, ECO.MAX_SUPPLY], "у тебе: %d" % own, Style.PRIMARY, "+ ВЗЯТИ",
			t < mini(own, ECO.MAX_SUPPLY), ECO.change_supply.bind(k, 1))
		var m := Ui.button("−", t > 0)
		m.custom_minimum_size = Vector2(70, 48)
		m.disabled = t <= 0
		m.pressed.connect(ECO.change_supply.bind(k, -1))
		r.get_child(0).add_child(m)
		_equip_list.add_child(r)
	if not any_sup:
		_equip_list.add_child(Ui.label("Немає їжі й води — купи на РИНКУ. У рейді голод і спрага забирають HP!", Style.FONT_TEXT, Style.MUTED))

func _refresh_inventory() -> void:
	if _inv_list == null:
		return
	for c in _inv_list.get_children():
		c.queue_free()
	var inv: Array = Account.inventory()
	var s_total := 0
	var g_total := 0
	for i in range(inv.size() - 1, -1, -1):
		var it: Dictionary = inv[i]
		var is_gold := str(it.get("cur", "silver")) == "gold"
		if is_gold:
			g_total += int(it.get("price", 0))
		else:
			s_total += int(it.get("price", 0))
		var panel := Ui.panel()
		_inv_list.add_child(panel)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		panel.add_child(line)
		line.add_child(ItemIcons.make(str(it.get("name", "?")), 60, Style.ACCENT if is_gold else Style.BORDER.lightened(0.25)))
		var name_l := Ui.label(("★ " if is_gold else "") + str(it.get("name", "?")), 18, Style.ACCENT if is_gold else Style.TEXT)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(name_l)
		var price_l := Ui.label(LOOT_TABLE.price_text(it), Style.FONT_TEXT, Style.ACCENT if is_gold else Style.MUTED)
		price_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(price_l)
		var sell := Ui.button("ПРОДАТИ")
		sell.custom_minimum_size = Vector2(140, 48)
		sell.pressed.connect(Account.sell_item.bind(i))
		line.add_child(sell)
	if inv.is_empty():
		_inv_list.add_child(Ui.label("Інвентар порожній. Збирай лут у сумку в рейді й евакуюйся через ЗОНУ ВИХОДУ на базі — тоді все потрапить сюди!", Style.FONT_TEXT, Style.MUTED))
		_inv_total.text = ""
	else:
		_inv_total.text = "" if _equip_mode else "Предметів: %d • Разом: %d срібних%s" % [inv.size(), s_total, (" + %d золотих" % g_total) if g_total > 0 else ""]

func _on_sell_all() -> void:
	if Account.inventory().is_empty():
		return
	var got: Dictionary = Account.sell_all()
	var txt := "Продано! +%d срібних" % int(got.get("silver", 0))
	if int(got.get("gold", 0)) > 0:
		txt += " +%d золотих" % int(got.get("gold", 0))
	_inv_total.text = txt


# ================= РИНОК / КЕЙСИ / КРАФТ =================
func _scroll_list(parent: VBoxContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	return list

func _wallet_box() -> HBoxContainer:
	var w := HBoxContainer.new()
	w.add_theme_constant_override("separation", 10)
	w.add_child(_coin_chip("coin_silver", false, false))
	w.add_child(_coin_chip("coin_gold", true, false))
	return w

func _item_row(title: String, sub: String, color: Color, btn_text: String, enabled: bool, cb: Callable) -> Control:
	var panel := Ui.panel()
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	panel.add_child(line)
	var icon_name := title.split("  ")[0]
	if ItemIcons.path_for(icon_name) != "":
		line.add_child(ItemIcons.make(icon_name, 76, color))
	else:
		line.add_child(Ui.dot(color))
	var col := VBoxContainer.new()
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(Ui.label(title, Style.FONT_BUTTON))
	var d := Ui.label(sub, Style.FONT_TEXT, Style.MUTED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(d)
	line.add_child(col)
	if btn_text != "":
		var b := Ui.button(btn_text, enabled)
		b.custom_minimum_size = Vector2(170, 52)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.disabled = not enabled
		b.pressed.connect(cb)
		line.add_child(b)
	return panel

func _build_market() -> Control:
	var box := _section_frame(MARKET, _wallet_box())
	_market_status = Ui.label("Купуй спорядження перед рейдом. Загинув — втратив усе, що взяв.", Style.FONT_TEXT, Style.MUTED)
	_market_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_market_status)
	_arms_btn = Ui.button("ЗБРОЯ ТА СПОРЯДЖЕННЯ", true)
	_arms_btn.custom_minimum_size = Vector2(0, 56)
	_arms_btn.pressed.connect(func():
		_arms_mode = not _arms_mode
		_refresh_eco())
	box.add_child(_arms_btn)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_market_list = VBoxContainer.new()
	_market_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_market_list.add_theme_constant_override("separation", 12)
	scroll.add_child(_market_list)
	return box.get_meta("screen")

func _market_card(it: Dictionary, index: int) -> Control:
	var nm := str(it["name"])
	var gold := str(it["cur"]) == "gold"
	var frame := Style.ACCENT if gold else Style.PRIMARY
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := Ui.stylebox(Color(Style.PANEL, 0.92), 18, Color(frame, 0.35), 1)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 8
	panel.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var icon := ItemIcons.make(nm, 128, frame)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(icon)
	var t := Ui.label(nm, Style.FONT_BUTTON)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	var owned: int = ECO.gear_count(nm)
	var d := Ui.label(str(it["desc"]) + ("\nУ тебе: %d" % owned if owned > 0 else ""), 13, Style.MUTED)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(d)
	var can: bool = ECO.can_pay(int(it["price"]), str(it["cur"]))
	var b := Ui.button(ECO.price_text(int(it["price"]), str(it["cur"])), can)
	b.custom_minimum_size = Vector2(0, 48)
	b.disabled = not can
	b.pressed.connect(_on_buy.bind(index))
	col.add_child(b)
	return panel

func _build_craft() -> Control:
	var box := _section_frame(CRAFT, _wallet_box())
	_craft_status = Ui.label("Крафть із речей, які виніс з карти через евакуацію.", Style.FONT_TEXT, Style.MUTED)
	_craft_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_craft_status)
	_craft_list = _scroll_list(box)
	return box.get_meta("screen")

func _build_cases() -> Control:
	var box := _section_frame(CASES, _wallet_box())
	# Вікно з прокруткою предметів, як у CS:GO
	_case_window = Control.new()
	_case_window.custom_minimum_size = Vector2(0, 124)
	_case_window.clip_contents = true
	box.add_child(_case_window)
	var bg := ColorRect.new()
	bg.color = Style.PANEL
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_case_window.add_child(bg)
	_case_strip = HBoxContainer.new()
	_case_strip.add_theme_constant_override("separation", 6)
	_case_window.add_child(_case_strip)
	var marker := ColorRect.new()
	marker.color = Style.ACCENT
	marker.anchor_left = 0.5
	marker.anchor_right = 0.5
	marker.anchor_bottom = 1.0
	marker.offset_left = -2
	marker.offset_right = 2
	_case_window.add_child(marker)
	_case_status = Ui.label("Обери кейс", Style.FONT_BUTTON, Style.ACCENT)
	_case_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_case_status)
	var list := _scroll_list(box)
	for case_name in ECO.CASES.keys():
		var c: Dictionary = ECO.CASES[case_name]
		var cost := "1 ключ" if bool(c["key"]) else ECO.price_text(int(c["price"]), str(c["cur"]))
		var chances := []
		for d in c["drops"]:
			chances.append("%s — %s" % [d["name"], ECO.chance_text(case_name, d)])
		list.add_child(_item_row(case_name + "  (" + cost + ")", "\n".join(chances), Style.ACCENT, "ВІДКРИТИ", true, _open_case.bind(case_name)))
	return box.get_meta("screen")

func _case_tile(drop: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(140, 112)
	p.add_theme_stylebox_override("panel", Ui.stylebox(Style.BG, 8, ECO.RARITY_COLORS[drop["rarity"]], 3))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	var nm := str(drop["name"])
	var icon_name := nm
	if str(drop.get("type", "")) == "silver" or str(drop.get("type", "")) == "gold":
		icon_name = ""
	if icon_name != "" and ItemIcons.path_for(icon_name) != "":
		var ic := ItemIcons.make(icon_name, 64, ECO.RARITY_COLORS[drop["rarity"]])
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
	else:
		var coin := _coin_icon("coin_gold" if str(drop.get("type", "")) == "gold" else "coin_silver", 64)
		coin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(coin)
	var l := Ui.label(nm, 12)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return p

func _open_case(case_name: String) -> void:
	if _case_busy:
		return
	var err: String = ECO.pay_for_case(case_name)
	if err != "":
		_case_status.text = err
		return
	_case_busy = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var win: Dictionary = ECO.roll_case(case_name, rng)
	for ch in _case_strip.get_children():
		ch.queue_free()
	const TILES := 40
	const WIN_AT := 34
	for i in TILES:
		_case_strip.add_child(_case_tile(win if i == WIN_AT else ECO.roll_case(case_name, rng)))
	_case_strip.position = Vector2(0, 4)
	_case_status.text = "Крутиться..."
	var tile_w := 146.0
	var target := -(WIN_AT * tile_w + 70.0 - _case_window.size.x / 2.0) + rng.randf_range(-50, 50)
	var tw := create_tween()
	tw.tween_property(_case_strip, "position:x", target, 5.0).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	await tw.finished
	ECO.grant(win)
	_case_status.text = "%s: %s" % [ECO.RARITY_NAMES[win["rarity"]], win["name"]]
	_case_status.add_theme_color_override("font_color", ECO.RARITY_COLORS[win["rarity"]])
	_case_busy = false

func _refresh_eco() -> void:
	if _market_list == null:
		return
	for ch in _market_list.get_children():
		ch.queue_free()
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_market_list.add_child(grid)
	_arms_btn.text = "← УСІ ТОВАРИ РИНКУ" if _arms_mode else "ЗБРОЯ ТА СПОРЯДЖЕННЯ"
	if _arms_mode:
		_build_arms(grid)
	else:
		for i in ECO.MARKET.size():
			grid.add_child(_market_card(ECO.MARKET[i], i))
	if not _arms_mode and not ECO.skins().is_empty():
		_market_list.add_child(Ui.label("ТВОЇ СКІНИ", Style.FONT_BUTTON, Style.ACCENT))
		var skins := HFlowContainer.new()
		skins.add_theme_constant_override("h_separation", 10)
		skins.add_theme_constant_override("v_separation", 10)
		_market_list.add_child(skins)
		var equipped := ECO.equipped_ak_skin()
		var eq_char := ECO.equipped_char_skin()
		skins.add_child(_skin_tile("", "Стандартний АК-47", equipped == "", false))
		skins.add_child(_skin_tile("", "Стандартний боєць", eq_char == "", true))
		for sk in ECO.skins():
			if WEAPON_MODELS.is_ak_skin(str(sk)):
				skins.add_child(_skin_tile(str(sk), str(sk), equipped == str(sk), false))
			elif SKINS.is_char_skin(str(sk)):
				skins.add_child(_skin_tile(str(sk), str(sk), eq_char == str(sk), true))
			else:
				var one := VBoxContainer.new()
				one.add_child(ItemIcons.make(str(sk), 96, Style.ACCENT))
				var sl := Ui.label(str(sk), 12, Style.MUTED)
				sl.custom_minimum_size = Vector2(96, 0)
				sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				one.add_child(sl)
				skins.add_child(one)
	for ch in _craft_list.get_children():
		ch.queue_free()
	for r in ECO.RECIPES:
		_craft_list.add_child(_item_row(str(r["name"]), ECO.missing_text(r), Style.PRIMARY, "СКРАФТИТИ", ECO.can_craft(r), _on_craft.bind(r)))

func _skin_tile(skin_name: String, title: String, on: bool, is_char: bool) -> Control:
	var one := VBoxContainer.new()
	if skin_name != "":
		one.add_child(ItemIcons.make(skin_name, 96, Style.ACCENT))
	var sl := Ui.label(title, 12, Style.ACCENT if on else Style.MUTED)
	sl.custom_minimum_size = Vector2(110, 0)
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	one.add_child(sl)
	var b := Ui.button("ВДЯГНУТО" if on else "ВДЯГНУТИ", on)
	b.disabled = on
	b.pressed.connect(func():
		if is_char:
			ECO.equip_char_skin(skin_name)
			_market_status.text = "Твій боєць тепер: " + title
		else:
			ECO.equip_ak_skin(skin_name)
			_market_status.text = "На АК-47 тепер: " + title
		_refresh_eco())
	one.add_child(b)
	return one

# ---------- ЗБРОЯ ТА ПАТРОНИ ----------
func _build_arms(grid: GridContainer) -> void:
	var h1 := Ui.label("АВТОМАТИ ТА ЗБРОЯ — купив, і вона вже вдягнена на рейд", Style.FONT_BUTTON, Style.ACCENT)
	_market_list.add_child(h1)
	_market_list.move_child(h1, 0)
	for i in ECO.WEAPON_SHOP.size():
		grid.add_child(_arms_card(ECO.WEAPON_SHOP[i], i, true))
	_market_list.add_child(Ui.label("ПАТРОНИ — без них зброя не стріляє. Загинув — втратив і зброю, і взяті патрони", Style.FONT_BUTTON, Style.ACCENT))
	var g2 := GridContainer.new()
	g2.columns = 4
	g2.add_theme_constant_override("h_separation", 12)
	g2.add_theme_constant_override("v_separation", 12)
	g2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_market_list.add_child(g2)
	for i in ECO.AMMO_SHOP.size():
		g2.add_child(_arms_card(ECO.AMMO_SHOP[i], i, false))

func _arms_card(it: Dictionary, index: int, is_weapon: bool) -> Control:
	var nm := str(it["name"])
	var gold := str(it["cur"]) == "gold"
	var owned: int = ECO.gear_count(nm)
	var frame := Style.ACCENT if (gold or (is_weapon and owned > 0)) else Style.PRIMARY
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := Ui.stylebox(Color(Style.PANEL, 0.92), 18, Color(frame, 0.35 if owned <= 0 else 0.8), 1 if owned <= 0 else 2)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 8
	panel.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var icon := ItemIcons.make(nm, 110, frame)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(icon)
	var t := Ui.label(nm, Style.FONT_BUTTON)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	var info := ""
	if is_weapon:
		var ammo_name := str(it["ammo"])
		var am := Ui.label("Патрони: " + ammo_name, 14, Style.ACCENT)
		am.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		am.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(am)
		info = str(it["desc"]) + "\nПатронів у тебе: %d" % ECO.gear_count(ammo_name)
		if owned > 0:
			info += "\n✔ ВДЯГНЕНО"
	else:
		info = "Для: %s\nУ пачці: %d • у тебе: %d" % [it["for"], int(it["pack"]), owned]
	var d := Ui.label(info, 13, Style.MUTED)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(d)
	var can: bool = ECO.can_pay(int(it["price"]), str(it["cur"])) and not (is_weapon and owned > 0)
	var label := "У ТЕБЕ Є" if (is_weapon and owned > 0) else ECO.price_text(int(it["price"]), str(it["cur"]))
	var b := Ui.button(label, can)
	b.custom_minimum_size = Vector2(0, 48)
	b.disabled = not can
	b.pressed.connect(func():
		_market_status.text = ECO.buy_weapon(index) if is_weapon else ECO.buy_ammo(index)
		Net.report_ready(ECO.ready_for_raid())
		if _from_lobby:
			if ECO.ready_for_raid():
				_from_lobby = false
				_market_status.text += "\nГотово! Повертаємось у лобі — старт натискаєш сам"
				open_lobby.emit()
			else:
				_market_status.text += "\n" + ECO.raid_need_text())
	col.add_child(b)
	return panel

# Відкрити ЗБРОЯ ТА СПОРЯДЖЕННЯ, коли гравець без зброї/патронів натиснув «Почати гру».
func open_arms_for_raid(reason := "") -> void:
	_from_lobby = true
	_arms_mode = true
	_show_section(MARKET)
	_refresh_eco()
	_market_status.text = (reason + "\n" if reason != "" else "") + ECO.raid_need_text()

func _on_buy(index: int) -> void:
	_market_status.text = ECO.buy(index)

func _on_craft(recipe: Dictionary) -> void:
	_craft_status.text = ECO.craft(recipe)
