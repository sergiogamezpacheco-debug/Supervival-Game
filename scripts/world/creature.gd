extends CharacterBody3D
## Criatura genérica definida en data/creatures.json.
##  - aggressive: te persigue si te ve (infectados, lobos, Chatarreros).
##  - neutral: pasta tranquila, pero si le pegas se enfada (jabalí).
##  - passive: huye de ti (conejo).

signal killed(creature: Node3D)

var kind := ""
var data: Dictionary = {}
var home := Vector3.ZERO
var hp := 10.0
var provoked := 0.0               # segundos que sigue enfadado (neutral) o asustado (passive)
var _attack_cd := 0.0
var _wander_target := Vector3.ZERO
var _wander_timer := 0.0
var _visual: Node3D
var _player: Node3D
var prey: Node3D = null           # aliado al que va a por él (superviviente en apuros, escolta): grupo "ally"
var _target: Node3D = null        # a quién persigue ahora: el jugador o un aliado
var _target_cd := 0.0
var _model: CharacterModel = null
var _walk_phase := 0.0
var _walk_amount := 0.0
var _attack_t := 0.0
const DEATH_FALL := 1.3     # caída al morir (s): personas e infectados con el clip Hit_Knockback, animales de lado
const DEATH_HOLD := 1.6     # en el suelo antes de hundirse
const DEATH_SINK := 0.8
var _dying := -1.0          # >= 0: cayendo muerto (tiempo transcurrido)
var _free_after_death := false
var _layer_alive := 1
var _anim_seed := 0.0       # desfase propio para que una horda no se mueva al compás
var _lunge := 0.0
var _lunge_cd := 0.0
var _called := 0.0               # le ha llamado una gritona: te busca aunque estés lejos
var _special := 0.0              # tiempo restante de grito, salto o pisotón
var _special_cd := 0.0
var _throw_cd := 0.0
var _pounce_hit := false
var _hidden := false              # acechador invisible de noche
var aware := false                # te ha visto u oído: te persigue
var _lost := 0.0                  # segundos sin verte ni oírte (va a donde te vio por última vez y luego lo deja)
var _last_known := Vector3.INF    # último sitio donde te vio u oyó
var _los_t := 0.0
var _los_ok := true
var _bar: Node3D                  # barra de vida sobre la cabeza
var _bar_fill: MeshInstance3D
var _bar_time := 0.0
var _meshes: Array = []
# humanos hostiles (Chatarreros): "human" {role, weapon} y "shoot" {range, damage, interval, acc, sound, pellets}
var _aim_w := 0.0                 # brazos apuntando (0..1)
var _shot_t := -1.0               # retroceso del último disparo (0..1)
var _shoot_cd := 0.0
var _los_cd := 0.0
var _los := true                  # ¿ve a su objetivo sin una pared por medio?
var _t := 0.0
var breaker := false              # asalto al refugio: si una pared le corta el paso, la golpea hasta romperla
var _wall: Node3D = null          # pared (o puerta, o valla) que está rompiendo
var _climb := -1.0                # trepador: progreso del salto por encima de una pared (0..1; -1 = no)
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _climb_mask := 0
var _climb_h := -1.0              # salto de ventana: altura y tiempo propios (si no, los del trepador)
var _climb_len := -1.0
var _rod_t := 0.0                 # guardián del reactor: cada medio segundo mira las barras de combustible
var _rod_beams: Array = []
var _wall_cd := 0.0
# Cooperativo: el anfitrión manda las criaturas; en los demás son copias ("puppet") que siguen lo que él envía.
var net_id := 0
var puppet := false
var _net_pos := Vector3.INF
var _net_ry := 0.0
var _net_hp := 1.0

static var _flash_mat: StandardMaterial3D
const HazardScript := preload("res://scripts/world/hazard.gd")


func setup(p_kind: String) -> void:
	kind = p_kind
	data = DB.creature(kind)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # se dibuja suave entre pasos de física
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_to_group("interactable")
	add_to_group("creature")
	if behavior() != "passive":
		add_to_group("enemy")
	hp = float(data.get("health", 10))
	var small := behavior() == "passive"
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = (0.2 if small else 0.35) * stat("size", 1.0)
	cap.height = (0.5 if small else 1.6) * stat("size", 1.0)
	shape.shape = cap
	shape.position.y = cap.height / 2.0
	add_child(shape)
	if Infected.has(kind):   # infectados: el mismo cuerpo que el superviviente
		_visual = Node3D.new()
		_model = Infected.build(kind)
		_visual.add_child(_model)
	elif data.has("human"):   # Chatarreros: personas con su ropa (Npc.LOOKS) y su arma en la mano
		_visual = Node3D.new()
		var hd: Dictionary = data["human"]
		_model = Npc.make_model(str(hd.get("role", "chatarrero")))
		_model.scale = Vector3.ONE * float(hd.get("scale", 1.0))
		var w := str(hd.get("weapon", ""))
		if w != "":
			_model.ready.connect(func(): _model.hand.add_child(Builder.tool_mesh(w)))
		_visual.add_child(_model)
	else:
		_visual = Builder.creature_mesh(str(data.get("mesh", kind)))
		if data.has("mesh"):   # otro animal más grande (perro de presa = perro asilvestrado enorme)
			_visual.scale = Vector3.ONE * stat("size", 1.0)
	add_child(_visual)
	_wander_target = home
	_layer_alive = collision_layer
	_anim_seed = float(get_instance_id() % 997) * 0.37
	if not puppet and Coop.mobs_from_host():   # en la sala manda el anfitrión: sus criaturas son las de todos
		park.call_deferred()


## Invitado con el anfitrión en la zona: la criatura propia se aparta (sin borrarla: hay listas que la guardan).
var parked := false


func park() -> void:
	if parked or puppet or is_in_group("vehicle") or not is_inside_tree():
		return
	parked = true
	set_meta("park_vis", visible)
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	collision_layer = 0
	for g in ["creature", "enemy", "interactable"]:
		if is_in_group(g):
			set_meta("park_" + g, true)
			remove_from_group(g)


func unpark() -> void:
	if not parked:
		return
	parked = false
	visible = bool(get_meta("park_vis", true))
	process_mode = Node.PROCESS_MODE_INHERIT
	collision_layer = _layer_alive if hp > 0.0 else 0
	for g in ["creature", "enemy", "interactable"]:
		if has_meta("park_" + g):
			add_to_group(g)
			remove_meta("park_" + g)


