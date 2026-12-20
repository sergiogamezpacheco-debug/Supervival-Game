class_name CuerpoC
extends RefCounted
## Cuerpo C (Universal Base Characters de Quaternius, CC0, adelgazado con tools/cuerpo/): una malla
## con el esqueleto de Unreal (65 huesos) para el jugador y los vecinos. Las animaciones siguen moviendo
## nuestras 15 articulaciones (CharacterModel.j); cada fotograma `apply()` copia su giro respecto al
## reposo a los huesos del cuerpo (spine_01..03 y neck_01 siguen a nuestro tronco; Head, a la cabeza).
## Al montarlo, `fit()` lleva nuestras articulaciones a las medidas del cuerpo y estira la ropa a juego,
## así la herramienta de la mano, la ropa y el apuntado caen donde está la malla.

const DIR := "res://assets/characters/cuerpo/"
## Peinados por sexo (índice = look["hair"]): piezas de assets/characters/cuerpo/pelo/.
const HAIR_M := [["rapado"], ["raya"], ["rapado", "barba"], ["melena"], ["raya", "barba"]]
const HAIR_F := [["rapado_f"], ["raya"], ["melena"], ["monos"], ["melena", "monos"]]
const HAIR_NAMES_M := ["Rapado", "Corto", "Rapado con barba", "Melena", "Corto con barba"]
const HAIR_NAMES_F := ["Rapado", "Corto", "Melena", "Moños", "Melena con moños"]

