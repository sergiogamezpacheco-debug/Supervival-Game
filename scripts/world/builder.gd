class_name Builder
extends RefCounted
## Modelos provisionales hechos con primitivas. Se sustituirán por modelos .glb
## sin tocar la lógica: basta con cambiar la función correspondiente.

static var _mats: Dictionary = {}


# ------------------------------------------------- unir mallas (menos dibujos)

static var _merged_mats := {}


## Une en una sola malla todas las piezas opacas y sin brillo propio que cuelgan de
## "root" (con el color de cada una pasado a los vértices). Se ve igual, pero el móvil
## lo dibuja de una vez en lugar de pieza a pieza. Luces, fuego y transparencias se quedan aparte.
## Si "direct" es true, solo une los hijos directos (para modelos con articulaciones).
## Lo que cuelga de un nodo con meta "no_merge" (tejado y parte alta de las casas, que se
## esconden al entrar) no se junta con el resto.
static func _kept_apart(n: Node, root: Node) -> bool:
	var p := n.get_parent()
	while p != null and p != root:
		if p.has_meta("no_merge"):
			return true
		p = p.get_parent()
	return false


static func merge(root: Node3D, direct := false) -> Node3D:
	var parts: Array = []
	var nodes: Array = root.get_children() if direct else root.find_children("*", "MeshInstance3D", true, false)
	for n in nodes:
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.visible or mi.get_child_count() > 0:
			continue
		var m := mi.material_override as StandardMaterial3D
		if m == null and mi.mesh.get_surface_count() > 0:
			m = mi.mesh.surface_get_material(0) as StandardMaterial3D
		if m == null or m.emission_enabled or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.albedo_texture != null:
			continue
		if mi.material_overlay != null:
			continue
		if _kept_apart(mi, root):
			continue
		parts.append([mi, m])
	if parts.size() < 2:
		return root
	var groups := {}
	for pm in parts:
		var mi: MeshInstance3D = pm[0]
		var m: StandardMaterial3D = pm[1]
		var key := "%d_%.2f" % [m.cull_mode, m.roughness]
		if not groups.has(key):
			groups[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "cull": m.cull_mode, "rough": m.roughness}
		var g: Dictionary = groups[key]
		# transformación de la pieza respecto a root
		var t := mi.transform
		var par := mi.get_parent()
		while par != null and par != root:
			if par is Node3D:
				t = (par as Node3D).transform * t
			par = par.get_parent()
		var nb := t.basis.inverse().transposed()
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var base: int = (g["v"] as PackedVector3Array).size()
			var use_vc := m.vertex_color_use_as_albedo and cols.size() == verts.size()
			for k in verts.size():
				g["v"].append(t * verts[k])
				g["n"].append((nb * norms[k]).normalized() if k < norms.size() else Vector3.UP)
				g["c"].append(m.albedo_color * cols[k] if use_vc else m.albedo_color)
			if idx.is_empty():
				for k in verts.size():
					g["i"].append(base + k)
			else:
				for k in idx:
					g["i"].append(base + k)
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	for key in groups:
		var g: Dictionary = groups[key]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g["v"]
		arr[Mesh.ARRAY_NORMAL] = g["n"]
		arr[Mesh.ARRAY_COLOR] = g["c"]
		arr[Mesh.ARRAY_INDEX] = g["i"]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mk: String = str(key)
		if not _merged_mats.has(mk):
			var mm := StandardMaterial3D.new()
			mm.vertex_color_use_as_albedo = true
			mm.albedo_color = Color.WHITE
			mm.roughness = float(g["rough"])
			mm.cull_mode = int(g["cull"])
			_merged_mats[mk] = mm
		var out := MeshInstance3D.new()
		out.name = "unida"
		out.mesh = am
		out.material_override = _merged_mats[mk]
		root.add_child(out)
	return root


