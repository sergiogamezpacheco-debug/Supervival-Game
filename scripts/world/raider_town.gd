class_name RaiderTown
## El Desguace: el pueblo de los Chatarreros (parte III). Muralla de coches aplastados y chapas con pinchos, torres
## de andamio con vigías (los pone world._spawn_creatures: grupo con "on_towers"), puerta entre dos autobuses
## quemados, grúa con un coche colgando, montañas de chatarra, bidones con fuego, jaulas con presos y el garaje
## con sus coches blindados. Las casuchas y la nave del jefe van en "houses" (muebles registrables).
## cfg = maps.json → "raider_town". Devuelve las zonas sin recursos ni bichos ([centro, radio]).

const CAR_COLS := [Color("8a4a2a"), Color("5d646a"), Color("6d5a3a"), Color("4a5a6a"), Color("7a3a2a"), Color("6a6e58"), Color("8a7a5a")]
const RUST := Color("8a4a2a")


static func build(root: Node3D, cfg: Dictionary) -> Array:
	var keep: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	var r: Array = cfg.get("rect", [-46, -52, 46, 34])
	var x0 := float(r[0])
	var z0 := float(r[1])
	var x1 := float(r[2])
	var z1 := float(r[3])
	var gate: Array = cfg.get("gate", [-6, 6])
	var deco := Node3D.new()
	deco.name = "Desguace"
	root.add_child(deco)
	var body := StaticBody3D.new()
	body.name = "Muralla"
	body.add_to_group("obstacle")
	root.add_child(body)
	_wall(deco, body, Vector2(x0, z0), Vector2(x1, z0), [], rng)
	_wall(deco, body, Vector2(x0, z0), Vector2(x0, z1), [], rng)
	_wall(deco, body, Vector2(x1, z0), Vector2(x1, z1), [], rng)
	_wall(deco, body, Vector2(x0, z1), Vector2(x1, z1), [gate], rng)
	# puerta: dos autobuses quemados en ángulo y un cartel pintado
	var gx0 := float(gate[0])
	var gx1 := float(gate[1])
	for side in [-1.0, 1.0]:
		var bx: float = (gx0 if side < 0 else gx1) + side * 2.0
		var bus := Node3D.new()
		bus.position = Vector3(bx, 0, z1 + 3.0)
		bus.rotation.y = side * 0.5
		deco.add_child(bus)
		_bus(bus)
		_coll(body, Vector3(2.6, 3.0, 9.0), bus.position + Vector3(0, 1.5, 0), side * 0.5)
	for x in [gx0 - 0.2, gx1 + 0.2]:
		deco.add_child(Builder.part(Builder.box(Vector3(0.3, 6.0, 0.3)), Color("3a3d40"), Vector3(x, 3.0, z1)))
	deco.add_child(Builder.part(Builder.box(Vector3(gx1 - gx0 + 1.0, 1.3, 0.12)), Color("5d4a36"), Vector3((gx0 + gx1) / 2.0, 5.4, z1)))
	var sign_ := Label3D.new()
	sign_.text = str(cfg.get("name", "EL DESGUACE"))
	sign_.font_size = 110
	sign_.pixel_size = 0.009
	sign_.modulate = Color("d9443c")
	sign_.outline_size = 12
	sign_.outline_modulate = Color("1a1410")
	sign_.position = Vector3((gx0 + gx1) / 2.0, 5.4, z1 + 0.1)
	deco.add_child(sign_)
	# torres de andamio con su vigía (la criatura la pone el mundo)
	for t in cfg.get("towers", []):
		_tower(deco, body, Vector3(float(t[0]), 0, float(t[1])))
	# montañas de coches aplastados
	for pile in cfg.get("car_piles", []):
		var pp := Vector3(float(pile[0]), 0, float(pile[1]))
		_car_pile(deco, body, pp, float(pile[2]), int(pile[3]), rng)
		keep.append([pp, 4.0])
	# grúa con un coche colgando
	if cfg.has("crane"):
		var c: Array = cfg["crane"]
		_crane(deco, body, Vector3(float(c[0]), 0, float(c[1])), rng)
		keep.append([Vector3(float(c[0]), 0, float(c[1])), 4.0])
	# bidones con fuego (luz solo en algunos: el móvil no va sobrado)
	var lit := 0
	for b in cfg.get("fire_barrels", []):
		_fire_barrel(deco, body, Vector3(float(b[0]), 0, float(b[1])), lit < 4)
		lit += 1
	# jaulas con presos
	for cg in cfg.get("cages", []):
		var cp := Vector3(float(cg[0]), 0, float(cg[1]))
		var cage := Node3D.new()
		cage.position = cp
		deco.add_child(cage)
		for k in 4:
			var piv := Node3D.new()
			piv.rotation.y = k * PI / 2.0
			cage.add_child(piv)
			RouteBuilder.prop(piv, "barrotes", Vector3(0, 0, 1.65), 0.0)
		cage.add_child(Builder.part(Builder.box(Vector3(3.4, 0.1, 3.4)), Color("3a3d40"), Vector3(0, 2.5, 0)))
		var pr := Npc.new("preso", {"work": "sit"})
		pr.position = Vector3(0.3, 0, 0.2)
		pr.rotation.y = float(cg[2]) * PI / 2.0
		cage.add_child(pr)
		keep.append([cp, 3.0])
	# garaje: tejadillo de chapa con coches blindados aparcados
	if cfg.has("garage"):
		var g: Array = cfg["garage"]
		var gn := Node3D.new()
		gn.position = Vector3(float(g[0]), 0, float(g[1]))
		gn.rotation.y = float(g[2]) * PI / 2.0
		deco.add_child(gn)
		for x in [-6.0, 6.0]:
			for z in [-3.5, 3.5]:
				gn.add_child(Builder.part(Builder.box(Vector3(0.25, 4.0, 0.25)), Color("4a4f54"), Vector3(x, 2.0, z)))
		gn.add_child(Builder.part(Builder.box(Vector3(13.0, 0.12, 8.0)), RUST, Vector3(0, 4.0, 0)))
		for x in [-3.0, 3.0]:
			var car := VehicleModels.armored_car(false, false, false)
			car.position = Vector3(x, 0, 0)
			gn.add_child(car)
		var gb := StaticBody3D.new()
		gn.add_child(gb)
		for x in [-3.0, 3.0]:
			_coll(gb, Vector3(2.3, 2.0, 4.8), Vector3(x, 1.0, 0), 0.0)
		keep.append([gn.position, 8.0])
	keep.append([Vector3((x0 + x1) / 2.0, 0, (z0 + z1) / 2.0), maxf(x1 - x0, z1 - z0) * 0.25])
	return keep


