class_name RouteBuilder
## Tramos de camino entre zonas (data/routes.json): un pasillo largo con el camino en medio y
## fronteras naturales a los lados (pinar cerrado, arroyo, barranco, peñas, vallas, río...).
## El trazado y los edificios salen de la semilla del tramo (siempre iguales); lo que cambia en
## cada visita (árbol caído, coche cruzado, derrumbe, sitio de los infectados) sale de visit_seed.
##
## El camino va de z = 0 (salida, "from") a z = -length (llegada, "to") y serpentea en x.

const HALF := 13.0          # medio ancho por el que se puede andar
const STEP := 2.0           # cada cuánto se muestrea el trazado

const GROUND := {"pinar": "4a6338", "roquedal": "7d6a4e", "campo": "6d7a42", "ribera": "4f6b3a",
	"carretera": "6b7046", "costa": "8a8256", "montana": "6f6450", "via": "6a6a4c"}


## Centro del camino a la altura z.
static func center_x(route: Dictionary, z: float) -> float:
	var L := float(route.get("length", 300))
	var ph := float(hash(str(route.get("name", ""))) % 100) / 100.0 * TAU
	return sin(z / L * TAU * 1.3 + ph) * 6.0 + sin(z / 37.0 + ph * 2.0) * 1.5


## Construye el tramo dentro de root. Devuelve {"spawn", "exit", "creatures": [[tipo, pos]], "obstacles": [...]}.
static func build(root: Node3D, route: Dictionary, visit_seed: int) -> Dictionary:
	var L := float(route.get("length", 300))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(route.get("name", "")))           # fijo: trazado, fronteras, edificios
	var vrng := RandomNumberGenerator.new()
	vrng.seed = visit_seed                               # cambia en cada visita
	var out := {"spawn": Vector3(center_x(route, -4.0), 0, -4.0), "exit": Vector3(center_x(route, -L + 4.0), 0, -L + 4.0),
		"creatures": [], "obstacles": [], "resources": [], "containers": []}
	var stat := Node3D.new()
	stat.name = "Estatico"
	root.add_child(stat)

	# suelo: una malla con el shader de Terrain (antes manchas planas a la misma altura que se pisaban y daban destellos)
	var gcol := Color(str(GROUND.get(str(route.get("biome", "")), "5a6a40")))
	var theme: Dictionary = DB.terrains.get("camino_" + str(route.get("biome", "")), Terrain.theme_from_color(gcol))
	var g := Terrain.ground(1.0, theme)
	(g.mesh as PlaneMesh).size = Vector2(140, L + 60)
	g.position = Vector3(0, 0, -L / 2.0)
	root.add_child(g)
	for i in int(L / 6.0) * 5:   # se gastan los mismos números que las manchas: el tramo no cambia
		rng.randf()

	var props := {}
	_road(stat, route, L, props)
	var left_pois: Array = []   # el talud se corta junto a las casas del lado izquierdo
	for poi in route.get("pois", []):
		if str(poi.get("side", "right")) == "left":
			left_pois.append([-L * float(poi.get("at", 0.5)), {"pueblo_abandonado": 16.0, "gasolinera": 14.0}.get(str(poi.get("type", "")), 9.0)])
	if bool(route.get("bank", true)):
		_bank(stat, root, route, L, rng, props, left_pois)
	var borders: Dictionary = route.get("borders", {})
	_border(stat, root, route, L, -1.0, str(borders.get("left", "pinar_denso")), rng, props)
	_border(stat, root, route, L, 1.0, str(borders.get("right", "pinar_denso")), rng, props)

	# carteles de salida y llegada
	_sign(stat, Vector3(center_x(route, -1.0) + 4.0, 0, -1.0), "<- " + str(route.get("from", "")))
	_sign(stat, Vector3(center_x(route, -L + 1.0) + 4.0, 0, -L + 1.0), str(route.get("to", "")) + " ->")

	# puntos de interés (fijos)
	var keep := []
	var avoid := []    # [posición, radio]: aquí no salen árboles ni rocas (casas, gasolinera...)
	for poi in route.get("pois", []):
		var z := -L * float(poi.get("at", 0.5))
		var side := str(poi.get("side", "right"))
		var off := 0.0 if side == "center" else (7.5 if side == "right" else -7.5)
		var pos := Vector3(center_x(route, z) + off, 0, z)
		var node := poi_mesh(str(poi.get("type", "")), rng)
		_solidify(node)
		node.position = pos
		node.rotation.y = 0.0 if side == "center" else (PI / 2.0 if side == "right" else -PI / 2.0)
		stat.add_child(node)
		if not out.has("pois"):
			out["pois"] = {}
		out["pois"][str(poi.get("type", ""))] = Transform3D(Basis(Vector3.UP, node.rotation.y), pos)
		keep.append(pos)
		avoid.append([pos, {"pueblo_abandonado": 14.0, "gasolinera": 13.0, "casa_labranza": 6.5, "casa_playa": 6.5,
			"tienda_carretera": 6.5}.get(str(poi.get("type", "")), 4.0)])
		# muebles registrables de las casas: [tipo, transformación, clave fija del tramo]
		var k := 0
		for m in node.find_children("*", "Marker3D", true, false):
			if not m.has_meta("tipo"):
				continue
			out["containers"].append([str(m.get_meta("tipo")), (m as Node3D).global_transform, "%d.%d" % [keep.size() - 1, k]])
			k += 1
			m.queue_free()

	# cambios de cada visita: en unos puntos fijos del camino puede haber (o no) un árbol caído,
	# un coche cruzado, un derrumbe... cada vez una cosa distinta
	var var_d: Dictionary = route.get("variations", {})
	var kinds: Array = var_d.get("obstacles", [])
	out["spots"] = spots(route)
	var placed := 0
	var maxn := int(var_d.get("max", 2))
	for i in out["spots"].size():
		var sp: Vector3 = out["spots"][i]
		if kinds.is_empty() or placed >= maxn or (vrng.randf() < 0.45 and not (i == out["spots"].size() - 1 and placed == 0)):
			out["obstacles"].append(["", sp])
			continue
		var kind := str(kinds[vrng.randi() % kinds.size()])
		var ob := obstacle_mesh(kind, vrng)
		ob.position = sp + Vector3(vrng.randf_range(-1.0, 1.0), 0, 0)
		ob.rotation.y = vrng.randf_range(-0.3, 0.3)
		stat.add_child(ob)
		out["obstacles"].append([kind, ob.position])
		placed += 1

	# recursos (sitio cambia un poco en cada visita) y criaturas (siempre en otro sitio)
	for kind in route.get("resources", {}):
		for i in int(route["resources"][kind]):
			var z := vrng.randf_range(-L + 8, -8)
			var x := center_x(route, z) + vrng.randf_range(-HALF + 1.5, HALF - 1.5)
			if absf(x - center_x(route, z)) < 3.2:
				x += 4.0 * signf(x - center_x(route, z) + 0.01)
			x = maxf(x, center_x(route, z) - BANK_FOOT + 1.0)   # no dentro del talud
			var blocked := false
			for av in avoid:
				if Vector2(x - av[0].x, z - av[0].z).length() < float(av[1]):
					blocked = true
			if not blocked:
				out["resources"].append([str(kind), Vector3(x, 0, z)])
	# un grupito rondando cada sitio con botín (en otro sitio cada visita)
	var guard := str((route.get("creatures", [{"type": "infectado"}]) as Array)[0].get("type", "infectado"))
	for k in keep:
		var a := vrng.randf() * TAU
		var gp: Vector3 = k + Vector3(cos(a), 0, sin(a)) * vrng.randf_range(4.0, 8.0)
		gp.x = clampf(gp.x, center_x(route, gp.z) - BANK_FOOT + 1.5, center_x(route, gp.z) + HALF - 2.0)
		for j in vrng.randi_range(1, 2):
			out["creatures"].append([guard, gp + Vector3(vrng.randf_range(-1.5, 1.5), 0, vrng.randf_range(-1.5, 1.5))])
	for c in route.get("creatures", []):
		var size: Array = c.get("size", [1, 1])
		for i in int(c.get("groups", 1)):
			var z := vrng.randf_range(-L + 20, -20)
			var cx := center_x(route, z) + vrng.randf_range(-BANK_FOOT + 2.0, HALF - 3)
			for j in vrng.randi_range(int(size[0]), int(size[1])):
				out["creatures"].append([str(c["type"]), Vector3(cx + vrng.randf_range(-2, 2), 0, z + vrng.randf_range(-2, 2))])
	Builder.merge(stat)
	_flush(root, props)
	return out


## Puntos fijos del tramo donde cada visita puede poner un obstáculo (lejos de los edificios).
static func spots(route: Dictionary) -> Array:
	var L := float(route.get("length", 300))
	var out := []
	var f := 0.18
	while f < 0.9:
		var near := false
		for poi in route.get("pois", []):
			if absf(float(poi.get("at", 0.5)) - f) < 0.07:
				near = true
		if not near:
			out.append(Vector3(center_x(route, -L * f), 0, -L * f))
		f += 0.17
	return out


# ------------------------------------------------------------------ talud
## Zona elevada en el lateral izquierdo: un terraplén de tierra con la cara hacia el camino, musgo arriba,
## rocas asomando y alguna mata. Tiene choque en el pie (no se sube). Se corta junto a las casas de la izquierda
## ("bank": false en el tramo lo quita).
const BANK_FOOT := HALF - 2.6   # pie del talud (desde el centro del camino)
const BANK_BACK := HALF + 5.5   # donde vuelve a bajar, ya detrás de la frontera invisible


## Altura del talud a la altura z (0 junto a las casas de la izquierda).
static func bank_height(route: Dictionary, z: float, left_pois: Array) -> float:
	var ph := float(hash(str(route.get("name", ""))) % 97)
	var h := 1.45 + sin(z / 23.0 + ph) * 0.45 + sin(z / 7.3 + ph * 0.7) * 0.18
	for lp in left_pois:
		var d := absf(z - float(lp[0]))
		h *= clampf((d - float(lp[1])) / 6.0, 0.0, 1.0)
	return h


