class_name Horse
extends CharacterBody3D
## Caballo en el mundo.
##   mode "follow": tu caballo (GS.horse). Te sigue a unos pasos; si lo montas va contigo debajo.
##   mode "stall": caballo en su cuadra de La Atalaya (para cogerlo si tienes confianza, o el tuyo descansando).
## Tocarlo («Caballo») abre su ventana (hud.open_horse): barras, alforjas, montar, comida y bebida, mandarlo a la cuadra.

var mode := "follow"
var coat := 0
var stall_mine := false        # en la cuadra: es tu caballo
var model: HorseModel
var _phase := 0.0
var _amount := 0.0
var _gallop := 0.0
var _t := 0.0
var _player: Node3D
var _stuck := 0.0             # tiempo sin avanzar mientras intenta seguirte (atascado tras una pared)


func _init(p_mode := "follow", p_coat := 0) -> void:
	mode = p_mode
	coat = p_coat


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("horse")
	# el jugador lo atraviesa (no estorba al ir juntos); él choca con las paredes
	collision_layer = 1 << 3
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.6, 1.2, 1.9)
	cs.shape = b
	cs.position.y = 1.1
	add_child(cs)
	model = HorseModel.new(coat, mode == "follow" or stall_mine)
	add_child(model)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON if mode == "follow" else Node.PHYSICS_INTERPOLATION_MODE_OFF
	_t = randf() * 5.0


func can_interact() -> bool:
	return not GS.horse_mounted() or mode != "follow"


func action_label() -> String:
	if mode == "stall":
		return "Tu caballo" if stall_mine else "Coger caballo"
	return "Caballo"


func display_name() -> String:
	if mode == "follow" or stall_mine:
		return str(GS.horse.get("name", "Caballo"))
	return "Caballo de la cuadra"


func interact(_by: Node) -> void:
	if mode == "stall":
		var why := GS.take_horse(coat, GS.current_map)
		if why != "":
			GS.message.emit(why)
			SFX.play_at("error", global_position, -6.0)
			return
		# fuera del establo: el caballo ya no lleva el giro de la cuadra (si no, al montarlo el jinete
		# quedaba mirando a la cola)
		var yaw := global_rotation.y + model.rotation.y
		global_rotation = Vector3.ZERO
		model.rotation.y = yaw
		mode = "follow"
		stall_mine = false
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		var w := get_tree().get_first_node_in_group("world")
		if w and "horse_node" in w:
			w.horse_node = self   # ahora es el tuyo: sin esto no se podía montar hasta cambiar de zona
		SFX.play_at("recoger", global_position)
		return
	get_tree().call_group("hud", "open_horse")


func _physics_process(delta: float) -> void:
	_t += delta
	if mode != "follow":
		model.animate(0.0, 0.0)
		model.animate_idle(_t)
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	var speed := 0.0
	if GS.horse_mounted():
		# montado: va justo debajo del jinete y mirando a donde mira
		global_position = _player.global_position
		model.rotation.y = _player._visual.rotation.y
		speed = Vector2(_player.velocity.x, _player.velocity.z).length()
		_gallop = move_toward(_gallop, 1.0 if _player.running and speed > 1.0 else 0.0, delta * 3.0)
		GS.horse_energy(delta, speed > 0.5, _player.running)
	else:
		# a pie: te sigue a unos pasos por detrás
		var to := _player.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > 30.0 or _stuck > 1.5:   # muy atrás o atascado tras una pared: aparece detrás de ti
			global_position = _player.global_position - _player.facing() * 2.5
			reset_physics_interpolation()
			_stuck = 0.0
			d = 0.0
		var want := Vector3.ZERO
		if d > 3.2:
			speed = minf((d - 2.5) * 2.2, 7.5)
			want = to.normalized() * speed
			model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), clampf(delta * 6.0, 0.0, 1.0))
		velocity = want
		var before := global_position
		move_and_slide()
		var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
		_stuck = _stuck + delta if speed > 1.0 and moved < speed * delta * 0.25 else maxf(_stuck - delta, 0.0)
		position.y = _player.floor_y if _player.get("floor_y") != null else 0.0
		_gallop = move_toward(_gallop, 1.0 if speed > 5.0 else 0.0, delta * 3.0)
		GS.horse_energy(delta, false, false)
	_amount = move_toward(_amount, clampf(speed / 3.0, 0.0, 1.0), delta * 4.0)
	_phase += delta * speed / lerpf(2.2, 3.4, _gallop) * PI
	model.animate(_phase, _amount, _gallop)
	if _amount < 0.05:
		model.animate_idle(_t)


## Bajarse: el caballo se queda a un lado.
func dismount_at(p: Vector3, side: Vector3) -> void:
	global_position = p + side * 1.3
	reset_physics_interpolation()