func behavior() -> String:
	return str(data.get("behavior", "aggressive"))


func stat(key: String, fallback: float) -> float:
	return float(data.get(key, fallback))


func can_interact() -> bool:
	return hp > 0.0


func action_label() -> String:
	if GS.hand_throws():
		return "Lanzar"
	return "Cazar" if behavior() != "aggressive" else "Atacar"


func interact(by: Node3D) -> void:
	if hp <= 0.0:
		return
	var dmg := GS.hand_damage()
	# Golpe por sorpresa: agachado y sin que te haya visto
	var sneak: bool = by != null and by.get("crouching") == true and not aware and provoked <= 0.0
	if sneak:
		dmg *= stat("sneak_mult", float(DB.bal("sneak_mult", 3.0)))
		if GS.hand_data().has("sneak_mult"):   # cuchillo de combate: el golpe por sorpresa hace aún más
			dmg *= float(GS.hand_data()["sneak_mult"]) / float(DB.bal("sneak_mult", 3.0))
	var blocked := false
	if data.has("front_armor") and by != null:
		var to_by := by.global_position - global_position
		to_by.y = 0.0
		if _in_front(to_by, to_by.length()):
			dmg *= 1.0 - stat("front_armor", 0.7)
			blocked = true
	GS.wear_hand()
	take_damage(dmg, sneak, blocked)
	if _player and hp > 0.0:
		var push := global_position - _player.global_position
		push.y = 0.0
		global_position += push.normalized() * (0.4 + float(GS.hand_data().get("knock", 0.0)) * 0.6)


## Disparo o flecha: el blindaje del frente también para las balas.
func hit_by_shot(dmg: float, from: Vector3) -> void:
	if hp <= 0.0:
		return
	dmg *= stat("shot_mult", 1.0)   # rasgo «acorazado» de los jefes del Penal
	var blocked := false
	if data.has("front_armor"):
		var to_by := from - global_position
		to_by.y = 0.0
		if _in_front(to_by, to_by.length()):
			dmg *= 1.0 - stat("front_armor", 0.7)
			blocked = true
	take_damage(dmg, false, blocked)


## Daño de cualquier origen (golpe, fuego del molotov, trampa). Se enfada y va a por ti.
func take_damage(dmg: float, crit := false, blocked := false, sfx := "golpe") -> void:
	if hp <= 0.0:
		return
	if puppet:   # copia de la criatura del anfitrión: se le manda el golpe (él le quita la vida) y aquí solo se ve
		Coop.mob_hit(net_id, dmg)
		_show_damage(dmg, crit, blocked)
		if sfx != "":
			SFX.play("picar" if blocked else sfx)
		_flash()
		_bar_time = 4.0
		_hit_by_me = Time.get_ticks_msec()
		return
	hp -= dmg
	_since_hit = 0.0
	provoked = 15.0
	aware = true
	_lost = 0.0
	_show_damage(dmg, crit, blocked)
	if sfx != "":
		SFX.play("picar" if blocked else sfx)
	_flash()
	_bar_time = 4.0
	var tw := create_tween()
	_visual.scale = Vector3(1.2, 0.8, 1.2)
	tw.tween_property(_visual, "scale", Vector3.ONE, 0.15)
	if hp <= 0.0:
		_on_death()
		killed.emit(self)


## Al morir: el purulento revienta y deja una nube de veneno.
func _on_death() -> void:
	_special = 0.0
	if data.has("burst_radius") and get_parent():
		var h := HazardScript.new()
		h.mode = "cloud"
		h.radius = stat("burst_radius", 3.0)
		h.poison = stat("burst_poison", 12.0)
		h.duration = stat("burst_time", 5.0)
		get_parent().add_child(h)
		h.global_position = global_position
		SFX.play_at("reventar", global_position)


## Llamada de una gritona: viene a por ti aunque esté lejos.
func call_to(seconds: float) -> void:
	if hp <= 0.0 or not visible:
		return
	aware = true
	_lost = 0.0
	_called = maxf(_called, seconds)


var _lod_acc := 0.0
var _lod_skip := 0
var _since_hit := 0.0   # mutantes de la Central: si no les das en un rato, se curan solos ("regen")


var _anim_skip := 0
var _far_shadow := false


## Animar cada N fotogramas según lo lejos que esté (lejos no se nota y ahorra mucho con muchos infectados).
func _anim_now(dist: float) -> bool:
	var every := 1 if dist < 16.0 else (2 if dist < 24.0 else 3)
	_anim_skip = (_anim_skip + 1) % every
	var far := dist > float(DB.bal("creature_shadow_dist", 22.0))
	if far != _far_shadow and _visual:   # lejos sin sombra
		_far_shadow = far
		for g in _visual.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if far else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return _anim_skip == 0


var _hit_by_me := 0
var _w: Node = null
var _nav_t := 0.0
var _nav_wp := Vector3.INF


func _world() -> Node:
	if _w == null or not is_instance_valid(_w):
		_w = get_tree().get_first_node_in_group("world")
	return _w


## Suelo bajo los pies: 0 fuera; en las casas de dos plantas, el piso de arriba o el peldaño de la escalera.
func _floor_y() -> float:
	var w := _world()
	if w == null or (w.get("_upper_houses") as Array).is_empty():
		return 0.0
	return w.floor_y_for(global_position)


## Dentro de un edificio con habitaciones (pabellón del penal) va por puertas y escalera hasta ti.
var _nav_commit := 0.0
func _nav_detour(speed: float, delta: float) -> bool:
	var w := _world()
	if w == null or (w.get("_nav") as Array).is_empty():
		return false
	var tgt: Node3D = _target if _target != null and is_instance_valid(_target) else _player
	if tgt == null:
		return false
	_nav_t -= delta
	_nav_commit -= delta
	if _nav_t <= 0.0:
		_nav_t = 0.3
		var wp: Vector3 = w.nav_goal(global_position, tgt.global_position)
		if global_position.y < 0.5:   # por fuera: rodea los edificios que corten el paso y entra por la puerta
			var aim: Vector3 = wp if wp != Vector3.INF else tgt.global_position
			var o: Vector3 = w.outdoor_goal(global_position, aim)
			if o != Vector3.INF:
				wp = o
		# se queda con el punto elegido un rato (con dos caminos casi iguales iba y venía entre los dos)
		var keep := _nav_commit > 0.0 and _nav_wp != Vector3.INF and wp != Vector3.INF \
			and Vector2(_nav_wp.x - global_position.x, _nav_wp.z - global_position.z).length() > 0.9
		if not keep:
			if wp != Vector3.INF and (_nav_wp == Vector3.INF or wp.distance_to(_nav_wp) > 0.5):
				_nav_commit = 1.6
			_nav_wp = wp
	if _nav_wp == Vector3.INF:
		return absf(tgt.global_position.y - global_position.y) > 1.4   # no te alcanza (arriba y él abajo): espera
	var d := _nav_wp - global_position
	d.y = 0.0
	if d.length() < 0.45:
		_nav_t = 0.0
	_special_move = d.normalized() * speed
	_face(d)
	return true
