class_name RailYard
## Playa de vías ("railyard" en maps.json): la Estación de tren y el andén de la Central Nuclear.
##   "tracks": [[x0, x1, z], ...]   vías a lo largo de X (balasto, traviesas y carriles)
##   "stops": [[x, z], ...]         toperas al final de una vía
##   "platform": [x0, x1, z0, z1]   andén (el borde de la vía es z0)
##   "posts": [x0, x1, z]           farolas, bancos y papeleras a lo largo del andén
##   "tower": [x, z]                depósito de agua de las locomotoras de vapor
##   "derailed": [[x, z, giro]]     vagones de mercancías volcados (se chocan)
##   "wagons": [[x, z]]             vagones cerrados sobre la vía (se chocan)
##   "paved": [x0, x1, z0, z1]      explanada asfaltada delante de la estación
##   "fence": [x0, x1, z]           valla de alambre al fondo
## Devuelve las zonas que los árboles y las rocas deben dejar libres ([posición, radio]).

const BALLAST := Color("8b8576")
const SLEEPER := Color("5a4232")
const RAIL := Color("6e6a66")
const RAIL_TOP := Color("a39d94")
const WAGON := Color("7a5038")
const WAGON_D := Color("4e3426")
const FRAME := Color("2a2a2a")


static func build(root: Node3D, cfg: Dictionary) -> Array:
	var keep: Array = []
	var node := Node3D.new()
	node.name = "Estacion"
	root.add_child(node)
	var body := StaticBody3D.new()
	body.name = "EstacionChoque"
	root.add_child(body)
	var pv: Array = cfg.get("paved", [])
	if pv.size() == 4:
		_slab(node, pv, 0.02, Color("5c5c58"))
	for t in cfg.get("tracks", []):
		track(node, float(t[0]), float(t[1]), float(t[2]))
		for x in range(int(t[0]) + 4, int(t[1]) - 3, 12):
			keep.append([Vector3(x, 0, float(t[2])), 3.2])
	for s in cfg.get("stops", []):
		_buffer_stop(node, body, Vector3(float(s[0]), 0, float(s[1])))
	var pl: Array = cfg.get("platform", [])
	if pl.size() == 4:
		_platform(node, pl)
		keep.append([Vector3((float(pl[0]) + float(pl[1])) / 2.0, 0, (float(pl[2]) + float(pl[3])) / 2.0), 6.0])
		for x in range(int(pl[0]), int(pl[1]), 8):
			keep.append([Vector3(x, 0, (float(pl[2]) + float(pl[3])) / 2.0), 3.0])
	var po: Array = cfg.get("posts", [])
	if po.size() == 3:
		_posts(node, body, float(po[0]), float(po[1]), float(po[2]))
	var tw: Array = cfg.get("tower", [])
	if tw.size() == 2:
		_water_tower(node, body, Vector3(float(tw[0]), 0, float(tw[1])))
		keep.append([Vector3(float(tw[0]), 0, float(tw[1])), 4.5])
	for d in cfg.get("derailed", []):
		var p := Vector3(float(d[0]), 0, float(d[1]))
		_derailed(node, body, p, float(d[2]))
		keep.append([p, 8.0])
	for w in cfg.get("wagons", []):
		var p := Vector3(float(w[0]), 0, float(w[1]))
		boxcar(node, body, p)
		keep.append([p, 7.0])
	var fe: Array = cfg.get("fence", [])
	if fe.size() == 3:
		_fence(node, float(fe[0]), float(fe[1]), float(fe[2]))
	Builder.merge(node)
	return keep


static func _slab(n: Node3D, r: Array, y: float, col: Color) -> void:
	var x0 := float(r[0])
	var x1 := float(r[1])
	var z0 := float(r[2])
	var z1 := float(r[3])
	n.add_child(Builder.part(Builder.box(Vector3(x1 - x0, 0.04, z1 - z0)), col, Vector3((x0 + x1) / 2.0, y, (z0 + z1) / 2.0)))


