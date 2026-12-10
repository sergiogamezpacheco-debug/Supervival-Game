class_name GhostTown
## Pueblo abandonado ("town" en maps.json): Valdecruces. Calles asfaltadas con aceras y raya, la plaza con su fuente,
## barricadas de coches y sacos, un autobús quemado, farolas y el campanario de la iglesia. Las casas van aparte
## ("houses", `RouteBuilder.house`).
##   "streets": [[x0, z0, x1, z1]]   rectángulos de calle (la raya va por el lado largo)
##   "plaza": [x, z, radio]           plaza adoquinada con la fuente en el centro
##   "barricades": [[x, z, giro]]     coches cruzados, neumáticos y sacos (giro en cuartos de vuelta)
##   "bus": [x, z, giro]              autobús quemado (giro en radianes)
##   "belfry": [x, z]                 campanario
## Devuelve las zonas que los árboles y las rocas deben dejar libres ([posición, radio]).

const ASPHALT := Color("4c4c4a")
const KERB := Color("9a968c")
const PAINT := Color("d8d2bc")


static func build(root: Node3D, cfg: Dictionary) -> Array:
	var keep: Array = []
	var node := Node3D.new()
	node.name = "Pueblo"
	root.add_child(node)
	var body := StaticBody3D.new()
	body.name = "PuebloChoque"
	root.add_child(body)
	for s in cfg.get("streets", []):
		_street(node, body, float(s[0]), float(s[1]), float(s[2]), float(s[3]), keep)
	var pl: Array = cfg.get("plaza", [])
	if pl.size() == 3:
		var p := Vector3(float(pl[0]), 0, float(pl[1]))
		_plaza(node, body, p, float(pl[2]))
		keep.append([p, float(pl[2]) + 1.0])
	for b in cfg.get("barricades", []):
		var p := Vector3(float(b[0]), 0, float(b[1]))
		_barricade(node, body, p, int(b[2]))
		keep.append([p, 5.0])
	var bu: Array = cfg.get("bus", [])
	if bu.size() == 3:
		var p := Vector3(float(bu[0]), 0, float(bu[1]))
		_bus(node, body, p, float(bu[2]))
		keep.append([p, 6.5])
	var be: Array = cfg.get("belfry", [])
	if be.size() == 2:
		var p := Vector3(float(be[0]), 0, float(be[1]))
		_belfry(node, body, p)
		keep.append([p, 3.0])
	Builder.merge(node)
	return keep


## Calle: asfalto con baches, bordillos a los lados, la raya discontinua y farolas cada 16 m.
static func _street(n: Node3D, body: StaticBody3D, x0: float, z0: float, x1: float, z1: float, keep: Array) -> void:
	var along_x := (x1 - x0) >= (z1 - z0)
	var c := Vector3((x0 + x1) / 2.0, 0, (z0 + z1) / 2.0)
	var L := (x1 - x0) if along_x else (z1 - z0)
	var W := (z1 - z0) if along_x else (x1 - x0)
	n.add_child(Builder.part(Builder.box(Vector3(x1 - x0, 0.04, z1 - z0)), ASPHALT, c + Vector3(0, 0.025, 0)))
	var t := -L / 2.0 + 2.0
	var k := 0
	while t < L / 2.0 - 1.0:
		var dir := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
		var side := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
		var dash := Builder.part(Builder.box(Vector3(1.6, 0.01, 0.12) if along_x else Vector3(0.12, 0.01, 1.6)), PAINT.darkened(0.15 * (k % 2)), c + dir * t + Vector3(0, 0.05, 0))
		n.add_child(dash)
		if k % 3 == 1:   # baches y manchas
			n.add_child(Builder.part(Builder.cyl(0.5 + 0.2 * (k % 2), 0.5 + 0.2 * (k % 2), 0.01), Color("3a3a38"), c + dir * t + side * (W * 0.22 * (1 if k % 2 == 0 else -1)) + Vector3(0, 0.048, 0)))
		if k % 4 == 0:   # farola en una acera u otra
			var sp := c + dir * t + side * ((W / 2.0 + 0.9) * (1.0 if (k / 4) % 2 == 0 else -1.0))
			n.add_child(Builder.part(Builder.cyl(0.06, 0.09, 4.0), Color("3c4044"), sp + Vector3(0, 2.0, 0)))
			n.add_child(Builder.part(Builder.box(Vector3(0.5, 0.18, 0.3)), Color("2e3134"), sp + Vector3(0, 4.0, 0)))
			_coll(body, Vector3(0.25, 2.0, 0.25), sp + Vector3(0, 1.0, 0))
		keep.append([c + dir * t, W / 2.0 + 1.0])
		t += 4.0
		k += 1
	for s in [-1.0, 1.0]:   # bordillo y acera
		var off := Vector3(0, 0, s * (W / 2.0 + 0.8)) if along_x else Vector3(s * (W / 2.0 + 0.8), 0, 0)
		n.add_child(Builder.part(Builder.box(Vector3(L, 0.08, 1.6) if along_x else Vector3(1.6, 0.08, L)), KERB.lightened(0.08), c + off + Vector3(0, 0.04, 0)))
		var ko := Vector3(0, 0, s * (W / 2.0 + 0.06)) if along_x else Vector3(s * (W / 2.0 + 0.06), 0, 0)
		n.add_child(Builder.part(Builder.box(Vector3(L, 0.12, 0.14) if along_x else Vector3(0.14, 0.12, L)), KERB, c + ko + Vector3(0, 0.06, 0)))


