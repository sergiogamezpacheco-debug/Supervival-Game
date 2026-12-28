extends CharacterBody3D
## Jugador: se mueve con el joystick (o WASD en PC) y ejecuta la acción
## contextual mientras se mantiene pulsado el botón de acción.

var move_input := Vector2.ZERO   # lo rellena el HUD (joystick)
var action_held := false          # lo rellena el HUD (botón de acción)
var target: Node3D = null         # objetivo más cercano (lo calcula el mundo)
var floor_y := 0.0                # altura del suelo (sube sobre los cimientos)

var _action_cd := 0.0
var _visual: CharacterModel
var _hand: Node3D
var _walk_phase := 0.0
var _walk_amount := 0.0
var _run_amount := 0.0
var _vel := Vector3.ZERO
var _swing_t := -1.0
var _swing_kind := ""   # "axe"/"pickaxe": talar o picar (animate_chop); "" = golpe normal
var _idle_t := 0.0
var _hand_item := ""
var running := false
var terrain_mult := 1.0   # agua de las marismas: frena (lo pone el mundo)
var crouching := false            # agachado: lento, silencioso y con golpe crítico por sorpresa
var shake := 0.0                  # sacudida de cámara al recibir un golpe (la lee el mundo)
var _crouch_amount := 0.0
var dodging := 0.0                # segundos que quedan de esquiva
var _dodge_dir := Vector3.ZERO
var _dodge_cd := 0.0
var _step_phase := 0.0
var _push := Vector3.ZERO          # empujón recibido (golpe del hinchado)
var _noise_pulse := 0.0           # ruido puntual (golpear, talar) que se apaga en un segundo
var training := 0.0               # segundos de entrenamiento en el gimnasio (animación)
var _exhausted := false
var _rest := 0.0
var reload_t := 0.0                # segundos que quedan de recargar el arma
var _reload_len := 0.0
var _shot_t := -1.0                # 0..1 del retroceso del último disparo
var scene_t := 0.0                 # escena corta: el personaje se queda quieto haciendo scene_clip (no se mueve)
var scene_clip := ""
var _vault_t := -1.0               # saltando una ventana (0..1; -1 = no)
var _vault_from := Vector3.ZERO
var _vault_to := Vector3.ZERO
var _vault_mask := 0
const VAULT_TIME := 0.9
var grab_held := false            # botón de la mano (con arma): coger o abrir sin soltar el arma
var gesture_t := 0.0               # gesto corto de cintura arriba (comer, abrir, fabricar): no te para
var gesture_len := 0.0
var gesture_clip := ""
var scene_len := 0.0
var _say: Label3D
var _say_t := 0.0
var draw_t := 0.0                  # arco: segundos tensando (dispara al llegar a "draw"; soltar antes no hace nada)
var _aim := 0.0                    # cuánto apunta (arma a distancia con enemigo a tiro)
var _aim_hold := 0.0               # tras disparar sigue apuntando un rato (no baja el arma de golpe)
const AIM_HOLD := 1.1
# Ruidos de la recarga por tipo de arma ("reload_sfx" en items.json): [parte de la recarga 0..1, sonido]
const RELOAD_SEQ := {
	"pistola": [[0.0, "rc_pist_fuera"], [0.5, "rc_pist_dentro"], [0.8, "rc_pist_corredera"]],
	"subfusil": [[0.0, "rc_pist_fuera"], [0.48, "rc_fus_dentro"], [0.78, "rc_sub_cerrojo"]],
	"fusil": [[0.0, "rc_fus_fuera"], [0.5, "rc_fus_dentro"], [0.78, "rc_fus_maneta"]],
	"revolver": [[0.0, "rc_rev_abre"], [0.3, "rc_rev_bala"], [0.4, "rc_rev_bala"], [0.5, "rc_rev_bala"], [0.6, "rc_rev_bala"], [0.84, "rc_rev_cierra"]],
	"bomba": [[0.0, "rc_esc_cartucho"], [0.18, "rc_esc_cartucho"], [0.36, "rc_esc_cartucho"], [0.54, "rc_esc_cartucho"], [0.78, "rc_esc_bomba"]],
	"basculante": [[0.0, "rc_bas_abre"], [0.42, "rc_bas_cartucho"], [0.6, "rc_bas_cartucho"], [0.84, "rc_bas_cierra"]],
	"cerrojo": [[0.0, "rc_cer_abre"], [0.28, "rc_cer_bala"], [0.4, "rc_cer_bala"], [0.52, "rc_cer_bala"], [0.64, "rc_cer_bala"], [0.82, "rc_cer_cierra"]],
	"ballesta": [[0.0, "rc_bal_tensa"], [0.82, "rc_bal_virote"]],
}
var _reload_sfx: Array = []        # lo que queda por sonar de la recarga en curso
var net_shots := 0                 # contadores para que los de la sala vean tus gestos (Coop.my_state → Companion)
var net_swing := 0
var net_gesture := 0
var net_scene := 0
const AIM_READY := 0.8             # el primer disparo sale cuando el arma ya está arriba
var _no_ammo_msg := 0.0


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_to_group("player")
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.6
	shape.shape = cap
	shape.position.y = 0.8
	add_child(shape)
	_visual = CharacterModel.new(GS.look, GS.physique, GS.outfit)
	_visual.tint = GS.outfit_tints()
	add_child(_visual)
	_hand = _visual.hand
	GS.inventory_changed.connect(_refresh_hand)
	GS.look_changed.connect(refresh_look)
	_refresh_hand()