static func _bank(stat: Node3D, root: Node3D, route: Dictionary, L: float, rng: RandomNumberGenerator, props: Dictionary, left_pois: Array) -> void:
	# perfil: [distancia al centro, fracción de la altura, ¿musgo?]
	var prof := [[BANK_FOOT - 0.3, -0.05, false], [BANK_FOOT + 0.6, 0.45, false], [BANK_FOOT + 1.5, 0.85, false],
		[BANK_FOOT + 2.4, 1.0, true], [HALF + 1.5, 1.05, true], [HALF + 3.5, 0.95, true], [BANK_BACK, 0.6, true], [BANK_BACK + 2.5, -0.05, true]]
	var earth := Color("6b5338")
	var moss := Color({"roquedal": "6e6a40", "montana": "66663c", "costa": "75704a", "via": "596438", "carretera": "56633a"}.get(str(route.get("biome", "")), "4a6230"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev: Array = []
	var z := 4.0
	while z > -L - 4.0:
		var cx := center_x(route, z)
		var h := bank_height(route, z, left_pois)
		var row: Array = []
		var tint := 0.9 + 0.2 * sin(z * 0.37) * sin(z * 0.11 + 1.0)
		for pt in prof:
			var y: float = float(pt[1]) * h
			var col: Color = (moss * tint).lerp(earth, 0.15) if pt[2] else earth * (0.85 + 0.15 * float(pt[1]))
			row.append([Vector3(cx - float(pt[0]), y, z), col])
		if not prev.is_empty():
			for k in row.size() - 1:
				var a: Array = prev[k]
				var b: Array = prev[k + 1]
				var c: Array = row[k]
				var d: Array = row[k + 1]
				for tri in [[a, b, c], [b, d, c]]:
					for v in tri:
						st.set_color(v[1] as Color)
						st.add_vertex(v[0])
		prev = row
		z -= STEP
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Talud"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # sin sombra propia (rayas en el móvil)
	var holder := Node3D.new()   # aparte del Builder.merge (si no, perdería el «sin sombra»)
	holder.name = "TaludAparte"
	holder.set_meta("no_merge", true)
	holder.add_child(mi)
	stat.add_child(holder)
	# choque en el pie: no se sube al talud
	var wall := StaticBody3D.new()
	wall.name = "Talud_choque"
	root.add_child(wall)
	z = 0.0
	while z > -L:
		if bank_height(route, z - 5.0, left_pois) > 0.3:
			var cs := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = Vector3(2.4, 3.0, 10.4)
			cs.shape = b
			cs.position = Vector3(center_x(route, z - 5.0) - (BANK_FOOT + 1.2), 1.5, z - 5.0)
			cs.rotation.y = atan2(center_x(route, z) - center_x(route, z - 10.0), 10.0)
			wall.add_child(cs)
		z -= 10.0
	# rocas que asoman de la cara, musgo encima y alguna mata en lo alto
	z = 1.0
	while z > -L - 2.0:
		var h := bank_height(route, z, left_pois)
		var cx := center_x(route, z)
		if h > 0.4:
			if rng.randf() < 0.42:
				var sc := rng.randf_range(0.8, 1.5)
				var px := cx - (BANK_FOOT + rng.randf_range(0.4, 1.4))
				var py := h * rng.randf_range(0.1, 0.35)
				_add(props, "%s_%d" % [["rocaa", "rocab", "rocac"][rng.randi() % 3], rng.randi() % 3 + 1],
					_tr(Vector3(px, py - 0.15, z + rng.randf_range(-0.8, 0.8)), rng.randf() * TAU, Vector3(sc, sc * rng.randf_range(0.7, 1.2), sc)))
				if rng.randf() < 0.7:
					_add(props, "musgo_%d" % (rng.randi() % 3 + 1), _tr(Vector3(px, py - 0.15 + sc * 0.55, z), rng.randf() * TAU, Vector3(sc * 0.75, sc * 0.3, sc * 0.75)))
			if rng.randf() < 0.5:
				_add(props, "musgo_%d" % (rng.randi() % 3 + 1), _tr(Vector3(cx - rng.randf_range(BANK_FOOT + 2.5, HALF + 3.0), h - 0.04, z + rng.randf_range(-0.9, 0.9)),
					rng.randf() * TAU, Vector3(rng.randf_range(0.9, 1.6), rng.randf_range(0.18, 0.3), rng.randf_range(0.9, 1.6))))
			if rng.randf() < 0.22:
				_add(props, "mata_%d" % (rng.randi() % 3 + 1), _tr(Vector3(cx - rng.randf_range(BANK_FOOT + 2.4, HALF + 3.0), h, z), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.5, 0.9)))
		z -= STEP


# ------------------------------------------------------------------ camino
static func _strip(route: Dictionary, L: float, half_w: float, y: float, col: Color, off := 0.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(col.srgb_to_linear())   # el renderizador compatible toma el color de vértice como lineal
	var z := 2.0
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var first := true
	while z > -L - 2.0:
		var cx := center_x(route, z) + off
		var l := Vector3(cx - half_w, y, z)
		var r := Vector3(cx + half_w, y, z)
		if not first:
			st.set_normal(Vector3.UP)
			st.add_vertex(prev_l)
			st.add_vertex(r)
			st.add_vertex(prev_r)
			st.add_vertex(prev_l)
			st.add_vertex(l)
			st.add_vertex(r)
		prev_l = l
		prev_r = r
		first = false
		z -= STEP
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := Builder.mat(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	return mi


static func _road(root: Node3D, route: Dictionary, L: float, props: Dictionary) -> void:
	match str(route.get("road", "tierra")):
		"asfalto":
			root.add_child(_strip(route, L, 4.2, 0.03, Color("8a7a5a")))      # arcén de tierra
			root.add_child(_strip(route, L, 3.4, 0.05, Color("4a4a4c")))
			var z := 0.0
			while z > -L:   # línea discontinua
				var a := Vector3(center_x(route, z), 0.07, z)
				var b := Vector3(center_x(route, z - 2.5), 0.07, z - 2.5)
				_add(props, "raya", Transform3D(Basis(Vector3.UP, atan2(a.x - b.x, a.z - b.z)), (a + b) / 2.0))
				z -= 6.0
		"via":
			root.add_child(_strip(route, L, 2.4, 0.04, Color("8b8576")))      # balasto
			var z2 := 0.0
			while z2 > -L:
				var ang := atan2(center_x(route, z2) - center_x(route, z2 - 1.0), 1.0)
				_add(props, "traviesa", Transform3D(Basis(Vector3.UP, ang), Vector3(center_x(route, z2), 0.08, z2)))
				z2 -= 0.9
			for side in [-0.72, 0.72]:
				root.add_child(_strip(route, L, 0.06, 0.16, Color("6e6a66"), side))
			root.add_child(_strip(route, L, 1.2, 0.035, Color("7a6a4c"), 3.6))   # senda al lado de la vía
		_:
			root.add_child(_strip(route, L, 2.4, 0.03, Color("9a7a52")))
			for side in [-1.1, 1.1]:   # rodadas
				root.add_child(_strip(route, L, 0.25, 0.04, Color("7d6142"), side))


static func _sign(root: Node3D, pos: Vector3, _txt: String) -> void:
	root.add_child(Builder.part(Builder.box(Vector3(0.12, 1.8, 0.12)), Color("5a4232"), pos + Vector3(0, 0.9, 0)))
	var board := Builder.part(Builder.box(Vector3(1.4, 0.4, 0.06)), Color("b8955e"), pos + Vector3(0.4, 1.55, 0))
	root.add_child(board)
	root.add_child(Builder.part(Builder.box(Vector3(1.0, 0.06, 0.07)), Color("3b2a1a"), pos + Vector3(0.4, 1.55, 0)))


# ------------------------------------------------------------------ piezas repetidas (MultiMesh)
## Decorado que se repite cientos de veces (pinos, rocas, cañas, traviesas): una malla por tipo
## dibujada con MultiMesh, que en el móvil es muchísimo más barato que un nodo por pieza.
static var _protos := {}


static func _add(props: Dictionary, key: String, t: Transform3D) -> void:
	if not props.has(key):
		props[key] = []
	props[key].append(t)


static func _tr(pos: Vector3, rot_y: float, scl: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rot_y).scaled(scl), pos)


static func proto(key: String) -> Mesh:
	if _protos.has(key):
		return _protos[key]
	var n := Node3D.new()
	var parts := key.split("_")
	var v := int(parts[parts.size() - 1]) if parts[parts.size() - 1].is_valid_int() else 1
	match parts[0]:
		"pinoa": n.add_child(Nature.pine_a(v))
		"pinob": n.add_child(Nature.pine_b(v))
		"pinoc": n.add_child(Nature.pine_c(v))
		"rocaa": n.add_child(Nature.rock_a(v))
		"rocab": n.add_child(Nature.rock_b(v))
		"rocac": n.add_child(Nature.rock_c(v))
		"mata": n.add_child(Builder.part(Nature.blob(v * 13 + 5, 0.3, 6, 3), Color("3e5a30")))
		"musgo": n.add_child(Builder.part(Nature.blob(v * 7 + 31, 0.18, 9, 3), Color("4a6a2c")))
		"caña": n.add_child(Builder.part(Builder.cyl(0.0, 0.05, 1.0), Color("7a8a46"), Vector3(0, 0.5, 0)))
		"raya": n.add_child(Builder.part(Builder.box(Vector3(0.18, 0.02, 2.5)), Color("d8d2b0")))
		"traviesa": n.add_child(Builder.part(Builder.box(Vector3(2.6, 0.08, 0.25)), Color("5a4232")))
		"poste": n.add_child(Builder.part(Builder.box(Vector3(0.12, 1.3, 0.12)), Color("5a4232"), Vector3(0, 0.65, 0)))
		"tabla":
			n.add_child(Builder.part(Builder.box(Vector3(0.06, 0.08, 2.0)), Color("7a5a3a"), Vector3(0, 1.05, 0)))
			n.add_child(Builder.part(Builder.box(Vector3(0.06, 0.08, 2.0)), Color("7a5a3a"), Vector3(0, 0.55, 0)))
	Builder.merge(n)
	var am := ArrayMesh.new()
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var tr := mi.transform
		var par := mi.get_parent()
		while par != null and par != n:
			tr = (par as Node3D).transform * tr
			par = par.get_parent()
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for k in verts.size():
				verts[k] = tr * verts[k]
			arr[Mesh.ARRAY_VERTEX] = verts
			if arr[Mesh.ARRAY_NORMAL] != null:
				var nb := tr.basis.inverse().transposed()
				var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				for k in norms.size():
					norms[k] = (nb * norms[k]).normalized()
				arr[Mesh.ARRAY_NORMAL] = norms
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var m: Material = mi.material_override if mi.material_override else mi.mesh.surface_get_material(si)
			am.surface_set_material(am.get_surface_count() - 1, m)
	n.free()
	_protos[key] = am
	return am


static func _flush(root: Node3D, props: Dictionary) -> void:
	for key in props:
		var list: Array = props[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = proto(str(key))
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = str(key)
		mmi.multimesh = mm
		root.add_child(mmi)


# ------------------------------------------------------------------ fronteras
## Una pared invisible y el decorado que la justifica a lo largo de un lado (side = -1 izq., 1 dcha.).
static func _border(stat: Node3D, root: Node3D, route: Dictionary, L: float, side: float, kind: String, rng: RandomNumberGenerator, props: Dictionary) -> void:
	var wall := StaticBody3D.new()
	wall.name = "Frontera_izq" if side < 0.0 else "Frontera_dcha"
	root.add_child(wall)
	var z := 0.0
	while z > -L:
		var cx := center_x(route, z - 5.0)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(1.0, 4.0, 10.4)
		cs.shape = b
		cs.position = Vector3(cx + side * (HALF + 0.5), 2.0, z - 5.0)
		cs.rotation.y = atan2(center_x(route, z) - center_x(route, z - 10.0), 10.0)
		wall.add_child(cs)
		z -= 10.0
	var e := HALF + 0.8     # donde empieza la frontera
	if side < 0.0 and bool(route.get("bank", true)):
		e += BANK_BACK - HALF + 0.6   # a la izquierda está el talud: la frontera empieza detrás

	# franjas continuas (agua, barranco, terraplén)
	match kind:
		"arroyo":
			stat.add_child(_strip(route, L, 2.75, 0.04, Color("6e9aa6"), side * (e + 3.2)))
			stat.add_child(_strip(route, L, 0.5, 0.05, Color("6b5a40"), side * (e + 0.2)))
		"rio":
			stat.add_child(_strip(route, L, 9.0, 0.04, Color("5f8f9e"), side * (e + 9.5)))
			stat.add_child(_strip(route, L, 0.7, 0.06, Color("7a6a4a"), side * (e + 0.3)))
		"barranco":
			stat.add_child(_strip(route, L, 6.0, 0.05, Color("2a2620"), side * (e + 6.5)))
			stat.add_child(_strip(route, L, 0.8, 0.055, Color("4a4034"), side * (e + 1.0)))
		"terraplen":
			stat.add_child(_strip(route, L, 3.5, 0.05, Color("a39a62"), side * (e + 3.0)))
			stat.add_child(_strip(route, L, 0.3, 0.06, Color("6b6440"), side * (e + 0.2)))
		"acantilado":
			stat.add_child(_strip(route, L, 25.0, 0.03, Color("4e7f94"), side * (e + 30.0)))
			stat.add_child(_strip(route, L, 3.0, 0.04, Color("c9b98a"), side * (e + 4.0)))
	z = 2.0
	while z > -L - 4.0:
		var cx := center_x(route, z)
		var x := cx + side * e
		match kind:
			"pinar_denso":
				for row in 4:
					if rng.randf() < 0.85:
						_add(props, "%s_%d" % [["pinoa", "pinob", "pinoc"][rng.randi() % 3], rng.randi() % 3 + 1],
							_tr(Vector3(x + side * (row * 2.2 + rng.randf_range(-0.6, 0.6)), 0, z + rng.randf_range(-0.9, 0.9)), rng.randf() * TAU, Vector3.ONE * rng.randf_range(1.0, 1.45)))
				if rng.randf() < 0.5:
					_add(props, "mata_%d" % (rng.randi() % 3 + 1), _tr(Vector3(x - side * 0.8, 0, z), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.5, 0.8)))
			"arroyo":
				if rng.randf() < 0.45:
					_add(props, "rocaa_%d" % (rng.randi() % 3 + 1), _tr(Vector3(x + side * rng.randf_range(0.0, 1.0), 0, z), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.25, 0.45)))
				if rng.randf() < 0.4:
					_add(props, "pinob_%d" % (rng.randi() % 3 + 1), _tr(Vector3(x + side * 7.5, 0, z), rng.randf() * TAU, Vector3.ONE * 1.3))
				_reeds(props, Vector3(x + side * 0.9, 0, z), rng, 2)
			"rio":
				_reeds(props, Vector3(x + side * 0.5, 0, z), rng, 3)
			"canaveral":
				for k in 4:
					_reeds(props, Vector3(x + side * k * 1.4, 0, z + rng.randf_range(-0.8, 0.8)), rng, 5)
			"barranco":
				if rng.randf() < 0.8:
					_add(props, "rocab_%d" % (rng.randi() % 3 + 1), _tr(Vector3(x + side * 0.6, 0, z), rng.randf() * TAU,
						Vector3(rng.randf_range(0.35, 0.6), rng.randf_range(0.25, 0.4), rng.randf_range(0.35, 0.6))))
			"penas", "acantilado":
				# pared de peñascos: dos filas grandes y otra más alta detrás
				for row in (3 if kind == "penas" else 1):
					if rng.randf() < 0.8:
						var sc := rng.randf_range(1.3, 2.2) + row * 0.6
						_add(props, "%s_%d" % [["rocaa", "rocab", "rocac"][rng.randi() % 3], rng.randi() % 3 + 1],
							_tr(Vector3(x + side * (1.2 + row * 2.6 + rng.randf_range(-0.5, 0.5)), 0, z + rng.randf_range(-0.8, 0.8)), rng.randf() * TAU,
								Vector3(sc, sc * rng.randf_range(1.0, 1.8), sc)))
			"vallado":
				if int(-z / STEP) % 2 == 0:
					_add(props, "poste", _tr(Vector3(x, 0, z), 0.0, Vector3.ONE))
				_add(props, "tabla", _tr(Vector3(x, 0, z - STEP / 2.0), atan2(center_x(route, z) - center_x(route, z - STEP), STEP), Vector3.ONE))
				if rng.randf() < 0.35:
					_add(props, "pinoc_%d" % (rng.randi() % 3 + 1), _tr(Vector3(x + side * rng.randf_range(3, 8), 0, z), rng.randf() * TAU, Vector3.ONE))
				if rng.randf() < 0.5:
					_add(props, "mata_%d" % (rng.randi() % 3 + 1), _tr(Vector3(x + side * 1.2, 0, z), rng.randf() * TAU, Vector3.ONE * 0.6))
			"terraplen":
				if rng.randf() < 0.45:
					_add(props, "rocaa_%d" % (rng.randi() % 3 + 1), _tr(Vector3(x + side * rng.randf_range(0.4, 4.0), 0, z), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.3, 0.6)))
				if rng.randf() < 0.5:
					_add(props, "mata_%d" % (rng.randi() % 3 + 1), _tr(Vector3(x + side * rng.randf_range(1.0, 5.0), 0, z), rng.randf() * TAU, Vector3.ONE * 0.6))
				for row in 2:
					if rng.randf() < 0.7:
						_add(props, "%s_%d" % [["pinoa", "pinoc"][rng.randi() % 2], rng.randi() % 3 + 1],
							_tr(Vector3(x + side * (7.0 + row * 2.4 + rng.randf_range(-0.5, 0.5)), 0, z), rng.randf() * TAU, Vector3.ONE * rng.randf_range(1.0, 1.3)))
		# más allá de la frontera: campo con árboles y matas sueltos (que no se vea vacío)
		if kind not in ["rio", "acantilado", "barranco"] and rng.randf() < 0.55:
			var far := x + side * rng.randf_range(10.0, 34.0)
			if rng.randf() < 0.6:
				_add(props, "%s_%d" % [["pinoa", "pinob", "pinoc"][rng.randi() % 3], rng.randi() % 3 + 1],
					_tr(Vector3(far, 0, z + rng.randf_range(-1, 1)), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.9, 1.4)))
			else:
				_add(props, "mata_%d" % (rng.randi() % 3 + 1), _tr(Vector3(far, 0, z), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.5, 0.9)))
		z -= STEP