static func mat(color: Color, emission := 0.0) -> StandardMaterial3D:
	var key := "%s_%s" % [color.to_html(), emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


static func part(mesh: Mesh, color: Color, pos := Vector3.ZERO, emission := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, emission)
	mi.position = pos
	return mi


static func cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 8
	c.rings = 1
	return c


static func sphere(r: float, h := -1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 if h < 0.0 else h
	s.radial_segments = 10
	s.rings = 6
	return s


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func resource_mesh(kind: String) -> Node3D:
	var root := Node3D.new()
	match kind:
		"pino":
			# Mezcla: en el bosque mandan el pino por capas y el abeto; fuera hay más pino de monte
			var mix := "aaccb" if GS.current_map == "bosque" else "abbc"
			var t: Node3D
			match mix[randi() % mix.length()]:
				"a": t = Nature.pine_a(randi() % 6 + 1)
				"b": t = Nature.pine_b(randi() % 6 + 1)
				_: t = Nature.pine_c(randi() % 6 + 1)
			t.scale = Vector3.ONE * randf_range(0.85, 1.2)
			t.rotation.y = randf() * TAU
			root.add_child(t)
		"arbol":
			# árbol pequeño de hoja (La Arboleda): da madera básica
			var tr := Node3D.new()
			Nature._trunk(tr, 1.7, 0.13, randf_range(-0.15, 0.15))
			var greens := [Color("4f7d38"), Color("5d8c40"), Color("6a9a48")]
			for k in 4:
				var off := Vector3(randf_range(-0.45, 0.45), 1.8 + randf_range(0.0, 0.6), randf_range(-0.45, 0.45))
				Nature._p(tr, Nature.blob(randi() % 50 + k * 7, 0.18, 7, 3, false), greens[k % 3], off,
					Vector3(0, randf() * TAU, 0), Vector3.ONE * randf_range(0.55, 0.85))
			tr.scale = Vector3.ONE * randf_range(0.85, 1.15)
			tr.rotation.y = randf() * TAU
			root.add_child(tr)
		"roca":
			# En la cantera, losas; en el resto, peñascos y rocas con musgo
			var mixr := "bbba" if GS.current_map == "cantera" else "aacb"
			var rk: Node3D
			match mixr[randi() % mixr.length()]:
				"a": rk = Nature.rock_a(randi() % 6 + 1)
				"b": rk = Nature.rock_b(randi() % 6 + 1)
				_: rk = Nature.rock_c(randi() % 6 + 1)
			rk.scale = Vector3.ONE * randf_range(0.85, 1.1)
			rk.rotation.y = randf() * TAU
			root.add_child(rk)
		"veta_hierro":
			var v := part(sphere(0.8, 1.1), Color("5f5650"), Vector3(0, 0.4, 0))
			v.scale = Vector3(1.0, 0.85, 0.9)
			root.add_child(v)
			for p in [Vector3(0.4, 0.6, 0.3), Vector3(-0.35, 0.5, 0.35), Vector3(0.1, 0.85, -0.3), Vector3(-0.2, 0.75, -0.1)]:
				root.add_child(part(box(Vector3(0.22, 0.18, 0.2)), Color("b5651d"), p))
		"veta_carbon":
			var v := part(sphere(0.8, 1.0), Color("4b4846"), Vector3(0, 0.38, 0))
			v.scale = Vector3(1.0, 0.85, 0.9)
			root.add_child(v)
			for p in [Vector3(0.35, 0.6, 0.3), Vector3(-0.3, 0.55, 0.3), Vector3(0.05, 0.8, -0.3)]:
				root.add_child(part(box(Vector3(0.24, 0.2, 0.22)), Color("151515"), p))
		"veta_cobre":
			var v := part(sphere(0.8, 1.05), Color("6a5f58"), Vector3(0, 0.4, 0))
			v.scale = Vector3(1.0, 0.85, 0.9)
			root.add_child(v)
			for p in [Vector3(0.4, 0.6, 0.3), Vector3(-0.35, 0.5, 0.35), Vector3(0.1, 0.85, -0.3), Vector3(-0.2, 0.7, -0.15)]:
				root.add_child(part(box(Vector3(0.22, 0.18, 0.2)), Color("4aa38a") if p.x < 0 else Color("c9733f"), p))
		"veta_hierro_rica", "veta_cobre_rica":
			# veta rica de la mina: roca grande con mucho mineral a la vista
			var iron := kind == "veta_hierro_rica"
			var v := part(sphere(1.0, 1.4), Color("5a524c") if iron else Color("625852"), Vector3(0, 0.5, 0))
			v.scale = Vector3(1.0, 0.85, 0.9)
			root.add_child(v)
			for p in [Vector3(0.5, 0.7, 0.35), Vector3(-0.45, 0.6, 0.4), Vector3(0.1, 1.05, -0.35), Vector3(-0.3, 0.95, -0.2),
					Vector3(0.45, 0.45, -0.4), Vector3(-0.1, 0.4, 0.55)]:
				root.add_child(part(box(Vector3(0.26, 0.22, 0.24)), (Color("c4702a") if iron else (Color("4aa38a") if p.x < 0 else Color("d07a3f"))), p, 0.4))
		"veta_azufre":
			var v := part(sphere(0.75, 0.95), Color("7a7064"), Vector3(0, 0.36, 0))
			v.scale = Vector3(1.0, 0.8, 0.9)
			root.add_child(v)
			for p in [Vector3(0.35, 0.55, 0.3), Vector3(-0.3, 0.5, 0.3), Vector3(0.05, 0.75, -0.3)]:
				root.add_child(part(box(Vector3(0.26, 0.2, 0.24)), Color("e3d03a"), p))
		"chatarra":
			root.add_child(part(box(Vector3(1.0, 0.25, 0.7)), Color("7a4a2a"), Vector3(0, 0.12, 0)))
			var pipe := part(cyl(0.08, 0.08, 1.1), Color("6a6e70"), Vector3(0.1, 0.35, 0))
			pipe.rotation_degrees = Vector3(0, 30, 80)
			root.add_child(pipe)
			root.add_child(part(box(Vector3(0.4, 0.35, 0.35)), Color("8b5e3c"), Vector3(-0.3, 0.3, 0.15)))
		"seta":
			for p in [Vector3(0, 0, 0), Vector3(0.2, 0, 0.12), Vector3(-0.15, 0, 0.18)]:
				root.add_child(part(cyl(0.04, 0.05, 0.22), Color("efe6d2"), p + Vector3(0, 0.11, 0)))
				root.add_child(part(sphere(0.13, 0.1), Color("b8432f"), p + Vector3(0, 0.24, 0)))
		"arbusto":
			root.add_child(part(sphere(0.55), Color("2e5e2a"), Vector3(0, 0.45, 0)))
			for p in [Vector3(0.3, 0.6, 0.25), Vector3(-0.25, 0.7, 0.2), Vector3(0.05, 0.55, -0.4)]:
				root.add_child(part(sphere(0.09), Color("c0262d"), p))
		"planta_cebolla", "planta_zanahoria":
			# matas bajas: hojas largas (cebolla) o plumosas (zanahoria) con el bulbo asomando
			var onion := kind == "planta_cebolla"
			for k in 3:
				var c := Vector3(cos(k * 2.1) * 0.22, 0, sin(k * 2.1) * 0.22)
				root.add_child(part(sphere(0.07 if onion else 0.05), Color("e9dfc8") if onion else Color("e8742a"), c + Vector3(0, 0.03, 0)))
				for b in 5:
					var a := TAU * b / 5.0
					var leaf := part(cyl(0.0, 0.025 if onion else 0.045, 0.45 if onion else 0.32), Color("5f9a3a") if onion else Color("4e8a2a"),
						c + Vector3(cos(a) * 0.03, 0.24 if onion else 0.18, sin(a) * 0.03))
					leaf.rotation = Vector3(sin(a) * 0.25, 0, cos(a) * 0.25)
					root.add_child(leaf)
		"tomatera":
			# tutor de caña con la mata y tomates rojos
			root.add_child(part(cyl(0.015, 0.015, 1.0), Color("b89b58"), Vector3(0, 0.5, 0)))
			for k in 4:
				var leafy := part(sphere(0.22), Color("3f7a2c").lightened(0.05 * k), Vector3(cos(k * 1.7) * 0.12, 0.25 + k * 0.17, sin(k * 1.7) * 0.12))
				leafy.scale = Vector3(1, 0.7, 1)
				root.add_child(leafy)
			for p in [Vector3(0.18, 0.35, 0.1), Vector3(-0.15, 0.5, 0.12), Vector3(0.05, 0.62, -0.18), Vector3(-0.1, 0.28, -0.14)]:
				root.add_child(part(sphere(0.06), Color("d6352a"), p))
		"hierba":
			for i in 5:
				var a := TAU * float(i) / 5.0
				var blade := part(cyl(0.0, 0.07, 0.6), Color("a3b84a"), Vector3(cos(a) * 0.15, 0.3, sin(a) * 0.15))
				blade.rotation = Vector3(sin(a) * 0.3, 0, cos(a) * 0.3)
				root.add_child(blade)
		"ramas":
			# palos secos caídos: se recogen a mano (madera sin hacha)
			for i in 4:
				var a := float(i) * 1.9 + randf() * 0.5
				var st := part(cyl(0.035, 0.05, 0.9 - i * 0.12), Color("7a5232").lightened(0.06 * (i % 2)), Vector3(cos(a) * 0.12, 0.05 + i * 0.03, sin(a) * 0.12))
				st.rotation = Vector3(PI / 2.0, a, 0)
				root.add_child(st)
				var twig := part(cyl(0.015, 0.02, 0.25), Color("6b4a2c"), Vector3(cos(a) * 0.25, 0.08, sin(a) * 0.25))
				twig.rotation = Vector3(PI / 2.0, a + 0.7, 0)
				root.add_child(twig)
		"piedras":
			# piedras sueltas por el suelo: se recogen a mano (piedra sin pico)
			for i in 5:
				var a := float(i) * 1.3
				var d := 0.1 + float(i % 3) * 0.12
				var pr := Nature.rock_a(i + 1)
				pr.scale = Vector3.ONE * (0.16 + 0.04 * float(i % 2))
				pr.position = Vector3(cos(a) * d, 0, sin(a) * d)
				pr.rotation.y = a
				root.add_child(pr)
	return root


static func player_mesh() -> Node3D:
	# Fantasma cian translúcido (provisional hasta importar el modelo propio).
	var root := Node3D.new()
	var ghost := Color(0.35, 0.95, 1.0, 0.75)
	var body := CapsuleMesh.new()
	body.radius = 0.35
	body.height = 1.5
	root.add_child(part(body, ghost, Vector3(0, 0.85, 0), 1.2))
	root.add_child(part(sphere(0.07), Color.WHITE, Vector3(0.13, 1.35, -0.3), 3.0))
	root.add_child(part(sphere(0.07), Color.WHITE, Vector3(-0.13, 1.35, -0.3), 3.0))
	# Mano: aquí se cuelga la herramienta equipada.
	var hand := Node3D.new()
	hand.name = "Hand"
	hand.position = Vector3(0.42, 0.9, -0.15)
	root.add_child(hand)
	return root


const GUN_IN_HAND := Vector3(-2, 0, 0)   # armas a distancia: cañón hacia delante con la mano apuntando

static func tool_mesh(item_id: String, mods: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	if item_id == "":
		return root
	if item_id == "cana_pescar":
		# caña a lo largo de +Y desde el puño, con carrete y anillas (la punta queda en (0, 2.05, 0))
		root.add_child(part(cyl(0.012, 0.024, 2.1), Color("6b4a2c"), Vector3(0, 1.0, 0)))
		root.add_child(part(cyl(0.03, 0.03, 0.3), Color("2b2b2b"), Vector3(0, 0.05, 0)))
		var reel := part(cyl(0.055, 0.055, 0.05), Color("3d4246"), Vector3(0.05, 0.25, 0))
		reel.rotation.z = PI / 2.0
		root.add_child(reel)
		for k in 3:
			root.add_child(part(sphere(0.018), Color("c9c9c4"), Vector3(0.02, 0.6 + k * 0.5, 0)))
		return root
	if item_id == "molotov":
		# botella con líquido ámbar y trapo atado al cuello
		root.add_child(part(cyl(0.09, 0.1, 0.26), Color(0.55, 0.75, 0.6, 0.6), Vector3(0, 0.13, 0)))
		root.add_child(part(cyl(0.085, 0.095, 0.16), Color("d9a43a"), Vector3(0, 0.09, 0)))
		root.add_child(part(cyl(0.035, 0.07, 0.12), Color(0.55, 0.75, 0.6, 0.6), Vector3(0, 0.32, 0)))
		root.add_child(part(box(Vector3(0.1, 0.16, 0.05)), Color("e8dcc0"), Vector3(0.04, 0.42, 0)))
		root.add_child(part(cyl(0.0, 0.05, 0.1), Color("ffb347"), Vector3(0.04, 0.54, 0), 3.0))
		return root
	if WeaponModels.has(item_id):
		var wm := WeaponModels.build(item_id)
		if not mods.is_empty():
			WeaponModels.add_mods(wm, item_id, mods)
		if WeaponModels.is_ranged(item_id):
			wm.rotation_degrees = GUN_IN_HAND
		else:
			wm.position = Vector3(0, -0.15, -0.2)
		root.add_child(wm)
		root.rotation_degrees = Vector3(-60, 0, 0)
		return root
	root.add_child(part(cyl(0.04, 0.04, 0.9), Color("8b5a2b"), Vector3(0, 0, -0.2)))
	match item_id:
		"antorcha":
			# trapo atado y llama que alumbra
			root.add_child(part(cyl(0.065, 0.06, 0.14), Color("b49a6a"), Vector3(0, 0.42, -0.2)))
			root.add_child(part(cyl(0.0, 0.08, 0.22), Color("ffb347"), Vector3(0, 0.6, -0.2), 3.0))
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.72, 0.4)
			l.light_energy = 1.6
			l.omni_range = 7.0
			l.position = Vector3(0, 0.75, -0.2)
			root.add_child(l)
		"garrote":
			root.add_child(part(cyl(0.07, 0.05, 0.4), Color("8b5a2b"), Vector3(0, 0.35, -0.2)))
			for k in 5:
				var a := float(k) * 1.3
				root.add_child(part(box(Vector3(0.02, 0.02, 0.16)), Color("9aa0a4"), Vector3(sin(a) * 0.07, 0.3 + k * 0.05, -0.2 + cos(a) * 0.07)))
	root.rotation_degrees = Vector3(-60, 0, 0)
	return root


static func zombie_mesh() -> Node3D:
	var root := Node3D.new()
	var skin := Color("6f8f5a")
	var body := CapsuleMesh.new()
	body.radius = 0.33
	body.height = 1.6
	root.add_child(part(body, Color("4a4560"), Vector3(0, 0.8, 0)))
	root.add_child(part(sphere(0.25), skin, Vector3(0, 1.75, 0)))
	root.add_child(part(cyl(0.08, 0.08, 0.7), skin, Vector3(0.25, 1.25, -0.35)))
	root.add_child(part(cyl(0.08, 0.08, 0.7), skin, Vector3(-0.25, 1.25, -0.35)))
	root.get_child(2).rotation_degrees.x = 80
	root.get_child(3).rotation_degrees.x = 80
	root.add_child(part(sphere(0.05), Color("ff3b30"), Vector3(0.09, 1.8, -0.22), 4.0))
	root.add_child(part(sphere(0.05), Color("ff3b30"), Vector3(-0.09, 1.8, -0.22), 4.0))
	return root


## Montoncito de casquillos o flechas en el suelo.
static func pile_mesh() -> Node3D:
	var root := Node3D.new()
	var brass := Color("c9a042")
	for k in 7:
		var a := float(k) * 2.1
		var r := 0.08 + 0.05 * float(k % 3)
		var m := part(cyl(0.025, 0.025, 0.09), brass if k % 3 != 2 else Color("8a6a3a"), Vector3(cos(a) * r, 0.03, sin(a) * r))
		m.rotation_degrees = Vector3(90, a * 57.0, 0)
		root.add_child(m)
	root.add_child(part(cyl(0.22, 0.24, 0.015), Color(0, 0, 0, 0.25), Vector3(0, 0.005, 0)))
	return root


static func bag_mesh(is_player_bag: bool) -> Node3D:
	var root := Node3D.new()
	var c := Color("d9a441") if is_player_bag else Color("6d5a44")
	root.add_child(part(box(Vector3(0.6, 0.45, 0.4)), c, Vector3(0, 0.23, 0)))
	root.add_child(part(box(Vector3(0.62, 0.12, 0.42)), c.darkened(0.3), Vector3(0, 0.5, 0)))
	if is_player_bag:
		root.add_child(part(sphere(0.12), Color(1, 0.85, 0.3), Vector3(0, 1.4, 0), 3.0))
	return root


static func well_mesh() -> Node3D:
	var root := Node3D.new()
	root.add_child(part(cyl(0.9, 1.0, 0.8), Color("8f8a80"), Vector3(0, 0.4, 0)))
	root.add_child(part(cyl(0.75, 0.75, 0.05), Color("2b6fa8"), Vector3(0, 0.7, 0), 0.4))
	root.add_child(part(box(Vector3(0.12, 1.6, 0.12)), Color("6b4423"), Vector3(0.85, 1.2, 0)))
	root.add_child(part(box(Vector3(0.12, 1.6, 0.12)), Color("6b4423"), Vector3(-0.85, 1.2, 0)))
	root.add_child(part(box(Vector3(2.0, 0.12, 0.5)), Color("7a4f2a"), Vector3(0, 2.0, 0)))
	return root


static func creature_mesh(kind: String) -> Node3D:
	match kind:
		"conejo":
			var r := Node3D.new()
			var fur := Color("a08a6e")
			r.add_child(part(sphere(0.22, 0.36), fur, Vector3(0, 0.2, 0.05)))
			r.add_child(part(sphere(0.13), fur, Vector3(0, 0.33, -0.2)))
			r.add_child(part(box(Vector3(0.05, 0.22, 0.06)), fur, Vector3(0.05, 0.52, -0.2)))
			r.add_child(part(box(Vector3(0.05, 0.22, 0.06)), fur, Vector3(-0.05, 0.52, -0.2)))
			r.add_child(part(sphere(0.06), Color.WHITE, Vector3(0, 0.25, 0.27)))
			return r
		"jabali":
			var r := Node3D.new()
			var hide := Color("4a3a2e")
			r.add_child(part(box(Vector3(0.6, 0.6, 1.2)), hide, Vector3(0, 0.6, 0)))
			r.add_child(part(box(Vector3(0.45, 0.45, 0.45)), hide, Vector3(0, 0.6, -0.75)))
			r.add_child(part(box(Vector3(0.2, 0.15, 0.15)), Color("6b5545"), Vector3(0, 0.5, -1.02)))
			r.add_child(part(cyl(0.0, 0.03, 0.18), Color("eee8d5"), Vector3(0.12, 0.45, -0.98)))
			r.add_child(part(cyl(0.0, 0.03, 0.18), Color("eee8d5"), Vector3(-0.12, 0.45, -0.98)))
			for p in [Vector3(0.2, 0.15, 0.4), Vector3(-0.2, 0.15, 0.4), Vector3(0.2, 0.15, -0.4), Vector3(-0.2, 0.15, -0.4)]:
				r.add_child(part(box(Vector3(0.12, 0.3, 0.12)), hide.darkened(0.3), p))
			return r
		"lobo":
			var r := Node3D.new()
			var grey := Color("6e7276")
			r.add_child(part(box(Vector3(0.4, 0.45, 1.1)), grey, Vector3(0, 0.65, 0)))
			r.add_child(part(box(Vector3(0.32, 0.32, 0.42)), grey, Vector3(0, 0.85, -0.7)))
			r.add_child(part(box(Vector3(0.16, 0.14, 0.25)), grey.darkened(0.2), Vector3(0, 0.78, -0.98)))
			r.add_child(part(cyl(0.0, 0.07, 0.18), grey, Vector3(0.1, 1.08, -0.65)))
			r.add_child(part(cyl(0.0, 0.07, 0.18), grey, Vector3(-0.1, 1.08, -0.65)))
			r.add_child(part(sphere(0.04), Color("ffd23f"), Vector3(0.08, 0.9, -0.92), 3.0))
			r.add_child(part(sphere(0.04), Color("ffd23f"), Vector3(-0.08, 0.9, -0.92), 3.0))
			for p in [Vector3(0.14, 0.22, 0.4), Vector3(-0.14, 0.22, 0.4), Vector3(0.14, 0.22, -0.4), Vector3(-0.14, 0.22, -0.4)]:
				r.add_child(part(box(Vector3(0.1, 0.45, 0.1)), grey.darkened(0.25), p))
			var tail := part(box(Vector3(0.1, 0.1, 0.45)), grey, Vector3(0, 0.8, 0.7))
			tail.rotation_degrees.x = 25
			r.add_child(tail)
			return r
		"perro_salvaje":   # perro asilvestrado: flaco, marrón con manchas, orejas caídas y collar viejo
			var r := Node3D.new()
			var fur := Color("7a5a3a")
			r.add_child(part(box(Vector3(0.34, 0.38, 0.95)), fur, Vector3(0, 0.58, 0)))
			r.add_child(part(box(Vector3(0.24, 0.18, 0.3)), Color("e0d6c0"), Vector3(0, 0.44, -0.33)))
			r.add_child(part(box(Vector3(0.36, 0.25, 0.32)), Color("3a2a1e"), Vector3(0, 0.66, 0.2)))
			r.add_child(part(box(Vector3(0.28, 0.28, 0.36)), fur, Vector3(0, 0.78, -0.62)))
			r.add_child(part(box(Vector3(0.14, 0.12, 0.22)), fur.darkened(0.25), Vector3(0, 0.72, -0.88)))
			r.add_child(part(box(Vector3(0.06, 0.04, 0.05)), Color("1d1d1b"), Vector3(0, 0.76, -0.99)))
			for sx in [-0.13, 0.13]:
				var ear := part(box(Vector3(0.06, 0.16, 0.1)), fur.darkened(0.3), Vector3(sx, 0.86, -0.55))
				ear.rotation.z = 0.5 * signf(sx)
				r.add_child(ear)
			r.add_child(part(box(Vector3(0.3, 0.05, 0.05)), Color("8a2a22"), Vector3(0, 0.68, -0.46)))
			r.add_child(part(sphere(0.035), Color("e8c23a"), Vector3(0.07, 0.84, -0.8), 2.0))
			r.add_child(part(sphere(0.035), Color("e8c23a"), Vector3(-0.07, 0.84, -0.8), 2.0))
			for p in [Vector3(0.12, 0.2, 0.34), Vector3(-0.12, 0.2, 0.34), Vector3(0.12, 0.2, -0.34), Vector3(-0.12, 0.2, -0.34)]:
				r.add_child(part(box(Vector3(0.08, 0.4, 0.08)), fur.darkened(0.2), p))
			var tail := part(box(Vector3(0.07, 0.07, 0.38)), fur, Vector3(0, 0.72, 0.6))
			tail.rotation_degrees.x = -20
			r.add_child(tail)
			return r
		"rata":   # rata parda: cuerpo, hocico rosa, orejas y la cola larga
			var r := Node3D.new()
			var fur := Color("5a4e44")
			var body := part(sphere(0.12, 0.2), fur, Vector3(0, 0.1, 0.02))
			body.scale = Vector3(1.0, 0.9, 1.6)
			r.add_child(body)
			r.add_child(part(sphere(0.07), fur, Vector3(0, 0.11, -0.2)))
			r.add_child(part(sphere(0.025), Color("d89a9a"), Vector3(0, 0.1, -0.27)))
			for sx in [-0.045, 0.045]:
				r.add_child(part(sphere(0.03), Color("b88a8a"), Vector3(sx, 0.18, -0.17)))
				r.add_child(part(sphere(0.012), Color("1d1d1b"), Vector3(sx * 0.8, 0.14, -0.24)))
			var tail := part(box(Vector3(0.025, 0.025, 0.34)), Color("c89a8a"), Vector3(0, 0.06, 0.33))
			tail.rotation_degrees.x = 10
			r.add_child(tail)
			return r
		"ciervo":
			var r := Node3D.new()
			var fur := Color("8a6240")
			r.add_child(part(box(Vector3(0.45, 0.5, 1.2)), fur, Vector3(0, 1.0, 0)))
			var neck := part(box(Vector3(0.22, 0.6, 0.25)), fur, Vector3(0, 1.4, -0.55))
			neck.rotation_degrees.x = -25
			r.add_child(neck)
			r.add_child(part(box(Vector3(0.24, 0.24, 0.42)), fur, Vector3(0, 1.7, -0.75)))
			for sx in [0.12, -0.12]:
				var antler := part(cyl(0.02, 0.03, 0.5), Color("d9c9a3"), Vector3(sx, 2.0, -0.7))
				antler.rotation_degrees.z = 25.0 if sx > 0 else -25.0
				r.add_child(antler)
			for p in [Vector3(0.15, 0.38, 0.45), Vector3(-0.15, 0.38, 0.45), Vector3(0.15, 0.38, -0.45), Vector3(-0.15, 0.38, -0.45)]:
				r.add_child(part(box(Vector3(0.09, 0.76, 0.09)), fur.darkened(0.3), p))
			r.add_child(part(sphere(0.08), Color.WHITE, Vector3(0, 1.1, 0.62)))
			return r
		"minero":
			var r := zombie_mesh()
			r.add_child(part(sphere(0.3, 0.32), Color("e0b43a"), Vector3(0, 1.88, 0)))
			r.add_child(part(cyl(0.07, 0.07, 0.06), Color(1, 1, 0.8), Vector3(0, 1.93, -0.27), 4.0))
			(r.get_child(0) as MeshInstance3D).material_override = mat(Color("4a5a6e"))
			return r
		"acorazado":
			var inner := zombie_mesh()
			inner.add_child(part(box(Vector3(0.8, 0.7, 0.5)), Color("5b6168"), Vector3(0, 1.1, 0)))
			inner.add_child(part(sphere(0.3, 0.3), Color("4d5258"), Vector3(0, 1.9, 0)))
			inner.add_child(part(box(Vector3(0.3, 0.2, 0.4)), Color("5b6168"), Vector3(0.45, 1.45, 0)))
			inner.add_child(part(box(Vector3(0.3, 0.2, 0.4)), Color("5b6168"), Vector3(-0.45, 1.45, 0)))
			inner.scale = Vector3(1.3, 1.15, 1.3)
			var r := Node3D.new()
			r.add_child(inner)
			return r
		"vibora":
			var r := Node3D.new()
			var sk := Color("6b5a2e")
			for i in 6:
				var a := float(i) * 0.9
				r.add_child(part(sphere(0.09 - i * 0.008), sk if i % 2 == 0 else sk.darkened(0.4), Vector3(sin(a) * 0.18, 0.09, -0.3 + i * 0.13)))
			r.add_child(part(box(Vector3(0.14, 0.08, 0.18)), sk.darkened(0.2), Vector3(0, 0.11, -0.42)))
			return r
	return zombie_mesh()


# --------------------------------------------------------- zonas y ruinas

static func container_mesh(id: String) -> Node3D:
	var root := Node3D.new()
	match id:
		"convoy_militar":   # camión militar volcado de lado (evento «Convoy perdido»)
			var t := Node3D.new()
			t.rotation_degrees.z = 82
			t.position = Vector3(0.9, 1.25, 0)
			var olive := Color("4f5a3a")
			t.add_child(part(box(Vector3(2.3, 1.2, 1.9)), olive, Vector3(0, 0.6, -1.9)))          # cabina
			t.add_child(part(box(Vector3(2.0, 0.5, 0.06)), Color("2a3236"), Vector3(0, 0.95, -2.86)))   # parabrisas
			t.add_child(part(box(Vector3(2.4, 0.25, 5.4)), Color("2e2c2a"), Vector3(0, 0.05, 0)))       # chasis
			t.add_child(part(box(Vector3(2.4, 1.6, 3.4)), olive.darkened(0.08), Vector3(0, 1.0, 0.9)))  # caja con lona
			t.add_child(part(box(Vector3(2.45, 0.1, 3.45)), Color("6b6a48"), Vector3(0, 1.82, 0.9)))
			for z in [-1.9, 0.4, 1.8]:
				for x in [-1.15, 1.15]:
					var wh := part(cyl(0.48, 0.48, 0.34), Color("1e1c1a"), Vector3(x, -0.25, z))
					wh.rotation_degrees.z = 90
					t.add_child(wh)
			root.add_child(t)
			for k in 5:   # cajas desparramadas
				root.add_child(part(box(Vector3(0.6, 0.4, 0.45)), Color("5a5236"), Vector3(-1.6 - (k % 2) * 0.8, 0.2, -1.5 + k * 0.8), 0.0))
		"restos_blindado":   # restos del coche blindado de los Chatarreros (se registran)
			root.add_child(VehicleModels.armored_car(true, false))
		"baul_atalaya":
			StationModels._baul(root, false)   # el mismo baúl de madera que se fabrica
		"mision":
			# bulto con lo que te han pedido: caja atada con una cinta roja (se ve la bengala)
			root.add_child(part(box(Vector3(0.6, 0.4, 0.45)), Color("8a6a44"), Vector3(0, 0.2, 0)))
			root.add_child(part(box(Vector3(0.62, 0.05, 0.47)), Color("c43a2e"), Vector3(0, 0.25, 0)))
			root.add_child(part(box(Vector3(0.05, 0.42, 0.47)), Color("c43a2e"), Vector3(0, 0.2, 0)))
		"caja_herramientas":
			root.add_child(part(box(Vector3(0.9, 0.45, 0.5)), Color("b23a2e"), Vector3(0, 0.23, 0)))
			root.add_child(part(box(Vector3(0.5, 0.08, 0.08)), Color("333333"), Vector3(0, 0.5, 0)))
		"taquilla":
			root.add_child(part(box(Vector3(0.8, 1.8, 0.5)), Color("6d7f8c"), Vector3(0, 0.9, 0)))
			root.add_child(part(box(Vector3(0.02, 1.6, 0.02)), Color("3d4a52"), Vector3(0, 0.9, -0.26)))
		"coche", "coche_bueno":
			# coche abandonado: oxidado, con el maletero abierto
			var col := Color("8a5a3a") if id == "coche" else Color("4f6a58")
			RouteBuilder.car(root, col, Vector3.ZERO, 0.0)
			var lid := part(box(Vector3(1.6, 0.06, 0.9)), col.darkened(0.15), Vector3(0, 1.35, 2.3))
			lid.rotation.x = -1.0
			root.add_child(lid)
			for k in 4:   # óxido
				root.add_child(part(box(Vector3(0.35, 0.02, 0.4)), Color("6b3a22"), Vector3(-0.5 + k * 0.33, 0.96, -1.2 + k * 0.7)))
			if id == "coche_bueno":   # baca con bultos
				root.add_child(part(box(Vector3(1.3, 0.35, 1.2)), Color("5f6a42"), Vector3(0, 1.7, 0.1)))
		"cadaver":
			# superviviente muerto boca abajo con su mochila
			root.add_child(part(box(Vector3(1.6, 0.02, 1.2)), Color("4a1e18"), Vector3(0.1, 0.01, 0.1)))
			root.add_child(part(box(Vector3(0.5, 0.25, 0.75)), Color("5a6a4a"), Vector3(0, 0.14, 0)))
			root.add_child(part(sphere(0.15), Color("c8a07c"), Vector3(0, 0.15, -0.55)))
			for x in [-0.13, 0.13]:
				root.add_child(part(box(Vector3(0.17, 0.16, 0.8)), Color("3d4a5a"), Vector3(x, 0.09, 0.75)))
			for x in [-0.36, 0.36]:
				root.add_child(part(box(Vector3(0.14, 0.13, 0.6)), Color("5a6a4a"), Vector3(x, 0.08, -0.25)))
			root.add_child(part(box(Vector3(0.42, 0.22, 0.4)), Color("7a5a32"), Vector3(0, 0.36, 0.05)))
		"soldado_caido_verde", "soldado_caido_amarilla", "soldado_caido_roja":
			# soldado muerto boca arriba con casco y uniforme; la tarjeta asoma del bolsillo
			var uni := Color("4d5a3a") if id != "soldado_caido_roja" else Color("5a5a44")
			root.add_child(part(box(Vector3(1.5, 0.02, 1.1)), Color("3a1814"), Vector3(-0.1, 0.01, 0.15)))
			root.add_child(part(box(Vector3(0.52, 0.24, 0.72)), uni, Vector3(0, 0.13, 0)))
			root.add_child(part(box(Vector3(0.5, 0.1, 0.5)), Color("3e4630"), Vector3(0, 0.27, -0.05)))   # chaleco
			root.add_child(part(sphere(0.15), Color("b98e6c"), Vector3(0, 0.14, -0.55)))
			root.add_child(part(sphere(0.18), Color("46523a"), Vector3(0, 0.2, -0.58)))                  # casco
			for x in [-0.13, 0.13]:
				root.add_child(part(box(Vector3(0.18, 0.16, 0.82)), uni.darkened(0.15), Vector3(x, 0.09, 0.74)))
				root.add_child(part(box(Vector3(0.2, 0.18, 0.26)), Color("2a2522"), Vector3(x, 0.1, 1.2)))
			for x in [-0.38, 0.38]:
				root.add_child(part(box(Vector3(0.14, 0.13, 0.6)), uni, Vector3(x, 0.08, -0.18)))
			var cc := {"soldado_caido_verde": Color("4fae4a"), "soldado_caido_amarilla": Color("e0b028"), "soldado_caido_roja": Color("c8322b")}
			root.add_child(part(box(Vector3(0.12, 0.02, 0.17)), cc[id], Vector3(0.16, 0.33, 0.05), 1.5))
		"marinero_ahogado":
			# marinero boca abajo, empapado, con chubasquero amarillo; la llave asoma del bolsillo
			root.add_child(part(box(Vector3(1.5, 0.02, 1.1)), Color("2a3a3a"), Vector3(-0.1, 0.01, 0.15)))
			root.add_child(part(box(Vector3(0.54, 0.26, 0.74)), Color("d8b22a"), Vector3(0, 0.14, 0)))
			root.add_child(part(sphere(0.15), Color("6f8a74"), Vector3(0, 0.14, -0.55)))
			root.add_child(part(sphere(0.16), Color("1f2a3a"), Vector3(0, 0.2, -0.6)))
			for x in [-0.13, 0.13]:
				root.add_child(part(box(Vector3(0.18, 0.16, 0.82)), Color("394450"), Vector3(x, 0.09, 0.74)))
				root.add_child(part(box(Vector3(0.2, 0.18, 0.26)), Color("2a2a24"), Vector3(x, 0.1, 1.2)))
			for x in [-0.38, 0.38]:
				root.add_child(part(box(Vector3(0.14, 0.13, 0.6)), Color("d8b22a"), Vector3(x, 0.08, -0.18)))
			root.add_child(part(box(Vector3(0.06, 0.03, 0.14)), Color("c9a24a"), Vector3(0.18, 0.3, 0.1), 1.2))
		"cofre_capitan":
			# cofre de madera con herrajes de latón y el ancla grabada
			root.add_child(part(box(Vector3(1.1, 0.5, 0.66)), Color("5e3b1f"), Vector3(0, 0.25, 0)))
			var lid := part(cyl(0.33, 0.33, 1.1), Color("6e4a2c"), Vector3(0, 0.5, 0))
			lid.rotation.z = PI / 2.0
			root.add_child(lid)
			for x in [-0.45, 0.0, 0.45]:
				root.add_child(part(box(Vector3(0.06, 0.52, 0.68)), Color("c9a24a"), Vector3(x, 0.26, 0)))
			root.add_child(part(box(Vector3(0.16, 0.18, 0.04)), Color("c9a24a"), Vector3(0, 0.42, -0.34), 0.6))
			root.add_child(part(box(Vector3(1.15, 0.05, 0.7)), Color("3a2414"), Vector3(0, 0.02, 0)))
		"alijo_enterrado":
			# hoyo recién escarbado con montones de tierra y una caja de madera medio enterrada
			var dirt := Color("5a4330")
			root.add_child(part(cyl(0.62, 0.7, 0.06), dirt.darkened(0.35), Vector3(0, 0.02, 0)))
			for k in 5:
				var a := float(k) * TAU / 5.0 + 0.4
				var mound := part(sphere(0.26 + 0.05 * (k % 2)), dirt.lightened(0.05 * (k % 3)), Vector3(cos(a) * 0.78, 0.02, sin(a) * 0.78))
				mound.scale = Vector3(1.3, 0.45, 1.0)
				mound.rotation.y = a
				root.add_child(mound)
			var crate := part(box(Vector3(0.62, 0.34, 0.44)), Color("7a5634"), Vector3(0, 0.12, 0))
			crate.rotation_degrees = Vector3(8, 12, -6)
			root.add_child(crate)
			root.add_child(part(box(Vector3(0.64, 0.05, 0.46)), Color("5a3d22"), Vector3(0, 0.3, 0.02)))
			root.add_child(part(box(Vector3(0.66, 0.06, 0.05)), Color("4b4f52"), Vector3(0, 0.22, -0.2)))
		"caja_fuerte":
			# caja fuerte de acero con rueda, manilla y bisagras
			var st := Color("4a4f53")
			root.add_child(part(box(Vector3(1.0, 1.3, 0.9)), st, Vector3(0, 0.65, 0)))
			root.add_child(part(box(Vector3(0.86, 1.14, 0.04)), st.lightened(0.12), Vector3(0, 0.66, -0.46)))
			var wheel := part(cyl(0.17, 0.17, 0.06), Color("b9a050"), Vector3(-0.05, 0.75, -0.5))
			wheel.rotation_degrees.x = 90
			root.add_child(wheel)
			for k in 4:
				var spoke := part(box(Vector3(0.04, 0.42, 0.03)), Color("8a7638"), Vector3(-0.05, 0.75, -0.53))
				spoke.rotation_degrees.z = k * 45.0
				root.add_child(spoke)
			root.add_child(part(box(Vector3(0.06, 0.3, 0.06)), Color("8a8f93"), Vector3(0.3, 0.6, -0.5)))
			for y in [0.25, 1.05]:
				root.add_child(part(box(Vector3(0.06, 0.18, 0.08)), Color("2a2d30"), Vector3(-0.45, y, -0.47)))
			root.add_child(part(box(Vector3(1.04, 0.08, 0.94)), Color("2f3336"), Vector3(0, 0.04, 0)))
		"motores_desguace":   # montón de motores viejos del Desguace: bloques, poleas, un tubo de escape y un depósito
			for e in [[-0.55, 0.0, 0.0, 0.2], [0.5, 0.0, 0.25, -0.3], [0.0, 0.62, 0.05, 0.9]]:
				var eng := Node3D.new()
				eng.position = Vector3(float(e[0]), float(e[1]), float(e[2]))
				eng.rotation.y = float(e[3])
				root.add_child(eng)
				eng.add_child(part(box(Vector3(0.8, 0.55, 0.6)), Color("5a5f62"), Vector3(0, 0.28, 0)))
				eng.add_child(part(box(Vector3(0.6, 0.18, 0.5)), Color("3a3e40"), Vector3(0, 0.64, 0)))
				var pul := part(cyl(0.16, 0.16, 0.06), Color("2a2a2a"), Vector3(0.43, 0.32, 0))
				pul.rotation.z = PI / 2.0
				eng.add_child(pul)
				eng.add_child(part(box(Vector3(0.82, 0.08, 0.62)), Color("7a4a32"), Vector3(0, 0.05, 0)))
			var pipe := part(cyl(0.07, 0.07, 1.3), Color("6a6f72"), Vector3(-0.2, 0.12, -0.62))
			pipe.rotation.z = PI / 2.0
			root.add_child(pipe)
			var muf := part(cyl(0.15, 0.15, 0.45), Color("4a4f52"), Vector3(0.35, 0.15, -0.62))
			muf.rotation.z = PI / 2.0
			root.add_child(muf)
			root.add_child(part(box(Vector3(0.55, 0.32, 0.38)), Color("8a2a22"), Vector3(-0.85, 0.16, 0.55)))
			root.add_child(part(cyl(0.05, 0.05, 0.06), Color("1d1d1b"), Vector3(-0.85, 0.35, 0.55)))
		"caja_repuestos":   # armario metálico de repuestos del taller, con una puerta entornada
			var gr := Color("5a6a6e")
			root.add_child(part(box(Vector3(1.3, 1.9, 0.6)), gr, Vector3(0, 0.95, 0)))
			root.add_child(part(box(Vector3(0.6, 1.8, 0.03)), gr.darkened(0.15), Vector3(-0.32, 0.95, -0.31)))
			var dr := part(box(Vector3(0.6, 1.8, 0.03)), gr.darkened(0.1), Vector3(0.55, 0.95, -0.5))
			dr.rotation.y = -0.9
			root.add_child(dr)
			for y in [0.45, 0.95, 1.45]:
				root.add_child(part(box(Vector3(0.58, 0.04, 0.5)), Color("3a3e40"), Vector3(0.3, y, 0.0)))
			root.add_child(part(box(Vector3(0.3, 0.2, 0.3)), Color("b8963e"), Vector3(0.3, 1.05, -0.05)))
			root.add_child(part(cyl(0.1, 0.1, 0.25), Color("8a8f93"), Vector3(0.35, 0.6, -0.05)))
			root.add_child(part(box(Vector3(0.4, 0.12, 0.01)), Color("d9b21f"), Vector3(-0.32, 1.6, -0.33)))
		"maniobras_desguazada":   # locomotora de maniobras vieja y oxidada (a lo largo de Z), con el capó levantado
			var yel := Color("b8962e")
			var rust := Color("7a4a32")
			root.add_child(part(box(Vector3(2.3, 0.35, 7.0)), Color("2a2a2a"), Vector3(0, 1.0, 0)))
			root.add_child(part(box(Vector3(1.7, 1.6, 4.2)), yel, Vector3(0, 2.0, -1.2)))
			root.add_child(part(box(Vector3(1.72, 0.6, 1.8)), rust, Vector3(0.0, 2.3, -2.0)))
			root.add_child(part(box(Vector3(2.3, 2.4, 2.2)), yel.darkened(0.08), Vector3(0, 2.4, 2.2)))
			root.add_child(part(box(Vector3(2.4, 0.14, 2.4)), Color("45484a"), Vector3(0, 3.65, 2.2)))
			for x in [-1.16, 1.16]:
				root.add_child(part(box(Vector3(0.03, 0.6, 1.4)), Color("26323a"), Vector3(x, 2.9, 2.2)))
				root.add_child(part(box(Vector3(0.04, 1.2, 1.6)), rust, Vector3(x * 1.01, 1.9, -0.4)))
			var lid := part(box(Vector3(1.6, 0.06, 1.6)), yel, Vector3(0.9, 2.9, -2.6))
			lid.rotation.z = -1.0
			root.add_child(lid)
			for z in [-2.4, 2.4]:
				for x in [-0.75, 0.75]:
					var wh := part(cyl(0.48, 0.48, 0.14), Color("34302e"), Vector3(x, 0.5, z))
					wh.rotation.z = PI / 2.0
					root.add_child(wh)
			for z in [-3.55, 3.55]:
				root.add_child(part(box(Vector3(2.3, 0.4, 0.12)), Color("c43a2e"), Vector3(0, 1.0, z)))
		"cajon_mercancias":   # cajón de madera reventado, con flejes, caído del tren de mercancías
			root.add_child(part(box(Vector3(1.7, 1.1, 1.2)), Color("8a6a44"), Vector3(0, 0.55, 0)))
			for x in [-0.6, 0.0, 0.6]:
				root.add_child(part(box(Vector3(0.06, 1.12, 1.22)), Color("4b4f52"), Vector3(x, 0.55, 0)))
			var tabla := part(box(Vector3(1.0, 0.05, 0.25)), Color("9a7a50"), Vector3(0.3, 0.05, -0.9))
			tabla.rotation.y = 0.5
			root.add_child(tabla)
			root.add_child(part(box(Vector3(0.7, 0.1, 0.02)), Color("1d1d1b"), Vector3(-0.3, 0.8, -0.61)))
		"consigna":   # taquillas de consigna con puertas numeradas, alguna forzada
			var lk := Color("8a9296")
			root.add_child(part(box(Vector3(1.8, 1.9, 0.5)), lk, Vector3(0, 0.95, 0)))
			for i in 3:
				for j in 3:
					var forced := (i + j * 2) % 4 == 1
					var dp := part(box(Vector3(0.54, 0.56, 0.03)), lk.darkened(0.2 if forced else 0.08), Vector3(-0.6 + i * 0.6, 0.35 + j * 0.62, -0.26))
					if forced:
						dp.rotation.y = 0.7
						dp.position.x += 0.18
						dp.position.z -= 0.15
					root.add_child(dp)
					root.add_child(part(box(Vector3(0.08, 0.05, 0.02)), Color("d8c87a"), Vector3(-0.8 + i * 0.6, 0.55 + j * 0.62, -0.28)))
		"maletas":   # maletas y bolsas de viaje amontonadas en el andén
			root.add_child(part(box(Vector3(0.8, 0.55, 0.3)), Color("6a3a2a"), Vector3(-0.3, 0.28, 0.1)))
			root.add_child(part(box(Vector3(0.7, 0.45, 0.28)), Color("2f4a6a"), Vector3(0.35, 0.23, -0.15)))
			var lay := part(box(Vector3(0.75, 0.25, 0.5)), Color("5a5a4a"), Vector3(0.1, 0.68, 0.0))
			lay.rotation.y = 0.4
			root.add_child(lay)
			root.add_child(part(cyl(0.18, 0.18, 0.6), Color("8a4a32"), Vector3(-0.45, 0.18, -0.3)))
			root.add_child(part(box(Vector3(0.3, 0.04, 0.04)), Color("1d1d1b"), Vector3(-0.3, 0.6, 0.1)))
		"pupitre_senalero":   # pupitre de enclavamientos: palancas de colores y el panel de la vía
			var wd := Color("6a4a30")
			root.add_child(part(box(Vector3(1.7, 0.9, 0.7)), wd, Vector3(0, 0.45, 0)))
			var panel := part(box(Vector3(1.6, 0.05, 0.5)), Color("2e3a40"), Vector3(0, 0.98, -0.05))
			panel.rotation.x = -0.3
			root.add_child(panel)
			for k in 7:
				var lv := part(box(Vector3(0.05, 0.6, 0.05)), [Color("c43a2e"), Color("2f4a8a"), Color("d9b21f")][k % 3], Vector3(-0.65 + k * 0.22, 1.2, 0.2))
				lv.rotation.x = 0.25 if k % 2 == 0 else -0.2
				root.add_child(lv)
			root.add_child(part(box(Vector3(1.2, 0.02, 0.02)), Color("e6e0d0"), Vector3(0, 1.0, -0.15), 0.6))
		"taquilla_tecnico":   # taquilla gris con el trébol de radiación amarillo
			root.add_child(part(box(Vector3(0.6, 1.85, 0.5)), Color("7a8084"), Vector3(0, 0.93, 0)))
			for k in 3:
				root.add_child(part(box(Vector3(0.3, 0.02, 0.02)), Color("3a3e40"), Vector3(0, 1.55 + k * 0.06, -0.26)))
			root.add_child(part(box(Vector3(0.22, 0.22, 0.01)), Color("d9b21f"), Vector3(0, 1.2, -0.255)))
			root.add_child(part(box(Vector3(0.08, 0.08, 0.015)), Color("1d1d1b"), Vector3(0, 1.2, -0.262)))
			root.add_child(part(box(Vector3(0.03, 0.16, 0.04)), Color("2a2d30"), Vector3(0.2, 1.0, -0.27)))
		"armario_nbq":   # armario de protección con el traje colgado a la vista y máscaras
			var gr := Color("c9c5b6")
			root.add_child(part(box(Vector3(1.4, 1.9, 0.5)), gr, Vector3(0, 0.95, 0)))
			root.add_child(part(box(Vector3(1.3, 1.8, 0.02)), Color("2a2e30"), Vector3(0, 0.95, -0.24)))
			root.add_child(part(box(Vector3(0.5, 1.2, 0.12)), Color("d9b21f"), Vector3(-0.3, 1.0, -0.2)))
			root.add_child(part(sphere(0.15), Color("d9b21f"), Vector3(-0.3, 1.68, -0.2)))
			for k in 2:
				root.add_child(part(sphere(0.12), Color("3a3e40"), Vector3(0.35, 1.5 - k * 0.45, -0.18)))
				root.add_child(part(cyl(0.06, 0.06, 0.08), Color("5a6a5a"), Vector3(0.35, 1.42 - k * 0.45, -0.28)))
			root.add_child(part(box(Vector3(1.42, 0.12, 0.52)), Color("d9b21f"), Vector3(0, 1.84, 0)))
		"consola_reactor":   # consola de mando con pantallas apagadas, pilotos y un trébol
			root.add_child(part(box(Vector3(1.8, 0.85, 0.8)), Color("8a8f86"), Vector3(0, 0.43, 0)))
			var desk := part(box(Vector3(1.8, 0.06, 0.6)), Color("5a5f5a"), Vector3(0, 0.92, -0.05))
			desk.rotation.x = -0.35
			root.add_child(desk)
			root.add_child(part(box(Vector3(1.8, 0.7, 0.2)), Color("7a7f78"), Vector3(0, 1.3, 0.32)))
			for k in 3:
				root.add_child(part(box(Vector3(0.45, 0.35, 0.02)), Color("1a2220"), Vector3(-0.55 + k * 0.55, 1.35, 0.21)))
			for k in 6:
				root.add_child(part(cyl(0.035, 0.035, 0.03), [Color("c43a2e"), Color("4fae4a"), Color("d9b21f")][k % 3], Vector3(-0.7 + k * 0.28, 0.97, -0.12), 1.2))
		"bidones_residuos":   # bidones amarillos de residuos con trébol y uno volcado
			for b in [[-0.4, 0.0], [0.35, 0.15], [0.0, -0.35]]:
				var c := Vector3(float(b[0]), 0, float(b[1]))
				root.add_child(part(cyl(0.3, 0.3, 0.9), Color("c9a22a"), c + Vector3(0, 0.45, 0)))
				root.add_child(part(cyl(0.31, 0.31, 0.12), Color("1d1d1b"), c + Vector3(0, 0.55, 0)))
			var fall := part(cyl(0.3, 0.3, 0.9), Color("b8922a"), Vector3(0.8, 0.3, -0.3))
			fall.rotation.z = PI / 2.0
			root.add_child(fall)
			root.add_child(part(cyl(0.6, 0.6, 0.02), Color("6fe05a"), Vector3(1.3, 0.02, -0.3), 1.0))
		"tecnico_caido":   # técnico boca abajo con el traje amarillo y la máscara puesta
			var suit := Color("d9b21f")
			root.add_child(part(box(Vector3(0.56, 0.26, 0.76)), suit, Vector3(0, 0.14, 0)))
			root.add_child(part(sphere(0.17), suit.darkened(0.1), Vector3(0, 0.18, -0.56)))
			root.add_child(part(cyl(0.07, 0.07, 0.1), Color("3a3e40"), Vector3(0, 0.12, -0.72)))
			for x in [-0.13, 0.13]:
				root.add_child(part(box(Vector3(0.18, 0.16, 0.82)), suit, Vector3(x, 0.09, 0.74)))
				root.add_child(part(box(Vector3(0.2, 0.18, 0.26)), Color("2a2a24"), Vector3(x, 0.1, 1.2)))
			for x in [-0.38, 0.38]:
				root.add_child(part(box(Vector3(0.14, 0.13, 0.6)), suit, Vector3(x, 0.08, -0.18)))
			root.add_child(part(box(Vector3(0.18, 0.08, 0.12)), Color("3a3e40"), Vector3(0.6, 0.04, 0.2)))
		"contenedor_plomo":   # contenedor de plomo con asas, tapa atornillada y el trébol
			root.add_child(part(cyl(0.55, 0.6, 1.0), Color("5a5f62"), Vector3(0, 0.5, 0)))
			root.add_child(part(cyl(0.6, 0.6, 0.14), Color("45494c"), Vector3(0, 1.07, 0)))
			for k in 8:
				var a := float(k) / 8.0 * TAU
				root.add_child(part(cyl(0.04, 0.04, 0.05), Color("8a8f93"), Vector3(cos(a) * 0.5, 1.16, sin(a) * 0.5)))
			root.add_child(part(box(Vector3(0.36, 0.36, 0.02)), Color("d9b21f"), Vector3(0, 0.55, -0.58)))
			root.add_child(part(box(Vector3(0.12, 0.12, 0.02)), Color("1d1d1b"), Vector3(0, 0.55, -0.6)))
			for x in [-0.62, 0.62]:
				root.add_child(part(box(Vector3(0.08, 0.1, 0.3)), Color("3a3e40"), Vector3(x, 0.8, 0)))
		"arsenal_centinela":   # el arsenal de los supervivientes: como el armero de la base
			_house_furniture(root, "armero_militar")
		"alacena", "nevera", "fregadero", "botiquin_pared", "ropero", "mesilla", "aparador", "banco_garaje", "bidon", \
				"estanteria_tienda", "caja_registradora", "maquina_bebidas", "cajas_almacen", "caja_militar", "taquilla_militar", \
				"armero_militar", "mesa_mando", "camion_militar", "arcon_pescador", "barca_hundida", "cofre_hundido":
			_house_furniture(root, id)
		_:
			root.add_child(part(box(Vector3(1.1, 0.55, 0.65)), Color("4e3a26"), Vector3(0, 0.28, 0)))
			root.add_child(part(box(Vector3(1.14, 0.2, 0.69)), Color("3b2c1d"), Vector3(0, 0.62, 0)))
			root.add_child(part(box(Vector3(1.16, 0.06, 0.7)), Color("6b6b6b"), Vector3(0, 0.4, 0)))
	return root


## Muebles de las casas de los caminos (registrables). Miran hacia -Z, como todo.
static func _house_furniture(root: Node3D, id: String) -> void:
	var wood := Color("7a5a3a")
	var dark := Color("3b2c1d")
	var metal := Color("8c9399")
	match id:
		"alacena":   # alacena alta con puertas de cristal y latas dentro
			root.add_child(part(box(Vector3(1.2, 1.9, 0.48)), wood, Vector3(0, 0.95, 0)))
			for y in [0.55, 1.05, 1.5]:
				root.add_child(part(box(Vector3(1.1, 0.04, 0.05)), dark, Vector3(0, y, -0.24)))
			for k in 6:
				root.add_child(part(cyl(0.06, 0.06, 0.14), [Color("b8b8b0"), Color("c43a2e"), Color("d8a24a")][k % 3], Vector3(-0.42 + (k % 3) * 0.3, 1.13 + (k / 3) * 0.47, -0.2)))
			root.add_child(part(box(Vector3(0.02, 1.0, 0.02)), dark, Vector3(0, 1.3, -0.25)))
		"nevera":   # nevera vieja sin luz, con manchas
			root.add_child(part(box(Vector3(0.78, 1.8, 0.68)), Color("d9d4c4"), Vector3(0, 0.9, 0)))
			root.add_child(part(box(Vector3(0.8, 0.03, 0.03)), Color("8a8676"), Vector3(0, 1.2, -0.35)))
			root.add_child(part(box(Vector3(0.04, 0.4, 0.05)), Color("8a8676"), Vector3(0.3, 1.45, -0.36)))
			root.add_child(part(box(Vector3(0.04, 0.3, 0.05)), Color("8a8676"), Vector3(0.3, 0.85, -0.36)))
			root.add_child(part(box(Vector3(0.25, 0.18, 0.01)), Color("8a6a3a"), Vector3(-0.15, 0.5, -0.345)))
		"fregadero":   # mueble bajo con encimera, pila y cajones
			root.add_child(part(box(Vector3(1.4, 0.88, 0.58)), wood, Vector3(0, 0.44, 0)))
			root.add_child(part(box(Vector3(1.46, 0.06, 0.64)), Color("b9b3a3"), Vector3(0, 0.91, 0)))
			root.add_child(part(box(Vector3(0.5, 0.04, 0.4)), Color("6f777c"), Vector3(0.3, 0.93, 0)))
			root.add_child(part(cyl(0.02, 0.02, 0.3), metal, Vector3(0.3, 1.08, 0.2)))
			for k in 3:
				root.add_child(part(box(Vector3(0.5, 0.02, 0.02)), dark, Vector3(-0.35, 0.25 + k * 0.22, -0.3)))
		"botiquin_pared":   # mueble del baño con espejo encima y botiquín
			root.add_child(part(box(Vector3(0.66, 0.85, 0.3)), Color("e8e4d8"), Vector3(0, 0.43, 0)))
			root.add_child(part(box(Vector3(0.6, 0.02, 0.02)), Color("a8a498"), Vector3(0, 0.45, -0.16)))
			root.add_child(part(box(Vector3(0.5, 0.42, 0.04)), Color("9fb8c2"), Vector3(0, 1.12, 0.12)))
			root.add_child(part(box(Vector3(0.26, 0.18, 0.16)), Color("f2efe6"), Vector3(0.12, 0.94, 0.0)))
			root.add_child(part(box(Vector3(0.1, 0.03, 0.01)), Color("c43a2e"), Vector3(0.12, 0.95, -0.085)))
			root.add_child(part(box(Vector3(0.03, 0.1, 0.01)), Color("c43a2e"), Vector3(0.12, 0.95, -0.085)))
		"ropero":   # armario ropero de dos puertas
			root.add_child(part(box(Vector3(1.4, 2.0, 0.58)), Color("8e6238"), Vector3(0, 1.0, 0)))
			root.add_child(part(box(Vector3(0.02, 1.8, 0.03)), dark, Vector3(0, 1.0, -0.3)))
			for x in [-0.08, 0.08]:
				root.add_child(part(box(Vector3(0.03, 0.18, 0.04)), Color("c9a24a"), Vector3(x, 1.05, -0.32)))
			root.add_child(part(box(Vector3(1.46, 0.06, 0.62)), dark, Vector3(0, 2.02, 0)))
		"mesilla":
			root.add_child(part(box(Vector3(0.52, 0.56, 0.42)), wood, Vector3(0, 0.28, 0)))
			root.add_child(part(box(Vector3(0.44, 0.02, 0.02)), dark, Vector3(0, 0.4, -0.22)))
			root.add_child(part(cyl(0.08, 0.12, 0.25), Color("d8c89a"), Vector3(0.1, 0.7, 0.05)))
		"aparador":   # mueble bajo del salón con tres puertas
			root.add_child(part(box(Vector3(1.5, 0.86, 0.48)), Color("6e4a2a"), Vector3(0, 0.43, 0)))
			for x in [-0.5, 0.0, 0.5]:
				root.add_child(part(box(Vector3(0.44, 0.7, 0.02)), Color("7d5a36"), Vector3(x, 0.45, -0.25)))
				root.add_child(part(box(Vector3(0.03, 0.08, 0.03)), Color("c9a24a"), Vector3(x + 0.15, 0.5, -0.27)))
			root.add_child(part(box(Vector3(0.3, 0.25, 0.04)), Color("3b4a52"), Vector3(-0.4, 1.0, 0.1)))
		"banco_garaje":   # banco con tornillo, herramientas y panel detrás
			root.add_child(part(box(Vector3(1.6, 0.08, 0.68)), wood, Vector3(0, 0.9, 0)))
			for x in [-0.72, 0.72]:
				for z in [-0.28, 0.28]:
					root.add_child(part(box(Vector3(0.07, 0.9, 0.07)), dark, Vector3(x, 0.45, z)))
			root.add_child(part(box(Vector3(1.5, 0.05, 0.6)), dark, Vector3(0, 0.25, 0)))
			root.add_child(part(box(Vector3(0.25, 0.2, 0.2)), Color("4a5a6a"), Vector3(-0.55, 1.04, 0)))
			root.add_child(part(box(Vector3(0.4, 0.3, 0.3)), Color("b23a2e"), Vector3(0.35, 1.09, 0.05)))
			root.add_child(part(box(Vector3(1.6, 0.9, 0.04)), Color("8a7a5a"), Vector3(0, 1.4, 0.32)))
		"bidon":
			root.add_child(part(cyl(0.28, 0.28, 0.88), Color("3f6a3a"), Vector3(0, 0.44, 0)))
			for y in [0.25, 0.63]:
				root.add_child(part(cyl(0.29, 0.29, 0.04), Color("2c4a28"), Vector3(0, y, 0)))
			root.add_child(part(cyl(0.05, 0.05, 0.05), Color("b23a2e"), Vector3(0.12, 0.9, 0)))
		"estanteria_tienda":   # góndola de tienda con productos
			root.add_child(part(box(Vector3(1.8, 1.7, 0.08)), Color("cfc8b8"), Vector3(0, 0.85, 0.22)))
			for y in [0.15, 0.6, 1.05, 1.5]:
				root.add_child(part(box(Vector3(1.8, 0.04, 0.5)), Color("b9b3a3"), Vector3(0, y, 0)))
			var cols := [Color("c43a2e"), Color("d8a24a"), Color("3f6a8a"), Color("e8e4d8"), Color("5f7a30")]
			for k in 12:
				var y := 0.15 + float(k / 4) * 0.45
				root.add_child(part(box(Vector3(0.22, 0.22, 0.22)), cols[k % cols.size()], Vector3(-0.66 + (k % 4) * 0.44, y + 0.13, 0.0)))
		"caja_registradora":   # mostrador con la caja
			root.add_child(part(box(Vector3(1.4, 0.95, 0.58)), Color("8a6440"), Vector3(0, 0.48, 0)))
			root.add_child(part(box(Vector3(1.44, 0.05, 0.62)), Color("5a4a3a"), Vector3(0, 0.97, 0)))
			root.add_child(part(box(Vector3(0.4, 0.22, 0.34)), Color("3a3d40"), Vector3(0.3, 1.11, 0.05)))
			root.add_child(part(box(Vector3(0.3, 0.12, 0.04)), Color("6fae6a"), Vector3(0.3, 1.27, -0.1)))
		"maquina_bebidas":
			root.add_child(part(box(Vector3(0.9, 1.8, 0.7)), Color("b8322a"), Vector3(0, 0.9, 0)))
			root.add_child(part(box(Vector3(0.55, 1.1, 0.02)), Color("2a3a44"), Vector3(-0.1, 1.05, -0.36)))
			for k in 6:
				root.add_child(part(cyl(0.05, 0.05, 0.18), [Color("3f6a8a"), Color("e8e4d8"), Color("d8a24a")][k % 3], Vector3(-0.25 + (k % 3) * 0.15, 0.75 + (k / 3) * 0.45, -0.3)))
			root.add_child(part(box(Vector3(0.12, 0.3, 0.04)), Color("d9d4c4"), Vector3(0.32, 1.1, -0.37)))
		"caja_militar":   # caja de munición verde con estarcido y asas
			root.add_child(part(box(Vector3(1.2, 0.55, 0.6)), Color("4b5a3a"), Vector3(0, 0.28, 0)))
			root.add_child(part(box(Vector3(1.24, 0.08, 0.64)), Color("3a4530"), Vector3(0, 0.56, 0)))
			root.add_child(part(box(Vector3(0.5, 0.12, 0.01)), Color("d8d0b0"), Vector3(0, 0.3, -0.305)))
			for x in [-0.63, 0.63]:
				root.add_child(part(box(Vector3(0.04, 0.06, 0.2)), Color("2a2e30"), Vector3(x, 0.4, 0)))
		"taquilla_militar":
			root.add_child(part(box(Vector3(0.6, 1.85, 0.5)), Color("5a6650"), Vector3(0, 0.93, 0)))
			for k in 3:
				root.add_child(part(box(Vector3(0.3, 0.02, 0.02)), Color("2e3428"), Vector3(0, 1.55 + k * 0.06, -0.26)))
			root.add_child(part(box(Vector3(0.03, 0.16, 0.04)), Color("8c9399"), Vector3(0.2, 1.0, -0.27)))
			root.add_child(part(box(Vector3(0.3, 0.1, 0.01)), Color("d8d0b0"), Vector3(0, 1.3, -0.255)))
		"armero_militar":   # armero con rifles viejos y un candado
			root.add_child(part(box(Vector3(1.2, 1.7, 0.45)), Color("4b5a3a"), Vector3(0, 0.85, 0)))
			root.add_child(part(box(Vector3(1.1, 1.5, 0.02)), Color("2a2e30"), Vector3(0, 0.9, -0.23)))
			for k in 4:
				root.add_child(part(box(Vector3(0.06, 1.1, 0.06)), Color("3d2a1c"), Vector3(-0.4 + k * 0.27, 0.85, -0.18)))
				root.add_child(part(box(Vector3(0.05, 0.4, 0.05)), Color("2b2b2b"), Vector3(-0.4 + k * 0.27, 1.45, -0.18)))
			root.add_child(part(box(Vector3(0.08, 0.1, 0.04)), Color("c9a24a"), Vector3(0.45, 0.9, -0.26)))
		"mesa_mando":   # escritorio con mapa, radio y cajones
			root.add_child(part(box(Vector3(1.6, 0.08, 0.8)), Color("6a6458"), Vector3(0, 0.78, 0)))
			root.add_child(part(box(Vector3(0.5, 0.75, 0.75)), Color("5a564c"), Vector3(-0.52, 0.38, 0)))
			root.add_child(part(box(Vector3(0.08, 0.75, 0.75)), Color("5a564c"), Vector3(0.75, 0.38, 0)))
			root.add_child(part(box(Vector3(0.9, 0.01, 0.6)), Color("d8c89a"), Vector3(0.2, 0.83, 0)))
			root.add_child(part(box(Vector3(0.35, 0.22, 0.25)), Color("3d4230"), Vector3(-0.5, 0.94, 0.15)))
			root.add_child(part(box(Vector3(0.02, 0.35, 0.02)), Color("2b2b2b"), Vector3(-0.42, 1.2, 0.2)))
		"camion_militar":   # camión de la base con la caja de lona abierta
			var olv := Color("4f5a3a")
			root.add_child(part(box(Vector3(2.2, 0.5, 5.6)), Color("2b2b2b"), Vector3(0, 0.75, 0)))
			root.add_child(part(box(Vector3(2.2, 1.5, 1.6)), olv, Vector3(0, 1.6, -2.0)))
			root.add_child(part(box(Vector3(2.0, 0.6, 0.06)), Color("2a3238"), Vector3(0, 2.0, -2.82)))
			root.add_child(part(box(Vector3(2.3, 0.6, 3.6)), olv.darkened(0.1), Vector3(0, 1.3, 0.9)))
			for x in [-1.1, 1.1]:   # arcos de la lona
				for z in [-0.5, 0.9, 2.3]:
					root.add_child(part(box(Vector3(0.06, 1.2, 0.06)), Color("3a3d30"), Vector3(x, 2.2, z)))
			root.add_child(part(box(Vector3(2.3, 0.06, 2.4)), olv.lightened(0.1), Vector3(0, 2.8, 0.3)))
			for x in [-1.05, 1.05]:
				for z in [-2.0, 0.6, 1.9]:
					var wh := part(cyl(0.48, 0.48, 0.35), Color("1e1e1e"), Vector3(x, 0.48, z))
					wh.rotation.z = PI / 2.0
					root.add_child(wh)
		"arcon_pescador":   # arcón de tablas con un rollo de cuerda y una nasa encima
			root.add_child(part(box(Vector3(1.1, 0.6, 0.6)), Color("7a5a3a"), Vector3(0, 0.3, 0)))
			root.add_child(part(box(Vector3(1.14, 0.08, 0.64)), Color("5a3e26"), Vector3(0, 0.62, 0)))
			root.add_child(part(cyl(0.18, 0.18, 0.1), Color("c9b27a"), Vector3(-0.25, 0.72, 0)))
			var nasa := part(cyl(0.12, 0.2, 0.5), Color("9a8a5a"), Vector3(0.3, 0.78, 0))
			nasa.rotation.z = PI / 2.0
			root.add_child(nasa)
		"barca_hundida":   # barca de madera medio hundida, escorada, con cajas
			var hull := Node3D.new()
			hull.rotation = Vector3(0.08, 0, 0.25)
			hull.position.y = -0.1
			root.add_child(hull)
			hull.add_child(part(box(Vector3(1.6, 0.6, 3.6)), Color("6b4a2c"), Vector3(0, 0.3, 0)))
			hull.add_child(part(box(Vector3(1.3, 0.5, 3.3)), Color("3b2c1d"), Vector3(0, 0.4, 0)))
			var bow := part(box(Vector3(1.1, 0.55, 1.1)), Color("6b4a2c"), Vector3(0, 0.3, -2.0))
			bow.rotation.y = PI / 4.0
			hull.add_child(bow)
			for z in [-1.0, 0.2, 1.2]:
				hull.add_child(part(box(Vector3(1.5, 0.06, 0.25)), Color("8a6440"), Vector3(0, 0.62, z)))
			hull.add_child(part(box(Vector3(0.6, 0.4, 0.5)), Color("4b5a3a"), Vector3(0.2, 0.7, 0.6)))
			hull.add_child(part(box(Vector3(0.5, 0.35, 0.4)), Color("8a6440"), Vector3(-0.3, 0.68, -0.4)))
			var mast := part(cyl(0.05, 0.06, 2.2), Color("5a3e26"), Vector3(0, 1.4, -0.6))
			mast.rotation.z = 0.5
			hull.add_child(mast)
		"cofre_hundido":   # cofre verdoso de algas con flejes oxidados
			root.add_child(part(box(Vector3(1.0, 0.55, 0.62)), Color("4a5a3a"), Vector3(0, 0.28, 0)))
			var lid := part(cyl(0.31, 0.31, 1.0), Color("3f5032"), Vector3(0, 0.55, 0))
			lid.rotation.z = PI / 2.0
			lid.scale = Vector3(0.6, 1, 1)
			root.add_child(lid)
			for x in [-0.4, 0.4]:
				root.add_child(part(box(Vector3(0.07, 0.6, 0.66)), Color("7a4a2a"), Vector3(x, 0.3, 0)))
			root.add_child(part(box(Vector3(0.6, 0.04, 0.3)), Color("5f8a3a"), Vector3(0.1, 0.02, -0.5)))
		"cajas_almacen":   # pila de cajas de cartón y madera
			root.add_child(part(box(Vector3(0.7, 0.55, 0.6)), Color("c79a62"), Vector3(-0.35, 0.28, 0)))
			root.add_child(part(box(Vector3(0.6, 0.5, 0.55)), Color("a0703f"), Vector3(0.35, 0.25, 0.05)))
			root.add_child(part(box(Vector3(0.6, 0.45, 0.5)), Color("b8885a"), Vector3(-0.2, 0.78, 0.02)))
			root.add_child(part(box(Vector3(0.62, 0.04, 0.05)), Color("e8d8a8"), Vector3(-0.35, 0.56, -0.29)))


## Pieza sólida (malla + colisión) para las ruinas.
static func solid(body: StaticBody3D, size: Vector3, pos: Vector3, color: Color, rot_y := 0.0) -> void:
	var m := part(box(size), color, pos)
	m.rotation_degrees.y = rot_y
	body.add_child(m)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	cs.rotation_degrees.y = rot_y
	body.add_child(cs)


## Edificios y decorado de las zonas. Devuelve un StaticBody3D con colisiones.
static func prefab(kind: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.add_to_group("obstacle")
	match kind:
		"cabana":
			var logc := Color("6e4a2c")
			b.add_child(part(box(Vector3(6.0, 0.1, 5.0)), Color("5a4330"), Vector3(0, 0.05, 0)))
			solid(b, Vector3(6.0, 2.2, 0.3), Vector3(0, 1.1, -2.5), logc)
			solid(b, Vector3(0.3, 2.2, 5.0), Vector3(-3.0, 1.1, 0), logc)
			solid(b, Vector3(0.3, 1.4, 5.0), Vector3(3.0, 0.7, 0), logc.darkened(0.15))
			solid(b, Vector3(2.0, 2.2, 0.3), Vector3(-2.0, 1.1, 2.5), logc)
			solid(b, Vector3(2.0, 1.0, 0.3), Vector3(2.0, 0.5, 2.5), logc.darkened(0.15))
			solid(b, Vector3(1.2, 0.8, 0.8), Vector3(-2.0, 0.4, -1.6), Color("4a3828"))
			b.add_child(part(box(Vector3(2.5, 0.12, 1.2)), Color("3d2a1a"), Vector3(1.0, 1.5, -1.0)))
		"aserradero":
			var wood := Color("7d5a35")
			b.add_child(part(box(Vector3(8.0, 0.15, 5.0)), Color("6b4e30"), Vector3(0, 0.08, 0)))
			solid(b, Vector3(3.0, 0.9, 1.0), Vector3(0, 0.45, 0), wood)
			var saw := part(cyl(0.6, 0.6, 0.04), Color("c8c8c8"), Vector3(0, 1.0, 0))
			saw.rotation_degrees.x = 90
			b.add_child(saw)
			for i in 3:
				solid(b, Vector3(0.5, 0.5, 3.0), Vector3(2.8, 0.25 + i * 0.45, -1.0 + (i % 2) * 0.3), Color("8b5a2b"))
			solid(b, Vector3(0.3, 2.4, 0.3), Vector3(-3.8, 1.2, -2.4), wood.darkened(0.3))
			solid(b, Vector3(0.3, 2.4, 0.3), Vector3(3.8, 1.2, -2.4), wood.darkened(0.3))
			solid(b, Vector3(8.0, 0.3, 0.3), Vector3(0, 2.4, -2.4), wood.darkened(0.3))
		"caseta":
			var conc := Color("9a9890")
			b.add_child(part(box(Vector3(5.0, 0.1, 4.0)), Color("7d7b75"), Vector3(0, 0.05, 0)))
			solid(b, Vector3(5.0, 2.4, 0.25), Vector3(0, 1.2, -2.0), conc)
			solid(b, Vector3(0.25, 2.4, 4.0), Vector3(-2.5, 1.2, 0), conc)
			solid(b, Vector3(0.25, 2.4, 4.0), Vector3(2.5, 1.2, 0), conc)
			solid(b, Vector3(1.6, 2.4, 0.25), Vector3(-1.7, 1.2, 2.0), conc)
			solid(b, Vector3(1.6, 2.4, 0.25), Vector3(1.7, 1.2, 2.0), conc)
			solid(b, Vector3(1.6, 0.8, 0.8), Vector3(-1.3, 0.4, -1.3), Color("6b4a2a"))
		"tienda_militar":   # tienda de campaña verde a dos aguas con la entrada abierta (frente -Z)
			var olive := Color("56603f")
			b.add_child(part(box(Vector3(3.6, 0.06, 4.6)), olive.darkened(0.3), Vector3(0, 0.03, 0)))
			for k in [-1.0, 1.0]:
				var side := part(box(Vector3(2.5, 0.08, 4.6)), olive if k < 0 else olive.darkened(0.12), Vector3(k * 0.88, 1.0, 0))
				side.rotation.z = -k * 0.82
				b.add_child(side)
			var back := part(box(Vector3(1.85, 1.85, 0.06)), olive.darkened(0.15), Vector3(0, 0.0, 2.28))
			back.rotation.z = PI / 4.0
			b.add_child(back)
			for k in [-1.0, 1.0]:   # faldones de la entrada recogidos
				var flap := part(box(Vector3(0.9, 1.4, 0.05)), olive.darkened(0.3), Vector3(k * 0.95, 0.75, -2.32))
				flap.rotation.z = -k * 0.5
				b.add_child(flap)
			b.add_child(part(cyl(0.04, 0.04, 2.0), Color("3a3d30"), Vector3(0, 1.0, -2.3)))
			for x in [-0.9, 0.9]:   # catres
				b.add_child(part(box(Vector3(0.7, 0.35, 1.8)), Color("6b6a52"), Vector3(x, 0.25, 0.6)))
			for k in [-1.0, 1.0]:   # colisión: los dos lados y el fondo (por delante se entra)
				var cs := CollisionShape3D.new()
				var bx := BoxShape3D.new()
				bx.size = Vector3(0.4, 1.6, 4.6)
				cs.shape = bx
				cs.position = Vector3(k * 1.55, 0.8, 0)
				b.add_child(cs)
			var cb := CollisionShape3D.new()
			var bb := BoxShape3D.new()
			bb.size = Vector3(3.4, 1.6, 0.3)
			cb.shape = bb
			cb.position = Vector3(0, 0.8, 2.3)
			b.add_child(cb)
		"palafito":   # cabaña de pescador sobre pilotes, con escalera y redes (frente -Z)
			var wd := Color("6e5a42")
			for x in [-2.0, 2.0]:
				for z in [-1.6, 1.6]:
					solid(b, Vector3(0.22, 1.2, 0.22), Vector3(x, 0.6, z), Color("4a3a26"))
			b.add_child(part(box(Vector3(4.6, 0.14, 3.8)), wd, Vector3(0, 1.25, 0)))
			solid(b, Vector3(4.0, 1.9, 0.14), Vector3(0, 2.25, 1.6), wd.darkened(0.1))
			solid(b, Vector3(0.14, 1.9, 3.2), Vector3(-2.0, 2.25, 0), wd.darkened(0.1))
			solid(b, Vector3(0.14, 1.9, 3.2), Vector3(2.0, 2.25, 0), wd.darkened(0.1))
			b.add_child(part(box(Vector3(1.4, 1.9, 0.14)), wd.darkened(0.1), Vector3(-1.3, 2.25, -1.6)))
			b.add_child(part(box(Vector3(1.4, 1.9, 0.14)), wd.darkened(0.1), Vector3(1.3, 2.25, -1.6)))
			var rf1 := part(box(Vector3(4.8, 0.12, 2.3)), Color("8a7a4a"), Vector3(0, 3.55, -0.9))
			rf1.rotation.x = -0.45
			b.add_child(rf1)
			var rf2 := part(box(Vector3(4.8, 0.12, 2.3)), Color("7a6a3e"), Vector3(0, 3.55, 0.9))
			rf2.rotation.x = 0.45
			b.add_child(rf2)
			for k in 5:   # escalera
				b.add_child(part(box(Vector3(0.9, 0.06, 0.25)), wd, Vector3(0, 0.2 + k * 0.24, -2.1 - (4 - k) * 0.25)))
			var net := part(box(Vector3(1.4, 1.1, 0.02)), Color("9a9a7a"), Vector3(2.15, 1.9, -0.6))
			net.rotation.y = PI / 2.0
			b.add_child(net)
			var deck := CollisionShape3D.new()   # el suelo de la cabaña no se pisa: se registra el arcón desde la escalera
			var dbx := BoxShape3D.new()
			dbx.size = Vector3(4.4, 1.2, 3.4)
			deck.shape = dbx
			deck.position = Vector3(0, 0.6, 0.2)
			b.add_child(deck)
		"sacos":   # parapeto de sacos terreros en U
			var sand := Color("b8a77a")
			for k in 3:
				for y in 3:
					solid(b, Vector3(0.9, 0.32, 0.5), Vector3(-0.95 + k * 0.95 + (0.45 if y % 2 else 0.0), 0.17 + y * 0.32, 0), sand.darkened(0.05 * ((k + y) % 3)))
			for x in [-1.6, 1.6]:
				for y in 3:
					solid(b, Vector3(0.5, 0.32, 0.9), Vector3(x, 0.17 + y * 0.32, -0.7), sand.darkened(0.04 * y))
		"helipuerto":   # explanada con la H
			b.add_child(part(cyl(5.0, 5.0, 0.06), Color("5a5a5c"), Vector3(0, 0.03, 0)))
			b.add_child(part(cyl(4.6, 4.6, 0.07), Color("6a6a6c"), Vector3(0, 0.035, 0)))
			for x in [-1.0, 1.0]:
				b.add_child(part(box(Vector3(0.5, 0.08, 3.2)), Color("e8e0c8"), Vector3(x, 0.04, 0)))
			b.add_child(part(box(Vector3(2.0, 0.08, 0.5)), Color("e8e0c8"), Vector3(0, 0.04, 0)))
		"excavadora":
			var yel := Color("c9a227").darkened(0.15)
			solid(b, Vector3(3.2, 1.2, 2.2), Vector3(0, 0.9, 0), yel)
			solid(b, Vector3(1.4, 1.3, 1.6), Vector3(-0.6, 2.1, 0), yel.darkened(0.1))
			b.add_child(part(box(Vector3(1.3, 0.8, 1.62)), Color(0.4, 0.6, 0.7, 0.6), Vector3(-0.6, 2.2, 0)))
			solid(b, Vector3(3.6, 0.6, 0.5), Vector3(0, 0.3, 1.1), Color("2b2b2b"))
			solid(b, Vector3(3.6, 0.6, 0.5), Vector3(0, 0.3, -1.1), Color("2b2b2b"))
			var arm := part(box(Vector3(3.0, 0.35, 0.35)), yel, Vector3(2.6, 1.8, 0))
			arm.rotation_degrees.z = -30
			b.add_child(arm)
			solid(b, Vector3(0.9, 0.8, 1.2), Vector3(3.9, 0.5, 0), Color("7a4a2a"))
		"tunel":
			var rock := Color("7a5a48")
			solid(b, Vector3(3.0, 4.0, 4.0), Vector3(-3.2, 2.0, 0), rock)
			solid(b, Vector3(3.0, 4.0, 4.0), Vector3(3.2, 2.0, 0), rock)
			solid(b, Vector3(9.4, 1.4, 4.0), Vector3(0, 4.0, 0), rock.darkened(0.1))
			solid(b, Vector3(3.4, 4.0, 0.4), Vector3(0, 2.0, -2.0), Color("151210"))
			for x in [-1.5, 1.5]:
				solid(b, Vector3(0.25, 3.3, 0.25), Vector3(x, 1.65, 1.8), Color("6b4a2a"))
			solid(b, Vector3(3.4, 0.3, 0.3), Vector3(0, 3.3, 1.8), Color("6b4a2a"))
	return b


# ------------------------------------------------------------ construcción

static func ghost_mat(ok: bool) -> StandardMaterial3D:
	return mat(Color(0.3, 1.0, 0.4, 0.45) if ok else Color(1.0, 0.25, 0.2, 0.45), 0.6)


static var _brick_mat: StandardMaterial3D


## Pared de hormigón armado: textura de ladrillos grises con llagas de cemento, proyectada en el mundo
## (triplanar) para que los ladrillos sigan de una pared a la de al lado. El color de la pieza la tiñe.
static func brick_mat() -> StandardMaterial3D:
	if _brick_mat:
		return _brick_mat
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7731
	img.fill(Color(0.86, 0.85, 0.82))   # llaga de cemento (clara)
	var bw := 64
	var bh := 32
	for row in 8:
		var off := (bw / 2) if row % 2 == 1 else 0
		for k in 5:
			var x0 := k * bw - off
			var shade := rng.randf_range(0.62, 0.78)
			var tone := Color(shade, shade, shade * 1.01)
			for y in range(row * bh + 3, row * bh + bh - 2):
				for x in range(x0 + 3, x0 + bw - 2):
					if x < 0 or x >= 256:
						continue
					var n := rng.randf_range(-0.035, 0.035)
					var edge := 0.0
					if y == row * bh + 3 or x == x0 + 3:
						edge = 0.05   # canto de arriba e izquierda con luz
					elif y == row * bh + bh - 3 or x == x0 + bw - 3:
						edge = -0.07
					img.set_pixel(x, y, Color(tone.r + n + edge, tone.g + n + edge, tone.b + n + edge))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.vertex_color_use_as_albedo = true
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.5, 0.5, 0.5)   # una textura cada 2 m: ladrillos de 0,5 x 0,25 m
	m.roughness = 0.95
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_brick_mat = m
	return m


## mirror = bisagra a la derecha (pomo a la izquierda).
static func structure_mesh(kind: String, color: Color, mirror := false) -> Node3D:
	var root := Node3D.new()
	match kind:
		"foundation":
			root.add_child(part(box(Vector3(2.0, 0.12, 2.0)), color, Vector3(0, 0.06, 0)))
			root.add_child(part(box(Vector3(1.9, 0.02, 0.05)), color.darkened(0.25), Vector3(0, 0.125, -0.5)))
			root.add_child(part(box(Vector3(1.9, 0.02, 0.05)), color.darkened(0.25), Vector3(0, 0.125, 0.5)))
		"wall":
			root.add_child(part(box(Vector3(2.0, 2.6, 0.25)), color, Vector3(0, 1.3, 0)))
			root.add_child(part(box(Vector3(2.04, 0.15, 0.3)), color.darkened(0.3), Vector3(0, 2.55, 0)))
		"door":
			root.add_child(part(box(Vector3(0.3, 2.6, 0.3)), color.darkened(0.25), Vector3(0.85, 1.3, 0)))
			root.add_child(part(box(Vector3(0.3, 2.6, 0.3)), color.darkened(0.25), Vector3(-0.85, 1.3, 0)))
			root.add_child(part(box(Vector3(2.0, 0.35, 0.3)), color.darkened(0.25), Vector3(0, 2.43, 0)))
			# Hoja de la puerta: gira sobre la bisagra izquierda.
			var hinge := Node3D.new()
			hinge.name = "Hinge"
			hinge.set_meta("no_merge", true)   # si se fundía con el marco, la hoja no giraba al abrir
			var sd := -1.0 if mirror else 1.0
			hinge.position = Vector3(-0.7 * sd, 0, 0)
			hinge.add_child(part(box(Vector3(1.4, 2.2, 0.12)), color, Vector3(0.7 * sd, 1.1, 0)))
			for z in [-0.1, 0.1]:   # pomo por los dos lados
				hinge.add_child(part(sphere(0.06), Color("d4b45a"), Vector3(1.2 * sd, 1.1, z)))
			root.add_child(hinge)
		"spikes":
			# caballo de frisa: un travesaño con estacas afiladas cruzadas en X hacia los dos lados
			var dark := color.darkened(0.35)
			var beam := part(cyl(0.09, 0.09, 2.0), dark, Vector3(0, 0.62, 0))
			beam.rotation_degrees.z = 90
			root.add_child(beam)
			for i in 5:
				var x := -0.8 + 0.4 * float(i)
				for sgn in [-1.0, 1.0]:
					var st := Node3D.new()
					st.position = Vector3(x, 0.62, 0)
					st.rotation_degrees.x = 48.0 * sgn
					st.add_child(part(cyl(0.045, 0.06, 1.25), color, Vector3(0, 0.1, 0)))
					st.add_child(part(cyl(0.0, 0.045, 0.22), color.lightened(0.25), Vector3(0, 0.83, 0)))
					root.add_child(st)
			for x in [-0.95, 0.95]:   # patas
				root.add_child(part(box(Vector3(0.12, 0.62, 0.12)), dark, Vector3(x, 0.31, 0)))
		"sacos":
			# parapeto de sacos terreros: tres hileras al tresbolillo, cada saco un bulto aplastado
			for row in 3:
				var n := 5 - (row % 2)
				for i in n:
					var x := -0.8 + 0.4 * float(i) + (0.2 if row % 2 == 1 else 0.0)
					var sk := part(sphere(0.23, 0.5), color.darkened(0.04 * float((i + row) % 3)), Vector3(x, 0.14 + 0.24 * row, 0))
					sk.scale = Vector3(1.0, 0.55, 0.95)
					root.add_child(sk)
		"alambre":
			# alambre de espino: postes de hierro con rollos en espiral entre ellos
			var post_c := color.darkened(0.3)
			for x in [-0.95, 0.0, 0.95]:
				root.add_child(part(box(Vector3(0.06, 1.1, 0.06)), post_c, Vector3(x, 0.55, 0)))
			for h in [0.35, 0.8]:
				for k in 14:
					var a := float(k) * 0.9
					var ring := part(box(Vector3(0.14, 0.02, 0.02)), color, Vector3(-0.95 + float(k) * 0.146, h + sin(a) * 0.16, cos(a) * 0.16))
					ring.rotation.x = a
					root.add_child(ring)
	return root


static func station_mesh(kind: String, level: int) -> Node3D:
	var made := StationModels.make(kind, level)   # modelos según la lámina de estructuras
	if made != null:
		return made
	var root := Node3D.new()
	var wood := Color("8b5a2b")
	var stone := Color("85837d")
	match kind:
		"banco_trabajo":
			root.add_child(part(box(Vector3(1.7, 0.12, 0.9)), wood, Vector3(0, 0.9, 0)))
			for p in [Vector3(0.75, 0.45, 0.35), Vector3(-0.75, 0.45, 0.35), Vector3(0.75, 0.45, -0.35), Vector3(-0.75, 0.45, -0.35)]:
				root.add_child(part(box(Vector3(0.1, 0.9, 0.1)), wood.darkened(0.3), p))
			root.add_child(part(box(Vector3(0.35, 0.25, 0.25)), Color("7d7f82"), Vector3(-0.5, 1.08, 0)))
			if level >= 2:
				root.add_child(part(box(Vector3(0.5, 0.2, 0.35)), Color("6f7a82"), Vector3(0.45, 1.06, 0)))
		"taller_motin":   # mesa de obra del patio del penal: tablero sobre caballetes, tornillo, herramientas y tablones
			var plank := Color("a07548")
			root.add_child(part(box(Vector3(2.6, 0.1, 1.1)), plank, Vector3(0, 0.95, 0)))
			for x in [-1.0, 1.0]:
				for z in [-0.4, 0.4]:
					var leg := part(box(Vector3(0.09, 1.0, 0.09)), wood.darkened(0.3), Vector3(x, 0.47, z))
					leg.rotation.z = 0.12 * signf(x)
					root.add_child(leg)
				root.add_child(part(box(Vector3(0.12, 0.1, 1.0)), wood.darkened(0.2), Vector3(x, 0.88, 0)))
			root.add_child(part(box(Vector3(0.3, 0.22, 0.2)), Color("5e6a72"), Vector3(-0.95, 1.11, -0.35)))   # tornillo de banco
			root.add_child(part(box(Vector3(0.5, 0.05, 0.12)), Color("8a8f93"), Vector3(0.3, 1.03, 0.25)))      # sierra
			root.add_child(part(box(Vector3(0.08, 0.05, 0.3)), Color("5a3e26"), Vector3(-0.2, 1.03, -0.2)))   # martillo
			root.add_child(part(box(Vector3(0.12, 0.1, 0.1)), Color("6c7378"), Vector3(-0.2, 1.06, -0.03)))
			root.add_child(part(cyl(0.12, 0.12, 0.14), Color("b52f22"), Vector3(0.9, 1.07, -0.25)))          # caja de clavos
			for k in 4:   # tablones apoyados
				var pl := part(box(Vector3(0.22, 2.0, 0.04)), plank.darkened(0.05 * k), Vector3(-0.6 + k * 0.26, 0.98, 0.72))
				pl.rotation.x = -0.25
				root.add_child(pl)
			root.add_child(part(box(Vector3(0.6, 0.45, 0.45)), wood.darkened(0.15), Vector3(1.55, 0.23, 0.1)))   # caja de herramientas
		"carpinteria":
			root.add_child(part(box(Vector3(1.8, 0.15, 0.8)), wood, Vector3(0, 0.8, 0)))
			root.add_child(part(box(Vector3(1.6, 0.8, 0.6)), wood.darkened(0.35), Vector3(0, 0.4, 0)))
			var saw := part(cyl(0.35, 0.35, 0.03), Color("c8c8c8"), Vector3(0.2, 0.95, 0))
			saw.rotation_degrees.x = 90
			root.add_child(saw)
			root.add_child(part(box(Vector3(1.4, 0.15, 0.2)), Color("c49a6c"), Vector3(-0.1, 0.95, 0.25)))
		"cantero":
			root.add_child(part(box(Vector3(1.6, 0.8, 1.0)), stone, Vector3(0, 0.4, 0)))
			root.add_child(part(box(Vector3(0.45, 0.35, 0.45)), stone.lightened(0.2), Vector3(0.3, 0.98, 0)))
			root.add_child(part(box(Vector3(0.1, 0.5, 0.1)), wood, Vector3(-0.4, 1.05, 0.1)))
		"hoguera":
			for i in 8:
				var a := TAU * float(i) / 8.0
				root.add_child(part(sphere(0.16), stone, Vector3(cos(a) * 0.55, 0.12, sin(a) * 0.55)))
			var l1 := part(cyl(0.08, 0.08, 0.8), wood, Vector3(0, 0.15, 0))
			l1.rotation_degrees = Vector3(0, 30, 80)
			root.add_child(l1)
			var l2 := part(cyl(0.08, 0.08, 0.8), wood, Vector3(0, 0.15, 0))
			l2.rotation_degrees = Vector3(0, -40, 80)
			root.add_child(l2)
			root.add_child(part(cyl(0.0, 0.25, 0.6), Color(1.0, 0.55, 0.1, 0.85), Vector3(0, 0.45, 0), 3.0))
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.6, 0.3)
			light.omni_range = 5.0
			light.light_energy = 1.2
			light.position = Vector3(0, 1.0, 0)
			root.add_child(light)
		"horno":
			root.add_child(part(box(Vector3(1.4, 1.3, 1.2)), stone.darkened(0.15), Vector3(0, 0.65, 0)))
			root.add_child(part(box(Vector3(0.5, 0.4, 0.05)), Color(1.0, 0.45, 0.1), Vector3(0, 0.45, -0.61), 2.5))
			root.add_child(part(box(Vector3(0.35, 1.0, 0.35)), stone.darkened(0.3), Vector3(0.35, 1.8, 0.3)))
		"mesa_costura":
			root.add_child(part(box(Vector3(1.4, 0.1, 0.8)), wood.lightened(0.15), Vector3(0, 0.85, 0)))
			for p in [Vector3(0.6, 0.42, 0.3), Vector3(-0.6, 0.42, 0.3), Vector3(0.6, 0.42, -0.3), Vector3(-0.6, 0.42, -0.3)]:
				root.add_child(part(box(Vector3(0.08, 0.85, 0.08)), wood.darkened(0.3), p))
			root.add_child(part(cyl(0.1, 0.1, 0.2), Color("c0392b"), Vector3(0.4, 1.0, 0)))
			root.add_child(part(box(Vector3(0.6, 0.03, 0.5)), Color("d9cfb4"), Vector3(-0.25, 0.92, 0)))
		"gimnasio":
			# Pórtico con saco de boxeo a un lado y banco con barra al otro
			for x in [-1.05, -0.15]:
				root.add_child(part(box(Vector3(0.1, 1.9, 0.1)), wood.darkened(0.25), Vector3(x, 0.95, 0.35)))
			root.add_child(part(box(Vector3(1.0, 0.1, 0.1)), wood.darkened(0.25), Vector3(-0.6, 1.9, 0.35)))
			root.add_child(part(cyl(0.015, 0.015, 0.4), Color("3a3a3a"), Vector3(-0.6, 1.65, 0.35)))
			root.add_child(part(cyl(0.2, 0.2, 0.8), Color("7a5a36") if level <= 1 else Color("8a2f25"), Vector3(-0.6, 1.05, 0.35)))
			root.add_child(part(box(Vector3(0.35, 0.1, 1.1)), Color("5b4a3a") if level <= 1 else Color("2f2f33"), Vector3(0.6, 0.45, -0.05)))
			for z in [-0.45, 0.35]:
				root.add_child(part(box(Vector3(0.08, 0.4, 0.08)), wood.darkened(0.3), Vector3(0.6, 0.2, z)))
			for x in [0.3, 0.9]:
				root.add_child(part(box(Vector3(0.05, 0.9, 0.05)), Color("6a6f73"), Vector3(x, 0.45, 0.45)))
			var bar := part(cyl(0.02, 0.02, 1.4), Color("9aa0a4"), Vector3(0.6, 0.9, 0.45))
			bar.rotation_degrees.z = 90
			root.add_child(bar)
			var plate_c := stone.darkened(0.2) if level <= 1 else Color("2b2b2e")
			for x in [0.0, 1.2]:
				var pl := part(cyl(0.2, 0.2, 0.08), plate_c, Vector3(x, 0.9, 0.45))
				pl.rotation_degrees.z = 90
				root.add_child(pl)
		"cofre":
			var c := wood if level <= 1 else Color("6b4a2a")
			root.add_child(part(box(Vector3(1.2, 0.6, 0.7)), c, Vector3(0, 0.3, 0)))
			root.add_child(part(box(Vector3(1.24, 0.22, 0.74)), c.darkened(0.2), Vector3(0, 0.7, 0)))
			root.add_child(part(box(Vector3(0.15, 0.18, 0.05)), Color("d4b45a"), Vector3(0, 0.55, -0.37)))
			if level >= 2:
				root.add_child(part(box(Vector3(1.26, 0.06, 0.76)), Color("6f7a82"), Vector3(0, 0.45, 0)))
	return root


static func base_border(half: float) -> Node3D:
	var root := Node3D.new()
	var c := Color(0.85, 0.8, 0.5, 0.5)
	var w := half * 2.0
	root.add_child(part(box(Vector3(w, 0.03, 0.12)), c, Vector3(0, 0.02, -half)))
	root.add_child(part(box(Vector3(w, 0.03, 0.12)), c, Vector3(0, 0.02, half)))
	root.add_child(part(box(Vector3(0.12, 0.03, w)), c, Vector3(-half, 0.02, 0)))
	root.add_child(part(box(Vector3(0.12, 0.03, w)), c, Vector3(half, 0.02, 0)))
	return root


## Aplica un material a todas las mallas (para la vista previa fantasma).
static func tint(node: Node, m: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = m
	for c in node.get_children():
		tint(c, m)