func _physics_process(delta: float) -> void:
	GS.mark(GS.STEP_PLAYER)
	if GS.dead:
		velocity = Vector3.ZERO
		_dead_t += delta   # cae al suelo (clip de muerte de la librería) y se queda tumbado
		_visual.animate_walk(0.0, 0.0)
		_visual.pose("Death01", minf(_dead_t, 1.4) / 1.4 * CharacterModel.clip_length("Death01") * 0.97, 1.0, [], false)
		return
	if GS.downed:   # motín del penal: tumbado en el suelo y quieto hasta que te levanten (no hay gesto de gatear)
		_dead_t += delta
		velocity = Vector3.ZERO
		_visual.animate_walk(0.0, 0.0)
		_visual.pose("Death01", minf(_dead_t, 1.0) / 1.0 * CharacterModel.clip_length("Death01") * 0.9, 1.0, [], false)
		move_and_slide()
		return
	_dead_t = 0.0
	var dir := move_input
	var kb := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	if kb != Vector2.ZERO:
		dir = kb.normalized()
	if training > 0.0:
		dir = Vector2.ZERO
		training = maxf(training - delta, 0.0)
	if scene_t > 0.0:
		dir = Vector2.ZERO
		scene_t = maxf(scene_t - delta, 0.0)
	if _say_t > 0.0:
		_say_t -= delta
		if _say_t <= 0.0 and _say:
			_say.visible = false
	_update_stamina(dir, delta)
	_refresh_hand()
	_noise_pulse = maxf(_noise_pulse - delta * 9.0, 0.0)
	shake = maxf(shake - delta, 0.0)
	var speed := float(DB.bal("player_speed", 4.5)) * GS.speed_factor() * terrain_mult
	var riding := GS.horse_mounted()
	if riding:
		# a caballo: corre el caballo (no gasta tu aguante); a fondo, al galope
		speed = float(DB.bal("player_speed", 4.5)) * terrain_mult * GS.horse_speed_mult(running)
	elif running:
		speed *= float(DB.bal("run_mult", 1.5))
	if crouching and not riding:
		speed *= float(DB.bal("crouch_speed", 0.55))
	# Acelera y frena con suavidad (sin tirones aunque el dedo tiemble en el joystick)
	var want := Vector3(dir.x, 0.0, dir.y) * speed
	var acc := float(DB.bal("player_accel", 14.0)) * maxf(speed, 1.0) * 0.35
	if want.length() < 0.01:
		acc *= 3.0   # al soltar el joystick frena enseguida
	_vel = _vel.move_toward(want, acc * delta)
	velocity = _vel
	velocity += _push
	_push = _push.move_toward(Vector3.ZERO, delta * 22.0)
	_dodge_cd = maxf(_dodge_cd - delta, 0.0)
	if dodging > 0.0:
		dodging = maxf(dodging - delta, 0.0)
		velocity = _dodge_dir * float(DB.bal("player_speed", 4.5)) * float(DB.bal("dodge_speed", 3.2))
		_visual.rotation.x = -0.5 * sin(PI * dodging / float(DB.bal("dodge_time", 0.32)))
	else:
		_visual.rotation.x = 0.0
	move_and_slide()
	position.y = floor_y
	if _vault_t >= 0.0:
		_update_vault(delta)
	if aim_facing():   # apuntando: mira al objetivo aunque ande (de lado o hacia atrás)
		_face(target.global_position - global_position)
	elif dir.length() > 0.1:
		_face(Vector3(dir.x, 0.0, dir.y))

	# Animación de andar y correr: el paso avanza según la velocidad real (sin patinar)
	var hspeed := Vector2(_vel.x, _vel.z).length()
	var moving := hspeed > 0.25
	_walk_amount = move_toward(_walk_amount, clampf(hspeed / 2.0, 0.0, 1.0) if moving else 0.0, delta * 5.0)
	_run_amount = move_toward(_run_amount, 1.0 if running and moving else 0.0, delta * 4.0)
	if moving and floori(_walk_phase / PI) != floori(_step_phase / PI) and not crouching and not riding:
		SFX.play("paso", -8.0 if not running else -9.0, 0.15)
	_step_phase = _walk_phase
	if moving:
		# zancada de ~1,3 m andando y ~1,8 m corriendo por medio ciclo
		_walk_phase += delta * hspeed / lerpf(1.3, 1.8, _run_amount) * PI
	_visual.animate_walk(_walk_phase, _walk_amount, _run_amount)
	_crouch_amount = move_toward(_crouch_amount, 1.0 if crouching else 0.0, delta * 6.0)
	_visual.animate_crouch(_crouch_amount)
	_idle_t += delta
	_visual.animate_idle(_idle_t, (1.0 - _walk_amount) * (1.0 - _crouch_amount))
	if riding:
		# sentado en la silla, subido al lomo del caballo
		_visual.animate_ride(absf(sin(_walk_phase)) * _walk_amount)
		_visual.position.y = HorseModel.BACK_H - _visual.hip_height() + 0.1 + absf(sin(_walk_phase * 2.0)) * 0.04 * _walk_amount
	elif _visual.position.y != 0.0:
		_visual.position.y = 0.0
	if training > 0.0:
		_visual.animate_swing(fmod(training, 0.75) / 0.75)
	if scene_t > 0.0:
		var el := scene_len - scene_t
		var sw := minf(minf(el / 0.35, scene_t / 0.4), 1.0)
		if scene_clip == "escuchar":   # mira a un lado y a otro, buscando de dónde vienen los gritos
			_visual.animate_idle(_idle_t, 1.0)
			var hd: Node3D = _visual.j.get("head")
			var sp: Node3D = _visual.j.get("spine")
			if hd and sp:
				hd.rotate_object_local(Vector3.UP, sin(el * 1.8) * 0.75 * sw)
				hd.rotate_object_local(Vector3.RIGHT, 0.12 * sw)
				sp.rotate_object_local(Vector3.UP, sin(el * 1.8 - 0.4) * 0.3 * sw)
		else:
			_visual.pose(scene_clip, el, sw, [], false)
	if gesture_t > 0.0 and scene_t <= 0.0:
		gesture_t -= delta
		var gel := gesture_len - gesture_t
		var gw := minf(minf(gel / 0.25, gesture_t / 0.3), 1.0)
		_visual.pose(gesture_clip, gel, maxf(gw, 0.0), CharacterModel.UPPER, false)
	var bow_len := draw_len()
	if _aim > 0.01 and GS.hand_ranged():
		var rl := 1.0 - reload_t / maxf(_reload_len, 0.01) if reload_t > 0.0 else -1.0
		if bow_len > 0.0:
			_visual.animate_bow(_aim, draw_t / bow_len, _shot_t)
			var nk = WeaponModels.nock_global(_hand, _visual.bow_pull(draw_t / bow_len, _shot_t))
			if nk is Vector3:
				_visual.reach_left(nk, _aim)
		else:
			_visual.animate_aim(_aim, _shot_t, rl)
	if bow_len > 0.0:   # la cuerda va a la mano que tensa; la flecha se ve montada si hay
		WeaponModels.set_draw(_hand, draw_t / bow_len, GS.mag() > 0 and _aim > 0.3, _visual.draw_hand_pos())
	if _swing_t >= 0.0:
		# lo que dura el gesto (solo visual): picar y talar llevan carga y son algo más lentos
		_swing_t += delta / (0.45 if _swing_kind == "" else 0.9 if _swing_kind == "pick_ground" else 0.6 if _swing_kind.begins_with("pick_") else 0.55)
		if _swing_t >= 1.0:
			_swing_t = -1.0
			_grip(0.0)
		elif _swing_kind.begins_with("pick_"):
			_visual.animate_pickup(_swing_t, _swing_kind.trim_prefix("pick_"))
		elif _swing_kind != "":
			_visual.animate_chop(_swing_t, _swing_kind)
			_grip(CharacterModel.chop_grip(_swing_t))
		else:
			_visual.animate_swing(_swing_t, _swing_clip)
	if _hit_t > 0.0:   # golpe recibido: sacudida de cintura para arriba
		_hit_t = maxf(_hit_t - delta, 0.0)
		var hk := 1.0 - _hit_t / HIT_LEN
		_visual.pose(_hit_clip, hk * CharacterModel.clip_length(_hit_clip) * 0.75, sin(hk * PI), CharacterModel.UPPER, false)

	_action_cd = maxf(_action_cd - delta, 0.0)
	_no_ammo_msg = maxf(_no_ammo_msg - delta, 0.0)
	var acting := action_held or Input.is_key_pressed(KEY_SPACE)
	var wg := get_tree().get_first_node_in_group("world") if grab_held else null
	if grab_held and wg and wg.hand_target != null and is_instance_valid(wg.hand_target):
		target = wg.hand_target   # la mano: lo que hay cerca, aunque lleves la pistola
		acting = true
	else:
		_update_ranged(delta, acting)
	if not grab_held and GS.hand_ranged() and (reload_t > 0.0 or (target != null and is_instance_valid(target) and target.is_in_group("creature"))):
		pass   # el arma a distancia va aparte (_update_ranged)
	elif acting and target != null and is_instance_valid(target) and _action_cd <= 0.0:
		_face(target.global_position - global_position)
		var w := get_tree().get_first_node_in_group("world")
		var kind := ""   # herramienta que pide el recurso (hacha o pico)
		if target.is_in_group("resource"):
			kind = str(target.data.get("tool", ""))
			if kind != "" and GS.best_tool(kind) < 0:
				kind = ""
			if str(target.data.get("tool", "")) == "" or kind == "":
				# a mano: se agacha a cogerlo (o lo coge a la altura de la cintura, como las bayas)
				kind = "pick_" + str(target.data.get("pick", "ground"))
		if GS.hand_throws() and target.is_in_group("creature") and w != null:
			w.throw_at(target)   # molotov: se lanza, no se golpea
		elif target.is_in_group("resource") and target.has_method("missing_tool") and target.missing_tool():
			# sin hacha o pico: solo el aviso, sin gesto ni herramienta en la mano
			target.interact(self)
			_action_cd = 1.2
			return
		else:
			target.interact(self)
		if target.is_in_group("resource") or target.is_in_group("creature"):
			GS.exercise("fuerza", float(DB.bal("fitness_hit_gain", 0.0006)))
			make_noise(float(DB.bal("noise_hit", 9.0)) * (0.6 if crouching else 1.0))
		if not (target.is_in_group("structure") and target.get("kind") == "door"):
			_swing(kind)   # abrir una puerta no lleva gesto de golpe
		_action_cd = float(DB.bal("action_interval", 0.6))
		if target.is_in_group("creature"):   # armas lentas (hacha de guerra) o rápidas (cuchillo)
			_action_cd *= float(GS.hand_data().get("speed", 1.0)) if GS.hand != null else 1.0


