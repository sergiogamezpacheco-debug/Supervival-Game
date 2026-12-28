class_name Dog
extends CharacterBody3D
## Perro de compañía (GS.dog). Modos:
##   "hurt"   herido junto a un camino: con una venda y algo de carne se cura y se viene contigo.
##   "follow" te sigue entre zonas; ladra y marca a los enemigos que se acercan, muerde a lo que te ataca.
##   "stay"   se queda guardando el refugio (da vueltas cerca de la casa y pelea en los asaltos).
##   "down"   herido en combate: tumbado hasta que lo curas con una venda (o hasta cambiar de zona).
##   "track"  ha olido algo: va corriendo a un sitio, escarba y deja un alijo enterrado (world.dog_found).
## Está en el grupo "ally": los infectados también le atacan (`take_hit`).

const MEATS := ["carne_cruda", "carne_asada", "carne_seca", "conserva_carne", "pescado", "pescado_asado"]

var mode := "follow"
var model: DogModel
var info := {}                 # (para los bucles de aliados del mundo)
var dig_at := Vector3.INF
var _player: Node3D
var _phase := 0.0
var _amount := 0.0
var _t := 0.0
var _stuck := 0.0
var _bite_cd := 0.0
var _scan := 0.0
var _bark_t := 0.0             # >0 mientras ladra (pose)
var _barked := {}              # criatura -> segundos hasta volver a ladrarle
var _bark_msg := 0.0
var _whine := 0.0
var _dig_t := 0.0
var _target: Node3D = null
var _wander := Vector3.INF
var _wander_t := 0.0
var _announced := false


func _init(p_mode := "follow") -> void:
	mode = p_mode


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("dog")
	if mode != "hurt":
		add_to_group("ally")
	collision_layer = 1 << 3   # el jugador lo atraviesa; él choca con paredes y rocas
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.3, 0.55, 0.75)
	cs.shape = b
	cs.position.y = 0.4
	add_child(cs)
	model = DogModel.new(int(GS.dog.get("coat", randi() % DogModel.COATS.size())), mode != "hurt")
	add_child(model)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_t = randf() * 5.0


func display_name() -> String:
	return str(GS.dog.get("name", "Perro")) if mode != "hurt" else "Perro herido"


func alive() -> bool:
	return mode != "down" and mode != "hurt"


func can_interact() -> bool:
	return true


func interact_reach() -> float:
	return 1.0


func action_label() -> String:
	if mode == "hurt":
		return "Ayudar al perro"
	if mode == "down":
		return "Curar a %s" % display_name()
	return display_name()


func interact(_by: Node3D) -> void:
	if mode == "hurt":
		_adopt()
		return
	get_tree().call_group("hud", "open_dog", self)


## Herido en el camino: una venda y algo de carne y se viene contigo.
func _adopt() -> void:
	var meat := ""
	for m in MEATS:
		if GS.count(m) > 0:
			meat = m
			break
	if GS.count("venda") <= 0 or meat == "":
		GS.message.emit("Está herido y hambriento: necesitas una venda y algo de carne")
		SFX.play_at("gemido", global_position, -6.0)
		return
	GS.remove_item("venda", 1)
	GS.remove_item(meat, 1)
	GS.adopt_dog(model.coat)
	var w := get_tree().get_first_node_in_group("world")
	if w and w.has_method("queue_scene"):
		w.queue_scene("perro_nuevo", {"target": self})
	mode = "follow"
	add_to_group("ally")
	model.queue_free()
	model = DogModel.new(model.coat, true)
	add_child(model)
	SFX.play_at("ladrido", global_position, -4.0)
	GS.message.emit("Le vendas la pata y le das de comer. %s se viene contigo" % display_name())
	GS.add_xp(int(DB.xp_value("dog_adopted", 60)))


## Curarlo con una venda cuando está tumbado.
func heal() -> bool:
	if GS.count("venda") <= 0:
		GS.message.emit("Necesitas una venda")
		return false
	GS.remove_item("venda", 1)
	GS.dog["health"] = float(DB.bal("dog_heal", 50.0))
	GS.dog["down"] = false
	mode = "stay" if GS.dog.get("stay", false) else "follow"
	add_to_group("ally")
	SFX.play_at("ladrido", global_position, -6.0)
	GS.message.emit("%s vuelve a ponerse en pie" % display_name())
	return true


## Darle de comer: +40 de salud.
func feed() -> bool:
	for m in MEATS:
		if GS.count(m) > 0:
			GS.remove_item(m, 1)
			GS.dog["health"] = minf(float(GS.dog.get("health", 100.0)) + float(DB.bal("dog_food_heal", 40.0)), 100.0)
			SFX.play_at("comer", global_position, -6.0)
			GS.message.emit("%s se lo come con ganas" % display_name())
			return true
	GS.message.emit("No llevas carne para %s" % display_name())
	return false


func take_hit(dmg: float, _from: Node3D = null) -> void:
	if mode == "down" or mode == "hurt" or GS.dog.is_empty():
		return
	GS.dog["health"] = float(GS.dog.get("health", 100.0)) - dmg * (float(DB.bal("dog_armor_mult", 0.6)) if GS.dog_has("piel_dura") else 1.0)
	var tw := create_tween()
	tw.tween_property(model, "scale", Vector3(1.1, 0.9, 1.1), 0.06)
	tw.tween_property(model, "scale", Vector3.ONE, 0.14)
	if float(GS.dog["health"]) <= 0.0:
		GS.dog["health"] = 0.0
		GS.dog["down"] = true
		mode = "down"
		remove_from_group("ally")
		_target = null
		SFX.play_at("gemido", global_position, -2.0)
		GS.message.emit("¡%s está herido! Cúralo con una venda" % display_name())


