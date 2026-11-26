extends CanvasLayer
# Екран входу / реєстрації / відновлення акаунта.

signal done

var _root: Control
var _box: VBoxContainer
var _status: Label

func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	Ui.add_backdrop(_root, 0.55)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(520, 0)
	_box.add_theme_constant_override("separation", 12)
	center.add_child(_box)
	Account.kicked.connect(_on_kicked)

func start() -> void:
	visible = true
	if Account.is_logged_in():
		_show_message("Завантаження акаунта…")
		var r: Dictionary = await Account.refresh()
		if r.get("ok", false):
			_finish()
			return
		if r.get("error", "") == "network":
			_finish() # офлайн: граємо з локальною копією, синхронізуємо пізніше
			return
	_show_login()

func _finish() -> void:
	visible = false
	done.emit()

func _on_kicked(message: String) -> void:
	visible = true
	_show_login()
	_status.text = message

func _clear() -> void:
	for c in _box.get_children():
		c.queue_free()

func _header(text: String) -> void:
	_clear()
	_box.add_child(Ui.title("МЕРТВА ЗОНА"))
	var l := Ui.label(text, Style.FONT_TEXT, Style.MUTED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)

func _add_status() -> void:
	_status = Ui.label("", Style.FONT_TEXT, Style.ACCENT)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_status)

func _show_message(text: String) -> void:
	_header(text)

func _pw_field(ph: String) -> LineEdit:
	var f := Ui.field(ph)
	f.secret = true
	f.max_length = 64
	return f

func _show_login() -> void:
	_header("Увійди або створи акаунт")
	var nick := Ui.field("Нікнейм")
	nick.max_length = 14
	nick.text = Account.nickname if Account.nickname != "Гравець" else ""
	_box.add_child(nick)
	var pw := _pw_field("Пароль (мінімум 6 символів)")
	_box.add_child(pw)
	var login := Ui.button("УВІЙТИ", true)
	_box.add_child(login)
	var reg := Ui.button("СТВОРИТИ АКАУНТ")
	_box.add_child(reg)
	var rec := Ui.button("Відновити за кодом")
	_box.add_child(rec)
	_add_status()
	login.pressed.connect(func():
		_status.text = "Вхід…"
		var r: Dictionary = await Account.login(nick.text.strip_edges(), pw.text)
		if r.get("ok", false): _finish()
		else: _status.text = str(r.get("message", "Помилка")))
	reg.pressed.connect(func():
		_status.text = "Створюємо акаунт…"
		var r: Dictionary = await Account.register(nick.text.strip_edges(), pw.text)
		if r.get("ok", false): _show_code(str(r.get("recovery_code", "")))
		else: _status.text = str(r.get("message", "Помилка")))
	rec.pressed.connect(_show_recover)

func _show_code(code: String) -> void:
	_header("Акаунт створено! Твій ID: %d" % Account.short_id)
	var pretty := "%s %s %s %s %s %s" % [code.substr(0,3), code.substr(3,3), code.substr(6,3), code.substr(9,3), code.substr(12,3), code.substr(15,3)]
	var code_l := Ui.label(pretty, 34, Style.TEXT)
	code_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(code_l)
	var copy := Ui.button("СКОПІЮВАТИ КОД")
	_box.add_child(copy)
	var warn := Ui.label("УВАГА! Збережіть код відновлення акаунта. Без нього акаунт не відновити.", Style.FONT_TEXT, Color(0.95, 0.2, 0.2))
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(warn)
	var go := Ui.button("Я ЗБЕРІГ КОД — ДАЛІ", true)
	_box.add_child(go)
	_add_status()
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(code)
		_status.text = "Скопійовано!")
	go.pressed.connect(_finish)

func _show_recover() -> void:
	_header("Введи 18-значний код і новий пароль")
	var code := Ui.field("Код відновлення (18 цифр)")
	code.max_length = 24
	_box.add_child(code)
	var pw := _pw_field("Новий пароль")
	_box.add_child(pw)
	var ok := Ui.button("ВІДНОВИТИ", true)
	_box.add_child(ok)
	var back := Ui.button("Назад")
	_box.add_child(back)
	_add_status()
	ok.pressed.connect(func():
		_status.text = "Перевіряємо…"
		var r: Dictionary = await Account.recover(code.text, pw.text)
		if r.get("ok", false): _finish()
		else: _status.text = str(r.get("message", "Помилка")))
	back.pressed.connect(_show_login)