static func _reeds(props: Dictionary, pos: Vector3, rng: RandomNumberGenerator, n: int) -> void:
	for k in n:
		var h := rng.randf_range(1.0, 1.9)
		var t := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))).scaled(Vector3(1.8, h, 1.8)),
			pos + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)))
		_add(props, "caña", t)


# ------------------------------------------------------------------ edificios y cosas del camino
static func _box(r: Node3D, size: Vector3, pos: Vector3, col: Color, rot_y := 0.0) -> MeshInstance3D:
	var m := Builder.part(Builder.box(size), col, pos)
	m.rotation.y = rot_y
	r.add_child(m)
	return m


# ------------------------------------------------------------- casas
## Casas por dentro: se entra por la puerta; con el jugador dentro se esconden el tejado y la parte
## alta de las paredes (world._update_houses) y se ven las habitaciones y sus muebles registrables.
## Los muebles quedan como Marker3D «Mueble» con meta "tipo" (id de containers.json); el mundo pone
## ahí el contenedor. Distribuciones (frente = -Z, puerta en la fachada):
const LAYOUTS := {
	# casa de labranza / de la playa (8 x 6): cocina a la izquierda; salón y dormitorio a la derecha
	"casa": {"door": [-2.6, -1.4],
		"walls": [[0.4, -3.0, 0.4, 3.0, [-2.2, -1.2]], [0.4, 0.2, 4.0, 0.2, [1.6, 2.6]]],
		"floor": [["8a6a48", -4.0, -3.0, 0.4, 3.0], ["9a8a70", 0.4, -3.0, 4.0, 0.2], ["7a5a3a", 0.4, 0.2, 4.0, 3.0]],
		"furniture": [["alacena", -3.2, 2.62, 0], ["nevera", -1.9, 2.55, 0], ["fregadero", -3.58, 0.3, -90],
			["aparador", 2.2, -2.62, 180], ["botiquin_pared", 3.72, -1.3, 90], ["ropero", 2.4, 2.58, 0], ["mesilla", 3.6, 1.0, 90]]},
	# tienda de carretera (8 x 6): sala con góndolas y mostrador; almacén al fondo
	"tienda": {"door": [-0.6, 0.6],
		"walls": [[-4.0, 1.4, 4.0, 1.4, [2.3, 3.4]]],
		"floor": [["9a958a", -4.0, -3.0, 4.0, 1.4], ["7a6a58", -4.0, 1.4, 4.0, 3.0]],
		"furniture": [["estanteria_tienda", -2.5, -0.4, 0], ["estanteria_tienda", -2.5, 0.85, 180], ["caja_registradora", 2.6, -1.6, 90],
			["cajas_almacen", -2.6, 2.4, 0], ["bidon", -0.9, 2.45, 0], ["cajas_almacen", 1.0, 2.4, 0]]},
	# tienda de la gasolinera (7 x 4)
	"gasolinera": {"door": [-0.6, 0.6], "walls": [],
		"floor": [["9a958a", -3.5, -2.0, 3.5, 2.0]],
		"furniture": [["maquina_bebidas", -2.85, 1.5, 0], ["estanteria_tienda", 0.2, 1.62, 0], ["caja_registradora", 2.5, -0.9, 90]]},
	# casitas del pueblo (5,5 x 4,5), una habitación cada una
	"p_cocina": {"door": [-0.6, 0.6], "walls": [], "floor": [["8a6a48", -2.75, -2.25, 2.75, 2.25]],
		"furniture": [["alacena", -1.6, 1.88, 0], ["nevera", 0.4, 1.8, 0], ["fregadero", -2.33, -0.6, -90]]},
	"p_dormitorio": {"door": [-0.6, 0.6], "walls": [], "floor": [["7a5a3a", -2.75, -2.25, 2.75, 2.25]],
		"furniture": [["ropero", -1.2, 1.86, 0], ["mesilla", 2.35, 1.3, 90], ["aparador", 1.4, 1.9, 0]]},
	"p_bano": {"door": [-0.6, 0.6], "walls": [], "floor": [["c8c4b8", -2.75, -2.25, 2.75, 2.25]],
		"furniture": [["botiquin_pared", 2.46, 0.6, 90], ["aparador", -1.3, 1.9, 0]]},
	"p_garaje": {"door": [-0.9, 0.9], "walls": [], "floor": [["6a6a62", -2.75, -2.25, 2.75, 2.25]],
		"furniture": [["banco_garaje", -1.0, 1.82, 0], ["bidon", 1.9, 1.75, 0], ["cajas_almacen", -2.1, -0.9, -90]]},
	# La Atalaya: casa grande (12 x 8) de la guardia; el cuarto del líder al fondo a la derecha
	"casa_lider": {"size": [12.0, 8.0], "door": [-0.8, 0.8],
		"walls": [],
		"floor": [["7a5a3a", -6.0, -4.0, 6.0, 4.0]],
		"furniture": [["cajas_almacen", -5.3, 3.3, 0], ["aparador", 3.0, 3.62, 0], ["cajas_almacen", 5.2, 3.3, 0], ["alacena", -3.4, 3.62, 0]],
		"props": [["litera", 0.2, 3.45, 0], ["litera", 5.5, 0.2, 90], ["mesa", -1.8, -0.4, 0], ["banco", -1.8, -1.2, 0],
			["banco", -1.8, 0.4, 0], ["chimenea", 2.8, -3.62, 180], ["armero_arcos", 5.85, -2.4, 90]],
		# planta de arriba: la jefa (despacho a la izquierda, dormitorio a la derecha); escalera pegada a la pared izquierda
		"upper": {"h": 2.8, "stairs": [-5.95, -3.5, -4.8, 1.6],
			"walls": [[1.0, -4.0, 1.0, 4.0, [-0.5, 0.5]]],
			"floor": [["8a6a48", -6.0, -4.0, 1.0, 4.0], ["6e4b2e", 1.0, -4.0, 6.0, 4.0]],
			"furniture": [["ropero", 3.2, 3.58, 0], ["mesilla", 5.6, 1.2, 90], ["aparador", -2.4, 3.62, 0], ["alacena", 0.62, -2.6, 90]],
			"props": [["cama", 4.3, -2.2, 0], ["mesa", -2.2, -0.8, 90], ["alfombra", -2.0, 1.4, 0], ["alfombra", 3.6, 0.8, 90]]}},
	# Base Centinela: barracón (10 x 5) con taquillas y armero; puesto de mando (7 x 5)
	"barracon": {"size": [10.0, 5.0], "door": [-0.7, 0.7], "walls": [], "floor": [["5f6450", -5.0, -2.5, 5.0, 2.5]],
		"furniture": [["taquilla_militar", -3.6, 1.98, 0], ["taquilla_militar", -1.6, 1.98, 0], ["taquilla_militar", 1.6, 1.98, 0],
			["taquilla_militar", 3.6, 1.98, 0], ["armero_militar", -4.6, -0.6, -90], ["caja_militar", 4.3, -1.5, 90]]},
	"mando": {"size": [7.0, 5.0], "door": [-0.6, 0.6], "walls": [], "floor": [["6a6458", -3.5, -2.5, 3.5, 2.5]],
		"furniture": [["mesa_mando", 0.0, 1.7, 0], ["armero_militar", 3.1, 0.6, 90], ["caja_militar", -2.6, 1.75, 0]]},
	# Villamuralla: cárcel (10 x 7) con tres celdas de barrotes al fondo y la mesa del carcelero
	"carcel": {"size": [10.0, 7.0], "door": [-3.8, -2.6],
		"walls": [[-1.7, 0.0, -1.7, 3.5, []], [1.7, 0.0, 1.7, 3.5, []]],
		"floor": [["7d7b74", -5.0, -3.5, 5.0, 0.0], ["6a6862", -5.0, 0.0, 5.0, 3.5]],
		"furniture": [["aparador", 4.62, -2.4, 90], ["botiquin_pared", -4.72, -1.2, -90]],
		"props": [["barrotes", -3.35, 0.0, 0], ["barrotes", 0.0, 0.0, 0], ["barrotes", 3.35, 0.0, 0],
			["litera", -3.35, 3.0, 0], ["litera", 0.0, 3.0, 0], ["litera", 3.35, 3.0, 0], ["mesa", 2.2, -0.9, 0]]},
	# El Desguace: nave del jefe de los Chatarreros (16 x 10): almacén con el trono de neumáticos y su despacho al fondo
	"nave_jefe": {"size": [16.0, 10.0], "door": [-1.4, 1.4],
		"walls": [[3.0, 1.0, 3.0, 5.0, [2.2, 3.4]], [3.0, 1.0, 8.0, 1.0, []]],
		"floor": [["5a5650", -8.0, -5.0, 8.0, 5.0], ["6e4b2e", 3.0, 1.0, 8.0, 5.0]],
		"furniture": [["caja_militar", -7.2, 4.2, 0], ["armero_militar", -7.62, 0.5, -90], ["cajas_almacen", -4.8, 4.3, 0],
			["mesa_mando", 5.6, 4.3, 0], ["taquilla_militar", 7.6, 2.4, 90]],
		"props": [["trono", -1.2, 3.3, 0], ["armero_fusiles", 0.8, 4.85, 0], ["mesa", -4.5, -1.5, 0], ["banco", -4.5, -2.3, 0]]},
	# Penal de Sierra Quebrada: el pabellón central (22 x 12, dos plantas) para atrincherarse. Abajo: vestíbulo, pasillo,
	# dos salas con puerta al exterior (laterales), escalera, comedor y enfermería. Arriba: pasillo, dormitorio, sala de
	# guardia con troneras a la fachada y archivo. "rooms"/"links" = mapa de habitaciones para que los infectados vayan
	# por puertas y escalera (NavRooms); "barricades" = huecos que se pueden atrancar (PrisonEvent).
	"pabellon_penal": {"size": [22.0, 12.0], "door": [-1.0, 1.0], "side_doors": {"w": [-4.5, -3.3], "e": [-4.5, -3.3]},
		"low_windows": {"n": [[-4.2, -3.0], [3.0, 4.2]], "s": [[0.6, 1.8], [4.2, 5.4]]},
		"walls": [[-11.0, -1.5, -2.0, -1.5, [-7.0, -6.0]], [2.0, -1.5, 11.0, -1.5, [6.0, 7.0]], [-2.0, -6.0, -2.0, -1.5, []], [2.0, -6.0, 2.0, -1.5, []],
			[-11.0, 1.5, -6.0, 1.5, [-8.5, -7.3]], [-6.0, 1.5, 3.0, 1.5, [-2.0, -1.0]], [3.0, 1.5, 11.0, 1.5, [6.0, 7.0]], [-6.0, 1.5, -6.0, 6.0, []], [3.0, 1.5, 3.0, 6.0, []]],
		"floor": [["77746c", -11.0, -6.0, 11.0, -1.5], ["6a6760", -11.0, -1.5, 11.0, 1.5], ["77746c", -11.0, 1.5, 11.0, 6.0]],
		"furniture": [["botiquin_penal", 10.55, 4.0, 90], ["taquilla_celda", -10.6, -5.2, -90], ["taquilla_celda", 10.6, -5.2, 90]],
		"props": [["mesa", -1.5, 3.8, 0], ["banco", -1.5, 3.0, 0], ["banco", -1.5, 4.6, 0], ["mesa", -4.2, 3.8, 0], ["litera", 9.0, -5.3, 0],
			["litera", 6.4, -5.3, 0], ["cama", 7.0, 4.8, 0], ["cama", 9.5, 2.5, 90], ["banco", -8.0, -5.4, 0]],
		# escalera ancha (1,6 m) pegada a la pared izquierda: se sube desde el fondo (z 5,5) hacia el pasillo (z 2) y arriba
		# se sale por el hueco de la pared del pasillo (z 1,5)
		"upper": {"h": 2.8, "stairs": [-10.85, 5.5, -9.25, 2.0], "stairs_open": 0.35, "windows": [[-9.0, -7.5], [-4.6, -3.2], [3.6, 5.2], [7.8, 9.4]],
			"walls": [[-11.0, -1.5, -2.0, -1.5, [-7.0, -6.0]], [-2.0, -1.5, 11.0, -1.5, [2.0, 3.0]], [-11.0, 1.5, -6.0, 1.5, [-10.85, -9.25]],
				[-6.0, 1.5, 11.0, 1.5, [0.0, 1.0]], [-6.0, 1.5, -6.0, 6.0, []], [-2.0, -6.0, -2.0, -1.5, []]],
			"floor": [["7a7064", -11.0, -6.0, 11.0, -1.5], ["6b6359", -11.0, -1.5, 11.0, 1.5], ["7a7064", -11.0, 1.5, 11.0, 6.0]],
			"furniture": [["estanteria_municion_penal", 6.0, -1.95, 180], ["botiquin_penal", -2.4, 5.55, 0]],
			"props": [["litera", -9.0, -5.3, 0], ["litera", -5.0, -5.3, 0], ["mesa", 4.5, 3.8, 0], ["armero_fusiles", 10.85, -3.6, 90], ["mesa", 1.0, -4.0, 0]]},
		"rooms": [["vest", 0, -2.0, -6.0, 2.0, -1.5], ["pas", 0, -11.0, -1.5, 11.0, 1.5], ["so", 0, -11.0, -6.0, -2.0, -1.5], ["se", 0, 2.0, -6.0, 11.0, -1.5],
			["pie", 0, -9.25, 4.3, -6.0, 6.0], ["esc", 0, -11.0, 1.5, -6.0, 6.0], ["com", 0, -6.0, 1.5, 3.0, 6.0], ["enf", 0, 3.0, 1.5, 11.0, 6.0],
			["tramo", -1, -10.85, 2.0, -9.25, 5.5],
			["esc2", 1, -11.0, 1.5, -6.0, 6.0], ["pas2", 1, -11.0, -1.5, 11.0, 1.5], ["dorm", 1, -11.0, -6.0, -2.0, -1.5], ["guar", 1, -2.0, -6.0, 11.0, -1.5],
			["arch", 1, -6.0, 1.5, 11.0, 6.0]],
		"links": [["out", "vest", 0.0, -6.0], ["out", "so", -11.0, -3.9], ["out", "se", 11.0, -3.9], ["out", "so", -3.6, -6.0], ["out", "se", 3.6, -6.0],
			["out", "com", 1.2, 6.0], ["out", "enf", 4.8, 6.0], ["vest", "pas", 0.0, -1.5], ["so", "pas", -6.5, -1.5],
			["se", "pas", 6.5, -1.5], ["pas", "esc", -7.9, 1.5], ["pas", "com", -1.5, 1.5], ["pas", "enf", 6.5, 1.5], ["esc", "pie", -8.0, 4.0],
			["pie", "tramo", -9.7, 5.0], ["tramo", "esc2", -10.05, 1.85], ["esc2", "pas2", -10.05, 1.5], ["pas2", "dorm", -6.5, -1.5], ["pas2", "guar", 2.5, -1.5],
			["pas2", "arch", 0.5, 1.5]],
		# huecos que se tapian: [x, z, giro, ancho, planta, tipo] (puerta 5 s, ventana 3 s)
		"barricades": [[0.0, -6.0, 0, 2.0, 0, "puerta"], [-11.0, -3.9, 90, 1.2, 0, "puerta"], [11.0, -3.9, 90, 1.2, 0, "puerta"],
			[-3.6, -6.0, 0, 1.2, 0, "ventana"], [3.6, -6.0, 0, 1.2, 0, "ventana"], [1.2, 6.0, 0, 1.2, 0, "ventana"], [4.8, 6.0, 0, 1.2, 0, "ventana"],
			[-7.9, 1.5, 0, 1.2, 0, "puerta"], [-10.05, 1.5, 0, 1.6, 1, "puerta"]]},
	# Penal de Sierra Quebrada: módulo de celdas (14 x 9): pasillo delante y cuatro celdas de barrotes al fondo
	"modulo_celdas": {"size": [14.0, 9.0], "door": [-0.9, 0.9],
		"walls": [[-3.5, 0.5, -3.5, 4.5, []], [0.0, 0.5, 0.0, 4.5, []], [3.5, 0.5, 3.5, 4.5, []]],
		"floor": [["7d7b74", -7.0, -4.5, 7.0, 0.5], ["6a6862", -7.0, 0.5, 7.0, 4.5]],
		# rejas abiertas (motín): se entra a cada celda; la litera va de lado contra la pared izquierda y deja paso
		"furniture": [["taquilla_celda", -4.1, 4.0, 0], ["taquilla_celda", 6.4, 4.0, 0]],
		"props": [["reja_abierta", -5.25, 0.5, 0], ["reja_abierta", -1.75, 0.5, 0], ["reja_abierta", 1.75, 0.5, 0], ["reja_abierta", 5.25, 0.5, 0],
			["litera", -6.2, 3.15, 90], ["litera", -2.7, 3.15, 90], ["litera", 0.8, 3.15, 90], ["litera", 4.3, 3.15, 90], ["banco", -3.0, -3.6, 0], ["banco", 3.0, -3.6, 0]]},
	# armería del penal (14 x 8): estanterías de armas, munición, armero blindado (tarjeta del alcaide) y la enfermería
	"armeria_penal": {"size": [14.0, 8.0], "door": [-1.0, 1.0],
		"walls": [[3.8, -4.0, 3.8, 4.0, [-1.8, -0.6]]],
		"floor": [["6a6458", -7.0, -4.0, 3.8, 4.0], ["5a5650", 3.8, -4.0, 7.0, 4.0]],
		"furniture": [["estanteria_cuerpo_penal", -5.0, 3.62, 0], ["estanteria_fuego_penal", -2.2, 3.62, 0], ["estanteria_municion_penal", 0.8, 3.55, 0],
			["armero_blindado_penal", 6.55, 1.6, 90], ["botiquin_penal", -6.6, -1.6, -90]],
		"props": [["armero_fusiles", 6.85, -2.2, 90], ["mesa", -1.0, -1.2, 0], ["mostrador", 5.4, -3.2, 0]]},
	# despacho del alcaide (8 x 6): escritorio con la tarjeta, archivadores y alfombra
	"despacho_alcaide": {"size": [8.0, 6.0], "door": [-0.6, 0.6], "walls": [],
		"floor": [["6e4b2e", -4.0, -3.0, 4.0, 3.0]],
		"furniture": [["escritorio_alcaide", 0.0, 2.2, 0]],
		"props": [["alfombra", 0.0, 0.2, 0], ["armero_fusiles", -3.85, 1.0, 90]]},
	# almacén y comedor del penal (10 x 7): material de obra para las defensas
	"almacen_penal": {"size": [10.0, 7.0], "door": [-0.8, 0.8], "walls": [],
		"floor": [["7a766c", -5.0, -3.5, 5.0, 3.5]],
		"furniture": [["cajas_material_penal", -3.4, 2.7, 0], ["botiquin_penal", 4.55, 1.2, 90]],
		"props": [["mesa", 0.5, -0.6, 0], ["banco", 0.5, -1.4, 0], ["banco", 0.5, 0.2, 0]]},
	# farmacia (8 x 6): mostrador, estanterías detrás y la cruz verde en la fachada
	"farmacia": {"door": [-0.6, 0.6], "walls": [],
		"floor": [["d8d4c8", -4.0, -3.0, 4.0, 3.0]],
		"furniture": [["estanteria_tienda", -2.3, 2.6, 0], ["estanteria_tienda", 1.0, 2.6, 0], ["botiquin_pared", 3.72, 1.2, 90]],
		"props": [["mostrador", -1.0, 0.3, 0], ["cruz_farmacia", 2.4, -3.1, 0]]},
	# armería (8 x 6): armero de pared con fusiles, yunque del armero y cajas
	"armeria": {"door": [-0.6, 0.6], "walls": [],
		"floor": [["6a6458", -4.0, -3.0, 4.0, 3.0]],
		"furniture": [["cajas_almacen", -2.8, 2.4, 0], ["caja_militar", 2.9, 2.2, 0]],
		"props": [["armero_fusiles", 0.0, 2.85, 0], ["armero_fusiles", -3.85, -0.6, 90]]},
	# Estación de tren (14 x 7): vestíbulo con bancos y consigna; la taquilla de billetes al fondo a la derecha
	"estacion": {"size": [14.0, 7.0], "door": [-0.9, 0.9],
		"walls": [[3.6, -3.5, 3.6, 3.5, [-2.6, -1.4]]],
		"floor": [["b5ab94", -7.0, -3.5, 3.6, 3.5], ["8a6a48", 3.6, -3.5, 7.0, 3.5]],
		"furniture": [["consigna", -6.62, 1.4, -90], ["consigna", -6.62, -1.0, -90], ["maquina_bebidas", 2.6, 3.1, 0],
			["caja_registradora", 5.3, 0.2, 180], ["aparador", 5.4, 3.12, 0]],
		"props": [["banco", -3.6, -0.4, 0], ["banco", -3.6, 1.6, 180], ["banco", -0.2, -0.4, 0], ["banco", -0.2, 1.6, 180],
			["mostrador", 3.95, 1.0, 90]]},
	# taller de locomotoras (12 x 8): banco, bidones y el armario de repuestos del fondo
	"taller_tren": {"size": [12.0, 8.0], "door": [-1.6, 1.6], "walls": [],
		"floor": [["5f5c56", -6.0, -4.0, 6.0, 4.0]],
		"furniture": [["banco_garaje", -3.4, 3.6, 0], ["bidon", -5.4, 3.5, 0], ["cajas_almacen", 1.0, 3.45, 0],
			["caja_repuestos", 4.6, 3.65, 0], ["bidon", 5.5, -3.0, 0]],
		"props": [["yunque", -2.0, 0.2, 0], ["mesa", 2.2, 0.4, 90]]},
	# cabina del señalero (5 x 4): el pupitre con las palancas
	"cabina": {"size": [5.0, 4.0], "door": [-0.6, 0.6], "walls": [],
		"floor": [["7a5a3a", -2.5, -2.0, 2.5, 2.0]],
		"furniture": [["pupitre_senalero", 0.0, 1.6, 0], ["botiquin_pared", 2.32, -0.6, 90]]},
	# iglesia de Valdecruces (9 x 14): bancos mirando al altar del fondo y la sacristía
	"iglesia": {"size": [9.0, 14.0], "door": [-0.9, 0.9], "walls": [[-4.5, 4.6, 1.6, 4.6, [-1.2, 0.0]]],
		"floor": [["8a7a62", -4.5, -7.0, 4.5, 4.6], ["6a5a44", -4.5, 4.6, 4.5, 7.0]],
		"furniture": [["aparador", -2.6, 6.62, 0], ["botiquin_pared", -4.32, 5.8, -90], ["cajas_almacen", 3.4, 6.4, 0]],
		"props": [["banco", -2.1, -3.8, 180], ["banco", 2.1, -3.8, 180], ["banco", -2.1, -1.6, 180], ["banco", 2.1, -1.6, 180],
			["banco", -2.1, 0.6, 180], ["banco", 2.1, 0.6, 180], ["mesa", 3.0, 3.4, 0]]},
	# Central Nuclear: sala de control (12 x 8) y laboratorio (8 x 6)
	"sala_control": {"size": [12.0, 8.0], "door": [-0.9, 0.9], "walls": [],
		"floor": [["8a8d86", -6.0, -4.0, 6.0, 4.0]],
		"furniture": [["consola_reactor", -2.6, 3.55, 0], ["consola_reactor", 1.6, 3.55, 0], ["taquilla_tecnico", -5.65, -1.4, -90],
			["armario_nbq", 5.6, -0.8, 90], ["mesa_mando", 3.4, -0.6, 0]],
		"props": [["mesa", -2.4, -0.6, 0]]},
	"laboratorio": {"size": [8.0, 6.0], "door": [-0.6, 0.6], "walls": [],
		"floor": [["d8d8d0", -4.0, -3.0, 4.0, 3.0]],
		"furniture": [["armario_nbq", -2.4, 2.7, 0], ["botiquin_pared", 3.72, 1.0, 90], ["aparador", 1.6, 2.62, 0],
			["taquilla_tecnico", -3.65, -0.8, -90]],
		"props": [["mesa", 0.6, -0.2, 0]]},
}
## Tamaño (ancho x fondo) de cada distribución.
static func layout_size(lay: String) -> Vector2:
	var sz: Array = LAYOUTS.get(lay, {}).get("size", [])
	if sz.size() == 2:
		return Vector2(float(sz[0]), float(sz[1]))
	if lay.begins_with("p_"):
		return Vector2(5.5, 4.5)
	if lay == "gasolinera":
		return Vector2(7.0, 4.0)
	return Vector2(8.0, 6.0)