## Arma a distancia: apunta a la criatura a tiro (o a la que hayas tocado), dispara mientras mantienes
## pulsado (sin objetivo, hacia delante) y recarga sola cuando se vacía el cargador; tocando el arma
## (hud.reload_chip) recarga cuando quieras.
func _update_ranged(delta: float, acting: bool) -> void:
	var aiming := false
	if reload_t > 0.0:
		reload_t = maxf(reload_t - delta, 0.0)
		_reload_sounds()
		if reload_t <= 0.0:
			var w := get_tree().get_first_node_in_group("world")
			if w and str(GS.hand_data().get("eject", "")) == "reload":
				w.drop_spent()
			GS.reload_hand()
	elif GS.hand_ranged():
		var has_enemy := target != null and is_instance_valid(target) and target.is_in_group("creature")
		aiming = has_enemy and acting   # solo se apunta mientras disparas (antes subía el arma con tener a alguien cerca)
		var bow_len := draw_len()
		var drawing := false
		if acting and _action_cd <= 0.0:
			if GS.mag() <= 0:
				if GS.can_reload():
					start_reload()
				elif _no_ammo_msg <= 0.0:
					GS.message.emit("Sin munición: %s" % DB.item_name(GS.ammo_id()))
					SFX.play("error", -6.0)
					_no_ammo_msg = 2.0
			elif bow_len > 0.0 and (has_enemy or target == null):
				# arco: se tensa mientras mantienes pulsado (a tope se queda tenso) y la flecha sale al soltar
				if draw_t <= 0.0:
					SFX.play("tensar", -8.0)
				drawing = true
				draw_t = minf(draw_t + delta, bow_len)
				if has_enemy:
					_face(target.global_position - global_position)
				aiming = true
			elif has_enemy or target == null:
				aiming = true
				if has_enemy:
					_face(target.global_position - global_position)
				if _aim >= AIM_READY or _aim_hold > 0.0:
					_fire(has_enemy)
		if not drawing:
			if bow_len > 0.0 and draw_t >= bow_len and not acting and GS.mag() > 0:
				_fire(has_enemy)   # soltar con el arco a tope: dispara
			draw_t = 0.0   # soltar antes de tiempo (o un toque rápido): la flecha no sale
		if draw_t > 0.0:
			aiming = true
	else:
		draw_t = 0.0
	_aim_hold = maxf(_aim_hold - delta, 0.0)
	_aim = move_toward(_aim, 1.0 if aiming or reload_t > 0.0 or _shot_t >= 0.0 or _aim_hold > 0.0 else 0.0, delta * 7.0)
	if _shot_t >= 0.0:
		_shot_t += delta / 0.25
		if _shot_t >= 1.0:
			_shot_t = -1.0


