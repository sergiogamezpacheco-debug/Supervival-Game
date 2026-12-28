extends Node
## Iconos de objetos sin lámina propia: se modelan en 3D imitando los diseños del usuario
## (low poly facetado, luz suave, vista 3/4) y se renderizan con fondo transparente.
##   xvfb-run ... res://tools/item_render.tscn -- <dir> [id ...]
## Después: python3 tools/iconos/recortar.py --contorno <dir>/*.png  (recorta, pinta y pone el contorno)
## Acabado «pintado» (como las láminas del usuario): cada material pasa por PAINT (grano, vetas, tonos terrosos y luz
## escalonada) y la ropa sale de las prendas de verdad del personaje (CuerpoC), no de cajas.

const M := preload("res://scripts/world/station_models.gd")
const IDS := ["hacha_hierro", "pico_hierro", "machete", "casco_obra", "chaqueta_piel", "chaleco",
	"pantalon_cargo", "zapatillas", "botas", "guantes", "fibra", "piel", "baya", "carne_cruda",
	"carne_asada", "seta", "carbon", "clavos", "tela_resistente", "botella_vacia", "lata_vacia", "cantimplora_vacia",
	"conserva_bayas", "acido", "cable_cobre", "circuito", "bateria", "sal", "tarro_cristal", "tarro_esterilizado", "comida_podrida", "hortalizas", "tierra", "madera_pino", "trozo_mapa_2", "trozo_mapa_3",
	"placa_metal", "tornillos", "vale_atalaya", "traje_buzo",
	"cuchillo_combate", "maza_pinchos", "lanza_acero", "hacha_guerra", "espada", "arco_recurvo", "arco_compuesto", "ballesta",
	"pistola", "revolver", "escopeta_recortada", "escopeta", "subfusil", "fusil_asalto", "rifle_cerrojo",
	"flecha", "virote", "bala_9mm", "cartucho", "bala_fusil", "bala_rifle", "casquillo_pistola", "cartucho_vacio", "casquillo_fusil", "plomo",
	"botiquin_ines", "album_fotos", "caja_herramientas", "radio_vieja",
	"cemento", "varilla_hierro", "caja_provisiones", "diario_explorador", "caja_medicamentos", "ficha_villamuralla", "planos_chatarreros",
	"tarjeta_verde", "tarjeta_amarilla", "tarjeta_roja",
	"cana_pescar", "pescado", "pescado_grande", "pescado_asado", "lubina_asada", "llave_maquinas",
	"bomba_inyeccion", "motor_arranque", "valvula_freno", "contador_geiger", "traje_nbq", "mascara_gas", "pastillas_yodo",
	"motor_pequeno", "alternador", "tubo_escape", "deposito_combustible",
	"gallina", "enjambre", "huevo", "huevos_fritos", "pluma", "miel", "cera",
	"silenciador", "mira", "cargador_ampliado", "cartucho_incendiario", "bala_perforante",
	"abrigo_invierno", "gorro_lana", "sombrero_paja", "ficha_penal", "tarjeta_alcaide"]

var vp: SubViewport
var cam: Camera3D
var stage: Node3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp"
	var ids: Array = args.slice(1) if args.size() > 1 else IDS.duplicate()
	if args.size() <= 1:      # también la ropa que tiene prenda de verdad
		for k in DB.items:
			if _wear_model(k) != "" and not k in ids:
				ids.append(k)
	vp = SubViewport.new()
	GS.testing = true
	vp.size = Vector2i(1024, 1024)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.62, 0.66, 0.75)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -40, 0)
	sun.light_energy = 1.35
	sun.light_color = Color(1.0, 0.95, 0.88)
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.35
	fill.light_color = Color(0.75, 0.82, 1.0)
	vp.add_child(fill)
	var rim := DirectionalLight3D.new()   # contraluz: separa el borde del fondo
	rim.rotation_degrees = Vector3(-15, 200, 0)
	rim.light_energy = 0.5
	vp.add_child(rim)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	stage = Node3D.new()
	vp.add_child(stage)
	for id in ids:
		for c in stage.get_children():
			c.queue_free()
		await get_tree().process_frame
		var size := 0.0
		_front = false
		if "__" in id:   # arma con accesorios: «pistola__cargador+mira» (claves de hueco, en orden)
			var parts: PackedStringArray = id.split("__")
			var mods := {}
			for k in parts[1].split("+"):
				mods[k] = k
			size = _weapon(parts[0], mods)
		elif _wear_model(id) != "":
			size = await _garment(id)
		elif WeaponModels.has(id):
			size = _weapon(id)
		elif MineModels.has(id):
			var mm := MineModels.build(id)
			mm.scale = Vector3.ONE * 3.0
			mm.position.y = -0.4
			stage.add_child(mm)
			size = 1.5
		elif has_method("_" + id):
			size = call("_" + id) as float
		else:
			continue
		_paint(stage)
		cam.size = size
		cam.position = (Vector3(0.9, 0.55, 2.2) if _front else Vector3(1.6, 1.7, 1.9)) * 3.0
		cam.look_at(Vector3.ZERO, Vector3.UP)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for i in 4:
			await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/%s.png" % [out, id])
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		print("icono ", id)
	get_tree().quit()


# ------------------------------------------------------------------ acabado pintado

const PAINTED := """shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;
uniform vec3 base : source_color = vec3(0.5);
uniform float grain = 0.75;
varying vec3 wp;
float h(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	// tonos de lámina: algo menos saturado y sin blancos quemados
	float l = dot(base, vec3(0.3, 0.59, 0.11));
	vec3 c = mix(vec3(l), base, 0.8) * 0.9 + vec3(0.015, 0.01, 0.0);
	c = min(c, vec3(0.78));
	// grano fino + manchas grandes + vetas a lo largo (madera, tela, metal gastado)
	float g = n3(wp * 60.0) * 0.5 + n3(wp * 22.0) * 0.3 + n3(vec3(wp.x * 4.0, wp.y * 40.0, wp.z * 4.0)) * 0.2;
	c *= mix(1.0, 0.82 + 0.36 * g, grain);
	ALBEDO = c;
	ROUGHNESS = 0.85;
}
"""
static var _paint_shader: Shader


## Cambia cada material por el pintado conservando su color (los que brillan o son transparentes, no).
func _paint(n: Node) -> void:
	if _paint_shader == null:
		_paint_shader = Shader.new()
		_paint_shader.code = PAINTED
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Material = mi.material_override if mi.material_override else (mi.mesh.surface_get_material(0) if mi.mesh and mi.mesh.get_surface_count() > 0 else null)
		if m is StandardMaterial3D:
			var sm := m as StandardMaterial3D
			if sm.emission_enabled or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var pm := ShaderMaterial.new()
			pm.shader = _paint_shader
			pm.set_shader_parameter("base", Color(sm.albedo_color.r, sm.albedo_color.g, sm.albedo_color.b))
			var bright := sm.albedo_color.v > 0.75
			pm.set_shader_parameter("grain", 0.4 if sm.metallic > 0.3 else (0.15 if bright else 0.75))
			mi.material_override = pm


var _front := false


func _wear_model(id: String) -> String:
	var it: Dictionary = DB.items.get(id, {})
	if it.get("type", "") != "wear":
		return ""
	var m := str(it.get("model", ""))
	return m if CuerpoC.has_garment(m) and m != "guantes" else ""   # los guantes, con su modelo (en el cuerpo van separados)


## Prenda de verdad: el personaje con solo esa prenda (sin piel, pelo ni ojos), de pie y mirando a la cámara.
func _garment(id: String) -> float:
	var it: Dictionary = DB.items[id]
	var c := CharacterModel.new({"sex": "m", "hair": 0}, {}, {str(it["slot"]): str(it["model"])})
	if it.has("tint"):   # prenda teñida (ropa de preso, antidisturbios)
		c.tint = {str(it["model"]): Color(str(it["tint"]))}
	stage.add_child(c)
	await get_tree().process_frame
	if str(it["slot"]) != "pies":   # el calzado, con las piernas rectas: el par va junto
		c.animate_walk(0.0, 0.0)
		c.animate_idle(0.4, 1.0)
	c._sync_pose()
	c.rotation_degrees.y = {"pies": -105.0, "cabeza": -115.0}.get(str(it["slot"]), -160.0)
	_front = true
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if not str(mi.name).begins_with("Ropa_"):
			mi.visible = false
	# centro y tamaño por la parte del cuerpo (luego recortar.py recorta al contenido)
	var at: Dictionary = {"torso": ["spine_02", 1.0], "piernas": ["calf_l", 1.25], "pies": ["foot_l", 0.6], "cabeza": ["Head", 0.5], "manos": ["spine_01", 1.3]}
	var slot := str(it["slot"])
	var sk: Skeleton3D = c.cuerpo.skel
	sk.force_update_all_bone_transforms()
	var b := sk.find_bone(str(at[slot][0]))
	var p := sk.global_transform * sk.get_bone_global_pose(b).origin
	if slot == "piernas":
		p.y = (p.y + (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis")).origin).y) / 2.0
	if slot == "pies" or slot == "manos":
		p.x = 0.0
		p.z = c.global_position.z
	c.position -= p
	return float(at[slot][1])


# ------------------------------------------------------------------ piezas

func _p(mesh: Mesh, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	return M._p(parent if parent else stage, mesh, color, pos, rot, scl)


func _box(s: Vector3) -> Mesh:
	return M._box(s)


func _cyl(t: float, b: float, h: float, seg := 8) -> Mesh:
	return M._cyl(t, b, h, seg)


func _blob(seed_: int, color: Color, pos: Vector3, scl: Vector3, rough := 0.18, parent: Node3D = null) -> MeshInstance3D:
	return _p(Nature.blob(seed_, rough, 7, 4), color, pos, Vector3(0, seed_ * 41 % 360, 0), scl, parent)


func _group(pos := Vector3.ZERO, rot := Vector3.ZERO) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees = rot
	stage.add_child(g)
	return g


const WOOD := Color("8a5a32")
const WOOD_D := Color("5e3b1f")
const STEEL := Color("b7bfc4")
const STEEL_D := Color("6f777c")


# ------------------------------------------------------------ herramientas

# ---------------------------------------------------------------- ropa

func _casco_obra() -> float:
	var y := Color("e8b52f")
	var hemi := SphereMesh.new()
	hemi.radius = 0.62
	hemi.height = 0.62
	hemi.is_hemisphere = true
	hemi.radial_segments = 12
	hemi.rings = 5
	_p(hemi, y, Vector3(0, 0.0, 0))
	_p(_cyl(0.78, 0.8, 0.06, 14), y.darkened(0.1), Vector3(0, 0.02, 0.1), Vector3.ZERO, Vector3(1, 1, 1.12))
	_p(_box(Vector3(0.14, 0.12, 1.1)), y.lightened(0.08), Vector3(0, 0.58, 0))
	_p(_cyl(0.6, 0.6, 0.05, 12), Color("3a3a36"), Vector3(0, 0.06, 0))
	return 1.9


func _chaqueta_piel() -> float:
	var c := Color("7a4b2c")
	var g := _group()
	_p(_box(Vector3(0.95, 1.05, 0.42)), c, Vector3(0, 0, 0), Vector3.ZERO, Vector3.ONE, g)
	for side in [-1.0, 1.0]:
		_p(_cyl(0.15, 0.13, 0.95, 7), c.darkened(0.05), Vector3(side * 0.62, -0.08, 0), Vector3(0, 0, side * 14), Vector3.ONE, g)
		_p(_cyl(0.14, 0.14, 0.1, 7), c.darkened(0.3), Vector3(side * 0.73, -0.55, 0), Vector3(0, 0, side * 14), Vector3.ONE, g)
		_p(_box(Vector3(0.3, 0.22, 0.04)), c.lightened(0.08), Vector3(side * 0.22, 0.48, 0.21), Vector3(0, 0, side * 28), Vector3.ONE, g)
		_p(_box(Vector3(0.24, 0.16, 0.03)), c.darkened(0.12), Vector3(side * 0.24, -0.25, 0.22), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.03, 1.0, 0.03)), Color("c9b48a"), Vector3(0, -0.02, 0.22), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.97, 0.1, 0.44)), c.darkened(0.25), Vector3(0, -0.5, 0), Vector3.ZERO, Vector3.ONE, g)
	return 2.1


func _chaleco() -> float:
	var c := Color("56603d")
	_p(_box(Vector3(0.9, 1.0, 0.45)), c, Vector3.ZERO)
	for side in [-1.0, 1.0]:
		_p(_box(Vector3(0.22, 0.24, 0.06)), c.lightened(0.1), Vector3(side * 0.22, -0.18, 0.24))
		_p(_box(Vector3(0.18, 0.18, 0.06)), c.lightened(0.06), Vector3(side * 0.24, 0.16, 0.24))
		_p(_box(Vector3(0.12, 0.3, 0.44)), c.darkened(0.15), Vector3(side * 0.38, 0.52, 0))
	_p(_box(Vector3(0.92, 0.08, 0.47)), Color("2c2f24"), Vector3(0, -0.36, 0))
	_p(_box(Vector3(0.92, 0.08, 0.47)), Color("2c2f24"), Vector3(0, 0.0, 0))
	return 1.8


func _pantalon_cargo() -> float:
	var c := Color("8a7a55")
	_p(_box(Vector3(0.8, 0.22, 0.38)), c.darkened(0.15), Vector3(0, 0.62, 0))
	for side in [-1.0, 1.0]:
		_p(_box(Vector3(0.36, 1.25, 0.34)), c, Vector3(side * 0.2, -0.1, 0), Vector3(0, 0, side * 4))
		_p(_box(Vector3(0.08, 0.3, 0.26)), c.lightened(0.08), Vector3(side * 0.41, 0.0, 0.0), Vector3(0, 0, side * 4))
		_p(_box(Vector3(0.38, 0.08, 0.36)), c.darkened(0.25), Vector3(side * 0.24, -0.7, 0), Vector3(0, 0, side * 4))
	return 2.1


func _shoe(pos: Vector3, upper: Color, sole: Color, tall := 0.0, yaw := 0.0) -> void:
	var g := _group(pos, Vector3(0, yaw, 0))
	_p(_box(Vector3(0.32, 0.08, 0.78)), sole, Vector3(0, 0.04, 0), Vector3.ZERO, Vector3.ONE, g)
	_blob(5, upper, Vector3(0, 0.17, 0.08), Vector3(0.3, 0.17, 0.42), 0.08, g)
	_p(_box(Vector3(0.28, 0.26 + tall, 0.32)), upper.darkened(0.06), Vector3(0, 0.22 + tall / 2.0, -0.2), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.2, 0.03, 0.28)), sole.lightened(0.2) if tall == 0.0 else upper.lightened(0.2), Vector3(0, 0.3 + tall * 0.6, 0.12), Vector3(-25, 0, 0), Vector3.ONE, g)


func _zapatillas() -> float:
	_shoe(Vector3(-0.22, 0, 0.05), Color("4f6f9a"), Color("eeeeea"), 0.0, -8)
	_shoe(Vector3(0.22, 0, -0.08), Color("4f6f9a"), Color("eeeeea"), 0.0, 6)
	return 1.6