const WALL_T := 0.16
const WALL_H := 2.6
const WALL_LOW := 0.9      # lo que queda de pared al estar dentro


static func house(r: Node3D, w: float, d: float, wall: Color, roof: Color, broken := false, layout := "", wood := false) -> Node3D:
	var c := Node3D.new()
	c.name = "Casa"
	c.add_to_group("casa")
	c.set_meta("half", Vector2(w / 2.0, d / 2.0))
	c.set_meta("layout", layout)
	r.add_child(c)
	var alto := Node3D.new()      # parte alta de las paredes, ventanas y dinteles
	alto.name = "Alto"
	c.add_child(alto)
	var tejado := Node3D.new()
	tejado.name = "Tejado"
	c.add_child(tejado)
	var body := StaticBody3D.new()
	body.name = "Muros"
	c.add_child(body)
	var lay: Dictionary = LAYOUTS.get(layout, {"door": [-0.6, 0.6], "walls": [], "floor": [], "furniture": []})
	# suelo
	_box(c, Vector3(w, 0.06, d), Vector3(0, 0.03, 0), Color("6b5a44"))
	var fi := 0
	for f in lay["floor"]:
		var x0 := float(f[1])
		var z0 := float(f[2])
		var x1 := float(f[3])
		var z1 := float(f[4])
		# cada trozo 3 mm más alto que el anterior: si dos se solapan, no parpadean (z-fighting)
		_box(c, Vector3(x1 - x0 - 0.04, 0.02, z1 - z0 - 0.04), Vector3((x0 + x1) / 2.0, 0.07 + fi * 0.003, (z0 + z1) / 2.0), Color(str(f[0])))
		fi += 1
	# fachadas: la de delante con la puerta
	var hw := w / 2.0
	var hd := d / 2.0
	var lw: Dictionary = lay.get("low_windows", {})   # ventanas bajas rotas: huecos de paso (pabellón del penal)
	_wall(c, alto, body, Vector2(-hw, -hd), Vector2(hw, -hd), [lay["door"]] + lw.get("n", []), wall, true)
	_wall(c, alto, body, Vector2(-hw, hd), Vector2(hw, hd), lw.get("s", []), wall, lw.has("s"))
	for side in lw:
		for g in lw[side]:
			var a := float(g[0])
			var b := float(g[1])
			var zz := -hd if side == "n" else hd
			_box(c, Vector3(b - a, 0.85, WALL_T * 0.6), Vector3((a + b) / 2.0, 0.425, zz), wall.darkened(0.12))   # antepecho roto (sin choque)
			_box(c, Vector3(b - a + 0.12, 0.06, WALL_T + 0.12), Vector3((a + b) / 2.0, 0.88, zz), wall.darkened(0.3))
	var sd: Dictionary = lay.get("side_doors", {})   # puertas en los laterales (pabellón del penal)
	_wall(c, alto, body, Vector2(-hw, -hd), Vector2(-hw, hd), [sd["w"]] if sd.has("w") else [], wall, sd.has("w"))
	_wall(c, alto, body, Vector2(hw, -hd), Vector2(hw, hd), [sd["e"]] if sd.has("e") else [], wall, sd.has("e"))
	# tabiques con hueco de paso
	for t in lay["walls"]:
		_wall(c, alto, body, Vector2(float(t[0]), float(t[1])), Vector2(float(t[2]), float(t[3])), [t[4]] if (t[4] as Array).size() == 2 else [], wall.lightened(0.12), false)
	# ventanas de la fachada (arriba: se van con la parte alta)
	var door: Array = lay["door"]
	for k in [-1.0, 1.0]:
		var x: float = k * w * 0.3
		if lay.has("low_windows") or (x + 0.45 > float(door[0]) and x - 0.45 < float(door[1])):
			continue
		_box(alto, Vector3(0.8, 0.6, 0.06), Vector3(x, 1.6, -hd - WALL_T / 2.0 - 0.01), Color("2a3238") if not broken else Color("6b4a2c"))
	# tejado a dos aguas y hastiales
	var slope := 0.45
	var half := d * 0.3
	var rise := half * sin(slope)
	var rf := _box(tejado, Vector3(w + 0.4, 0.2, d * 0.6), Vector3(0, 2.7 + rise, -d * 0.25), roof)
	rf.rotation.x = -slope
	var rb := _box(tejado, Vector3(w + 0.4, 0.2, d * 0.6), Vector3(0, 2.7 + rise, d * 0.25), roof)
	rb.rotation.x = slope
	var gable := Node3D.new()
	gable.position = Vector3(0, 2.6, 0)
	gable.scale = Vector3(1, (rise * 2.0 + 0.2) / d, 1)
	var g := _box(gable, Vector3(w - 0.02, d / sqrt(2.0), d / sqrt(2.0)), Vector3.ZERO, wall)
	g.rotation.x = PI / 4.0
	tejado.add_child(gable)
	if wood:
		_wood_trim(c, alto, w, d, lay["door"], wall)
		# tejas de madera: listones a lo largo de cada faldón
		for side in [-1.0, 1.0]:
			for k in 4:
				var z: float = side * (d * 0.07 + k * d * 0.115)
				var y := 2.7 + rise - (absf(z) - d * 0.25) * tan(slope) + 0.12
				var lt := _box(tejado, Vector3(w + 0.42, 0.04, 0.06), Vector3(0, y, z), roof.darkened(0.3))
				lt.rotation.x = side * slope
	for pr in lay.get("props", []):
		prop(c, str(pr[0]), Vector3(float(pr[1]), 0.06, float(pr[2])), deg_to_rad(float(pr[3])))
	if broken:
		var hole := _box(tejado, Vector3(w * 0.4, 0.25, d * 0.3), Vector3(w * 0.15, 2.75 + rise, -d * 0.2), Color("2a2620"))
		hole.rotation.x = -slope
		for k in 3:   # escombros dentro
			_box(c, Vector3(0.5, 0.2, 0.4), Vector3(w * 0.15 + k * 0.4 - 0.4, 0.1, -d * 0.15 + k * 0.2), Color("5a5048"), k * 0.7)
	# muebles registrables
	for f in lay["furniture"]:
		var m := Marker3D.new()
		m.name = "Mueble"
		m.set_meta("tipo", str(f[0]))
		m.position = Vector3(float(f[1]), 0.06, float(f[2]))
		m.rotation_degrees.y = float(f[3])
		c.add_child(m)
	if lay.has("upper"):
		_upper_floor(c, body, w, d, lay["upper"], wall, wood)
	# tejado y parte alta: cada uno en una sola malla, aparte del resto (se esconden al entrar)
	Builder.merge(alto)
	Builder.merge(tejado)
	alto.set_meta("no_merge", true)
	tejado.set_meta("no_merge", true)
	if lay.has("upper"):
		tejado.position.y = float(lay["upper"]["h"])   # el tejado va encima de la segunda planta
	return c


