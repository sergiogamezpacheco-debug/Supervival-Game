class_name Npc
extends Node3D
## Supervivientes de los poblados (La Atalaya): comerciantes detrás de su puesto y arqueros en las
## torres. Los arqueros disparan a los infectados que se acercan a la empalizada. En La Atalaya no hay
## armas de fuego: los de las torres llevan arco o ballesta (`weapon`).

const LOOKS := {
	"mercader": {"look": {"sex": "m", "skin": 2, "hair": 3, "hair_color": 4, "mouth": 1},
		"outfit": {"torso": "chaqueta_piel", "piernas": "pantalon_tela", "pies": "botas", "cabeza": "gorra"}},
	"armero": {"look": {"sex": "m", "skin": 1, "hair": 0, "hair_color": 0, "mouth": 4},
		"outfit": {"torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"}},
	"arquero": {"look": {"sex": "f", "skin": 1, "hair": 2, "hair_color": 1, "mouth": 0},
		"outfit": {"torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas"}},
	"doctora": {"look": {"sex": "f", "skin": 0, "hair": 1, "hair_color": 0, "mouth": 2},
		"outfit": {"torso": "chaqueta_piel", "piernas": "pantalon_tela", "pies": "zapatillas"}},
	"vecina": {"look": {"sex": "f", "skin": 1, "hair": 3, "hair_color": 3, "mouth": 1},
		"outfit": {"torso": "camiseta", "piernas": "pantalon_tela", "pies": "zapatillas"}},
	"abuela": {"look": {"sex": "f", "skin": 0, "hair": 3, "hair_color": 4, "mouth": 4, "eyes": 4},
		"outfit": {"torso": "chaqueta_piel", "piernas": "pantalon_tela", "pies": "zapatillas"}},
	"lenador": {"look": {"sex": "m", "skin": 2, "hair": 1, "hair_color": 2, "mouth": 3},
		"outfit": {"torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"}},
	"cocinera": {"look": {"sex": "f", "skin": 2, "hair": 0, "hair_color": 2, "mouth": 1},
		"outfit": {"torso": "camiseta", "piernas": "pantalon_tela", "pies": "botas"}},
	"herrero": {"look": {"sex": "m", "skin": 0, "hair": 0, "hair_color": 1, "mouth": 4},
		"outfit": {"torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"}},
	"guardia": {"look": {"sex": "m", "skin": 1, "hair": 2, "hair_color": 0, "mouth": 0},
		"outfit": {"torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas", "cabeza": "casco_obra"}},
	"granjero": {"look": {"sex": "m", "skin": 1, "hair": 3, "hair_color": 2, "mouth": 2},
		"outfit": {"torso": "camiseta", "piernas": "pantalon_tela", "pies": "botas", "cabeza": "gorra"}},
	"granjera": {"look": {"sex": "f", "skin": 0, "hair": 2, "hair_color": 3, "mouth": 1},
		"outfit": {"torso": "camiseta", "piernas": "pantalon_cargo", "pies": "botas"}},
	"militar": {"look": {"sex": "m", "skin": 1, "hair": 0, "hair_color": 0, "mouth": 4},
		"outfit": {"cabeza": "casco_obra", "torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"}},
	"militar_f": {"look": {"sex": "f", "skin": 2, "hair": 1, "hair_color": 0, "mouth": 4},
		"outfit": {"torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"}},
	"lider": {"look": {"sex": "f", "skin": 2, "hair": 1, "hair_color": 2, "mouth": 4},
		"outfit": {"torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"}},
	"defensora": {"look": {"sex": "f", "skin": 0, "hair": 0, "hair_color": 1, "mouth": 0},
		"outfit": {"torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "cabeza": "casco_obra"}},
	"aguador": {"look": {"sex": "m", "skin": 2, "hair": 2, "hair_color": 1, "mouth": 3},
		"outfit": {"torso": "camiseta", "piernas": "pantalon_tela", "pies": "zapatillas"}},
	# explorador de La Atalaya (el del rescate en el bosque)
	"explorador": {"look": {"sex": "m", "skin": 0, "hair": 1, "hair_color": 3, "mouth": 2},
		"outfit": {"torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas", "espalda": "mochila_excursion"},
		"tint": {"chaqueta_piel": "4f5a3a"}},
	# Villamuralla: uniforme azul pizarra de su patrulla
	"patrulla": {"look": {"sex": "m", "skin": 2, "hair": 0, "hair_color": 1, "mouth": 4},
		"outfit": {"cabeza": "gorra", "torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
		"tint": {"chaleco": "3e4a5c", "pantalon_cargo": "2f3640", "gorra": "2f3640"}},
	"patrulla_f": {"look": {"sex": "f", "skin": 1, "hair": 2, "hair_color": 0, "mouth": 0},
		"outfit": {"torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
		"tint": {"chaleco": "3e4a5c", "pantalon_cargo": "2f3640"}},
	"alcaldesa": {"look": {"sex": "f", "skin": 0, "hair": 3, "hair_color": 4, "mouth": 2},
		"outfit": {"torso": "chaqueta_piel", "piernas": "pantalon_tela", "pies": "botas"},
		"tint": {"chaqueta_piel": "5a2f3a", "pantalon_tela": "3a3a44"}},
	"boticaria": {"look": {"sex": "f", "skin": 2, "hair": 1, "hair_color": 1, "mouth": 1},
		"outfit": {"torso": "camiseta", "piernas": "pantalon_tela", "pies": "zapatillas"},
		"tint": {"camiseta": "e6e4dc", "pantalon_tela": "5a7a8a"}},
	"carcelero": {"look": {"sex": "m", "skin": 1, "hair": 0, "hair_color": 2, "mouth": 3},
		"outfit": {"cabeza": "gorra", "torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas"},
		"tint": {"chaleco": "2f3640", "gorra": "2f3640"}},
	"preso": {"look": {"sex": "m", "skin": 2, "hair": 2, "hair_color": 2, "mouth": 3},
		"outfit": {"torso": "camiseta", "piernas": "pantalon_tela", "pies": "zapatillas"},
		"tint": {"camiseta": "c8762e", "pantalon_tela": "c8762e"}},
	"obrero": {"look": {"sex": "m", "skin": 1, "hair": 3, "hair_color": 0, "mouth": 1},
		"outfit": {"cabeza": "casco_obra", "torso": "camiseta", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
		"tint": {"camiseta": "6a7a8a"}},
	# los Chatarreros: cuero negro, gorra o pañuelo rojo y chapas
	"chatarrero": {"look": {"sex": "m", "skin": 1, "hair": 0, "hair_color": 0, "mouth": 4},
		"outfit": {"cabeza": "gorra", "torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
		"tint": {"gorra": "a32a1e", "chaqueta_piel": "2a2624", "pantalon_cargo": "4a3f35"}},
	"chatarrera": {"look": {"sex": "f", "skin": 2, "hair": 2, "hair_color": 0, "mouth": 4},
		"outfit": {"torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
		"tint": {"chaleco": "5a3a2a", "pantalon_cargo": "2f2a26"}},
	"jefe_chatarrero": {"look": {"sex": "m", "skin": 0, "hair": 0, "hair_color": 0, "mouth": 4, "eyes": 2},
		"outfit": {"cabeza": "casco_obra", "torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
		"tint": {"casco_obra": "8c1c12", "chaleco": "4a4f54", "pantalon_cargo": "2a2624"}},
	"nieto": {"look": {"sex": "m", "skin": 1, "hair": 2, "hair_color": 2, "mouth": 1},
		"outfit": {"torso": "camiseta", "piernas": "pantalon_tela", "pies": "zapatillas"},
		"tint": {"camiseta": "7a3a2a"}},
	# Ruperto, el buhonero de la caravana
	"buhonero": {"look": {"sex": "m", "skin": 2, "hair": 2, "hair_color": 3, "mouth": 1},
		"outfit": {"cabeza": "gorra", "torso": "chaqueta_piel", "piernas": "pantalon_tela", "pies": "botas"},
		"tint": {"chaqueta_piel": "8a4a2a", "gorra": "3d5a6a", "pantalon_tela": "4a4038"}},
	# Teodoro, el maquinista de la Estación: mono azul de faena, gorra de ferroviario y pelo canoso
	# Puerto de la Caleta: la farera, el patrón del barco y un minero (rescate de la mina)
	"farera": {"look": {"sex": "f", "skin": 1, "hair": 2, "hair_color": 4, "mouth": 1},
		"outfit": {"torso": "abrigo_invierno", "piernas": "pantalon_tela", "pies": "botas", "cabeza": "gorro_lana"},
		"tint": {"abrigo_invierno": "2f4a6a", "gorro_lana": "b8322a"}},
	"patron": {"look": {"sex": "m", "skin": 2, "hair": 1, "hair_color": 1, "mouth": 2},
		"outfit": {"torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas", "cabeza": "gorra"},
		"tint": {"chaqueta_piel": "24384f", "gorra": "e8e2d0", "pantalon_cargo": "3a3a3a"}},
	"minero": {"look": {"sex": "m", "skin": 1, "hair": 0, "hair_color": 0, "mouth": 3},
		"outfit": {"torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas", "cabeza": "casco_obra"},
		"tint": {"chaqueta_piel": "4a3a2a", "casco_obra": "e0b030"}},
	"maquinista": {"look": {"sex": "m", "skin": 1, "hair": 1, "hair_color": 4, "mouth": 1},
		"outfit": {"cabeza": "gorra", "torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
		"tint": {"chaqueta_piel": "2f4a6a", "gorra": "1f2f45", "pantalon_cargo": "2f4a6a", "guantes": "6a5a3a"}},
	# vigía del puesto de tu refugio
	"vigia": {"look": {"sex": "m", "skin": 1, "hair": 1, "hair_color": 1, "mouth": 2},
		"outfit": {"cabeza": "gorra", "torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
		"tint": {"chaqueta_piel": "54613f", "gorra": "54613f"}},
	"cocinera_m": {"look": {"sex": "m", "skin": 0, "hair": 0, "hair_color": 4, "mouth": 1},
		"outfit": {"torso": "camiseta", "piernas": "pantalon_tela", "pies": "botas"},
		"tint": {"camiseta": "e2dccb"}},
}
## Lo que tiene delante según el trabajo: [mueble, distancia delante, a un lado].
const WORK_PROPS := {"chop": [["tocon", 0.8, 0.0], ["lena", 0.5, 1.3]], "smith": [["yunque", 0.75, 0.0]],
	"cook": [["caldero", 0.85, 0.0]], "farm": [["surcos", 1.15, 0.0]]}
## Qué lleva en la mano según el trabajo.
const WORK_TOOL := {"chop": "hacha_piedra", "smith": "pico_piedra", "farm": "", "carry": "", "patrol": "lanza"}

var role := "mercader"
var cine_clip := ""            # escenas (Cutscene): animación que hace un momento…
var cine_t := 0.0
var cine_to: Variant = null    # …o sitio al que anda
var info: Dictionary = {}      # vecino del poblado: {"id", "name", "work", "path", "missions"} (maps.json)
var model: CharacterModel
var _path_i := 0
var _walk_ph := 0.0
var _mark: Label3D            # "!" misión que dar, "?" misión que entregar
var _t := 0.0
var _shot_cd := 0.0
var _arrow: Node3D = null
var _arrow_from := Vector3.ZERO
var _arrow_to: Node3D = null
var _arrow_t := 0.0
var weapon := ""            # arquero: "arco_recurvo" o "ballesta" (en la mano, con el gesto de apuntar)
var _aim := 0.0
var _aim_shot := -1.0
var kills := 0               # infectados abatidos (informe de la mega horda)
var hp := 100.0              # los vigías de las torres pueden caer (asedio de los Chatarreros)
var ammo_src: Node3D = null  # puesto de vigía del refugio: cada disparo gasta un virote de la torre (`fuel`)
var reach := 0.0             # alcance propio (0 = el de los arqueros de los poblados)
var _dead_t := -1.0

signal died(npc: Node3D)


## Modelo con el aspecto de `role` (LOOKS): ropa con su color propio si lleva "tint" (uniformes de Villamuralla…).
static func make_model(p_role: String) -> CharacterModel:
	var d: Dictionary = LOOKS.get(p_role, LOOKS["vecina"])
	var m := CharacterModel.new(d["look"], {}, d["outfit"])
	var tn: Dictionary = d.get("tint", {})
	for k in tn:
		m.tint[k] = Color(str(tn[k]))
	return m


func _init(p_role := "mercader", p_info := {}) -> void:
	role = p_role
	info = p_info


func _ready() -> void:
	model = make_model(role)
	add_child(model)
	_t = randf() * 10.0
	if role == "arquero" or role == "vigia":
		add_to_group("archer")
	if weapon == "" and (role == "arquero" or str(info.get("weapon", "")) != ""):
		weapon = str(info.get("weapon", "arco_recurvo"))
	if weapon != "":
		model.hand.add_child(Builder.tool_mesh(weapon))
	# los que están quietos no se atraviesan
	var work := str(info.get("work", ""))
	if work != "patrol" and work != "carry" and role != "arquero" and role != "vigia":
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.32
		cap.height = 1.7
		cs.shape = cap
		cs.position.y = 0.85
		body.add_child(cs)
		add_child(body)
	var tool_id: String = WORK_TOOL.get(str(info.get("work", "")), "")
	if tool_id != "":
		var t := Builder.tool_mesh(tool_id)
		t.rotation_degrees.x = -80.0
		model.hand.add_child(t)
	if not info.is_empty():
		add_to_group("npc")   # vecino del poblado
	if not (info.get("missions", []) as Array).is_empty():
		add_to_group("interactable")
		_mark = Label3D.new()
		_mark.font_size = 120
		_mark.pixel_size = 0.006
		_mark.outline_size = 16
		_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_mark.no_depth_test = true
		_mark.position = Vector3(0, 2.35, 0)
		add_child(_mark)
		refresh_mark()


# ----------------------------------------------------------- misiones (hablar)

func can_interact() -> bool:
	return not (info.get("missions", []) as Array).is_empty()


func action_label() -> String:
	return "Hablar"


func display_name() -> String:
	return str(info.get("name", role))


func interact(_by: Node3D) -> void:
	get_tree().call_group("hud", "open_dialog", self)


func missions() -> Array:
	return info.get("missions", [])


## "!" si tiene una misión que ofrecer, "?" si le puedes entregar algo; nada si no.
func refresh_mark() -> void:
	if _mark == null:
		return
	var txt := ""
	for id in missions():
		var st := GS.mission_state(str(id))
		if st == "ready":
			txt = "?"
			break
		if st == "available":
			txt = "!"
	_mark.text = txt
	_mark.modulate = Color("8fe36a") if txt == "?" else Color("f3c33a")


func alive() -> bool:
	return hp > 0.0


## Le dan (los Chatarreros disparan a los vigías de las torres): a 0 cae y deja de disparar.
func take_hit(dmg: float, _from: Node3D = null) -> void:
	if hp <= 0.0:
		return
	hp -= dmg
	if hp <= 0.0:
		_dead_t = 0.0
		remove_from_group("archer")
		remove_from_group("interactable")
		if _arrow:
			_arrow.queue_free()
			_arrow = null
		died.emit(self)


func _process(delta: float) -> void:
	_t += delta
	if model == null or model.j.is_empty():
		return
	if _dead_t >= 0.0:   # caído: se tumba
		_dead_t += delta
		model.rotation.x = -minf(_dead_t * 3.0, PI / 2.0)
		model.position.y = 0.25 * minf(_dead_t * 3.0, 1.0)
		return
	if cine_t > 0.0:   # escena: hace lo que le manda la escena (andar a un sitio o una animación)
		cine_t -= delta
		if cine_to is Vector3:
			var d: Vector3 = (cine_to as Vector3) - global_position
			d.y = 0.0
			if d.length() > 0.2:
				global_position += d.normalized() * minf(1.6 * delta, d.length())
				model.rotation.y = atan2(-d.x, -d.z)
				_t += delta * 2.0
				model.animate_walk(_t * 3.0, 1.0)
				return
		if cine_clip != "":
			model.pose(cine_clip, _t, 1.0)
		else:
			model.animate_idle(_t, 1.0)
		return
	var work := str(info.get("work", ""))
	if work == "patrol" or work == "carry":
		_walk_path(delta)
	else:
		model.animate_walk(0.0, 0.0)
		model.animate_idle(_t, 1.0)
	match work:
		"chop":
			model.animate_chop(fmod(_t, 1.3) / 1.3, "axe")
		"smith":
			model.animate_chop(fmod(_t, 0.9) / 0.9, "pickaxe")
		"farm":
			model.pose("Fixing_Kneeling", _t, 1.0)
		"cook":
			model.pose("Interact", fmod(_t, 2.4), 0.8, CharacterModel.UPPER)
		"sit":
			model.pose("Sitting_Idle_Loop", _t, 1.0)
		"talk":
			model.pose("Idle_Talking_Loop", _t, 1.0, CharacterModel.UPPER)
	if role == "arquero" or role == "vigia":
		_archer(delta)
	if weapon != "":
		model.animate_aim(_aim, _aim_shot, -1.0)
	if _mark and Engine.get_process_frames() % 30 == 0:
		refresh_mark()


## Guardia que hace la ronda o aguador que va y viene entre los puntos de su camino.
func _walk_path(delta: float) -> void:
	var path: Array = info.get("path", [])
	if path.size() < 2:
		model.animate_walk(0.0, 0.0)
		model.animate_idle(_t, 1.0)
		return
	var p: Array = path[_path_i % path.size()]
	var goal := Vector3(float(p[0]), position.y, float(p[1]))
	var to := goal - position
	to.y = 0.0
	if to.length() < 0.3:
		_path_i += 1
	else:
		var speed := 1.3
		position += to.normalized() * minf(speed * delta, to.length())
		# el modelo gira respecto al vecino, que ya puede venir girado de maps.json ("rot")
		model.rotation.y = atan2(-to.x, -to.z) - rotation.y
		_walk_ph += delta * speed / 1.3 * PI
	model.animate_walk(_walk_ph, 0.7)
	model.animate_idle(_t, 0.3)


## Arquero: mira al infectado más cercano dentro del alcance y le dispara cada poco.
func _archer(delta: float) -> void:
	_shot_cd -= delta
	var rng_m := reach if reach > 0.0 else float(DB.bal("archer_range", 20.0))
	var best: Node3D = null
	var bd := rng_m
	for e in get_tree().get_nodes_in_group("enemy"):
		if not _archer_target_ok(e):
			continue
		var d: float = (e as Node3D).global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = e
	_aim = move_toward(_aim, 1.0 if best else 0.0, delta * 4.0)
	if _aim_shot >= 0.0:
		_aim_shot += delta / 0.3
		if _aim_shot >= 1.0:
			_aim_shot = -1.0
	if best:
		var to := best.global_position - global_position
		model.rotation.y = atan2(-to.x, -to.z) - global_rotation.y
		if _shot_cd <= 0.0 and ammo_src and float(ammo_src.fuel) < 1.0:
			_shot_cd = 1.0   # sin virotes: apunta pero no dispara
		elif _shot_cd <= 0.0:
			if ammo_src:
				ammo_src.fuel = float(ammo_src.fuel) - 1.0
			# la ballesta pega más fuerte pero tarda más en cargar
			_shot_cd = float(DB.bal("archer_cooldown", 1.8)) * (1.6 if weapon == "ballesta" else 1.0)
			_aim_shot = 0.0
			_shoot(best)
	if _arrow:
		_arrow_t += delta / 0.35
		if _arrow_to == null or not is_instance_valid(_arrow_to) or _arrow_t >= 1.0:
			_arrow.queue_free()
			_arrow = null
		else:
			var p := _arrow_from.lerp(_arrow_to.global_position + Vector3(0, 1.2, 0), _arrow_t)
			_arrow.global_position = p
			_arrow.look_at(_arrow_to.global_position + Vector3(0, 1.2, 0), Vector3.UP)


## Las flechas no atraviesan las chapas de los coches blindados: no les apuntan.
func _archer_target_ok(e: Node) -> bool:
	return e.visible and e.get("hp") != null and float(e.hp) > 0.0 and not e.is_in_group("vehicle")


func _shoot(target: Node3D) -> void:
	if _arrow:
		_arrow.queue_free()
	_arrow = Node3D.new()
	var shaft := Builder.part(Builder.cyl(0.02, 0.02, 0.8), Color("6b4a2c"), Vector3.ZERO)
	shaft.rotation_degrees.x = 90   # la flecha va a lo largo de -Z (look_at)
	_arrow.add_child(shaft)
	var tip := Builder.part(Builder.cyl(0.0, 0.04, 0.12), Color("9aa0a4"), Vector3(0, 0, -0.45))
	tip.rotation_degrees.x = -90
	_arrow.add_child(tip)
	get_parent().add_child(_arrow)
	_arrow_from = global_position + Vector3(0, 1.4, 0)
	_arrow.global_position = _arrow_from
	_arrow_to = target
	_arrow_t = 0.0
	if target.has_method("take_damage"):
		target.take_damage(float(DB.bal("archer_damage", 40.0)) * (1.5 if weapon == "ballesta" or is_firearm() else 1.0), false, false, "golpe")
		if target.get("hp") != null and float(target.hp) <= 0.0 and not target.has_meta("abatido"):
			target.set_meta("abatido", true)
			kills += 1
	SFX.play_at("disparo_fusil" if is_firearm() else "arco", global_position, -6.0 if is_firearm() else -4.0)


## Villamuralla: sus vigías llevan fusiles (el «flechazo» es el tiro).
func is_firearm() -> bool:
	return weapon != "" and DB.item(weapon).has("ammo") and not str(DB.item(weapon).get("ammo", "")) in ["flecha", "virote"]


## Desde la torre, a ti (si no se fían de ti y no les haces caso): el daño lo pone world._town_guard.
func shoot_player(p: Node3D) -> void:
	var to := p.global_position - global_position
	model.rotation.y = atan2(-to.x, -to.z) - global_rotation.y
	_aim_shot = 0.0
	_aim = 1.0
	_shoot(p)
