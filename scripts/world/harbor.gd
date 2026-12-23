class_name Harbor
## Puerto de la Caleta ("harbor" en maps.json): playa, muelles de tablas, el barco abandonado amarrado (cubierta
## transitable a ras del muelle, con borda, puente de mando y la escotilla de carga que baja a la bodega), barcas
## varadas y el faro. El mar es agua honda ("sea" en "water") y los muelles y la cubierta son "dry".
## Devuelve las zonas que los árboles y las rocas deben dejar libres ([posición, radio]).

const PLANK := Color("8a6a46")
const PLANK_D := Color("5e4630")
const HULL := Color("2c3238")
const HULL_RED := Color("8a2e26")
const RUST := Color("7a4a32")


static func build(root: Node3D, cfg: Dictionary) -> Array:
	var keep: Array = []
	var node := Node3D.new()
	node.name = "Puerto"
	root.add_child(node)
	var body := StaticBody3D.new()
	body.name = "PuertoChoque"
	root.add_child(body)
	var b: Array = cfg.get("beach", [])
	if b.size() == 4:   # arena
		var sand := Builder.part(Builder.box(Vector3(float(b[2]) - float(b[0]), 0.04, float(b[3]) - float(b[1]))), Color("d2c08e"),
			Vector3((float(b[0]) + float(b[2])) / 2.0, 0.012, (float(b[1]) + float(b[3])) / 2.0))
		node.add_child(sand)
	for pr in cfg.get("piers", []):
		_pier(node, pr)
	var sh: Dictionary = cfg.get("ship", {})
	if not sh.is_empty():
		_ship(node, body, sh)
		_ship_state(node, sh, bool(cfg.get("ship_fixed", true)))
		keep.append([Vector3(float(sh["x"]), 0, (float(sh["z0"]) + float(sh["z1"])) / 2.0), 16.0])
	var lh: Array = cfg.get("lighthouse", [])
	_lit = bool(cfg.get("lit", true))
	if lh.size() == 2:
		_lighthouse(node, body, Vector3(float(lh[0]), 0, float(lh[1])))
		keep.append([Vector3(float(lh[0]), 0, float(lh[1])), 6.0])
	for bt in cfg.get("boats", []):
		_boat(node, Vector3(float(bt[0]), 0, float(bt[1])), float(bt[2]) * PI / 2.0, bool(bt[3]) if bt.size() > 3 else false)
	Builder.merge(node)
	return keep


## Muelle de tablas sobre pilotes: rectángulo [x0, z0, x1, z1].
static func _pier(n: Node3D, r: Array) -> void:
	var x0 := float(r[0])
	var z0 := float(r[1])
	var x1 := float(r[2])
	var z1 := float(r[3])
	var along_z := (z1 - z0) >= (x1 - x0)
	var length := (z1 - z0) if along_z else (x1 - x0)
	var width := (x1 - x0) if along_z else (z1 - z0)
	var steps := int(length / 0.5)
	for k in steps:
		var t := (float(k) + 0.5) * 0.5
		var col := PLANK.darkened(0.06 * (k % 3))
		if along_z:
			n.add_child(Builder.part(Builder.box(Vector3(width, 0.08, 0.46)), col, Vector3((x0 + x1) / 2.0, 0.07, z0 + t)))
		else:
			n.add_child(Builder.part(Builder.box(Vector3(0.46, 0.08, width)), col, Vector3(x0 + t, 0.07, (z0 + z1) / 2.0)))
	var posts := int(length / 2.5) + 1
	for k in posts:
		var t := minf(k * 2.5, length)
		for side in [0.0, 1.0]:
			var p := Vector3(x0 + side * width, 0, z0 + t) if along_z else Vector3(x0 + t, 0, z0 + side * width)
			n.add_child(Builder.part(Builder.cyl(0.13, 0.15, 1.6), PLANK_D, p + Vector3(0, -0.4, 0)))
			if k % 2 == 0:
				n.add_child(Builder.part(Builder.cyl(0.11, 0.11, 0.5), PLANK_D.darkened(0.2), p + Vector3(0, 0.3, 0)))   # noray