## Segunda planta (casa grande de La Atalaya): forjado con el hueco de la escalera, paredes, muebles y escalera.
##   "Planta2": suelo, parte baja de las paredes y muebles de arriba (se esconde si estás abajo).
##   "Alto2": parte alta de las paredes de arriba (se esconde si estás dentro).
## Subir y bajar: world calcula la altura del jugador con floor_at() (meta "upper").
## Colisiones: paredes de arriba solo a su altura; la escalera tiene barandilla por el lado del salón
## y un tope abajo en su extremo alto (por debajo no se pasa).
static func _upper_floor(c: Node3D, body: StaticBody3D, w: float, d: float, up: Dictionary, wall: Color, wood: bool) -> void:
	var h := float(up["h"])
	var st: Array = up["stairs"]          # [x0, z abajo, x1, z arriba]
	var sx0 := float(st[0])
	var sx1 := float(st[2])
	var sz0 := float(st[1])
	var sz1 := float(st[3])
	var hw := w / 2.0
	var hd := d / 2.0
	c.set_meta("upper", {"h": h, "stairs": [sx0, sz0, sx1, sz1]})
	var planta := Node3D.new()
	planta.name = "Planta2"
	planta.position.y = h
	c.add_child(planta)
	var alto2 := Node3D.new()
	alto2.name = "Alto2"
	alto2.position.y = h
	c.add_child(alto2)
	var body2 := StaticBody3D.new()
	body2.name = "Muros2"
	planta.add_child(body2)
	var zlo := minf(sz0, sz1)
	var zhi := maxf(sz0, sz1)
	# forjado: todo menos el hueco de la escalera (y su canto, que se ve desde abajo al entrar)
	var slab := Color("5e4129")
	_box(planta, Vector3(w, 0.2, d - (zhi + hd)), Vector3(0, -0.1, (zhi + hd) / 2.0), slab)
	_box(planta, Vector3(hw - sx1, 0.2, zhi + hd), Vector3((sx1 + hw) / 2.0, -0.1, (zhi - hd) / 2.0), slab)
	_box(planta, Vector3(sx1 + hw, 0.2, zlo + hd), Vector3((sx1 - hw) / 2.0, -0.1, (zlo - hd) / 2.0), slab)
	# el forjado para las balas y la vista (capa SHOT_LAYER: nadie choca con él al andar)
	var forjado := StaticBody3D.new()
	forjado.name = "Forjado"
	forjado.collision_layer = SHOT_LAYER
	forjado.collision_mask = 0
	planta.add_child(forjado)
	_coll(forjado, Vector3(w, 0.2, d - (zhi + hd)), Vector3(0, -0.1, (zhi + hd) / 2.0))
	_coll(forjado, Vector3(hw - sx1, 0.2, zhi + hd), Vector3((sx1 + hw) / 2.0, -0.1, (zhi - hd) / 2.0))
	_coll(forjado, Vector3(sx1 + hw, 0.2, zlo + hd), Vector3((sx1 - hw) / 2.0, -0.1, (zlo - hd) / 2.0))
	var fi := 0
	for f in up.get("floor", []):
		fi += 1
		var x0 := float(f[1])
		var z0 := float(f[2])
		var x1 := float(f[3])
		var z1 := float(f[4])
		# el suelo de tablas no tapa el hueco
		var cuts: Array = [[x0, z0, x1, z1]]
		if x0 < sx1 and x1 > sx0:
			cuts = [[x0, z0, x1, zlo], [x0, zhi, x1, z1], [maxf(x0, sx1), maxf(z0, zlo), x1, minf(z1, zhi)]]
		for k in cuts:
			if float(k[2]) - float(k[0]) > 0.05 and float(k[3]) - float(k[1]) > 0.05:
				_box(planta, Vector3(float(k[2]) - float(k[0]) - 0.04, 0.02, float(k[3]) - float(k[1]) - 0.04),
					Vector3((float(k[0]) + float(k[2])) / 2.0, 0.01 + fi * 0.003, (float(k[1]) + float(k[3])) / 2.0), Color(str(f[0])))
	# paredes de arriba (sin puerta; "windows" = huecos de disparo con antepecho en la fachada) y tabiques
	var wins: Array = up.get("windows", [])
	if wins.is_empty():
		_wall(planta, alto2, body2, Vector2(-hw, -hd), Vector2(hw, -hd), [], wall, false)
	else:
		_window_wall(planta, alto2, body2, w, hd, wins, wall)
	_wall(planta, alto2, body2, Vector2(-hw, hd), Vector2(hw, hd), [], wall, false)
	_wall(planta, alto2, body2, Vector2(-hw, -hd), Vector2(-hw, hd), [], wall, false)
	_wall(planta, alto2, body2, Vector2(hw, -hd), Vector2(hw, hd), [], wall, false)
	for t in up.get("walls", []):
		_wall(planta, alto2, body2, Vector2(float(t[0]), float(t[1])), Vector2(float(t[2]), float(t[3])), [t[4]] if (t[4] as Array).size() == 2 else [], wall.lightened(0.12), false)
	if wood:
		_wood_trim(planta, alto2, w, d, [0.0, 0.0], wall)
	for k in [-1.0, 1.0]:   # ventanas arriba, delante y detrás
		_box(alto2, Vector3(0.8, 0.6, 0.06), Vector3(k * w * 0.3, 1.5, -hd - WALL_T / 2.0 - 0.01), Color("2a3238"))
		_box(alto2, Vector3(0.8, 0.6, 0.06), Vector3(k * w * 0.3, 1.5, hd + WALL_T / 2.0 + 0.01), Color("2a3238"))
	# barandilla del hueco (arriba) y colisiones solo a esa altura
	var rail := Color("5a3e26")
	var gap_x := sx1 + 0.06
	_box(planta, Vector3(0.08, 0.06, zhi - zlo), Vector3(gap_x, 0.95, (zlo + zhi) / 2.0), rail)
	var zb := sz0 + signf(sz0 - sz1) * 0.04   # extremo de abajo de la escalera (visto desde arriba, el hueco)
	_box(planta, Vector3(sx1 - sx0, 0.06, 0.08), Vector3((sx0 + sx1) / 2.0, 0.95, zb), rail)
	var zz := zlo
	while zz <= zhi + 0.01:
		_box(planta, Vector3(0.06, 0.95, 0.06), Vector3(gap_x, 0.475, zz), rail)
		zz += 0.6
	_coll(body2, Vector3(0.12, 1.0, zhi - zlo), Vector3(gap_x, 0.5, (zlo + zhi) / 2.0))
	_coll(body2, Vector3(sx1 - sx0, 1.0, 0.12), Vector3((sx0 + sx1) / 2.0, 0.5, zb + signf(sz0 - sz1) * 0.02))
	for f in up.get("furniture", []):
		var m := Marker3D.new()
		m.name = "Mueble"
		m.set_meta("tipo", str(f[0]))
		m.position = Vector3(float(f[1]), 0.02, float(f[2]))
		m.rotation_degrees.y = float(f[3])
		planta.add_child(m)
	for pr in up.get("props", []):
		prop(planta, str(pr[0]), Vector3(float(pr[1]), 0.02, float(pr[2])), deg_to_rad(float(pr[3])))
	# escalera: peldaños, zanca y barandilla del lado del salón (abajo se entra por el primer metro)
	var n_steps := 14
	var run := (sz1 - sz0) / n_steps
	var rise := h / n_steps
	var sw := sx1 - sx0
	var step_col := Color("8a6440")
	for i in n_steps:
		var top := (i + 1) * rise
		_box(c, Vector3(sw, 0.08, absf(run) + 0.02), Vector3((sx0 + sx1) / 2.0, top - 0.04, sz0 + (i + 0.5) * run), step_col)
		_box(c, Vector3(sw, rise, 0.04), Vector3((sx0 + sx1) / 2.0, top - rise / 2.0, sz0 + i * run), step_col.darkened(0.25))
	var slen := sqrt(pow(sz1 - sz0, 2) + h * h)
	var ang := atan2(h, sz1 - sz0)
	var stringer := _box(c, Vector3(0.08, 0.35, slen), Vector3(sx1 + 0.04, h / 2.0 - 0.1, (sz0 + sz1) / 2.0), rail)
	stringer.rotation.x = -ang
	var hand := _box(c, Vector3(0.07, 0.07, slen), Vector3(sx1 + 0.06, h / 2.0 + 0.9, (sz0 + sz1) / 2.0), rail)
	hand.rotation.x = -ang
	for k in 5:
		var tt := (k + 0.5) / 5.0
		_box(c, Vector3(0.06, 0.9, 0.06), Vector3(sx1 + 0.06, tt * h + 0.45, sz0 + tt * (sz1 - sz0)), rail)
	var entry := sz0 + (sz1 - sz0) * float(up.get("stairs_open", 0.22))   # el primer tramo queda abierto para subir
	_coll(body, Vector3(0.12, h + 1.0, absf(sz1 - entry)), Vector3(sx1 + 0.06, (h + 1.0) / 2.0, (entry + sz1) / 2.0))
	_coll(body, Vector3(sw, 2.0, 0.12), Vector3((sx0 + sx1) / 2.0, 1.0, sz1 + signf(sz1 - sz0) * 0.06))
	Builder.merge(alto2)
	alto2.set_meta("no_merge", true)
	planta.set_meta("no_merge", true)