func _botas() -> float:
	_shoe(Vector3(-0.22, 0, 0.05), Color("5a3b24"), Color("2a2522"), 0.45, -8)
	_shoe(Vector3(0.22, 0, -0.08), Color("5a3b24"), Color("2a2522"), 0.45, 6)
	return 1.8


func _glove(pos: Vector3, yaw: float, flip := 1.0) -> void:
	var c := Color("6b4a32")
	var g := _group(pos, Vector3(-55, yaw, 0))
	var palm := SphereMesh.new()
	palm.radius = 0.2
	palm.height = 0.4
	palm.radial_segments = 12
	palm.rings = 8
	_p(palm, c, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1.0, 1.15, 0.42), g)
	# puño acolchado con costura clara
	_p(_cyl(0.19, 0.17, 0.16, 12), c.darkened(0.3), Vector3(0, -0.25, 0), Vector3.ZERO, Vector3(1, 1, 0.5), g)
	_p(_cyl(0.195, 0.195, 0.02, 12), Color("c9b48a"), Vector3(0, -0.18, 0), Vector3.ZERO, Vector3(1, 1, 0.52), g)
	for i in 4:
		var f := CapsuleMesh.new()
		f.radius = 0.042
		f.height = 0.3 - absf(i - 1.5) * 0.04
		f.radial_segments = 8
		f.rings = 3
		_p(f, c.lightened(0.04), Vector3((-0.12 + i * 0.08) * flip, 0.3 - absf(i - 1.5) * 0.02, 0), Vector3(0, 0, (i - 1.5) * -4 * flip), Vector3(1, 1, 0.9), g)
	var th := CapsuleMesh.new()
	th.radius = 0.045
	th.height = 0.24
	th.radial_segments = 8
	_p(th, c.lightened(0.04), Vector3(0.2 * flip, 0.0, 0.02), Vector3(0, 0, -48 * flip), Vector3.ONE, g)
	# refuerzo de los nudillos
	_p(_box(Vector3(0.3, 0.07, 0.06)), c.darkened(0.15), Vector3(0, 0.16, 0.07), Vector3.ZERO, Vector3.ONE, g)


func _guantes() -> float:
	_glove(Vector3(-0.24, 0, 0), 12, -1.0)
	_glove(Vector3(0.24, 0.05, -0.1), -14)
	return 1.6


# --------------------------------------------------------- comida y materiales

func _fibra() -> float:
	var g := _group(Vector3.ZERO, Vector3(0, 0, -30))
	for i in 9:
		var a := float(i) * 0.7
		var col := Color("9bb54a").lerp(Color("d8c66a"), float(i % 3) / 2.0)
		_p(_box(Vector3(0.04, 1.6, 0.04)), col, Vector3(cos(a) * 0.08, 0, sin(a) * 0.08), Vector3(sin(a) * 6, 0, cos(a) * 6), Vector3.ONE, g)
	_p(_cyl(0.16, 0.16, 0.14, 8), Color("8a6a3a"), Vector3(0, -0.15, 0), Vector3.ZERO, Vector3.ONE, g)
	return 1.9


func _piel() -> float:
	_blob(11, Color("8a5f3c"), Vector3(0, 0, 0), Vector3(0.9, 0.08, 0.7), 0.3)
	_blob(12, Color("c9a27a"), Vector3(0.05, 0.05, 0.05), Vector3(0.6, 0.05, 0.45), 0.25)
	for k in 4:
		var a := float(k) * TAU / 4.0 + 0.6
		_blob(20 + k, Color("7a5234"), Vector3(cos(a) * 0.82, -0.02, sin(a) * 0.62), Vector3(0.22, 0.05, 0.16), 0.2)
	return 2.0


func _baya() -> float:
	var pts := [Vector3(0, 0.18, 0), Vector3(0.22, 0.12, 0.08), Vector3(-0.2, 0.1, 0.1), Vector3(0.05, 0.1, 0.25), Vector3(-0.08, 0.05, -0.2), Vector3(0.2, 0.05, -0.15), Vector3(-0.25, 0.0, -0.05)]
	for i in pts.size():
		var col := Color("6a2a5a") if i % 2 == 0 else Color("8a2f4a")
		_blob(30 + i, col, pts[i], Vector3(0.17, 0.17, 0.17), 0.05)
		_p(_box(Vector3(0.05, 0.05, 0.05)), Color("e9a6c9"), pts[i] + Vector3(0.05, 0.12, 0.08))
	for k in 3:
		_p(_box(Vector3(0.36, 0.02, 0.16)), Color("4f7a35"), Vector3(-0.1 + k * 0.12, 0.28, -0.12), Vector3(0, k * 50, 20))
	return 1.2


func _carne_cruda() -> float:
	_blob(41, Color("f0e2d2"), Vector3(0, -0.02, 0), Vector3(0.82, 0.16, 0.6), 0.12)
	_blob(42, Color("b8333a"), Vector3(0, 0.03, 0), Vector3(0.74, 0.18, 0.52), 0.12)
	_blob(43, Color("d8545a"), Vector3(-0.15, 0.1, 0.05), Vector3(0.35, 0.08, 0.25), 0.15)
	_p(_cyl(0.08, 0.08, 0.3, 6), Color("efe8da"), Vector3(0.62, 0.0, 0.1), Vector3(0, 0, 90))
	return 1.9


func _carne_asada() -> float:
	_blob(51, Color("7a3e1e"), Vector3(-0.1, 0.0, 0), Vector3(0.55, 0.4, 0.45), 0.12)
	_blob(52, Color("a8592a"), Vector3(-0.2, 0.15, 0.12), Vector3(0.28, 0.14, 0.2), 0.2)
	_p(_cyl(0.07, 0.07, 0.6, 6), Color("efe8da"), Vector3(0.45, 0.0, 0), Vector3(0, 0, 90))
	_blob(53, Color("f3ecdf"), Vector3(0.78, 0.0, 0), Vector3(0.13, 0.16, 0.16), 0.1)
	for k in 3:
		_p(_box(Vector3(0.35, 0.02, 0.04)), Color("3a1a0c"), Vector3(-0.2, 0.36, -0.1 + k * 0.12), Vector3(0, 20, 0))
	return 1.9


func _seta() -> float:
	var cap := SphereMesh.new()
	cap.radius = 0.5
	cap.height = 0.5
	cap.is_hemisphere = true
	cap.radial_segments = 10
	cap.rings = 4
	_p(_cyl(0.14, 0.18, 0.55, 8), Color("efe6d2"), Vector3(0, -0.25, 0))
	_p(cap, Color("c43a2e"), Vector3(0, 0.02, 0))
	_p(_cyl(0.5, 0.5, 0.03, 10), Color("e8d9bd"), Vector3(0, 0.02, 0))
	for k in 6:
		var a := float(k) * TAU / 6.0
		_p(_box(Vector3(0.09, 0.05, 0.09)), Color("f6efe2"), Vector3(cos(a) * 0.3, 0.3, sin(a) * 0.3), Vector3(0, k * 20, 0))
	_p(_box(Vector3(0.1, 0.05, 0.1)), Color("f6efe2"), Vector3(0, 0.5, 0))
	return 1.4


func _carbon() -> float:
	var pts := [Vector3(0, 0, 0), Vector3(0.38, -0.05, 0.12), Vector3(-0.32, -0.06, 0.15), Vector3(0.05, -0.06, -0.33), Vector3(0.1, 0.25, 0.05)]
	for i in pts.size():
		_blob(60 + i, Color("2b2b2d").lightened(0.05 * (i % 2)), pts[i], Vector3(0.3, 0.24, 0.27), 0.3)
	return 1.5


func _clavos() -> float:
	# puñado de clavos tirados, cabeza plana y punta
	for k in 9:
		var a := float(k) * 2.4
		var g := _group(Vector3(cos(a) * 0.32 * (0.4 + 0.07 * k), 0, sin(a) * 0.3 * (0.4 + 0.07 * k)), Vector3(84 + k * 3, k * 47, 0))
		_p(_cyl(0.035, 0.035, 0.9, 6), STEEL, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
		_p(_cyl(0.09, 0.09, 0.04, 8), STEEL_D, Vector3(0, 0.46, 0), Vector3.ZERO, Vector3.ONE, g)
		_p(_cyl(0.0, 0.035, 0.12, 6), Color("dfe5e8"), Vector3(0, -0.51, 0), Vector3(180, 0, 0), Vector3.ONE, g)
	return 1.9


func _placa_metal() -> float:
	# tres chapas apiladas algo torcidas, con agujeros en las esquinas
	for k in 3:
		var g := _group(Vector3(0.05 * k, 0.1 * k, -0.05 * k), Vector3(38, -8 + k * 9, -25))
		_p(_box(Vector3(1.1, 0.05, 0.75)), Color("a9a59c").darkened(0.1 * k), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
		for x in [-0.46, 0.46]:
			for z in [-0.29, 0.29]:
				_p(_cyl(0.035, 0.035, 0.06, 8), Color("2b2f33"), Vector3(x, 0.01, z), Vector3.ZERO, Vector3.ONE, g)
	return 2.6


func _vale_atalaya() -> float:
	# moneda de La Atalaya: cobre acuñado con canto en relieve y la torre en el centro; otra detrás, de canto
	var back := _group(Vector3(-0.42, 0.42, -0.35), Vector3(70, 30, 0))
	_coin(back, 0.0)
	var g := _group(Vector3(0.08, 0.0, 0.1), Vector3(58, 0, 0))
	_coin(g, 1.0)
	return 2.1


const COPPER := Color("c27a3e")


func _coin(g: Node3D, tower: float) -> void:
	_p(_cyl(0.62, 0.62, 0.12, 24), COPPER.darkened(0.12), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.62, 0.62, 0.02, 24), COPPER.lightened(0.15), Vector3(0, 0.065, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.52, 0.52, 0.025, 24), COPPER, Vector3(0, 0.07, 0), Vector3.ZERO, Vector3.ONE, g)
	if tower <= 0.0:
		return
	# torre: cuerpo, almenas y puerta (en relieve, un poco más clara)
	var t := COPPER.lightened(0.28)
	var y := 0.1
	_p(_box(Vector3(0.24, 0.05, 0.42)), t, Vector3(0, y, 0.04), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.36, 0.05, 0.08)), t, Vector3(0, y, -0.19), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.14, 0.0, 0.14]:
		_p(_box(Vector3(0.08, 0.05, 0.08)), t, Vector3(x, y, -0.27), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.1, 0.055, 0.14)), COPPER.darkened(0.45), Vector3(0, y + 0.004, 0.19), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.05, 0.055, 0.06)), COPPER.darkened(0.45), Vector3(0, y + 0.004, -0.06), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.5, 0.05, 0.05)), t, Vector3(0, y, 0.28), Vector3.ZERO, Vector3.ONE, g)


# ---- construcción: hormigón armado

func _cemento() -> float:
	# saco de papel gris con la boca cosida y un montoncito de polvo delante
	var g := _group(Vector3.ZERO, Vector3(0, 25, 0))
	_p(_box(Vector3(1.0, 1.25, 0.55)), Color("b9b4a6"), Vector3(0, 0, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.04, 0.12, 0.5)), Color("a39d8e"), Vector3(0, 0.64, 0), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.36, -0.18, 0.0, 0.18, 0.36]:
		_p(_box(Vector3(0.06, 0.05, 0.52)), Color("6e695e"), Vector3(x, 0.72, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.7, 0.45, 0.02)), Color("d9d2bf"), Vector3(0, 0.05, 0.28), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.5, 0.08, 0.025)), Color("8c1c12"), Vector3(0, 0.14, 0.29), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.5, 0.05, 0.025)), Color("5a5548"), Vector3(0, -0.02, 0.29), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.0, 0.32, 0.22, 10), Color("c9c5ba"), Vector3(0.55, -0.52, 0.45), Vector3.ZERO, Vector3.ONE, g)
	return 2.0


func _varilla_hierro() -> float:
	# haz de varillas corrugadas atadas con alambre
	var g := _group(Vector3.ZERO, Vector3(0, 35, 18))
	var rod := Color("6b5446")
	for k in 6:
		var x := -0.12 + (k % 3) * 0.12
		var y := 0.0 if k < 3 else 0.11
		_p(_cyl(0.045, 0.045, 1.9, 8), rod.lightened(0.06 * (k % 2)), Vector3(x + (0.06 if k >= 3 else 0.0), y, 0), Vector3(90, 0, 0), Vector3.ONE, g)
		for z in range(-6, 7):
			_p(_box(Vector3(0.094, 0.094, 0.014)), rod.darkened(0.2), Vector3(x + (0.06 if k >= 3 else 0.0), y, z * 0.15), Vector3(0, 0, 45), Vector3.ONE, g)
	for z in [-0.55, 0.55]:
		_p(_box(Vector3(0.4, 0.27, 0.025)), Color("55595c"), Vector3(0.0, 0.05, z), Vector3.ZERO, Vector3.ONE, g)
	return 2.2


# ---- objetos de misión

func _botiquin_ines() -> float:
	# maletín blanco con cruz roja y asa negra
	var g := _group(Vector3.ZERO, Vector3(0, 25, 0))
	_p(_box(Vector3(1.2, 0.8, 0.45)), Color("e9e6df"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.22, 0.06, 0.47)), Color("b9b5ab"), Vector3(0, 0.12, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.42, 0.13, 0.02)), Color("c8322b"), Vector3(0, -0.08, 0.235), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.13, 0.42, 0.02)), Color("c8322b"), Vector3(0, -0.08, 0.235), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.5, 0.07, 0.1)), Color("2b2b2b"), Vector3(0, 0.55, 0), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.22, 0.22]:
		_p(_box(Vector3(0.07, 0.17, 0.1)), Color("2b2b2b"), Vector3(x, 0.47, 0), Vector3.ZERO, Vector3.ONE, g)
	return 2.0


func _album_fotos() -> float:
	# álbum de tapas de cuero granate con una foto asomando
	var g := _group(Vector3.ZERO, Vector3(0, 30, 0))
	_p(_box(Vector3(1.1, 0.07, 0.85)), Color("6e1f24"), Vector3(0, 0, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.05, 0.14, 0.8)), Color("efe6d0"), Vector3(0.02, 0.1, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.1, 0.07, 0.85)), Color("7d2429"), Vector3(0, 0.2, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.08, 0.28, 0.86)), Color("561a1e"), Vector3(-0.55, 0.1, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.44, 0.04, 0.34)), Color("d9c9a3"), Vector3(0.0, 0.245, 0.0), Vector3.ZERO, Vector3.ONE, g)
	var foto := Node3D.new()
	foto.position = Vector3(0.45, 0.13, 0.25)
	foto.rotation_degrees = Vector3(0, -20, 0)
	g.add_child(foto)
	_p(_box(Vector3(0.4, 0.02, 0.3)), Color("f4f1ea"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, foto)
	_p(_box(Vector3(0.32, 0.025, 0.22)), Color("6f8aa0"), Vector3(0, 0.002, 0), Vector3.ZERO, Vector3.ONE, foto)
	return 2.0


func _caja_herramientas() -> float:
	# caja metálica roja con bandeja y llave asomando
	var g := _group(Vector3.ZERO, Vector3(0, 25, 0))
	_p(_box(Vector3(1.3, 0.55, 0.55)), Color("b8342b"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.32, 0.08, 0.57)), Color("8e2620"), Vector3(0, 0.3, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.7, 0.06, 0.12)), Color("3a3d40"), Vector3(0, 0.55, 0), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.32, 0.32]:
		_p(_box(Vector3(0.07, 0.22, 0.1)), Color("3a3d40"), Vector3(x, 0.44, 0), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.5, 0.5]:
		_p(_box(Vector3(0.1, 0.1, 0.03)), Color("c9c9c4"), Vector3(x, 0.2, 0.285), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.09, 0.62, 0.05)), Color("a9adb1"), Vector3(0.45, 0.55, -0.12), Vector3(0, 0, -20), Vector3.ONE, g)
	return 2.0


