class_name NuclearPlant
## La Central Nuclear ("plant" en maps.json): edificio del reactor con su cúpula, torres de refrigeración, sala de
## turbinas, parque de transformadores, valla perimetral con huecos, bidones de residuos y sacos terreros del
## control militar. La radiación y sus charcos van aparte (`world._build_radiation`).
##   "reactor": [x, z, radio]           "towers": [[x, z, radio]]      "turbines": [x, z, ancho, fondo]
##   "transformers": [x, z]             "drums": [[x, z]]              "sandbags": [[x, z]]
##   "fence": {"x0", "x1", "z0", "z1", "gaps": {"s"|"n"|"w"|"e": [[desde, hasta]]}}
## Devuelve las zonas que los árboles y las rocas deben dejar libres ([posición, radio]).

const CONCRETE := Color("bcb6a6")
const CONCRETE_D := Color("8f8a7c")
const STEEL := Color("6a6f72")
const HAZARD := Color("d9b21f")


static func build(root: Node3D, cfg: Dictionary) -> Array:
	var keep: Array = []
	var node := Node3D.new()
	node.name = "Central"
	root.add_child(node)
	var body := StaticBody3D.new()
	body.name = "CentralChoque"
	root.add_child(body)
	var re: Array = cfg.get("reactor", [])
	if re.size() == 3:
		var p := Vector3(float(re[0]), 0, float(re[1]))
		_reactor(node, body, p, float(re[2]))
		keep.append([p, float(re[2]) + 4.0])
	for t in cfg.get("towers", []):
		var p := Vector3(float(t[0]), 0, float(t[1]))
		_tower(node, body, p, float(t[2]))
		keep.append([p, float(t[2]) + 3.0])
	var tu: Array = cfg.get("turbines", [])
	if tu.size() == 4:
		var p := Vector3(float(tu[0]), 0, float(tu[1]))
		_turbines(node, body, p, float(tu[2]), float(tu[3]))
		keep.append([p, maxf(float(tu[2]), float(tu[3])) * 0.6])
	var tr: Array = cfg.get("transformers", [])
	if tr.size() == 2:
		var p := Vector3(float(tr[0]), 0, float(tr[1]))
		_transformers(node, body, p)
		keep.append([p, 8.0])
	var fe: Dictionary = cfg.get("fence", {})
	if not fe.is_empty():
		_fence(node, body, fe)
	for d in cfg.get("drums", []):
		var p := Vector3(float(d[0]), 0, float(d[1]))
		_drums(node, p)
		keep.append([p, 2.5])
	for s in cfg.get("sandbags", []):
		var p := Vector3(float(s[0]), 0, float(s[1]))
		_sandbags(node, body, p)
		keep.append([p, 3.0])
	Builder.merge(node)
	return keep