## Plaza adoquinada con la fuente de piedra (seca), bancos y dos árboles secos en alcorques.
static func _plaza(n: Node3D, body: StaticBody3D, p: Vector3, r: float) -> void:
	for d in [[r, 0.06, Color("8a8272")], [r - 0.4, 0.065, Color("958d7c")]]:
		var disc := Builder.cyl(float(d[0]), float(d[0]), float(d[1]))
		disc.radial_segments = 28
		n.add_child(Builder.part(disc, d[2], p + Vector3(0, float(d[1]), 0)))
	n.add_child(Builder.part(Builder.cyl(1.7, 1.8, 0.6), Color("a39b88"), p + Vector3(0, 0.3, 0)))
	n.add_child(Builder.part(Builder.cyl(1.45, 1.45, 0.05), Color("3e4a3a"), p + Vector3(0, 0.58, 0)))
	n.add_child(Builder.part(Builder.cyl(0.25, 0.32, 1.6), Color("a39b88"), p + Vector3(0, 1.1, 0)))
	n.add_child(Builder.part(Builder.cyl(0.7, 0.4, 0.2), Color("a39b88"), p + Vector3(0, 1.9, 0)))
	_cyl_coll(body, 1.8, 1.2, p + Vector3(0, 0.6, 0))
	for a in [0.6, 2.2, 3.8, 5.4]:
		var bp := p + Vector3(cos(a), 0, sin(a)) * (r - 1.6)
		var bench := Builder.part(Builder.box(Vector3(1.6, 0.45, 0.45)), Color("8a8272"), bp + Vector3(0, 0.22, 0))
		bench.rotation.y = -a + PI / 2.0
		n.add_child(bench)
	for a in [1.4, 4.6]:
		var tp := p + Vector3(cos(a), 0, sin(a)) * (r - 2.6)
		n.add_child(Builder.part(Builder.box(Vector3(1.0, 0.1, 1.0)), Color("5a4a36"), tp + Vector3(0, 0.08, 0)))
		n.add_child(Builder.part(Builder.cyl(0.08, 0.14, 2.6), Color("4a3a2c"), tp + Vector3(0, 1.3, 0)))
		for b in 3:
			var br := Builder.part(Builder.cyl(0.03, 0.06, 1.2), Color("4a3a2c"), tp + Vector3(0, 2.4, 0))
			br.rotation = Vector3(0.7, b * 2.1, 0)
			n.add_child(br)
		_coll(body, Vector3(0.3, 2.0, 0.3), tp + Vector3(0, 1.0, 0))


## Barricada: dos coches cruzados, neumáticos y sacos terreros (giro 1 = a lo largo de Z).
static func _barricade(n: Node3D, body: StaticBody3D, p: Vector3, rot: int) -> void:
	var b := Node3D.new()
	b.position = p
	b.rotation.y = rot * PI / 2.0
	n.add_child(b)
	for k in 2:
		var car := Node3D.new()
		car.position = Vector3(-1.6 + k * 3.4, 0, 0.4 * k)
		car.rotation.y = 0.25 - 0.5 * k
		b.add_child(car)
		var col: Color = [Color("6a3a2a"), Color("3a4a5a")][k]
		car.add_child(Builder.part(Builder.box(Vector3(3.6, 0.7, 1.7)), col, Vector3(0, 0.6, 0)))
		car.add_child(Builder.part(Builder.box(Vector3(2.0, 0.6, 1.5)), col.darkened(0.2), Vector3(-0.2, 1.2, 0)))
		car.add_child(Builder.part(Builder.box(Vector3(1.9, 0.45, 1.52)), Color("1e2326"), Vector3(-0.2, 1.22, 0)))
		for wx in [-1.2, 1.2]:
			for wz in [-0.8, 0.8]:
				var wh := Builder.part(Builder.cyl(0.32, 0.32, 0.22), Color("1d1d1b"), Vector3(wx, 0.3, wz))
				wh.rotation.x = PI / 2.0
				car.add_child(wh)
	for k in 4:
		b.add_child(Builder.part(Builder.cyl(0.38, 0.38, 0.25), Color("1d1d1b"), Vector3(-3.6 + (k % 2) * 0.2, 0.13 + (k / 2) * 0.26, 1.4 + (k % 2) * 0.8)))
	for k in 6:
		b.add_child(Builder.part(Builder.box(Vector3(0.75, 0.3, 0.45)), Color("9a8a62").darkened(0.05 * (k % 3)), Vector3(3.6 + (k % 3) * 0.78, 0.15 + (k / 3) * 0.3, -0.9)))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(9.0, 1.6, 2.2)
	cs.shape = bs
	cs.position = p + Vector3(0, 0.8, 0)
	cs.rotation.y = rot * PI / 2.0
	body.add_child(cs)