func _caja_provisiones() -> float:
	# caja de cartón con latas y un saco asomando
	var g := _group(Vector3.ZERO, Vector3(0, 28, 0))
	var kraft := Color("b58a54")
	_p(_box(Vector3(1.3, 0.7, 0.8)), kraft, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.32, 0.05, 0.12)), Color("d9c9a3"), Vector3(0, 0.02, 0.41), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.65, 0.04, 0.8)), kraft.darkened(0.1), Vector3(-0.62, 0.42, 0), Vector3(0, 0, 55), Vector3.ONE, g)
	_p(_box(Vector3(0.65, 0.04, 0.8)), kraft.darkened(0.15), Vector3(0.62, 0.42, 0), Vector3(0, 0, -55), Vector3.ONE, g)
	for k in 3:
		_p(_cyl(0.15, 0.15, 0.24, 14), Color("b9bcbf"), Vector3(-0.35 + k * 0.33, 0.45, 0.12 - 0.1 * (k % 2)), Vector3.ZERO, Vector3.ONE, g)
		_p(_cyl(0.155, 0.155, 0.12, 14), [Color("c8322b"), Color("3f6a8a"), Color("d9a925")][k], Vector3(-0.35 + k * 0.33, 0.43, 0.12 - 0.1 * (k % 2)), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.36, 0.4, 0.3)), Color("cdb98c"), Vector3(0.2, 0.5, -0.2), Vector3(0, 0, -10), Vector3.ONE, g)
	return 2.2


func _diario_explorador() -> float:
	# cuaderno de tapas de piel verde con goma, un lápiz y una hoja de mapa doblada
	var g := _group(Vector3.ZERO, Vector3(0, 30, 0))
	_p(_box(Vector3(0.85, 0.07, 1.1)), Color("3f5a3a"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.8, 0.12, 1.05)), Color("efe6d0"), Vector3(0.02, 0.09, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.85, 0.07, 1.1)), Color("4a6a44"), Vector3(0, 0.18, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.05, 0.27, 1.12)), Color("1e1e1e"), Vector3(0.3, 0.1, 0), Vector3.ZERO, Vector3.ONE, g)
	var hoja := Node3D.new()
	hoja.position = Vector3(-0.28, 0.12, 0.42)
	hoja.rotation_degrees = Vector3(0, 25, 0)
	g.add_child(hoja)
	_p(_box(Vector3(0.6, 0.015, 0.45)), Color("e8dcb8"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, hoja)
	_p(_box(Vector3(0.4, 0.02, 0.025)), Color("8c1c12"), Vector3(0.02, 0.004, 0.05), Vector3(0, 30, 0), Vector3.ONE, hoja)
	_p(_box(Vector3(0.3, 0.02, 0.02)), Color("4a6a8a"), Vector3(-0.08, 0.004, -0.08), Vector3(0, -15, 0), Vector3.ONE, hoja)
	_p(_cyl(0.025, 0.025, 0.9, 6), Color("d9a925"), Vector3(0.1, 0.25, -0.1), Vector3(90, 0, 70), Vector3.ONE, g)
	return 2.1


func _caja_medicamentos() -> float:
	# caja de plástico blanca con tapa verde y cruz, precintada
	var g := _group(Vector3.ZERO, Vector3(0, 25, 0))
	_p(_box(Vector3(1.2, 0.6, 0.7)), Color("ecebe6"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.24, 0.14, 0.74)), Color("3f8a52"), Vector3(0, 0.33, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.36, 0.11, 0.02)), Color("3f8a52"), Vector3(0, -0.05, 0.36), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.11, 0.36, 0.02)), Color("3f8a52"), Vector3(0, -0.05, 0.36), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.1, 0.62, 0.76)), Color("d9a925"), Vector3(0.45, 0.06, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.4, 0.06, 0.1)), Color("2b2b2b"), Vector3(0, 0.45, 0), Vector3.ZERO, Vector3.ONE, g)
	return 2.0


func _ficha_villamuralla() -> float:
	# ficha de latón troquelada con la muralla almenada y la puerta; otra detrás, de canto
	var brass := Color("c9a648")
	var back := _group(Vector3(-0.42, 0.42, -0.35), Vector3(70, 30, 0))
	_token(back, brass, false)
	var g := _group(Vector3(0.08, 0.0, 0.1), Vector3(58, 0, 0))
	_token(g, brass, true)
	return 2.1


func _token(g: Node3D, brass: Color, wall: bool) -> void:
	# octogonal, con agujero central (como las fichas de antes)
	_p(_cyl(0.62, 0.62, 0.11, 8), brass.darkened(0.15), Vector3.ZERO, Vector3(0, 22.5, 0), Vector3.ONE, g)
	_p(_cyl(0.62, 0.62, 0.02, 8), brass.lightened(0.15), Vector3(0, 0.06, 0), Vector3(0, 22.5, 0), Vector3.ONE, g)
	_p(_cyl(0.53, 0.53, 0.025, 8), brass, Vector3(0, 0.065, 0), Vector3(0, 22.5, 0), Vector3.ONE, g)
	if not wall:
		return
	var t := brass.lightened(0.3)
	var y := 0.095
	_p(_box(Vector3(0.66, 0.05, 0.2)), t, Vector3(0, y, 0.08), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.27, -0.09, 0.09, 0.27]:
		_p(_box(Vector3(0.1, 0.05, 0.08)), t, Vector3(x, y, -0.06), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.3, 0.3]:
		_p(_box(Vector3(0.14, 0.05, 0.36)), t, Vector3(x, y, 0.0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.14, 0.055, 0.13)), brass.darkened(0.5), Vector3(0, y + 0.004, 0.13), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.7, 0.05, 0.05)), t, Vector3(0, y, 0.3), Vector3.ZERO, Vector3.ONE, g)


func _planos_chatarreros() -> float:
	# rollo de planos azules atado con cinta roja y una hoja abierta con dibujos de coches
	var g := _group(Vector3.ZERO, Vector3(0, 30, 0))
	var hoja := Node3D.new()
	hoja.position = Vector3(0.0, 0.0, 0.15)
	hoja.rotation_degrees = Vector3(0, -12, 0)
	g.add_child(hoja)
	_p(_box(Vector3(1.2, 0.02, 0.85)), Color("3f6a9a"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, hoja)
	for k in 3:
		_p(_box(Vector3(0.34, 0.03, 0.16)), Color("dfe8f0"), Vector3(-0.35 + k * 0.36, 0.01, -0.15), Vector3.ZERO, Vector3.ONE, hoja)
	_p(_box(Vector3(0.9, 0.03, 0.03)), Color("dfe8f0"), Vector3(0, 0.01, 0.18), Vector3.ZERO, Vector3.ONE, hoja)
	_p(_box(Vector3(0.18, 0.035, 0.18)), Color("c8322b"), Vector3(0.38, 0.012, 0.22), Vector3.ZERO, Vector3.ONE, hoja)
	_p(_cyl(0.13, 0.13, 1.25, 14), Color("4a7aaa"), Vector3(0.05, 0.16, -0.42), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.135, 0.135, 0.08, 14), Color("c8322b"), Vector3(0.05, 0.16, -0.42), Vector3(0, 0, 90), Vector3.ONE, g)
	return 2.1


func _cana_pescar() -> float:
	# caña en diagonal con carrete, anillas y el sedal con anzuelo colgando
	var g := _group(Vector3(0, 0, 0), Vector3(0, 0, -52))
	_p(_cyl(0.025, 0.05, 2.6, 8), Color("6b4a2c"), Vector3(0, 0.0, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.07, 0.07, 0.45, 8), Color("2b2b2b"), Vector3(0, -1.05, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.12, 0.12, 0.1, 12), Color("3d4246"), Vector3(0.12, -0.7, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.05, 0.05, 0.12, 8), Color("c9c9c4"), Vector3(0.2, -0.7, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	for k in 4:
		_p(_cyl(0.03, 0.03, 0.02, 8), Color("c9c9c4"), Vector3(0.04, -0.3 + k * 0.4, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	var tip := Vector3(0, 1.3, 0)
	_p(_cyl(0.006, 0.006, 0.9, 4), Color("e8e8e0"), tip + Vector3(0.0, -0.45, 0), Vector3(0, 0, 52), Vector3.ONE, g)
	_p(_box(Vector3(0.1, 0.14, 0.03)), Color("c8322b"), Vector3(0.62, 0.55, 0), Vector3.ZERO, Vector3.ONE, stage)
	return 2.9


## Pez low poly: cuerpo afilado, cola, aleta y ojo. `big` = lubina (más oscura y con rayas).
func _fish(g: Node3D, back: Color, belly: Color, big: bool, cooked := false) -> void:
	var l := 1.25 if big else 1.0
	_p(_box(Vector3(0.62 * l, 0.36 * l, 0.16 * l)), back, Vector3(0, 0.05 * l, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.6 * l, 0.16 * l, 0.17 * l)), belly, Vector3(0, -0.12 * l, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.3 * l, 0.26 * l, 0.14 * l)), back.lightened(0.05), Vector3(0.42 * l, 0.0, 0), Vector3(0, 0, -8), Vector3.ONE, g)
	_p(_box(Vector3(0.14 * l, 0.14 * l, 0.12 * l)), back.lightened(0.1), Vector3(0.6 * l, -0.02 * l, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.22 * l, 0.2 * l, 0.12 * l)), back, Vector3(-0.38 * l, 0.02 * l, 0), Vector3.ZERO, Vector3.ONE, g)
	for sgn in [-1.0, 1.0]:   # cola en V
		_p(_box(Vector3(0.3 * l, 0.12 * l, 0.05 * l)), back.darkened(0.1), Vector3(-0.58 * l, sgn * 0.12 * l, 0), Vector3(0, 0, sgn * 35), Vector3.ONE, g)
	_p(_box(Vector3(0.3 * l, 0.14 * l, 0.03 * l)), back.darkened(0.15), Vector3(0.0, 0.26 * l, 0), Vector3(0, 0, -10), Vector3.ONE, g)   # aleta
	_p(_cyl(0.04 * l, 0.04 * l, 0.18 * l, 10), Color("f2efe6") if not cooked else Color("e9dcc0"), Vector3(0.52 * l, 0.06 * l, 0), Vector3(90, 0, 0), Vector3.ONE, g)
	_p(_cyl(0.022 * l, 0.022 * l, 0.19 * l, 8), Color("15110e"), Vector3(0.53 * l, 0.06 * l, 0), Vector3(90, 0, 0), Vector3.ONE, g)
	if big or cooked:
		for k in 3:   # rayas o marcas de la parrilla
			_p(_box(Vector3(0.03 * l, 0.34 * l, 0.175 * l)), Color("3a2a1a") if cooked else back.darkened(0.3), Vector3(-0.15 * l + k * 0.18 * l, 0.02 * l, 0), Vector3(0, 0, 20), Vector3.ONE, g)


func _pescado() -> float:
	_fish(_group(Vector3.ZERO, Vector3(0, 35, 0)), Color("7d98a8"), Color("dfe6ea"), false)
	return 1.5


func _pescado_grande() -> float:
	_fish(_group(Vector3.ZERO, Vector3(0, 35, 0)), Color("5a6e78"), Color("d0d8dc"), true)
	return 1.9


func _pescado_asado() -> float:
	var g := _group(Vector3.ZERO, Vector3(0, 35, 0))
	_fish(g, Color("b07a3a"), Color("d8b070"), false, true)
	_p(_cyl(0.025, 0.025, 1.7, 6), Color("8a6a46"), Vector3(0, 0, 0), Vector3(0, 0, 90), Vector3.ONE, g)   # palo
	return 1.8


func _lubina_asada() -> float:
	_p(_cyl(0.75, 0.68, 0.08, 20), Color("e9e2cf"), Vector3(0, -0.28, 0))   # plato
	_p(_cyl(0.6, 0.6, 0.085, 20), Color("d4cbb4"), Vector3(0, -0.275, 0))
	var g := _group(Vector3(0, -0.05, 0), Vector3(90, 35, 0))
	_fish(g, Color("a8702e"), Color("d8b070"), true, true)
	_p(_cyl(0.13, 0.13, 0.04, 12), Color("f0e04a"), Vector3(0.48, -0.2, 0.34))   # limón
	_p(_cyl(0.11, 0.11, 0.045, 12), Color("faf3b0"), Vector3(0.48, -0.2, 0.34))
	return 1.9


func _llave_maquinas() -> float:
	# llave de latón con anilla y chapa colgada
	var g := _group(Vector3.ZERO, Vector3(0, 20, -30))
	var brass := Color("c9a24a")
	_p(_cyl(0.22, 0.22, 0.06, 16), brass, Vector3(-0.55, 0, 0), Vector3(90, 0, 0), Vector3.ONE, g)
	_p(_cyl(0.11, 0.11, 0.07, 12), Color("2b2418"), Vector3(-0.55, 0, 0), Vector3(90, 0, 0), Vector3.ONE, g)
	_p(_box(Vector3(0.95, 0.09, 0.06)), brass, Vector3(0.0, 0, 0), Vector3.ZERO, Vector3.ONE, g)
	for k in 3:
		_p(_box(Vector3(0.08, 0.12 + 0.05 * (k % 2), 0.06)), brass.darkened(0.1), Vector3(0.28 + k * 0.1, -0.09, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.36, 0.22, 0.03)), Color("b8b8ae"), Vector3(-0.72, -0.34, 0.04), Vector3(0, 0, 18), Vector3.ONE, g)
	_p(_box(Vector3(0.26, 0.04, 0.035)), Color("2b2b2b"), Vector3(-0.72, -0.32, 0.05), Vector3(0, 0, 18), Vector3.ONE, g)
	return 1.8


func _ficha_penal() -> float:
	# fichas de plástico naranja del economato del penal, una encima de otra
	var orange := Color("d9702a")
	var back := _group(Vector3(-0.42, 0.42, -0.35), Vector3(70, 30, 0))
	_token(back, orange.darkened(0.1), false)
	var g := _group(Vector3(0.08, 0.0, 0.1), Vector3(58, 0, 0))
	_token(g, orange, false)
	_p(_box(Vector3(0.5, 0.03, 0.08)), Color("2b2b2b"), Vector3(0, 0.09, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.08, 0.03, 0.5)), Color("2b2b2b"), Vector3(0, 0.09, 0), Vector3.ZERO, Vector3.ONE, g)
	return 2.1


