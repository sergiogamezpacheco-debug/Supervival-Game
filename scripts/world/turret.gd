class_name Turret
extends Node3D
## Torreta casera del refugio (estación con "watch": {"turret": true}): la cabeza ("Cabeza" del modelo, sin fundir)
## gira hacia el enemigo más cercano a su alcance y le dispara un cartucho de su depósito (`station.fuel`) cada
## `interval` s. Dispara por encima de tus paredes. No le hace nada a los coches blindados, pero estos le disparan
## a ella (grupo "archer"): a 0 de vida queda rota hasta que vuelvas al refugio.

signal died(t: Node3D)

var hp := 200.0
var ammo_src: Node3D = null
var reach := 13.0
var damage := 30.0
var interval := 1.1
var head: Node3D = null       # la parte que gira (la pone station.gd)
var _cd := 0.5
var _yaw := 0.0
var _dead := false
var target: Node3D = null


func _ready() -> void:
	add_to_group("archer")
	add_to_group("turret")


func alive() -> bool:
	return not _dead


func take_hit(dmg: float, _from: Node3D = null) -> void:
	if _dead:
		return
	hp -= dmg
	if hp <= 0.0:
		hp = 0.0
		_dead = true
		SFX.play_at("reventar", global_position, -6.0)
		if head:
			var tw := create_tween()
			tw.tween_property(head, "rotation:x", -0.5, 0.3)
		died.emit(self)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_cd -= delta
	target = _find_target()
	if target == null:
		return
	var to := target.global_position - global_position
	var par_yaw: float = head.get_parent_node_3d().global_rotation.y if head and head.get_parent_node_3d() else global_rotation.y
	var want := atan2(-to.x, -to.z) - par_yaw
	_yaw = lerp_angle(_yaw, want, minf(delta * 8.0, 1.0))
	if head:
		head.rotation.y = _yaw
	if _cd > 0.0 or absf(angle_difference(_yaw, want)) > 0.25:
		return
	if ammo_src and float(ammo_src.fuel) < 1.0:
		_cd = 1.0
		return
	_cd = interval
	if ammo_src:
		ammo_src.fuel = float(ammo_src.fuel) - 1.0
	_fire(target)


## El más cercano a su alcance que no sea un coche y que se vea (las piezas del refugio no tapan).
func _find_target() -> Node3D:
	var best: Node3D = null
	var bd := reach
	for e in get_tree().get_nodes_in_group("enemy"):
		var n := e as Node3D
		if n == null or not n.visible or n.is_in_group("vehicle") or n.get("hp") == null or float(n.hp) <= 0.0:
			continue
		var d := n.global_position.distance_to(global_position)
		if d < bd and _sees(n):
			bd = d
			best = n
	return best


func muzzle() -> Vector3:
	if head:
		return head.global_position + head.global_basis.z * -0.9 + Vector3(0, 0.05, 0)
	return global_position + Vector3(0, 1.8, 0)


func _sees(n: Node3D) -> bool:
	var space := get_world_3d().direct_space_state
	var a := (head.global_position if head else global_position + Vector3(0, 1.8, 0))
	var b := n.global_position + Vector3(0, 1.1, 0)
	var excl: Array[RID] = []
	for i in 8:
		var q := PhysicsRayQueryParameters3D.create(a, b, 1)
		q.exclude = excl
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return true
		var col: Object = hit.get("collider")
		if col == n:
			return true
		if col is Node and ((col as Node).is_in_group("structure") or (col as Node).is_in_group("station") or (col as Node).is_in_group("creature") or (col as Node).is_in_group("player")):
			excl.append(hit["rid"])
			continue
		return false
	return true


func _fire(t: Node3D) -> void:
	var from := muzzle()
	var to := t.global_position + Vector3(0, 1.1, 0)
	var d := from.distance_to(to)
	SFX.play_at("disparo_escopeta", global_position, -8.0, 0.1)
	if head:
		var tw := create_tween()
		var recoil: Node3D = head.get_node_or_null("Canon")
		if recoil:
			tw.tween_property(recoil, "position:z", 0.12, 0.04)
			tw.tween_property(recoil, "position:z", 0.0, 0.18)
	# perdigones: cerca hace todo el daño; lejos, algo menos
	var dmg := damage * clampf(1.2 - d / maxf(reach, 1.0) * 0.5, 0.6, 1.0)
	if t.has_method("take_damage"):
		t.take_damage(dmg, false, false, "golpe")
	var w := get_tree().get_first_node_in_group("world")
	if w and w.has_method("_shot_line"):
		var ln: Node3D = w._shot_line(from, to, false)
		if ln:
			get_tree().create_timer(0.06).timeout.connect(ln.queue_free)
		if w.has_method("_muzzle_flash"):
			w._muzzle_flash(from)
