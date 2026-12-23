class_name Settlement
## Poblados de supervivientes (La Atalaya): empalizada de troncos con puerta, torres con arqueros,
## casas por dentro (sin saqueo: es gente viva) y adornos. Se describe en maps.json con "settlement":
##   {"rect": [x0, z0, x1, z1], "gate": [desde, hasta] (en x, en el lado sur z1), "houses": [[distribución, x, z, giro]],
##    "fields": [[x, z, ancho, largo]], "name": "LA ATALAYA"}

const LOG := Color("7a5634")
const LOG_D := Color("5a3e26")
const ROOF := Color("6b4a2c")
const PLANK := Color("9a6e45")


## `cfg["style"]`: "madera" (La Atalaya: empalizada de troncos y arqueros) u "hormigon" (Villamuralla: muro de
## hormigón con chapa, torres metálicas con tiradores y casas de ladrillo). La puerta es un TownGate (cerrada con
## confianza 0); `gate_open` dice cómo empieza. Devuelve las zonas donde no salen recursos ni bichos.
static func build(root: Node3D, cfg: Dictionary, markers: Array = [], town := "", gate_open := true) -> Array:
	var keep: Array = []   # [centro, radio] donde no salen recursos ni bichos
	var r: Array = cfg.get("rect", [-24, -28, 24, 20])
	var x0 := float(r[0])
	var z0 := float(r[1])
	var x1 := float(r[2])
	var z1 := float(r[3])
	var gate: Array = cfg.get("gate", [-3, 3])
	var deco := Node3D.new()
	deco.name = "Poblado"
	root.add_child(deco)
	var body := StaticBody3D.new()
	body.name = "Empalizada"
	body.add_to_group("obstacle")
	root.add_child(body)
	var style := str(cfg.get("style", "madera"))
	var walls := [[Vector2(x0, z0), Vector2(x1, z0), []], [Vector2(x0, z0), Vector2(x0, z1), []],
		[Vector2(x1, z0), Vector2(x1, z1), []], [Vector2(x0, z1), Vector2(x1, z1), [gate]]]
	for wl in walls:
		if style == "hormigon":   # muro de hormigón con chapa encima, con hueco para la puerta en el lado sur
			_concrete_wall(deco, body, wl[0], wl[1], wl[2])
		else:                     # empalizada: troncos con punta
			_palisade(deco, body, wl[0], wl[1], wl[2])
	# torres: esquinas y a los lados de la puerta, con un vigía arriba
	var gx0 := float(gate[0])
	var gx1 := float(gate[1])
	var tk := 0
	for p in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1), Vector2(gx0 - 1.6, z1), Vector2(gx1 + 1.6, z1)]:
		if style == "hormigon":   # Villamuralla sí tiene armas de fuego
			_rifle_tower(root, body, Vector3(p.x, 0, p.y), "fusil_asalto" if tk % 2 == 0 else "rifle_cerrojo")
		else:                     # en La Atalaya no hay armas de fuego: arcos y ballestas alternos
			_tower(root, body, Vector3(p.x, 0, p.y), "ballesta" if tk % 2 == 1 else "arco_recurvo")
		tk += 1
	if bool(cfg.get("walk", false)):   # adarve con escaleras junto a la puerta (mega horda)
		_walkway(deco, cfg, town)
	# puerta (cerrada mientras no se fíen de ti) y cartel
	var tg := TownGate.new()
	tg.name = "Puerta"
	root.add_child(tg)
	tg.setup(town, gx0, gx1, z1, style, gate_open)
	deco.add_child(Builder.part(Builder.box(Vector3(gx1 - gx0 + 3.2, 0.5, 0.2)), LOG_D if style == "madera" else Color("4a4f54"), Vector3((gx0 + gx1) / 2.0, 3.6 if style == "madera" else 4.2, z1)))
	var sign_ := Label3D.new()
	sign_.text = str(cfg.get("name", ""))
	sign_.font_size = 96
	sign_.pixel_size = 0.008
	sign_.modulate = Color("f3ead2")
	sign_.outline_size = 10
	sign_.position = Vector3((gx0 + gx1) / 2.0, 3.6 if style == "madera" else 4.2, z1 + 0.15)   # se lee desde fuera (sur)
	deco.add_child(sign_)
	# casas por dentro: sus muebles se pueden registrar (el mundo los convierte en contenedores)
	for h in cfg.get("houses", []):
		var hn := Node3D.new()
		hn.position = Vector3(float(h[1]), 0, float(h[2]))
		hn.rotation_degrees.y = float(h[3]) * 90.0
		root.add_child(hn)
		var lay := str(h[0])
		var hs := RouteBuilder.layout_size(lay)
		# La Atalaya: casas de madera (tablones con juntas y postes); Villamuralla: ladrillo y tejas
		var casa: Node3D
		if style == "hormigon":
			var wc := Color(str(h[4])) if h.size() > 4 else Color("b5654a")
			var rc := Color(str(h[5])) if h.size() > 5 else Color("8a3b2a")
			casa = RouteBuilder.house(hn, hs.x, hs.y, wc, rc, false, lay, false)
		else:
			casa = RouteBuilder.house(hn, hs.x, hs.y, PLANK, ROOF, false, lay, true)
		for m in casa.find_children("*", "Marker3D", true, false):
			if m.has_meta("tipo"):
				markers.append(m)
	# vecinos trabajando (y los que dan misiones)
	for n in cfg.get("npcs", []):
		if GS.cleared.get("preso|" + str(n.get("id", "")), false):   # el chivato (La traición): se lo llevaron
			continue
		if n.has("away"):   # fuera mientras va contigo (caravana, doctora) o si se escapó (el preso)
			var am := str(n["away"])
			if GS.mission_state(am) in ["active", "ready"] or str(GS.missions.get(am, {}).get("choice", "")) == "free":
				continue
		var npc := Npc.new(str(n.get("role", "vecina")), n)
		var pa: Array = n.get("pos", [0, 0])
		npc.position = Vector3(float(pa[0]), float(n.get("y", 0.0)), float(pa[1]))
		npc.rotation.y = float(n.get("rot", 0)) * PI / 2.0
		root.add_child(npc)
		# lo que tiene delante para trabajar: tronco que parte, yunque, caldero, surcos; el aguador, sus cubos
		var fwd := Vector3(-sin(npc.rotation.y), 0, -cos(npc.rotation.y))
		var side := Vector3(fwd.z, 0, -fwd.x)
		for pr in Npc.WORK_PROPS.get(str(n.get("work", "")), []):
			RouteBuilder.prop(root, str(pr[0]), npc.position + fwd * float(pr[1]) + side * float(pr[2]), npc.rotation.y)
		if str(n.get("work", "")) == "carry" and not (n.get("path", []) as Array).is_empty():
			var p0: Array = n["path"][0]
			RouteBuilder.prop(root, "cubos", Vector3(float(p0[0]) + 0.9, 0, float(p0[1])), 0.0)
	# huertos con surcos
	for f in cfg.get("fields", []):
		var c := Vector3(float(f[0]), 0, float(f[1]))
		var w := float(f[2])
		var l := float(f[3])
		deco.add_child(Builder.part(Builder.box(Vector3(w, 0.06, l)), Color("5a4630"), c + Vector3(0, 0.03, 0)))
		var rows := int(w / 0.9)
		for i in rows:
			var x := -w / 2.0 + 0.45 + i * 0.9
			deco.add_child(Builder.part(Builder.box(Vector3(0.35, 0.12, l - 0.4)), Color("4a3a26"), c + Vector3(x, 0.08, 0)))
			for k in int(l / 0.8):
				deco.add_child(Builder.part(Builder.box(Vector3(0.28, 0.25, 0.28)), Color("5f8a3a"), c + Vector3(x, 0.25, -l / 2.0 + 0.5 + k * 0.8)))
	# hoguera de la plaza con troncos para sentarse
	var fire: Array = cfg.get("fire", [])
	if fire.size() == 2:
		var fp := Vector3(float(fire[0]), 0, float(fire[1]))
		for k in 6:
			var a := k * TAU / 6.0
			deco.add_child(Builder.part(Builder.box(Vector3(0.35, 0.22, 0.35)), Color("6b6964"), fp + Vector3(cos(a), 0.11, sin(a)) * Vector3(0.55, 1, 0.55)))
		var flame := Builder.part(Builder.cyl(0.0, 0.32, 0.7), Color(1.0, 0.55, 0.12), fp + Vector3(0, 0.4, 0), 3.0)
		deco.add_child(flame)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.6, 0.3)
		l.omni_range = 7.0
		l.light_energy = 1.4
		l.position = fp + Vector3(0, 1.2, 0)
		deco.add_child(l)
		for k in 3:
			var a := k * TAU / 3.0 + 0.4
			var seat := Builder.part(Builder.cyl(0.18, 0.18, 1.4), LOG, fp + Vector3(cos(a), 0.18, sin(a)) * Vector3(2.2, 1, 2.2))
			seat.rotation = Vector3(0, -a, PI / 2.0)
			deco.add_child(seat)
	Builder.merge(deco)
	keep.append([Vector3((x0 + x1) / 2.0, 0, (z0 + z1) / 2.0), maxf(x1 - x0, z1 - z0) * 0.72])
	return keep


