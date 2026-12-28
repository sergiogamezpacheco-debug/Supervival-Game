class_name CampGate
extends StaticBody3D
## Puerta del recinto de los supervivientes de la Base Centinela: cerrada mientras queden infectados en
## la base. Al tocarla dice cuántos quedan; cuando se limpia la base se abre (y queda abierta para siempre,
## `GS.cleared[mapa]`).

var map_id := ""
var is_open := false
var _leaves: Array = []      # las dos hojas de la puerta (giran al abrirse)
var _shape: CollisionShape3D
var _open_t := 1.0


func setup(p_map: String, x0: float, x1: float, z: float, open_now: bool) -> void:
	map_id = p_map
	add_to_group("interactable")
	add_to_group("camp_gate")
	var w := (x1 - x0) / 2.0
	for k in 2:
		var hinge := Node3D.new()
		hinge.position = Vector3(x0 if k == 0 else x1, 0, z)
		add_child(hinge)
		var dir := 1.0 if k == 0 else -1.0
		var leaf := Builder.part(Builder.box(Vector3(w - 0.08, 2.3, 0.08)), Color("4a5054"), Vector3(dir * w / 2.0, 1.2, 0))
		hinge.add_child(leaf)
		for b in 4:
			hinge.add_child(Builder.part(Builder.box(Vector3(0.05, 2.1, 0.1)), Color("6f767b"), Vector3(dir * (0.25 + b * (w - 0.4) / 3.0), 1.2, -0.05)))
		hinge.add_child(Builder.part(Builder.box(Vector3(w - 0.1, 0.08, 0.1)), Color("6f767b"), Vector3(dir * w / 2.0, 1.2, -0.05)))
		_leaves.append(hinge)
	# cartel: «SUPERVIVIENTES — LIMPIAD LA BASE»
	var sign_ := Label3D.new()
	sign_.text = "SUPERVIVIENTES\nNo abrimos hasta que\nno quede ni un infectado"
	sign_.font_size = 34
	sign_.pixel_size = 0.006
	sign_.modulate = Color("e8e0c8")
	sign_.outline_modulate = Color(0, 0, 0, 0.8)
	sign_.position = Vector3((x0 + x1) / 2.0, 3.1, z + 0.1)
	add_child(sign_)
	_shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(x1 - x0, 2.6, 0.4)
	_shape.shape = b
	_shape.position = Vector3((x0 + x1) / 2.0, 1.3, z)
	add_child(_shape)
	if open_now:
		open(false)


func can_interact() -> bool:
	return not is_open


func action_label() -> String:
	return "Llamar"


func display_name() -> String:
	return "Puerta de los supervivientes"


func interact(_by: Node) -> void:
	var n := remaining()
	GS.message.emit("«¡No abrimos con infectados sueltos! Quedan %d en la base.»" % n if n > 0 else "«¡Ya va, ya va!»")


## Infectados que quedan en la base (los que esperan para volver no cuentan).
func remaining() -> int:
	var n := 0
	for c in get_tree().get_nodes_in_group("creature"):
		if c.visible and c.process_mode != Node.PROCESS_MODE_DISABLED and float(c.hp) > 0.0 and c.behavior() == "aggressive":
			n += 1
	return n


func open(animate := true) -> void:
	if is_open:
		return
	is_open = true
	_shape.disabled = true
	_open_t = 0.0 if animate else 1.0
	_apply()
	if animate:
		SFX.play_at("verja", global_position)


func _process(delta: float) -> void:
	if _open_t < 1.0:
		_open_t = minf(_open_t + delta / 1.2, 1.0)
		_apply()


func _apply() -> void:
	var a := smoothstep(0.0, 1.0, _open_t) * deg_to_rad(100.0) if is_open else 0.0
	if _leaves.size() == 2:
		_leaves[0].rotation.y = a
		_leaves[1].rotation.y = -a