func _tarjeta_alcaide() -> float:
	return _tarjeta(Color("8e1f1a"))


func _tarjeta_verde() -> float:
	return _tarjeta(Color("4fae4a"))


func _tarjeta_amarilla() -> float:
	return _tarjeta(Color("e0b028"))


func _tarjeta_roja() -> float:
	return _tarjeta(Color("c8322b"))


## Tarjeta de acceso militar: plástico blanco gastado, franja de color, foto, chip dorado y código de barras.
func _tarjeta(col: Color) -> float:
	var g := _group(Vector3.ZERO, Vector3(0, -28, 0))
	var card := Node3D.new()
	card.rotation_degrees = Vector3(0, 0, 0)
	g.add_child(card)
	_p(_box(Vector3(1.5, 0.05, 0.95)), Color("e4e1d6"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, card)
	_p(_box(Vector3(1.5, 0.055, 0.26)), col, Vector3(0, 0.002, -0.345), Vector3.ZERO, Vector3.ONE, card)
	_p(_box(Vector3(0.36, 0.057, 0.42)), Color("8c9aa6"), Vector3(-0.47, 0.003, 0.14), Vector3.ZERO, Vector3.ONE, card)   # foto
	_p(_box(Vector3(0.16, 0.06, 0.12)), Color("6a5a4a"), Vector3(-0.47, 0.004, 0.08), Vector3.ZERO, Vector3.ONE, card)
	_p(_box(Vector3(0.24, 0.058, 0.18)), Color("d4b04a"), Vector3(0.1, 0.004, 0.0), Vector3.ZERO, Vector3.ONE, card)    # chip
	for k in 7:   # código de barras
		_p(_box(Vector3(0.025 if k % 3 else 0.045, 0.058, 0.2)), Color("2b2b2b"), Vector3(0.3 + k * 0.06, 0.004, 0.27), Vector3.ZERO, Vector3.ONE, card)
	for k in 2:   # texto
		_p(_box(Vector3(0.5, 0.057, 0.04)), Color("7a7870"), Vector3(0.2, 0.003, -0.12 + k * 0.08), Vector3.ZERO, Vector3.ONE, card)
	_p(_cyl(0.05, 0.05, 0.06, 10), Color("bcb9ae"), Vector3(0.6, 0.0, -0.36), Vector3.ZERO, Vector3.ONE, card)   # agujero de la pinza
	return 1.9


func _radio_vieja() -> float:
	# transistor de baquelita con rejilla, dial y antena
	var g := _group(Vector3.ZERO, Vector3(0, 25, 0))
	_p(_box(Vector3(1.1, 0.7, 0.35)), Color("6b4a2c"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.55, 0.5, 0.02)), Color("d4c7a1"), Vector3(-0.2, 0, 0.18), Vector3.ZERO, Vector3.ONE, g)
	for k in 5:
		_p(_box(Vector3(0.5, 0.025, 0.025)), Color("4a3420"), Vector3(-0.2, -0.18 + 0.09 * k, 0.195), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.12, 0.12, 0.06, 14), Color("e9e2cf"), Vector3(0.32, 0.1, 0.19), Vector3(90, 0, 0), Vector3.ONE, g)
	_p(_cyl(0.07, 0.07, 0.08, 10), Color("2b2b2b"), Vector3(0.32, -0.18, 0.19), Vector3(90, 0, 0), Vector3.ONE, g)
	_p(_cyl(0.015, 0.015, 0.9, 6), Color("c9c9c4"), Vector3(0.38, 0.75, -0.05), Vector3(0, 0, -25), Vector3.ONE, g)
	return 2.1


func _traje_buzo() -> float:
	# neopreno tendido: cuerpo, mangas y perneras negras con franjas azules, cremallera y gafas
	var rub := Color("27313a")
	var blue := Color("3f6a8a")
	var g := _group(Vector3.ZERO, Vector3(-60, 20, 0))
	_p(_box(Vector3(0.75, 1.0, 0.2)), rub, Vector3(0, 0.2, 0), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.55, 0.55]:
		_p(_box(Vector3(0.22, 0.75, 0.18)), rub, Vector3(x, 0.38, 0), Vector3(0, 0, -x * 50), Vector3.ONE, g)
		_p(_box(Vector3(0.06, 0.6, 0.19)), blue, Vector3(x * 1.05, 0.38, 0.01), Vector3(0, 0, -x * 50), Vector3.ONE, g)
	for x in [-0.2, 0.2]:
		_p(_box(Vector3(0.28, 0.85, 0.2)), rub, Vector3(x, -0.68, 0), Vector3.ZERO, Vector3.ONE, g)
		_p(_box(Vector3(0.06, 0.75, 0.21)), blue, Vector3(x * 1.6, -0.68, 0.01), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.05, 0.85, 0.22)), Color("d9a925"), Vector3(0, 0.25, 0.01), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.42, 0.14, 0.12)), Color("2a3a44"), Vector3(0.45, 0.85, 0.15), Vector3(0, 0, 15), Vector3.ONE, g)
	_p(_box(Vector3(0.16, 0.1, 0.05)), Color("9fc8d8"), Vector3(0.36, 0.85, 0.22), Vector3(0, 0, 15), Vector3.ONE, g)
	_p(_box(Vector3(0.16, 0.1, 0.05)), Color("9fc8d8"), Vector3(0.55, 0.9, 0.22), Vector3(0, 0, 15), Vector3.ONE, g)
	return 2.6


func _tornillos() -> float:
	# tornillos con cabeza hexagonal y rosca, y un par de tuercas
	for k in 5:
		var a := float(k) * 2.5
		var g := _group(Vector3(cos(a) * 0.3, 0, sin(a) * 0.28), Vector3(80 + k * 4, k * 61, 0))
		_p(_cyl(0.05, 0.05, 0.7, 8), STEEL, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
		for t in 6:
			_p(_cyl(0.058, 0.058, 0.025, 8), STEEL_D, Vector3(0, -0.3 + t * 0.09, 0), Vector3.ZERO, Vector3.ONE, g)
		_p(_cyl(0.12, 0.12, 0.1, 6), STEEL_D, Vector3(0, 0.38, 0), Vector3.ZERO, Vector3.ONE, g)
	for k in 2:
		_p(_cyl(0.11, 0.11, 0.08, 6), STEEL_D, Vector3(-0.45 + k * 0.85, -0.1, 0.35 - k * 0.6))
	return 1.8


func _pieza_mecanica() -> float:
	# engranaje grande de acero con su eje y otro pequeño engranado al lado
	for spec in [[Vector3(-0.15, 0, 0.05), 0.42, 14, STEEL], [Vector3(0.5, 0.06, -0.22), 0.24, 9, STEEL_D]]:
		var g := _group(spec[0], Vector3(62, 18, 0))
		var r: float = spec[1]
		var n: int = spec[2]
		_p(_cyl(r, r, 0.12, 20), spec[3], Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
		for i in n:
			var a := TAU * float(i) / float(n)
			_p(_box(Vector3(0.1, 0.12, r * 0.32)), spec[3], Vector3(cos(a) * (r + 0.04), 0, sin(a) * (r + 0.04)), Vector3(0, -rad_to_deg(a) + 90, 0), Vector3.ONE, g)
		_p(_cyl(r * 0.55, r * 0.55, 0.13, 16), Color(spec[3]).darkened(0.25), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
		_p(_cyl(0.07, 0.07, 0.5, 8), Color("2b2f33"), Vector3(0, 0.12, 0), Vector3.ZERO, Vector3.ONE, g)
	return 1.9


func _muestras_hospital() -> float:
	# nevera portátil blanca con asa y tubos de sangre asomando
	var g := _group(Vector3.ZERO, Vector3(18, -30, 0))
	_p(_box(Vector3(1.1, 0.7, 0.7)), Color("e8e6df"), Vector3(0, 0, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.14, 0.12, 0.74)), Color("3d7ab8"), Vector3(0, 0.38, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.7, 0.06, 0.1)), Color("2f3336"), Vector3(0, 0.55, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.3, 0.3, 0.02)), Color("c8322a"), Vector3(0, 0.02, 0.36), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.1, 0.3, 0.025)), Color("f4f4f4"), Vector3(0, 0.02, 0.37), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.3, 0.1, 0.025)), Color("f4f4f4"), Vector3(0, 0.02, 0.37), Vector3.ZERO, Vector3.ONE, g)
	for k in 3:
		_p(_cyl(0.045, 0.045, 0.45, 8), Color("8a1a1a"), Vector3(-0.25 + k * 0.12, 0.6, -0.1), Vector3(0, 0, 8 - k * 8), Vector3.ONE, g)
	return 1.9


func _carta_interceptada() -> float:
	# carta doblada, con manchas y un sello de cera rojo
	var g := _group(Vector3.ZERO, Vector3(60, 0, -12))
	_p(_box(Vector3(1.2, 0.03, 0.85)), Color("e6d8b4"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.15, 0.035, 0.42)), Color("dccb9f"), Vector3(0, 0.02, -0.2), Vector3(6, 0, 0), Vector3.ONE, g)
	for k in 5:
		_p(_box(Vector3(0.8 - (k % 2) * 0.2, 0.04, 0.025)), Color("4a3a2a"), Vector3(-0.1, 0.03, 0.08 + k * 0.06), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.14, 0.14, 0.05, 12), Color("9a1f1a"), Vector3(0.38, 0.05, -0.18), Vector3.ZERO, Vector3.ONE, g)
	return 1.7


func _alijo() -> float:
	# caja del ejército verde oliva con cierres y letras estarcidas
	var g := _group(Vector3.ZERO, Vector3(16, -35, 0))
	_p(_box(Vector3(1.3, 0.6, 0.7)), Color("56603a"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.34, 0.12, 0.74)), Color("454e2e"), Vector3(0, 0.3, 0), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.42, 0.42]:
		_p(_box(Vector3(0.12, 0.2, 0.06)), Color("2f3336"), Vector3(x, 0.15, 0.37), Vector3.ZERO, Vector3.ONE, g)
	for k in 4:
		_p(_box(Vector3(0.1, 0.16, 0.02)), Color("e8e2c8"), Vector3(-0.2 + k * 0.13, -0.05, 0.36), Vector3.ZERO, Vector3.ONE, g)
	return 2.0


func _alijo_radio_1() -> float:
	return _alijo()


func _alijo_radio_2() -> float:
	return _alijo()


func _alijo_radio_3() -> float:
	return _alijo()


