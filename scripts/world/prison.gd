class_name Prison
## Penal de Sierra Quebrada (mega evento cooperativo «Motín en el Penal»): muro de hormigón con concertina, cuatro
## torres de vigilancia, la cancela principal arrancada (al sur), alcantarilla al noroeste, generador con focos y la
## valla eléctrica de la entrada. Los edificios (módulos de celdas, armería, despacho del alcaide, almacén) van en
## "houses" de maps.json con sus distribuciones de RouteBuilder.LAYOUTS. cfg = maps.json → "prison".
## Devuelve las zonas sin recursos ni bichos ([centro, radio]).

const CONCRETE := Color("8f8b82")
const DARK := Color("4a4d50")


static func build(root: Node3D, cfg: Dictionary) -> Array:
	var keep: Array = []
	var r: Array = cfg.get("rect", [-30, -30, 30, 24])
	var x0 := float(r[0])
	var z0 := float(r[1])
	var x1 := float(r[2])
	var z1 := float(r[3])
	var gate: Array = cfg.get("gate", [-4, 4])
	var deco := Node3D.new()
	deco.name = "Penal"
	var body := StaticBody3D.new()
	body.name = "MuroPenal"
	body.add_to_group("obstacle")
	root.add_child(body)
	_wall(deco, body, Vector2(x0, z0), Vector2(x1, z0), [])
	_wall(deco, body, Vector2(x0, z0), Vector2(x0, z1), [])
	_wall(deco, body, Vector2(x1, z0), Vector2(x1, z1), [])
	_wall(deco, body, Vector2(x0, z1), Vector2(x1, z1), [gate])
	# cancela arrancada: una hoja tirada en el suelo y la otra colgando torcida
	var gx0 := float(gate[0])
	var gx1 := float(gate[1])
	for x in [gx0 - 0.3, gx1 + 0.3]:
		deco.add_child(Builder.part(Builder.box(Vector3(0.6, 5.0, 0.6)), CONCRETE.darkened(0.1), Vector3(x, 2.5, z1)))
	var leaf := _gate_leaf(gx1 - gx0)
	leaf.position = Vector3(gx0 + 1.0, 0.08, z1 + 2.4)
	leaf.rotation = Vector3(-PI / 2.0 + 0.05, 0.35, 0)
	deco.add_child(leaf)
	var leaf2 := _gate_leaf((gx1 - gx0) / 2.0)
	leaf2.position = Vector3(gx1, 0, z1)
	leaf2.rotation = Vector3(0, -1.9, 0.18)
	deco.add_child(leaf2)
	var sign_ := Label3D.new()
	sign_.text = str(cfg.get("name", "PENAL DE SIERRA QUEBRADA"))
	sign_.font_size = 90
	sign_.pixel_size = 0.009
	sign_.modulate = Color("e6e0cf")
	sign_.outline_size = 10
	sign_.outline_modulate = Color("1a1814")
	sign_.position = Vector3((gx0 + gx1) / 2.0, 4.6, z1 + 0.35)
	root.add_child(sign_)
	deco.add_child(Builder.part(Builder.box(Vector3(gx1 - gx0 + 3.0, 0.9, 0.2)), DARK, Vector3((gx0 + gx1) / 2.0, 4.6, z1 + 0.2)))
	# torres de vigilancia en las esquinas
	for p in [[x0, z0], [x1, z0], [x0, z1], [x1, z1]]:
		_tower(deco, body, Vector3(float(p[0]), 0, float(p[1])))
	# carretera de entrada (fuera del muro, hacia el sur)
	deco.add_child(Builder.part(Builder.box(Vector3(9.0, 0.03, 30.0)), Color("4b4a46"), Vector3(0, 0.02, z1 + 16.0)))
	for k in 6:
		deco.add_child(Builder.part(Builder.box(Vector3(0.25, 0.035, 2.0)), Color("d6cfb8"), Vector3(0, 0.03, z1 + 4.0 + k * 5.0)))
	# alcantarilla (por ahí salen a partir de la oleada 8)
	var sw: Array = cfg.get("sewer", [-24, -25])
	var swp := Vector3(float(sw[0]), 0, float(sw[1]))
	deco.add_child(Builder.part(Builder.cyl(1.0, 1.0, 0.12), Color("2c2d2e"), swp + Vector3(0, 0.06, 0)))
	for k in 5:
		deco.add_child(Builder.part(Builder.box(Vector3(1.7, 0.05, 0.08)), Color("55585a"), swp + Vector3(0, 0.13, -0.7 + k * 0.35)))
	keep.append([swp, 3.0])
	# focos del patio (se encienden con el generador): postes con un cabezal
	for fp in cfg.get("lights", []):
		var p := Vector3(float(fp[0]), 0, float(fp[1]))
		deco.add_child(Builder.part(Builder.cyl(0.08, 0.1, 6.0), DARK, p + Vector3(0, 3.0, 0)))
		deco.add_child(Builder.part(Builder.box(Vector3(0.7, 0.35, 0.45)), Color("3a3c3e"), p + Vector3(0, 6.0, 0)))
		_coll(body, Vector3(0.3, 6.0, 0.3), p + Vector3(0, 3.0, 0), 0.0)
		keep.append([p, 1.5])
	# patio: líneas pintadas y bancos de hormigón
	deco.add_child(Builder.part(Builder.box(Vector3(30.0, 0.02, 0.15)), Color("c9c2a8"), Vector3(0, 0.025, 10.0)))
	deco.add_child(Builder.part(Builder.box(Vector3(0.15, 0.02, 12.0)), Color("c9c2a8"), Vector3(0, 0.025, 10.0)))
	root.add_child(Builder.merge(deco))
	return keep