## Edificio del reactor: cilindro de hormigón con la cúpula, anillos, tuberías y el portón de la esclusa (al sur).
static func _reactor(n: Node3D, body: StaticBody3D, p: Vector3, r: float) -> void:
	n.add_child(Builder.part(Builder.cyl(r, r, 9.0), CONCRETE, p + Vector3(0, 4.5, 0)))
	var dome := Builder.part(Builder.sphere(r, r * 2.0), CONCRETE.lightened(0.08), p + Vector3(0, 9.0, 0))
	dome.scale = Vector3(1.0, 0.5, 1.0)
	n.add_child(dome)
	for y in [2.5, 6.0, 8.9]:
		n.add_child(Builder.part(Builder.cyl(r + 0.12, r + 0.12, 0.25), CONCRETE_D, p + Vector3(0, y, 0)))
	for k in 8:   # manchas de humedad y óxido en la pared
		var a := float(k) / 8.0 * TAU + 0.3
		var stain := Builder.part(Builder.box(Vector3(1.4, 2.5 + (k % 3), 0.05)), CONCRETE_D.darkened(0.1),
			p + Vector3(cos(a) * (r + 0.03), 3.8 + (k % 2), sin(a) * (r + 0.03)))
		stain.rotation.y = -a + PI / 2.0
		n.add_child(stain)
	# esclusa al sur: marco con franjas amarillas y negras
	var door := p + Vector3(0, 0, r)
	n.add_child(Builder.part(Builder.box(Vector3(4.4, 4.2, 1.2)), CONCRETE_D, door + Vector3(0, 2.1, 0.2)))
	n.add_child(Builder.part(Builder.box(Vector3(3.2, 3.4, 0.1)), STEEL, door + Vector3(0, 1.7, 0.82)))
	for k in 8:
		n.add_child(Builder.part(Builder.box(Vector3(0.4, 0.3, 0.12)), HAZARD if k % 2 == 0 else Color("1d1d1b"), door + Vector3(-1.4 + k * 0.4, 3.6, 0.83)))
	# tuberías gruesas hacia la sala de turbinas (al este)
	for y in [1.2, 2.2]:
		var pipe := Builder.part(Builder.cyl(0.4, 0.4, 10.0), Color("7a7f82"), p + Vector3(r + 4.5, y, -2.0 + y))
		pipe.rotation.z = PI / 2.0
		n.add_child(pipe)
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = 9.0
	cs.shape = c
	cs.position = p + Vector3(0, 4.5, 0)
	body.add_child(cs)
	_box_coll(body, Vector3(4.4, 4.2, 1.2), door + Vector3(0, 2.1, 0.2))


## Torre de refrigeración: hiperboloide de hormigón por tramos, con manchas y la boca negra arriba.
static func _tower(n: Node3D, body: StaticBody3D, p: Vector3, r: float) -> void:
	var radii := [1.0, 0.86, 0.75, 0.7, 0.72, 0.78]
	var seg := 2.8
	for k in radii.size():
		var rb: float = r * float(radii[k])
		var rt: float = r * float(radii[k + 1]) if k + 1 < radii.size() else r * 0.8
		n.add_child(Builder.part(Builder.cyl(rt, rb, seg), CONCRETE.darkened(0.03 * (k % 2)), p + Vector3(0, seg * (k + 0.5), 0)))
	var h := seg * radii.size()
	n.add_child(Builder.part(Builder.cyl(r * 0.8 - 0.4, r * 0.8 - 0.4, 0.1), Color("1c1d1c"), p + Vector3(0, h + 0.02, 0)))
	for k in 12:   # patas de la base
		var a := float(k) / 12.0 * TAU
		n.add_child(Builder.part(Builder.box(Vector3(0.5, 1.4, 0.5)), CONCRETE_D, p + Vector3(cos(a) * (r - 0.2), 0.7, sin(a) * (r - 0.2))))
	for k in 5:
		var a := float(k) / 5.0 * TAU + 0.8
		var rr := r * 0.88
		var s := Builder.part(Builder.box(Vector3(1.2, 4.0, 0.05)), CONCRETE_D.darkened(0.08), p + Vector3(cos(a) * rr, 5.0, sin(a) * rr))
		s.rotation.y = -a + PI / 2.0
		n.add_child(s)
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r * 0.92
	c.height = 6.0
	cs.shape = c
	cs.position = p + Vector3(0, 3.0, 0)
	body.add_child(cs)