## Un lado de la muralla: tramos de coches apilados y de chapas con pinchos (colisión entera menos los huecos).
static func _wall(deco: Node3D, body: StaticBody3D, a: Vector2, b: Vector2, gaps: Array, rng: RandomNumberGenerator) -> void:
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
		var s := c0
		var k := 0
		while s < c1 - 0.3:
			var seg := minf(4.4, c1 - s)
			var mid := s + seg / 2.0
			var at := Vector3(mid, 0, fixed) if along_x else Vector3(fixed, 0, mid)
			var rot := 0.0 if along_x else PI / 2.0
			var n := Node3D.new()
			n.position = at
			n.rotation.y = rot
			deco.add_child(n)
			if k % 3 != 2:   # dos coches aplastados uno encima de otro
				for lv in 2:
					var cc: Color = CAR_COLS[rng.randi() % CAR_COLS.size()]
					var cb := Builder.part(Builder.box(Vector3(minf(seg, 4.2) - 0.1, 1.25, 1.9)), cc, Vector3(rng.randf_range(-0.2, 0.2), 0.63 + lv * 1.25, rng.randf_range(-0.15, 0.15)))
					cb.rotation.y = rng.randf_range(-0.06, 0.06)
					n.add_child(cb)
					n.add_child(Builder.part(Builder.box(Vector3(minf(seg, 4.2) * 0.5, 0.35, 1.5)), cc.darkened(0.25), Vector3(0, 1.4 + lv * 1.25, 0)))
				n.add_child(Builder.part(Builder.box(Vector3(seg, 0.6, 0.12)), RUST.darkened(0.1), Vector3(0, 3.0, 0)))
			else:   # chapas de colores clavadas a postes
				for pk in 3:
					var pc: Color = [RUST, Color("6d757b"), Color("7a6a4a")][pk]
					var pl := Builder.part(Builder.box(Vector3(seg / 3.0 - 0.05, 3.3, 0.08)), pc.darkened(rng.randf_range(0.0, 0.2)), Vector3(-seg / 3.0 + pk * seg / 3.0, 1.65, 0))
					pl.rotation.z = rng.randf_range(-0.04, 0.04)
					n.add_child(pl)
				for px in [-seg / 2.0, seg / 2.0]:
					n.add_child(Builder.part(Builder.box(Vector3(0.18, 3.6, 0.18)), Color("3a3d40"), Vector3(px, 1.8, 0.1)))
			for sx in range(int(seg)):   # pinchos de varilla arriba
				var sp := Builder.part(Builder.cyl(0.0, 0.04, 0.6), Color("4a4f54"), Vector3(-seg / 2.0 + 0.5 + sx, 3.5, 0))
				sp.rotation.z = rng.randf_range(-0.3, 0.3)
				n.add_child(sp)
			s += seg
			k += 1
		var ln := c1 - c0
		var midc := (c0 + c1) / 2.0
		_coll(body, Vector3(ln, 3.8, 2.2) if along_x else Vector3(2.2, 3.8, ln), (Vector3(midc, 1.9, fixed) if along_x else Vector3(fixed, 1.9, midc)), 0.0)


