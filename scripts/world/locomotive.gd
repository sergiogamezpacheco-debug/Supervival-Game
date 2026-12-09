class_name Locomotive
extends StaticBody3D
## La locomotora diésel de la Estación, con dos coches de viajeros detrás. Va a lo largo de X con la cabina hacia +X.
## El nodo está en la puerta de la cabina, en el lado del andén (+Z): ahí se habla con Teodoro, el maquinista
## (`world.train_dialog`). Está donde la dejaste (GS.rail_at()): en la Estación o en el andén de la Central.
## Su aspecto cambia con las fases reparadas (GS.rail["stage"]):
##   0  capó abierto con el motor a la vista y las chapas tiradas    1  capó cerrado
##   2  caja de baterías cerrada y luz en la cabina                  3  sin calzos ni cartel de avería
##   4  arreglada: faros encendidos y humo por el escape

const BODY := Color("8a3a2a")
const BAND := Color("d8c9a0")
const ROOF := Color("45484a")
const FRAME := Color("2a2a2a")
const RUST := Color("6e4630")
const GLASS := Color("26323a")
const COACH := Color("3f5a4c")
const COACH_TOP := Color("d6caa6")
const RAILING := Color("c9b65a")

const CAB_X := 3.2   # puerta de la cabina, desde el centro de la locomotora
const SIDE := 1.95   # del eje de la vía al nodo (borde del andén)

var stage := 0
var _model: Node3D
var _smoke: Array = []
var _smoke_t := 0.0


func setup() -> void:
	add_to_group("interactable")
	add_to_group("locomotive")
	refresh()


## Dónde va el nodo para una locomotora cuyo centro está en `loco` (sobre el eje de la vía).
static func node_pos(loco: Vector3) -> Vector3:
	return loco + Vector3(CAB_X, 0, SIDE)


## Dónde apareces al bajar del tren: en el andén, delante de la puerta de la cabina.
static func platform_spot(loco: Vector3) -> Vector3:
	return loco + Vector3(CAB_X, 0, SIDE + 1.6)


func can_interact() -> bool:
	return true


func interact_reach() -> float:
	return 1.8


func action_label() -> String:
	return "Hablar con el maquinista"


func interact(_by: Node3D) -> void:
	var w := get_tree().get_first_node_in_group("world")
	if w and w.has_method("train_dialog"):
		w.train_dialog(self)


## Vuelve a montar el modelo con las fases que ya están hechas.
func refresh() -> void:
	stage = GS.rail_stage()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_smoke.clear()
	_model = Node3D.new()
	_model.name = "Tren"
	_model.position = Vector3(-CAB_X, 0, -SIDE)
	add_child(_model)
	_loco(_model)
	for k in 2:
		_coach(_model, Vector3(-14.5 - k * 13.0, 0, 0), k)
	Builder.merge(_model)
	_coll(Vector3(15.2, 4.4, 2.9), Vector3(-CAB_X, 2.2, -SIDE))
	_coll(Vector3(25.0, 4.2, 2.9), Vector3(-CAB_X - 21.0, 2.1, -SIDE))
	set_process(GS.rail_fixed())


func _process(delta: float) -> void:
	# humo del escape: bolas que suben, crecen y se desvanecen
	_smoke_t += delta
	for k in _smoke.size():
		var p: MeshInstance3D = _smoke[k]
		var t := fmod(_smoke_t * 0.5 + float(k) / _smoke.size(), 1.0)
		p.position = Vector3(-CAB_X - 0.6 - t * 1.2, 4.0 + t * 2.6, -SIDE)
		p.scale = Vector3.ONE * (0.5 + t * 1.6)
		(p.material_override as StandardMaterial3D).albedo_color.a = 0.55 * (1.0 - t)


func _p(n: Node3D, size: Vector3, col: Color, pos: Vector3, emission := 0.0) -> MeshInstance3D:
	var m := Builder.part(Builder.box(size), col, pos, emission)
	n.add_child(m)
	return m


