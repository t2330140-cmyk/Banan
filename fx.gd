extends RefCounted

# Ефекти: вибух, дим. Використання:
#   const FX := preload("res://scripts/fx.gd")
#   FX.explosion(game, позиція, радіус)

static func _material(color: Color, glow: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		mat.roughness = 1.0
	return mat

static func _sphere(radius: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 10
	s.rings = 5
	return s

static func explosion(parent: Node, pos: Vector3, radius: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return

	# Спалах світла
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.omni_range = radius * 2.6
	light.light_energy = 9.0
	parent.add_child(light)
	light.global_position = pos + Vector3.UP * 0.8
	var lt := light.create_tween()
	lt.tween_property(light, "light_energy", 0.0, 0.6)
	lt.tween_callback(light.queue_free)

	# Вогняна куля з трьох шарів
	for i in 3:
		var ball := MeshInstance3D.new()
		ball.mesh = _sphere(0.5)
		var mat := _material(Color(1.0, 0.8 - i * 0.22, 0.3 - i * 0.1, 0.95), true)
		ball.material_override = mat
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(ball)
		ball.global_position = pos + Vector3(randf_range(-0.5, 0.5), 0.5 + i * 0.35, randf_range(-0.5, 0.5))
		ball.scale = Vector3.ONE * 0.3
		var size := radius * (0.75 - i * 0.15)
		var t := ball.create_tween()
		t.set_parallel(true)
		t.tween_property(ball, "scale", Vector3.ONE * size, 0.22 + i * 0.07).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(mat, "albedo_color:a", 0.0, 0.45 + i * 0.12).set_delay(0.1)
		t.chain().tween_callback(ball.queue_free)

	# Чорний дим
	for i in 7:
		var offset := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * radius * 0.25
		smoke_puff(parent, pos + offset + Vector3.UP * 0.6, Color(0.12, 0.11, 0.1, 0.8), radius * 0.35, randf_range(4.0, 7.0), randf_range(2.0, 3.2), false)

	# Уламки
	var debris_mat := _material(Color(0.15, 0.12, 0.1, 1.0), false)
	var debris_mesh := BoxMesh.new()
	debris_mesh.size = Vector3(0.16, 0.08, 0.2)
	for i in 10:
		var piece := MeshInstance3D.new()
		piece.mesh = debris_mesh
		piece.material_override = debris_mat
		parent.add_child(piece)
		var start := pos + Vector3.UP * 0.6
		piece.global_position = start
		var vel := Vector3(randf_range(-1.0, 1.0), randf_range(0.8, 1.6), randf_range(-1.0, 1.0)).normalized() * randf_range(6.0, 11.0)
		var spin := Vector3(randf(), randf(), randf()) * 12.0
		var fly := func(k: float) -> void:
			if is_instance_valid(piece):
				piece.global_position = start + vel * k + Vector3.DOWN * 13.0 * k * k
				piece.rotation = spin * k
		var pt := piece.create_tween()
		pt.tween_method(fly, 0.0, 1.0, 1.0)
		pt.tween_callback(piece.queue_free)

	# Опіковий слід на землі
	var grad := Gradient.new()
	grad.set_color(0, Color(0.04, 0.03, 0.02, 0.9))
	grad.set_color(1, Color(0.04, 0.03, 0.02, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var decal := Decal.new()
	decal.size = Vector3(radius * 1.1, 4.0, radius * 1.1)
	decal.texture_albedo = tex
	parent.add_child(decal)
	decal.global_position = pos
	var dt := decal.create_tween()
	dt.tween_interval(18.0)
	dt.tween_property(decal, "modulate:a", 0.0, 5.0)
	dt.tween_callback(decal.queue_free)

	Sfx.play_at(parent, "explosion", pos, 6.0, 14.0, 180.0)

static func smoke_puff(parent: Node, pos: Vector3, color: Color, size := 0.7, rise := 3.5, life := 2.4, glow := false) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var puff := MeshInstance3D.new()
	puff.mesh = _sphere(0.5)
	var mat := _material(color, glow)
	puff.material_override = mat
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(puff)
	puff.global_position = pos
	puff.scale = Vector3.ONE * size * 0.5
	var t := puff.create_tween()
	t.set_parallel(true)
	t.tween_property(puff, "global_position", pos + Vector3(randf_range(-0.8, 0.8), rise, randf_range(-0.8, 0.8)), life).set_ease(Tween.EASE_OUT)
	t.tween_property(puff, "scale", Vector3.ONE * size * 2.2, life)
	t.tween_property(mat, "albedo_color:a", 0.0, life).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(puff.queue_free)

# Кислотний плювок: зелена кулька летить по дузі і розбризкується.
static func spit(parent: Node, from: Vector3, to: Vector3, duration: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var ball := MeshInstance3D.new()
	ball.mesh = _sphere(0.18)
	ball.material_override = _material(Color(0.5, 1.0, 0.2, 0.95), true)
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ball)
	ball.global_position = from
	var arc := maxf(2.0, from.distance_to(to) * 0.25)
	var fly := func(k: float) -> void:
		if is_instance_valid(ball):
			ball.global_position = from.lerp(to, k) + Vector3.UP * arc * 4.0 * k * (1.0 - k)
	var t := ball.create_tween()
	t.tween_method(fly, 0.0, 1.0, duration)
	t.tween_callback(ball.queue_free)
	Sfx.play_at(parent, "spit", from, 0.0, 6.0, 50.0)
	var splash := func() -> void:
		if parent.is_inside_tree():
			for i in 5:
				smoke_puff(parent, to + Vector3(randf_range(-0.6, 0.6), 0.1, randf_range(-0.6, 0.6)), Color(0.45, 0.95, 0.2, 0.7), 0.7, 0.8, 1.4, true)
			Sfx.play_at(parent, "impact_flesh", to, 0.0, 5.0, 40.0, 1.4)
	parent.get_tree().create_timer(duration).timeout.connect(splash)

# Ударна хвиля від тупоту Танка: кільце пилу по землі.
static func shockwave(parent: Node, pos: Vector3, radius: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.8
	torus.outer_radius = 1.0
	ring.mesh = torus
	var mat := _material(Color(0.55, 0.5, 0.4, 0.8), false)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.global_position = pos + Vector3.UP * 0.2
	ring.scale = Vector3(0.5, 0.4, 0.5)
	var t := ring.create_tween()
	t.set_parallel(true)
	t.tween_property(ring, "scale", Vector3(radius, 0.6, radius), 0.45).set_ease(Tween.EASE_OUT)
	t.tween_property(mat, "albedo_color:a", 0.0, 0.5)
	t.chain().tween_callback(ring.queue_free)
	for i in 8:
		var a := TAU * i / 8.0
		smoke_puff(parent, pos + Vector3(cos(a), 0.2, sin(a)) * 1.5, Color(0.5, 0.45, 0.38, 0.6), 1.0, 1.2, 1.4)
	Sfx.play_at(parent, "explosion", pos, 2.0, 12.0, 120.0, 0.5)