## Fachada de arriba con huecos de disparo: tramos de pared entre ventanas y, en cada hueco, antepecho de 1 m
## (el choque solo llega a esa altura: se dispara por encima) y dintel.
static func _window_wall(planta: Node3D, alto2: Node3D, body2: StaticBody3D, w: float, hd: float, wins: Array, wall: Color) -> void:
	var hw := w / 2.0
	var cuts: Array = [-hw]
	for g in wins:
		cuts.append(float(g[0]))
		cuts.append(float(g[1]))
	cuts.append(hw)
	for i in range(0, cuts.size(), 2):
		var a := float(cuts[i])
		var b := float(cuts[i + 1])
		if b - a > 0.05:
			_wall(planta, alto2, body2, Vector2(a, -hd), Vector2(b, -hd), [], wall, false)
	for g in wins:
		var a := float(g[0])
		var b := float(g[1])
		_box(planta, Vector3(b - a, 1.0, WALL_T), Vector3((a + b) / 2.0, 0.5, -hd), wall.darkened(0.05))
		_box(planta, Vector3(b - a + 0.1, 0.08, WALL_T + 0.1), Vector3((a + b) / 2.0, 1.02, -hd), wall.darkened(0.25))
		_box(alto2, Vector3(b - a, 0.6, WALL_T), Vector3((a + b) / 2.0, WALL_H - 0.3, -hd), wall)
		_coll(body2, Vector3(b - a, 1.0, WALL_T + 0.1), Vector3((a + b) / 2.0, 0.5, -hd))


## Altura del suelo para el jugador en una casa con segunda planta (o -1 si no está dentro).
## En la escalera sube con el peldaño; arriba se queda arriba mientras no vuelva a la escalera.
static func floor_at(c: Node3D, gp: Vector3) -> float:
	var up: Dictionary = c.get_meta("upper", {})
	if up.is_empty():
		return -1.0
	var half: Vector2 = c.get_meta("half")
	var lp := c.to_local(gp)
	if absf(lp.x) > half.x or absf(lp.z) > half.y:
		return -1.0
	var h := float(up["h"])
	var st: Array = up["stairs"]
	var x0 := float(st[0])
	var z0 := float(st[1])
	var x1 := float(st[2])
	var z1 := float(st[3])
	if lp.x >= x0 - 0.05 and lp.x <= x1 + 0.05 and lp.z >= minf(z0, z1) and lp.z <= maxf(z0, z1):
		return clampf((lp.z - z0) / (z1 - z0), 0.0, 1.0) * h
	return h if lp.y > h * 0.5 else 0.0


## Casas de madera (La Atalaya): juntas de tablones por fuera, postes en las esquinas y marco en la puerta.
## Lo de abajo (hasta WALL_LOW) va con la casa y lo de arriba con "alto" (se esconde al entrar).
static func _wood_trim(c: Node3D, alto: Node3D, w: float, d: float, door: Array, wall: Color) -> void:
	var hw := w / 2.0
	var hd := d / 2.0
	var seam := wall.darkened(0.4)
	var off := WALL_T / 2.0 + 0.012
	var y := 0.32
	while y < WALL_H - 0.1:
		var tgt := c if y < WALL_LOW else alto
		# delante (con el hueco de la puerta hasta 2,1 m), detrás y lados
		if y < 2.1:
			_box(tgt, Vector3(float(door[0]) + hw, 0.035, 0.02), Vector3((-hw + float(door[0])) / 2.0, y, -hd - off), seam)
			_box(tgt, Vector3(hw - float(door[1]), 0.035, 0.02), Vector3((hw + float(door[1])) / 2.0, y, -hd - off), seam)
		else:
			_box(tgt, Vector3(w, 0.035, 0.02), Vector3(0, y, -hd - off), seam)
		_box(tgt, Vector3(w, 0.035, 0.02), Vector3(0, y, hd + off), seam)
		_box(tgt, Vector3(0.02, 0.035, d), Vector3(-hw - off, y, 0), seam)
		_box(tgt, Vector3(0.02, 0.035, d), Vector3(hw + off, y, 0), seam)
		y += 0.3
	var post := wall.darkened(0.3)
	for x in [-hw, hw]:
		for z in [-hd, hd]:
			_box(c, Vector3(0.24, WALL_LOW, 0.24), Vector3(x, WALL_LOW / 2.0, z), post)
			_box(alto, Vector3(0.24, WALL_H - WALL_LOW + 0.05, 0.24), Vector3(x, WALL_LOW + (WALL_H - WALL_LOW + 0.05) / 2.0, z), post)
	for x in [float(door[0]), float(door[1])]:
		_box(c, Vector3(0.12, WALL_LOW, WALL_T + 0.06), Vector3(x, WALL_LOW / 2.0, -hd), post)
		_box(alto, Vector3(0.12, 2.1 - WALL_LOW, WALL_T + 0.06), Vector3(x, WALL_LOW + (2.1 - WALL_LOW) / 2.0, -hd), post)


## Mobiliario que solo decora (no se registra): literas, mesas y bancos de la casa grande.
## Lo que ocupa cada mueble decorativo (para que no se atraviese): tamaño y centro.
const PROP_SOLID := {
	"litera": [Vector3(2.0, 1.7, 0.9), Vector3(0, 0.85, 0)],
	"mesa": [Vector3(2.2, 0.8, 0.9), Vector3(0, 0.4, 0)],
	"banco": [Vector3(2.0, 0.46, 0.34), Vector3(0, 0.23, 0)],
	"chimenea": [Vector3(1.4, 1.1, 0.6), Vector3(0, 0.55, 0)],
	"armero_arcos": [Vector3(1.6, 1.9, 0.3), Vector3(0, 0.95, -0.05)],
	"cama": [Vector3(1.7, 0.7, 2.2), Vector3(0, 0.35, -0.05)],
	"tocon": [Vector3(0.8, 0.6, 0.8), Vector3(0, 0.3, 0)],
	"yunque": [Vector3(0.9, 0.8, 0.5), Vector3(0, 0.4, 0)],
	"caldero": [Vector3(1.0, 0.9, 1.0), Vector3(0, 0.45, 0)],
	"cubos": [Vector3(0.8, 0.5, 0.5), Vector3(0, 0.25, 0)],
	"lena": [Vector3(1.4, 0.7, 0.7), Vector3(0, 0.35, 0)],
	"barrotes": [Vector3(3.3, 2.5, 0.14), Vector3(0, 1.25, 0)],
	"reja_abierta": [Vector3(1.4, 2.5, 0.14), Vector3(-0.95, 1.25, 0)],   # + el tramo de la derecha (abajo)
	"trono": [Vector3(1.6, 1.0, 1.4), Vector3(0, 0.5, 0)],
	"mostrador": [Vector3(4.8, 1.0, 0.6), Vector3(0, 0.5, 0)],
	"armero_fusiles": [Vector3(1.8, 1.9, 0.3), Vector3(0, 0.95, -0.05)],
}