var slow_t := 0.0
var slow_mult := 1.0


## Estado para la sala: [tipo, x, z, giro (grados), vida (0-100), señales: 1 ataca, 2 muerto, 4 corre].
func net_state() -> Array:
	var f := 0
	if _attack_t > 0.6:
		f |= 1
	if hp <= 0.0:
		f |= 2
	if aware:
		f |= 4
	return [kind, snappedf(global_position.x, 0.05), snappedf(global_position.z, 0.05), int(rad_to_deg(_visual.rotation.y)) if _visual else 0,
		int(clampf(hp / maxf(float(data.get("health", 10)), 1.0), 0.0, 1.0) * 100.0), f]


## Copia: llega el estado del anfitrión.
func net_apply(a: Array) -> void:
	_net_pos = Vector3(float(a[1]), position.y, float(a[2]))
	_net_ry = deg_to_rad(float(a[3]))
	_net_hp = float(a[4]) / 100.0
	var f := int(a[5])
	if f & 1 and _attack_t <= 0.0:
		_attack_t = 1.0
	aware = bool(f & 4)
	if f & 2 and hp > 0.0:   # ha muerto en la partida del anfitrión
		hp = 0.0
		_on_death()
		killed.emit(self)
	elif hp > 0.0:
		hp = maxf(_net_hp * float(data.get("health", 10)), 0.01)


func _puppet_update(delta: float) -> void:
	var move := Vector3.ZERO
	if _net_pos != Vector3.INF:
		var to := _net_pos - global_position
		to.y = 0.0
		if to.length() > 6.0:
			global_position = Vector3(_net_pos.x, global_position.y, _net_pos.z)
			reset_physics_interpolation()
		else:
			global_position += to * minf(delta * 9.0, 1.0)
			move = to * 6.0
	global_position.y = _floor_y()
	if _visual:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, _net_ry, minf(delta * 10.0, 1.0))
	_attack_t = maxf(_attack_t - delta / 0.4, 0.0) if not _model or not data.has("human") else _attack_t
	_update_bar(delta)
	_t += delta
	var dist := global_position.distance_to(_player.global_position) if _player else 10.0
	_animate(delta, move.limit_length(stat("speed", 2.3) * 1.6), dist)