## Dispara el arma de la mano: con objetivo, a él; sin objetivo, hacia donde miras.
## Con arma a distancia, apuntando (o justo después de disparar) a una criatura viva: el cuerpo la mira.
func aim_facing() -> bool:
	if not GS.hand_ranged() or (_aim_hold <= 0.0 and _aim < 0.05):
		return false
	return target != null and is_instance_valid(target) and target.is_in_group("creature") and float(target.get("hp")) > 0.0


func _fire(has_enemy: bool) -> void:
	if has_enemy:
		_face(target.global_position - global_position)
	var w := get_tree().get_first_node_in_group("world")
	var r: String = (w.shoot(target) if has_enemy else w.shoot(null, facing())) if w else "no"
	if r == "":
		_shot_t = 0.0
		net_shots += 1
		_aim_hold = AIM_HOLD
		_action_cd = float(GS.hand_data().get("rate", 0.5))
		GS.event("acción: disparo")
		if GS.hand_ranged() and GS.mag() <= 0 and GS.can_reload():
			start_reload()   # cargador vacío: recarga sola
	elif r == "jam":
		_action_cd = float(DB.bal("jam_time", 1.2))


## Escena corta: se queda quieto `seconds` haciendo `clip` (una animación de la librería o "escuchar").
const HIT_LEN := 0.4
const SWINGS := ["Sword_Regular_A", "Sword_Regular_B", "Sword_Regular_C"]
const PUNCHES := ["Punch_Jab", "Punch_Cross"]
var _hit_t := 0.0
var _hit_clip := "Hit_Chest"
var _dead_t := 0.0
var _combo := 0
var _swing_clip := "Sword_Attack"


