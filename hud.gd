extends Control

signal exit_pressed

var _wave_label: Label
var _kills_label: Label
var _ammo_label: Label
var _reload_label: Label
var _health_bar: ProgressBar
var _health_label: Label
var _notice: Label
var _team: VBoxContainer
var _death: ColorRect
var _death_text: Label
var _down: ColorRect
var _down_text: Label
var _down_left := 0.0
var _player = null
var _audio_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	Net.players_changed.connect(_refresh_team)
	_refresh_team()

# Темний контур, щоб текст читався на світлому денному небі.
func _outline(label: Label, width := 6) -> Label:
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.05, 0.85))
	label.add_theme_constant_override("outline_size", width)
	return label

func _build() -> void:
	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 20
	top.offset_top = 14
	top.offset_right = -20
	top.add_theme_constant_override("separation", 18)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)

	_wave_label = _outline(Ui.label("ХВИЛЯ 1", 24))
	_kills_label = _outline(Ui.label("ВБИВСТВ: 0", 17, Style.TEXT))
	top.add_child(_wave_label)
	top.add_child(_kills_label)

	# «Вийти» — зверху посередині екрана.
	var exit_button := Ui.button("ВИЙТИ")
	exit_button.custom_minimum_size = Vector2(150, 56)
	exit_button.pressed.connect(_on_exit)
	add_child(exit_button)
	exit_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	exit_button.offset_left = -75
	exit_button.offset_right = 75
	exit_button.offset_top = 14
	exit_button.offset_bottom = 70

	_health_label = _outline(Ui.label("100%", 13, Style.TEXT), 4)
	_health_label.position = Vector2(22, 56)
	add_child(_health_label)

	_health_bar = ProgressBar.new()
	_health_bar.max_value = 100
	_health_bar.show_percentage = false
	_health_bar.custom_minimum_size = Vector2(240, 12)
	_health_bar.position = Vector2(22, 76)
	_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var track := StyleBoxFlat.new()
	track.bg_color = Style.PANEL
	track.set_corner_radius_all(6)

	var fill := StyleBoxFlat.new()
	fill.bg_color = Style.PRIMARY
	fill.set_corner_radius_all(6)

	_health_bar.add_theme_stylebox_override("background", track)
	_health_bar.add_theme_stylebox_override("fill", fill)
	add_child(_health_bar)

	_team = VBoxContainer.new()
	_team.position = Vector2(22, 102)
	_team.add_theme_constant_override("separation", 4)
	_team.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_team)

	_notice = _outline(Ui.label("", 36), 8)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_notice.offset_top = 150
	_notice.offset_bottom = 270
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_notice)

	# Набої — внизу по центру.
	_ammo_label = _outline(Ui.label("30 / 120", 30), 7)
	_ammo_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_ammo_label.offset_left = -120
	_ammo_label.offset_right = 120
	_ammo_label.offset_top = -64
	_ammo_label.offset_bottom = -22
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_ammo_label)

	_reload_label = _outline(Ui.label("", 18, Style.ACCENT), 5)
	_reload_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_reload_label.offset_left = -150
	_reload_label.offset_right = 150
	_reload_label.offset_top = 40
	_reload_label.offset_bottom = 70
	_reload_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_reload_label)

	# Стан звуку (для перевірки на телефоні): видно перші 15 секунд.
	_audio_label = _outline(Ui.label("", 13, Style.TEXT), 4)
	_audio_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_audio_label.offset_top = -120
	_audio_label.offset_bottom = -76
	_audio_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_audio_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_audio_label.visible = false
	add_child(_audio_label)

	_death = ColorRect.new()
	_death.color = Color(0.35, 0.02, 0.02, 0.45)
	_death.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.visible = false
	add_child(_death)

	var death_text := _outline(Ui.label("ТЕБЕ З'ЇЛИ", 44), 8)
	death_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	death_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_death.add_child(death_text)
	_death_text = death_text

	# Поранений: лежиш і чекаєш, поки друг підніме.
	_down = ColorRect.new()
	_down.color = Color(0.3, 0.0, 0.0, 0.35)
	_down.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_down.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_down.visible = false
	add_child(_down)
	_down_text = _outline(Ui.label("", 30), 7)
	_down_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_down_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_down_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_down.add_child(_down_text)