func _physics_process(delta: float) -> void:
	GS.step = GS.STEP_CREATURES
	if puppet and hp > 0.0:
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node3D
		_puppet_update(delta)
		return
	if hp <= 0.0:
		if _dying >= 0.0:
			_update_dying(delta)
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	# Lejos y sin enterarse de ti: se piensa 1 de cada 6 fotogramas (ahorra mucho en el móvil)
	if _player and not aware and provoked <= 0.0 and _called <= 0.0:
		var far := global_position.distance_squared_to(_player.global_position) > 35.0 * 35.0
		if far:
			_lod_acc += delta
			_lod_skip = (_lod_skip + 1) % 6
			if _lod_skip != 0:
				return
			delta = _lod_acc
			_lod_acc = 0.0
		else:
			_lod_acc = 0.0
	if GS.cine:   # escena en marcha: todo quieto (sigue respirando)
		if _model and not data.has("human"):
			Infected.pose(_model, _walk_phase, 0.0, _attack_t, 0.0, _anim_seed)
			_attack_t = maxf(_attack_t - delta / 0.8, 0.0)
		_t += delta
		return
	if _climb >= 0.0:   # trepador saltando una pared: arco por encima, sin choque, y sigue
		_update_climb(delta)
		return
	if data.has("rods"):
		_update_rods(delta)
	if data.has("regen"):
		_since_hit += delta
		if _since_hit > stat("regen_delay", 3.0) and hp < stat("health", 50):
			hp = minf(hp + stat("regen", 6.0) * delta, stat("health", 50))
			_bar_time = maxf(_bar_time, 0.5)
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	provoked = maxf(provoked - delta, 0.0)
	_called = maxf(_called - delta, 0.0)
	_special_move = Vector3.INF
	_special_cd = maxf(_special_cd - delta, 0.0)
	_throw_cd = maxf(_throw_cd - delta, 0.0)

	# ¿a quién va? al jugador o a un aliado (superviviente, escolta) si lo tiene más cerca o ya iba a por él
	_target_cd -= delta
	if _target_cd <= 0.0:
		_target_cd = 0.3
		_target = _choose_target()
	var to_player := Vector3.INF
	if _target != null and is_instance_valid(_target) and _target != _player:
		to_player = _target.global_position - global_position
		to_player.y = 0.0
		aware = true
	elif _player and not GS.dead:
		to_player = _player.global_position - global_position
		to_player.y = 0.0
	var dist := to_player.length() if to_player != Vector3.INF else INF
	var speed := stat("speed", 2.3)
	if slow_t > 0.0:   # enganchado en el alambre de espino
		slow_t -= delta
		speed *= slow_mult
	var move := Vector3.ZERO

	# ¿Te ve o te oye? Agachado y con lluvia te ve menos; correr y golpear hace ruido.
	var sight := stat("aggro_range", 9.0)
	var see := sight
	var heard := 0.0
	if _player and _player.has_method("sight_factor"):
		see = sight * _player.sight_factor()
		heard = _player.noise_radius()
	# Sin indicadores: si no te ve (de frente y sin paredes en medio) ni te oye, no sabe dónde estás.
	_los_t -= delta
	if _los_t <= 0.0 and dist < sight * 1.8 and _player:
		_los_t = 0.3
		_los_ok = has_line_to(_player)
	var sees := dist < INF and _los_ok and dist < see and (aware or _in_front(to_player, dist))
	var hears := dist < heard
	if not aware and (sees or hears):
		aware = true
		if _is_boss_kind():
			var w := get_tree().get_first_node_in_group("world")
			if w and w.has_method("boss_seen"):
				w.boss_seen.call_deferred(self)
		if behavior() == "aggressive" and not data.has("human"):
			SFX.play_at("grunido", global_position, -8.0, 0.2)
			_alert_others()
	if aware:
		if sees or hears or provoked > 0.0 or _called > 0.0:
			_lost = 0.0
			if _player:
				_last_known = _player.global_position
		else:
			# te ha perdido: va a donde te vio u oyó por última vez, busca un poco y lo deja
			_lost += delta
			if _lost > float(DB.bal("search_time", 5.0)) or dist > sight * float(DB.bal("lose_interest", 1.7)) * 2.0:
				aware = false
				_lost = 0.0
	_update_bar(delta)

	# Acechador: de noche no se le ve hasta tenerlo muy cerca
	if data.get("night_stealth", false):
		var hide: bool = GS.is_night() and dist > 6.0 and _special <= 0.0
		if hide != _hidden:
			_hidden = hide
			_visual.visible = not hide

	var hostile := behavior() == "aggressive" or (behavior() == "neutral" and provoked > 0.0)
	var in_reach := dist < sight * float(DB.bal("lose_interest", 1.7)) or _called > 0.0
	if hostile and aware and _lost > 0.0 and provoked <= 0.0 and _called <= 0.0 and _last_known != Vector3.INF:
		var tk := _last_known - global_position
		tk.y = 0.0
		if tk.length() > 1.2:
			move = tk.normalized() * speed * 0.8
			_face(tk)
	elif hostile and (aware or provoked > 0.0) and in_reach and _special_ai(delta, to_player, dist):
		pass   # gritona, salto del acechador o ataques del coloso: ya decidido
	elif hostile and (aware or provoked > 0.0) and in_reach:
		# Embestida (corredora): acelón corto al acercarse
		_lunge_cd = maxf(_lunge_cd - delta, 0.0)
		_lunge = maxf(_lunge - delta, 0.0)
		if data.has("lunge_speed") and _lunge_cd <= 0.0 and dist < 6.0 and dist > 2.5:
			_lunge = 0.6
			_lunge_cd = stat("lunge_cd", 4.0)
		if _lunge > 0.0:
			speed *= stat("lunge_speed", 1.5)
		if breaker and _wall != null and _break_wall(delta):
			pass   # golpeando la pared que le corta el paso
		elif data.has("shoot") and _ranged_ai(delta, to_player, dist):
			pass   # se para y dispara (o se queda quieto en su torre)
		elif data.get("static", false):
			_face(to_player)
		elif _nav_detour(speed, delta):
			pass   # dentro del pabellón: por puertas y escalera (o no llega: estás arriba)
		elif dist > stat("attack_range", 1.4):
			move = to_player.normalized() * speed
		elif _attack_cd <= 0.0:
			_attack()
		if _wall == null:
			_face(to_player)
	elif behavior() == "passive" and (dist < stat("flee_range", 6.0) * (_player.sight_factor() if _player and _player.has_method("sight_factor") else 1.0) or dist < heard * 0.7 or (provoked > 0.0 and dist < 14.0)):
		move = -to_player.normalized() * speed
		_face(move)
	else:
		_wander_timer -= delta
		if _wander_timer <= 0.0:
			_wander_timer = randf_range(2.0, 5.0)
			_wander_target = home + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
		var d := _wander_target - global_position
		d.y = 0.0
		if d.length() > 0.5:
			move = d.normalized() * speed * 0.35
			_face(d)
	if _special_move != Vector3.INF:
		move = _special_move
	if data.get("static", false):   # vigía en lo alto de una torre: no se mueve de su sitio
		move = Vector3.ZERO
	else:
		move = _steer(move, delta)
		velocity = move
		move_and_slide()
		position.y = _floor_y()
		_check_stuck(move, delta)
		if data.get("climb", false) and move.length() > 0.1:
			_try_climb(move)
		elif breaker and _wall == null and move.length() > 0.1:
			_find_wall()
	_t += delta
	_aim_w = move_toward(_aim_w, 1.0 if (data.has("shoot") and aware and dist < stat_shoot("range", 12.0) * 1.2) else 0.0, delta * 4.0)
	if _shot_t >= 0.0:
		_shot_t += delta / 0.3
		if _shot_t >= 1.0:
			_shot_t = -1.0
	_animate(delta, move, dist)


func _animate(delta: float, move: Vector3, dist: float) -> void:
	if _model and data.has("human"):
		var hs := move.length()
		_walk_amount = move_toward(_walk_amount, clampf(hs / 2.5, 0.0, 1.0), delta * 5.0)
		_walk_phase += delta * hs / 1.3 * PI
		_attack_t = maxf(_attack_t - delta / 0.45, 0.0)
		if (dist < 40.0 and _anim_now(dist)) or _attack_t > 0.0:
			_model.animate_walk(_walk_phase, _walk_amount, 1.0 if hs > 3.0 else 0.0)
			_model.animate_idle(_t, 1.0 - _walk_amount)
			if _attack_t > 0.0 and not data.has("shoot"):
				_model.animate_swing(1.0 - _attack_t)
			elif _aim_w > 0.0:
				_model.animate_aim(_aim_w, _shot_t, -1.0)
	elif _model:
		var sp := move.length()
		_walk_amount = move_toward(_walk_amount, 1.0 if sp > 0.2 else 0.0, delta * 5.0)
		_walk_phase += delta * (3.0 + sp * 2.2)
		_attack_t = maxf(_attack_t - delta / 0.4, 0.0)
		if (dist < 32.0 and _anim_now(dist)) or _attack_t > 0.0:   # lejos de la cámara no hace falta animar (y a medias, poco)
			Infected.pose(_model, _walk_phase, _walk_amount, 1.0 - _attack_t if _attack_t > 0.0 else 0.0, _special_pose(), _anim_seed)