## Saltar por una ventana (motín del penal): se agarra al antepecho, pasa las piernas por encima y cae al otro lado.
func vault(to: Vector3) -> void:
	if _vault_t >= 0.0:
		return
	_vault_from = global_position
	_vault_to = Vector3(to.x, global_position.y, to.z)
	_vault_t = 0.0
	_vault_mask = collision_mask
	collision_mask = 0
	_face(_vault_to - _vault_from)
	play_scene("ClimbUp_1m", VAULT_TIME)
	SFX.play("paso", -4.0, 0.2)


func vaulting() -> bool:
	return _vault_t >= 0.0


func _update_vault(delta: float) -> void:
	if _vault_t < 0.0:
		return
	_vault_t = minf(_vault_t + delta / VAULT_TIME, 1.0)
	var p := _vault_from.lerp(_vault_to, smoothstep(0.0, 1.0, _vault_t))
	p.y = _vault_from.y + sin(_vault_t * PI) * 0.95
	global_position = p
	if _vault_t >= 1.0:
		_vault_t = -1.0
		global_position.y = _vault_from.y
		collision_mask = _vault_mask
		reset_physics_interpolation()


func play_scene(clip: String, seconds: float) -> void:
	scene_clip = clip
	scene_len = seconds
	scene_t = seconds
	net_scene += 1
	_vel = Vector3.ZERO


