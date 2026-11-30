class_name HorseModel
extends Node3D
## Caballo low poly hecho por código: cuerpo, cuello, cabeza, crin, cola y cuatro patas con su
## articulación (para el paso). Mira a -Z como el superviviente. Lleva silla y alforjas si `saddle`.
## `animate(fase, cantidad)` mueve las patas al paso o al galope; `animate_idle(t)` respira y mueve la cola.

const COATS := [
	[Color("6b4226"), Color("2a1d15")],   # castaño con crin negra
	[Color("9a6430"), Color("6e3f1c")],   # alazán
	[Color("c9c2b5"), Color("8f8a80")],   # tordo
	[Color("2c2420"), Color("17120f")],   # negro
]
const BACK_H := 1.42          # altura del lomo (donde va la silla)

var coat := 0
var saddle := true
var legs: Array = []          # [pivote_cadera, pivote_rodilla] por pata: delante izq, delante der, detrás izq, detrás der
var _body: Node3D
var _neck: Node3D
var _tail: Node3D


func _init(p_coat := 0, p_saddle := true) -> void:
	coat = posmod(p_coat, COATS.size())
	saddle = p_saddle


func _ready() -> void:
	var col: Color = COATS[coat][0]
	var mane: Color = COATS[coat][1]
	_body = Node3D.new()
	add_child(_body)
	# tronco: pecho, vientre y grupa
	_body.add_child(_p(Builder.box(Vector3(0.56, 0.62, 1.25)), col, Vector3(0, 1.13, 0.02)))
	_body.add_child(_p(Builder.box(Vector3(0.5, 0.58, 0.4)), col.lightened(0.03), Vector3(0, 1.18, -0.68)))   # pecho
	_body.add_child(_p(Builder.box(Vector3(0.54, 0.6, 0.42)), col.darkened(0.03), Vector3(0, 1.16, 0.7)))     # grupa
	_body.add_child(_p(Builder.box(Vector3(0.44, 0.18, 1.1)), col.darkened(0.08), Vector3(0, 0.86, 0.02)))     # vientre
	# cuello y cabeza
	_neck = Node3D.new()
	_neck.position = Vector3(0, 1.38, -0.78)
	_neck.rotation.x = -0.62
	_body.add_child(_neck)
	_neck.add_child(_p(Builder.box(Vector3(0.3, 0.72, 0.36)), col, Vector3(0, 0.3, -0.02)))
	for k in 6:   # crin
		_neck.add_child(_p(Builder.box(Vector3(0.1, 0.14, 0.1)), mane, Vector3(0, 0.05 + k * 0.12, 0.17)))
	var head := Node3D.new()
	head.position = Vector3(0, 0.66, -0.06)
	head.rotation.x = -1.47
	_neck.add_child(head)
	head.add_child(_p(Builder.box(Vector3(0.26, 0.3, 0.32)), col, Vector3(0, 0.0, 0.0)))
	head.add_child(_p(Builder.box(Vector3(0.21, 0.42, 0.24)), col.lightened(0.02), Vector3(0, 0.3, -0.04)))      # hocico
	head.add_child(_p(Builder.box(Vector3(0.22, 0.12, 0.25)), col.darkened(0.25), Vector3(0, 0.52, -0.04)))      # morro
	for x in [-0.09, 0.09]:
		head.add_child(_p(Builder.box(Vector3(0.06, 0.13, 0.05)), col.darkened(0.1), Vector3(x, -0.18, 0.06)))   # orejas
		head.add_child(_p(Builder.box(Vector3(0.03, 0.06, 0.06)), Color("15110d"), Vector3(x * 1.45, 0.06, 0.05)))  # ojos
	head.add_child(_p(Builder.box(Vector3(0.08, 0.05, 0.2)), mane, Vector3(0, -0.17, 0.08)))   # tupé
	if coat != 3:
		head.add_child(_p(Builder.box(Vector3(0.06, 0.3, 0.02)), Color("ece6d8"), Vector3(0, 0.22, 0.085)))   # lucero
	# cola
	_tail = Node3D.new()
	_tail.position = Vector3(0, 1.34, 0.9)
	_tail.rotation.x = -0.45
	_body.add_child(_tail)
	_tail.add_child(_p(Builder.box(Vector3(0.12, 0.62, 0.1)), mane, Vector3(0, -0.3, 0.02)))
	_tail.add_child(_p(Builder.box(Vector3(0.16, 0.25, 0.12)), mane.darkened(0.1), Vector3(0, -0.62, 0.03)))
	# patas: muslo hasta la rodilla y caña con casco
	for spec in [[-0.17, -0.62, true], [0.17, -0.62, true], [-0.17, 0.66, false], [0.17, 0.66, false]]:
		var hip := Node3D.new()
		hip.position = Vector3(float(spec[0]), 1.0, float(spec[1]))
		add_child(hip)
		var front: bool = spec[2]
		hip.add_child(_p(Builder.box(Vector3(0.15, 0.5, 0.2 if front else 0.24)), col.darkened(0.02), Vector3(0, -0.22, 0)))
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.48, 0)
		hip.add_child(knee)
		knee.add_child(_p(Builder.box(Vector3(0.1, 0.44, 0.11)), col.darkened(0.06), Vector3(0, -0.22, 0)))
		knee.add_child(_p(Builder.box(Vector3(0.13, 0.08, 0.15)), Color("1d1915"), Vector3(0, -0.48, -0.01)))   # casco
		if coat != 2:
			knee.add_child(_p(Builder.box(Vector3(0.115, 0.08, 0.125)), Color("e9e2d3"), Vector3(0, -0.4, 0)))   # calcetín
		legs.append([hip, knee])
	if saddle:
		var leather := Color("5a3a22")
		_body.add_child(_p(Builder.box(Vector3(0.6, 0.06, 0.62)), Color("7a2a24"), Vector3(0, 1.45, -0.08)))        # manta
		_body.add_child(_p(Builder.box(Vector3(0.44, 0.1, 0.5)), leather, Vector3(0, 1.52, -0.08)))                 # asiento
		_body.add_child(_p(Builder.box(Vector3(0.36, 0.16, 0.1)), leather.darkened(0.1), Vector3(0, 1.6, -0.32)))    # perilla
		_body.add_child(_p(Builder.box(Vector3(0.4, 0.13, 0.08)), leather.darkened(0.1), Vector3(0, 1.58, 0.17)))    # borrén
		for x in [-0.33, 0.33]:
			_body.add_child(_p(Builder.box(Vector3(0.14, 0.32, 0.36)), Color("6e4a2a"), Vector3(x, 1.24, 0.45)))   # alforjas
			_body.add_child(_p(Builder.box(Vector3(0.15, 0.06, 0.3)), Color("4a3018"), Vector3(x, 1.39, 0.45)))
			_body.add_child(_p(Builder.box(Vector3(0.02, 0.4, 0.04)), Color("3a3a3a"), Vector3(x * 0.95, 1.22, -0.08)))   # estribera
			_body.add_child(_p(Builder.box(Vector3(0.08, 0.03, 0.1)), Color("8a8a86"), Vector3(x * 0.95, 1.02, -0.08)))   # estribo
		_body.add_child(_p(Builder.box(Vector3(0.3, 0.025, 0.7)), Color("3a2414"), Vector3(0, 1.55, -0.75)))   # riendas


