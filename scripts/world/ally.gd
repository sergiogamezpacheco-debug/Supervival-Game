class_name Ally
extends CharacterBody3D
## Superviviente que va contigo o al que hay que ayudar (grupo "ally": los infectados también van a por él).
##   mode "flee":   huye de los infectados pidiendo ayuda (rescate de La Atalaya).
##   mode "fight":  se defiende donde está, disparando o a lanzazos (exploradores de Villamuralla).
##   mode "wait":   atrapado, quieto, pidiendo ayuda (el compañero en el refugio de montaña).
##   mode "follow": te acompaña y pelea a tu lado (guardias en las misiones de escolta).
##   mode "safe":   ya no hay peligro: se puede hablar con él («Hablar» → world.ally_talk).
## Si muere, se cae, avisa (señal `died`) y desaparece al rato.

signal died(ally: Node3D)

const FOLLOW_GAP := 2.6

var info: Dictionary = {}       # id, name, role (aspecto de Npc.LOOKS), weapon, hp, say
var mode := "follow"
var hp := 100.0
var max_hp := 100.0
var model: CharacterModel
var slot := 0                   # sitio en la fila al seguirte (para no ir todos encima)
var home := Vector3.ZERO
var _player: Node3D
var _t := 0.0
var _walk_ph := 0.0
var _walk := 0.0
var _attack_cd := 0.0
var _swing := 0.0
var _shout: Label3D
var _shout_cd := 0.0
var _dead_t := -1.0
var _bar: MeshInstance3D
var _goal := Vector3.INF


func _init(p_info: Dictionary = {}, p_mode := "follow") -> void:
	info = p_info
	mode = p_mode
	max_hp = float(info.get("hp", 120.0))
	hp = float(info.get("hp_now", max_hp))


func alive() -> bool:
	return hp > 0.0


func display_name() -> String:
	return str(info.get("name", "Superviviente"))


func _ready() -> void:
	add_to_group("ally")
	add_to_group("interactable")
	collision_layer = 1 << 3
	collision_mask = 1
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.85
	add_child(cs)
	model = Npc.make_model(str(info.get("role", "guardia")))
	add_child(model)
	var w := str(info.get("weapon", ""))
	if w != "":
		model.hand.add_child(Builder.tool_mesh(w))
	_shout = Label3D.new()
	_shout.position = Vector3(0, 2.35, 0)
	_shout.font_size = 44
	_shout.pixel_size = 0.009
	_shout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_shout.no_depth_test = true
	_shout.modulate = Color("ffe9a8")
	_shout.outline_size = 8
	_shout.visible = false
	add_child(_shout)
	# barra de vida (para ver si aguanta)
	_bar = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 0.07, 0.02)
	_bar.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("5fd35a")
	mat.no_depth_test = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_bar.material_override = mat
	_bar.position = Vector3(0, 2.1, 0)
	add_child(_bar)
	home = global_position
	_t = randf() * 3.0


# --------------------------------------------------------------- interacción

func can_interact() -> bool:
	return alive() and mode == "safe"


func action_label() -> String:
	return "Hablar"


func interact(_by: Node) -> void:
	var w := get_tree().get_first_node_in_group("world")
	if w and w.has_method("ally_talk"):
		w.ally_talk(self)


func say(text: String, seconds := 2.5) -> void:
	_shout.text = text
	_shout.visible = true
	_shout_cd = seconds


func take_hit(dmg: float, _from: Node3D = null) -> void:
	if not alive():
		return
	hp = maxf(hp - dmg * float(info.get("armor", 1.0)), 0.0)
	var f := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	_bar.scale.x = maxf(f, 0.01)
	(_bar.material_override as StandardMaterial3D).albedo_color = Color("5fd35a").lerp(Color("d9443c"), 1.0 - f)
	if hp <= 0.0:
		_die()
	elif mode == "flee" and randf() < 0.4:
		say("¡Aaah!", 1.0)


func _die() -> void:
	remove_from_group("ally")
	remove_from_group("interactable")
	_dead_t = 0.0
	_bar.visible = false
	say("…", 1.5)
	died.emit(self)


# --------------------------------------------------------------- comportamiento