## El barco: casco a lo largo de Z (proa a +Z), cubierta a ras del muelle, borda con choque y un hueco para la
## pasarela del lado del muelle, puente de mando a popa, grúa y bote salvavidas.
static func _ship(n: Node3D, body: StaticBody3D, s: Dictionary) -> void:
	var cx := float(s["x"])
	var z0 := float(s["z0"])
	var z1 := float(s["z1"])
	var beam := float(s.get("beam", 8.0))
	var hw := beam / 2.0
	var bow := 4.5                            # lo que mide la proa en punta
	var mid := (z0 + z1 - bow) / 2.0
	var hull_len := z1 - bow - z0
	var gw: Array = s.get("gangway", [36, 39])
	var side := -1.0 if str(s.get("side", "left")) == "left" else 1.0
	# casco (por debajo del agua solo se ve a través del borde)
	n.add_child(Builder.part(Builder.box(Vector3(beam, 2.4, hull_len)), HULL, Vector3(cx, -1.1, mid)))
	n.add_child(Builder.part(Builder.box(Vector3(beam + 0.04, 0.35, hull_len + 0.04)), HULL_RED, Vector3(cx, -0.25, mid)))
	for k in 6:   # proa en punta: rodajas cada vez más estrechas
		var t := float(k) / 6.0
		var w := beam * (1.0 - t * 0.85)
		n.add_child(Builder.part(Builder.box(Vector3(w, 2.4, bow / 6.0 + 0.02)), HULL, Vector3(cx, -1.1, z1 - bow + bow * (t + 1.0 / 12.0))))
		n.add_child(Builder.part(Builder.box(Vector3(w * 0.96, 0.08, bow / 6.0 + 0.02)), Color("9a8a6a"), Vector3(cx, 0.06, z1 - bow + bow * (t + 1.0 / 12.0))))
	# cubierta
	n.add_child(Builder.part(Builder.box(Vector3(beam - 0.3, 0.08, hull_len)), Color("9a8a6a"), Vector3(cx, 0.06, mid)))
	for k in int(hull_len / 1.4):
		n.add_child(Builder.part(Builder.box(Vector3(beam - 0.3, 0.085, 0.04)), Color("6e624a"), Vector3(cx, 0.065, z0 + 0.7 + k * 1.4)))
	# borda (con choque) y hueco de la pasarela
	var bh := 1.0
	for sd in [-1.0, 1.0]:
		var x: float = cx + sd * (hw - 0.12)
		var segs: Array = [[z0, z1 - bow]]
		if sd == side:
			segs = [[z0, float(gw[0])], [float(gw[1]), z1 - bow]]
		for sg in segs:
			var a: float = sg[0]
			var e: float = sg[1]
			if e - a < 0.2:
				continue
			n.add_child(Builder.part(Builder.box(Vector3(0.24, bh, e - a)), HULL, Vector3(x, bh / 2.0, (a + e) / 2.0)))
			n.add_child(Builder.part(Builder.box(Vector3(0.3, 0.1, e - a)), Color("d8d2c4"), Vector3(x, bh, (a + e) / 2.0)))
			_box_shape(body, Vector3(0.3, 1.4, e - a), Vector3(x, 0.7, (a + e) / 2.0))
		# borda de la proa, en diagonal hasta la punta
		var p0 := Vector3(cx + sd * (hw - 0.12), 0, z1 - bow)
		var p1 := Vector3(cx, 0, z1)
		var bow_wall := Builder.part(Builder.box(Vector3(0.24, bh, p0.distance_to(p1))), HULL, (p0 + p1) / 2.0 + Vector3(0, bh / 2.0, 0))
		bow_wall.rotation.y = atan2(p1.x - p0.x, p1.z - p0.z)
		n.add_child(bow_wall)
		_box_shape(body, Vector3(0.3, 1.4, p0.distance_to(p1)), (p0 + p1) / 2.0 + Vector3(0, 0.7, 0), atan2(p1.x - p0.x, p1.z - p0.z))
	# popa
	n.add_child(Builder.part(Builder.box(Vector3(beam, bh, 0.24)), HULL, Vector3(cx, bh / 2.0, z0 + 0.12)))
	_box_shape(body, Vector3(beam, 1.4, 0.3), Vector3(cx, 0.7, z0 + 0.12))
	# pasarela al muelle
	var gx := cx + side * (hw + 1.6)
	n.add_child(Builder.part(Builder.box(Vector3(3.4, 0.08, float(gw[1]) - float(gw[0]) - 0.4)), PLANK, Vector3(gx, 0.09, (float(gw[0]) + float(gw[1])) / 2.0)))
	for z in [float(gw[0]) + 0.3, float(gw[1]) - 0.3]:
		var rail := Builder.part(Builder.box(Vector3(3.4, 0.05, 0.05)), Color("b8b0a0"), Vector3(gx, 0.9, z))
		n.add_child(rail)
	# puente de mando a popa (con choque)
	var bz := z0 + 3.2
	n.add_child(Builder.part(Builder.box(Vector3(beam - 1.6, 2.6, 4.6)), Color("d8d2c4"), Vector3(cx, 1.3, bz)))
	n.add_child(Builder.part(Builder.box(Vector3(beam - 2.6, 1.3, 3.4)), Color("cfc8b8"), Vector3(cx, 3.25, bz - 0.2)))
	n.add_child(Builder.part(Builder.box(Vector3(beam - 2.5, 0.12, 3.7)), RUST, Vector3(cx, 3.95, bz - 0.2)))
	for k in 4:   # ventanas
		n.add_child(Builder.part(Builder.box(Vector3(0.7, 0.45, 0.05)), Color("2a3a44"), Vector3(cx - 1.35 + k * 0.9, 3.35, bz + 1.52)))
	n.add_child(Builder.part(Builder.box(Vector3(0.9, 1.8, 0.05)), Color("3d4a52"), Vector3(cx, 0.9, bz + 2.32)))   # puerta (cerrada)
	for k in 3:   # manchas de óxido
		n.add_child(Builder.part(Builder.box(Vector3(0.18, 0.9, 0.04)), RUST, Vector3(cx - 2.0 + k * 1.6, 1.8, bz + 2.31)))
	n.add_child(Builder.part(Builder.cyl(0.08, 0.08, 2.2), Color("4a4f53"), Vector3(cx + 0.8, 5.0, bz - 0.4)))   # mástil de antenas
	_box_shape(body, Vector3(beam - 1.6, 3.0, 4.6), Vector3(cx, 1.5, bz))
	# grúa de carga a proa de la escotilla
	var hz := float(s.get("hatch_z", mid))
	var crane := Vector3(cx + 2.3 * -side, 0, hz + 3.6)
	n.add_child(Builder.part(Builder.cyl(0.22, 0.26, 4.2), Color("c9a12a"), crane + Vector3(0, 2.1, 0)))
	var boom := Builder.part(Builder.box(Vector3(0.18, 0.18, 5.0)), Color("c9a12a"), crane + Vector3(0, 3.9, -2.2))
	boom.rotation.x = 0.35
	n.add_child(boom)
	_box_shape(body, Vector3(0.6, 3.0, 0.6), crane + Vector3(0, 1.5, 0))
	# bote salvavidas colgado en la banda de mar
	var lb := Vector3(cx - side * (hw + 0.4), 1.6, bz + 4.6)
	n.add_child(Builder.part(Builder.box(Vector3(0.9, 0.5, 3.2)), Color("d86a2a"), lb))
	n.add_child(Builder.part(Builder.box(Vector3(0.95, 0.08, 3.25)), Color("e8e2d0"), lb + Vector3(0, 0.25, 0)))
	# cabos y cajas sueltas
	for k in 3:
		n.add_child(Builder.part(Builder.box(Vector3(0.8, 0.6, 0.8)), Color("7a5634").darkened(0.08 * k), Vector3(cx + side * 1.6, 0.4, z1 - bow - 2.0 - k * 0.95)))
	_box_shape(body, Vector3(1.0, 1.0, 3.0), Vector3(cx + side * 1.6, 0.5, z1 - bow - 2.95))