static func prop(c: Node3D, kind: String, pos: Vector3, rot: float) -> void:
	var n := Node3D.new()
	n.name = "Mueble_%s_%d" % [kind, c.get_child_count()]   # nombre único: se buscan por nombre
	n.position = pos
	n.rotation.y = rot
	c.add_child(n)
	if PROP_SOLID.has(kind):
		var body := StaticBody3D.new()
		n.add_child(body)
		_coll(body, PROP_SOLID[kind][0], PROP_SOLID[kind][1])
		if kind == "reja_abierta":
			_coll(body, Vector3(0.9, 2.5, 0.14), Vector3(1.2, 1.25, 0))
	var wood := Color("7a5634")
	match kind:
		"litera":   # 2 x 0,9 con dos camas
			for x in [-0.95, 0.95]:
				for z in [-0.4, 0.4]:
					_box(n, Vector3(0.08, 1.7, 0.08), Vector3(x, 0.85, z), wood.darkened(0.2))
			for y in [0.35, 1.25]:
				_box(n, Vector3(2.0, 0.1, 0.85), Vector3(0, y, 0), wood)
				_box(n, Vector3(1.85, 0.1, 0.75), Vector3(0, y + 0.1, 0), Color("b8b09a"))
				_box(n, Vector3(0.45, 0.08, 0.6), Vector3(-0.65, y + 0.19, 0), Color("e2dccb"))
		"mesa":     # mesa larga de tablones
			_box(n, Vector3(2.2, 0.08, 0.9), Vector3(0, 0.76, 0), wood)
			for x in [-0.95, 0.95]:
				for z in [-0.35, 0.35]:
					_box(n, Vector3(0.08, 0.72, 0.08), Vector3(x, 0.36, z), wood.darkened(0.2))
		"banco":
			_box(n, Vector3(2.0, 0.06, 0.32), Vector3(0, 0.44, 0), wood)
			for x in [-0.85, 0.85]:
				_box(n, Vector3(0.06, 0.42, 0.28), Vector3(x, 0.21, 0), wood.darkened(0.2))
		"chimenea": # hogar de piedra contra la pared
			_box(n, Vector3(1.4, 1.1, 0.6), Vector3(0, 0.55, 0), Color("7a776f"))
			_box(n, Vector3(0.8, 0.6, 0.1), Vector3(0, 0.4, -0.26), Color("2a2620"))
			_box(n, Vector3(0.6, 0.15, 0.05), Vector3(0, 0.25, -0.3), Color(1.0, 0.5, 0.15))
		"cama":     # cama grande con cabecero
			_box(n, Vector3(1.6, 0.35, 2.1), Vector3(0, 0.2, 0), wood)
			_box(n, Vector3(1.5, 0.15, 2.0), Vector3(0, 0.45, 0), Color("d8d0bc"))
			_box(n, Vector3(1.52, 0.1, 1.2), Vector3(0, 0.55, 0.35), Color("6f3a2c"))
			_box(n, Vector3(1.2, 0.12, 0.35), Vector3(0, 0.58, -0.75), Color("ece6d6"))
			_box(n, Vector3(1.7, 1.0, 0.1), Vector3(0, 0.5, -1.05), wood.darkened(0.2))
		"alfombra":
			_box(n, Vector3(2.4, 0.015, 1.6), Vector3(0, 0.01, 0), Color("8a2f2a"))
			_box(n, Vector3(2.0, 0.018, 1.2), Vector3(0, 0.012, 0), Color("b8893a"))
		"tocon":    # tocón con un tronco a medio partir y el hacha clavada al lado (leñador)
			_box(n, Vector3(0.7, 0.5, 0.7), Vector3(0, 0.25, 0), Color("6e4b2e"))
			_box(n, Vector3(0.62, 0.02, 0.62), Vector3(0, 0.51, 0), Color("c9a271"))
			var log1 := Builder.part(Builder.cyl(0.17, 0.17, 0.5), Color("7a5634"), Vector3(-0.08, 0.76, 0))
			n.add_child(log1)
			_box(n, Vector3(0.3, 0.5, 0.02), Vector3(-0.08, 0.76, 0), Color("d8b07a"))
		"lena":     # montón de leña partida
			for k in 7:
				var lg := Builder.part(Builder.cyl(0.11, 0.11, 0.6), Color("8a6440").darkened(0.08 * (k % 3)),
					Vector3(-0.45 + (k % 4) * 0.28 + (0.14 if k >= 4 else 0.0), 0.12 + (0.2 if k >= 4 else 0.0), 0))
				lg.rotation_degrees.x = 90
				n.add_child(lg)
		"yunque":   # yunque sobre un tocón y fragua pequeña
			_box(n, Vector3(0.45, 0.5, 0.45), Vector3(0, 0.25, 0), Color("6e4b2e"))
			_box(n, Vector3(0.5, 0.16, 0.22), Vector3(0, 0.6, 0), Color("3c4044"))
			_box(n, Vector3(0.2, 0.1, 0.16), Vector3(0, 0.48, 0), Color("3c4044"))
			var horn := Builder.part(Builder.cyl(0.0, 0.08, 0.25), Color("3c4044"), Vector3(0.36, 0.6, 0))
			horn.rotation_degrees.z = 90
			n.add_child(horn)
			_box(n, Vector3(0.18, 0.05, 0.1), Vector3(0.05, 0.7, 0.02), Color(1.0, 0.45, 0.15))
		"caldero":  # caldero al fuego con trípode
			for k in 3:
				var leg := Builder.part(Builder.cyl(0.025, 0.025, 1.3), Color("3a3430"), Vector3(cos(k * TAU / 3) * 0.35, 0.6, sin(k * TAU / 3) * 0.35))
				leg.rotation_degrees = Vector3(sin(k * TAU / 3) * 15, 0, -cos(k * TAU / 3) * 15)
				n.add_child(leg)
			n.add_child(Builder.part(Builder.cyl(0.32, 0.24, 0.4), Color("2e2b28"), Vector3(0, 0.5, 0)))
			n.add_child(Builder.part(Builder.cyl(0.28, 0.28, 0.02), Color("9c6b3a"), Vector3(0, 0.69, 0)))
			n.add_child(Builder.part(Builder.cyl(0.35, 0.4, 0.12), Color("4a4540"), Vector3(0, 0.06, 0)))
			_box(n, Vector3(0.4, 0.12, 0.25), Vector3(0, 0.16, 0), Color(1.0, 0.5, 0.15))
		"cubos":    # dos cubos de agua
			for x in [-0.2, 0.2]:
				n.add_child(Builder.part(Builder.cyl(0.18, 0.14, 0.4), Color("7a7f84"), Vector3(x, 0.2, 0)))
				n.add_child(Builder.part(Builder.cyl(0.16, 0.16, 0.02), Color("4f7fa3"), Vector3(x, 0.38, 0)))
		"surcos":   # huerto: surcos con plantas
			for z in [-0.45, 0.0, 0.45]:
				_box(n, Vector3(1.8, 0.12, 0.3), Vector3(0, 0.06, z), Color("5a3f2a"))
				for x in [-0.6, -0.2, 0.2, 0.6]:
					n.add_child(Builder.part(Builder.cyl(0.0, 0.12, 0.3), Color("4f8a3a"), Vector3(x, 0.26, z)))
		"barrotes":   # reja de celda (3,3 m) con su puerta
			var iron := Color("3a3d40")
			_box(n, Vector3(3.3, 0.08, 0.1), Vector3(0, 2.45, 0), iron)
			_box(n, Vector3(3.3, 0.08, 0.1), Vector3(0, 0.08, 0), iron)
			_box(n, Vector3(3.3, 0.06, 0.08), Vector3(0, 1.2, 0), iron)
			for k in 16:
				n.add_child(Builder.part(Builder.cyl(0.025, 0.025, 2.4), iron, Vector3(-1.55 + k * 0.207, 1.25, 0)))
			_box(n, Vector3(0.1, 0.18, 0.14), Vector3(0.35, 1.05, -0.05), Color("8a7a3a"))   # cerradura
		"reja_abierta":   # reja de celda con la puerta abierta de par en par (hueco de -0,25 a 0,75)
			var iron2 := Color("3a3d40")
			for y in [2.45, 0.08, 1.2]:
				_box(n, Vector3(1.4, 0.08, 0.1), Vector3(-0.95, y, 0), iron2)
				_box(n, Vector3(0.9, 0.08, 0.1), Vector3(1.2, y, 0), iron2)
			for k in 7:
				n.add_child(Builder.part(Builder.cyl(0.025, 0.025, 2.4), iron2, Vector3(-1.55 + k * 0.207, 1.25, 0)))
			for k in 4:
				n.add_child(Builder.part(Builder.cyl(0.025, 0.025, 2.4), iron2, Vector3(0.85 + k * 0.23, 1.25, 0)))
			var leaf := Node3D.new()   # la puerta, girada hacia dentro de la celda
			leaf.position = Vector3(-0.25, 0, 0)
			leaf.rotation.y = -1.9
			n.add_child(leaf)
			for y in [2.4, 0.12, 1.2]:
				_box(leaf, Vector3(1.0, 0.07, 0.08), Vector3(0.5, y, 0), iron2)
			for k in 5:
				leaf.add_child(Builder.part(Builder.cyl(0.022, 0.022, 2.3), iron2, Vector3(0.1 + k * 0.2, 1.25, 0)))
		"trono":   # el trono del jefe: asiento de coche sobre una pila de neumáticos
			for k in 3:
				n.add_child(Builder.part(Builder.cyl(0.7, 0.7, 0.28), Color("1e1e1e"), Vector3(0, 0.14 + k * 0.28, 0)))
			_box(n, Vector3(0.9, 0.2, 0.8), Vector3(0, 0.95, 0), Color("8c1c12"))
			_box(n, Vector3(0.9, 1.1, 0.2), Vector3(0, 1.5, 0.35), Color("8c1c12"))
			_box(n, Vector3(0.95, 0.08, 0.25), Vector3(0, 2.08, 0.35), Color("c9a648"))
		"mostrador":  # mostrador de farmacia con tapa clara
			_box(n, Vector3(4.8, 0.95, 0.55), Vector3(0, 0.48, 0), Color("6a8a7a"))
			_box(n, Vector3(4.9, 0.06, 0.65), Vector3(0, 0.98, 0), Color("e6e2d6"))
			for k in 3:
				_box(n, Vector3(0.35, 0.22, 0.25), Vector3(-1.6 + k * 1.3, 1.12, 0.05), Color("d9d2c0").darkened(0.1 * k))
		"cruz_farmacia":   # cruz verde luminosa sobre la puerta
			_box(n, Vector3(0.75, 0.25, 0.08), Vector3(0, 2.35, 0), Color(0.25, 0.85, 0.35))
			_box(n, Vector3(0.25, 0.75, 0.08), Vector3(0, 2.35, 0), Color(0.25, 0.85, 0.35))
			_box(n, Vector3(0.85, 0.85, 0.04), Vector3(0, 2.35, 0.04), Color("2e3a32"))
		"armero_fusiles":   # soporte de pared con fusiles
			_box(n, Vector3(1.8, 1.5, 0.1), Vector3(0, 0.95, 0), Color("4a4f54"))
			for k in 4:
				_box(n, Vector3(0.09, 1.0, 0.07), Vector3(-0.6 + k * 0.4, 1.0, -0.1), Color("2a2c2e"))
				_box(n, Vector3(0.12, 0.3, 0.08), Vector3(-0.6 + k * 0.4, 0.55, -0.1), Color("6e4b2e"))
		"armero_arcos":   # soporte de pared con arcos y ballestas
			_box(n, Vector3(1.6, 1.5, 0.1), Vector3(0, 0.95, 0), wood.darkened(0.15))
			for k in 3:
				var bow := Builder.part(Builder.cyl(0.025, 0.025, 1.1), Color("5e3b1f"), Vector3(-0.5 + k * 0.5, 1.0, -0.1))
				n.add_child(bow)


## Un tramo de pared de a a b (en planta) con huecos [desde, hasta] medidos sobre el eje del tramo.
## Abajo (hasta WALL_LOW) va en la casa; lo de arriba en "alto"; la colisión, entera.
const WALL_PAD := 0.2
const SHOT_LAYER := 1 << 9   # solo para balas y vista (el forjado de las casas de dos plantas)


static func _wall(c: Node3D, alto: Node3D, body: StaticBody3D, a: Vector2, b: Vector2, gaps: Array, col: Color, lintel: bool) -> void:
	var along_x := absf(b.x - a.x) > absf(b.y - a.y)
	var s0 := minf(a.x, b.x) if along_x else minf(a.y, b.y)
	var s1 := maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
	var fixed := a.y if along_x else a.x
	var pieces: Array = []
	var cur := s0 - (WALL_T / 2.0 if not along_x else 0.0)
	var end := s1 + (WALL_T / 2.0 if not along_x else 0.0)
	var sorted_gaps := gaps.duplicate()
	sorted_gaps.sort_custom(func(p, q): return float(p[0]) < float(q[0]))
	for gp in sorted_gaps:
		pieces.append([cur, float(gp[0])])
		cur = float(gp[1])
		if lintel:   # dintel encima de la puerta
			var mid := (float(gp[0]) + float(gp[1])) / 2.0
			var ln := float(gp[1]) - float(gp[0])
			var sz := Vector3(ln, 0.5, WALL_T) if along_x else Vector3(WALL_T, 0.5, ln)
			_box(alto, sz, Vector3(mid, 2.35, fixed) if along_x else Vector3(fixed, 2.35, mid), col)
	pieces.append([cur, end])
	for pc in pieces:
		var ln := float(pc[1]) - float(pc[0])
		if ln <= 0.02:
			continue
		var mid := (float(pc[0]) + float(pc[1])) / 2.0
		var low := Vector3(ln, WALL_LOW, WALL_T) if along_x else Vector3(WALL_T, WALL_LOW, ln)
		var high := Vector3(ln, WALL_H - WALL_LOW, WALL_T) if along_x else Vector3(WALL_T, WALL_H - WALL_LOW, ln)
		var p := Vector3(mid, 0, fixed) if along_x else Vector3(fixed, 0, mid)
		_box(c, low, p + Vector3(0, WALL_LOW / 2.0, 0), col)
		_box(alto, high, p + Vector3(0, WALL_LOW + (WALL_H - WALL_LOW) / 2.0, 0), col)
		_box(c, Vector3(low.x, 0.04, low.z) + Vector3(0.01, 0, 0.01), p + Vector3(0, WALL_LOW, 0), col.darkened(0.25))   # canto
		# el choque es 0,2 m más grueso que la pared: si no, el personaje se metía un poco en ella
		_coll(body, Vector3(low.x, WALL_H, low.z + WALL_PAD) if along_x else Vector3(low.x + WALL_PAD, WALL_H, low.z), p + Vector3(0, WALL_H / 2.0, 0))