func _p(mesh: Mesh, c: Color, pos: Vector3) -> MeshInstance3D:
	return Builder.part(mesh, c, pos)


## Paso (cantidad 0..1; >1 galope): pares en diagonal al trote, delante/detrás al galope.
func animate(phase: float, amount: float, gallop := 0.0) -> void:
	if legs.size() < 4:
		return
	var offs := [0.0, PI, PI, 0.0]   # trote: diagonales juntas
	if gallop > 0.5:
		offs = [0.0, 0.5, PI, PI + 0.5]
	var amp := 0.55 * amount * (1.0 + 0.35 * gallop)
	for i in 4:
		var s := sin(phase + float(offs[i]))
		legs[i][0].rotation.x = s * amp
		legs[i][1].rotation.x = (maxf(0.0, -cos(phase + float(offs[i]))) * 0.9 * amount) * (-1.0 if i < 2 else 0.6)
	if _body:
		_body.position.y = absf(sin(phase)) * 0.05 * amount * (1.0 + gallop)
		_body.rotation.x = sin(phase) * 0.03 * gallop
	if _neck:
		_neck.rotation.x = -0.62 + sin(phase * 2.0) * 0.06 * amount


func animate_idle(t: float) -> void:
	if _tail:
		_tail.rotation.z = sin(t * 1.3) * 0.15
	if _neck and legs.size() == 4 and absf(legs[0][0].rotation.x) < 0.01:
		_neck.rotation.x = -0.62 + sin(t * 0.7) * 0.04