# ------------------------------------------------------------------ esquivar paredes y no quedarse atascado
var _steer_t := 0.0
var _steer_ang := 0.0
var _steer_side := 1.0
var _stuck_t := 0.0
var _follow_t := 0.0
var _follow_dir := Vector3.ZERO


## Si lo que tiene delante es una pared, un mueble o una valla que no va a romper, tuerce hacia el primer lado libre
## (mira cada 0,2 s con un rayo a la altura de la cintura). Atascado de verdad: bordea la pared un rato.
func _steer(move: Vector3, delta: float) -> Vector3:
	if move.length() < 0.1 or _climb >= 0.0 or not is_inside_tree():
		return move
	if _follow_t > 0.0:
		_follow_t -= delta
		if not _blocked_dir(_follow_dir):
			return _follow_dir * move.length()
		_follow_t = 0.0
	_steer_t -= delta
	if _steer_t <= 0.0:
		_steer_t = 0.2
		_steer_ang = 0.0
		var dir := Vector3(move.x, 0, move.z).normalized()
		if _blocked_dir(dir):
			# primero todo el abanico por el lado por el que ya iba (si no, se queda dudando entre los dos)
			for sgn in [_steer_side, -_steer_side]:
				for a in [0.55, 1.1, 1.65, 2.2, 2.8]:
					if not _blocked_dir(dir.rotated(Vector3.UP, a * sgn)):
						_steer_ang = a * sgn
						_steer_side = sgn
						break
				if _steer_ang != 0.0:
					break
	return move.rotated(Vector3.UP, _steer_ang) if _steer_ang != 0.0 else move


## ¿Hay algo que le corta el paso en esa dirección (a menos de 1,3 m)? Lo que va a romper (rompedores) o saltar
## (trepadores) no cuenta, ni otras criaturas ni el jugador.
func _blocked_dir(dir: Vector3) -> bool:
	var from := global_position + Vector3(0, 0.6, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 1.3, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var col: Object = hit["collider"]
	if not (col is StaticBody3D) or col.get("style") == "ventana":   # a las ventanas van a saltarlas
		return false
	if (col as Node).is_in_group("structure"):
		if data.get("climb", false):   # el trepador la salta
			return false
		if breaker and float(col.get("hp") if col.get("hp") != null else 0.0) > 0.0:   # el rompedor la tira
			return false
	return true


## Quiere andar pero apenas se mueve durante 0,7 s: bordea la pared hacia un lado (y la próxima vez, hacia el otro).
func _check_stuck(move: Vector3, delta: float) -> void:
	if move.length() < 0.5 or _wall != null or _climb >= 0.0 or _follow_t > 0.0:
		_stuck_t = maxf(_stuck_t - delta * 2.0, 0.0)
		return
	var real := get_real_velocity()
	real.y = 0.0
	if real.length() < move.length() * 0.3:
		_stuck_t += delta
	else:
		_stuck_t = maxf(_stuck_t - delta * 2.0, 0.0)
	if _stuck_t > 0.7:
		_stuck_t = 0.0
		_steer_side = -_steer_side
		var dir := Vector3(move.x, 0, move.z).normalized()
		_follow_dir = dir.rotated(Vector3.UP, PI / 2.0 * _steer_side)
		if _blocked_dir(_follow_dir):
			_follow_dir = -_follow_dir
			_steer_side = -_steer_side
		_follow_t = 1.3


## Trepador: si una pared, puerta o valla del refugio le corta el paso, salta por encima en vez de romperla.
func _try_climb(move: Vector3) -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i).get_collider() as Node
		if col and col.is_in_group("structure") and str(col.get("kind")) != "foundation":
			var dir := move.normalized()
			_climb_from = global_position
			_climb_to = global_position + dir * float(DB.bal("climb_distance", 2.6))
			_climb_to.y = 0.0
			_climb = 0.0
			_climb_mask = collision_mask
			collision_mask = 0
			_face(dir)
			SFX.play_at("grunido", global_position, -6.0, 0.3)
			var w := get_tree().get_first_node_in_group("world")
			if w and w.get("hud") and w.hud.tutorial:
				w.hud.tutorial.tip("sistema:trepador")
			return


## Saltar por una ventana baja sin tapiar (motín del penal): un arco corto por encima del antepecho, sin choque.
func vault(to: Vector3) -> void:
	if _climb >= 0.0:
		return
	_climb_from = global_position
	_climb_to = Vector3(to.x, global_position.y, to.z)
	_climb = 0.0
	_climb_h = 1.0
	_climb_len = 0.8
	_climb_mask = collision_mask
	collision_mask = 0
	_face(_climb_to - global_position)


func _update_climb(delta: float) -> void:
	if _climb < 0.0:
		return
	_climb = minf(_climb + delta / (_climb_len if _climb_len > 0.0 else stat("climb_time", 1.1)), 1.0)
	var t := _climb
	var p := _climb_from.lerp(_climb_to, smoothstep(0.0, 1.0, t))
	p.y = _climb_from.y + sin(t * PI) * (_climb_h if _climb_h > 0.0 else float(DB.bal("climb_height", 2.4)))
	global_position = p
	if _model:
		Infected.pose(_model, _t * 6.0, 1.0, 0.6, 1.0, _anim_seed)   # brazos arriba, agarrándose
	_t += delta
	if _climb >= 1.0:
		_climb = -1.0
		global_position.y = _climb_from.y if _climb_h > 0.0 else 0.0
		_climb_h = -1.0
		_climb_len = -1.0
		collision_mask = _climb_mask
		reset_physics_interpolation()


func _is_boss_kind() -> bool:
	return kind in DB.achievements.get("bosses", []) or kind == "capitan_ahogado"


func climbing() -> bool:
	return _climb >= 0.0