## Vía a lo largo de X entre x0 y x1 (centro en z): balasto, traviesas cada 0,9 m y dos carriles.
static func track(n: Node3D, x0: float, x1: float, z: float) -> void:
	var L := x1 - x0
	var cx := (x0 + x1) / 2.0
	n.add_child(Builder.part(Builder.box(Vector3(L, 0.08, 3.4)), BALLAST, Vector3(cx, 0.03, z)))
	var x := x0 + 0.45
	var k := 0
	while x < x1:
		n.add_child(Builder.part(Builder.box(Vector3(0.25, 0.08, 2.6)), SLEEPER.darkened(0.08 * (k % 3)), Vector3(x, 0.1, z)))
		x += 0.9
		k += 1
	for side in [-0.72, 0.72]:
		n.add_child(Builder.part(Builder.box(Vector3(L, 0.12, 0.08)), RAIL, Vector3(cx, 0.19, z + side)))
		n.add_child(Builder.part(Builder.box(Vector3(L, 0.03, 0.09)), RAIL_TOP, Vector3(cx, 0.26, z + side)))


## Topera: marco de vigas con el travesaño rojo y blanco; frena a quien se choque.
static func _buffer_stop(n: Node3D, body: StaticBody3D, p: Vector3) -> void:
	for z in [-0.72, 0.72]:
		var leg := Builder.part(Builder.box(Vector3(2.2, 0.14, 0.14)), FRAME, p + Vector3(0, 0.6, z))
		leg.rotation.z = 0.5
		n.add_child(leg)
		n.add_child(Builder.part(Builder.box(Vector3(0.18, 1.1, 0.18)), FRAME, p + Vector3(-0.4, 0.55, z)))
	for k in 6:
		n.add_child(Builder.part(Builder.box(Vector3(0.3, 0.42, 0.4)), Color("c43a2e") if k % 2 == 0 else Color("e6e0d0"),
			p + Vector3(-0.55, 1.0, -1.0 + k * 0.4)))
	for z in [-0.9, 0.9]:
		var b := Builder.part(Builder.cyl(0.18, 0.18, 0.3), Color("3a3a3a"), p + Vector3(-0.8, 1.0, z))
		b.rotation.z = PI / 2.0
		n.add_child(b)
	_coll(body, Vector3(0.8, 1.3, 2.6), p + Vector3(-0.3, 0.65, 0))


## Andén de losas (bajito, se pisa sin escalón) con la franja amarilla del borde.
static func _platform(n: Node3D, r: Array) -> void:
	var x0 := float(r[0])
	var x1 := float(r[1])
	var z0 := float(r[2])
	var z1 := float(r[3])
	var cx := (x0 + x1) / 2.0
	var edge := z0   # el lado de la vía
	n.add_child(Builder.part(Builder.box(Vector3(x1 - x0, 0.1, absf(z1 - z0))), Color("a39d90"), Vector3(cx, 0.06, (z0 + z1) / 2.0)))
	var x := x0 + 1.0
	while x < x1:   # juntas de las losas
		n.add_child(Builder.part(Builder.box(Vector3(0.05, 0.02, absf(z1 - z0) - 0.1)), Color("8d877b"), Vector3(x, 0.115, (z0 + z1) / 2.0)))
		x += 2.0
	var dz := 0.25 if z1 > z0 else -0.25
	n.add_child(Builder.part(Builder.box(Vector3(x1 - x0, 0.03, 0.3)), Color("d9b21f"), Vector3(cx, 0.12, edge + dz)))
	n.add_child(Builder.part(Builder.box(Vector3(x1 - x0, 0.04, 0.1)), Color("cfc8b8"), Vector3(cx, 0.1, edge + 0.04 * signf(dz))))


