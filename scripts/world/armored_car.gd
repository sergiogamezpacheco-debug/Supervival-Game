class_name ArmoredCar
extends "res://scripts/world/creature.gd"
## Coche blindado de los Chatarreros ("coche_blindado" en creatures.json, "vehicle": true). Llega conduciendo hasta
## `goal`, suelta a su tripulación (`crew`, la pone el mundo) y su tirador dispara desde la torreta: primero a los
## vigías de las torres (Npc grupo "archer"), a ti si te acercas o si ya no quedan. Las flechas no le hacen nada
## (los arqueros no le apuntan); de frente las chapas paran la mitad. Al morir el mundo deja sus restos
## (contenedor "restos_blindado"); el que lleva banderín (`carries_map`) tiene el trozo III del mapa.
## En los asaltos al refugio (`rams`) va hacia tu casa y embiste las paredes: golpe ("ram_damage"), marcha atrás y otra
## vez, hasta abrir hueco; la tripulación baja en el primer choque. Ahí su tirador solo dispara si te ve.

signal arrived_at(car: Node3D)

var goal := Vector3.ZERO
var arrived := false
var carries_map := false
var crew: Array = []          # [[tipo, cuántos]] que bajan al llegar
var _turret: Node3D
var _gunner: CharacterModel
var rams := false             # asalto: embiste las paredes del refugio
var _ram_back := 0.0          # segundos de marcha atrás tras un choque
var _ram_cd := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_to_group("interactable")
	add_to_group("creature")
	add_to_group("enemy")
	add_to_group("vehicle")
	hp = float(data.get("health", 600))
	aware = true
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(2.3, 2.0, 4.8)
	shape.shape = b
	shape.position.y = 1.0
	add_child(shape)
	_visual = VehicleModels.armored_car(false, carries_map)
	add_child(_visual)
	_turret = _visual.get_node("Torreta")
	_gunner = _turret.get_meta("gunner") if _turret.has_meta("gunner") else null
	var to := goal - global_position
	if to.length() > 0.1:
		_visual.rotation.y = atan2(-to.x, -to.z)


func _top() -> float:
	return 3.0


func action_label() -> String:
	return "Atacar"


## A golpes se le hace poco (son chapas) y no se le empuja.
func interact(_by: Node3D) -> void:
	if hp <= 0.0:
		return
	GS.wear_hand()
	take_damage(GS.hand_damage() * float(data.get("melee_mult", 0.6)), false, true)


func _physics_process(delta: float) -> void:
	GS.step = GS.STEP_CREATURES
	if hp <= 0.0:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_update_bar(delta)
	_shoot_cd = maxf(_shoot_cd - delta, 0.0)
	_t += delta
	_ram_cd = maxf(_ram_cd - delta, 0.0)
	if not arrived and _ram_back > 0.0:
		_ram_back -= delta
		velocity = _visual.global_basis.z.normalized() * 2.6   # marcha atrás para coger carrerilla
		move_and_slide()
		position.y = 0.0
	elif not arrived:
		var to := goal - global_position
		to.y = 0.0
		if to.length() < 0.8:
			arrived = true
			velocity = Vector3.ZERO
			arrived_at.emit(self)
		else:
			var dir := to.normalized()
			_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 2.5, 0.0, 1.0))
			velocity = dir * stat("speed", 4.0)
			move_and_slide()
			position.y = 0.0
			if rams and _ram():
				pass
			elif get_slide_collision_count() > 0 and get_real_velocity().length() < 0.3:
				arrived = true   # se ha topado con algo: se queda ahí
				arrived_at.emit(self)
	var t := _pick_target()
	_aim_w = move_toward(_aim_w, 1.0 if t else 0.0, delta * 3.0)
	if t:
		var tt := t.global_position - _turret.global_position
		_turret.rotation.y = lerp_angle(_turret.rotation.y, atan2(-tt.x, -tt.z) - _visual.rotation.y, clampf(delta * 5.0, 0.0, 1.0))
		if _shoot_cd <= 0.0:
			_shoot_cd = stat_shoot("interval", 1.0) * randf_range(0.85, 1.2)
			if not rams or has_line_to(t):   # en el refugio las paredes te tapan
				fire_at(t, _turret.global_position - global_position + Vector3(0, 0.5, 0))
	if _shot_t >= 0.0:
		_shot_t += delta / 0.3
		if _shot_t >= 1.0:
			_shot_t = -1.0
	if _gunner:
		_gunner.animate_walk(0.0, 0.0)
		_gunner.animate_idle(_t, 1.0)
		_gunner.animate_aim(_aim_w, _shot_t, -1.0)


## Asalto: si ha chocado con una pieza del refugio, la embiste. Devuelve si era una pieza.
func _ram() -> bool:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i).get_collider() as Node
		if col == null or not col.is_in_group("structure") or str(col.get("kind")) == "foundation":
			continue
		if _ram_cd <= 0.0:
			_ram_cd = float(data.get("ram_cd", 2.4))
			_ram_back = float(data.get("ram_back", 0.9))
			SFX.play_at("reventar", global_position, -2.0, 0.1)
			col.take_hit(float(data.get("ram_damage", 250)), self)
			var tw := create_tween()
			tw.tween_property(_visual, "rotation:x", -0.06, 0.08)
			tw.tween_property(_visual, "rotation:x", 0.0, 0.25)
			arrived_at.emit(self)   # la tripulación baja en el primer choque (el mundo lo hace una vez)
		return true
	return false


## A quién dispara la torreta: a ti si estás cerca; si no, al vigía vivo más cercano a tiro; si no hay, a ti o a tus escoltas.
func _pick_target() -> Node3D:
	var rng_ := stat_shoot("range", 28.0)
	var pd := INF
	if _player and not GS.dead:
		pd = global_position.distance_to(_player.global_position)
	if pd < float(data.get("player_first", 14.0)):
		return _player
	var best: Node3D = null
	var bd := rng_
	for a in get_tree().get_nodes_in_group("archer"):
		if not a.alive():
			continue
		var d: float = global_position.distance_to(a.global_position)
		if d < bd:
			bd = d
			best = a
	if best:
		return best
	if pd < rng_:
		return _player
	for a in get_tree().get_nodes_in_group("ally"):
		if a.alive() and global_position.distance_to(a.global_position) < rng_:
			return a
	return null


func revive() -> void:
	pass   # los coches no vuelven