## Sala de turbinas: nave larga de chapa con costillas, portones y ventanales.
static func _turbines(n: Node3D, body: StaticBody3D, p: Vector3, w: float, d: float) -> void:
	var wall := Color("9a9890")
	n.add_child(Builder.part(Builder.box(Vector3(w, 6.5, d)), wall, p + Vector3(0, 3.25, 0)))
	n.add_child(Builder.part(Builder.box(Vector3(w + 0.4, 0.3, d + 0.4)), Color("5a5f62"), p + Vector3(0, 6.6, 0)))
	var x := -w / 2.0 + 2.0
	while x < w / 2.0:
		for sz in [-1.0, 1.0]:
			n.add_child(Builder.part(Builder.box(Vector3(0.3, 6.5, 0.15)), wall.darkened(0.15), p + Vector3(x, 3.25, sz * (d / 2.0 + 0.05))))
			n.add_child(Builder.part(Builder.box(Vector3(2.4, 0.8, 0.06)), Color("2e3a40"), p + Vector3(x + 1.6, 5.2, sz * (d / 2.0 + 0.04))))
		x += 4.0
	for k in 2:   # portones del lado sur
		var dx := -w / 4.0 + k * w / 2.0
		n.add_child(Builder.part(Builder.box(Vector3(4.0, 4.5, 0.08)), Color("6a6f72"), p + Vector3(dx, 2.25, d / 2.0 + 0.06)))
		for s in 6:
			n.add_child(Builder.part(Builder.box(Vector3(4.0, 0.05, 0.1)), Color("4a4f52"), p + Vector3(dx, 0.6 + s * 0.7, d / 2.0 + 0.08)))
	_box_coll(body, Vector3(w, 6.5, d), p + Vector3(0, 3.25, 0))


## Parque de transformadores: tres transformadores con aletas y aisladores, y una torre de alta tensión.
static func _transformers(n: Node3D, body: StaticBody3D, p: Vector3) -> void:
	for k in 3:
		var c := p + Vector3(-5.0 + k * 5.0, 0, 0)
		n.add_child(Builder.part(Builder.box(Vector3(2.6, 0.3, 2.0)), CONCRETE_D, c + Vector3(0, 0.15, 0)))
		n.add_child(Builder.part(Builder.box(Vector3(2.0, 2.0, 1.4)), Color("5a6a5c"), c + Vector3(0, 1.3, 0)))
		for f in 6:
			n.add_child(Builder.part(Builder.box(Vector3(0.05, 1.6, 0.4)), Color("4a584c"), c + Vector3(-0.75 + f * 0.3, 1.3, 0.9)))
		for z in [-0.4, 0.0, 0.4]:
			n.add_child(Builder.part(Builder.cyl(0.08, 0.12, 0.9), Color("7a4a2a"), c + Vector3(0.5, 2.75, z)))
		_box_coll(body, Vector3(2.4, 2.4, 2.0), c + Vector3(0, 1.2, 0))
	var pylon := p + Vector3(9.0, 0, -2.0)
	for dx in [-1.0, 1.0]:
		for dz in [-1.0, 1.0]:
			var leg := Builder.part(Builder.box(Vector3(0.18, 12.0, 0.18)), STEEL, pylon + Vector3(dx * 0.6, 6.0, dz * 0.6))
			leg.rotation = Vector3(dz * 0.05, 0, -dx * 0.05)
			n.add_child(leg)
	for y in [8.0, 10.5]:
		n.add_child(Builder.part(Builder.box(Vector3(6.0, 0.18, 0.18)), STEEL, pylon + Vector3(0, y, 0)))
	_box_coll(body, Vector3(2.0, 4.0, 2.0), pylon + Vector3(0, 2.0, 0))


## Valla perimetral (postes, malla y alambre de espino) con choque, salvo en los huecos.
static func _fence(n: Node3D, body: StaticBody3D, f: Dictionary) -> void:
	var x0 := float(f["x0"])
	var x1 := float(f["x1"])
	var z0 := float(f["z0"])
	var z1 := float(f["z1"])
	var gaps: Dictionary = f.get("gaps", {})
	_fence_line(n, body, Vector2(x0, z1), Vector2(x1, z1), gaps.get("s", []), true)
	_fence_line(n, body, Vector2(x0, z0), Vector2(x1, z0), gaps.get("n", []), true)
	_fence_line(n, body, Vector2(x0, z0), Vector2(x0, z1), gaps.get("w", []), false)
	_fence_line(n, body, Vector2(x1, z0), Vector2(x1, z1), gaps.get("e", []), false)