static func _palisade(deco: Node3D, body: StaticBody3D, a: Vector2, b: Vector2, gaps: Array) -> void:
	var along_x := absf(b.x - a.x) > absf(b.y - a.y)
	var s0 := minf(a.x, b.x) if along_x else minf(a.y, b.y)
	var s1 := maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
	var fixed := a.y if along_x else a.x
	var s := s0
	var k := 0
	var seg_start := s0
	while s <= s1 + 0.01:
		var in_gap := false
		for g in gaps:
			if s > float(g[0]) - 0.2 and s < float(g[1]) + 0.2:
				in_gap = true
		if not in_gap:
			var h := 3.0 + float((k * 7) % 5) * 0.12
			var p := Vector3(s, 0, fixed) if along_x else Vector3(fixed, 0, s)
			deco.add_child(Builder.part(Builder.cyl(0.19, 0.21, h), LOG if k % 3 else LOG_D, p + Vector3(0, h / 2.0, 0)))
			deco.add_child(Builder.part(Builder.cyl(0.0, 0.19, 0.35), LOG_D, p + Vector3(0, h + 0.17, 0)))
		k += 1
		s += 0.4
	# travesaño y colisión (por tramos entre huecos)
	var cuts: Array = [s0]
	for g in gaps:
		cuts.append(float(g[0]))
		cuts.append(float(g[1]))
	cuts.append(s1)
	for i in range(0, cuts.size(), 2):
		var c0 := float(cuts[i])
		var c1 := float(cuts[i + 1])
		var ln := c1 - c0
		if ln <= 0.1:
			continue
		var mid := (c0 + c1) / 2.0
		var sz := Vector3(ln, 3.0, 0.5) if along_x else Vector3(0.5, 3.0, ln)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = sz
		cs.shape = bx
		cs.position = (Vector3(mid, 1.5, fixed) if along_x else Vector3(fixed, 1.5, mid))
		body.add_child(cs)
		var beam := Vector3(ln, 0.16, 0.16) if along_x else Vector3(0.16, 0.16, ln)
		deco.add_child(Builder.part(Builder.box(beam), LOG_D, (Vector3(mid, 1.9, fixed) if along_x else Vector3(fixed, 1.9, mid)) + (Vector3(0, 0, 0.22) if along_x else Vector3(0.22, 0, 0))))