## Autobús quemado: chapa negra y óxido, ventanas sin cristales, sin ruedas.
static func _bus(n: Node3D, body: StaticBody3D, p: Vector3, yaw: float) -> void:
	var b := Node3D.new()
	b.position = p
	b.rotation.y = yaw
	n.add_child(b)
	var burnt := Color("3a2e28")
	b.add_child(Builder.part(Builder.box(Vector3(11.0, 2.4, 2.5)), burnt, Vector3(0, 1.4, 0)))
	b.add_child(Builder.part(Builder.box(Vector3(10.6, 0.15, 2.3)), Color("6a4a32"), Vector3(0, 2.66, 0)))
	for s in [-1.0, 1.0]:
		for k in 8:
			b.add_child(Builder.part(Builder.box(Vector3(1.0, 0.8, 0.04)), Color("121212"), Vector3(-4.4 + k * 1.25, 1.9, s * 1.26)))
		for k in 3:
			b.add_child(Builder.part(Builder.box(Vector3(1.6, 0.6, 0.03)), Color("7a4a32"), Vector3(-3.0 + k * 3.2, 0.9, s * 1.265)))
	b.add_child(Builder.part(Builder.box(Vector3(0.04, 1.0, 2.2)), Color("121212"), Vector3(5.52, 1.9, 0)))
	for x in [-3.6, 3.6]:
		for z in [-1.0, 1.0]:
			var rim := Builder.part(Builder.cyl(0.3, 0.3, 0.2), Color("4a4644"), Vector3(x, 0.25, z))
			rim.rotation.x = PI / 2.0
			b.add_child(rim)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(11.0, 2.6, 2.5)
	cs.shape = bs
	cs.position = p + Vector3(0, 1.3, 0)
	cs.rotation.y = yaw
	body.add_child(cs)


## Campanario de la iglesia: torre de piedra con arcos, la campana y el tejadillo.
static func _belfry(n: Node3D, body: StaticBody3D, p: Vector3) -> void:
	var stone := Color("c8bea6")
	n.add_child(Builder.part(Builder.box(Vector3(3.2, 8.0, 3.2)), stone, p + Vector3(0, 4.0, 0)))
	for y in [2.5, 5.5]:
		n.add_child(Builder.part(Builder.box(Vector3(3.3, 0.2, 3.3)), stone.darkened(0.12), p + Vector3(0, y, 0)))
	for k in 4:   # pilares de la cámara de la campana
		var dx := -1.4 if k % 2 == 0 else 1.4
		var dz := -1.4 if k < 2 else 1.4
		n.add_child(Builder.part(Builder.box(Vector3(0.45, 2.2, 0.45)), stone, p + Vector3(dx, 9.1, dz)))
	n.add_child(Builder.part(Builder.box(Vector3(3.3, 0.3, 3.3)), stone.darkened(0.08), p + Vector3(0, 10.3, 0)))
	var roof := Builder.cyl(0.0, 2.4, 1.8)
	roof.radial_segments = 4
	var rm := Builder.part(roof, Color("6a3a2a"), p + Vector3(0, 11.35, 0))
	rm.rotation.y = PI / 4.0
	n.add_child(rm)
	n.add_child(Builder.part(Builder.cyl(0.35, 0.55, 0.8), Color("8a6a2a"), p + Vector3(0, 8.9, 0)))
	n.add_child(Builder.part(Builder.box(Vector3(0.6, 1.6, 0.05)), Color("2a221c"), p + Vector3(0, 1.0, 1.61)))
	_coll(body, Vector3(3.2, 6.0, 3.2), p + Vector3(0, 3.0, 0))


static func _coll(body: StaticBody3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	body.add_child(cs)


static func _cyl_coll(body: StaticBody3D, r: float, h: float, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	cs.shape = c
	cs.position = pos
	body.add_child(cs)