func bind_player(player) -> void:
	_player = player
	player.health_changed.connect(_on_health)
	player.died.connect(_on_died)
	player.respawned.connect(_on_respawned)
	player.downed_changed.connect(_on_downed)
	player.final_death.connect(_on_final_death)
	player.ammo_changed.connect(_on_ammo)
	_on_health(player.health)

func show_audio_status(text: String, broken: bool) -> void:
	_audio_label.text = text
	_audio_label.add_theme_color_override("font_color", Style.DANGER if broken else Style.TEXT)
	_audio_label.visible = true
	# Якщо звук зламаний — лишаємо напис, поки не перезапустять; інакше ховаємо.
	if not broken:
		get_tree().create_timer(15.0).timeout.connect(func():
			if is_instance_valid(_audio_label):
				_audio_label.visible = false)

func set_wave(value: int) -> void:
	_wave_label.text = "ХВИЛЯ " + str(value)

func set_kills(value: int) -> void:
	_kills_label.text = "ВБИВСТВ: " + str(value)

func _on_ammo(mag: int, reserve: int, reloading: bool) -> void:
	_ammo_label.text = str(mag) + " / " + str(reserve)
	var low := mag <= 5
	_ammo_label.add_theme_color_override("font_color", Style.DANGER if low else Style.TEXT)
	if reloading:
		_reload_label.text = "ПЕРЕЗАРЯДКА…"
	elif mag == 0 and reserve == 0:
		_reload_label.text = "НЕМАЄ НАБОЇВ"
	elif mag == 0:
		_reload_label.text = "ПЕРЕЗАРЯДИСЬ (R)"
	else:
		_reload_label.text = ""

func show_notice(text: String) -> void:
	_notice.text = text

func clear_notice() -> void:
	_notice.text = ""

func _refresh_team() -> void:
	for child in _team.get_children():
		child.queue_free()
	var ids: Array = Net.players.keys()
	ids.sort()
	for id in ids:
		var info: Dictionary = Net.players[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(Ui.dot(info.get("color", Style.PRIMARY)))
		row.add_child(_outline(Ui.label(str(info.get("name", "?")), 13, Style.TEXT), 4))
		_team.add_child(row)

func _on_health(value: float) -> void:
	_health_bar.value = value
	_health_label.text = str(int(round(value))) + "%"

func _on_died() -> void:
	_death.visible = true

func _on_downed(is_down: bool, time_left: float) -> void:
	_down.visible = is_down
	_down_left = time_left
	_update_down_text()

func _update_down_text() -> void:
	var s := maxi(0, int(ceil(_down_left)))
	_down_text.text = "ТЕБЕ ПОВАЛИЛИ!\nЧекай, поки друг підніме\n%d:%02d" % [s / 60, s % 60]

func _process(delta: float) -> void:
	if _down != null and _down.visible:
		_down_left = maxf(0.0, _down_left - delta)
		_update_down_text()

func _on_final_death() -> void:
	_down.visible = false
	_death.visible = true
	if multiplayer.is_server() and not multiplayer.get_peers().is_empty():
		_death_text.text = "ТИ ЗАГИНУВ\nТи хост — гра триває для інших.\nНатисни ВИХІД, щоб піти в меню."
	else:
		_death_text.text = ("ТИ ЗАГИНУВ" if multiplayer.get_peers().is_empty() else "ТИ ЗАГИНУВ\nНіхто не встиг підняти…")

func _on_respawned() -> void:
	_death.visible = false
	_down.visible = false

func _on_exit() -> void:
	exit_pressed.emit()