## Faro blanco y rojo sobre unas rocas, con la lámpara encendida.
static var _lit := true


## Barco dañado (vías de agua tapadas con nada, chapas sueltas y mancha de aceite) o arreglado (luces y bandera).
static func _ship_state(n: Node3D, s: Dictionary, fixed: bool) -> void:
	var cx := float(s["x"])
	var z0 := float(s["z0"])
	var z1 := float(s["z1"])
	var hw := float(s.get("beam", 8.0)) / 2.0
	if not fixed:
		for k in 3:   # agujeros en el casco, por el lado del mar
			var z := z0 + 4.0 + k * (z1 - z0 - 10.0) / 2.0
			n.add_child(Builder.part(Builder.box(Vector3(0.06, 0.9 - k * 0.2, 1.3 + k * 0.3)), Color("15181a"), Vector3(cx - hw - 0.03, 0.35, z)))
			n.add_child(Builder.part(Builder.box(Vector3(0.05, 0.12, 1.6)), Color("6e4630"), Vector3(cx - hw - 0.05, 0.85, z + 0.2)))
		for k in 4:   # tablas y chapas flotando
			n.add_child(Builder.part(Builder.box(Vector3(0.3, 0.06, 1.2)), Color("6e5236").darkened(0.1 * k), Vector3(cx - hw - 2.0 - k * 0.9, -0.05, z0 + 6.0 + k * 3.1)))
		var oil := Builder.part(Builder.cyl(3.0, 3.0, 0.02), Color(0.08, 0.08, 0.1, 0.55), Vector3(cx - hw - 3.0, -0.02, (z0 + z1) * 0.5))
		n.add_child(oil)
	else:
		for z in [z0 + 2.0, z1 - 6.0]:   # farolillos encendidos
			n.add_child(Builder.part(Builder.box(Vector3(0.25, 0.35, 0.25)), Color(1.0, 0.85, 0.45), Vector3(cx + hw - 0.3, 1.9, z), 2.0))
		var mast := Vector3(cx, 0, (z0 + z1) * 0.5)
		n.add_child(Builder.part(Builder.cyl(0.06, 0.06, 1.0), Color("2f3336"), mast + Vector3(0, 7.2, 0)))
		n.add_child(Builder.part(Builder.box(Vector3(0.05, 0.6, 1.0)), Color("d4402e"), mast + Vector3(0, 7.5, 0.5)))