static func _tower(deco: Node3D, body: StaticBody3D, p: Vector3) -> void:
	var t := Node3D.new()
	t.position = p
	deco.add_child(t)
	var h := 5.0
	var pipe := Color("5a6064")
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			t.add_child(Builder.part(Builder.cyl(0.07, 0.07, h + 1.4), pipe, Vector3(x, (h + 1.4) / 2.0, z)))
	for y in [1.6, 3.3]:   # travesaños en cruz
		for k in 2:
			var cr := Builder.part(Builder.box(Vector3(2.8, 0.08, 0.08)), pipe.darkened(0.15), Vector3(0, y, -1.0 if k == 0 else 1.0))
			cr.rotation.z = 0.55 * (1 if k == 0 else -1)
			t.add_child(cr)
	t.add_child(Builder.part(Builder.box(Vector3(2.6, 0.15, 2.6)), Color("6e4b2e"), Vector3(0, h, 0)))
	for k in 4:   # parapeto de chapa
		var piv := Node3D.new()
		piv.rotation.y = k * PI / 2.0
		t.add_child(piv)
		piv.add_child(Builder.part(Builder.box(Vector3(2.6, 0.9, 0.06)), RUST.darkened(0.1 * (k % 2)), Vector3(0, h + 0.5, 1.3)))
	t.add_child(Builder.part(Builder.box(Vector3(2.9, 0.08, 2.9)), Color("6d757b"), Vector3(0, h + 2.4, 0)))
	_coll(body, Vector3(2.2, 4.6, 2.2), p + Vector3(0, 2.3, 0), 0.0)