## Torre de vigía: cuatro postes, plataforma con barandilla y tejadillo; arriba un arquero.
## Villamuralla: muro de hormigón de 3,6 m con placas de chapa remachadas encima y contrafuertes.
static func _concrete_wall(deco: Node3D, body: StaticBody3D, a: Vector2, b: Vector2, gaps: Array) -> void:
	var along_x := absf(b.x - a.x) > absf(b.y - a.y)
	var s0 := minf(a.x, b.x) if along_x else minf(a.y, b.y)
	var s1 := maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
	var fixed := a.y if along_x else a.x
	var cuts: Array = [s0]
	for g in gaps:
		cuts.append(float(g[0]))
		cuts.append(float(g[1]))
	cuts.append(s1)
	var concrete := Color("a8a59c")
	var steel := Color("6d757b")
	for i in range(0, cuts.size(), 2):
		var c0 := float(cuts[i])
		var c1 := float(cuts[i + 1])
		var ln := c1 - c0
		if ln <= 0.1:
			continue
		var mid := (c0 + c1) / 2.0
		var sz := Vector3(ln, 2.6, 0.5) if along_x else Vector3(0.5, 2.6, ln)
		deco.add_child(Builder.part(Builder.box(sz), concrete, Vector3(mid, 1.3, fixed) if along_x else Vector3(fixed, 1.3, mid)))
		# placas de chapa de distinto tono encima
		var k := 0
		var s := c0
		while s < c1 - 0.05:
			var pw := minf(1.4, c1 - s)
			var pc := steel.darkened(0.08 * (k % 3)).lerp(Color("8a5a3a"), 0.15 if k % 4 == 1 else 0.0)
			var psz := Vector3(pw - 0.04, 1.1, 0.12) if along_x else Vector3(0.12, 1.1, pw - 0.04)
			var pc_pos := Vector3(s + pw / 2.0, 3.15, fixed) if along_x else Vector3(fixed, 3.15, s + pw / 2.0)
			deco.add_child(Builder.part(Builder.box(psz), pc, pc_pos))
			s += pw
			k += 1
		# contrafuertes y juntas
		var n := int(ln / 4.0)
		for j in n + 1:
			var sj := c0 + ln * j / maxf(n, 1)
			var pp := Vector3(sj, 1.4, fixed) if along_x else Vector3(fixed, 1.4, sj)
			deco.add_child(Builder.part(Builder.box(Vector3(0.3, 2.8, 0.75)), concrete.darkened(0.12), pp))
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(ln, 3.8, 0.7) if along_x else Vector3(0.7, 3.8, ln)
		cs.shape = bx
		cs.position = Vector3(mid, 1.9, fixed) if along_x else Vector3(fixed, 1.9, mid)
		body.add_child(cs)