static func _lighthouse(n: Node3D, body: StaticBody3D, p: Vector3) -> void:
	for k in 5:
		var a := float(k) * TAU / 5.0
		n.add_child(Builder.part(Builder.box(Vector3(2.2, 1.0, 2.0)), Color("7d786c").darkened(0.05 * (k % 3)), p + Vector3(cos(a) * 1.8, 0.3, sin(a) * 1.8)))
	for k in 6:
		var col := Color("efe9dc") if k % 2 == 0 else Color("b8322a")
		var r := 1.5 - k * 0.12
		n.add_child(Builder.part(Builder.cyl(r - 0.06, r, 1.4), col, p + Vector3(0, 0.7 + k * 1.4, 0)))
	n.add_child(Builder.part(Builder.cyl(1.0, 1.0, 0.15), Color("2f3336"), p + Vector3(0, 8.95, 0)))
	# la linterna: apagada y con los cristales rotos hasta que Marina la arregla (GS.repairs.faro)
	if _lit:
		n.add_child(Builder.part(Builder.cyl(0.6, 0.6, 1.0), Color(1.0, 0.92, 0.6), p + Vector3(0, 9.5, 0), 2.5))
	else:
		n.add_child(Builder.part(Builder.cyl(0.6, 0.6, 1.0), Color("39434a"), p + Vector3(0, 9.5, 0)))
		for k in 3:
			n.add_child(Builder.part(Builder.box(Vector3(0.3, 0.4, 0.05)), Color("1a1e21"), p + Vector3(cos(k * 2.1) * 0.61, 9.5 + (k - 1) * 0.2, sin(k * 2.1) * 0.61)))
	n.add_child(Builder.part(Builder.cyl(0.05, 0.75, 0.6), Color("b8322a"), p + Vector3(0, 10.3, 0)))
	_box_shape(body, Vector3(3.2, 6.0, 3.2), p + Vector3(0, 3.0, 0))


## Barca de pesca varada en la arena (o flotando si `afloat`).
static func _boat(n: Node3D, p: Vector3, rot: float, afloat: bool) -> void:
	var g := Node3D.new()
	g.position = p + Vector3(0, -0.15 if afloat else 0.0, 0)
	g.rotation = Vector3(0, rot, 0.0 if afloat else 0.18)
	n.add_child(g)
	g.add_child(Builder.part(Builder.box(Vector3(1.5, 0.55, 3.6)), Color("3d6a8a"), Vector3(0, 0.3, 0)))
	g.add_child(Builder.part(Builder.box(Vector3(1.56, 0.1, 3.66)), Color("e8e2d0"), Vector3(0, 0.58, 0)))
	g.add_child(Builder.part(Builder.box(Vector3(1.3, 0.05, 3.3)), Color("8a6a46"), Vector3(0, 0.45, 0)))
	g.add_child(Builder.part(Builder.box(Vector3(1.3, 0.08, 0.3)), Color("6e5236"), Vector3(0, 0.55, 0.3)))
	for k in 4:   # punta de proa
		g.add_child(Builder.part(Builder.box(Vector3(1.5 * (1.0 - k * 0.22), 0.55, 0.25)), Color("3d6a8a"), Vector3(0, 0.3, 1.9 + k * 0.22)))


static func _box_shape(body: StaticBody3D, size: Vector3, pos: Vector3, rot_y := 0.0) -> void:
	var sh := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	sh.shape = b
	sh.position = pos
	sh.rotation.y = rot_y
	body.add_child(sh)
