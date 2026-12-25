class_name Companion
extends Node3D
## El amigo de la sala de juego en línea (Coop) cuando está en tu misma zona: su personaje con su aspecto, su ropa y
## el arma en la mano, con su nombre encima. Se mueve hacia la última posición recibida (suavizado) y anda, corre o
## golpea según lo que manda. No choca ni lo atacan las criaturas (es solo lo que ve cada uno).

var uid := ""
var model: CharacterModel
var target := Vector3.ZERO
var target_ry := 0.0
var _speed := 0.0
var _walk := 0.0
var _walk_ph := 0.0
var _t := 0.0
var _swing := -1.0
var _hand := ""
var _look_key := ""
var _name: Label3D
var _bubble: Label3D
var _bubble_t := 0.0
var hp := 100.0
var downed := false         # motín del penal: está en el suelo (se le levanta tocándolo)
var _vel := Vector3.ZERO    # velocidad que manda: se adelanta un poco entre mensajes (menos retraso)
var _since := 0.0


func setup(p_uid: String, st: Dictionary) -> void:
	uid = p_uid
	name = "Amigo_" + p_uid
	add_to_group("companion")
	add_to_group("interactable")   # fuego amigo: solo se puede golpear si el anfitrión lo ha activado
	if Coop.is_host:
		add_to_group("coop_target")   # en la partida del anfitrión las criaturas también van a por él
	_build(st)
	var p: Array = st.get("p", [0, 0, 0])
	position = Vector3(float(p[0]), 0, float(p[1]))
	target = position
	target_ry = float(p[2]) if p.size() > 2 else 0.0


func _build(st: Dictionary) -> void:
	if model:
		model.queue_free()
	var look: Dictionary = st.get("lk", {}) if st.get("lk") is Dictionary else {}
	var outfit: Dictionary = st.get("of", {}) if st.get("of") is Dictionary else {}
	model = CharacterModel.new(look, {}, outfit)
	add_child(model)
	_look_key = JSON.stringify([look, outfit])
	_hand = ""
	if _name == null:
		_name = Label3D.new()
		_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name.no_depth_test = true
		_name.font_size = 44
		_name.outline_size = 10
		_name.modulate = Color("8fd4ff")
		_name.position = Vector3(0, 2.25, 0)
		add_child(_name)
		_bubble = Label3D.new()
		_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bubble.no_depth_test = true
		_bubble.font_size = 40
		_bubble.outline_size = 10
		_bubble.modulate = Color("fff2c8")
		_bubble.position = Vector3(0, 2.7, 0)
		_bubble.visible = false
		add_child(_bubble)


func alive() -> bool:
	return hp > 0.0 and not downed and is_inside_tree()


## Una criatura del anfitrión le golpea: se le manda (cada uno lleva su vida).
func take_hit(dmg: float, from: Node3D = null) -> void:
	var q := {"t": "mob", "dmg": snappedf(dmg, 0.1)}
	if from and from.get("data") is Dictionary:
		var d: Dictionary = from.data
		if d.has("poison"):
			q["poison"] = float(d["poison"])
		if d.has("rad_hit"):
			q["rad"] = float(d["rad_hit"])
	Coop.send_req(uid, q)


func can_interact() -> bool:
	return (downed or bool(Coop.cfg.get("ff", false))) and not GS.dead and not GS.downed


func action_label() -> String:
	return "Levantar" if downed else "Golpear"


## Fuego amigo: el golpe se le manda y se lo resta él (cada uno lleva su vida). Caído: se le levanta.
func interact(_by: Node3D) -> void:
	if downed:
		var w := get_tree().get_first_node_in_group("world")
		if w and w.get("prison") != null and w.prison != null:
			w.prison.start_revive(self)
		return
	var dmg := GS.hand_damage()
	GS.wear_hand()
	Coop.hit(uid, dmg)
	SFX.play("golpe")


## Nuevo estado recibido de la sala.
func apply(st: Dictionary) -> void:
	var key := JSON.stringify([st.get("lk", {}), st.get("of", {})])
	if key != _look_key:
		_build(st)
	var p: Array = st.get("p", [0, 0, 0])
	target = Vector3(float(p[0]), float(p[3]) if p.size() > 3 else 0.0, float(p[1]))   # (y: piso de arriba)
	if p.size() > 2:
		target_ry = float(p[2])
	_speed = float(st.get("m", 0.0))
	var v: Array = st.get("v", [0, 0])
	_vel = Vector3(float(v[0]), 0, float(v[1])) if v.size() > 1 else Vector3.ZERO
	_since = 0.0
	hp = float(st.get("hp", 100))
	downed = int(st.get("dn", 0)) == 1
	if int(st.get("a", 0)) == 1 and _swing < 0.0:
		_swing = 0.0
	var tt := str(st.get("tt", ""))
	_name.text = "%s · nv %d" % [str(st.get("n", "Amigo")), int(st.get("lv", 1))] + ("\n«%s»" % tt if tt != "" else "")
	_name.outline_modulate = GS.frame_color(str(st.get("fr", "madera"))).darkened(0.35)
	var h := str(st.get("h", ""))
	if h != _hand:
		_hand = h
		for c in model.hand.get_children():
			c.queue_free()
		if h != "" and DB.items.has(h):
			model.hand.add_child(Builder.tool_mesh(h))


func show_say(msg: String) -> void:
	_bubble.text = msg
	_bubble.visible = true
	_bubble_t = 4.0


func _process(delta: float) -> void:
	_t += delta
	_since += delta
	var aim := target + _vel * minf(_since, 0.35)
	var to := aim - global_position
	to.y = 0.0
	if to.length() > 12.0:   # muy lejos (cambio de planta, teletransporte): salta
		global_position = aim
	else:
		global_position = global_position.lerp(aim, clampf(delta * 10.0, 0.0, 1.0))
	model.rotation.y = lerp_angle(model.rotation.y, target_ry, clampf(delta * 10.0, 0.0, 1.0))
	var moving := clampf(maxf(_speed, to.length() * 3.0) / 3.0, 0.0, 1.0)
	_walk = move_toward(_walk, moving, delta * 5.0)
	_walk_ph += delta * maxf(_speed, 1.0) / 1.3 * PI * (1.0 if _walk > 0.05 else 0.0)
	model.animate_walk(_walk_ph, _walk, 1.0 if _speed > 3.2 else 0.0)
	model.animate_idle(_t, 1.0 - _walk)
	if downed:   # en el suelo (motín del penal)
		model.pose("Death01", CharacterModel.clip_length("Death01") * 0.9, 1.0, [], false)
	if _swing >= 0.0:
		_swing += delta / 0.5
		if _swing >= 1.0:
			_swing = -1.0
		else:
			model.animate_swing(_swing)
	if _bubble_t > 0.0:
		_bubble_t -= delta
		if _bubble_t <= 0.0:
			_bubble.visible = false