## Huesos que se mueven, de padre a hijo. Los demás (dedos, bolas del pie) siguen a su padre en reposo.
const CHAIN := ["root", "pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head",
	"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]
## hueso -> [articulación A, articulación B, mezcla de A a B, hueso cuya alineación toma]
const SRC := {
	"pelvis": ["hips", "hips", 0.0, ""],
	# el tronco y el cuello van enteros con nuestra articulación "spine": así la cabeza, los hombros y las
	# manos del cuerpo caen donde las articulaciones (gorros, mochila, herramienta y apuntado van con ellas)
	"spine_01": ["spine", "spine", 0.0, ""], "spine_02": ["spine", "spine", 0.0, ""], "spine_03": ["spine", "spine", 0.0, ""],
	"neck_01": ["spine", "spine", 0.0, ""], "Head": ["head", "head", 0.0, ""],
	"upperarm_l": ["arm_l", "arm_l", 0.0, "upperarm_l"], "lowerarm_l": ["elbow_l", "elbow_l", 0.0, "lowerarm_l"],
	"hand_l": ["hand_l", "hand_l", 0.0, "lowerarm_l"],
	"upperarm_r": ["arm_r", "arm_r", 0.0, "upperarm_r"], "lowerarm_r": ["elbow_r", "elbow_r", 0.0, "lowerarm_r"],
	"hand_r": ["hand_r", "hand_r", 0.0, "lowerarm_r"],
	"thigh_l": ["leg_l", "leg_l", 0.0, "thigh_l"], "calf_l": ["knee_l", "knee_l", 0.0, "calf_l"], "foot_l": ["foot_l", "foot_l", 0.0, ""],
	"thigh_r": ["leg_r", "leg_r", 0.0, "thigh_r"], "calf_r": ["knee_r", "knee_r", 0.0, "calf_r"], "foot_r": ["foot_r", "foot_r", 0.0, ""],
}
## Alineación del reposo (el cuerpo C está en pose A): hueso -> [articulación, articulación hija, hueso hijo]
const ALIGN := {
	"upperarm_l": ["arm_l", "elbow_l", "lowerarm_l"], "lowerarm_l": ["elbow_l", "hand_l", "hand_l"],
	"upperarm_r": ["arm_r", "elbow_r", "lowerarm_r"], "lowerarm_r": ["elbow_r", "hand_r", "hand_r"],
	"thigh_l": ["leg_l", "knee_l", "calf_l"], "calf_l": ["knee_l", "foot_l", "foot_l"],
	"thigh_r": ["leg_r", "knee_r", "calf_r"], "calf_r": ["knee_r", "foot_r", "foot_r"],
}
const JOINTS := ["hips", "spine", "head", "arm_l", "elbow_l", "hand_l", "arm_r", "elbow_r", "hand_r",
	"leg_l", "knee_l", "foot_l", "leg_r", "knee_r", "foot_r"]
const PARENT := [-1, 0, 1, 1, 3, 4, 1, 6, 7, 0, 9, 10, 0, 12, 13]   # índice en JOINTS del padre
## Dedos un poco cerrados (mano relajada) y más con algo en la mano derecha: [hueso, giro en z]
const CURL := ["index", "middle", "ring", "pinky"]

static var enabled := true
static var curl_axis := Vector3(1, 0, 0)   # eje de los nudillos en los huesos de Unreal (ambas manos)
static var _info := {}        # sexo -> medidas y reposo del cuerpo
static var _ref := {}
static var _shader: Shader
static var _mats := {}

var sex := "m"
var root: Node3D             # contenedor girado (el glTF mira a +Z; nosotros a -Z)
var skel: Skeleton3D
var hip_y := 0.95
var _info_s: Dictionary
var _nodes: Array = []        # articulaciones en el orden de JOINTS
var _rest_inv: Array = []     # giro global de reposo de cada articulación, invertido
var _hips_rest := Vector3.ZERO
var _idx := PackedInt32Array()
var _par := PackedInt32Array()     # índice en CHAIN del padre (-1 = el nodo del esqueleto)
var _src_a := PackedInt32Array()   # índice en JOINTS (-1 = hueso fijo)
var _src_b := PackedInt32Array()
var _mix := PackedFloat32Array()
var _align: Array = []        # giro de alineación * giro global de reposo del hueso
var _rest_lq: Array = []
var _skel_q := Quaternion.IDENTITY
var _root_basis_inv := Basis.IDENTITY
var _pelvis_rest := Vector3.ZERO
var _pelvis := 1
var _fingers: Array = []      # [índice de hueso, reposo, lado]
var grip := 0.0               # 0..1: cierra la mano derecha (lleva algo)


static func _scene_path(s: String) -> String:
	return DIR + ("hombre.scn" if s == "m" else "mujer.scn")


## Medidas del cuerpo en reposo, ya girado hacia -Z (una vez por sexo).
static func info(s: String) -> Dictionary:
	if _info.has(s):
		return _info[s]
	var ps: PackedScene = load(_scene_path(s))
	var sc: Node3D = ps.instantiate()
	var sk: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	var skx := Transform3D.IDENTITY
	var n: Node = sk
	while n != sc:
		skx = (n as Node3D).transform * skx
		n = n.get_parent()
	var flip := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var pel := (flip * skx * sk.get_bone_global_rest(sk.find_bone("pelvis"))).origin
	var c0 := Transform3D(flip.basis, Vector3(-pel.x, 0.0, -pel.z))
	var pm := {}
	var gq := {}
	for b in sk.get_bone_count():
		var g := c0 * skx * sk.get_bone_global_rest(b)
		pm[sk.get_bone_name(b)] = g.origin
		gq[sk.get_bone_name(b)] = g.basis.get_rotation_quaternion()
	var d := {"scene": ps, "c0": c0, "pm": pm, "gq": gq, "skel_q": (c0.basis * skx.basis).get_rotation_quaternion()}
	sc.free()
	_info[s] = d
	return d


static func ref() -> Dictionary:
	if _ref.is_empty():
		_ref = JSON.parse_string(FileAccess.get_file_as_string(DIR + "referencia.json"))
	return _ref


## Posiciones de nuestras articulaciones (en su padre, con los giros de reposo de CharacterModel).
func joint_positions() -> Dictionary:
	var pm: Dictionary = _info_s["pm"]
	var out := {}
	out["hips"] = Vector3(0.0, (pm["pelvis"] as Vector3).y, 0.0)
	out["spine"] = pm["spine_01"] - pm["pelvis"]
	out["head"] = pm["Head"] - pm["spine_01"]
	for s in ["l", "r"]:
		out["leg_" + s] = pm["thigh_" + s] - pm["pelvis"]
		out["knee_" + s] = Vector3(0.0, -(pm["calf_" + s] - pm["thigh_" + s]).length(), 0.0)
		out["foot_" + s] = Vector3(0.0, -(pm["foot_" + s] - pm["calf_" + s]).length(), 0.0)
		out["arm_" + s] = pm["upperarm_" + s] - pm["spine_01"]
		out["elbow_" + s] = Vector3(0.0, -(pm["lowerarm_" + s] - pm["upperarm_" + s]).length(), 0.0)
		out["hand_" + s] = Vector3(0.0, -(pm["hand_" + s] - pm["lowerarm_" + s]).length(), 0.0)
	return out


## Lleva las articulaciones a las medidas del cuerpo y estira la ropa a juego. `old` = posiciones
## antes del cambio (las de la ropa, hecha con las medidas de siempre).
func fit(m: Node3D, j: Dictionary, p_sex: String) -> void:
	sex = p_sex
	_info_s = info(sex)
	var pos := joint_positions()
	hip_y = (pos["hips"] as Vector3).y
	var old := {}
	for jn in j:
		old[jn] = (j[jn] as Node3D).position
	var sc := {}
	var wl := 1.0 if sex == "m" else 0.97
	for s in ["l", "r"]:
		sc["leg_" + s] = Vector3(0.95 * wl, _ratio(pos["knee_" + s], old["knee_" + s]), 0.95 * wl)
		sc["knee_" + s] = Vector3(0.93 * wl, _ratio(pos["foot_" + s], old["foot_" + s]), 0.93 * wl)
		sc["foot_" + s] = Vector3(0.96, 1.05, 1.0)
		sc["arm_" + s] = Vector3(0.92, _ratio(pos["elbow_" + s], old["elbow_" + s]), 0.92)
		sc["elbow_" + s] = Vector3(0.92, _ratio(pos["hand_" + s], old["hand_" + s]), 0.92)
		sc["hand_" + s] = Vector3.ONE
	var sh := absf((pos["arm_r"] as Vector3).x) / maxf(absf((old["arm_r"] as Vector3).x), 0.01)
	sc["spine"] = Vector3(lerpf(1.0, sh, 0.6), _ratio(pos["head"], old["head"]), 1.0)
	sc["hips"] = Vector3(absf((pos["leg_r"] as Vector3).x) / maxf(absf((old["leg_r"] as Vector3).x), 0.01) * 0.9, 1.0, 1.0)
	var hs: Vector3 = (j["head"] as Node3D).scale
	sc["head"] = hs * (1.12 if sex == "m" else 1.14)
	# la cabeza C tiene los ojos más altos respecto a su hueso que la de piezas: gorros y caretas suben
	var head_up := Vector3(0.0, 0.07 if sex == "m" else 0.066, 0.004)
	(j["head"] as Node3D).scale = Vector3.ONE
	for jn in j:
		var node: Node3D = j[jn]
		var s3: Vector3 = sc.get(jn, Vector3.ONE)
		var sb := Basis.from_scale(s3)
		for c in node.get_children():
			if c is Node3D and not (j.has(String(c.name)) and j[String(c.name)] == c) and c.name != "Hand":
				var t := (c as Node3D).transform
				(c as Node3D).transform = Transform3D(sb * t.basis, sb * t.origin + (head_up if jn == "head" else Vector3.ZERO))
		if pos.has(jn):
			node.position = pos[jn]
	# el cuerpo
	var ps: PackedScene = _info_s["scene"]
	var body: Node3D = ps.instantiate()
	root = Node3D.new()
	root.name = "CuerpoC"
	root.transform = _info_s["c0"]
	root.add_child(body)
	m.add_child(root)
	skel = body.find_children("*", "Skeleton3D", true, false)[0]


static func _ratio(a: Vector3, b: Vector3) -> float:
	return a.length() / maxf(b.length(), 0.001)


## Tras fijar el reposo de las articulaciones: tablas para copiar la pose cada fotograma.
func setup(j: Dictionary) -> void:
	var gq: Dictionary = _info_s["gq"]
	var pm: Dictionary = _info_s["pm"]
	_nodes.clear()
	_rest_inv.clear()
	var rq: Array = []
	for i in JOINTS.size():
		var n: Node3D = j[JOINTS[i]]
		_nodes.append(n)
		var q := n.quaternion
		rq.append(q if PARENT[i] < 0 else (rq[PARENT[i]] as Quaternion) * q)
		_rest_inv.append((rq[i] as Quaternion).inverse())
	_hips_rest = (j["hips"] as Node3D).position
	_skel_q = _info_s["skel_q"]
	_idx.resize(CHAIN.size())
	_par.resize(CHAIN.size())
	_src_a.resize(CHAIN.size())
	_src_b.resize(CHAIN.size())
	_mix.resize(CHAIN.size())
	_align.clear()
	_rest_lq.clear()
	for i in CHAIN.size():
		var bn: String = CHAIN[i]
		var b := skel.find_bone(bn)
		_idx[i] = b
		_par[i] = CHAIN.find(skel.get_bone_name(skel.get_bone_parent(b))) if skel.get_bone_parent(b) >= 0 else -1
		_rest_lq.append(skel.get_bone_rest(b).basis.get_rotation_quaternion())
		if SRC.has(bn):
			var sp: Array = SRC[bn]
			_src_a[i] = JOINTS.find(sp[0])
			_src_b[i] = JOINTS.find(sp[1])
			_mix[i] = sp[2]
			var al := Quaternion.IDENTITY
			var ab: String = sp[3]
			if ab != "":
				var a: Array = ALIGN[ab]
				var ji := JOINTS.find(a[0])
				var ours: Vector3 = (rq[ji] as Quaternion) * ((j[a[1]] as Node3D).position.normalized())
				var theirs: Vector3 = ((pm[a[2]] as Vector3) - (pm[ab] as Vector3)).normalized()
				al = Quaternion(theirs, ours)
			_align.append(al * (gq[bn] as Quaternion))
		else:
			_src_a[i] = -1
			_align.append(Quaternion.IDENTITY)
	_pelvis = CHAIN.find("pelvis")
	_pelvis_rest = skel.get_bone_rest(_idx[_pelvis]).origin
	_root_basis_inv = (Basis(_skel_q) * skel.get_bone_global_rest(_idx[0]).basis).inverse()
	_fingers.clear()
	for s in ["l", "r"]:
		for f in CURL:
			for k in [1, 2, 3]:
				var b := skel.find_bone("%s_0%d_%s" % [f, k, s])
				if b >= 0:
					_fingers.append([b, skel.get_bone_rest(b).basis.get_rotation_quaternion(), 1 if s == "r" else 0])
	apply()


var _t: Array = []
var _w: Array = []
var _last: Array = []          # pose copiada la última vez (si no cambia, no se toca el esqueleto)
var _last_grip := -1.0


## Copia la pose de nuestras articulaciones al esqueleto del cuerpo.
func apply() -> void:
	if skel == null or _nodes.is_empty():
		return
	var n := JOINTS.size()
	if _w.size() != n:
		_w.resize(n)
		_t.resize(CHAIN.size())
		_last.resize(n + 1)
	var same := true
	for i in n:
		var q: Quaternion = (_nodes[i] as Node3D).quaternion
		if same and _last[i] != q:
			same = false
		_last[i] = q
	var hp: Vector3 = (_nodes[0] as Node3D).position
	if _last[n] != hp:
		same = false
	_last[n] = hp
	if same and grip == _last_grip:
		return
	var g: Array = []
	g.resize(n)
	for i in n:
		var q: Quaternion = (_nodes[i] as Node3D).quaternion
		g[i] = q if PARENT[i] < 0 else (g[PARENT[i]] as Quaternion) * q
		_w[i] = (g[i] as Quaternion) * (_rest_inv[i] as Quaternion)
	for i in CHAIN.size():
		var pq: Quaternion = _skel_q if _par[i] < 0 else _t[_par[i]]
		var t: Quaternion
		if _src_a[i] < 0:
			t = pq * (_rest_lq[i] as Quaternion)
		else:
			var w: Quaternion = _w[_src_a[i]]
			if _mix[i] > 0.0:
				w = w.slerp(_w[_src_b[i]], _mix[i])
			t = w * (_align[i] as Quaternion)
		_t[i] = t
		skel.set_bone_pose_rotation(_idx[i], (pq.inverse() * t).normalized())
	var dh: Vector3 = (_nodes[0] as Node3D).position - _hips_rest
	skel.set_bone_pose_position(_idx[_pelvis], _pelvis_rest + _root_basis_inv * dh)
	if grip == _last_grip:
		return
	_last_grip = grip
	for f in _fingers:
		var c := 0.3 + grip * (0.8 if int(f[2]) == 1 else 0.45)
		skel.set_bone_pose_rotation(f[0], (f[1] as Quaternion) * Quaternion(curl_axis, c))


# ------------------------------------------------------------------ aspecto

static func _shader_c() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D nmap : hint_normal, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform float gray_mode = 0.0;
uniform float use_normal = 1.0;
uniform float normal_depth = 0.5;
uniform float rough = 0.62;
void fragment() {
	vec4 c = texture(tex, UV);
	vec3 g = vec3(dot(c.rgb, vec3(0.3, 0.59, 0.11)));
	vec3 t = mix(c.rgb, g, gray_mode) * tint;
	ALBEDO = clamp(mix(c.rgb, t, c.a), vec3(0.0), vec3(1.0));
	ROUGHNESS = rough;
	if (use_normal > 0.5) {
		NORMAL_MAP = texture(nmap, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
}
"""
	return _shader


static func skin_material(s: String, skin: Color) -> ShaderMaterial:
	var key := "piel%s%s" % [s, skin.to_html()]
	if _mats.has(key):
		return _mats[key]
	var r: Array = ref()["hombre" if s == "m" else "mujer"]
	var m := ShaderMaterial.new()
	m.shader = _shader_c()
	m.set_shader_parameter("tex", load(DIR + ("piel_hombre.png" if s == "m" else "piel_mujer.png")))
	m.set_shader_parameter("nmap", load(DIR + ("normal_hombre.png" if s == "m" else "normal_mujer.png")))
	# tinte como color (source_color): el renderer lo pasa a lineal igual que la textura
	m.set_shader_parameter("tint", Color(skin.r / float(r[0]), skin.g / float(r[1]), skin.b / float(r[2])))
	m.set_shader_parameter("normal_depth", 0.5 if s == "m" else 0.4)
	_mats[key] = m
	return m


static func eye_material(eye: Color) -> ShaderMaterial:
	var key := "ojos" + eye.to_html()
	if _mats.has(key):
		return _mats[key]
	var r: Array = ref()["ojos"]
	var g := float(r[0]) * 0.3 + float(r[1]) * 0.59 + float(r[2]) * 0.11
	var m := ShaderMaterial.new()
	m.shader = _shader_c()
	m.set_shader_parameter("tex", load(DIR + "ojos.png"))
	m.set_shader_parameter("tint", Color(eye.r / g, eye.g / g, eye.b / g) * 0.9)
	m.set_shader_parameter("gray_mode", 1.0)
	m.set_shader_parameter("use_normal", 0.0)
	m.set_shader_parameter("rough", 0.25)
	_mats[key] = m
	return m


static func hair_material(hc: Color, tex: int, shade := 1.0) -> StandardMaterial3D:
	var key := "pelo%d%s%.2f" % [tex, hc.to_html(), shade]
	if _mats.has(key):
		return _mats[key]
	var mean: float = float(ref()["pelo_%d" % tex])
	var ml := Color(mean, mean, mean).srgb_to_linear().r
	var hl := hc.srgb_to_linear()
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(DIR + "pelo_%d.png" % tex)
	m.albedo_color = Color(hl.r / ml * shade, hl.g / ml * shade, hl.b / ml * shade).linear_to_srgb()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.72
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mats[key] = m
	return m


## Gorros que tapan la coronilla: debajo el pelo queda rapado (si no, asoma por encima).
const COVER := ["gorra", "casco_obra", "gorro_lana"]


## Piel, ojos, cejas y peinado según el aspecto (look de CharacterModel). `hat` = prenda de la cabeza.
func dress(look: Dictionary, skin: Color, hair_c: Color, eye_c: Color, hat := "") -> void:
	for mi in skel.find_children("*", "MeshInstance3D", false, false):
		match String(mi.name):
			"Piel":
				(mi as MeshInstance3D).material_override = skin_material(sex, skin)
			"Ojos":
				(mi as MeshInstance3D).material_override = eye_material(eye_c)
			"Cejas":
				(mi as MeshInstance3D).material_override = hair_material(hair_c, 1 if sex == "m" else 2, 0.85)
	var styles: Array = HAIR_M if sex == "m" else HAIR_F
	var pieces: Array = styles[clampi(int(look.get("hair", 1)), 0, styles.size() - 1)].duplicate()
	if hat in COVER:
		pieces = ["rapado" if sex == "m" else "rapado_f"] + (["barba"] if "barba" in pieces else [])
	for id in pieces:
		var mi := MeshInstance3D.new()
		mi.name = "Pelo_" + String(id)
		mi.mesh = load(DIR + "pelo/%s.res" % id)
		mi.skin = load(DIR + "pelo/%s_skin.res" % id)
		var female_tex: bool = id in ["melena", "monos", "rapado_f"]
		mi.material_override = hair_material(hair_c, 2 if female_tex else 1)
		skel.add_child(mi)
		mi.skeleton = NodePath("..")


# ------------------------------------------------------------------ ropa
# Cada prenda es una copia de la piel del cuerpo (los triángulos de su zona) separada unos milímetros
# por la normal: lleva los mismos huesos y pesos, así que se dobla igual que el cuerpo y no se cruza.
# Zonas por hueso: brazo 0..1 brazo, 1..2 antebrazo, 2..3 mano; pierna 0..1 muslo, 1..2 gemelo, 2..3 pie, 3 dedos.
## id -> [grosor (m), tronco (0 no, 1 sí), bajo del tronco respecto a la cintura (m, -1 = hasta la ingle),
##        hasta dónde baja la manga, desde dónde (pierna) y hasta dónde (pierna), cuello (0..1), tono de los bordes]
const GARMENTS := {
	"camiseta": [0.011, 1, -0.05, 0.42, -1.0, -1.0, 0.0],
	"chaqueta_piel": [0.02, 1, -0.1, 1.86, -1.0, -1.0, 0.3],
	"abrigo_invierno": [0.028, 1, -1.0, 1.9, 0.0, 0.5, 0.45],
	"chaleco": [0.018, 1, -0.08, 0.0, -1.0, -1.0, 0.0],
	"traje_buzo": [0.006, 1, -1.0, 1.95, 0.0, 2.05, 0.75],
	"traje_nbq": [0.02, 1, -1.0, 1.98, 0.0, 1.98, 1.0],
	"pantalon_tela": [0.01, 0, 0.03, -1.0, 0.0, 1.92, 0.0],
	"pantalon_cargo": [0.015, 0, 0.03, -1.0, 0.0, 1.94, 0.0],
	"botas": [0.011, 0, -1.0, -1.0, 1.6, 9.0, 0.0],
	"zapatillas": [0.008, 0, -1.0, -1.0, 1.9, 9.0, 0.0],
	"guantes": [0.004, 0, -1.0, -1.0, -1.0, -1.0, 0.0],
}
const TORSO := ["spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r"]
const ARM := {"upperarm": 0.0, "lowerarm": 1.0, "hand": 2.0}
const LEG := {"thigh": 0.0, "calf": 1.0, "foot": 2.0, "ball": 3.0}
static var _shells := {}
static var _vinfo := {}


## Datos de cada vértice de la piel en reposo: hueso dominante, coordenada de brazo/pierna y altura.
static func _vertex_info(s: String, mi: MeshInstance3D, sk: Skeleton3D) -> Dictionary:
	if _vinfo.has(s):
		return _vinfo[s]
	var a := (mi.mesh as ArrayMesh).surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bo.size() / vs.size()
	var sknames: Array = []
	for i in mi.skin.get_bind_count():
		sknames.append(String(mi.skin.get_bind_name(i)))
	var heads := {}
	for b in sk.get_bone_count():
		heads[sk.get_bone_name(b)] = sk.get_bone_global_rest(b).origin
	var nxt := {"upperarm": "lowerarm", "lowerarm": "hand", "hand": "middle_01", "thigh": "calf", "calf": "foot", "foot": "ball", "neck_01": "Head"}
	var kind := PackedInt32Array()   # 0 otro, 1 tronco, 2 pelvis, 3 brazo, 4 pierna, 5 cuello, 6 cabeza
	var coord := PackedFloat32Array()
	kind.resize(vs.size())
	coord.resize(vs.size())
	for v in vs.size():
		var bw := -1.0
		var bn := ""
		for k in per:
			if we[v * per + k] > bw:
				bw = we[v * per + k]
				bn = sknames[bo[v * per + k]]
		var base := bn.trim_suffix("_l").trim_suffix("_r")
		var side := bn.substr(bn.length() - 2) if bn.ends_with("_l") or bn.ends_with("_r") else ""
		var k2 := 0
		var c := 0.0
		if bn in TORSO:
			k2 = 1
		elif bn == "pelvis":
			k2 = 2
		elif bn == "neck_01":
			k2 = 5
			c = _seg_t(vs[v], heads["neck_01"], heads["Head"])
		elif bn == "Head":
			k2 = 6
		elif ARM.has(base):
			k2 = 3
			c = float(ARM[base]) + (_seg_t(vs[v], heads[bn], heads[nxt[base] + side]) if base != "hand" else 0.5)
		elif LEG.has(base):
			k2 = 4
			c = float(LEG[base]) + (_seg_t(vs[v], heads[bn], heads[nxt[base] + side]) if base != "ball" else 0.5)
		elif side != "":   # dedos
			k2 = 3
			c = 2.9
		kind[v] = k2
		coord[v] = c
	var d := {"kind": kind, "coord": coord, "arrays": a, "per": per, "waist": float((heads["spine_01"] as Vector3).y)}
	_vinfo[s] = d
	return d


static func _seg_t(p: Vector3, h: Vector3, t: Vector3) -> float:
	var sg := t - h
	return clampf((p - h).dot(sg) / maxf(sg.length_squared(), 1e-6), 0.0, 1.0)


static func _inside(g: Array, k: int, c: float, y: float, waist: float) -> bool:
	var low: float = g[2]
	match k:
		1:
			return int(g[1]) == 1
		2:
			if int(g[1]) == 1 and (low < -0.5 or y > waist + low):
				return true
			return float(g[4]) >= 0.0 and float(g[4]) < 0.01 and y < waist + maxf(low, 0.0)
		3:
			if float(g[3]) >= 0.0:
				return c < float(g[3])
			return float(g[3]) < 0.0 and float(g[4]) < 0.0 and float(g[0]) < 0.005 and c >= 1.9   # guantes
		4:
			return float(g[4]) >= 0.0 and c >= float(g[4]) and c < float(g[5])
		5:
			return c < float(g[6])
	return false


## Malla de una prenda para este cuerpo (se monta una vez por sexo y prenda).
func shell(id: String) -> ArrayMesh:
	var key := sex + id
	if _shells.has(key):
		return _shells[key]
	var piel: MeshInstance3D = skel.get_node("Piel")
	var vi := _vertex_info(sex, piel, skel)
	var g: Array = GARMENTS[id]
	var a: Array = vi["arrays"]
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var kind: PackedInt32Array = vi["kind"]
	var coord: PackedFloat32Array = vi["coord"]
	var waist: float = vi["waist"]
	var inside := PackedByteArray()
	inside.resize(vs.size())
	for v in vs.size():
		inside[v] = 1 if _inside(g, kind[v], coord[v], vs[v].y, waist) else 0
	var remap := PackedInt32Array()
	remap.resize(vs.size())
	remap.fill(-1)
	var out_i := PackedInt32Array()
	var used: Array = []
	# bordes (vértices con algún triángulo fuera de la prenda): costura más oscura
	var pos_edge := {}
	for t in range(0, ids.size(), 3):
		var n_in := inside[ids[t]] + inside[ids[t + 1]] + inside[ids[t + 2]]
		if n_in < 2:
			for q in 3:
				pos_edge[vs[ids[t + q]].snapped(Vector3.ONE * 0.0001)] = true
	for t in range(0, ids.size(), 3):
		if inside[ids[t]] + inside[ids[t + 1]] + inside[ids[t + 2]] < 2:
			continue
		for q in 3:
			var v := ids[t + q]
			if remap[v] < 0:
				remap[v] = used.size()
				used.append(v)
			out_i.append(remap[v])
	var per: int = vi["per"]
	var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var nv := PackedVector3Array()
	var nn := PackedVector3Array()
	var nb := PackedInt32Array()
	var nw := PackedFloat32Array()
	var nc := PackedColorArray()
	var off: float = g[0]
	var shoe: bool = float(g[4]) >= 1.5
	for v in used:
		nv.append(vs[v] + ns[v] * off)
		nn.append(ns[v])
		var tone := 1.0
		if pos_edge.has(vs[v].snapped(Vector3.ONE * 0.0001)):
			tone = 0.72
		if shoe and vs[v].y < 0.028:
			tone = 0.42   # suela
		nc.append(Color(tone, tone, tone))
		for k in per:
			nb.append(bo[v * per + k])
			nw.append(we[v * per + k])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = nv
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = nc
	arr[Mesh.ARRAY_BONES] = nb
	arr[Mesh.ARRAY_WEIGHTS] = nw
	arr[Mesh.ARRAY_INDEX] = out_i
	var m := ArrayMesh.new()
	if out_i.size() > 0:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_shells[key] = m
	return m


static func cloth_material(c: Color) -> StandardMaterial3D:
	var key := "ropa" + c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.92
	_mats[key] = m
	return m


## Pone una prenda (camiseta, pantalón, botas…) hecha a la medida del cuerpo.
func wear(id: String, c: Color) -> void:
	if not GARMENTS.has(id) or skel == null:
		return
	var m := shell(id)
	if m.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Ropa_" + id
	mi.mesh = m
	mi.skin = (skel.get_node("Piel") as MeshInstance3D).skin
	mi.material_override = cloth_material(c)
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
