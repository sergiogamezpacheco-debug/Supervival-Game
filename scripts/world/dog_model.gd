class_name DogModel
extends Node3D
## Perro low poly hecho por código (tipo pastor mestizo): tronco, cuello, cabeza con hocico y orejas, cola y cuatro
## patas con su articulación. Mira a -Z como el superviviente. Lleva pañuelo rojo si es tuyo (`collar`).
## `animate(fase, cantidad)` = paso/carrera; `animate_idle(t)` = respira y mueve la cola;
## `pose_down(t)` = tumbado de lado (herido); `pose_dig(t)` = escarbando; `pose_bark(t)` = ladrando.

const COATS := [
	[Color("8a5a2b"), Color("e3cfa8")],   # canela con pecho claro
	[Color("2e2a27"), Color("b08a5a")],   # negro y fuego
	[Color("c9b48f"), Color("f0e6d2")],   # arena
	[Color("6d6a66"), Color("d9d4cc")],   # gris
]

var coat := 0
var collar := true
var auto_idle := false        # en el retrato de la ventana: se anima solo
var legs: Array = []          # [cadera, rodilla] delante izq, delante der, detrás izq, detrás der
var _body: Node3D
var _head: Node3D
var _tail: Node3D
var _jaw: Node3D
var _rig: Node3D             # todo el perro (para tumbarlo sin mover el nodo, que puede ir escalado en el retrato)
var _t := 0.0


func _init(p_coat := 0, p_collar := true) -> void:
	coat = posmod(p_coat, COATS.size())
	collar = p_collar


func _ready() -> void:
	var col: Color = COATS[coat][0]
	var light: Color = COATS[coat][1]
	_rig = Node3D.new()
	add_child(_rig)
	_body = Node3D.new()
	_rig.add_child(_body)
	_body.add_child(_p(Builder.box(Vector3(0.28, 0.27, 0.62)), col, Vector3(0, 0.5, 0.02)))
	_body.add_child(_p(Builder.box(Vector3(0.26, 0.25, 0.2)), light, Vector3(0, 0.49, -0.3)))         # pecho
	_body.add_child(_p(Builder.box(Vector3(0.22, 0.1, 0.48)), light.darkened(0.08), Vector3(0, 0.38, 0.03)))   # vientre
	_body.add_child(_p(Builder.box(Vector3(0.29, 0.06, 0.5)), col.darkened(0.25), Vector3(0, 0.645, 0.05)))   # lomo oscuro
	# cuello y cabeza
	var neck := Node3D.new()
	neck.position = Vector3(0, 0.58, -0.32)
	neck.rotation.x = -0.75
	_body.add_child(neck)
	neck.add_child(_p(Builder.box(Vector3(0.17, 0.24, 0.17)), col, Vector3(0, 0.1, 0)))
	if collar:
		neck.add_child(_p(Builder.box(Vector3(0.2, 0.07, 0.2)), Color("b8322a"), Vector3(0, 0.02, 0)))
		neck.add_child(_p(Builder.box(Vector3(0.12, 0.12, 0.04)), Color("b8322a"), Vector3(0, -0.05, -0.1)))
	_head = Node3D.new()
	_head.position = Vector3(0, 0.25, -0.02)
	_head.rotation.x = 0.75
	neck.add_child(_head)
	_head.add_child(_p(Builder.box(Vector3(0.2, 0.18, 0.2)), col, Vector3(0, 0.02, 0)))
	_head.add_child(_p(Builder.box(Vector3(0.12, 0.1, 0.16)), light, Vector3(0, -0.02, -0.16)))    # hocico
	_head.add_child(_p(Builder.box(Vector3(0.06, 0.05, 0.04)), Color("15110e"), Vector3(0, 0.02, -0.245)))   # trufa
	_jaw = Node3D.new()
	_jaw.position = Vector3(0, -0.06, -0.08)
	_head.add_child(_jaw)
	_jaw.add_child(_p(Builder.box(Vector3(0.1, 0.035, 0.14)), light.darkened(0.1), Vector3(0, -0.01, -0.07)))
	for x in [-0.065, 0.065]:
		var ear := _p(Builder.box(Vector3(0.06, 0.13, 0.04)), col.darkened(0.15), Vector3(x, 0.15, 0.03))
		ear.rotation.z = -0.25 if x < 0 else 0.25
		_head.add_child(ear)
		_head.add_child(_p(Builder.box(Vector3(0.03, 0.03, 0.02)), Color("120e0b"), Vector3(x * 0.9, 0.05, -0.1)))   # ojos
	# cola
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.6, 0.32)
	_tail.rotation.x = -0.9
	_body.add_child(_tail)
	_tail.add_child(_p(Builder.box(Vector3(0.06, 0.3, 0.06)), col, Vector3(0, 0.14, 0)))
	_tail.add_child(_p(Builder.box(Vector3(0.065, 0.08, 0.065)), light, Vector3(0, 0.3, 0)))
	# patas
	for spec in [[-0.09, -0.24], [0.09, -0.24], [-0.09, 0.24], [0.09, 0.24]]:
		var hip := Node3D.new()
		hip.position = Vector3(float(spec[0]), 0.42, float(spec[1]))
		_rig.add_child(hip)
		hip.add_child(_p(Builder.box(Vector3(0.08, 0.22, 0.1)), col.darkened(0.04), Vector3(0, -0.09, 0)))
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.2, 0)
		hip.add_child(knee)
		knee.add_child(_p(Builder.box(Vector3(0.06, 0.2, 0.06)), light.darkened(0.05), Vector3(0, -0.1, 0)))
		knee.add_child(_p(Builder.box(Vector3(0.07, 0.04, 0.09)), light.darkened(0.2), Vector3(0, -0.2, -0.015)))
		legs.append([hip, knee])


