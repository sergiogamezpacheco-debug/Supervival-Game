class_name Terrain
## Suelo de las zonas: UNA malla con un shader que mezcla manchas claras y oscuras, una capa de «tierra»
## (barro, arena, grava…), charcos y grano fino según la posición en el mundo. Sustituye a los 40 parches
## planos que se pisaban unos a otros y daban destellos (z-fighting) en el móvil.
## Temas en data/terrains.json ("terrain" en maps.json elige uno; si no, sale del color "ground" del mapa).

const SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 base_col : source_color = vec3(0.31, 0.42, 0.23);
uniform vec3 light_col : source_color = vec3(0.35, 0.47, 0.26);
uniform vec3 dark_col : source_color = vec3(0.27, 0.37, 0.2);
uniform vec3 accent_col : source_color = vec3(0.4, 0.33, 0.22);
uniform vec3 wet_col : source_color = vec3(0.12, 0.13, 0.1);
uniform float patch_scale = 45.0;
uniform float patch_amount = 1.0;
uniform float patch_edge = 0.12;
uniform float accent_scale = 23.0;
uniform float accent_amount = 0.0;
uniform float wet_amount = 0.0;
uniform float grain = 0.05;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float n1 = texture(noise, p / patch_scale).r;
	float n2 = texture(noise, p / (patch_scale * 0.61) + vec2(0.37, 0.11)).r;
	vec3 c = base_col;
	c = mix(c, light_col, smoothstep(0.62 - patch_edge, 0.62 + patch_edge, n1) * patch_amount);
	c = mix(c, dark_col, smoothstep(0.62 - patch_edge, 0.62 + patch_edge, n2) * patch_amount);
	float fine = texture(noise, p / 2.3 + vec2(0.13, 0.29)).r - 0.5;   // bordes rotos, no manchas de camuflaje
	vec2 pr = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;   // segunda muestra girada: sin repetición visible
	float a = mix(texture(noise, p / accent_scale + vec2(0.71, 0.53)).r, texture(noise, pr / (accent_scale * 2.3) + vec2(0.3, 0.9)).r, 0.45) + fine * 0.18;
	float at = 0.76 - accent_amount * 0.22;
	float acc = smoothstep(at - 0.05, at + 0.05, a) * step(0.001, accent_amount);
	c = mix(c, accent_col * (1.0 + fine * 0.25), acc * 0.8);
	float w = mix(texture(noise, p / 13.0 + vec2(0.19, 0.83)).r, texture(noise, pr / 31.0 + vec2(0.61, 0.07)).r, 0.4) + fine * 0.08;
	float wt = 0.86 - wet_amount * 0.1;
	float wet = smoothstep(wt - 0.02, wt + 0.03, w) * step(0.001, wet_amount);
	c = mix(c, wet_col, wet * 0.7);
	float g = texture(noise, p * 1.7).r - 0.5;
	c *= 1.0 + g * grain * 2.0;
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.18, wet);
	SPECULAR = mix(0.25, 0.6, wet);
}
"""

const CHUNK := 16.0   # trozos del detalle (m)

static var _shader: Shader
static var _noise: NoiseTexture2D
static var _mats := {}


static func _noise_tex() -> NoiseTexture2D:
	if _noise == null:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.012
		fn.fractal_octaves = 3
		fn.seed = 7
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.normalize = true
		_noise.generate_mipmaps = true
		_noise.noise = fn
	return _noise


## Tema por defecto a partir del color del suelo: como los parches de antes (un poco más claros y más oscuros).
static func theme_from_color(gcol: Color) -> Dictionary:
	return {"base": gcol.to_html(false), "light": gcol.lightened(0.08).to_html(false), "dark": gcol.darkened(0.12).to_html(false)}


## Tema de una zona: "terrain" en maps.json (nombre de data/terrains.json o diccionario); si no, del color "ground".
static func theme_for(map: Dictionary) -> Dictionary:
	var t = map.get("terrain", null)
	if t is String and DB.terrains.has(t):
		return DB.terrains[t]
	if t is Dictionary:
		return t
	return theme_from_color(Color(str(map.get("ground", "4f6b3a"))))


static func material(theme: Dictionary) -> ShaderMaterial:
	var key := JSON.stringify(theme)
	if _mats.has(key):
		return _mats[key]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	var base := Color(str(theme.get("base", "4f6b3a")))
	m.set_shader_parameter("base_col", base)
	m.set_shader_parameter("light_col", Color(str(theme.get("light", base.lightened(0.08).to_html(false)))))
	m.set_shader_parameter("dark_col", Color(str(theme.get("dark", base.darkened(0.12).to_html(false)))))
	m.set_shader_parameter("accent_col", Color(str(theme.get("accent", base.to_html(false)))))
	m.set_shader_parameter("wet_col", Color(str(theme.get("wet_col", "1f211a"))))
	m.set_shader_parameter("patch_scale", float(theme.get("patch_scale", 45.0)))
	m.set_shader_parameter("patch_amount", float(theme.get("patch_amount", 1.0)))
	m.set_shader_parameter("patch_edge", float(theme.get("patch_edge", 0.12)))
	m.set_shader_parameter("accent_scale", float(theme.get("accent_scale", 23.0)))
	m.set_shader_parameter("accent_amount", float(theme.get("accent_amount", 0.0)))
	m.set_shader_parameter("wet_amount", float(theme.get("wet", 0.0)))
	m.set_shader_parameter("grain", float(theme.get("grain", 0.05)))
	m.set_shader_parameter("noise", _noise_tex())
	_mats[key] = m
	return m


## Malla del suelo (un plano subdividido lo justo para que la niebla y la luz no hagan bandas).
static func ground(size: float, theme: Dictionary) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	g.name = "Suelo"
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	plane.subdivide_width = 8
	plane.subdivide_depth = 8
	g.mesh = plane
	g.material_override = material(theme)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g


static var _masks := {}


## Máscara de la zona (data/terrain_masks.json, tools/scatter_mask.tscn): PackedByteArray n×n (1 = tapado) o vacío.
static func mask(zone: String) -> Dictionary:
	if _masks.has(zone):
		return _masks[zone]
	var m := {}
	if FileAccess.file_exists("res://data/terrain_masks.json"):
		var all = JSON.parse_string(FileAccess.get_file_as_string("res://data/terrain_masks.json"))
		if all is Dictionary and all.has(zone):
			var d: Dictionary = all[zone]
			var raw := Marshalls.base64_to_raw(str(d["bits"]))
			m = {"half": float(d["half"]), "n": int(d["n"]), "bits": raw.decompress(int(d["size"]), FileAccess.COMPRESSION_DEFLATE)}
	_masks[zone] = m
	return m


## ¿Está tapada esa casilla (calle, casa, andén…)?
static func masked(m: Dictionary, p: Vector3) -> bool:
	if m.is_empty():
		return false
	var n: int = m["n"]
	var i := floori(p.x + float(m["half"]))
	var j := floori(p.z + float(m["half"]))
	if i < 0 or j < 0 or i >= n or j >= n:
		return false
	var bits: PackedByteArray = m["bits"]
	return bits[j * n + i] != 0


## Detalle por encima del suelo según el tema ("scatter": [{"kind", "count", "color"}]): matas de hierba,
## piedrecitas, hojas caídas, juncos… en MultiMesh (una llamada de dibujo por tipo). `ok(p)` descarta sitios
## (agua, centro del refugio…).
static func scatter(root: Node3D, half: float, theme: Dictionary, rng: RandomNumberGenerator, ok: Callable) -> void:
	for s in theme.get("scatter", []):
		var kind := str(s.get("kind", "hierba"))
		var mesh := _scatter_mesh(kind)
		if mesh == null:
			continue
		var n := int(s.get("count", 200))
		var col := Color(str(s.get("color", "5e7d3f")))
		var sz: Array = s.get("size", [0.7, 1.3])
		# en trozos de CHUNK metros: cada trozo se deja de dibujar lejos de la cámara (visibility_range va por trozo)
		var cells := {}
		for i in n:
			var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
			if ok.is_valid() and not ok.call(p):
				continue
			var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
			if not cells.has(key):
				cells[key] = []
			cells[key].append(p)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color.WHITE
		m.roughness = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		for key in cells:
			var xs: Array = cells[key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = mesh
			mm.instance_count = xs.size()
			var center := Vector3((key.x + 0.5) * CHUNK, 0, (key.y + 0.5) * CHUNK)
			for i in xs.size():
				var sc := rng.randf_range(float(sz[0]), float(sz[1]))
				var b := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.2), sc))
				mm.set_instance_transform(i, Transform3D(b, xs[i] - center))
				mm.set_instance_color(i, col.lightened(rng.randf_range(-0.12, 0.1)))
			var mi := MultiMeshInstance3D.new()
			mi.name = "Detalle_%s_%d_%d" % [kind, key.x, key.y]
			mi.multimesh = mm
			mi.position = center
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = float(s.get("view", 42.0))
			mi.material_override = m
			root.add_child(mi)


## Mallas de detalle hechas con primitivas (nada de dibujos planos).
static var _meshes := {}


static func _scatter_mesh(kind: String) -> Mesh:
	if not _meshes.has(kind):
		_meshes[kind] = _make_mesh(kind)
	return _meshes[kind]


static func _make_mesh(kind: String) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"hierba", "juncos", "hierba_seca":
			# mata: hojas finas en abanico (prismas triangulares)
			var blades := 11 if kind != "juncos" else 7
			var h := 0.55 if kind == "hierba" else (1.1 if kind == "juncos" else 0.45)
			for i in blades:
				var a := TAU * float(i) / blades + 0.3 * i
				var lean := Vector3(cos(a), 0, sin(a)) * (0.2 if kind != "juncos" else 0.1)
				var base := Vector3(cos(a), 0, sin(a)) * 0.07
				var side := Vector3(-sin(a), 0, cos(a)) * 0.04
				var tip := base + lean + Vector3(0, h * (0.75 + 0.25 * sin(i * 1.7)), 0)
				st.add_vertex(base - side)
				st.add_vertex(base + side)
				st.add_vertex(tip)
		"piedras":
			# piedrecitas achatadas (octaedros irregulares)
			for k in 3:
				var c := Vector3(randf_range(-0.35, 0.35), 0.0, randf_range(-0.35, 0.35))
				var r := randf_range(0.09, 0.2)
				var pts := [Vector3(r, 0.02, 0), Vector3(-r, 0.02, 0), Vector3(0, 0.02, r * 0.8), Vector3(0, 0.02, -r * 0.8)]
				var top := c + Vector3(0, r * 0.7, 0)
				for i in 4:
					var a: Vector3 = c + pts[i]
					var b: Vector3 = c + pts[[2, 3, 1, 0][i]]
					st.add_vertex(a)
					st.add_vertex(b)
					st.add_vertex(top)
		"hojas":
			# hojas caídas: rombos levemente doblados, a ras de suelo (más altos que el suelo: no se pisan)
			for k in 4:
				var c := Vector3(randf_range(-0.3, 0.3), 0.03 + 0.004 * k, randf_range(-0.3, 0.3))
				var a := randf_range(0, TAU)
				var d := Vector3(cos(a), 0, sin(a)) * 0.12
				var s := Vector3(-sin(a), 0.02, cos(a)) * 0.06
				st.add_vertex(c - d)
				st.add_vertex(c + s)
				st.add_vertex(c + d)
				st.add_vertex(c - d)
				st.add_vertex(c + d)
				st.add_vertex(c - s)
		"agujas":
			# pinocha: palitos finos
			for k in 9:
				var c := Vector3(randf_range(-0.3, 0.3), 0.025, randf_range(-0.3, 0.3))
				var a := randf_range(0, TAU)
				var d := Vector3(cos(a), 0, sin(a)) * 0.14
				var s := Vector3(-sin(a), 0, cos(a)) * 0.012
				st.add_vertex(c - d - s)
				st.add_vertex(c + d)
				st.add_vertex(c - d + s + Vector3(0, 0.01, 0))
		"escombro":
			# cascotes: cajitas giradas
			for k in 3:
				var c := Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
				var e := Vector3(randf_range(0.08, 0.22), randf_range(0.04, 0.1), randf_range(0.08, 0.18))
				_box(st, c + Vector3(0, e.y, 0), e, randf_range(0, TAU))
		_:
			return null
	st.generate_normals()
	return st.commit()


static func _box(st: SurfaceTool, c: Vector3, e: Vector3, rot: float) -> void:
	var b := Basis(Vector3.UP, rot)
	var v := []
	for i in 8:
		v.append(c + b * Vector3(e.x * (1 if i & 1 else -1), e.y * (1 if i & 2 else -1), e.z * (1 if i & 4 else -1)))
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		st.add_vertex(v[f[0]])
		st.add_vertex(v[f[1]])
		st.add_vertex(v[f[2]])
		st.add_vertex(v[f[0]])
		st.add_vertex(v[f[2]])
		st.add_vertex(v[f[3]])