## Guardián del reactor: las barras de combustible que siguen enteras a menos de `rods` m le curan (y se ve el chorro de luz).
func _update_rods(delta: float) -> void:
	_rod_t -= delta
	if _rod_t > 0.0:
		return
	_rod_t = 0.5
	var near: Array = []
	for r in get_tree().get_nodes_in_group("reactor_rod"):
		if r.alive() and r.global_position.distance_to(global_position) < stat("rods", 18.0):
			near.append(r)
	if not near.is_empty() and hp < stat("health", 1000):
		hp = minf(hp + stat("health", 1000) * stat("rod_heal", 0.02) * near.size() * 0.5, stat("health", 1000))
		_bar_time = maxf(_bar_time, 1.0)
	while _rod_beams.size() < near.size():
		var b := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.06
		cm.bottom_radius = 0.06
		cm.height = 1.0
		cm.radial_segments = 6
		b.mesh = cm
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.albedo_color = Color(0.6, 1.0, 0.55, 0.55)
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		b.material_override = mt
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.top_level = true
		add_child(b)
		_rod_beams.append(b)
	for k in _rod_beams.size():
		var b: MeshInstance3D = _rod_beams[k]
		b.visible = k < near.size()
		if b.visible:
			var a: Vector3 = (near[k] as Node3D).global_position + Vector3(0, 1.6, 0)
			var c: Vector3 = global_position + Vector3(0, 2.0, 0)
			var up := (c - a).normalized()
			var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
			b.global_transform = Transform3D(Basis(side, up * a.distance_to(c), side.cross(up)), (a + c) / 2.0)


## Asalto: ¿se ha topado con una pieza del refugio? La toma como objetivo.
func _find_wall() -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i).get_collider() as Node
		if col and col.is_in_group("structure") and str(col.get("kind")) != "foundation" and float(col.get("hp")) > 0.0:
			_wall = col
			_wall_cd = 1.0
			return


## Golpea la pared que le corta el paso. Cada segundo mira si ya te ve (puerta abierta, pared rota): entonces la deja.
func _break_wall(delta: float) -> bool:
	if not is_instance_valid(_wall) or _wall.is_queued_for_deletion() or float(_wall.hp) <= 0.0:
		_wall = null
		return false
	_wall_cd -= delta
	var tgt: Node3D = _target if _target != null and is_instance_valid(_target) else _player
	if _wall_cd <= 0.0:
		_wall_cd = 1.0
		if tgt and has_line_to(tgt):
			_wall = null
			return false
	var to_w := _wall.global_position - global_position
	to_w.y = 0.0
	# distancia a la pieza a lo ancho (las paredes miden 2 m): si se ha separado, se vuelve a acercar
	var along: Vector3 = _wall.global_basis.x.normalized()
	var half_w := 0.9   # paneles de 2 m; la verja del penal y las barricadas llevan su anchura
	if _wall.get("width") != null:
		half_w = maxf(float(_wall.get("width")) / 2.0 - 0.3, 0.3)
	var off := to_w - along * clampf(to_w.dot(along), -half_w, half_w)
	_face(off)
	if off.length() > stat("attack_range", 1.4) + 0.35:
		_special_move = off.normalized() * stat("speed", 2.3)   # se mueve con el resto (y anda)
	elif _attack_cd <= 0.0:
		_attack_cd = stat("attack_interval", 1.2)
		_attack_t = 1.0
		_wall.take_hit(stat("attack_damage", 8) * float(DB.bal("raid_wall_mult", 2.0)) * float(data.get("wall_mult", 1.0)), self)
	return true


func stat_shoot(key: String, fallback: float) -> float:
	return float(data.get("shoot", {}).get(key, fallback))


## Tirador: a tiro y viéndote, se para y dispara cada poco; si no, se acerca. Muy cerca, culatazo.
func _ranged_ai(delta: float, to_t: Vector3, dist: float) -> bool:
	_shoot_cd = maxf(_shoot_cd - delta, 0.0)
	_los_cd -= delta
	if dist > stat_shoot("range", 12.0) or dist < 1.6:
		return false
	var tgt: Node3D = _target if _target != null and is_instance_valid(_target) else _player
	if tgt == null:
		return false
	if _los_cd <= 0.0:
		_los_cd = 0.5
		_los = has_line_to(tgt)
	if not _los:
		return data.get("static", false)   # en la torre no se baja: espera a verte
	_face(to_t)
	if _shoot_cd <= 0.0:
		_shoot_cd = stat_shoot("interval", 1.5) * randf_range(0.85, 1.2)
		fire_at(tgt)
	return true


## ¿Hay una pared (cuerpo estático) entre él y `t`? Árboles, rocas, empalizadas y casas tapan.
func has_line_to(t: Node3D) -> bool:
	var from := global_position + Vector3(0, 1.45, 0)
	var to := t.global_position + Vector3(0, 1.1, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | RouteBuilder.SHOT_LAYER)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return true
	var col: Object = hit.get("collider")
	return col == t or not (col is StaticBody3D)


## Dispara a `t` (el jugador, un aliado o un arquero de las torres): acierta según la distancia; la bala se ve.
func fire_at(t: Node3D, muzzle := Vector3(0, 1.45, 0)) -> void:
	var from := global_position + muzzle
	var to := t.global_position + Vector3(0, 1.15, 0)
	var d := from.distance_to(to)
	var acc := stat_shoot("acc", 0.7) * clampf(1.25 - d / maxf(stat_shoot("range", 12.0), 1.0) * 0.6, 0.35, 1.0)
	if t == _player and _player.get("crouching") == true:
		acc *= 0.75
	var dmg := stat_shoot("damage", 8.0)
	_shot_t = 0.0
	SFX.play_at(str(data.get("shoot", {}).get("sound", "disparo")), global_position, -4.0 if t == _player else -8.0, 0.1)
	if randf() < acc:
		if t == _player:
			if GS.invulnerable <= 0.0 and not GS.dead:
				GS.hit(dmg)
				if _player.has_method("hurt_flash"):
					_player.hurt_flash()
		elif t.has_method("take_hit"):
			t.take_hit(dmg, self)
	else:
		to += Vector3(randf_range(-1.2, 1.2), randf_range(-0.4, 0.8), randf_range(-1.2, 1.2))
	var w := get_tree().get_first_node_in_group("world")
	if w and w.has_method("_shot_line"):
		var ln: Node3D = w._shot_line(from, to, false)
		if ln:
			get_tree().create_timer(0.06).timeout.connect(ln.queue_free)


## El jugador, o un aliado: el que tenga como presa mientras el jugador no se le acerque mucho, o
## el aliado vivo más cercano si está bastante más cerca que el jugador.
func _choose_target() -> Node3D:
	if behavior() != "aggressive" and provoked <= 0.0:
		return _player
	var pd := INF
	if _player and not GS.dead:
		pd = global_position.distance_to(_player.global_position)
	if prey != null and (not is_instance_valid(prey) or not prey.is_inside_tree() or not prey.alive()):
		prey = null
	if prey != null and pd > 4.0:
		return prey
	var best: Node3D = _player if pd < INF else null
	var bd := pd * 0.8
	for a in get_tree().get_nodes_in_group("ally") + get_tree().get_nodes_in_group("coop_target"):
		if not a.alive():
			continue
		var d := global_position.distance_to(a.global_position)
		if d < bd and d < stat("aggro_range", 9.0) * 1.3:
			bd = d
			best = a
	return best