func _vacuna_experimental() -> float:
	# jeringuilla con líquido verde y un vial al lado
	var g := _group(Vector3(-0.1, 0, 0), Vector3(0, 0, -50))
	_p(_cyl(0.1, 0.1, 0.9, 12), Color(0.85, 0.9, 0.92), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.08, 0.08, 0.6, 12), Color("5fd46a"), Vector3(0, -0.1, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.02, 0.02, 0.35, 6), Color("c9ced2"), Vector3(0, -0.62, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.16, 0.16, 0.04, 12), Color("e8e8e8"), Vector3(0, 0.45, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.03, 0.03, 0.3, 6), Color("e8e8e8"), Vector3(0, 0.6, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.12, 0.12, 0.04, 12), Color("e8e8e8"), Vector3(0, 0.77, 0), Vector3.ZERO, Vector3.ONE, g)
	var v := _group(Vector3(0.55, -0.2, 0.1), Vector3.ZERO)
	_p(_cyl(0.13, 0.13, 0.35, 12), Color("5fd46a"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, v)
	_p(_cyl(0.1, 0.1, 0.1, 12), Color("2f3336"), Vector3(0, 0.22, 0), Vector3.ZERO, Vector3.ONE, v)
	return 1.8


func _plancha_casco() -> float:
	# dos planchas de chapa curvadas con remaches
	for k in 2:
		var g := _group(Vector3(0.1 * k, 0.12 * k, -0.1 * k), Vector3(40, -15 + k * 10, -20))
		for i in 5:
			var a := deg_to_rad(-30 + i * 15)
			_p(_box(Vector3(0.28, 0.05, 0.9)), Color("6f7a82").darkened(0.12 * k), Vector3(sin(a) * 0.6, (1.0 - cos(a)) * 0.6, 0), Vector3(0, 0, rad_to_deg(a)), Vector3.ONE, g)
		for i in 3:
			_p(_cyl(0.035, 0.035, 0.06, 6), Color("3d4246"), Vector3(-0.3 + i * 0.3, 0.06 + absf(i - 1) * 0.05, 0.38), Vector3.ZERO, Vector3.ONE, g)
	return 2.2


func _helice_barco() -> float:
	# hélice de bronce de tres palas con su cubo
	var g := _group(Vector3.ZERO, Vector3(60, 0, 20))
	_p(_cyl(0.16, 0.16, 0.35, 12), Color("b8863a"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	for k in 3:
		var a := TAU * float(k) / 3.0
		_p(Builder.sphere(0.32), Color("c9963f"), Vector3(cos(a) * 0.45, 0, sin(a) * 0.45), Vector3(0, -rad_to_deg(a), 25), Vector3(1.4, 0.18, 0.7), g)
	return 1.9


func _brujula_nautica() -> float:
	# brújula de bitácora: caja de madera, aro de latón, rosa de los vientos
	var g := _group(Vector3.ZERO, Vector3(48, 0, 0))
	_p(_cyl(0.55, 0.6, 0.3, 16), Color("7a5230"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.48, 0.48, 0.06, 20), Color("c9a24a"), Vector3(0, 0.17, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.42, 0.42, 0.06, 20), Color("efe6cf"), Vector3(0, 0.19, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.08, 0.04, 0.7)), Color("b8322a"), Vector3(0, 0.23, 0), Vector3(0, 20, 0), Vector3.ONE, g)
	_p(_box(Vector3(0.6, 0.035, 0.06)), Color("2f3336"), Vector3(0, 0.225, 0), Vector3(0, 20, 0), Vector3.ONE, g)
	return 1.6


func _perro_olfato() -> float:
	# hueso grande: el premio del entrenamiento
	var g := _group(Vector3.ZERO, Vector3(30, 20, -30))
	_p(_cyl(0.11, 0.11, 1.0, 10), Color("ece4cf"), Vector3.ZERO, Vector3(0, 0, 90), Vector3.ONE, g)
	for x in [-0.5, 0.5]:
		for z in [-0.1, 0.1]:
			_p(Builder.sphere(0.15), Color("ece4cf"), Vector3(x, 0, z), Vector3.ZERO, Vector3.ONE, g)
	return 1.5


func _perro_piel_dura() -> float:
	# chaleco de cuero para perro con chapa y hebillas
	var g := _group(Vector3.ZERO, Vector3(25, -30, 0))
	_p(Builder.sphere(0.5), Color("6b4428"), Vector3.ZERO, Vector3.ZERO, Vector3(1.4, 0.5, 0.9), g)
	_p(_box(Vector3(0.5, 0.06, 0.4)), Color("8f989e"), Vector3(0, 0.25, 0), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.45, 0.45]:
		_p(_box(Vector3(0.08, 0.5, 0.12)), Color("4a2e1a"), Vector3(x, -0.1, 0.35), Vector3.ZERO, Vector3.ONE, g)
	return 1.7


func _tela_resistente() -> float:
	# lona doblada en capas, color caqui, con costura
	for k in 3:
		var c := Color("8c8a5e").lerp(Color("6f7048"), float(k) / 2.0)
		_p(_box(Vector3(1.5, 0.1, 1.0)), c, Vector3(k * 0.03, k * 0.11, -k * 0.02), Vector3(0, k * 4, 0))
		_p(_box(Vector3(1.52, 0.012, 0.03)), Color("d9cfa2"), Vector3(k * 0.03, k * 0.11 + 0.056, 0.42 - k * 0.02), Vector3(0, k * 4, 0))
	_p(_box(Vector3(0.2, 0.36, 1.04)), Color("7d7b52"), Vector3(0.74, 0.12, 0), Vector3(0, 0, 8))
	return 2.1


# ------------------------------------------------- cocina, destilería, química y electrónica

func _clear(mesh: Mesh, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var m := M._clear(parent if parent else stage, mesh, color, pos, rot)
	return m


func _botella_vacia() -> float:
	# botella de plástico vacía, tumbada, con tapón azul (como las de la destilería)
	var g := _group(Vector3.ZERO, Vector3(0, 0, -60))
	_clear(_cyl(0.24, 0.24, 0.9, 10), Color(0.78, 0.88, 0.95, 0.55), Vector3(0, -0.1, 0), Vector3.ZERO, g)
	for k in 3:
		_p(_cyl(0.245, 0.245, 0.04, 10), Color("b9d3e2"), Vector3(0, -0.4 + k * 0.22, 0), Vector3.ZERO, Vector3.ONE, g)
	_clear(_cyl(0.1, 0.24, 0.3, 10), Color(0.78, 0.88, 0.95, 0.55), Vector3(0, 0.5, 0), Vector3.ZERO, g)
	_p(_cyl(0.11, 0.11, 0.12, 10), Color("3f7fb5"), Vector3(0, 0.7, 0), Vector3.ZERO, Vector3.ONE, g)
	return 1.6


func _lata_vacia() -> float:
	# lata abierta: cuerpo con aros, tapa doblada hacia atrás
	_p(_cyl(0.42, 0.42, 0.95, 12), Color("b9bfc3"), Vector3(0, -0.05, 0))
	for y in [-0.42, 0.0, 0.32]:
		_p(_cyl(0.43, 0.43, 0.05, 12), Color("9aa1a6"), Vector3(0, y, 0))
	_p(_cyl(0.38, 0.38, 0.02, 12), Color("4d5257"), Vector3(0, 0.43, 0))
	_p(_cyl(0.4, 0.4, 0.02, 12), Color("cfd4d7"), Vector3(0, 0.62, 0.32), Vector3(-70, 0, 0))
	return 1.6


func _cantimplora_vacia() -> float:
	# la cantimplora del diseño (cerámica clara con cinchas), destapada y con el tapón al lado
	_blob(71, Color("d8dbd8"), Vector3(0, -0.05, 0), Vector3(0.62, 0.7, 0.5), 0.1)
	_p(_cyl(0.6, 0.6, 0.2, 9), Color("b9a37f"), Vector3(0, -0.1, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.82))
	_p(_cyl(0.16, 0.22, 0.28, 8), Color("c9ccc9"), Vector3(0, 0.55, 0))
	_p(_cyl(0.14, 0.14, 0.04, 8), Color("2a2a2a"), Vector3(0, 0.7, 0))
	_p(_cyl(0.13, 0.15, 0.2, 8), Color("b98a56"), Vector3(0.5, -0.6, -0.3), Vector3(0, 0, 80))
	return 1.9


func _conserva_bayas() -> float:
	# lata con etiqueta morada y bayas pintadas
	_p(_cyl(0.42, 0.42, 0.95, 12), Color("b9bfc3"), Vector3(0, -0.05, 0))
	_p(_cyl(0.43, 0.43, 0.6, 12), Color("6a2a5a"), Vector3(0, -0.05, 0))
	_p(_cyl(0.435, 0.435, 0.08, 12), Color("e7d8b8"), Vector3(0, 0.18, 0))
	for k in 3:
		_blob(30 + k, Color("8a2f4a"), Vector3(-0.12 + k * 0.12, -0.12 + (k % 2) * 0.08, -0.4), Vector3(0.1, 0.1, 0.05), 0.05)
	_p(_cyl(0.4, 0.4, 0.04, 12), Color("cfd4d7"), Vector3(0, 0.44, 0))
	return 1.6


func _acido() -> float:
	# frasco de cristal grueso con líquido amarillo verdoso y calavera simple en la etiqueta
	_clear(_cyl(0.32, 0.36, 0.8, 8), Color(0.82, 0.9, 0.9, 0.45), Vector3(0, -0.1, 0))
	_p(_cyl(0.3, 0.34, 0.5, 8), Color("c8d44a"), Vector3(0, -0.24, 0))
	_p(_cyl(0.33, 0.35, 0.22, 8), Color("efe6d2"), Vector3(0, -0.12, 0))
	_p(_box(Vector3(0.14, 0.1, 0.02)), Color("2a2a2a"), Vector3(0, -0.08, -0.35))
	_p(_cyl(0.16, 0.2, 0.16, 8), Color(0.82, 0.9, 0.9), Vector3(0, 0.38, 0))
	_p(_cyl(0.19, 0.19, 0.14, 8), Color("2d2d2d"), Vector3(0, 0.52, 0))
	return 1.5


func _cable_cobre() -> float:
	# rollo de cable de cobre
	for k in 5:
		var t := TorusMesh.new()
		t.inner_radius = 0.38
		t.outer_radius = 0.46
		t.rings = 14
		t.ring_segments = 5
		_p(t, Color("c57a45").lightened(0.06 * (k % 2)), Vector3(0, -0.12 + k * 0.06, 0), Vector3(4 * (k % 2), 0, 0))
	_p(_cyl(0.025, 0.025, 0.6, 5), Color("d88b52"), Vector3(0.45, 0.1, -0.2), Vector3(70, 30, 0))
	return 1.4


func _circuito() -> float:
	# placa verde sencilla con chips y pistas
	_p(_box(Vector3(1.3, 0.06, 0.9)), Color("2f6b45"), Vector3.ZERO, Vector3(0, 20, 0))
	var g := _group(Vector3.ZERO, Vector3(0, 20, 0))
	for k in 4:
		_p(_box(Vector3(0.22, 0.08, 0.16)), Color("1e2420"), Vector3(-0.4 + k * 0.27, 0.07, -0.18), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.3, 0.1, 0.3)), Color("2a2a2a"), Vector3(-0.1, 0.08, 0.2), Vector3.ZERO, Vector3.ONE, g)
	for k in 3:
		_p(_cyl(0.06, 0.06, 0.14, 8), Color("c6a248"), Vector3(0.35 + k * 0.1, 0.1, 0.25), Vector3.ZERO, Vector3.ONE, g)
	for k in 5:
		_p(_box(Vector3(1.0, 0.012, 0.025)), Color("d1b25a"), Vector3(0, 0.035, -0.38 + k * 0.05), Vector3.ZERO, Vector3.ONE, g)
	return 1.7


func _bateria() -> float:
	# pila de laboratorio: tapas metálicas y núcleo verde que brilla (como en el banco de electrónica)
	_p(_cyl(0.36, 0.36, 0.14, 8), Color("6a6560"), Vector3(0, -0.45, 0))
	_p(_cyl(0.3, 0.3, 0.75, 8), Color("47d56a"), Vector3(0, 0.0, 0))
	_clear(_cyl(0.34, 0.34, 0.78, 8), Color(0.8, 0.95, 0.85, 0.35), Vector3(0, 0.0, 0))
	_p(_cyl(0.36, 0.36, 0.14, 8), Color("6a6560"), Vector3(0, 0.45, 0))
	_p(_cyl(0.12, 0.12, 0.1, 8), Color("8a8580"), Vector3(0, 0.56, 0))
	return 1.5


# ----------------------------------------------------------- conservas y comida podrida

func _sal() -> float:
	# salero de cristal con sal y tapa metálica agujereada
	_p(_cyl(0.3, 0.34, 0.8, 8), Color("dfe9ee"))
	_p(_cyl(0.305, 0.345, 0.55, 8), Color("f7f7f3"), Vector3(0, -0.12, 0))
	_p(_cyl(0.31, 0.31, 0.2, 10), Color("c9ced2"), Vector3(0, 0.5, 0))
	_p(_cyl(0.2, 0.31, 0.12, 10), Color("b3b9bd"), Vector3(0, 0.66, 0))
	for k in 5:
		var a := float(k) * TAU / 5.0
		_p(_cyl(0.025, 0.025, 0.02, 6), Color("4d5257"), Vector3(cos(a) * 0.1, 0.73, sin(a) * 0.1))
	return 1.6


func _tarro(lid: Color, steam: bool) -> float:
	_p(_cyl(0.42, 0.42, 0.85, 10), Color("bcd6d6"), Vector3(0, -0.08, 0))
	for k in 2:
		_p(_box(Vector3(0.06, 0.6, 0.02)), Color("eef7f7"), Vector3(-0.05 + k * 0.1, -0.05, 0.41))
	_p(_cyl(0.34, 0.36, 0.06, 10), Color(0.75, 0.85, 0.85), Vector3(0, -0.5, 0))
	_p(_cyl(0.33, 0.37, 0.12, 10), Color(0.8, 0.9, 0.9), Vector3(0, 0.4, 0))
	_p(_cyl(0.36, 0.36, 0.14, 10), lid, Vector3(0, 0.5, 0))
	_p(_cyl(0.3, 0.3, 0.02, 10), lid.lightened(0.15), Vector3(0, 0.58, 0))
	if steam:
		# etiqueta azul de "esterilizado"
		_p(_box(Vector3(0.5, 0.3, 0.02)), Color("3f7fb5"), Vector3(0.1, -0.1, 0.42))
		_p(_box(Vector3(0.3, 0.05, 0.021)), Color("eef2f5"), Vector3(0.1, -0.08, 0.43))
	return 1.7


func _tarro_cristal() -> float:
	return _tarro(Color("b98a3a"), false)


func _tarro_esterilizado() -> float:
	return _tarro(Color("c9ced2"), true)


func _comida_podrida() -> float:
	# filete verdoso con manchas y moscas
	_blob(41, Color("c8c6a0"), Vector3(0, -0.02, 0), Vector3(0.82, 0.16, 0.6), 0.12)
	_blob(42, Color("6f7a3a"), Vector3(0, 0.03, 0), Vector3(0.74, 0.18, 0.52), 0.12)
	for k in 5:
		_blob(50 + k, Color("3f4a22") if k % 2 == 0 else Color("8a8a3a"), Vector3(-0.3 + k * 0.15, 0.13, -0.15 + (k % 3) * 0.12), Vector3(0.12, 0.05, 0.1), 0.2)
	for k in 3:
		_p(_box(Vector3(0.07, 0.05, 0.09)), Color("1c1c1c"), Vector3(-0.2 + k * 0.22, 0.45 + (k % 2) * 0.15, 0.1))
	return 1.9


# ----------------------------------------------------------- compostadora y huerto

func _abono() -> float:
	# saco de arpillera abierto con compost oscuro asomando
	_blob(91, Color("a88a5a"), Vector3(0, -0.1, 0), Vector3(0.6, 0.62, 0.48), 0.1)
	_p(_cyl(0.42, 0.5, 0.2, 9), Color("b89a66"), Vector3(0, 0.42, 0))
	_blob(92, Color("3b2a1e"), Vector3(0, 0.55, 0), Vector3(0.42, 0.14, 0.36), 0.15)
	for k in 4:
		_blob(93 + k, [Color("6d8a3a"), Color("a8763a"), Color("5f7a30"), Color("4a3424")][k], Vector3(-0.18 + k * 0.12, 0.64, -0.05 + (k % 2) * 0.1), Vector3(0.08, 0.03, 0.06), 0.2)
	_p(_box(Vector3(0.5, 0.05, 0.02)), Color("7a6040"), Vector3(0, 0.0, 0.47))
	return 1.8


func _hortalizas() -> float:
	# dos zanahorias con hojas y tres patatas
	for k in 2:
		var g := _group(Vector3(-0.25 + k * 0.35, 0.05, -0.05 * k), Vector3(0, 30 * k, 70 + 10 * k))
		_p(_cyl(0.13, 0.02, 0.75, 8), Color("e8822e"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
		for j in 3:
			_p(_cyl(0.04, 0.0, 0.35, 5), Color("5f9a35"), Vector3(-0.04 + j * 0.04, 0.52, 0), Vector3(0, 0, -20 + j * 20), Vector3.ONE, g)
	for k in 3:
		_blob(70 + k, Color("b88a52"), Vector3(-0.35 + k * 0.32, -0.3, 0.25 - (k % 2) * 0.12), Vector3(0.2, 0.15, 0.17), 0.12)
	return 1.8


func _tierra() -> float:
	# montón de tierra marrón clara con piedrecitas
	_blob(101, Color("8a6440"), Vector3(0, -0.15, 0), Vector3(0.8, 0.42, 0.7), 0.12)
	_blob(102, Color("9c7449"), Vector3(0.1, 0.05, 0.05), Vector3(0.45, 0.3, 0.4), 0.12)
	for k in 5:
		var a := float(k) * 1.3
		_blob(110 + k, Color("9a9a92"), Vector3(cos(a) * 0.45, -0.3 + float(k % 2) * 0.15, sin(a) * 0.4), Vector3(0.08, 0.06, 0.07), 0.2)
	return 1.8


# ----------------------------------------------------------- madera de pino y trozos de mapa

func _madera_pino() -> float:
	# tres troncos de pino más gruesos y rojizos, con gotas de resina
	for k in 3:
		var g := _group(Vector3(-0.28 + k * 0.28, -0.2 + (1 if k == 1 else 0) * 0.4, 0.0 if k != 1 else -0.05), Vector3(0, 0, 90))
		_p(_cyl(0.24, 0.24, 1.5, 9), Color("7a4a2c"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
		_p(_cyl(0.2, 0.2, 0.02, 9), Color("d8b07a"), Vector3(0, 0.76, 0), Vector3.ZERO, Vector3.ONE, g)
		_p(_cyl(0.11, 0.11, 0.025, 9), Color("b88a52"), Vector3(0, 0.77, 0), Vector3.ZERO, Vector3.ONE, g)
	for k in 3:
		_blob(60 + k, Color("e0a83a"), Vector3(-0.3 + k * 0.3, 0.15 + (k % 2) * 0.2, -0.22), Vector3(0.05, 0.07, 0.04), 0.1)
	return 1.9


# ---------------------------------------------------------------- armas y munición

## Armas del banco de armas: el mismo modelo que se ve en la mano (WeaponModels), tumbado.
func _weapon(id: String, mods := {}) -> float:
	var m := WeaponModels.build(id)
	if not mods.is_empty():   # con los accesorios montados (y encuadrados: que no se salgan del icono)
		WeaponModels.add_mods(m, id, mods)
	var aabb := AABB()
	var first := true
	for c in m.get_children():
		if c is MeshInstance3D:
			var b: AABB = c.transform * c.mesh.get_aabb()
			aabb = b if first else aabb.merge(b)
			first = false
	var g := _group(Vector3.ZERO, Vector3.ZERO)
	g.add_child(m)
	if WeaponModels.is_ranged(id):
		# en diagonal (cañón hacia arriba a la derecha): las armas largas llenan mejor el cuadro
		var long_gun := aabb.size.z > 0.5
		m.rotation_degrees = Vector3(28 if long_gun else 12, -50, 0) if not id.begins_with("arco") else Vector3(0, -50, -20)
	else:
		# la hoja de perfil (plano YZ) de cara a la cámara y el mango en diagonal
		_front = true
		m.rotation_degrees = Vector3(0, -90, -40) if id != "hacha_guerra" else Vector3(0, 90, 40)
	m.position = -(m.basis * aabb.get_center())
	var big := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	return big * (0.92 if WeaponModels.is_ranged(id) and aabb.size.z > 0.5 else 1.1)


func _rounds(color_tip: Color, n: int, length: float, r: float, case_color := Color("c9a042")) -> void:
	for k in n:
		var g := _group(Vector3((k - (n - 1) / 2.0) * r * 2.6, 0, (k % 2) * r * 1.2), Vector3(0, 0, 8 * (k - 1)))
		_p(_cyl(r, r, length * 0.7, 10), case_color, Vector3(0, length * 0.35, 0), Vector3.ZERO, Vector3.ONE, g)
		_p(_cyl(r * 1.08, r * 1.08, length * 0.06, 10), case_color.darkened(0.25), Vector3(0, 0.0, 0), Vector3.ZERO, Vector3.ONE, g)
		if color_tip.a > 0.0:
			_p(_cyl(0.0, r * 0.85, length * 0.32, 10), color_tip, Vector3(0, length * 0.86, 0), Vector3.ZERO, Vector3.ONE, g)


func _bala_9mm() -> float:
	_rounds(Color("b9703f"), 3, 0.5, 0.09)
	return 1.0


func _bala_fusil() -> float:
	_rounds(Color("b9703f"), 3, 0.95, 0.075)
	return 1.25


func _bala_rifle() -> float:
	_rounds(Color("9a5a33"), 2, 1.2, 0.09)
	return 1.4


func _cartucho() -> float:
	_rounds(Color(0, 0, 0, 0), 3, 0.7, 0.13, Color("b23a2e"))
	for k in 3:   # culote de latón
		_p(_cyl(0.14, 0.14, 0.12, 10), Color("c9a042"), Vector3((k - 1) * 0.13 * 2.6, 0.04, (k % 2) * 0.13 * 1.2))
	return 1.3


func _casquillo_pistola() -> float:
	for k in 5:
		_p(_cyl(0.08, 0.08, 0.32, 10), Color("c9a042"), Vector3((k % 3 - 1) * 0.28, 0.0, (k / 3) * 0.3 - 0.15), Vector3(90, k * 50, 0))
	return 1.1


func _casquillo_fusil() -> float:
	for k in 4:
		_p(_cyl(0.065, 0.075, 0.62, 10), Color("c9a042"), Vector3((k % 2) * 0.3 - 0.15, 0.0, (k / 2) * 0.35 - 0.17), Vector3(90, k * 40 + 20, 0))
	return 1.25


func _cartucho_vacio() -> float:
	for k in 3:
		var g := _group(Vector3((k - 1) * 0.36, 0, (k % 2) * 0.2), Vector3(90, k * 35, 0))
		_p(_cyl(0.13, 0.13, 0.5, 10), Color("8f2f26"), Vector3(0, 0.05, 0), Vector3.ZERO, Vector3.ONE, g)
		_p(_cyl(0.14, 0.14, 0.12, 10), Color("c9a042"), Vector3(0, -0.24, 0), Vector3.ZERO, Vector3.ONE, g)
	return 1.25


func _flechas(short: bool) -> float:
	var length := 1.1 if short else 1.8
	for k in 3:
		var g := _group(Vector3((k - 1) * 0.18, 0, 0), Vector3(0, 0, -40 + k * 6))
		_p(_cyl(0.025, 0.025, length, 6), Color("8a5a32"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
		_p(_cyl(0.0, 0.06, 0.16, 4), Color("8a9094"), Vector3(0, length / 2.0 + 0.08, 0), Vector3.ZERO, Vector3.ONE, g)
		for sgn in [-1.0, 1.0]:
			_p(_box(Vector3(0.1, 0.24 if not short else 0.14, 0.01)), Color("d24b3a") if not short else Color("3a3a3a"), Vector3(sgn * 0.05, -length / 2.0 + 0.14, 0), Vector3.ZERO, Vector3.ONE, g)
	return length * 1.15


func _flecha() -> float:
	return _flechas(false)


func _virote() -> float:
	return _flechas(true)


func _plomo() -> float:
	_p(_box(Vector3(0.9, 0.28, 0.42)), Color("6e7377"), Vector3(0, 0, 0))
	_p(_box(Vector3(0.8, 0.04, 0.34)), Color("888d91"), Vector3(0, 0.16, 0))
	_blob(3, Color("5d6266"), Vector3(0.62, -0.05, 0.3), Vector3(0.18, 0.12, 0.16))
	_blob(5, Color("5d6266"), Vector3(-0.6, -0.06, 0.32), Vector3(0.14, 0.1, 0.14))
	return 1.6


func _trozo_mapa() -> float:
	# trozo de papel viejo rasgado con caminos y una cruz roja
	var g := _group(Vector3.ZERO, Vector3(10, 25, 0))
	_p(_box(Vector3(1.3, 0.02, 1.0)), Color("e0c896"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	for k in 6:
		_p(_box(Vector3(0.12, 0.022, 0.14)), Color("2c2620"), Vector3(-0.66 + 0.01, 0, -0.45 + k * 0.18), Vector3(0, 30 * (k % 2), 0), Vector3.ONE, g)
	for k in 5:
		_p(_box(Vector3(0.18, 0.025, 0.03)), Color("8a5a32"), Vector3(-0.4 + k * 0.2, 0.01, 0.1 * sin(k)), Vector3(0, 20 * k, 0), Vector3.ONE, g)
	_p(_box(Vector3(0.9, 0.025, 0.05)), Color("6e9aa6"), Vector3(0.1, 0.01, -0.3), Vector3(0, -15, 0), Vector3.ONE, g)
	_p(_box(Vector3(0.22, 0.03, 0.05)), Color("a8281e"), Vector3(0.35, 0.02, 0.25), Vector3(0, 45, 0), Vector3.ONE, g)
	_p(_box(Vector3(0.22, 0.03, 0.05)), Color("a8281e"), Vector3(0.35, 0.02, 0.25), Vector3(0, -45, 0), Vector3.ONE, g)
	return 1.8


func _trozo_mapa_2() -> float:
	return _trozo_mapa()


func _trozo_mapa_3() -> float:
	return _trozo_mapa()


# ------------------------------------------------------------------ Estación de tren y Central Nuclear

func _bomba_inyeccion() -> float:
	# bomba de inyección: cuerpo de aluminio con seis racores de latón y el tubo de gasóleo
	var g := _group(Vector3.ZERO, Vector3(0, 25, 0))
	var al := Color("aeb4b6")
	_p(_box(Vector3(1.5, 0.5, 0.5)), al, Vector3(0, 0, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.6, 0.12, 0.62)), al.darkened(0.2), Vector3(0, -0.3, 0), Vector3.ZERO, Vector3.ONE, g)
	for k in 6:
		_p(_cyl(0.07, 0.08, 0.3, 8), Color("c9a24a"), Vector3(-0.6 + k * 0.24, 0.4, 0), Vector3.ZERO, Vector3.ONE, g)
		_p(_cyl(0.09, 0.09, 0.06, 6), Color("a8842e"), Vector3(-0.6 + k * 0.24, 0.3, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.28, 0.28, 0.2, 12), al.darkened(0.1), Vector3(0.85, 0, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.12, 0.12, 0.25, 8), Color("3a3e40"), Vector3(1.0, 0, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.04, 0.04, 0.9, 6), Color("1f1f1f"), Vector3(-0.3, 0.1, 0.4), Vector3(0, 0, 90), Vector3.ONE, g)
	return 2.2


func _motor_arranque() -> float:
	# motor de arranque: cilindro negro con su piñón y el relé encima
	var g := _group(Vector3.ZERO, Vector3(0, 20, 0))
	_p(_cyl(0.36, 0.36, 1.1, 14), Color("2e3134"), Vector3(0, 0, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	for x in [-0.5, 0.5]:
		_p(_cyl(0.38, 0.38, 0.08, 14), Color("5a5f62"), Vector3(x, 0, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.18, 0.18, 0.3, 10), Color("b7bfc4"), Vector3(-0.75, 0, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	for k in 8:
		_p(_box(Vector3(0.28, 0.06, 0.06)), Color("9aa2a6"), Vector3(-0.78, cos(k * PI / 4.0) * 0.2, sin(k * PI / 4.0) * 0.2), Vector3(k * 45.0, 0, 0), Vector3.ONE, g)
	_p(_cyl(0.16, 0.16, 0.7, 10), Color("3a3e40"), Vector3(0.1, 0.42, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.05, 0.05, 0.12, 6), Color("c9a24a"), Vector3(0.45, 0.58, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.05, 0.05, 0.12, 6), Color("c43a2e"), Vector3(0.25, 0.58, 0), Vector3.ZERO, Vector3.ONE, g)
	return 2.1


func _valvula_freno() -> float:
	# válvula de freno: cuerpo de fundición rojo con la palanca y dos bocas roscadas
	var g := _group(Vector3.ZERO, Vector3(0, 30, 0))
	var red := Color("b8322a")
	_p(_box(Vector3(0.7, 0.7, 0.6)), red, Vector3(0, 0, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.3, 0.3, 0.2, 12), red.darkened(0.15), Vector3(0, 0.44, 0), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.5, 0.5]:
		_p(_cyl(0.13, 0.13, 0.35, 10), Color("c9a24a"), Vector3(x, -0.1, 0), Vector3(0, 0, 90), Vector3.ONE, g)
		_p(_cyl(0.16, 0.16, 0.06, 6), Color("a8842e"), Vector3(x * 1.3, -0.1, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.05, 0.05, 0.25, 6), Color("3a3e40"), Vector3(0, 0.62, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.9, 0.08, 0.1)), Color("3a3e40"), Vector3(0.35, 0.75, 0), Vector3(0, 0, 12), Vector3.ONE, g)
	_p(_cyl(0.08, 0.08, 0.16, 8), Color("1f1f1f"), Vector3(0.8, 0.84, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	return 2.0


func _contador_geiger() -> float:
	# contador Geiger: caja amarilla con la esfera de la aguja y la sonda unida por el cable
	var g := _group(Vector3.ZERO, Vector3(0, 20, 0))
	var y := Color("d9b21f")
	_p(_box(Vector3(1.1, 0.6, 0.7)), y, Vector3(0, 0, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.6, 0.06, 0.5)), Color("e8e2c8"), Vector3(-0.15, 0.32, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.04, 0.07, 0.36)), Color("c43a2e"), Vector3(-0.15, 0.36, 0.0), Vector3(0, 35, 0), Vector3.ONE, g)
	_p(_box(Vector3(0.62, 0.08, 0.08)), Color("2e3134"), Vector3(0.0, 0.6, 0), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.28, 0.28]:
		_p(_box(Vector3(0.06, 0.32, 0.06)), Color("2e3134"), Vector3(x, 0.44, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.07, 0.07, 0.12, 8), Color("2e3134"), Vector3(0.35, 0.33, 0.15), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.11, 0.11, 0.9, 10), Color("6a6f72"), Vector3(0.2, -0.38, 0.75), Vector3(0, 70, 90), Vector3.ONE, g)
	_p(_cyl(0.03, 0.03, 0.5, 6), Color("1f1f1f"), Vector3(0.55, -0.2, 0.45), Vector3(50, 0, 20), Vector3.ONE, g)
	return 2.3


func _traje_nbq() -> float:
	# traje NBQ amarillo tendido: cuerpo, mangas y perneras, capucha, puños negros y franjas reflectantes
	var rub := Color("d9b21f")
	var g := _group(Vector3.ZERO, Vector3(-60, 20, 0))
	_p(_box(Vector3(0.8, 1.0, 0.22)), rub, Vector3(0, 0.2, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.26, 0.3, 0.32, 10), rub.darkened(0.08), Vector3(0, 0.82, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.82, 0.07, 0.24)), Color("e6e6dc"), Vector3(0, 0.05, 0.01), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.56, 0.56]:
		var arm := Node3D.new()
		arm.position = Vector3(x * 0.8, 0.62, 0)
		arm.rotation_degrees = Vector3(0, 0, x * 60)
		g.add_child(arm)
		_p(_box(Vector3(0.24, 0.78, 0.2)), rub, Vector3(0, -0.32, 0), Vector3.ZERO, Vector3.ONE, arm)
		_p(_box(Vector3(0.26, 0.12, 0.22)), Color("2a2c2e"), Vector3(0, -0.74, 0), Vector3.ZERO, Vector3.ONE, arm)
	for x in [-0.21, 0.21]:
		_p(_box(Vector3(0.3, 0.85, 0.22)), rub, Vector3(x, -0.68, 0), Vector3.ZERO, Vector3.ONE, g)
		_p(_box(Vector3(0.32, 0.18, 0.24)), Color("2a2c2e"), Vector3(x, -1.12, 0), Vector3.ZERO, Vector3.ONE, g)
		_p(_box(Vector3(0.31, 0.06, 0.23)), Color("e6e6dc"), Vector3(x, -0.6, 0.01), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.05, 0.85, 0.24)), Color("3a3e40"), Vector3(0, 0.25, 0.01), Vector3.ZERO, Vector3.ONE, g)
	return 2.8


func _mascara_gas() -> float:
	# máscara de gas: careta de goma, dos visores redondos, el filtro delante y las correas
	var g := _group(Vector3.ZERO, Vector3(0, 40, 0))
	var rub := Color("3a3e40")
	var face := SphereMesh.new()
	face.radius = 0.6
	face.height = 1.2
	face.radial_segments = 12
	face.rings = 6
	_p(face, rub, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.15, 0.6), g)
	for x in [-0.26, 0.26]:
		_p(_cyl(0.2, 0.2, 0.12, 12), Color("6a6f72"), Vector3(x, 0.22, 0.34), Vector3(90, 0, 0), Vector3.ONE, g)
		_p(_cyl(0.15, 0.15, 0.14, 12), Color("2a4a55"), Vector3(x, 0.22, 0.36), Vector3(90, 0, 0), Vector3.ONE, g)
	_p(_cyl(0.24, 0.24, 0.4, 12), Color("5a6a5a"), Vector3(0, -0.32, 0.5), Vector3(70, 0, 0), Vector3.ONE, g)
	_p(_cyl(0.25, 0.25, 0.06, 12), Color("3a4a3a"), Vector3(0, -0.39, 0.68), Vector3(70, 0, 0), Vector3.ONE, g)
	for y in [0.45, -0.1]:
		_p(_box(Vector3(1.3, 0.07, 0.05)), Color("2a2c2e"), Vector3(0, y, -0.12), Vector3.ZERO, Vector3.ONE, g)
	return 2.0


func _pastillas_yodo() -> float:
	# blíster de pastillas de yodo con su caja blanca y la franja azul
	var g := _group(Vector3.ZERO, Vector3(0, -25, 0))
	_p(_box(Vector3(0.9, 0.5, 0.35)), Color("eceae2"), Vector3(-0.25, 0.05, -0.2), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.92, 0.14, 0.37)), Color("2f5a9a"), Vector3(-0.25, 0.12, -0.2), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.2, 0.2, 0.02)), Color("c43a2e"), Vector3(-0.5, 0.06, -0.01), Vector3.ZERO, Vector3.ONE, g)
	var b := _group(Vector3(0.25, -0.25, 0.35), Vector3(15, 20, 0))
	_p(_box(Vector3(0.9, 0.04, 0.6)), Color("c8ccd0"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, b)
	for i in 4:
		for j in 2:
			_p(_cyl(0.08, 0.09, 0.07, 10), Color("f2f0e6"), Vector3(-0.3 + i * 0.2, 0.04, -0.14 + j * 0.28), Vector3.ZERO, Vector3.ONE, b)
	return 1.8


# ------------------------------------------------------------------ piezas del generador

func _motor_pequeno() -> float:
	# motor pequeño de gasolina: bloque con aletas, tapa de balancines roja, polea, filtro y carburador
	var g := _group(Vector3.ZERO, Vector3(0, 30, 0))
	var al := Color("8a8f93")
	_p(_box(Vector3(1.0, 0.75, 0.8)), al, Vector3(0, 0, 0), Vector3.ZERO, Vector3.ONE, g)
	for k in 6:
		_p(_box(Vector3(0.62, 0.04, 0.84)), al.darkened(0.12), Vector3(0.1, 0.42 + k * 0.07, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.62, 0.14, 0.7)), Color("b8322a"), Vector3(0.1, 0.9, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.32, 0.32, 0.08, 16), Color("2a2a2a"), Vector3(-0.55, 0.0, 0.1), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.1, 0.1, 0.14, 10), Color("b7bfc4"), Vector3(-0.62, 0.0, 0.1), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.18, 0.18, 0.22, 12), Color("2e3134"), Vector3(0.62, 0.15, 0.25), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_box(Vector3(0.2, 0.2, 0.18)), Color("c9a24a"), Vector3(0.6, -0.15, 0.3), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.2, 0.1, 0.95)), Color("3a3e40"), Vector3(0, -0.42, 0), Vector3.ZERO, Vector3.ONE, g)
	return 2.3


