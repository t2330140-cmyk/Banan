extends CanvasLayer

var _message := "Завантаження"
var _label: Label
var _bar: ProgressBar
var _time := 0.0

func set_message(text: String) -> void:
	_message = text
	if _label != null:
		_label.text = text

func set_active(active: bool) -> void:
	visible = active
	set_process(active)
	if active:
		_time = 0.0
		if _bar != null:
			_bar.value = 0.0

func _ready() -> void:
	layer = 100
	var bg := ColorRect.new()
	bg.color = Style.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(center)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(320, 0)
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)

	box.add_child(Ui.title("МЕРТВА ЗОНА"))
	_label = Ui.label(_message, Style.FONT_TEXT, Style.MUTED)
	box.add_child(_label)

	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(0, 8)
	_bar.show_percentage = false
	_bar.max_value = 100
	_bar.value = 0

	var track := StyleBoxFlat.new()
	track.bg_color = Style.PANEL
	track.set_corner_radius_all(6)

	var fill := StyleBoxFlat.new()
	fill.bg_color = Style.PRIMARY
	fill.set_corner_radius_all(6)

	_bar.add_theme_stylebox_override("background", track)
	_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_bar)

func _process(delta: float) -> void:
	_time += delta
	_bar.value = fmod(_time * 55.0, 100.0)