func _attack(mult := 1.0) -> void:
	_attack_cd = stat("attack_interval", 1.2)
	_attack_t = 1.0
	if _target != null and is_instance_valid(_target) and _target != _player and _target.has_method("take_hit"):
		_target.take_hit(stat("attack_damage", 8) * mult, self)
		return
	if GS.invulnerable > 0.0:    # lo has esquivado
		return
	GS.hit(stat("attack_damage", 8) * mult)
	if data.has("poison"):
		GS.poison_for(stat("poison", 5.0))
	if data.has("rad_hit"):   # mutantes: cada golpe es una dosis de radiación (el traje la frena)
		GS.rad = minf(GS.rad + stat("rad_hit", 3.0) * (1.0 - GS.rad_protection()), 100.0)
	if _player and _player.has_method("hurt_flash"):
		_player.hurt_flash()
	if data.has("knockback") and _player and _player.has_method("push"):
		var away: Vector3 = _player.global_position - global_position
		away.y = 0.0
		_player.push(away.normalized() * stat("knockback", 6.0))
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3(1.1, 1.15, 1.1), 0.08)
	tw.tween_property(_visual, "scale", Vector3.ONE, 0.15)


var _special_move := Vector3.INF
var _special_total := 1.0


func _special_pose() -> float:
	if _special <= 0.0:
		return 0.0
	return clampf(1.0 - _special / _special_total, 0.0, 1.0) if kind == "coloso" else 1.0


func _start_special(seconds: float) -> void:
	_special = seconds
	_special_total = seconds


## Habilidades propias. Devuelve true si este fotograma ya está decidido.
func _special_ai(delta: float, to_player: Vector3, dist: float) -> bool:
	_special_move = Vector3.INF
	var dir := to_player.normalized()
	# --- Gritona: no ataca, mantiene la distancia y grita
	if data.has("scream_radius"):
		_face(to_player)
		if _special <= 0.0 and _special_cd <= 0.0:
			_start_special(1.3)
			_special_cd = stat("scream_cd", 9.0)
			_scream()
		_special = maxf(_special - delta, 0.0)
		if _special > 0.0:
			_special_move = Vector3.ZERO
		elif dist < stat("keep_away", 6.0):
			_special_move = -dir * stat("speed", 3.0)
			_face(-to_player)
		else:
			_special_move = Vector3.ZERO
		return true
	# --- Acechador: salto con daño doble
	if data.has("pounce_range"):
		if _special > 0.0:
			_special = maxf(_special - delta, 0.0)
			_special_move = dir * stat("speed", 3.6) * 3.4
			if not _pounce_hit and dist <= stat("attack_range", 1.3) + 0.4:
				_pounce_hit = true
				_special = 0.0
				_attack(stat("pounce_mult", 2.0))
			return true
		if _special_cd <= 0.0 and dist > 2.2 and dist < stat("pounce_range", 5.5):
			_start_special(0.5)
			_special_cd = stat("pounce_cd", 5.0)
			_pounce_hit = false
			_face(to_player)
			SFX.play_at("grunido", global_position, -2.0, 0.25)
			return true
		return false
	# --- Coloso: pisotón cerca y rocas a distancia
	if data.get("boss", false):
		_bar_time = maxf(_bar_time, 1.0)
		if _special > 0.0:
			_special = maxf(_special - delta, 0.0)
			_special_move = Vector3.ZERO
			if _special <= 0.0:
				if str(get_meta("doing", "")) == "stomp":
					_stomp_land(dist)
				else:
					_throw_rock()
			return true
		if _special_cd <= 0.0 and dist < stat("stomp_radius", 4.0):
			set_meta("doing", "stomp")
			_start_special(0.9)
			_special_cd = stat("stomp_cd", 7.0)
			var ring := HazardScript.new()
			ring.mode = "stomp"
			ring.radius = stat("stomp_radius", 4.0)
			ring.duration = 0.9
			get_parent().add_child(ring)
			ring.global_position = global_position
			return true
		if _throw_cd <= 0.0 and dist > stat("throw_min", 7.0) and dist < stat("throw_max", 16.0):
			set_meta("doing", "throw")
			_start_special(0.6)
			_throw_cd = stat("throw_cd", 6.0)
			_face(to_player)
			return true
		return false
	return false


## Una vez cada SHRIEK_EVERY s para todas las gritonas juntas (en el motín hay varias: sonaba sin parar).
static var _last_shriek := -1000.0
const SHRIEK_EVERY := 14.0


func _scream() -> void:
	# el aviso: un chillido de mujer (y el texto), una sola vez aunque griten varias; las demás llaman igual en silencio
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_shriek >= SHRIEK_EVERY:
		_last_shriek = now
		SFX.play_at("chillido", global_position, 0.0, 0.06)
		GS.message.emit("¡Una gritona está llamando a los infectados!")
	var r := stat("scream_radius", 22.0)
	for c in get_tree().get_nodes_in_group("enemy"):
		if c != self and c.has_method("call_to") and c.global_position.distance_to(global_position) <= r:
			c.call_to(12.0)


func _stomp_land(dist: float) -> void:
	SFX.play_at("pisoton", global_position)
	if _player and _player.get("shake") != null:
		_player.shake = 0.5
	if dist <= stat("stomp_radius", 4.0) and GS.invulnerable <= 0.0:
		GS.hit(stat("stomp_damage", 25))
		if _player.has_method("hurt_flash"):
			_player.hurt_flash()
		if _player.has_method("push"):
			var away: Vector3 = _player.global_position - global_position
			away.y = 0.0
			_player.push(away.normalized() * 9.0)


func _throw_rock() -> void:
	if _player == null:
		return
	SFX.play_at("lanzar", global_position)
	var h := HazardScript.new()
	h.mode = "rock"
	h.damage = stat("throw_damage", 18)
	h.from = global_position + Vector3(0, 3.2, 0)
	h.to = Vector3(_player.global_position.x, 0.0, _player.global_position.z)
	get_parent().add_child(h)