func _physics_process(delta: float) -> void:
	_t += delta
	_shout_cd -= delta
	if _shout_cd <= 0.0:
		_shout.visible = false
	if _dead_t >= 0.0:   # caído: se tumba y desaparece
		_dead_t += delta
		model.rotation.x = -minf(_dead_t * 3.0, PI / 2.0)
		model.position.y = 0.25 * minf(_dead_t * 3.0, 1.0)
		if _dead_t > 6.0:
			queue_free()
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_swing = maxf(_swing - delta / 0.45, 0.0)
	var move := Vector3.ZERO
	var threat := _nearest_threat(9.0 if mode != "follow" else 11.0)
	match mode:
		"flee":
			if threat:
				var away := global_position - threat.global_position
				away.y = 0.0
				# corre alejándose, en zigzag y sin irse demasiado lejos de donde estaba
				var back := home - global_position
				back.y = 0.0
				var dir := away.normalized() + back * 0.04 + Vector3(sin(_t * 1.7), 0, cos(_t * 1.3)) * 0.4
				move = dir.normalized() * float(info.get("speed", 3.6))
			if _shout_cd <= -1.2:
				say(str(info.get("say", "¡Ayuda!")), 1.8)
		"wait":
			if _shout_cd <= -2.0 and threat:
				say(str(info.get("say", "¡Socorro!")), 2.0)
		"follow" when str(info.get("weapon", "")) == "":   # sin arma (a quien escoltas): solo te sigue
			if _player:
				move = _follow_move()
			if threat and _shout_cd <= -3.0:
				say(str(info.get("say", "¡Cuidado!")), 1.6)
		"fight", "follow":
			if threat and _fight(threat, delta):
				move = Vector3.ZERO
			elif threat and global_position.distance_to(threat.global_position) > _reach():
				var to := threat.global_position - global_position
				to.y = 0.0
				if mode == "fight" and global_position.distance_to(home) > 7.0:
					to = home - global_position
				move = to.normalized() * 3.4
			elif mode == "follow" and _player:
				move = _follow_move()
			if mode == "fight" and threat and _shout_cd <= -2.5:
				say(str(info.get("say", "¡Cuidado!")), 1.6)
		"safe", "leave":
			if mode == "leave":
				var to := _goal - global_position
				to.y = 0.0
				if to.length() > 0.5:
					move = to.normalized() * 2.4
				else:
					queue_free()
					return
	velocity = move
	move_and_slide()
	position.y = 0.0
	if move.length() > 0.2:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-move.x, -move.z), clampf(delta * 8.0, 0.0, 1.0))
	elif threat:
		var tf := threat.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-tf.x, -tf.z), clampf(delta * 8.0, 0.0, 1.0))
	_walk = move_toward(_walk, clampf(move.length() / 3.0, 0.0, 1.0), delta * 5.0)
	_walk_ph += delta * move.length() / 1.3 * PI
	model.animate_walk(_walk_ph, _walk, 1.0 if move.length() > 3.0 else 0.0)
	model.animate_idle(_t, 1.0 - _walk)
	if _swing > 0.0:
		if _ranged():
			model.animate_aim(1.0, 1.0 - _swing, -1.0)
		else:
			model.animate_swing(1.0 - _swing)


func _follow_move() -> Vector3:
	var off := Vector3(1.6 * (1 if slot % 2 == 0 else -1), 0, 1.4 + 1.2 * (slot / 2))
	var f: Vector3 = _player.facing()
	var side := Vector3(f.z, 0, -f.x)
	var goal: Vector3 = _player.global_position - f * off.z + side * off.x
	var to := goal - global_position
	to.y = 0.0
	var d := to.length()
	if d > 40.0:   # se quedó muy atrás: aparece cerca de ti
		global_position = goal
		reset_physics_interpolation()
		return Vector3.ZERO
	if d < 0.6:
		return Vector3.ZERO
	return to.normalized() * clampf(d * 1.8, 1.2, 6.0)


func _ranged() -> bool:
	var w := str(info.get("weapon", ""))
	return w != "" and DB.item(w).get("ranged", false)


func _reach() -> float:
	return float(DB.item(str(info.get("weapon", ""))).get("range", 12.0)) * 0.9 if _ranged() else 1.7


## Ataca si lo tiene a su alcance. Devuelve true si se queda quieto atacando.
func _fight(t: Node3D, _delta: float) -> bool:
	var d := global_position.distance_to(t.global_position)
	if d > _reach():
		return false
	if _attack_cd <= 0.0:
		var dmg := float(info.get("damage", 30.0 if _ranged() else 22.0))
		_attack_cd = float(info.get("rate", 1.6 if _ranged() else 1.1))
		_swing = 1.0
		if _ranged():
			t.take_damage(dmg, false, false, "golpe")
			var w := str(info.get("weapon", ""))
			var gun := DB.item(w).has("ammo") and not str(DB.item(w).get("ammo", "")) in ["flecha", "virote"]
			SFX.play("disparo_fusil" if gun else "arco", -9.0)
			var wld := get_tree().get_first_node_in_group("world")
			if wld and wld.has_method("_shot_line") and gun:
				var ln: Node3D = wld._shot_line(global_position + Vector3(0, 1.35, 0), t.global_position + Vector3(0, 1.0, 0), false)
				if ln:
					get_tree().create_timer(0.06).timeout.connect(ln.queue_free)
		else:
			t.take_damage(dmg, false, false, "golpe")
	return true


## El infectado vivo más cercano que esté a menos de `r` (o que vaya a por ti o a por él).
func _nearest_threat(r: float) -> Node3D:
	var best: Node3D = null
	var bd := r
	for c in get_tree().get_nodes_in_group("creature"):
		if not c.visible or float(c.hp) <= 0.0 or c.behavior() != "aggressive":
			continue
		var d := global_position.distance_to(c.global_position)
		if mode == "follow" and _player:
			d = minf(d, _player.global_position.distance_to(c.global_position) + 1.5)
		if d < bd:
			bd = d
			best = c
	return best


## Se va (al acabar): anda hasta `p` y desaparece.
func leave_to(p: Vector3) -> void:
	mode = "leave"
	_goal = p
	remove_from_group("interactable")