## Villamuralla: torre metálica con un tirador (fusil) arriba.
static func _rifle_tower(root: Node3D, body: StaticBody3D, p: Vector3, weapon: String) -> void:
	var t := Node3D.new()
	t.position = p
	root.add_child(t)
	var h := 5.0
	var steel := Color("5d646a")
	for x in [-1.1, 1.1]:
		for z in [-1.1, 1.1]:
			t.add_child(Builder.part(Builder.box(Vector3(0.18, h + 2.0, 0.18)), steel, Vector3(x, (h + 2.0) / 2.0, z)))
	t.add_child(Builder.part(Builder.box(Vector3(2.7, 0.18, 2.7)), steel.darkened(0.2), Vector3(0, h, 0)))
	for k in 4:
		var rail := Builder.part(Builder.box(Vector3(2.7, 0.9, 0.08)), Color("8a9298"), Vector3(0, h + 0.5, 1.3))
		var pivot := Node3D.new()
		pivot.rotation.y = k * PI / 2.0
		pivot.add_child(rail)
		t.add_child(pivot)
	t.add_child(Builder.part(Builder.box(Vector3(3.0, 0.12, 3.0)), Color("3e4448"), Vector3(0, h + 2.05, 0)))
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(2.5, 3.8, 2.5)
	cs.shape = bx
	cs.position = p + Vector3(0, 1.9, 0)
	body.add_child(cs)
	var guard := Npc.new("arquero")
	guard.weapon = weapon
	guard.position = Vector3(0, h + 0.1, 0)
	t.add_child(guard)


static func _tower(root: Node3D, body: StaticBody3D, p: Vector3, weapon := "arco_recurvo") -> void:
	var t := Node3D.new()
	t.position = p
	root.add_child(t)
	var h := 4.2
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			t.add_child(Builder.part(Builder.cyl(0.14, 0.16, h + 2.2), LOG_D, Vector3(x, (h + 2.2) / 2.0, z)))
	t.add_child(Builder.part(Builder.box(Vector3(2.6, 0.16, 2.6)), LOG, Vector3(0, h, 0)))
	for k in 4:
		var rail := Builder.part(Builder.box(Vector3(2.6, 0.7, 0.1)), LOG, Vector3(0, h + 0.4, 1.25))
		var pivot := Node3D.new()
		pivot.rotation.y = k * PI / 2.0
		pivot.add_child(rail)
		t.add_child(pivot)
	var roof := Builder.part(Builder.cyl(0.0, 2.0, 0.9), ROOF, Vector3(0, h + 2.6, 0))
	t.add_child(roof)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(2.4, 3.0, 2.4)
	cs.shape = bx
	cs.position = p + Vector3(0, 1.5, 0)
	body.add_child(cs)
	var archer := Npc.new("arquero")
	archer.weapon = weapon
	archer.position = Vector3(0, h + 0.08, 0)
	t.add_child(archer)


# ------------------------------------------------------------ campamento militar
## Base Centinela: valla metálica con alambre de espino, un tramo caído (por ahí se entra), la puerta
## principal cerrada con su garita y torres de vigilancia vacías.
##   "camp": {"rect": [x0, z0, x1, z1], "broken": [desde, hasta] (en z, lado este x1),
##            "gate": [desde, hasta] (en x, lado sur z1)}
const FENCE := Color("6f767b")
const FENCE_D := Color("4a5054")
const OLIVE := Color("56603f")