## Gesto de cintura arriba que no para al personaje (comer, beber, vendarse, abrir un cofre, fabricar).
func gesture(clip: String, seconds: float) -> void:
	gesture_clip = clip
	gesture_len = seconds
	gesture_t = seconds
	net_gesture += 1


## Bocadillo con lo que dice el personaje (encima de la cabeza).
func say(text: String, seconds := 3.5) -> void:
	if _say == null:
		_say = Label3D.new()
		_say.name = "Dice"
		_say.position = Vector3(0, 2.45, 0)
		_say.font_size = 42
		_say.pixel_size = 0.009
		_say.width = 900.0
		_say.autowrap_mode = TextServer.AUTOWRAP_WORD
		_say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_say.no_depth_test = true
		_say.modulate = Color("fff4d6")
		_say.outline_size = 10
		_say.outline_modulate = Color(0.1, 0.08, 0.05, 0.9)
		add_child(_say)
	_say.text = "«%s»" % text
	_say.visible = true
	_say_t = seconds


func saying() -> String:
	return _say.text if _say and _say.visible else ""


## Segundos que hay que tensar el arma en la mano ("draw": arcos); 0 = dispara al pulsar.
func draw_len() -> float:
	return float(GS.hand_data().get("draw", 0.0)) if GS.hand_ranged() else 0.0


## 0..1 de lo tensado (-1 si no se está tensando): el HUD lo pinta en rojo en el botón.
func draw_progress() -> float:
	var l := draw_len()
	return draw_t / l if l > 0.0 and draw_t > 0.0 else -1.0


## Devuelve "" si empieza a recargar, o el motivo ("lleno", "sin munición", "recargando").
func start_reload() -> String:
	if reload_t > 0.0:
		return "recargando"
	if not GS.hand_ranged():
		return "sin arma"
	if GS.mag() >= GS.mag_size():
		return "lleno"
	if not GS.can_reload():
		return "sin munición"
	_reload_len = float(GS.hand_data().get("reload", 1.5)) * GS.skill_mult("reload_time")
	if _reload_len <= 0.0:   # arcos: la flecha se coloca al momento
		GS.reload_hand()
		return ""
	reload_t = _reload_len
	_reload_sfx = (RELOAD_SEQ.get(str(GS.hand_data().get("reload_sfx", "pistola")), RELOAD_SEQ["pistola"]) as Array).duplicate()
	_reload_sounds()
	return ""


## Suelta los ruidos de la recarga cuando les toca (con recargas más rápidas por habilidad, van más juntos).
func _reload_sounds() -> void:
	var p := 1.0 - reload_t / maxf(_reload_len, 0.01)
	while not _reload_sfx.is_empty() and (p >= float(_reload_sfx[0][0]) or reload_t <= 0.0):
		SFX.play(str(_reload_sfx[0][1]), -3.0)
		_reload_sfx.pop_front()


## 0..1 de la recarga en curso (-1 si no recarga).
func reload_progress() -> float:
	return 1.0 - reload_t / maxf(_reload_len, 0.01) if reload_t > 0.0 else -1.0