static func _gate_leaf(w: float) -> Node3D:
	var n := Node3D.new()
	var bar := Color("3e4245")
	n.add_child(Builder.part(Builder.box(Vector3(w, 0.12, 0.12)), bar, Vector3(w / 2.0, 0.1, 0)))
	n.add_child(Builder.part(Builder.box(Vector3(w, 0.12, 0.12)), bar, Vector3(w / 2.0, 3.6, 0)))
	for k in int(w / 0.35):
		n.add_child(Builder.part(Builder.box(Vector3(0.06, 3.6, 0.06)), bar.lightened(0.08), Vector3(0.15 + k * 0.35, 1.85, 0)))
	return n


## Tramo de muro de hormigón (0,6 m de grueso, 4,2 m de alto) con su concertina arriba.
static func _wall(deco: Node3D, body: StaticBody3D, a: Vector2, b: Vector2, gaps: Array) -> void:
	var along_x := absf(b.x - a.x) > absf(b.y - a.y)
	var s0 := minf(a.x, b.x) if along_x else minf(a.y, b.y)
	var s1 := maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
	var fixed := a.y if along_x else a.x
	var cuts: Array = [s0]
	for g in gaps:
		cuts.append(float(g[0]))
		cuts.append(float(g[1]))
	cuts.append(s1)
	for i in range(0, cuts.size(), 2):
		var c0 := float(cuts[i])
		var c1 := float(cuts[i + 1])
		if c1 - c0 < 0.5:
			continue
		var ln := c1 - c0
		var midc := (c0 + c1) / 2.0
		var at := Vector3(midc, 0, fixed) if along_x else Vector3(fixed, 0, midc)
		var n := Node3D.new()
		n.position = at
		n.rotation.y = 0.0 if along_x else PI / 2.0
		deco.add_child(n)
		n.add_child(Builder.part(Builder.box(Vector3(ln, 4.2, 0.6)), CONCRETE, Vector3(0, 2.1, 0)))
		n.add_child(Builder.part(Builder.box(Vector3(ln, 0.25, 0.7)), CONCRETE.darkened(0.12), Vector3(0, 4.25, 0)))
		n.add_child(Builder.part(Builder.box(Vector3(ln, 0.5, 0.62)), CONCRETE.darkened(0.22), Vector3(0, 0.25, 0)))   # zócalo sucio
		var k := 0.0
		while k < ln:   # concertina: rollos de alambre sobre el muro
			var ring := Builder.part(Builder.cyl(0.22, 0.22, 0.03), Color("8d9196"), Vector3(-ln / 2.0 + k, 4.6, 0))
			ring.rotation.z = PI / 2.0
			n.add_child(ring)
			k += 0.45
		_coll(body, Vector3(ln, 4.6, 0.8) if along_x else Vector3(0.8, 4.6, ln), (Vector3(midc, 2.3, fixed) if along_x else Vector3(fixed, 2.3, midc)), 0.0)


static func _tower(deco: Node3D, body: StaticBody3D, p: Vector3) -> void:
	var t := Node3D.new()
	t.position = p
	deco.add_child(t)
	var h := 6.5
	t.add_child(Builder.part(Builder.box(Vector3(2.2, h, 2.2)), CONCRETE.darkened(0.05), Vector3(0, h / 2.0, 0)))
	t.add_child(Builder.part(Builder.box(Vector3(3.2, 0.25, 3.2)), CONCRETE.darkened(0.2), Vector3(0, h, 0)))
	for k in 4:   # cabina con ventanas
		var piv := Node3D.new()
		piv.rotation.y = k * PI / 2.0
		t.add_child(piv)
		piv.add_child(Builder.part(Builder.box(Vector3(3.0, 0.9, 0.12)), CONCRETE, Vector3(0, h + 0.55, 1.5)))
		piv.add_child(Builder.part(Builder.box(Vector3(0.2, 1.2, 0.2)), DARK, Vector3(1.4, h + 1.6, 1.4)))
	t.add_child(Builder.part(Builder.box(Vector3(3.5, 0.2, 3.5)), DARK, Vector3(0, h + 2.3, 0)))
	_coll(body, Vector3(2.4, h, 2.4), p + Vector3(0, h / 2.0, 0), 0.0)


static func _coll(body: StaticBody3D, size: Vector3, pos: Vector3, rot: float) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	cs.rotation.y = rot
	body.add_child(cs)


## Generador del penal (se repara con chatarra; enciende focos y la valla eléctrica de la entrada).
static func generator_mesh(on: bool) -> Node3D:
	var n := Node3D.new()
	n.add_child(Builder.part(Builder.box(Vector3(1.8, 1.2, 1.0)), Color("6a7a52"), Vector3(0, 0.6, 0)))
	n.add_child(Builder.part(Builder.box(Vector3(1.9, 0.12, 1.1)), Color("4a5a3a"), Vector3(0, 1.26, 0)))
	n.add_child(Builder.part(Builder.cyl(0.08, 0.08, 0.7), Color("3a3a38"), Vector3(0.6, 1.6, 0.25)))
	n.add_child(Builder.part(Builder.box(Vector3(0.5, 0.4, 0.06)), Color("2a2c2e"), Vector3(-0.4, 0.8, -0.53)))
	n.add_child(Builder.part(Builder.sphere(0.07), Color(0.3, 1.0, 0.4) if on else Color(1.0, 0.2, 0.15), Vector3(-0.25, 0.9, -0.57), 3.0))
	return n