func _alternador() -> float:
	# alternador: carcasa redonda con rejillas, polea delante y bornes
	var g := _group(Vector3.ZERO, Vector3(0, 35, 0))
	var al := Color("aeb4b6")
	_p(_cyl(0.5, 0.5, 0.7, 18), al, Vector3(0, 0, 0), Vector3(90, 0, 0), Vector3.ONE, g)
	for k in 8:
		var a := k * TAU / 8.0
		_p(_box(Vector3(0.06, 0.06, 0.5)), al.darkened(0.3), Vector3(cos(a) * 0.5, sin(a) * 0.5, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.22, 0.22, 0.12, 16), Color("2a2a2a"), Vector3(0, 0, 0.45), Vector3(90, 0, 0), Vector3.ONE, g)
	_p(_cyl(0.08, 0.08, 0.2, 8), Color("b7bfc4"), Vector3(0, 0, 0.52), Vector3(90, 0, 0), Vector3.ONE, g)
	_p(_box(Vector3(0.18, 0.16, 0.16)), Color("2e3134"), Vector3(0.0, 0.55, -0.2), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.04, 0.04, 0.12, 6), Color("c43a2e"), Vector3(0.05, 0.68, -0.2), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.25, 0.1, 0.12)), al.darkened(0.15), Vector3(-0.55, -0.2, 0.0), Vector3.ZERO, Vector3.ONE, g)
	return 1.8


