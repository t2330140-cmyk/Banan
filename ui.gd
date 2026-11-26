class_name Ui
extends RefCounted

static func stylebox(color: Color, radius: int, border_color := Color(0, 0, 0, 0), border_width := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(14)
	if border_width > 0:
		box.border_color = border_color
		box.set_border_width_all(border_width)
	return box

static func dot(color: Color) -> PanelContainer:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(7)
	var node := PanelContainer.new()
	node.custom_minimum_size = Vector2(14, 14)
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.add_theme_stylebox_override("panel", box)
	return node

static func title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", Style.FONT_TITLE)
	label.add_theme_color_override("font_color", Style.TEXT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_outline_color", Style.PRIMARY.darkened(0.65))
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_shadow_color", Color(Style.PRIMARY, 0.4))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 3)
	label.add_theme_constant_override("shadow_outline_size", 16)
	return label

static func label(text: String, size: int, color := Style.TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

static func button(text: String, accent := false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, Style.BUTTON_HEIGHT)
	button.add_theme_font_size_override("font_size", Style.FONT_BUTTON)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var base := Style.PRIMARY if accent else Color(Style.PANEL, 0.94)
	var edge := Style.PRIMARY_DEEP if accent else Style.PRIMARY.darkened(0.55)
	var glow := Color(Style.PRIMARY, 0.45) if accent else Color(0, 0, 0, 0.55)
	button.add_theme_stylebox_override("normal", _btn_box(base, edge, glow, accent, 0))
	button.add_theme_stylebox_override("hover", _btn_box(base.lightened(0.1), Style.GLOW if accent else Style.PRIMARY, Color(Style.PRIMARY, 0.6), accent, 0))
	button.add_theme_stylebox_override("pressed", _btn_box(base.darkened(0.12), Style.PRIMARY, Color(Style.PRIMARY, 0.3), accent, 3))
	button.add_theme_stylebox_override("disabled", _btn_box(Color(Style.PANEL.darkened(0.3), 0.75), Style.BORDER, Color(0, 0, 0, 0), false, 0))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.35) if not accent else Color(Style.PRIMARY_DEEP, 0.6))
	button.add_theme_constant_override("outline_size", 3)

	# Пружне натискання + легке збільшення при наведенні
	button.mouse_entered.connect(func():
		if button.disabled: return
		button.pivot_offset = button.size / 2
		button.create_tween().tween_property(button, "scale", Vector2(1.03, 1.03), 0.1).set_trans(Tween.TRANS_SINE)
	)
	button.mouse_exited.connect(func():
		button.create_tween().tween_property(button, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_SINE)
	)
	button.button_down.connect(func():
		button.pivot_offset = button.size / 2
		button.create_tween().tween_property(button, "scale", Vector2(0.95, 0.95), 0.05)
	)
	button.button_up.connect(func():
		button.create_tween().tween_property(button, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)

	var font_color := Style.BG if accent else Style.TEXT
	button.add_theme_color_override("font_color", font_color)
	button.add_theme_color_override("font_hover_color", font_color if accent else Style.GLOW)
	button.add_theme_color_override("font_pressed_color", font_color)
	button.add_theme_color_override("font_disabled_color", Style.MUTED.darkened(0.2))
	return button

# Тактична кнопка: скошені кути, товстий нижній «бортик», світіння.
static func _btn_box(color: Color, border: Color, glow: Color, accent: bool, press_shift: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.corner_radius_top_left = Style.RADIUS + 6
	box.corner_radius_bottom_right = Style.RADIUS + 6
	box.corner_radius_top_right = 4
	box.corner_radius_bottom_left = 4
	box.corner_detail = 2  # дає «рубаний» мілітарі-кут
	box.border_color = border
	box.border_width_left = 2 if accent else 1
	box.border_width_right = 2 if accent else 1
	box.border_width_top = 1 if press_shift == 0 else 2
	box.border_width_bottom = (5 - press_shift) if press_shift < 5 else 1
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 12 + press_shift
	box.content_margin_bottom = 12 - min(press_shift, 4)
	box.shadow_color = glow
	box.shadow_size = 14 if accent else 8
	box.shadow_offset = Vector2(0, 4 - press_shift)
	box.anti_aliasing = true
	return box

# Плитка розділу: назва + підпис, кольорова смужка знизу.
static func tile(text: String, hint: String, color: Color) -> Button:
	var b := button(text + "\n" + hint)
	b.custom_minimum_size = Vector2(0, 86)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 16)
	for state in ["normal", "hover", "pressed"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(state).duplicate()
		sb.border_color = color if state != "normal" else color.darkened(0.45)
		sb.border_width_bottom = 4 if state != "pressed" else 2
		b.add_theme_stylebox_override(state, sb)
	return b

# Тонка світла лінія-розділювач.
static func divider() -> Control:
	var line := ColorRect.new()
	line.color = Color(Style.PRIMARY, 0.35)
	line.custom_minimum_size = Vector2(0, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line

# Кнопка м'яко «дихає» світлом, щоб привертати увагу.
static func breathe(node: CanvasItem) -> void:
	node.ready.connect(func():
		var tw := node.create_tween().set_loops()
		tw.tween_property(node, "modulate", Color(1.18, 1.18, 1.18), 1.1).set_trans(Tween.TRANS_SINE)
		tw.tween_property(node, "modulate", Color.WHITE, 1.1).set_trans(Tween.TRANS_SINE)
	)

# Повільні іскри/попіл, що летять угору по фону.
static func add_embers(parent: Control) -> void:
	var p := CPUParticles2D.new()
	p.amount = 40
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(1200, 10)
	p.position = Vector2(640, 760)
	p.direction = Vector2(0, -1)
	p.spread = 25.0
	p.gravity = Vector2(0, -6)
	p.initial_velocity_min = 25.0
	p.initial_velocity_max = 60.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.5
	var g := Gradient.new()
	g.set_color(0, Color(Style.ACCENT, 0.0))
	g.add_point(0.2, Color(Style.ACCENT, 0.8))
	g.set_color(g.get_point_count() - 1, Color(Style.DANGER, 0.0))
	p.color_ramp = g
	parent.add_child(p)
	parent.resized.connect(func():
		p.position = Vector2(parent.size.x / 2, parent.size.y + 10)
		p.emission_rect_extents = Vector2(parent.size.x / 2, 10)
	)

# Фонова картинка меню + темна вуаль зверху (сила вуалі 0..1)
static func add_backdrop(parent: Control, dim: float) -> void:
	var base := ColorRect.new()
	base.color = Style.BG
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(base)
	if ResourceLoader.exists("res://ui/bg/menu_bg.jpg"):
		var tex := TextureRect.new()
		tex.texture = load("res://ui/bg/menu_bg.jpg")
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(tex)
		# повільний "дрейф" камери
		tex.ready.connect(func():
			tex.pivot_offset = tex.size / 2
			var tw := tex.create_tween().set_loops()
			tw.tween_property(tex, "scale", Vector2(1.08, 1.08), 14.0).set_trans(Tween.TRANS_SINE)
			tw.tween_property(tex, "scale", Vector2.ONE, 14.0).set_trans(Tween.TRANS_SINE)
		)
	var veil := ColorRect.new()
	veil.color = Color(Style.BG, dim)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(veil)
	var grad := Gradient.new()
	grad.set_color(0, Color(Style.BG, 0.0))
	grad.set_color(1, Color(Style.BG, 0.9))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.45)
	gt.fill_to = Vector2(1.1, 1.1)
	var vig := TextureRect.new()
	vig.texture = gt
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(vig)
	add_embers(parent)

static func field(placeholder: String) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	field.custom_minimum_size = Vector2(0, Style.BUTTON_HEIGHT)
	field.add_theme_font_size_override("font_size", Style.FONT_TEXT)
	field.add_theme_color_override("font_color", Style.TEXT)
	field.add_theme_color_override("font_placeholder_color", Style.MUTED)
	field.add_theme_stylebox_override("normal", stylebox(Style.PANEL, Style.RADIUS, Style.BORDER, 1))
	field.add_theme_stylebox_override("focus", stylebox(Style.PANEL, Style.RADIUS, Style.PRIMARY, 1))
	return field

static func panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := stylebox(Color(Style.PANEL, 0.9), Style.RADIUS + 2, Style.BORDER.lightened(0.15), 1)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 6
	panel.add_theme_stylebox_override("panel", sb)
	return panel

static func row(player_name: String, color: Color, is_host: bool) -> Control:
	var panel := panel()
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	panel.add_child(line)

	line.add_child(dot(color))
	line.add_child(label(player_name, Style.FONT_TEXT))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(spacer)

	if is_host:
		line.add_child(label("ХОСТ", 12, Style.ACCENT))
	return panel