## Farolas, bancos, papeleras y carteles a lo largo del andén.
static func _posts(n: Node3D, body: StaticBody3D, x0: float, x1: float, z: float) -> void:
	var x := x0
	var k := 0
	var iron := Color("3c4044")
	while x <= x1:
		match k % 3:
			0:   # farola de hierro con su globo
				n.add_child(Builder.part(Builder.cyl(0.07, 0.1, 3.4), iron, Vector3(x, 1.7, z)))
				n.add_child(Builder.part(Builder.box(Vector3(0.7, 0.06, 0.06)), iron, Vector3(x + 0.3, 3.35, z)))
				n.add_child(Builder.part(Builder.sphere(0.17), Color("e8e2c8"), Vector3(x + 0.62, 3.2, z)))
				_coll(body, Vector3(0.25, 2.0, 0.25), Vector3(x, 1.0, z))
			1:   # banco de listones con patas de fundición
				for dz in [-0.08, 0.1]:
					n.add_child(Builder.part(Builder.box(Vector3(1.8, 0.05, 0.14)), Color("7a5634"), Vector3(x, 0.45, z + dz)))
				for xx in [-0.75, 0.75]:
					n.add_child(Builder.part(Builder.box(Vector3(0.06, 0.45, 0.42)), iron, Vector3(x + xx, 0.23, z + 0.05)))
				n.add_child(Builder.part(Builder.box(Vector3(1.8, 0.32, 0.05)), Color("6e4b2e"), Vector3(x, 0.75, z + 0.25)))
				_coll(body, Vector3(1.8, 0.6, 0.5), Vector3(x, 0.3, z + 0.08))
			2:   # cartel del andén y papelera
				for xx in [-0.6, 0.6]:
					n.add_child(Builder.part(Builder.box(Vector3(0.08, 2.4, 0.08)), iron, Vector3(x + xx, 1.2, z)))
				n.add_child(Builder.part(Builder.box(Vector3(1.6, 0.45, 0.06)), Color("2f4a6a"), Vector3(x, 2.25, z)))
				n.add_child(Builder.part(Builder.box(Vector3(1.3, 0.12, 0.07)), Color("e6e0d0"), Vector3(x, 2.25, z)))
				n.add_child(Builder.part(Builder.cyl(0.2, 0.18, 0.7), Color("4a6a4a"), Vector3(x + 1.2, 0.35, z)))
		x += 6.0
		k += 1


## Depósito de agua sobre cuatro patas, con la manga para las locomotoras de vapor.
static func _water_tower(n: Node3D, body: StaticBody3D, p: Vector3) -> void:
	var iron := Color("4a4038")
	for dx in [-1.4, 1.4]:
		for dz in [-1.4, 1.4]:
			n.add_child(Builder.part(Builder.box(Vector3(0.25, 5.0, 0.25)), iron, p + Vector3(dx, 2.5, dz)))
	for y in [1.8, 3.6]:
		n.add_child(Builder.part(Builder.box(Vector3(3.0, 0.12, 0.12)), iron, p + Vector3(0, y, -1.4)))
		n.add_child(Builder.part(Builder.box(Vector3(0.12, 0.12, 3.0)), iron, p + Vector3(1.4, y, 0)))
	n.add_child(Builder.part(Builder.cyl(2.2, 2.2, 2.6), Color("6a4a36"), p + Vector3(0, 6.3, 0)))
	for y in [5.4, 6.3, 7.2]:
		n.add_child(Builder.part(Builder.cyl(2.25, 2.25, 0.1), Color("3a2e26"), p + Vector3(0, y, 0)))
	n.add_child(Builder.part(Builder.cyl(0.4, 2.4, 0.9), Color("4a3a30"), p + Vector3(0, 8.05, 0)))
	var spout := Builder.part(Builder.cyl(0.18, 0.18, 2.4), Color("2e2e2c"), p + Vector3(2.4, 5.3, 0))
	spout.rotation.z = 1.1
	n.add_child(spout)
	_coll(body, Vector3(3.2, 4.0, 3.2), p + Vector3(0, 2.0, 0))