func _p(mesh: Mesh, c: Color, pos: Vector3) -> MeshInstance3D:
	return Builder.part(mesh, c, pos)


func _process(delta: float) -> void:
	if auto_idle:
		_t += delta
		animate(0.0, 0.0)
		animate_idle(_t)


func animate(phase: float, amount: float) -> void:
	if legs.size() < 4:
		return
	_rig.rotation.z = 0.0
	_rig.position.y = 0.0
	var offs := [0.0, PI, PI, 0.0] if amount < 0.7 else [0.0, 0.6, PI, PI + 0.6]   # trote / galope
	for i in 4:
		var s := sin(phase + float(offs[i]))
		legs[i][0].rotation.x = s * 0.7 * amount
		legs[i][1].rotation.x = maxf(0.0, -cos(phase + float(offs[i]))) * 0.9 * amount * (-1.0 if i < 2 else 0.7)
	_body.position.y = absf(sin(phase)) * 0.04 * amount
	_body.rotation.x = 0.0
	_head.rotation.x = 0.75 + sin(phase * 2.0) * 0.05 * amount
	_jaw.rotation.x = 0.0
	if _tail:
		_tail.rotation.z = sin(phase * 2.0) * 0.3 * amount


func animate_idle(t: float) -> void:
	if _tail:
		_tail.rotation.z = sin(t * 7.0) * 0.45   # mueve la cola
	_body.scale.y = 1.0 + sin(t * 2.4) * 0.015


## Tumbado de lado, respirando despacio (herido).
func pose_down(t: float) -> void:
	for i in 4:
		legs[i][0].rotation.x = (0.5 if i < 2 else -0.4)
		legs[i][1].rotation.x = 0.0
	_rig.rotation.z = PI / 2.0 * 0.92
	_rig.position.y = 0.17
	_body.scale.y = 1.0 + sin(t * 1.2) * 0.03
	_head.rotation.x = 1.2
	if _tail:
		_tail.rotation.z = 0.0


## Escarbando: patas delanteras alternas y cabeza abajo.
func pose_dig(t: float) -> void:
	_rig.rotation.z = 0.0
	_rig.position.y = 0.0
	_body.rotation.x = 0.18
	_head.rotation.x = 1.3
	for i in 4:
		legs[i][0].rotation.x = (sin(t * 18.0 + (PI if i == 1 else 0.0)) * 0.7 - 0.4) if i < 2 else 0.25
		legs[i][1].rotation.x = -0.5 if i < 2 else 0.0
	if _tail:
		_tail.rotation.z = sin(t * 9.0) * 0.5


## Ladrando: cabeza arriba y boca que se abre.
func pose_bark(t: float) -> void:
	_head.rotation.x = 0.35
	_jaw.rotation.x = absf(sin(t * 18.0)) * 0.5