func _loco(m: Node3D) -> void:
	var fixed := stage >= GS.rail_stages().size()
	# bastidor, pasillo, depósito de gasóleo y bogies de tres ejes
	_p(m, Vector3(15.0, 0.4, 2.8), FRAME, Vector3(0, 1.2, 0))
	_p(m, Vector3(15.2, 0.08, 3.0), Color("55585a"), Vector3(0, 1.44, 0))
	_p(m, Vector3(5.0, 0.9, 2.2), Color("303234"), Vector3(0, 0.85, 0))
	RailYard.bogies(m, Vector3.ZERO, 4.9, 3)
	# capó largo
	_p(m, Vector3(9.5, 2.0, 2.0), BODY, Vector3(-2.25, 2.48, 0))
	_p(m, Vector3(9.52, 0.22, 2.02), BAND, Vector3(-2.25, 1.95, 0))
	_p(m, Vector3(9.5, 0.12, 1.7), ROOF, Vector3(-2.25, 3.54, 0))
	for x in [-5.8, -4.4]:   # ventiladores del radiador
		m.add_child(Builder.part(Builder.cyl(0.6, 0.6, 0.1), Color("2e3032"), Vector3(x, 3.62, 0)))
	m.add_child(Builder.part(Builder.cyl(0.14, 0.17, 0.55), FRAME, Vector3(-0.6, 3.8, 0)))   # escape
	for side in [-1.0, 1.0]:
		if side > 0.0 and stage < 1:
			continue   # lado del andén: las puertas del capó están en el suelo
		for k in 6:
			_p(m, Vector3(1.3, 1.3, 0.03), BODY.darkened(0.12), Vector3(-6.2 + k * 1.55, 2.6, side * 1.015))
			for r in 4:
				_p(m, Vector3(0.9, 0.05, 0.035), Color("3a2a24"), Vector3(-6.2 + k * 1.55, 2.95 - r * 0.2, side * 1.02))
	if stage < 1:
		# motor a la vista: hueco negro, bloque de cilindros, tubos de cobre y las puertas tiradas al otro lado
		_p(m, Vector3(8.6, 1.4, 0.03), Color("161616"), Vector3(-2.4, 2.6, 1.015))
		for k in 8:
			_p(m, Vector3(0.6, 0.7, 0.08), Color("4a4c4e"), Vector3(-6.0 + k * 1.05, 2.45, 1.03))
		_p(m, Vector3(8.0, 0.08, 0.08), Color("b87333"), Vector3(-2.4, 3.0, 1.06))
		_p(m, Vector3(8.0, 0.06, 0.06), Color("9a6a3a"), Vector3(-2.4, 2.9, 1.08))
		for k in 3:
			var d := _p(m, Vector3(1.3, 0.04, 1.3), BODY.darkened(0.12), Vector3(-5.0 + k * 1.7, 0.32 + k * 0.05, -2.4))
			d.rotation = Vector3(0.15 * k, 0.3 * k - 0.2, 0.4)
	# cabina
	_p(m, Vector3(3.6, 2.9, 2.9), BODY, Vector3(4.3, 2.9, 0))
	_p(m, Vector3(3.62, 0.22, 2.92), BAND, Vector3(4.3, 1.95, 0))
	_p(m, Vector3(3.8, 0.16, 3.0), ROOF, Vector3(4.3, 4.43, 0))
	var lit := stage >= 2
	var glass := Color("e8d28a") if lit else GLASS
	var glow := 0.5 if lit else 0.0
	for z in [-0.62, 0.62]:
		_p(m, Vector3(0.04, 0.8, 1.05), glass, Vector3(6.11, 3.6, z), glow)
	for z in [-1.46, 1.46]:
		_p(m, Vector3(1.2, 0.75, 0.03), glass, Vector3(5.0, 3.6, z), glow)
	_p(m, Vector3(0.8, 2.2, 0.03), BODY.darkened(0.2), Vector3(CAB_X, 2.55, 1.465))
	for x in [CAB_X - 0.5, CAB_X + 0.5]:
		_p(m, Vector3(0.05, 1.6, 0.05), RAILING, Vector3(x, 2.2, 1.52))
	_p(m, Vector3(0.7, 0.08, 0.35), FRAME, Vector3(CAB_X, 0.95, 1.55))
	_p(m, Vector3(0.7, 0.08, 0.35), FRAME, Vector3(CAB_X, 0.55, 1.62))
	_p(m, Vector3(1.0, 0.3, 0.02), BAND, Vector3(5.1, 2.55, 1.465))   # placa con el número
	for k in 4:
		_p(m, Vector3(0.12, 0.2, 0.025), FRAME, Vector3(4.75 + k * 0.23, 2.55, 1.47))
	# capó corto delante
	_p(m, Vector3(1.2, 1.4, 2.0), BODY, Vector3(6.7, 2.15, 0))
	_p(m, Vector3(1.22, 0.22, 2.02), BAND, Vector3(6.7, 1.95, 0))
	# testeros: chapa, topes y enganche
	for sx in [-1.0, 1.0]:
		_p(m, Vector3(0.1, 0.5, 2.8), FRAME, Vector3(sx * 7.45, 1.2, 0))
		for z in [-0.85, 0.85]:
			var b := Builder.part(Builder.cyl(0.2, 0.2, 0.4), Color("3a3a3a"), Vector3(sx * 7.7, 1.2, z))
			b.rotation.z = PI / 2.0
			m.add_child(b)
		_p(m, Vector3(0.5, 0.18, 0.25), Color("3a3a3a"), Vector3(sx * 7.7, 1.05, 0))
	# barandillas del pasillo
	for z in [-1.42, 1.42]:
		_p(m, Vector3(9.6, 0.05, 0.05), RAILING, Vector3(-2.25, 2.4, z))
		for k in 7:
			_p(m, Vector3(0.05, 0.95, 0.05), RAILING, Vector3(-6.9 + k * 1.55, 1.95, z))
	# faros
	for z in [-0.6, 0.6]:
		var f := Builder.part(Builder.cyl(0.14, 0.14, 0.08), Color("fff2c0") if fixed else Color("6a6a60"), Vector3(7.34, 2.55, z), 3.0 if fixed else 0.0)
		f.rotation.z = PI / 2.0
		m.add_child(f)
	var top := Builder.part(Builder.cyl(0.16, 0.16, 0.08), Color("fff2c0") if fixed else Color("6a6a60"), Vector3(6.16, 4.1, 0), 3.0 if fixed else 0.0)
	top.rotation.z = PI / 2.0
	m.add_child(top)
	# óxido y mugre
	for r in [[-5.6, 2.1, 1.3], [-1.0, 1.8, 0.9], [2.2, 3.1, 0.7], [5.6, 2.0, 0.6]]:
		_p(m, Vector3(float(r[2]), 0.35, 0.02), RUST, Vector3(float(r[0]), float(r[1]), -1.02))
	_p(m, Vector3(0.9, 0.3, 0.02), RUST, Vector3(4.0, 1.8, 1.465))
	if stage < 2:
		# caja de baterías abierta con los cables colgando
		_p(m, Vector3(1.4, 0.6, 0.5), Color("303234"), Vector3(-0.5, 0.85, 1.2))
		var lid := _p(m, Vector3(1.4, 0.04, 0.5), Color("3a3c3e"), Vector3(-0.5, 0.75, 1.55))
		lid.rotation.x = 1.2
		for k in 3:
			var c := _p(m, Vector3(0.03, 0.5, 0.03), Color("c43a2e") if k == 0 else FRAME, Vector3(-0.8 + k * 0.3, 0.75, 1.48))
			c.rotation.x = 0.4
	if stage < 3:
		# calzos en las ruedas y el cartel rojo de «averiada» en la puerta
		for x in [-5.9, 3.9]:
			var ch := _p(m, Vector3(0.45, 0.25, 0.25), Color("c43a2e"), Vector3(x, 0.12, 0.75))
			ch.rotation.z = 0.3
		_p(m, Vector3(0.28, 0.36, 0.02), Color("c43a2e"), Vector3(CAB_X + 0.25, 2.3, 1.49))
		_p(m, Vector3(0.2, 0.05, 0.022), Color("e6e0d0"), Vector3(CAB_X + 0.25, 2.35, 1.5))
	if fixed:
		var smoke_mat := Builder.mat(Color(0.32, 0.32, 0.32, 0.55))
		for k in 4:
			var p := MeshInstance3D.new()
			p.mesh = Builder.sphere(0.35)
			p.material_override = smoke_mat.duplicate()   # (los de Builder se comparten: cada bola se desvanece aparte)
			add_child(p)
			_smoke.append(p)