## Correr: joystick a fondo (o Shift). Gasta aguante; la resistencia lo alarga
## y correr con la mochila cargada es lo que más la entrena.
func _update_stamina(dir: Vector2, delta: float) -> void:
	if GS.horse_mounted():
		# a caballo: el aguante se recupera; correr es galopar
		running = dir.length() >= float(DB.bal("run_threshold", 0.92))
		GS.stamina = minf(GS.stamina + float(DB.bal("stamina_regen", 12.0)) * delta * 0.5, GS.max_stamina())
		return
	# Para empezar a correr hay que llevar el joystick casi a fondo; para dejar de correr,
	# soltarlo algo más (así no salta entre andar y correr con el dedo en el límite)
	var limit := float(DB.bal("run_release", 0.8)) if running else float(DB.bal("run_threshold", 0.92))
	var wants := not crouching and (dir.length() >= limit or (dir.length() > 0.1 and Input.is_key_pressed(KEY_SHIFT)))
	var mx := GS.max_stamina()
	if GS.stamina <= 0.0:
		_exhausted = true
	elif _exhausted and GS.stamina >= mx * 0.25:
		_exhausted = false
	# Con sobrecarga se puede correr (más lento y gastando mucha más energía) y andar también cansa
	var over := GS.overloaded()
	running = wants and not _exhausted
	if running:
		GS.stamina = maxf(GS.stamina - GS.stamina_drain() * delta, 0.0)
		GS.exercise("resistencia", float(DB.bal("fitness_run_gain", 0.00025)) * delta * (0.4 + minf(GS.load_ratio(), 1.0)))
		_rest = 0.0
	elif over and dir.length() > 0.1:
		var extra := minf(GS.load_ratio() - 1.0, 1.0) + 0.3
		GS.stamina = maxf(GS.stamina - float(DB.bal("overload_walk_drain", 3.0)) * extra * delta, 0.0)
		_rest = 0.0
	else:
		_rest += delta
		if _rest >= float(DB.bal("stamina_regen_delay", 0.8)):
			GS.stamina = minf(GS.stamina + float(DB.bal("stamina_regen", 18.0)) * (1.0 + float(GS.physique["resistencia"]) * 0.5) * delta, mx)


## Esquivar: un salto rápido hacia donde te mueves (o hacia donde miras) durante
## el que no recibes golpes. Gasta energía.
func dodge() -> bool:
	var cost := float(DB.bal("dodge_cost", 22))
	if GS.dead or dodging > 0.0 or _dodge_cd > 0.0 or training > 0.0 or GS.horse_mounted():
		return false
	if GS.stamina < cost:
		GS.message.emit("Sin energía para esquivar")
		SFX.play("error", -6.0)
		return false
	GS.stamina -= cost
	_rest = 0.0
	var d := Vector3(move_input.x, 0.0, move_input.y)
	_dodge_dir = d.normalized() if d.length() > 0.2 else facing()
	dodging = float(DB.bal("dodge_time", 0.32))
	_dodge_cd = float(DB.bal("dodge_cooldown", 0.9))
	GS.invulnerable = dodging + 0.08
	set_crouch(false)
	make_noise(float(DB.bal("noise_walk", 7.0)))
	SFX.play("esquivar")
	return true


## Empujón (m/s) que se apaga en un instante.
func push(v: Vector3) -> void:
	_push = v


# ------------------------------------------------------------ sigilo

func set_crouch(on: bool) -> void:
	if on and GS.horse_mounted():
		return   # a caballo no se agacha
	crouching = on
	if on:
		running = false


## Radio (m) en el que las criaturas oyen al superviviente.
func noise_radius() -> float:
	var moving := velocity.length() > 0.3
	var r: float
	if crouching:
		r = float(DB.bal("noise_crouch_move", 2.5)) if moving else float(DB.bal("noise_crouch", 1.5))
	elif running:
		r = float(DB.bal("noise_run", 13.0))
	elif moving:
		r = float(DB.bal("noise_walk", 7.0))
	else:
		r = float(DB.bal("noise_idle", 3.0))
	return maxf(r, _noise_pulse)


func make_noise(radius: float) -> void:
	if GS.storming():
		radius *= float(DB.bal("storm_noise", 0.7))   # los truenos tapan el ruido
	_noise_pulse = maxf(_noise_pulse, radius)


## Cuánto ven las criaturas: agachado y con lluvia se te ve menos.
func sight_factor() -> float:
	var f := 1.0
	if crouching:
		f *= float(DB.bal("crouch_sight", 0.45))
	if GS.raining():
		f *= float(DB.bal("rain_sight", 0.75))
	return f


## Animación de entrenar en el gimnasio.
func start_training(seconds: float) -> void:
	training = seconds


## Dirección hacia la que mira el jugador.
func facing() -> Vector3:
	var r := _visual.rotation.y
	return Vector3(-sin(r), 0.0, -cos(r))