## Vagón de mercancías volcado junto a la vía, con los ejes al aire y la carga desparramada.
static func _derailed(n: Node3D, body: StaticBody3D, p: Vector3, yaw: float) -> void:
	var w := Node3D.new()
	w.position = p
	w.rotation.y = yaw
	n.add_child(w)
	var tilt := Node3D.new()   # tumbado de lado (los ejes miran a la vía)
	tilt.rotation.x = 1.38
	tilt.position = Vector3(0, 1.45, 0)
	w.add_child(tilt)
	tilt.add_child(Builder.part(Builder.box(Vector3(12.0, 2.9, 2.8)), WAGON, Vector3(0, 0, 0)))
	for k in 7:
		tilt.add_child(Builder.part(Builder.box(Vector3(0.1, 2.92, 2.82)), WAGON_D, Vector3(-5.4 + k * 1.8, 0, 0)))
	tilt.add_child(Builder.part(Builder.box(Vector3(12.2, 0.2, 2.9)), Color("4a4a48"), Vector3(0, 1.5, 0)))
	tilt.add_child(Builder.part(Builder.box(Vector3(12.0, 0.3, 2.4)), FRAME, Vector3(0, -1.6, 0)))
	for bx in [-4.2, 4.2]:
		tilt.add_child(Builder.part(Builder.box(Vector3(2.4, 0.5, 2.2)), FRAME, Vector3(bx, -2.0, 0)))
		for ax in [-0.75, 0.75]:
			var axle := Builder.part(Builder.cyl(0.08, 0.08, 2.2), Color("4a4644"), Vector3(bx + ax, -2.3, 0))
			axle.rotation.x = PI / 2.0
			tilt.add_child(axle)
			for z in [-0.75, 0.75]:
				var wh := Builder.part(Builder.cyl(0.45, 0.45, 0.14), Color("3a3634"), Vector3(bx + ax, -2.3, z))
				wh.rotation.x = PI / 2.0
				tilt.add_child(wh)
	# cajas que se salieron por la puerta abierta
	for k in 4:
		var c := Builder.part(Builder.box(Vector3(0.9, 0.7, 0.8)), Color("8a6a44").darkened(0.08 * k), Vector3(-1.5 + k * 1.1, 0.35, 2.1 + (k % 2) * 0.6))
		c.rotation.y = 0.3 * k
		w.add_child(c)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(12.0, 2.8, 3.0)
	cs.shape = b
	cs.position = p + Vector3(0, 1.4, 0)
	cs.rotation.y = yaw
	body.add_child(cs)


## Vagón cerrado de mercancías sobre la vía (también lo usa la locomotora como vagón de cola).
static func boxcar(n: Node3D, body: StaticBody3D, p: Vector3, col := WAGON) -> void:
	n.add_child(Builder.part(Builder.box(Vector3(12.0, 2.7, 2.8)), col, p + Vector3(0, 2.6, 0)))
	for k in 7:
		n.add_child(Builder.part(Builder.box(Vector3(0.1, 2.72, 2.84)), col.darkened(0.3), p + Vector3(-5.4 + k * 1.8, 2.6, 0)))
	n.add_child(Builder.part(Builder.box(Vector3(12.2, 0.18, 3.0)), Color("4a4a48"), p + Vector3(0, 4.03, 0)))
	n.add_child(Builder.part(Builder.box(Vector3(2.4, 2.3, 0.06)), col.darkened(0.2), p + Vector3(0, 2.5, 1.43)))
	n.add_child(Builder.part(Builder.box(Vector3(12.0, 0.3, 2.5)), FRAME, p + Vector3(0, 1.15, 0)))
	bogies(n, p, 4.2)
	_coll(body, Vector3(12.0, 4.0, 2.9), p + Vector3(0, 2.0, 0))


## Dos bogies de dos ejes (vagones) a ±bx del centro.
static func bogies(n: Node3D, p: Vector3, bx: float, axles := 2) -> void:
	for sx in [-1.0, 1.0]:
		var c := p + Vector3(sx * bx, 0, 0)
		n.add_child(Builder.part(Builder.box(Vector3(axles * 1.3 + 0.6, 0.45, 2.3)), FRAME, c + Vector3(0, 0.75, 0)))
		for a in axles:
			var ax := (float(a) - (axles - 1) / 2.0) * 1.35
			for z in [-0.72, 0.72]:
				var wh := Builder.part(Builder.cyl(0.46, 0.46, 0.12), Color("34302e"), c + Vector3(ax, 0.48, z))
				wh.rotation.x = PI / 2.0
				n.add_child(wh)
				var hub := Builder.part(Builder.cyl(0.14, 0.14, 0.14), Color("5a5654"), c + Vector3(ax, 0.48, z * 1.12))
				hub.rotation.x = PI / 2.0
				n.add_child(hub)


## Valla de malla al fondo de la playa de vías (sin choque: el borde de la zona ya frena).
static func _fence(n: Node3D, x0: float, x1: float, z: float) -> void:
	var x := x0
	while x < x1:
		n.add_child(Builder.part(Builder.box(Vector3(0.1, 2.0, 0.1)), Color("5a5e60"), Vector3(x, 1.0, z)))
		x += 3.0
	for y in [0.6, 1.3, 1.95]:
		n.add_child(Builder.part(Builder.box(Vector3(x1 - x0, 0.03, 0.03)), Color("7a7e80"), Vector3((x0 + x1) / 2.0, y, z)))


static func _coll(body: StaticBody3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	body.add_child(cs)