## Coche de viajeros: verde abajo y crema arriba, con ventanas (alguna rota), techo y fuelle de unión.
func _coach(m: Node3D, c: Vector3, k: int) -> void:
	_p(m, Vector3(12.0, 2.6, 2.8), COACH, c + Vector3(0, 2.55, 0))
	_p(m, Vector3(12.02, 0.95, 2.82), COACH_TOP, c + Vector3(0, 3.15, 0))
	_p(m, Vector3(12.1, 0.2, 2.6), ROOF, c + Vector3(0, 3.95, 0))
	_p(m, Vector3(11.6, 0.15, 2.0), ROOF.darkened(0.1), c + Vector3(0, 4.1, 0))
	_p(m, Vector3(12.0, 0.3, 2.5), FRAME, c + Vector3(0, 1.15, 0))
	for side in [-1.0, 1.0]:
		for w in 8:
			var broken := (w * 3 + k * 5) % 7 == 2
			_p(m, Vector3(1.0, 0.62, 0.03), Color("8aa0a8") if broken else GLASS, c + Vector3(-4.3 + w * 1.23, 3.15, side * 1.415))
			if broken:
				_p(m, Vector3(0.45, 0.32, 0.035), Color("111416"), c + Vector3(-4.3 + w * 1.23 + 0.1, 3.1, side * 1.418))
		for dx in [-5.3, 5.3]:
			_p(m, Vector3(0.9, 2.2, 0.03), COACH.darkened(0.25), c + Vector3(dx, 2.45, side * 1.415))
		_p(m, Vector3(2.0, 0.4, 0.02), RUST, c + Vector3(-1.5 + k * 2.0, 1.6, side * 1.415))
	_p(m, Vector3(0.9, 2.3, 2.0), FRAME, c + Vector3(6.5, 2.45, 0))   # fuelle
	RailYard.bogies(m, c, 4.0)


func _coll(size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	add_child(cs)