static func build_camp(root: Node3D, cfg: Dictionary) -> void:
	var r: Array = cfg.get("rect", [-30, -26, 26, 26])
	var x0 := float(r[0])
	var z0 := float(r[1])
	var x1 := float(r[2])
	var z1 := float(r[3])
	var broken: Array = cfg.get("broken", [-4, 4])
	var gate: Array = cfg.get("gate", [-3, 3])
	var deco := Node3D.new()
	deco.name = "Base"
	root.add_child(deco)
	var body := StaticBody3D.new()
	body.name = "Valla"
	body.add_to_group("obstacle")
	root.add_child(body)
	_fence(deco, body, Vector2(x0, z0), Vector2(x1, z0), [])
	_fence(deco, body, Vector2(x0, z0), Vector2(x0, z1), [])
	_fence(deco, body, Vector2(x1, z0), Vector2(x1, z1), [broken])
	_fence(deco, body, Vector2(x0, z1), Vector2(x1, z1), [gate])
	# tramo caído: el panel de valla en el suelo y dos postes doblados
	var bz0 := float(broken[0])
	var bz1 := float(broken[1])
	var fallen := Builder.part(Builder.box(Vector3(2.3, 0.05, bz1 - bz0)), FENCE_D, Vector3(x1 + 1.3, 0.06, (bz0 + bz1) / 2.0))
	fallen.rotation.z = 0.08
	deco.add_child(fallen)
	for k in 6:
		deco.add_child(Builder.part(Builder.box(Vector3(2.2, 0.03, 0.03)), FENCE, Vector3(x1 + 1.3, 0.1, bz0 + 0.6 + k * (bz1 - bz0 - 1.2) / 5.0)))
	for z in [bz0, bz1]:
		var post := Builder.part(Builder.cyl(0.05, 0.05, 2.4), FENCE_D, Vector3(x1 + 0.6, 0.9, z))
		post.rotation.z = -0.7
		deco.add_child(post)
	# puerta principal cerrada (no se pasa) y garita
	var gx0 := float(gate[0])
	var gx1 := float(gate[1])
	for k in 2:
		var gx := gx0 + (gx1 - gx0) * (0.25 + 0.5 * k)
		deco.add_child(Builder.part(Builder.box(Vector3((gx1 - gx0) / 2.0 - 0.1, 2.2, 0.08)), FENCE_D, Vector3(gx, 1.2, z1)))
		for b in 4:
			deco.add_child(Builder.part(Builder.box(Vector3(0.04, 2.0, 0.1)), FENCE, Vector3(gx - (gx1 - gx0) / 4.0 + 0.3 + b * 0.55, 1.2, z1 - 0.05)))
	var gcs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(gx1 - gx0, 2.6, 0.4)
	gcs.shape = gb
	gcs.position = Vector3((gx0 + gx1) / 2.0, 1.3, z1)
	body.add_child(gcs)
	var booth := Vector3(gx1 + 3.0, 0, z1 - 2.2)
	deco.add_child(Builder.part(Builder.box(Vector3(2.0, 2.4, 2.0)), Color("8a8f7a"), booth + Vector3(0, 1.2, 0)))
	deco.add_child(Builder.part(Builder.box(Vector3(2.3, 0.15, 2.3)), FENCE_D, booth + Vector3(0, 2.5, 0)))
	deco.add_child(Builder.part(Builder.box(Vector3(1.2, 0.6, 0.05)), Color("2a3238"), booth + Vector3(0, 1.6, 1.02)))
	var bcs := CollisionShape3D.new()
	var bb := BoxShape3D.new()
	bb.size = Vector3(2.0, 2.4, 2.0)
	bcs.shape = bb
	bcs.position = booth + Vector3(0, 1.2, 0)
	body.add_child(bcs)
	# barrera y cartel
	deco.add_child(Builder.part(Builder.box(Vector3(5.0, 0.12, 0.12)), Color("d8d0c0"), Vector3((gx0 + gx1) / 2.0, 1.0, z1 + 2.0)))
	for k in 4:
		deco.add_child(Builder.part(Builder.box(Vector3(0.5, 0.13, 0.13)), Color("c43a2e"), Vector3((gx0 + gx1) / 2.0 - 1.9 + k * 1.25, 1.0, z1 + 2.0)))
	var sign_ := Label3D.new()
	sign_.text = str(cfg.get("name", ""))
	sign_.font_size = 80
	sign_.pixel_size = 0.007
	sign_.modulate = Color("e8e0c8")
	sign_.outline_size = 10
	sign_.position = Vector3((gx0 + gx1) / 2.0, 2.9, z1 + 0.1)
	deco.add_child(sign_)
	deco.add_child(Builder.part(Builder.box(Vector3(gx1 - gx0 + 1.0, 0.6, 0.08)), OLIVE, Vector3((gx0 + gx1) / 2.0, 2.9, z1 + 0.05)))
	# torres de vigilancia metálicas en las esquinas (vacías)
	for p in [Vector2(x0 + 1.5, z0 + 1.5), Vector2(x1 - 1.5, z0 + 1.5), Vector2(x0 + 1.5, z1 - 1.5), Vector2(x1 - 1.5, z1 - 4.0)]:
		_metal_tower(deco, body, Vector3(p.x, 0, p.y))
	Builder.merge(deco)


static func _fence(deco: Node3D, body: StaticBody3D, a: Vector2, b: Vector2, gaps: Array) -> void:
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
		var ln := c1 - c0
		if ln <= 0.1:
			continue
		var mid := (c0 + c1) / 2.0
		var n := maxi(1, int(ln / 2.5))
		for k in n + 1:
			var s := c0 + ln * k / n
			var p := Vector3(s, 0, fixed) if along_x else Vector3(fixed, 0, s)
			deco.add_child(Builder.part(Builder.cyl(0.05, 0.05, 2.5), FENCE_D, p + Vector3(0, 1.25, 0)))
		for y in [0.3, 0.75, 1.2, 1.65, 2.1]:   # alambres
			var sz := Vector3(ln, 0.025, 0.025) if along_x else Vector3(0.025, 0.025, ln)
			deco.add_child(Builder.part(Builder.box(sz), FENCE, (Vector3(mid, y, fixed) if along_x else Vector3(fixed, y, mid))))
		for k in int(ln / 0.6):   # rombos de la tela metálica (rayas cruzadas)
			var s := c0 + 0.3 + k * 0.6
			var p := Vector3(s, 1.2, fixed) if along_x else Vector3(fixed, 1.2, s)
			var w := Builder.part(Builder.box(Vector3(0.015, 2.1, 0.015)), FENCE, p)
			if along_x:
				w.rotation.z = 0.28 if k % 2 == 0 else -0.28
			else:
				w.rotation.x = 0.28 if k % 2 == 0 else -0.28
			deco.add_child(w)
		for k in int(ln / 0.35):   # alambre de espino arriba
			var s := c0 + 0.15 + k * 0.35
			var p := Vector3(s, 2.55, fixed) if along_x else Vector3(fixed, 2.55, s)
			var sp := Builder.part(Builder.box(Vector3(0.03, 0.22, 0.03)), FENCE_D, p)
			sp.rotation = Vector3(0.6 if k % 2 else -0.6, 0, 0.6 if k % 2 else -0.6)
			deco.add_child(sp)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(ln, 2.6, 0.3) if along_x else Vector3(0.3, 2.6, ln)
		cs.shape = bx
		cs.position = Vector3(mid, 1.3, fixed) if along_x else Vector3(fixed, 1.3, mid)
		body.add_child(cs)