func _tubo_escape() -> float:
	# tubo de escape: tubo doblado con el silenciador y la boca negra
	var g := _group(Vector3.ZERO, Vector3(0, 20, -15))
	var st := Color("7a7f82")
	_p(_cyl(0.07, 0.07, 1.1, 10), st, Vector3(-0.7, 0.25, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.07, 0.07, 0.5, 10), st, Vector3(-1.25, 0.45, 0), Vector3(0, 0, 25), Vector3.ONE, g)
	_p(_cyl(0.24, 0.24, 0.9, 16), Color("4a4f52"), Vector3(0.25, 0.25, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.25, 0.25, 0.05, 16), Color("6a6f72"), Vector3(-0.2, 0.25, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.25, 0.25, 0.05, 16), Color("6a6f72"), Vector3(0.7, 0.25, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.07, 0.07, 0.4, 10), st, Vector3(0.9, 0.25, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.075, 0.075, 0.03, 10), Color("1d1d1b"), Vector3(1.1, 0.25, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_box(Vector3(0.6, 0.14, 0.02)), Color("7a4a32"), Vector3(0.25, 0.1, 0.24), Vector3.ZERO, Vector3.ONE, g)
	return 2.6


func _deposito_combustible() -> float:
	# depósito de chapa roja con tapón, grifo de salida y soportes
	var g := _group(Vector3.ZERO, Vector3(0, 30, 0))
	var red := Color("b8322a")
	_p(_box(Vector3(1.1, 0.6, 0.65)), red, Vector3(0, 0, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.0, 0.12, 0.55)), red.lightened(0.1), Vector3(0, 0.34, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.11, 0.11, 0.12, 12), Color("2e3134"), Vector3(0.25, 0.46, 0.05), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(1.12, 0.05, 0.67)), red.darkened(0.25), Vector3(0, 0.05, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.04, 0.04, 0.2, 8), Color("c9a24a"), Vector3(-0.3, -0.38, 0.1), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.14, 0.05, 0.05)), Color("2e3134"), Vector3(-0.3, -0.45, 0.18), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.4, 0.4]:
		_p(_box(Vector3(0.08, 0.06, 0.8)), Color("3a3e40"), Vector3(x, -0.32, 0), Vector3.ZERO, Vector3.ONE, g)
	return 1.9


# ----------------------------------------------------------------- granja

func _gallina() -> float:
	var g := _group(Vector3.ZERO, Vector3(0, -35, 0))
	var w := Color("f2efe6")
	_p(Nature.blob(7, 0.1, 7, 4, false), w, Vector3(0, 0, 0), Vector3.ZERO, Vector3(0.42, 0.38, 0.55), g)
	_p(Nature.blob(3, 0.1, 7, 4, false), w, Vector3(0, 0.42, -0.42), Vector3.ZERO, Vector3.ONE * 0.22, g)
	_p(_box(Vector3(0.1, 0.16, 0.2)), Color("d63a2c"), Vector3(0, 0.66, -0.42), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.08, 0.1, 0.07)), Color("d63a2c"), Vector3(0, 0.3, -0.6), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.1, 0.08, 0.16)), Color("e8a72a"), Vector3(0, 0.42, -0.68), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.3, 0.42, 0.1)), w.darkened(0.12), Vector3(0, 0.25, 0.5), Vector3(-30, 0, 0), Vector3.ONE, g)
	for sx in [-0.4, 0.4]:
		_p(_box(Vector3(0.06, 0.26, 0.42)), w.darkened(0.08), Vector3(sx, 0.05, 0.02), Vector3(0, 0, sx * 20), Vector3.ONE, g)
	for sx in [-0.14, 0.14]:
		_p(_box(Vector3(0.05, 0.3, 0.05)), Color("e8a72a"), Vector3(sx, -0.48, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.05, 0.05, 0.05)), Color("1d1d1b"), Vector3(0.12, 0.47, -0.55), Vector3.ZERO, Vector3.ONE, g)
	return 1.7


func _enjambre() -> float:
	var g := _group(Vector3.ZERO, Vector3(0, 25, 0))
	_p(_box(Vector3(0.9, 0.55, 0.6)), Color("b98a5a"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.95, 0.06, 0.65)), Color("5e3b1f"), Vector3(0, 0.3, 0), Vector3.ZERO, Vector3.ONE, g)
	for x in [-0.25, 0.0, 0.25]:   # rejilla de ventilación
		_p(_box(Vector3(0.12, 0.3, 0.02)), Color("3a2a1a"), Vector3(x, 0.0, -0.31), Vector3.ZERO, Vector3.ONE, g)
	for k in 7:
		var a := k * 0.9
		_p(_box(Vector3(0.07, 0.05, 0.09)), Color("e2b021"), Vector3(cos(a) * 0.6, 0.45 + (k % 3) * 0.1, sin(a) * 0.45), Vector3(0, k * 40, 0), Vector3.ONE, g)
		_p(_box(Vector3(0.025, 0.051, 0.091)), Color("2a1d12"), Vector3(cos(a) * 0.6, 0.45 + (k % 3) * 0.1, sin(a) * 0.45), Vector3(0, k * 40, 0), Vector3.ONE, g)
	return 1.7


func _egg(pos: Vector3, rot := Vector3.ZERO, col := Color("efe2c8")) -> void:
	var e := SphereMesh.new()
	e.radius = 0.22
	e.height = 0.58
	e.radial_segments = 10
	e.rings = 6
	_p(e, col, pos, rot)


func _huevo() -> float:
	_egg(Vector3(-0.15, 0, 0), Vector3(0, 0, -15))
	_egg(Vector3(0.22, -0.08, 0.15), Vector3(80, 0, 20), Color("d9b98c"))
	return 1.1


func _huevos_fritos() -> float:
	_p(_cyl(0.62, 0.55, 0.06, 18), Color("2e3134"), Vector3(0, -0.05, 0))
	_p(_box(Vector3(0.12, 0.05, 0.6)), Color("2e3134"), Vector3(0, -0.04, 0.85))
	for c in [Vector3(-0.2, 0, -0.1), Vector3(0.22, 0, 0.12)]:
		_blob(int(c.x * 100) + 9, Color("f8f5ec"), c + Vector3(0, 0.0, 0), Vector3(0.3, 0.04, 0.28), 0.25)
		var y := SphereMesh.new()
		y.radius = 0.11
		y.height = 0.11
		y.is_hemisphere = true
		y.radial_segments = 10
		_p(y, Color("f2a81d"), c + Vector3(0.02, 0.04, 0))
	return 1.6


func _pluma() -> float:
	var g := _group(Vector3.ZERO, Vector3(0, 30, 35))
	_p(_cyl(0.015, 0.02, 1.3, 6), Color("e8e0cf"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	for k in 9:
		var y := -0.3 + k * 0.1
		var l := 0.26 - absf(k - 4) * 0.035
		for sx in [-1, 1]:
			_p(_box(Vector3(l, 0.07, 0.015)), Color("f4f1ea").darkened(0.04 * (k % 2)), Vector3(sx * (l / 2.0 + 0.01), y, 0), Vector3(0, 0, sx * 28), Vector3.ONE, g)
	return 1.5


func _miel() -> float:
	_p(_cyl(0.3, 0.3, 0.6, 14), Color("e09a1a"), Vector3(0, -0.05, 0))
	_p(_cyl(0.31, 0.31, 0.62, 14), Color(0.95, 0.75, 0.3, 1.0).lightened(0.1), Vector3(0, -0.05, 0), Vector3.ZERO, Vector3(1, 0.98, 1)).transparency = 0.55
	_p(_cyl(0.32, 0.32, 0.12, 14), Color("c9a24a"), Vector3(0, 0.31, 0))
	_p(_cyl(0.36, 0.33, 0.05, 14), Color("b8322a"), Vector3(0, 0.38, 0))
	_p(_box(Vector3(0.4, 0.26, 0.02)), Color("f2e3b8"), Vector3(0, -0.05, -0.31))
	_p(_box(Vector3(0.12, 0.12, 0.022)), Color("e2b021"), Vector3(0, -0.05, -0.322), Vector3(0, 0, 45))
	return 1.1


func _cera() -> float:
	var g := _group(Vector3.ZERO, Vector3(0, 30, 0))
	_p(_box(Vector3(0.8, 0.3, 0.5)), Color("e8cf7a"), Vector3(0, 0, 0), Vector3.ZERO, Vector3.ONE, g)
	for i in 4:
		for j in 3:
			var h := _p(_cyl(0.07, 0.07, 0.04, 6), Color("c9a24a"), Vector3(-0.27 + i * 0.18 + (j % 2) * 0.09, 0.15, -0.15 + j * 0.15), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.5, 0.2, 0.35)), Color("f1dd96"), Vector3(0.15, -0.05, 0.5), Vector3(0, 25, 0), Vector3.ONE, g)
	return 1.6


# ------------------------------------------------------- accesorios de armas

func _silenciador() -> float:
	var g := _group(Vector3.ZERO, Vector3(0, -40, 70))
	_p(_cyl(0.16, 0.16, 1.2, 14), Color("2b2d2f"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.17, 0.17, 0.06, 14), Color("4a4f52"), Vector3(0, 0.55, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.17, 0.17, 0.06, 14), Color("4a4f52"), Vector3(0, -0.55, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.08, 0.08, 0.2, 10), Color("8f989e"), Vector3(0, -0.68, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.06, 0.06, 0.02, 10), Color("0d0d0d"), Vector3(0, 0.6, 0), Vector3.ZERO, Vector3.ONE, g)
	return 1.6


func _mira() -> float:
	var g := _group(Vector3.ZERO, Vector3(0, -40, 90))
	_p(_cyl(0.11, 0.11, 0.9, 14), Color("2b2d2f"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.17, 0.12, 0.25, 14), Color("2b2d2f"), Vector3(0, 0.5, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.15, 0.15, 0.02, 14), Color("3f7fb0"), Vector3(0, 0.63, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.15, 0.11, 0.22, 14), Color("2b2d2f"), Vector3(0, -0.5, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.06, 0.06, 0.16, 10), Color("4a4f52"), Vector3(0.14, 0.05, 0), Vector3(0, 0, 90), Vector3.ONE, g)
	_p(_cyl(0.06, 0.06, 0.16, 10), Color("4a4f52"), Vector3(0, 0.05, 0.14), Vector3(90, 0, 0), Vector3.ONE, g)
	for y in [-0.25, 0.25]:
		_p(_box(Vector3(0.1, 0.08, 0.26)), Color("4a4f52"), Vector3(-0.14, y, 0), Vector3.ZERO, Vector3.ONE, g)
	return 1.4


func _cargador_ampliado() -> float:
	var g := _group(Vector3.ZERO, Vector3(0, 30, 12))
	_p(_box(Vector3(0.26, 0.95, 0.5)), Color("2b2d2f"), Vector3(0, 0, 0), Vector3(0, 0, 0), Vector3.ONE, g)
	_p(_box(Vector3(0.28, 0.12, 0.55)), Color("4a4f52"), Vector3(0, -0.52, 0.02), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.2, 0.06, 0.3)), Color("c9a042"), Vector3(0, 0.5, -0.05), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.06, 0.06, 0.18, 8), Color("b9703f"), Vector3(0, 0.55, 0.14), Vector3(90, 0, 0), Vector3.ONE, g)
	for k in 3:
		_p(_box(Vector3(0.27, 0.02, 0.4)), Color("3a3e40"), Vector3(0, -0.25 + k * 0.22, 0), Vector3.ZERO, Vector3.ONE, g)
	return 1.4