static func _fence_line(n: Node3D, body: StaticBody3D, a: Vector2, b: Vector2, gaps: Array, along_x: bool) -> void:
	var lo := a.x if along_x else a.y
	var hi := b.x if along_x else b.y
	var cuts: Array = [lo]
	var gs := gaps.duplicate()
	gs.sort_custom(func(p, q): return float(p[0]) < float(q[0]))
	for g in gs:
		cuts.append(float(g[0]))
		cuts.append(float(g[1]))
	cuts.append(hi)
	var k := 0
	while k + 1 < cuts.size():
		var s0: float = cuts[k]
		var s1: float = cuts[k + 1]
		k += 2
		if s1 - s0 < 0.5:
			continue
		var mid := (s0 + s1) / 2.0
		var L := s1 - s0
		var c := Vector3(mid, 0, a.y) if along_x else Vector3(a.x, 0, mid)
		var sz := Vector3(L, 0, 0.06) if along_x else Vector3(0.06, 0, L)
		var t := s0
		while t <= s1 + 0.01:
			var pp := Vector3(t, 0, a.y) if along_x else Vector3(a.x, 0, t)
			n.add_child(Builder.part(Builder.box(Vector3(0.1, 2.4, 0.1)), STEEL, pp + Vector3(0, 1.2, 0)))
			t += 3.0
		for y in [0.3, 1.0, 1.7, 2.3, 2.45]:
			n.add_child(Builder.part(Builder.box(Vector3(maxf(sz.x, 0.03), 0.03, maxf(sz.z, 0.03))), Color("8a8e90"), c + Vector3(0, y, 0)))
		for y in [0.65, 1.35]:   # malla: franjas más tupidas
			n.add_child(Builder.part(Builder.box(Vector3(maxf(sz.x, 0.02), 0.25, maxf(sz.z, 0.02))), Color("7a7e80"), c + Vector3(0, y, 0)))
		_box_coll(body, Vector3(maxf(sz.x, 0.3), 2.4, maxf(sz.z, 0.3)), c + Vector3(0, 1.2, 0))


## Bidones amarillos de residuos, alguno tumbado y con la tapa roja.
static func _drums(n: Node3D, p: Vector3) -> void:
	var spots := [[1.2, 0.6, false], [1.8, -0.3, false], [0.9, -1.0, true], [-1.3, 0.8, false], [-1.0, -0.6, true]]
	for s in spots:
		var c := p + Vector3(float(s[0]), 0, float(s[1]))
		var dr := Builder.part(Builder.cyl(0.3, 0.3, 0.9), HAZARD.darkened(0.1), c + Vector3(0, 0.45, 0))
		var band := Builder.part(Builder.cyl(0.31, 0.31, 0.12), Color("1d1d1b"), c + Vector3(0, 0.5, 0))
		if bool(s[2]):
			dr.rotation.x = PI / 2.0
			dr.position.y = 0.3
			band.rotation.x = PI / 2.0
			band.position.y = 0.3
		n.add_child(dr)
		n.add_child(band)


## Muro de sacos terreros del control militar.
static func _sandbags(n: Node3D, body: StaticBody3D, p: Vector3) -> void:
	for row in 3:
		for k in 5:
			var s := Builder.part(Builder.box(Vector3(0.75, 0.3, 0.45)), Color("9a8a62").darkened(0.05 * ((k + row) % 3)),
				p + Vector3(-1.6 + k * 0.8 + (0.4 if row % 2 == 1 else 0.0), 0.15 + row * 0.3, 0))
			n.add_child(s)
	_box_coll(body, Vector3(4.0, 0.9, 0.5), p + Vector3(0.2, 0.45, 0))


static func _box_coll(body: StaticBody3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	body.add_child(cs)
