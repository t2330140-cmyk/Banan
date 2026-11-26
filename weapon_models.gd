extends RefCounted

# Моделі зброї від першої особи. Кожна модель — Node3D з маркером "Muzzle" (дуло).

static func _part(parent: Node3D, cylinder: bool, dims: Vector3, pos: Vector3, mat: Material, along_z := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	if cylinder:
		var cyl := CylinderMesh.new()
		cyl.top_radius = dims.x
		cyl.bottom_radius = dims.z if dims.z > 0.0 else dims.x
		cyl.height = dims.y
		cyl.radial_segments = 12
		part.mesh = cyl
		if along_z:
			part.rotation_degrees.x = 90.0
	else:
		var box := BoxMesh.new()
		box.size = dims
		part.mesh = box
	part.material_override = mat
	part.position = pos
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

static func _mat(color: Color, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	return m

static func _muzzle(root: Node3D, z: float, y := 0.015) -> void:
	var m := Marker3D.new()
	m.name = "Muzzle"
	m.position = Vector3(0, y, z)
	root.add_child(m)

# ---------- СКІНИ АК-47 ----------
# Ключ — точна назва скіна з economy.gd. metal / wood / mag / accent — кольори частин.
# pattern — узор на ВСЬОМУ автоматі: 0 чистий, 1 камуфляж, 2 тигрові смуги, 3 карбон, 4 тріщини (лава),
# 5 цифровий камуфляж, 6 дамаська сталь, 7 неонові схеми, 8 гравіювання, 9 луска дракона.
# scale — розмір узору, glow — світіння узору.
const AK_SKINS := {
	"": { "metal": Color(0.13, 0.14, 0.15), "wood": Color(0.42, 0.24, 0.11), "mag": Color(0.16, 0.16, 0.17), "accent": Color(0.2, 0.2, 0.21), "metallic": 0.6, "glow": 0.0, "pattern": 0, "scale": 20.0 },
	"Скін АК «Іржа»": { "metal": Color(0.45, 0.24, 0.1), "wood": Color(0.3, 0.18, 0.09), "mag": Color(0.62, 0.36, 0.14), "accent": Color(0.2, 0.12, 0.07), "metallic": 0.3, "glow": 0.0, "pattern": 1, "scale": 22.0 },
	"Скін АК «Біохазард»": { "metal": Color(0.1, 0.11, 0.08), "wood": Color(0.85, 0.75, 0.08), "mag": Color(0.12, 0.13, 0.1), "accent": Color(0.4, 0.95, 0.15), "metallic": 0.4, "glow": 1.4, "pattern": 2, "scale": 14.0 },
	"Скін АК «Кривавий місяць»": { "metal": Color(0.07, 0.04, 0.04), "wood": Color(0.25, 0.02, 0.02), "mag": Color(0.12, 0.03, 0.03), "accent": Color(0.95, 0.08, 0.06), "metallic": 0.5, "glow": 2.2, "pattern": 4, "scale": 16.0 },
	"Скін АК «Золотий череп»": { "metal": Color(0.95, 0.72, 0.25), "wood": Color(0.12, 0.09, 0.07), "mag": Color(0.9, 0.68, 0.2), "accent": Color(0.35, 0.22, 0.05), "metallic": 1.0, "glow": 0.0, "pattern": 8, "scale": 26.0 },
	"Скін АК «Неон»": { "metal": Color(0.04, 0.04, 0.07), "wood": Color(0.07, 0.06, 0.11), "mag": Color(0.05, 0.05, 0.09), "accent": Color(0.1, 0.9, 1.0), "metallic": 0.5, "glow": 3.0, "pattern": 7, "scale": 18.0 },
	"Скін АК «Лісовий камуфляж»": { "metal": Color(0.22, 0.27, 0.15), "wood": Color(0.38, 0.32, 0.18), "mag": Color(0.12, 0.14, 0.08), "accent": Color(0.08, 0.09, 0.06), "metallic": 0.1, "glow": 0.0, "pattern": 1, "scale": 16.0 },
	"Скін АК «Арктика»": { "metal": Color(0.88, 0.9, 0.93), "wood": Color(0.62, 0.68, 0.74), "mag": Color(0.35, 0.4, 0.46), "accent": Color(0.4, 0.75, 1.0), "metallic": 0.3, "glow": 0.0, "pattern": 5, "scale": 20.0 },
	"Скін АК «Лава»": { "metal": Color(0.05, 0.035, 0.03), "wood": Color(0.1, 0.05, 0.03), "mag": Color(0.07, 0.04, 0.03), "accent": Color(1.0, 0.42, 0.05), "metallic": 0.4, "glow": 3.2, "pattern": 4, "scale": 12.0 },
	"Скін АК «Токсин»": { "metal": Color(0.08, 0.1, 0.08), "wood": Color(0.15, 0.3, 0.1), "mag": Color(0.1, 0.14, 0.08), "accent": Color(0.7, 1.0, 0.1), "metallic": 0.6, "glow": 1.8, "pattern": 6, "scale": 10.0 },
	"Скін АК «Дракон»": { "metal": Color(0.03, 0.25, 0.15), "wood": Color(0.05, 0.4, 0.22), "mag": Color(0.02, 0.18, 0.1), "accent": Color(1.0, 0.82, 0.3), "metallic": 0.9, "glow": 0.8, "pattern": 9, "scale": 24.0 },
}

const SKIN_SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 col_a : source_color = vec3(0.2);
uniform vec3 col_b : source_color = vec3(0.5);
uniform vec3 col_c : source_color = vec3(0.1);
uniform int pattern = 0;
uniform float scale = 20.0;
uniform float metal = 0.5;
uniform float rough = 0.4;
uniform float glow = 0.0;
uniform float grain = 0.0;
varying vec3 opos;

void vertex() { opos = VERTEX; }

float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y);
	float b = mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y);
	return mix(a, b, f.z);
}
float fbm(vec3 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * n3(p); p *= 2.03; a *= 0.5; } return v; }
vec3 vor(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); float d1 = 9.0; float d2 = 9.0; float id = 0.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 g = vec3(float(x), float(y), float(z));
		vec3 o = vec3(h3(i + g), h3(i + g + 17.0), h3(i + g + 41.0));
		float d = length(g + o - f);
		if (d < d1) { d2 = d1; d1 = d; id = h3(i + g + 7.0); } else if (d < d2) { d2 = d; }
	}
	return vec3(d1, d2, id);
}