## Cuadra de La Atalaya: un cobertizo de madera con establos en fila, abiertos por delante, con pesebre,
## paja y balas de heno. Devuelve dónde va cada caballo (posición del centro del establo; miran hacia fuera).
static func build_stable(root: Node3D, cfg: Dictionary) -> Array:
	var c := Vector3(float(cfg["pos"][0]), 0, float(cfg["pos"][1]))
	var n := int(cfg.get("stalls", 3))
	var sw := 2.6     # ancho de cada establo
	var sd := 3.4     # fondo
	var w := sw * n
	var deco := Node3D.new()
	deco.name = "Cuadra"
	deco.position = c
	deco.rotation.y = float(cfg.get("rot", 0)) * PI / 2.0
	root.add_child(deco)
	var body := StaticBody3D.new()
	body.name = "CuadraMuros"
	deco.add_child(body)
	var wood := Color("8a6440")
	var dark := wood.darkened(0.3)
	# suelo de tablas y paja
	deco.add_child(Builder.part(Builder.box(Vector3(w + 0.4, 0.06, sd + 0.2)), Color("6a4c30"), Vector3(0, 0.03, 0)))
	for k in n:
		deco.add_child(Builder.part(Builder.box(Vector3(sw - 0.4, 0.04, sd - 0.6)), Color("cdb46a"), Vector3(-w / 2.0 + sw * (k + 0.5), 0.07, 0.3)))
	# pared del fondo y laterales
	deco.add_child(Builder.part(Builder.box(Vector3(w + 0.3, 2.6, 0.16)), wood, Vector3(0, 1.3, sd / 2.0)))
	RouteBuilder._coll(body, Vector3(w + 0.3, 2.6, 0.3), Vector3(0, 1.3, sd / 2.0))
	for x in [-w / 2.0, w / 2.0]:
		deco.add_child(Builder.part(Builder.box(Vector3(0.16, 2.4, sd)), wood.darkened(0.08), Vector3(x, 1.2, 0)))
		RouteBuilder._coll(body, Vector3(0.3, 2.4, sd), Vector3(x, 1.2, 0))
	# separaciones bajas entre establos, postes delante y viga
	for k in range(1, n):
		var x := -w / 2.0 + sw * k
		deco.add_child(Builder.part(Builder.box(Vector3(0.1, 1.3, sd - 0.4)), wood.darkened(0.12), Vector3(x, 0.65, 0.2)))
		RouteBuilder._coll(body, Vector3(0.2, 1.3, sd - 0.4), Vector3(x, 0.65, 0.2))
	for k in n + 1:
		var x := -w / 2.0 + sw * k
		deco.add_child(Builder.part(Builder.box(Vector3(0.18, 2.4, 0.18)), dark, Vector3(x, 1.2, -sd / 2.0)))
		RouteBuilder._coll(body, Vector3(0.22, 2.4, 0.22), Vector3(x, 1.2, -sd / 2.0))
	deco.add_child(Builder.part(Builder.box(Vector3(w + 0.4, 0.18, 0.2)), dark, Vector3(0, 2.4, -sd / 2.0)))
	# tejado a un agua (más alto detrás)
	# solo cubre el fondo: desde arriba se ven los caballos
	var rd := sd * 0.55
	var roof := Builder.part(Builder.box(Vector3(w + 0.9, 0.1, rd)), Color("5e4129"), Vector3(0, 2.85, sd / 2.0 - rd / 2.0 + 0.3))
	roof.rotation.x = -0.18
	deco.add_child(roof)
	for k in int((w + 0.9) / 0.5):
		var lt := Builder.part(Builder.box(Vector3(0.05, 0.04, rd)), Color("4a321f"), Vector3(-w / 2.0 - 0.4 + k * 0.5, 2.91, sd / 2.0 - rd / 2.0 + 0.3))
		lt.rotation.x = -0.18
		deco.add_child(lt)
	# pesebres con heno y cubos de agua al fondo de cada establo
	var stalls: Array = []
	for k in n:
		var x := -w / 2.0 + sw * (k + 0.5)
		deco.add_child(Builder.part(Builder.box(Vector3(1.1, 0.4, 0.4)), dark, Vector3(x - 0.5, 0.9, sd / 2.0 - 0.28)))
		deco.add_child(Builder.part(Builder.box(Vector3(1.0, 0.12, 0.32)), Color("c2a85a"), Vector3(x - 0.5, 1.12, sd / 2.0 - 0.28)))
		deco.add_child(Builder.part(Builder.cyl(0.2, 0.16, 0.38), Color("7a7f84"), Vector3(x + 0.7, 0.25, sd / 2.0 - 0.35)))
		deco.add_child(Builder.part(Builder.cyl(0.18, 0.18, 0.02), Color("4f7fa3"), Vector3(x + 0.7, 0.43, sd / 2.0 - 0.35)))
		stalls.append(deco.transform * Transform3D(Basis(), Vector3(x, 0, 0.1)))
	# balas de heno a un lado y el cartel
	for k in 3:
		deco.add_child(Builder.part(Builder.box(Vector3(1.0, 0.5, 0.6)), Color("cdb46a").darkened(0.04 * k), Vector3(w / 2.0 + 0.9, 0.25 + (0.5 if k == 2 else 0.0), -0.6 + (k % 2) * 0.7)))
	RouteBuilder._coll(body, Vector3(1.1, 1.0, 1.4), Vector3(w / 2.0 + 0.9, 0.5, -0.25))
	var sign_ := Label3D.new()
	sign_.text = "CUADRA"
	sign_.font_size = 54
	sign_.pixel_size = 0.008
	sign_.modulate = Color("f1e2bc")
	sign_.outline_modulate = Color(0, 0, 0, 0.8)
	sign_.position = Vector3(0, 2.62, -sd / 2.0 - 0.12)
	sign_.rotation.y = PI
	deco.add_child(sign_)
	return stalls