## Rastrear: va al sitio, escarba y el mundo deja allí el alijo.
func track(spot: Vector3) -> void:
	dig_at = spot
	mode = "track"
	_dig_t = 0.0
	_stuck = 0.0
	SFX.play_at("ladrido", global_position, -8.0)


func _physics_process(delta: float) -> void:
	_t += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	if mode == "hurt" or mode == "down":
		model.pose_down(_t)
		_whine -= delta
		var dp := global_position.distance_to(_player.global_position)
		if mode == "hurt" and not _announced and dp < 15.0:
			_announced = true
			GS.message.emit("Se oye un gemido junto al camino: hay un perro herido")
		if _whine <= 0.0 and dp < 18.0:
			_whine = 6.0
			SFX.play_at("gemido", global_position, -10.0)
		return
	_bite_cd -= delta
	_bark_t -= delta
	_bark_msg -= delta
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.5
		_look_around()
	var want := Vector3.ZERO
	var speed := 0.0
	if mode == "track":
		var to := dig_at - global_position
		to.y = 0.0
		if to.length() > 0.8:
			speed = 6.0
			want = to.normalized() * speed
		else:
			_dig_t += delta
			model.pose_dig(_t)
			if _dig_t >= float(DB.bal("dog_dig_time", 2.5)):
				mode = "stay" if GS.dog.get("stay", false) else "follow"
				var w := get_tree().get_first_node_in_group("world")
				if w and w.has_method("dog_found"):
					w.dog_found(dig_at)
				dig_at = Vector3.INF
			velocity = Vector3.ZERO
			return
	elif _target != null and is_instance_valid(_target) and float(_target.get("hp")) > 0.0:
		var to := _target.global_position - global_position
		to.y = 0.0
		if to.length() > 1.2:
			speed = 6.8
			want = to.normalized() * speed
		elif _bite_cd <= 0.0:
			_bite_cd = float(DB.bal("dog_bite_interval", 1.1))
			_target.take_damage(float(DB.bal("dog_bite", 12.0)), false, false, "golpe")
			model.rotation.y = atan2(-to.x, -to.z)
	elif mode == "stay":
		# da vueltas cerca de la casa
		_wander_t -= delta
		if _wander == Vector3.INF or _wander_t <= 0.0:
			_wander_t = randf_range(4.0, 9.0)
			_wander = Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
		var to := _wander - global_position
		to.y = 0.0
		if to.length() > 1.0:
			speed = 1.6
			want = to.normalized() * speed
	else:
		var to := _player.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > 30.0 or _stuck > 1.5:
			global_position = _player.global_position - _player.facing() * 2.0
			reset_physics_interpolation()
			_stuck = 0.0
			d = 0.0
		if d > 2.6:
			speed = minf((d - 2.0) * 2.4, 7.2)
			want = to.normalized() * speed
	if want.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-want.x, -want.z), clampf(delta * 8.0, 0.0, 1.0))
	velocity = want
	var before := global_position
	move_and_slide()
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	_stuck = _stuck + delta if speed > 1.0 and moved < speed * delta * 0.25 else maxf(_stuck - delta, 0.0)
	if mode == "track" and _stuck > 2.0:   # no llega: escarba donde está
		dig_at = global_position
	position.y = _player.floor_y if _player.get("floor_y") != null and mode != "stay" else 0.0
	_amount = move_toward(_amount, clampf(speed / 3.0, 0.0, 1.0), delta * 5.0)
	_phase += delta * speed / 1.1 * PI
	model.animate(_phase, _amount)
	if _amount < 0.05:
		model.animate_idle(_t)
	if _bark_t > 0.0:
		model.pose_bark(_t)


## Cada medio segundo: ¿hay enemigos cerca? Ladra a los nuevos (y los marca) y elige a quién morder.
func _look_around() -> void:
	for k in _barked.keys():
		_barked[k] = float(_barked[k]) - 0.5
		if float(_barked[k]) <= 0.0:
			_barked.erase(k)
	var bark_r := float(DB.bal("dog_bark_range", 16.0))
	var guard_from: Vector3 = _player.global_position if mode == "follow" else global_position
	var best: Node3D = null
	var bd := float(DB.bal("dog_fight_range", 9.0))
	for e in get_tree().get_nodes_in_group("enemy"):
		var n := e as Node3D
		if n == null or not n.visible or n.is_in_group("vehicle") or n.get("hp") == null or float(n.hp) <= 0.0:
			continue
		if n.has_method("behavior") and n.behavior() == "passive":
			continue
		var d := n.global_position.distance_to(global_position)
		if d < bark_r and not _barked.has(n.get_instance_id()):
			_barked[n.get_instance_id()] = 25.0
			_bark(n)
		var dg := n.global_position.distance_to(guard_from)
		var hostile: bool = n.get("aware") == true or dg < 4.0
		if hostile and dg < bd:
			bd = dg
			best = n
	_target = best


func _bark(at: Node3D) -> void:
	_bark_t = 0.8
	SFX.play_at("ladrido", global_position, -6.0, 0.1)
	if _bark_msg <= 0.0:
		_bark_msg = 20.0
		GS.message.emit("¡%s ladra! Algo se acerca" % display_name())
	# marca: un «!» rojo encima del enemigo un par de segundos
	var mark := Label3D.new()
	mark.text = "!"
	mark.font_size = 96
	mark.outline_size = 18
	mark.modulate = Color(1.0, 0.3, 0.2)
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.position = Vector3(0, 2.6, 0)
	at.add_child(mark)
	get_tree().create_timer(2.5).timeout.connect(func():
		if is_instance_valid(mark):
			mark.queue_free())