## Solo ve lo que tiene delante (unos 140°); por detrás solo te oye.
func _in_front(to_player: Vector3, dist: float) -> bool:
	if dist < 1.0:
		return true
	var r := _visual.rotation.y
	var fwd := Vector3(-sin(r), 0.0, -cos(r))
	return fwd.dot(to_player / dist) > 0.3


func _face(dir: Vector3) -> void:
	if dir.length() < 0.01:
		return
	_visual.rotation.y = atan2(-dir.x, -dir.z)


func roll_loot(rng: RandomNumberGenerator) -> Array:
	var loot: Array = []
	var table: Dictionary = data.get("loot", {})
	for id in table:
		var r: Array = table[id]
		var q := rng.randi_range(int(r[0]), int(r[1]))
		if q > 0:
			loot.append(GS.make_item(str(id), q))
	return loot


## Al morir: cae al suelo, se queda un momento y se hunde; luego desaparece (y vuelve con revive()).
func start_dying(free_after := false) -> void:
	_free_after_death = free_after
	_dying = 0.0
	hp = minf(hp, 0.0)
	if free_after:   # ya no cuenta como de la noche ni de la horda mientras cae
		for g in ["night_spawn", "horde", "enemy"]:
			if is_in_group(g):
				remove_from_group(g)
	_layer_alive = collision_layer if collision_layer != 0 else _layer_alive
	collision_layer = 0   # ya no estorba ni se puede golpear
	if _visual:
		_visual.position = Vector3.ZERO
		_visual.rotation = Vector3(0, _visual.rotation.y, 0)


func dying() -> bool:
	return _dying >= 0.0


func _update_dying(delta: float) -> void:
	_dying += delta
	var t := _dying
	if _model:
		_model.animate_walk(0.0, 0.0)
		_model.pose("Hit_Knockback", minf(t, DEATH_FALL) / DEATH_FALL * _model.clip_length("Hit_Knockback"), 1.0, [], false)
	elif _visual:   # animales: se caen de lado
		var f := clampf(t / 0.45, 0.0, 1.0)
		_visual.rotation.z = lerpf(0.0, PI * 0.5, f * f)
		_visual.position.y = 0.12 * stat("size", 1.0) * f
	if t > DEATH_FALL + DEATH_HOLD and _visual:
		_visual.position.y -= delta * 0.9   # se hunde
	if t > DEATH_FALL + DEATH_HOLD + DEATH_SINK:
		_dying = -1.0
		visible = false
		if _visual:
			_visual.position = Vector3.ZERO
			_visual.rotation = Vector3(0, _visual.rotation.y, 0)
		if _free_after_death:
			queue_free()
		else:
			process_mode = Node.PROCESS_MODE_DISABLED


func revive() -> void:
	_dying = -1.0
	collision_layer = _layer_alive
	hp = stat("health", 10)
	_special = 0.0
	_called = 0.0
	aware = false
	provoked = 0.0
	_bar_time = 0.0
	provoked = 0.0
	global_position = home
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT


# ------------------------------------------------------------ sensación de golpe

## Número de daño que sube y se desvanece (dorado y más grande si es crítico).
func _show_damage(dmg: float, crit: bool, blocked := false) -> void:
	if not bool(SFX.settings.get("damage_numbers", true)):
		return
	var l := Label3D.new()
	l.text = "%d" % roundi(dmg)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 72 if crit else 52
	l.pixel_size = 0.01
	l.outline_size = 14
	l.modulate = Color("f6c94e") if crit else (Color("9aa3ab") if blocked else Color("fff4e2"))
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.position = Vector3(randf_range(-0.2, 0.2), _top() + 0.3, 0.0)
	add_child(l)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.0, 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.chain().tween_callback(l.queue_free)


## Destello blanco breve sobre todo el cuerpo.
func _flash() -> void:
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.albedo_color = Color(1, 1, 1, 0.55)
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if _meshes.is_empty():
		_collect_meshes(_visual)
	for m in _meshes:
		m.material_overlay = _flash_mat
	get_tree().create_timer(0.09).timeout.connect(func():
		for m in _meshes:
			if is_instance_valid(m):
				m.material_overlay = null)


func _collect_meshes(n: Node) -> void:
	if n is MeshInstance3D:
		_meshes.append(n)
	for c in n.get_children():
		_collect_meshes(c)


func _top() -> float:
	if Infected.has(kind):
		return Infected.top(kind)
	if data.has("human"):
		return 1.95 * float(data["human"].get("scale", 1.0))
	return 0.7 if behavior() == "passive" else 1.95


## Da la alarma: los infectados cercanos que la oigan también te buscan.
func _alert_others() -> void:
	var r := stat("alert_radius", 0.0)
	if r <= 0.0:
		return
	for c in get_tree().get_nodes_in_group("enemy"):
		if c != self and c.visible and not c.aware and c.global_position.distance_to(global_position) <= r:
			c.aware = true
			c._lost = 0.0


## Barra de vida sobre la cabeza: aparece unos segundos al recibir un golpe.
func _update_bar(delta: float) -> void:
	_bar_time = maxf(_bar_time - delta, 0.0)
	if _bar_time <= 0.0:
		if _bar:
			_bar.visible = false
		return
	if _bar == null:
		_bar = Node3D.new()
		add_child(_bar)
		var bg := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.9, 0.12)
		bg.mesh = q
		bg.material_override = _bar_mat(Color(0, 0, 0, 0.7))
		_bar.add_child(bg)
		_bar_fill = MeshInstance3D.new()
		var q2 := QuadMesh.new()
		q2.size = Vector2(0.84, 0.07)
		_bar_fill.mesh = q2
		_bar_fill.material_override = _bar_mat(Color("d9443c"))
		_bar_fill.position.z = 0.002
		_bar.add_child(_bar_fill)
	_bar.visible = true
	_bar.position = Vector3(0, _top() + 0.35, 0)
	var cam := get_viewport().get_camera_3d()
	if cam:
		_bar.global_basis = cam.global_basis
	var f := clampf(hp / stat("health", 10), 0.0, 1.0)
	_bar_fill.scale.x = maxf(f, 0.001)
	_bar_fill.position.x = -0.42 * (1.0 - f)


func _bar_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = 2
	return m