## Recinto vallado de los supervivientes (Base Centinela): valla interior con una puerta que no se abre
## hasta que no quede ni un infectado en la base. Dentro, los militares vivos. Devuelve la puerta.
static func build_survivors(root: Node3D, cfg: Dictionary, map_id: String, open_now: bool) -> Node3D:
	var r: Array = cfg.get("rect", [4, -26, 26, -7])
	var x0 := float(r[0])
	var z0 := float(r[1])
	var x1 := float(r[2])
	var z1 := float(r[3])
	var gate: Array = cfg.get("gate", [13, 16])
	var deco := Node3D.new()
	deco.name = "Recinto"
	root.add_child(deco)
	var body := StaticBody3D.new()
	body.name = "VallaRecinto"
	body.add_to_group("obstacle")
	root.add_child(body)
	_fence(deco, body, Vector2(x0, z0), Vector2(x0, z1), [])
	_fence(deco, body, Vector2(x0, z1), Vector2(x1, z1), [gate])
	# sacos terreros y alambre a los lados de la puerta
	for gx in [float(gate[0]) - 1.2, float(gate[1]) + 1.2]:
		for k in 3:
			deco.add_child(Builder.part(Builder.box(Vector3(0.9, 0.3, 0.5)), Color("9a8a62").darkened(0.05 * k), Vector3(gx, 0.15 + k * 0.3, z1 + 0.7)))
	var g := CampGate.new()
	g.name = "PuertaRecinto"
	root.add_child(g)
	g.setup(map_id, float(gate[0]), float(gate[1]), z1, open_now)
	for n in cfg.get("npcs", []):
		var npc := Npc.new(str(n.get("role", "militar")), n)
		var pa: Array = n.get("pos", [0, 0])
		npc.position = Vector3(float(pa[0]), 0, float(pa[1]))
		npc.rotation.y = float(n.get("rot", 0)) * PI / 2.0
		root.add_child(npc)
	return g


