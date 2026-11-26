extends CanvasLayer

signal back
signal need_gear

const ECO := preload("res://scripts/economy.gd")

var _list: VBoxContainer
var _address: Label
var _status: Label
var _start_button: Button

func _ready() -> void:
	_build()
	Net.players_changed.connect(_refresh)
	Net.notice.connect(show_notice)
	_refresh()

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Style.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)

	box.add_child(Ui.title("ЛОБІ"))

	_address = Ui.label("", 13, Style.MUTED)
	_address.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_address)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	box.add_child(gap)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	box.add_child(_list)

	_status = Ui.label("", 14, Style.ACCENT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)

	_start_button = Ui.button("ПОЧАТИ ГРУ", true)
	_start_button.pressed.connect(_on_start)
	box.add_child(_start_button)

	var exit_button := Ui.button("ВИЙТИ")
	exit_button.pressed.connect(_on_exit)
	box.add_child(exit_button)

func show_notice(text: String) -> void:
	_status.text = text

func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()

	var ids: Array = Net.players.keys()
	ids.sort()
	for id in ids:
		var info: Dictionary = Net.players[id]
		var ok := bool(info.get("ready", false))
		_list.add_child(Ui.row(("✔  " if ok else "✖  ") + str(info.get("name", "?")) + ("  — готовий" if ok else "  — без спорядження"), info.get("color", Style.PRIMARY), int(id) == 1))
	var ready_n := 0
	for id in ids:
		if bool(Net.players[id].get("ready", false)):
			ready_n += 1
	_start_button.text = "ПОЧАТИ ГРУ  (%d/%d готові)" % [ready_n, ids.size()] if ids.size() > 1 else "ПОЧАТИ ГРУ"
	_pulse(ready_n == ids.size() and not ids.is_empty() and Net.is_host)

	_start_button.visible = Net.is_host
	if ids.is_empty():
		_status.text = "Підключення до хоста…"
		_address.text = "Адреса: " + Net.last_address
	elif Net.is_host:
		_status.text = "Гравців: " + str(ids.size()) + " з " + str(Net.MAX_PLAYERS)
		_address.text = "Друзі в цій Wi-Fi мережі побачать лобі в «Доступні лобі»"
	else:
		_status.text = "Чекаємо, поки хост почне гру"
		_address.text = "Ти в лобі хоста " + Net.last_address

var _pulse_tw: Tween = null
# Кнопка старту «дихає», коли всі готові — але стартує тільки після натискання.
func _pulse(on: bool) -> void:
	if _pulse_tw != null and _pulse_tw.is_valid():
		_pulse_tw.kill()
	_start_button.modulate = Color.WHITE
	if not on:
		return
	_pulse_tw = _start_button.create_tween().set_loops()
	_pulse_tw.tween_property(_start_button, "modulate", Color(1.25, 1.25, 1.25), 0.7).set_trans(Tween.TRANS_SINE)
	_pulse_tw.tween_property(_start_button, "modulate", Color.WHITE, 0.7).set_trans(Tween.TRANS_SINE)

func _local_addresses() -> String:
	var found := PackedStringArray()
	for addr in IP.get_local_addresses():
		if addr.contains(".") and not addr.begins_with("127."):
			found.append(addr)
	if found.is_empty():
		return "127.0.0.1"
	return ", ".join(found)

func _on_start() -> void:
	Net.try_start(randi() % 1000000, 1)

func _on_exit() -> void:
	Net.leave()
	back.emit()