static func _car_pile(deco: Node3D, body: StaticBody3D, p: Vector3, rot: float, n: int, rng: RandomNumberGenerator) -> void:
	var pile := Node3D.new()
	pile.position = p
	pile.rotation.y = rot
	deco.add_child(pile)
	for i in n:
		var cc: Color = CAR_COLS[rng.randi() % CAR_COLS.size()]
		var lv := i / 2
		var cb := Builder.part(Builder.box(Vector3(4.0, 1.1, 1.9)), cc.darkened(0.1 * lv), Vector3(rng.randf_range(-0.6, 0.6), 0.55 + lv * 1.1, -1.0 + (i % 2) * 2.0))
		cb.rotation.y = rng.randf_range(-0.25, 0.25)
		pile.add_child(cb)
		pile.add_child(Builder.part(Builder.box(Vector3(1.8, 0.3, 1.5)), Color("2a2c2e"), cb.position + Vector3(0, 0.6, 0)))
	_coll(body, Vector3(4.6, 1.1 * ceilf(n / 2.0), 4.2), p + Vector3(0, 0.55 * ceilf(n / 2.0), 0), rot)


static func _crane(deco: Node3D, body: StaticBody3D, p: Vector3, rng: RandomNumberGenerator) -> void:
	var c := Node3D.new()
	c.position = p
	deco.add_child(c)
	var yel := Color("d9a925")
	c.add_child(Builder.part(Builder.box(Vector3(2.4, 1.0, 3.2)), Color("4a4f54"), Vector3(0, 0.5, 0)))
	c.add_child(Builder.part(Builder.box(Vector3(0.9, 11.0, 0.9)), yel, Vector3(0, 6.0, 0)))
	for y in range(2, 11, 2):
		c.add_child(Builder.part(Builder.box(Vector3(1.0, 0.1, 1.0)), yel.darkened(0.3), Vector3(0, y, 0)))
	var arm := Builder.part(Builder.box(Vector3(0.7, 0.7, 11.0)), yel, Vector3(0, 11.2, 3.5))
	c.add_child(arm)
	c.add_child(Builder.part(Builder.cyl(0.03, 0.03, 4.2), Color("222222"), Vector3(0, 9.0, 8.4)))
	var cc: Color = CAR_COLS[rng.randi() % CAR_COLS.size()]
	var hung := Builder.part(Builder.box(Vector3(1.9, 1.2, 4.0)), cc, Vector3(0, 6.3, 8.4))
	hung.rotation.y = 0.4
	c.add_child(hung)
	_coll(body, Vector3(2.4, 4.0, 3.2), p + Vector3(0, 2.0, 0), 0.0)


static func _fire_barrel(deco: Node3D, body: StaticBody3D, p: Vector3, light: bool) -> void:
	deco.add_child(Builder.part(Builder.cyl(0.32, 0.32, 0.9), RUST.darkened(0.2), p + Vector3(0, 0.45, 0)))
	deco.add_child(Builder.part(Builder.cyl(0.0, 0.26, 0.55), Color(1.0, 0.5, 0.12), p + Vector3(0, 1.15, 0), 3.0))
	if light:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.25)
		l.omni_range = 6.0
		l.light_energy = 1.2
		l.position = p + Vector3(0, 1.6, 0)
		deco.add_child(l)
	_coll(body, Vector3(0.7, 1.0, 0.7), p + Vector3(0, 0.5, 0), 0.0)


static func _bus(n: Node3D) -> void:
	var burnt := Color("3a3430")
	n.add_child(Builder.part(Builder.box(Vector3(2.5, 2.6, 9.0)), burnt, Vector3(0, 1.5, 0)))
	n.add_child(Builder.part(Builder.box(Vector3(2.55, 0.6, 9.05)), Color("8a6a3a").darkened(0.4), Vector3(0, 1.2, 0)))
	for z in range(-4, 5, 2):
		n.add_child(Builder.part(Builder.box(Vector3(2.56, 0.8, 1.4)), Color("141414"), Vector3(0, 2.2, z)))
	for z in [-3.2, 3.2]:
		for x in [-1.2, 1.2]:
			var w := Builder.part(Builder.cyl(0.5, 0.5, 0.3), Color("1e1e1e"), Vector3(x, 0.4, z))
			w.rotation.z = PI / 2.0
			n.add_child(w)


static func _coll(body: StaticBody3D, size: Vector3, pos: Vector3, rot: float) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	cs.rotation.y = rot
	body.add_child(cs)
