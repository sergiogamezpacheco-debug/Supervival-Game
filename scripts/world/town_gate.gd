class_name TownGate
extends StaticBody3D
## Puerta de un poblado (La Atalaya, Villamuralla). Cerrada mientras el pueblo no se fíe de ti (confianza 0):
## si te acercas te avisan y, si sigues, te disparan desde las torres (lo lleva world._town_guard). Con algo de
## confianza se abre y se queda abierta.

var town := ""
var style := "madera"           # madera (troncos) | hormigon (chapa sobre un marco de acero)
var is_open := false
var center := Vector3.ZERO
var _leaves: Array = []
var _shape: CollisionShape3D
var _open_t := 1.0


func setup(p_town: String, x0: float, x1: float, z: float, p_style: String, open_now: bool) -> void:
	town = p_town
	style = p_style
	add_to_group("town_gate")
	center = Vector3((x0 + x1) / 2.0, 0, z)
	var w := (x1 - x0) / 2.0
	var col := Color("6b4a2c") if style == "madera" else Color("5d646a")
	var trim := Color("4a321f") if style == "madera" else Color("8a9298")
	for k in 2:
		var hinge := Node3D.new()
		hinge.position = Vector3(x0 if k == 0 else x1, 0, z)
		add_child(hinge)
		var dir := 1.0 if k == 0 else -1.0
		if style == "madera":
			for b in int(w / 0.36):
				hinge.add_child(Builder.part(Builder.cyl(0.17, 0.18, 2.9), col.darkened(0.06 * (b % 2)), Vector3(dir * (0.2 + b * 0.36), 1.45, 0)))
		else:
			hinge.add_child(Builder.part(Builder.box(Vector3(w - 0.06, 3.2, 0.12)), col, Vector3(dir * w / 2.0, 1.6, 0)))
			for y in [0.5, 1.6, 2.7]:
				hinge.add_child(Builder.part(Builder.box(Vector3(w - 0.1, 0.12, 0.16)), trim, Vector3(dir * w / 2.0, y, 0)))
		for y in [0.8, 2.2]:
			hinge.add_child(Builder.part(Builder.box(Vector3(w - 0.1, 0.16, 0.22)), trim, Vector3(dir * w / 2.0, y, 0.05)))
		_leaves.append(hinge)
	_shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(x1 - x0, 3.2, 0.5)
	_shape.shape = b
	_shape.position = Vector3(center.x, 1.6, z)
	add_child(_shape)
	if open_now:
		open(false)
	else:
		_apply()


func open(animate := true) -> void:
	if is_open:
		return
	is_open = true
	_shape.set_deferred("disabled", true)
	_open_t = 0.0 if animate else 1.0
	_apply()
	if animate:
		SFX.play("clic", -2.0)


func _process(delta: float) -> void:
	if _open_t < 1.0:
		_open_t = minf(_open_t + delta / 1.5, 1.0)
		_apply()


func _apply() -> void:
	var a := smoothstep(0.0, 1.0, _open_t) * 1.9 if is_open else 0.0
	if _leaves.size() == 2:
		# se abren hacia dentro (norte)
		_leaves[0].rotation.y = -a
		_leaves[1].rotation.y = a