static func _metal_tower(deco: Node3D, body: StaticBody3D, p: Vector3) -> void:
	var h := 5.0
	for x in [-1.1, 1.1]:
		for z in [-1.1, 1.1]:
			deco.add_child(Builder.part(Builder.box(Vector3(0.14, h, 0.14)), FENCE_D, p + Vector3(x, h / 2.0, z)))
	for y in [1.5, 3.2]:
		for k in 4:
			var a := k * PI / 2.0
			var brace := Builder.part(Builder.box(Vector3(2.4, 0.07, 0.07)), FENCE, p + Vector3(sin(a) * 1.1, y, cos(a) * 1.1))
			brace.rotation.y = a + PI / 2.0
			deco.add_child(brace)
	deco.add_child(Builder.part(Builder.box(Vector3(2.8, 0.15, 2.8)), FENCE_D, p + Vector3(0, h, 0)))
	for k in 4:
		var a := k * PI / 2.0
		var rail := Builder.part(Builder.box(Vector3(2.8, 0.9, 0.08)), OLIVE, p + Vector3(sin(a) * 1.36, h + 0.5, cos(a) * 1.36))
		rail.rotation.y = a
		deco.add_child(rail)
	deco.add_child(Builder.part(Builder.box(Vector3(3.0, 0.12, 3.0)), OLIVE.darkened(0.2), p + Vector3(0, h + 2.0, 0)))
	for x in [-1.3, 1.3]:
		for z in [-1.3, 1.3]:
			deco.add_child(Builder.part(Builder.box(Vector3(0.08, 2.0, 0.08)), FENCE_D, p + Vector3(x, h + 1.0, z)))
	deco.add_child(Builder.part(Builder.cyl(0.25, 0.3, 0.3), Color("3a3d40"), p + Vector3(0.8, h + 1.4, 0.8)))   # foco
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(2.6, 3.0, 2.6)
	cs.shape = bx
	cs.position = p + Vector3(0, 1.5, 0)
	body.add_child(cs)



# ------------------------------------------------------------ adarve (mega horda)
## Pasarela de tablones por dentro de la muralla sur, a los dos lados de la puerta, con una escalera en cada tramo.
## Por ella se sube a ayudar a los defensores. `walk_spec` da las medidas; world usa `walk_height` para la altura.

static func walk_spec(cfg: Dictionary, town := "") -> Dictionary:
	var r: Array = cfg.get("rect", [-24, -28, 24, 20])
	var gate: Array = cfg.get("gate", [-3, 3])
	var x0 := float(r[0])
	var x1 := float(r[2])
	var z1 := float(r[3])
	var h := float(DB.calendar.get("siege", {}).get("walk_h", {}).get(town, 2.0 if str(cfg.get("style", "")) == "hormigon" else 1.9))
	var gx0 := float(gate[0]) - 3.0
	var gx1 := float(gate[1]) + 3.0
	return {"h": h, "z_out": z1 - 0.45, "z_in": z1 - 1.9,
		"segs": [[x0 + 2.2, gx0], [gx1, x1 - 2.2]],
		"ladders": [[gx0 - 1.2, z1 - 1.9, z1 - 5.4], [gx1 + 1.2, z1 - 1.9, z1 - 5.4]]}


## Altura del suelo en ese punto si está en el adarve o en su escalera; -1 si no.
static func walk_height(spec: Dictionary, p: Vector3) -> float:
	if spec.is_empty():
		return -1.0
	var h := float(spec["h"])
	if p.z <= float(spec["z_out"]) and p.z >= float(spec["z_in"]) - 0.05:
		for sg in spec["segs"]:
			if p.x >= float(sg[0]) - 0.1 and p.x <= float(sg[1]) + 0.1:
				return h
	for ld in spec["ladders"]:
		if absf(p.x - float(ld[0])) <= 0.75 and p.z <= float(ld[1]) and p.z >= float(ld[2]):
			return h * clampf((p.z - float(ld[2])) / (float(ld[1]) - float(ld[2])), 0.0, 1.0)
	return -1.0


static func _walkway(deco: Node3D, cfg: Dictionary, town := "") -> void:
	var sp := walk_spec(cfg, town)
	var h := float(sp["h"])
	var zc := (float(sp["z_out"]) + float(sp["z_in"])) / 2.0
	var depth := float(sp["z_out"]) - float(sp["z_in"])
	var wood := LOG
	var n := Node3D.new()
	n.name = "Adarve"
	for sg in sp["segs"]:
		var a := float(sg[0])
		var b := float(sg[1])
		n.add_child(Builder.part(Builder.box(Vector3(b - a, 0.14, depth)), PLANK, Vector3((a + b) / 2.0, h - 0.07, zc)))
		var x := a + 0.3
		while x <= b:
			n.add_child(Builder.part(Builder.cyl(0.09, 0.1, h), wood, Vector3(x, h / 2.0, float(sp["z_in"]) + 0.15)))
			x += 2.4
	for ld in sp["ladders"]:
		var lx := float(ld[0])
		var zt := float(ld[1])
		var zb := float(ld[2])
		var steps := 7
		for k in steps:
			var f := (k + 0.5) / steps
			var zz := lerpf(zb, zt, f)
			n.add_child(Builder.part(Builder.box(Vector3(1.3, 0.1, (zt - zb) / steps + 0.05)), PLANK, Vector3(lx, h * f - 0.05, zz)))
		for sx in [-0.68, 0.68]:
			var rail := Builder.part(Builder.box(Vector3(0.1, 0.12, (zt - zb) * 1.08)), wood, Vector3(lx + sx, h / 2.0 + 0.4, (zt + zb) / 2.0))
			rail.rotation.x = -atan2(h, zt - zb)
			n.add_child(rail)
	deco.add_child(Builder.merge(n))