func _face(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	_visual.rotation.y = atan2(-dir.x, -dir.z)


func _swing(kind := "") -> void:
	_swing_t = 0.0
	_swing_kind = kind
	net_swing += 1
	if kind == "":   # combo: cada golpe distinto (puños sin arma; con arma, los tres tajos de la librería 2)
		_combo += 1
		var armed: bool = GS.hand is Dictionary and str(GS.hand.get("id", "")) != ""
		var set: Array = SWINGS if armed else PUNCHES
		_swing_clip = str(set[_combo % set.size()])
	GS.event("acción: %s" % (kind if kind != "" else "golpe"))


## Agarre de la herramienta en la mano (0 = llevarla, 1 = golpeando con ella).
func _grip(w: float) -> void:
	for c in _hand.get_children():
		CharacterModel.grip_tool(c, w)


## Qué usa el botón de acción ahora mismo:
## {"icon": id de objeto o icono de interfaz, "item": objeto (para su estado) o null}.
## Junto a un pino o una roca, el hacha o el pico del inventario (si no lo llevas, su icono
## en gris: sin herramienta no se puede); con un cofre o una estación, la mano; si no, el
## arma equipada o el puño.
func action_info() -> Dictionary:
	var t := target
	if GS.hand != null:   # con arma: lo que se recoge va a la mano (abajo); se ve la herramienta que se usará
		var w := get_tree().get_first_node_in_group("world")
		var ht = w.get("hand_target") if w else null
		if ht != null and is_instance_valid(ht) and ht.is_in_group("resource") and (t == null or not is_instance_valid(t) or not t.is_in_group("creature")):
			t = ht
	if t != null and is_instance_valid(t) and t.is_in_group("resource"):
		var need := str(t.data.get("tool", ""))
		if need != "":
			var i := GS.best_tool(need)
			if i >= 0:
				return {"icon": str(GS.slots[i]["id"]), "item": GS.slots[i], "ui": false}
			return {"icon": "hacha_piedra" if need == "axe" else "pico_piedra", "item": null, "ui": false, "missing": true}
		return {"icon": "mano", "item": null, "ui": true}
	elif t != null and is_instance_valid(t) and not t.is_in_group("creature"):
		return {"icon": t.action_icon() if t.has_method("action_icon") else "mano", "item": null, "ui": true}
	if GS.hand != null:
		return {"icon": str(GS.hand["id"]), "item": GS.hand, "ui": false}
	return {"icon": "puno", "item": null, "ui": true}


func _refresh_hand() -> void:
	var info := action_info()
	var id := str(info["icon"])
	if info["ui"] or info.get("missing", false):   # sin herramienta que usar: se ve el arma equipada (o nada)
		id = "" if GS.hand == null else str(GS.hand["id"])
	var mods: Dictionary = GS.hand.get("mods", {}) if GS.hand != null and str(GS.hand["id"]) == id else {}
	var key := id + ("|" + str(mods.values()) if not mods.is_empty() else "")
	if key == _hand_item:
		return
	_hand_item = key
	for c in _hand.get_children():
		c.queue_free()
	var tool := Builder.tool_mesh(id, mods)
	tool.rotation_degrees.x = -80.0
	_hand.add_child(tool)


## El aspecto ha cambiado (creación de personaje, ropa nueva, físico).
func refresh_look() -> void:
	_visual.look = GS.look.duplicate()
	_visual.physique = GS.physique.duplicate()
	_visual.outfit = GS.outfit.duplicate()
	_visual.tint = GS.outfit_tints()
	_visual.rebuild()
	_hand = _visual.hand
	_hand_item = "-"
	_refresh_hand()


func hurt_flash() -> void:
	shake = 0.25
	SFX.vibrate(60)
	SFX.play("dano")
	_hit_t = HIT_LEN   # sacudida (antes se aplastaba el cuerpo)
	_hit_clip = "Hit_Head" if randf() < 0.35 else "Hit_Chest"


## Lo que ven los de la sala de lo que haces (apuntar, disparar, golpes, gestos, escenas, agacharte, recargar).
func net_anim() -> Dictionary:
	var d := {}
	if _aim > 0.05 and GS.hand_ranged():
		d["am"] = snappedf(_aim, 0.1)
	if net_shots > 0:
		d["sh"] = net_shots
	if _swing_t >= 0.0:
		d["sw"] = [net_swing, _swing_kind, _swing_clip]
	if gesture_t > 0.0:
		d["ge"] = [net_gesture, gesture_clip, snappedf(gesture_len, 0.05), snappedf(gesture_len - gesture_t, 0.05)]
	if scene_t > 0.0:
		d["sc"] = [net_scene, scene_clip, snappedf(scene_len, 0.05), snappedf(scene_len - scene_t, 0.05)]
	if crouching:
		d["cr"] = 1
	if reload_t > 0.0:
		d["rl"] = snappedf(1.0 - reload_t / maxf(_reload_len, 0.01), 0.05)
	return d