func _cartucho_incendiario() -> float:
	_rounds(Color(0, 0, 0, 0), 3, 0.7, 0.13, Color("e07b1f"))
	for k in 3:
		_p(_cyl(0.14, 0.14, 0.12, 10), Color("c9a042"), Vector3((k - 1) * 0.13 * 2.6, 0.04, (k % 2) * 0.13 * 1.2))
		_p(_cyl(0.135, 0.135, 0.06, 10), Color("c0392b"), Vector3((k - 1) * 0.13 * 2.6, 0.62, (k % 2) * 0.13 * 1.2))
	return 1.3


func _bala_perforante() -> float:
	_rounds(Color("1d1d1b"), 3, 0.95, 0.075)
	return 1.25


# ----------------------------------------------------------------- abrigo

func _abrigo_invierno() -> float:
	var c := Color("8c6a44")
	var fur := Color("e6dcc8")
	var g := _group(Vector3.ZERO, Vector3(0, 215, 0))
	_p(_box(Vector3(0.9, 1.25, 0.32)), c, Vector3(0, -0.05, 0), Vector3.ZERO, Vector3.ONE, g)
	for sx in [-1, 1]:
		_p(_box(Vector3(0.26, 1.0, 0.28)), c.darkened(0.06), Vector3(sx * 0.6, 0.0, 0), Vector3(0, 0, sx * 12), Vector3.ONE, g)
		_p(_box(Vector3(0.28, 0.12, 0.3)), fur, Vector3(sx * 0.67, -0.5, 0), Vector3(0, 0, sx * 12), Vector3.ONE, g)
	_p(_box(Vector3(0.95, 0.2, 0.36)), fur, Vector3(0, 0.6, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_box(Vector3(0.1, 1.15, 0.02)), fur.darkened(0.08), Vector3(0, -0.05, -0.17), Vector3.ZERO, Vector3.ONE, g)
	for k in 3:
		_p(_box(Vector3(0.07, 0.07, 0.03)), Color("5e3b1f"), Vector3(0.1, 0.25 - k * 0.3, -0.18), Vector3.ZERO, Vector3.ONE, g)
	for sx in [-0.28, 0.28]:
		_p(_box(Vector3(0.22, 0.16, 0.02)), c.darkened(0.15), Vector3(sx, -0.35, -0.17), Vector3.ZERO, Vector3.ONE, g)
	return 2.0


func _gorro_lana() -> float:
	var top := SphereMesh.new()
	top.radius = 0.42
	top.height = 0.6
	top.is_hemisphere = true
	top.radial_segments = 12
	top.rings = 5
	_p(top, Color("a8382e"), Vector3(0, 0.05, 0))
	_p(_cyl(0.44, 0.44, 0.18, 14), Color("8a2c24"), Vector3(0, 0.0, 0))
	for k in 10:
		var a := k * TAU / 10.0
		_p(_box(Vector3(0.04, 0.17, 0.04)), Color("7a241e"), Vector3(cos(a) * 0.445, 0.0, sin(a) * 0.445), Vector3(0, -rad_to_deg(a), 0))
	var pom := SphereMesh.new()
	pom.radius = 0.15
	pom.height = 0.3
	pom.radial_segments = 8
	pom.rings = 4
	_p(pom, Color("efe6d6"), Vector3(0, 0.62, 0))
	return 1.3


func _sombrero_paja() -> float:
	var g := _group(Vector3.ZERO, Vector3(12, 0, 8))
	_p(_cyl(0.75, 0.75, 0.04, 18), Color("d8bf7a"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.32, 0.38, 0.32, 14), Color("cdb26c"), Vector3(0, 0.18, 0), Vector3.ZERO, Vector3.ONE, g)
	_p(_cyl(0.385, 0.385, 0.08, 14), Color("6a3a2a"), Vector3(0, 0.07, 0), Vector3.ZERO, Vector3.ONE, g)
	for k in 6:
		_p(_box(Vector3(1.48, 0.005, 0.015)), Color("b89b58"), Vector3(0, 0.023, 0), Vector3(0, k * 30, 0), Vector3.ONE, g)
	return 1.8


# ------------------------------------------- iconos de habilidades (assets/icons/habilidades/)
# Se piden sueltos: item_render.tscn -- <dir> fibra hab_constructor hab_carpintero ...

func _hab_constructor() -> float:
	var plano := _group(Vector3(0, -0.35, 0), Vector3(0, 30, 0))
	_p(_box(Vector3(1.3, 0.04, 0.95)), Color("2f6fb0"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, plano)
	for k in 5:
		_p(_box(Vector3(1.1, 0.045, 0.012)), Color("a9cbe8"), Vector3(0, 0.0, -0.36 + k * 0.18), Vector3.ZERO, Vector3.ONE, plano)
		_p(_box(Vector3(0.012, 0.045, 0.8)), Color("a9cbe8"), Vector3(-0.5 + k * 0.25, 0.0, 0), Vector3.ZERO, Vector3.ONE, plano)
	var h := _group(Vector3(0.05, 0.05, 0), Vector3(0, 30, -38))
	_p(_cyl(0.06, 0.07, 1.1), Color("b9773f"), Vector3(0, -0.1, 0), Vector3.ZERO, Vector3.ONE, h)
	_p(_cyl(0.075, 0.075, 0.28), Color("3a3e40"), Vector3(0, -0.5, 0), Vector3.ZERO, Vector3.ONE, h)
	_p(_box(Vector3(0.5, 0.16, 0.18)), Color("8f989e"), Vector3(0, 0.5, 0), Vector3.ZERO, Vector3.ONE, h)
	_p(_box(Vector3(0.14, 0.2, 0.2)), Color("6a7277"), Vector3(-0.27, 0.5, 0), Vector3.ZERO, Vector3.ONE, h)
	_p(_box(Vector3(0.22, 0.08, 0.12)), Color("8f989e"), Vector3(0.33, 0.55, 0), Vector3(0, 0, -25), Vector3.ONE, h)
	return 1.9


func _hab_carpintero() -> float:
	for k in 3:
		_p(_box(Vector3(1.4, 0.16, 0.36)), Color("a8743f").darkened(0.08 * k), Vector3(0, -0.45 + k * 0.17, -0.2 + k * 0.17), Vector3(0, 8 - k * 9, 0))
	var saw := _group(Vector3(0.0, 0.25, 0.1), Vector3(70, 20, -30))
	_p(_box(Vector3(1.0, 0.36, 0.02)), Color("c9d0d4"), Vector3(0.1, 0, 0), Vector3.ZERO, Vector3.ONE, saw)
	for k in 12:
		_p(_box(Vector3(0.05, 0.05, 0.021)), Color("8f989e"), Vector3(-0.35 + k * 0.08, -0.19, 0), Vector3(0, 0, 45), Vector3.ONE, saw)
	_p(_box(Vector3(0.3, 0.42, 0.1)), Color("b9773f"), Vector3(-0.5, 0.04, 0), Vector3.ZERO, Vector3.ONE, saw)
	_p(_box(Vector3(0.14, 0.2, 0.11)), Color("3a2a1a"), Vector3(-0.5, 0.06, 0), Vector3.ZERO, Vector3.ONE, saw)
	return 1.9


func _hab_luchador() -> float:
	for sgn in [-1, 1]:
		var k := _group(Vector3(0, 0, 0), Vector3(0, 30, sgn * 40))
		_p(_box(Vector3(0.14, 1.1, 0.04)), Color("d6dde0"), Vector3(0, 0.25, 0), Vector3.ZERO, Vector3.ONE, k)
		_p(_box(Vector3(0.3, 0.06, 0.1)), Color("5d656a"), Vector3(0, -0.32, 0), Vector3.ZERO, Vector3.ONE, k)
		_p(_cyl(0.06, 0.06, 0.32), Color("4a2e1a"), Vector3(0, -0.52, 0), Vector3.ZERO, Vector3.ONE, k)
	var f := _group(Vector3(0, 0.05, 0.25), Vector3(0, 30, 0))
	_blob(5, Color("d9a074"), Vector3(0, 0, 0), Vector3(0.42, 0.42, 0.34), 0.1, f)
	for k in 4:
		_blob(9 + k, Color("e0ab80"), Vector3(-0.24 + k * 0.16, 0.24, 0.16), Vector3(0.11, 0.12, 0.13), 0.08, f)
	_blob(17, Color("d9a074"), Vector3(-0.36, -0.02, 0.18), Vector3(0.1, 0.18, 0.1), 0.08, f)
	_p(_cyl(0.24, 0.26, 0.4), Color("b8663a"), Vector3(0, -0.5, 0), Vector3.ZERO, Vector3.ONE, f)
	return 1.9


func _hab_tirador() -> float:
	var g := WeaponModels.build("pistola")
	g.scale = Vector3.ONE * 4.5
	g.rotation_degrees = Vector3(0, 90, 0)
	g.position = Vector3(-0.1, -0.2, 0)
	stage.add_child(g)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.42
	ring.outer_radius = 0.5
	_p(ring, Color("c0392b"), Vector3(0.15, 0.25, 0.2), Vector3(60, 30, 0))
	for k in 4:
		var a := k * PI / 2.0
		_p(_box(Vector3(0.05, 0.25, 0.05)), Color("c0392b"), Vector3(0.15, 0.25, 0.2) + Basis(Vector3(1, 0, 0).rotated(Vector3.UP, deg_to_rad(30)), deg_to_rad(60)) * Vector3(cos(a) * 0.62, 0, sin(a) * 0.62))
	return 1.8


func _hab_explorador() -> float:
	var c := _group(Vector3(-0.35, -0.15, 0.2), Vector3(70, 30, 0))
	_p(_cyl(0.42, 0.42, 0.12, 20), Color("b8963c"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, c)
	_p(_cyl(0.36, 0.36, 0.13, 20), Color("efe2c0"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, c)
	_p(_box(Vector3(0.06, 0.14, 0.42)), Color("c0392b"), Vector3(0, 0.02, -0.12), Vector3.ZERO, Vector3.ONE, c)
	_p(_box(Vector3(0.06, 0.14, 0.42)), Color("3a3e40"), Vector3(0, 0.02, 0.12), Vector3.ZERO, Vector3.ONE, c)
	_p(_cyl(0.07, 0.07, 0.14), Color("b8963c"), Vector3(0, 0, -0.48), Vector3(90, 0, 0), Vector3.ONE, c)
	var b := _group(Vector3(0.35, 0.15, -0.1), Vector3(0, 30, 0))
	for sx in [-0.17, 0.17]:
		_p(_cyl(0.15, 0.15, 0.55), Color("2b2d2f"), Vector3(sx, 0, 0), Vector3(90, 0, 0), Vector3.ONE, b)
		_p(_cyl(0.13, 0.13, 0.02), Color("3f7fb0"), Vector3(sx, 0, -0.28), Vector3(90, 0, 0), Vector3.ONE, b)
	_p(_box(Vector3(0.2, 0.1, 0.22)), Color("5d656a"), Vector3(0, 0, 0), Vector3.ZERO, Vector3.ONE, b)
	return 1.9


# ----------------------------------------------------------------- huerto

func _tomate() -> float:
	for p in [Vector3(-0.22, 0, 0.1), Vector3(0.25, -0.05, -0.05)]:
		_blob(int(p.x * 50) + 3, Color("d6352a"), p, Vector3(0.32, 0.27, 0.32), 0.06)
		for k in 5:
			var a := k * TAU / 5.0
			_p(_box(Vector3(0.05, 0.02, 0.16)), Color("3f7a2c"), p + Vector3(cos(a) * 0.07, 0.26, sin(a) * 0.07), Vector3(0, -rad_to_deg(a) + 90, 15))
		_p(_cyl(0.02, 0.025, 0.1), Color("3f7a2c"), p + Vector3(0, 0.31, 0))
	return 1.3


func _zanahoria() -> float:
	for k in 2:
		var g := _group(Vector3(-0.15 + k * 0.3, 0, k * 0.1), Vector3(0, 30 * k, 75 - k * 20))
		_p(_cyl(0.13, 0.02, 0.9, 10), Color("e8742a"), Vector3(0, 0, 0), Vector3(180, 0, 0), Vector3.ONE, g)
		for r in 4:
			_p(_box(Vector3(0.14, 0.01, 0.02)), Color("c95f1e"), Vector3(0, 0.25 - r * 0.15, 0.0), Vector3(0, r * 50, 0), Vector3.ONE, g)
		for b in 4:
			var a := b * TAU / 4.0
			_p(_cyl(0.0, 0.05, 0.5), Color("4e8a2a"), Vector3(cos(a) * 0.04, -0.68, sin(a) * 0.04), Vector3(180 + sin(a) * 20, 0, cos(a) * 20), Vector3.ONE, g)
	return 1.7


func _cebolla() -> float:
	for p in [Vector3(-0.2, 0, 0), Vector3(0.22, -0.04, 0.1)]:
		_blob(int(p.x * 70) + 11, Color("e9dfc8"), p, Vector3(0.3, 0.28, 0.3), 0.05)
		_p(_cyl(0.02, 0.07, 0.22), Color("e9dfc8").darkened(0.1), p + Vector3(0, 0.3, 0))
		_p(_cyl(0.01, 0.02, 0.18), Color("6aa536"), p + Vector3(0, 0.48, 0))
		for k in 5:
			_p(_box(Vector3(0.012, 0.012, 0.06)), Color("b89b70"), p + Vector3(-0.08 + k * 0.04, -0.27, 0), Vector3(0, 0, 0))
	return 1.2


func _seed_bag(fruit: Color) -> float:
	_blob(21, Color("c9ad7a"), Vector3(0, -0.1, 0), Vector3(0.5, 0.48, 0.42), 0.12)
	_p(_cyl(0.18, 0.28, 0.2), Color("b8986a"), Vector3(0, 0.38, 0))
	_p(_cyl(0.19, 0.19, 0.05), Color("7a5232"), Vector3(0, 0.33, 0))
	_p(_box(Vector3(0.4, 0.32, 0.02)), Color("f1e2bc"), Vector3(0.08, -0.08, 0.41), Vector3(0, 12, 0))
	_blob(23, fruit, Vector3(0.1, -0.06, 0.44), Vector3(0.11, 0.1, 0.05), 0.05)
	for k in 7:
		_p(_box(Vector3(0.05, 0.03, 0.035)), Color("8a6a3a"), Vector3(-0.35 + k * 0.1, -0.56, 0.3 + (k % 2) * 0.08), Vector3(0, k * 40, 0))
	return 1.5


func _semilla_baya() -> float:
	return _seed_bag(Color("6b2a8a"))


func _semilla_cebolla() -> float:
	return _seed_bag(Color("e9dfc8"))


func _semilla_zanahoria() -> float:
	return _seed_bag(Color("e8742a"))


func _semilla_tomate() -> float:
	return _seed_bag(Color("d6352a"))