static func car(r: Node3D, col: Color, pos: Vector3, rot_y: float, tipped := false) -> void:
	var c := Node3D.new()
	c.position = pos
	c.rotation.y = rot_y
	if tipped:
		c.rotation.z = PI / 2.0
		c.position.y = 0.9
	_box(c, Vector3(1.8, 0.7, 4.2), Vector3(0, 0.6, 0), col)
	_box(c, Vector3(1.6, 0.6, 2.2), Vector3(0, 1.2, 0.2), col.darkened(0.1))
	_box(c, Vector3(1.62, 0.4, 0.06), Vector3(0, 1.25, -0.92), Color("2a3238"))
	for x in [-0.85, 0.85]:
		for z in [-1.3, 1.3]:
			var w := Builder.part(Builder.cyl(0.35, 0.35, 0.25), Color("1e1e1e"), Vector3(x, 0.35, z))
			w.rotation.z = PI / 2.0
			c.add_child(w)
	r.add_child(c)


static func poi_mesh(kind: String, rng: RandomNumberGenerator) -> Node3D:
	var r := Node3D.new()
	r.name = kind
	match kind:
		"cabana_caza", "refugio_montana":
			var cab := Builder.prefab("cabana")
			r.add_child(cab)
		"caseta_peones":
			r.add_child(Builder.prefab("caseta"))
		"casa_labranza", "casa_playa", "tienda_carretera":
			var wall := Color("c9b48c") if kind != "casa_playa" else Color("e2dccb")
			house(r, 8.0, 6.0, wall, Color("9a4a32") if kind != "tienda_carretera" else Color("5a6a72"), false, "tienda" if kind == "tienda_carretera" else "casa")
			if kind == "tienda_carretera":
				_box(r, Vector3(4.0, 0.7, 0.1), Vector3(0, 3.1, -3.2), Color("c43a2e"))
				for k in 3:
					_box(r, Vector3(0.6, 0.5, 0.6), Vector3(2.0 + k * 0.7, 0.25, -3.7), Color("8a6440"))
		"pueblo_abandonado":
			for k in 4:
				var h := Node3D.new()
				# en fila junto al camino (2 x 2 se salían del paso y pisaban el camino)
				h.position = Vector3(-9.75 + k * 6.5, 0, rng.randf_range(-0.3, 0.3))
				h.rotation.y = rng.randf_range(-0.06, 0.06)
				house(h, 5.5, 4.5, Color("b9a684").darkened(0.05 * k), Color("7a3a2a"), k == 1, ["p_cocina", "p_dormitorio", "p_bano", "p_garaje"][k])
				r.add_child(h)
		"gasolinera":
			_box(r, Vector3(9.0, 0.3, 6.0), Vector3(0, 4.0, 0), Color("d8d0c0"))
			_box(r, Vector3(9.2, 0.5, 0.1), Vector3(0, 4.0, -3.0), Color("c43a2e"))
			for x in [-3.5, 3.5]:
				_box(r, Vector3(0.35, 4.0, 0.35), Vector3(x, 2.0, 0), Color("bcb6aa"))
			for x in [-1.6, 1.6]:
				_box(r, Vector3(0.8, 1.6, 0.6), Vector3(x, 0.8, 0), Color("c43a2e"))
				_box(r, Vector3(0.5, 0.3, 0.05), Vector3(x, 1.2, -0.33), Color("e8e2d2"))
			_box(r, Vector3(9.0, 0.08, 6.0), Vector3(0, 0.04, 0), Color("5a5a5c"))
			var shop := Node3D.new()
			shop.position = Vector3(9.5, 0, 0.5)   # al lado de la marquesina, dentro del paso
			house(shop, 7.0, 4.0, Color("d8d0c0"), Color("5a6a72"), false, "gasolinera")
			r.add_child(shop)
			car(r, Color("3f6a8a"), Vector3(-1.6, 0, -1.5), 0.1)
		"coches_abandonados", "control_coches":
			car(r, Color("8a3a2e"), Vector3(-2.0, 0, 0), 1.3)
			car(r, Color("6a7a5a"), Vector3(2.4, 0, 1.5), -0.4)
			if kind == "control_coches":
				_box(r, Vector3(6.0, 0.25, 0.25), Vector3(0, 1.0, -3.0), Color("d8d2c0"))
				for k in 4:
					_box(r, Vector3(0.6, 0.27, 0.27), Vector3(-2.25 + k * 1.5, 1.0, -3.0), Color("c43a2e"))
			else:
				car(r, Color("c9b48c"), Vector3(0.3, 0, -5.0), 0.2, true)
		"carteles_aviso":
			for k in 3:
				var p := Vector3(-4.0 + k * 4.0, 0, rng.randf_range(-1, 1))
				_box(r, Vector3(0.12, 1.8, 0.12), p + Vector3(0, 0.9, 0), Color("5a4232"))
				var b := _box(r, Vector3(1.2, 0.8, 0.06), p + Vector3(0, 1.7, 0), Color("e2d8bc"), rng.randf_range(-0.2, 0.2))
				b.rotation.z = rng.randf_range(-0.15, 0.15)
				_box(r, Vector3(0.9, 0.12, 0.07), p + Vector3(0, 1.75, 0), Color("a8281e"))
			for k in 4:
				var arrow := _box(r, Vector3(0.04, 0.9, 0.04), Vector3(rng.randf_range(-5, 5), 0.35, rng.randf_range(-3, 3)), Color("6b4a2c"))
				arrow.rotation.x = 0.5
		"pila_troncos":
			for k in 6:
				var lg := Builder.part(Builder.cyl(0.25, 0.25, 3.0), Color("7a5232"), Vector3(-0.6 + (k % 3) * 0.55, 0.25 + (k / 3) * 0.45, 0))
				lg.rotation.x = PI / 2.0
				r.add_child(lg)
		"vagoneta", "vagoneta_suelta":
			_box(r, Vector3(1.4, 0.9, 2.0), Vector3(0, 0.8, 0), Color("6a5a4a"))
			_box(r, Vector3(1.2, 0.3, 1.8), Vector3(0, 1.2, 0), Color("2a2620"))
		"vagon_volcado":
			var v := _box(r, Vector3(3.0, 3.0, 12.0), Vector3(0, 1.5, 0), Color("6a4a3a"))
			v.rotation.z = 1.35
			v.position.y = 1.3
			_box(r, Vector3(2.4, 0.1, 10.0), Vector3(-1.6, 0.06, 0), Color("4a3a2e"))
		"molino":
			var base := Builder.part(Builder.cyl(1.8, 2.3, 6.0), Color("d8cdb4"), Vector3(0, 3.0, 0))
			r.add_child(base)
			r.add_child(Builder.part(Builder.cyl(0.0, 2.2, 1.6), Color("8a4a32"), Vector3(0, 6.8, 0)))
			for k in 4:
				var blade := _box(r, Vector3(0.4, 5.0, 0.08), Vector3(0, 5.5, -2.4), Color("e8dfc8"))
				blade.rotation.z = k * PI / 2.0 + 0.3
		"barca":
			_box(r, Vector3(1.4, 0.5, 3.6), Vector3(0, 0.25, 0), Color("6e4a2c"))
			_box(r, Vector3(1.1, 0.1, 3.2), Vector3(0, 0.5, 0), Color("4a3828"))
		"furgoneta":
			car(r, Color("e2dccb"), Vector3.ZERO, 0.4)
			_box(r, Vector3(1.9, 1.2, 2.6), Vector3(0.6, 1.6, 0.2), Color("e2dccb"), 0.4)
		"puente":
			_box(r, Vector3(5.6, 0.3, 10.0), Vector3(0, 0.15, 0), Color("6e4a2c"))
			for x in [-2.7, 2.7]:
				_box(r, Vector3(0.15, 1.0, 10.0), Vector3(x, 0.8, 0), Color("5a3a22"))
		"control_militar":
			for k in 7:
				var sb := Builder.part(Nature.blob(k + 11, 0.15, 6, 3), Color("a89a6a"), Vector3(-5.0 + k * 0.7, 0.0, 0))
				sb.scale = Vector3(0.45, 0.4, 0.3)
				r.add_child(sb)
			_box(r, Vector3(5.0, 0.2, 0.2), Vector3(2.5, 1.0, 0), Color("d8d2c0"))
			var tent := Builder.part(Builder.cyl(0.0, 3.0, 2.6), Color("5f6a42"), Vector3(-4.0, 1.3, 5.0))
			r.add_child(tent)
			_box(r, Vector3(2.4, 2.4, 6.0), Vector3(5.0, 1.2, 5.0), Color("4f6a58"))
	return r


## Lo que está apoyado en el suelo (paredes, postes, coches, cajas...) de un punto de interés se
## vuelve sólido si no trae ya sus propias colisiones: cajas con la forma de cada pieza.
static func _solidify(node: Node3D) -> void:
	if not node.find_children("*", "CollisionShape3D", true, false).is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "Solido"
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != node:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var bb: AABB = xf * mi.mesh.get_aabb()
		if bb.position.y > 0.6 or bb.size.y < 0.4 or bb.size.x * bb.size.z < 0.04:
			continue   # tejados, letreros, cosas planas o muy pequeñas: se pasa por encima o por debajo
		_coll(body, bb.size, bb.get_center())
	if body.get_child_count() > 0:
		node.add_child(body)
	else:
		body.free()


static func _coll(body: StaticBody3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	body.add_child(cs)


## Lo que puede aparecer en mitad del camino en una visita (y en la siguiente ya no).
static func obstacle_mesh(kind: String, rng: RandomNumberGenerator) -> Node3D:
	var r := StaticBody3D.new()
	r.add_to_group("obstacle")
	r.name = kind
	match kind:
		"arbol_caido":
			var trunk := Builder.part(Builder.cyl(0.32, 0.4, 9.0), Color("6b4a2c"), Vector3(0, 0.38, 0))
			trunk.rotation.z = PI / 2.0
			r.add_child(trunk)
			var crown := Nature.pine_b(rng.randi())
			crown.rotation.z = -PI / 2.0
			crown.position = Vector3(4.5, 0.4, 0)
			crown.scale = Vector3.ONE * 1.2
			r.add_child(crown)
			_coll(r, Vector3(8.0, 0.8, 0.8), Vector3(0, 0.4, 0))
		"coche_cruzado":
			car(r, [Color("8a3a2e"), Color("3f6a8a"), Color("c9b48c")][rng.randi() % 3], Vector3.ZERO, PI / 2.0 + rng.randf_range(-0.3, 0.3))
			_coll(r, Vector3(1.8, 1.4, 4.2), Vector3(0, 0.7, 0))
		"rocas_derrumbe":
			for k in 5:
				var rk := Nature.rock_a(rng.randi())
				rk.scale = Vector3.ONE * rng.randf_range(0.4, 0.75)
				rk.position = Vector3(-3.0 + k * 1.5 + rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-1.0, 1.0))
				r.add_child(rk)
		"barricada":
			for k in 4:
				var pl := Builder.part(Builder.box(Vector3(2.2, 0.25, 0.2)), Color("7a5a3a"), Vector3(-3.0 + k * 2.0, 0.6 + (k % 2) * 0.3, 0))
				pl.rotation.z = rng.randf_range(-0.4, 0.4)
				r.add_child(pl)
			for k in 3:
				var bar := Builder.part(Builder.cyl(0.4, 0.4, 1.0), Color("3f5a6a"), Vector3(-2.5 + k * 2.5, 0.5, 0.8))
				r.add_child(bar)
		"barro":
			r.add_child(Builder.part(Nature.blob(rng.randi(), 0.2, 8, 2), Color("4a3a28"), Vector3.ZERO))
			r.get_child(0).scale = Vector3(4.0, 0.05, 2.5)
		"vagoneta_suelta":
			r.add_child(poi_mesh("vagoneta", rng))
	return r