void fragment() {
	vec3 p = opos * scale;
	vec3 c = col_a;
	float m = 0.0;
	if (pattern == 1) {
		float n = fbm(p * 0.5 + vec3(3.1));
		float n2 = fbm(p * 0.9 + vec3(9.7));
		c = n < 0.45 ? col_a : col_b;
		if (n2 > 0.6) { c = col_c; }
	} else if (pattern == 2) {
		float s = sin(p.z * 2.2 + p.y * 1.3 + fbm(p * 0.7) * 7.0);
		m = smoothstep(0.45, 0.6, s);
		c = mix(col_a, col_b, m);
		c = mix(c, col_c, smoothstep(0.2, 0.3, s) * (1.0 - m) * 0.8);
	} else if (pattern == 3) {
		vec2 q = vec2(p.z + p.x, p.y) * 2.5;
		float cell = mod(floor(q.x) + floor(q.y), 2.0);
		float w = cell > 0.5 ? abs(sin(fract(q.x) * 3.14159)) : abs(sin(fract(q.y) * 3.14159));
		c = mix(col_a, col_b, w * 0.6);
	} else if (pattern == 4) {
		vec3 v = vor(p * 0.8);
		float e = v.y - v.x;
		m = 1.0 - smoothstep(0.0, 0.09, e);
		float hot = 1.0 - smoothstep(0.0, 0.25, e);
		c = mix(col_a, col_c, v.z * 0.6);
		c = mix(c, col_b * 0.6, hot * 0.5);
		c = mix(c, col_b, m);
	} else if (pattern == 5) {
		vec3 q = floor(p * 1.4);
		float n = fbm(q * 0.3);
		c = n < 0.42 ? col_a : (n < 0.55 ? col_b : col_c);
	} else if (pattern == 6) {
		float s = sin((p.z * 0.8 + fbm(p * 0.4) * 5.0 + p.y * 0.3) * 6.0);
		c = mix(col_a, col_c, s * 0.5 + 0.5);
		m = smoothstep(0.92, 1.0, s);
		c = mix(c, col_b, m);
	} else if (pattern == 7) {
		vec2 q = vec2(p.z + p.x * 0.5, p.y) * 1.3;
		vec2 g = fract(q); vec2 id = floor(q);
		float r = h3(vec3(id, 1.0));
		float line = r > 0.5 ? 1.0 - smoothstep(0.03, 0.07, abs(g.y - 0.5)) : 1.0 - smoothstep(0.03, 0.07, abs(g.x - 0.5));
		float dotm = 1.0 - smoothstep(0.08, 0.13, length(g - 0.5));
		m = max(line * step(0.25, h3(vec3(id, 5.0))), dotm * step(0.6, r));
		c = mix(col_a, col_b, m);
	} else if (pattern == 8) {
		vec2 q = vec2(p.z + p.x * 0.3, p.y) * 0.9;
		vec2 g = fract(q) - 0.5;
		float ring = sin(length(g) * 34.0 + atan(g.y, g.x) * 2.0);
		float eng = smoothstep(0.75, 0.95, ring);
		c = mix(col_a, col_c, eng);
		c *= 0.85 + 0.3 * n3(p * 3.0);
	} else if (pattern == 9) {
		vec3 v = vor(vec3(p.z, p.y * 1.4, p.x) * 0.9);
		float e = v.y - v.x;
		float edge = 1.0 - smoothstep(0.0, 0.07, e);
		c = mix(col_a, col_c, v.x);
		m = edge;
		c = mix(c, col_b, edge);
	}
	if (grain > 0.0) {
		float g = n3(vec3(opos.x * 60.0, opos.y * 60.0, opos.z * 4.0)) * 0.6 + n3(vec3(opos.x * 200.0, opos.y * 200.0, opos.z * 12.0)) * 0.4;
		c *= mix(1.0, 0.7 + 0.5 * g, grain);
	}
	float wear = fbm(opos * 140.0);
	float scr = smoothstep(0.66, 0.72, wear);
	c = mix(c, c * 0.75 + vec3(0.08), scr * 0.5);
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = clamp(rough + (wear - 0.5) * 0.25 - scr * 0.15, 0.05, 1.0);
	EMISSION = col_b * glow * m;
}
"""
static var _skin_shader: Shader = null

# Матеріал з узором скіна. part: "metal", "dark", "wood", "mag".
static func _skin_mat(sk: Dictionary, part: String) -> ShaderMaterial:
	if _skin_shader == null:
		_skin_shader = Shader.new()
		_skin_shader.code = SKIN_SHADER_CODE
	var m := ShaderMaterial.new()
	m.shader = _skin_shader
	var mt: float = sk["metallic"]
	var pat: int = sk.get("pattern", 0)
	var a: Color = sk["metal"]
	var c: Color = sk["mag"]
	var rough := 0.38
	var metal := maxf(mt, 0.55)
	var grain := 0.0
	match part:
		"dark":
			a = Color(sk["metal"]).darkened(0.3)
			c = Color(sk["mag"]).darkened(0.3)
			rough = 0.45
		"wood":
			a = sk["wood"]
			c = sk["metal"]
			rough = 0.5
			metal = mt * 0.5 if pat != 0 else 0.0
			grain = 1.0 if pat == 0 else 0.35
		"mag":
			a = sk["mag"]
			c = sk["wood"]
			metal = mt * 0.8
			rough = 0.45
	m.set_shader_parameter("col_a", a)
	m.set_shader_parameter("col_b", sk["accent"])
	m.set_shader_parameter("col_c", c)
	m.set_shader_parameter("pattern", pat)
	m.set_shader_parameter("scale", sk.get("scale", 20.0))
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("glow", sk["glow"])
	m.set_shader_parameter("grain", grain)
	return m

static func is_ak_skin(skin_name: String) -> bool:
	return skin_name != "" and AK_SKINS.has(skin_name)

static func _glow_mat(color: Color, metal: float, rough: float, glow: float) -> StandardMaterial3D:
	var m := _mat(color, metal, rough)
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m

# ---------- Реалістична геометрія: витягування 2D-профілів у 3D ----------
static var _grain_tex: NoiseTexture2D = null
static var _steel_tex: NoiseTexture2D = null

static func _noise_tex(freq: float, fractal: int, stretch: bool) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_PERLIN if stretch else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = fractal
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	var g := Gradient.new()
	g.set_color(0, Color(0.62, 0.62, 0.62) if stretch else Color(0.82, 0.82, 0.82))
	g.set_color(1, Color(1, 1, 1))
	t.color_ramp = g
	return t

# Дерево з волокнами: шум, розтягнутий уздовж зброї.
static func _wood_mat(color: Color) -> StandardMaterial3D:
	if _grain_tex == null:
		_grain_tex = _noise_tex(0.035, 3, true)
	var m := _mat(color, 0.0, 0.5)
	m.albedo_texture = _grain_tex
	m.uv1_scale = Vector3(1.5, 14.0, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

# Воронована сталь з легкими потертостями.
static func _steel_mat(color: Color, metal: float, rough: float) -> StandardMaterial3D:
	if _steel_tex == null:
		_steel_tex = _noise_tex(0.08, 4, false)
	var m := _mat(color, metal, rough)
	m.albedo_texture = _steel_tex
	m.uv1_scale = Vector3(6.0, 6.0, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5

# side == true: профіль збоку (z, y), товщина по X.  side == false: переріз (x, y), довжина по Z.
static func _to3(p: Vector2, d: float, side: bool) -> Vector3:
	return Vector3(d, p.y, p.x) if side else Vector3(p.x, p.y, d)

static func _n3(n: Vector2, side: bool) -> Vector3:
	return Vector3(0, n.y, n.x) if side else Vector3(n.x, n.y, 0)

static func _extrude(parent: Node3D, poly: PackedVector2Array, d0: float, d1: float, side: bool, mat: Material, smooth := false) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wsign := 1.0 if _area(poly) > 0.0 else -1.0
	var cnt := poly.size()
	var edge_n: Array[Vector2] = []
	for i in cnt:
		var e := poly[(i + 1) % cnt] - poly[i]
		edge_n.append(Vector2(e.y, -e.x).normalized() * wsign)
	var uvk := 4.0
	# Стінки
	for i in cnt:
		var j := (i + 1) % cnt
		var a := poly[i]
		var b := poly[j]
		var na := edge_n[i]
		var nb := edge_n[i]
		if smooth:
			na = (edge_n[i] + edge_n[(i - 1 + cnt) % cnt]).normalized()
			nb = (edge_n[i] + edge_n[j]).normalized()
		var ua := float(i) / cnt
		var ub := float(i + 1) / cnt
		var quad := [[a, d0, na, Vector2(d0 * uvk, ua)], [b, d0, nb, Vector2(d0 * uvk, ub)], [b, d1, nb, Vector2(d1 * uvk, ub)],
			[a, d0, na, Vector2(d0 * uvk, ua)], [b, d1, nb, Vector2(d1 * uvk, ub)], [a, d1, na, Vector2(d1 * uvk, ua)]]
		for v in quad:
			st.set_normal(_n3(v[2], side))
			st.set_uv(v[3] if side else Vector2(v[3].x, v[3].y))
			st.add_vertex(_to3(v[0], v[1], side))
	# Торці
	var tris := Geometry2D.triangulate_polygon(poly)
	for cap in [[d0, -1.0], [d1, 1.0]]:
		var nn := Vector3(cap[1], 0, 0) if side else Vector3(0, 0, cap[1])
		for k in tris:
			var p := poly[k]
			st.set_normal(nn)
			st.set_uv(p * uvk)
			st.add_vertex(_to3(p, cap[0], side))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _side(parent: Node3D, pts: Array, width: float, mat: Material, x := 0.0) -> MeshInstance3D:
	return _extrude(parent, PackedVector2Array(pts), x - width * 0.5, x + width * 0.5, true, mat)

# Заокруглений прямокутник (переріз)
static func _rrect(cx: float, cy: float, w: float, h: float, r: float, seg := 4) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var corners := [Vector2(cx + w * 0.5 - r, cy + h * 0.5 - r), Vector2(cx - w * 0.5 + r, cy + h * 0.5 - r),
		Vector2(cx - w * 0.5 + r, cy - h * 0.5 + r), Vector2(cx + w * 0.5 - r, cy - h * 0.5 + r)]
	for c in 4:
		for k in seg + 1:
			var ang := PI * 0.5 * c + PI * 0.5 * float(k) / seg
			pts.append(corners[c] + Vector2(cos(ang), sin(ang)) * r)
	return pts

static func _tube(parent: Node3D, r: float, z0: float, z1: float, y: float, mat: Material, x := 0.0, seg := 16) -> MeshInstance3D:
	var pts := PackedVector2Array()
	for k in seg:
		var ang := TAU * k / seg
		pts.append(Vector2(x + cos(ang) * r, y + sin(ang) * r))
	return _extrude(parent, pts, z0, z1, false, mat, true)

static func _arc_mag() -> PackedVector2Array:
	# Вигнутий «ріжок»: дуги з центром попереду й нижче горловини.
	var c := Vector2(-0.43, -0.04)
	var pts := PackedVector2Array()
	var steps := 10
	for k in steps + 1:
		var t := deg_to_rad(-31.0 * k / steps)
		pts.append(c + Vector2(cos(t), sin(t)) * 0.39)
	for k in range(steps, -1, -1):
		var t := deg_to_rad(-33.0 * k / steps)
		pts.append(c + Vector2(cos(t), sin(t)) * 0.318)
	return pts

# Автомат Калашникова (АК-47) з вибраним скіном.
static func _build_ak(root: Node3D, skin_name: String) -> void:
	var sk: Dictionary = AK_SKINS.get(skin_name, AK_SKINS[""])
	var mt: float = sk["metallic"]
	var metal := _skin_mat(sk, "metal")
	var dark := _skin_mat(sk, "dark")
	var wood := _skin_mat(sk, "wood")
	var mag := _skin_mat(sk, "mag")
	var accent := _glow_mat(sk["accent"], mt, 0.35, sk["glow"])
	accent.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Ствольна коробка (штампована) і кришка зі скосом ззаду
	_side(root, [Vector2(-0.17, -0.04), Vector2(0.2, -0.04), Vector2(0.2, 0.028), Vector2(0.185, 0.036), Vector2(-0.17, 0.036)], 0.05, metal)
	var cover := PackedVector2Array()
	for k in 13:
		var ang := PI * k / 12.0
		cover.append(Vector2(cos(ang) * 0.026, 0.036 + sin(ang) * 0.02))
	_extrude(root, cover, -0.115, 0.17, false, dark, true)
	_side(root, [Vector2(0.17, 0.036), Vector2(0.2, 0.028), Vector2(0.2, 0.036), Vector2(0.17, 0.056)], 0.03, dark)   # фіксатор кришки
	for z in [-0.14, -0.1, 0.13, 0.17]:  # заклепки
		for sx in [-1.0, 1.0]:
			var rv := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.0045
			sm.height = 0.009
			rv.mesh = sm
			rv.material_override = dark
			rv.position = Vector3(sx * 0.025, -0.02, z)
			root.add_child(rv)
	# Рукоятка затвора і перевідник
	_tube(root, 0.0055, -0.035, -0.015, 0.02, accent, 0.032, 10)
	var knob := MeshInstance3D.new()
	var ks := SphereMesh.new()
	ks.radius = 0.009
	ks.height = 0.016
	knob.mesh = ks
	knob.material_override = accent
	knob.position = Vector3(0.042, 0.02, -0.025)
	root.add_child(knob)
	_side(root, [Vector2(-0.02, 0.025), Vector2(0.12, 0.022), Vector2(0.12, 0.012), Vector2(0.0, 0.006), Vector2(-0.03, 0.012)], 0.004, accent, 0.027)
	# Цільова планка
	_side(root, [Vector2(-0.17, 0.036), Vector2(-0.1, 0.036), Vector2(-0.105, 0.058), Vector2(-0.125, 0.066), Vector2(-0.165, 0.052)], 0.034, dark)
	# Ствол, шомпол, газова трубка
	_tube(root, 0.0115, -0.6, -0.17, 0.008, metal)
	_tube(root, 0.0038, -0.56, -0.2, -0.016, dark, 0.0, 8)
	_tube(root, 0.0125, -0.43, -0.17, 0.042, dark)
	# Цівка та накладка з дерева
	_extrude(root, _rrect(0.0, -0.022, 0.058, 0.052, 0.017), -0.4, -0.17, false, wood, true)
	var top := PackedVector2Array()
	for k in 13:
		var ang := PI * k / 12.0
		top.append(Vector2(cos(ang) * 0.024, 0.04 + sin(ang) * 0.018))
	_extrude(root, top, -0.39, -0.2, false, wood, true)
	_extrude(root, _rrect(0.0, -0.022, 0.062, 0.058, 0.012), -0.17, -0.155, false, dark, true)   # передній бугель
	# Газова камера і мушка
	_side(root, [Vector2(-0.425, -0.008), Vector2(-0.455, -0.008), Vector2(-0.46, 0.055), Vector2(-0.43, 0.058)], 0.03, dark)
	_side(root, [Vector2(-0.515, -0.006), Vector2(-0.555, -0.006), Vector2(-0.555, 0.03), Vector2(-0.548, 0.07), Vector2(-0.538, 0.07), Vector2(-0.53, 0.03)], 0.026, dark)
	_tube(root, 0.0025, -0.545, -0.541, 0.06, accent, 0.0, 6)
	# Дульний компенсатор зі скосом
	_side(root, [Vector2(-0.6, -0.004), Vector2(-0.64, -0.004), Vector2(-0.645, 0.02), Vector2(-0.6, 0.021)], 0.03, accent)
	# Вигнутий магазин з ребрами
	_extrude(root, _arc_mag(), -0.017, 0.017, true, mag)
	_side(root, [Vector2(-0.12, -0.04), Vector2(-0.035, -0.04), Vector2(-0.038, -0.05), Vector2(-0.118, -0.05)], 0.038, accent)
	_extrude(root, _arc_mag(), -0.019, -0.012, true, dark)
	_extrude(root, _arc_mag(), 0.012, 0.019, true, dark)
	_side(root, [Vector2(-0.091, -0.243), Vector2(-0.168, -0.21), Vector2(-0.173, -0.221), Vector2(-0.096, -0.254)], 0.04, dark)   # кришка магазина
	# Спускова скоба і гачок
	_side(root, [Vector2(-0.01, -0.04), Vector2(-0.002, -0.04), Vector2(0.004, -0.08), Vector2(0.062, -0.08), Vector2(0.07, -0.04), Vector2(0.078, -0.04), Vector2(0.07, -0.09), Vector2(-0.002, -0.09)], 0.012, dark)
	_side(root, [Vector2(0.028, -0.04), Vector2(0.036, -0.04), Vector2(0.03, -0.072), Vector2(0.022, -0.068)], 0.006, accent)
	# Пістолетна рукоятка
	_side(root, [Vector2(0.075, -0.04), Vector2(0.125, -0.04), Vector2(0.158, -0.168), Vector2(0.14, -0.178), Vector2(0.11, -0.176), Vector2(0.083, -0.085)], 0.034, wood)
	# Дерев'яний приклад
	_side(root, [Vector2(0.2, 0.03), Vector2(0.2, -0.036), Vector2(0.26, -0.052), Vector2(0.462, -0.112), Vector2(0.462, 0.018), Vector2(0.43, 0.026), Vector2(0.27, 0.03)], 0.04, wood)
	_side(root, [Vector2(0.462, -0.116), Vector2(0.476, -0.116), Vector2(0.476, 0.02), Vector2(0.462, 0.02)], 0.042, dark)   # затильник
	_side(root, [Vector2(0.2, 0.032), Vector2(0.26, 0.032), Vector2(0.26, -0.054), Vector2(0.2, -0.038)], 0.044, dark)       # кріплення
	# --- Додаткові деталі для реалізму ---
	# Ребра жорсткості на кришці ствольної коробки
	for z in [-0.09, -0.05, -0.01, 0.03, 0.07, 0.11, 0.15]:
		_extrude(root, _rrect(0.0, 0.056, 0.012, 0.006, 0.0025, 2), z, z + 0.006, false, dark, true)
	# Виштамповка над магазином і отвори на боках коробки
	for sx in [-1.0, 1.0]:
		_side(root, [Vector2(-0.13, -0.035), Vector2(-0.03, -0.035), Vector2(-0.03, 0.0), Vector2(-0.13, 0.0)], 0.003, dark, sx * 0.0255)
		_tube(root, 0.003, 0.05, 0.07, -0.025, dark, sx * 0.025, 8)
	# Розкладка прицілу (секторний приціл)
	_side(root, [Vector2(-0.165, 0.052), Vector2(-0.08, 0.058), Vector2(-0.08, 0.064), Vector2(-0.165, 0.06)], 0.02, metal)
	_side(root, [Vector2(-0.09, 0.064), Vector2(-0.082, 0.064), Vector2(-0.082, 0.074), Vector2(-0.09, 0.074)], 0.024, accent)
	# Пальцеві виїмки на нижній цівці
	for z in [-0.36, -0.32, -0.28, -0.24]:
		_extrude(root, _rrect(0.0, -0.05, 0.06, 0.004, 0.0015, 2), z, z + 0.012, false, dark, true)
	# Хомут газової трубки і вентиляційні отвори
	for z in [-0.37, -0.31, -0.25]:
		for sx in [-1.0, 1.0]:
			_tube(root, 0.0035, z, z + 0.012, 0.042, dark, sx * 0.022, 8)
	# Антабки для ременя
	_side(root, [Vector2(-0.44, -0.01), Vector2(-0.45, -0.01), Vector2(-0.452, -0.03), Vector2(-0.438, -0.03)], 0.004, dark, 0.016)
	_side(root, [Vector2(0.4, -0.098), Vector2(0.415, -0.103), Vector2(0.42, -0.125), Vector2(0.405, -0.12)], 0.006, dark)
	# Виїмки-насічки на рукоятці
	for k in 4:
		var t := float(k) / 4.0
		_side(root, [Vector2(0.088 + t * 0.06, -0.09 - t * 0.065), Vector2(0.093 + t * 0.06, -0.09 - t * 0.065), Vector2(0.095 + t * 0.06, -0.1 - t * 0.065), Vector2(0.09 + t * 0.06, -0.1 - t * 0.065)], 0.036, dark)
	_muzzle(root, -0.66, 0.008)

static func build(kind: String, skin_name := "") -> Node3D:
	var root := Node3D.new()
	root.name = kind
	var metal := _mat(Color(0.13, 0.14, 0.15), 0.6, 0.45)
	var polymer := _mat(Color(0.24, 0.21, 0.16), 0.0, 0.8)
	var wood := _mat(Color(0.42, 0.26, 0.13), 0.0, 0.6)
	match kind:
		"shotgun":
			_part(root, false, Vector3(0.07, 0.1, 0.3), Vector3(0, 0, 0.02), metal)            # ствольна коробка
			_part(root, true, Vector3(0.02, 0.5, 0.0), Vector3(0, 0.025, -0.36), metal, true)  # ствол
			_part(root, true, Vector3(0.017, 0.42, 0.0), Vector3(0, -0.02, -0.32), metal, true) # трубчастий магазин
			_part(root, false, Vector3(0.065, 0.06, 0.16), Vector3(0, -0.025, -0.24), wood)    # цівка-помпа
			_part(root, false, Vector3(0.05, 0.12, 0.06), Vector3(0, -0.09, 0.12), wood)       # рукоятка
			_part(root, false, Vector3(0.06, 0.1, 0.24), Vector3(0, -0.02, 0.3), wood)         # приклад
			_part(root, false, Vector3(0.012, 0.02, 0.012), Vector3(0, 0.055, -0.58), metal)   # мушка
			_muzzle(root, -0.62, 0.025)
		"sniper":
			_part(root, false, Vector3(0.065, 0.09, 0.36), Vector3(0, 0, 0.0), metal)
			_part(root, true, Vector3(0.015, 0.62, 0.0), Vector3(0, 0.015, -0.48), metal, true)
			_part(root, true, Vector3(0.025, 0.08, 0.0), Vector3(0, 0.015, -0.8), metal, true)   # дульне гальмо
			_part(root, true, Vector3(0.028, 0.3, 0.0), Vector3(0, 0.1, -0.02), metal, true)     # оптика
			_part(root, true, Vector3(0.036, 0.05, 0.0), Vector3(0, 0.1, -0.17), metal, true)
			_part(root, true, Vector3(0.033, 0.05, 0.0), Vector3(0, 0.1, 0.13), metal, true)
			_part(root, false, Vector3(0.02, 0.05, 0.04), Vector3(0, 0.06, -0.02), metal)       # кріплення
			_part(root, false, Vector3(0.05, 0.03, 0.03), Vector3(0.05, 0.02, 0.1), metal)       # затвор
			_part(root, false, Vector3(0.05, 0.12, 0.06), Vector3(0, -0.09, 0.12), polymer)
			_part(root, false, Vector3(0.06, 0.11, 0.3), Vector3(0, -0.02, 0.32), polymer)
			_part(root, false, Vector3(0.05, 0.08, 0.06), Vector3(0, -0.08, -0.06), polymer)     # магазин
			_muzzle(root, -0.86)
		"rpg":
			_part(root, true, Vector3(0.055, 0.95, 0.0), Vector3(0, 0.03, -0.1), _mat(Color(0.25, 0.3, 0.18), 0.1, 0.7), true)  # труба
			_part(root, true, Vector3(0.065, 0.08, 0.0), Vector3(0, 0.03, 0.38), metal, true)
			_part(root, false, Vector3(0.04, 0.12, 0.05), Vector3(0, -0.07, 0.1), polymer)
			_part(root, false, Vector3(0.04, 0.12, 0.05), Vector3(0, -0.07, -0.18), polymer)
			_part(root, false, Vector3(0.03, 0.08, 0.05), Vector3(-0.07, 0.08, -0.12), metal)   # приціл
			var warhead := Node3D.new()
			warhead.name = "Warhead"
			root.add_child(warhead)
			var cone := _part(warhead, true, Vector3(0.0, 0.18, 0.07), Vector3(0, 0.03, -0.66), _mat(Color(0.3, 0.32, 0.22), 0.3, 0.6))
			cone.rotation_degrees.x = -90.0 # вістря вперед
			_part(warhead, true, Vector3(0.07, 0.08, 0.05), Vector3(0, 0.03, -0.54), metal, true)
			_muzzle(root, -0.62, 0.03)
		_:
			_build_ak(root, skin_name)
	return root
