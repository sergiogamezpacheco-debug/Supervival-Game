class_name Bunker
## Búnker bajo la Base Centinela: cada planta es una zona ("bunker" en maps.json) dibujada con una cuadrícula de texto.
##   #  pared            .  suelo             L  foco en el suelo (luz)
##   U  escalera arriba   D  escalera abajo    1 2 3  puerta que pide la tarjeta de su planta
##   c  caja militar      t  taquilla          k  soldado caído con la tarjeta   X  caja fuerte
##   z  infectado   s  soldado   b  blindado   p  purulento   r  corredora   S  sargento
##   a  ahogado     C  capitán ahogado         M  máquina (motor del barco: bloque sólido)
##   m  mutante     A  mutante alfa (reactor de la Central)
##   n  minero      F  capataz (jefe de la mina)
##   v  veta (una de "veins" en la planta)   V  veta rica ("rich")   w  techo que se derrumba   x  vagoneta
##   "timber": true  marcos de madera en los pasillos (mina)
## El barco del Puerto usa lo mismo: "boxes" cambia qué mueble sale en c/t y "vault" el de la X.
## Colores opcionales: "floor_col", "wall", "light". "floor" es el número de planta.
## Cada casilla mide `cell` m. El centro de la cuadrícula es el origen de la zona.
## `build` monta suelo, paredes (una malla y pocas cajas de choque), focos, escaleras y puertas, y devuelve lo que
## el mundo tiene que poner: contenedores y criaturas.

const ENEMIES := {"z": "infectado", "s": "soldado", "b": "blindado", "p": "purulento", "r": "corredora", "S": "sargento",
	"a": "ahogado", "C": "capitan_ahogado", "m": "mutante", "A": "mutante_alfa", "G": "guardian_reactor", "n": "minero", "F": "capataz"}
const BOXES := {"c": "caja_militar", "t": "taquilla_militar", "X": "caja_fuerte"}
const WALL_H := 1.6   # más altas tapan al personaje con la cámara desde arriba


static func cell_size(cfg: Dictionary) -> float:
	return float(cfg.get("cell", 2.5))


## Centro de la casilla (i fila, j columna).
static func cell_pos(cfg: Dictionary, i: int, j: int) -> Vector3:
	var g: Array = cfg["grid"]
	var c := cell_size(cfg)
	var h := g.size()
	var w := str(g[0]).length()
	return Vector3((float(j) - w / 2.0 + 0.5) * c, 0, (float(i) - h / 2.0 + 0.5) * c)


## Dónde está la primera casilla con ese carácter (o Vector3.INF).
static func find(cfg: Dictionary, ch: String) -> Vector3:
	var g: Array = cfg["grid"]
	for i in g.size():
		var j := str(g[i]).find(ch)
		if j >= 0:
			return cell_pos(cfg, i, j)
	return Vector3.INF


## Al lado de la escalera (en la casilla libre vecina) para no aparecer encima y volver a subir.
static func arrive_at(cfg: Dictionary, ch: String) -> Vector3:
	var g: Array = cfg["grid"]
	for i in g.size():
		var j := str(g[i]).find(ch)
		if j < 0:
			continue
		for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, 0)]:
			var a: int = i + d.x
			var b: int = j + d.y
			if a >= 0 and a < g.size() and b >= 0 and b < str(g[a]).length() and str(g[a])[b] != "#":
				return cell_pos(cfg, a, b)
		return cell_pos(cfg, i, j)
	return Vector3.ZERO


static func _ch(g: Array, i: int, j: int) -> String:
	if i < 0 or i >= g.size() or j < 0 or j >= str(g[i]).length():
		return "#"
	return str(g[i])[j]


static func build(root: Node3D, cfg: Dictionary, map_id: String) -> Dictionary:
	var g: Array = cfg["grid"]
	var c := cell_size(cfg)
	var floor_col := Color(str(cfg.get("floor_col", "5a5d57")))
	var wall_col := Color(str(cfg.get("wall", "7b7e76")))
	var out := {"containers": [], "enemies": [], "resources": [], "caveins": [], "rods": []}
	# suelo: una losa por fila (pocas mallas, pocas luces por malla)
	var slabs := Node3D.new()
	for i in g.size():
		var row := str(g[i])
		var j := 0
		while j < row.length():
			if row[j] == "#":
				j += 1
				continue
			var j0 := j
			while j < row.length() and row[j] != "#":
				j += 1
			var a := cell_pos(cfg, i, j0)
			var b := cell_pos(cfg, i, j - 1)
			var tile := floor_col.darkened(0.06) if i % 2 == 0 else floor_col
			slabs.add_child(Builder.part(Builder.box(Vector3(b.x - a.x + c, 0.06, c)), tile, Vector3((a.x + b.x) / 2.0, 0.02, a.z)))
			# junta entre losas
			slabs.add_child(Builder.part(Builder.box(Vector3(b.x - a.x + c, 0.065, 0.05)), floor_col.darkened(0.25), Vector3((a.x + b.x) / 2.0, 0.02, a.z - c / 2.0)))
	root.add_child(Builder.merge(slabs))
	# paredes: solo las casillas "#" que tocan suelo; cada tramo seguido de una fila es una caja de choque
	var walls := Node3D.new()
	var body := StaticBody3D.new()
	body.name = "ParedesBunker"
	for i in g.size():
		var row := str(g[i])
		var j := 0
		while j < row.length():
			if not _is_wall_face(g, i, j):
				j += 1
				continue
			var j0 := j
			while j < row.length() and _is_wall_face(g, i, j):
				j += 1
			var a := cell_pos(cfg, i, j0)
			var b := cell_pos(cfg, i, j - 1)
			var size := Vector3(b.x - a.x + c, WALL_H, c)
			var center := Vector3((a.x + b.x) / 2.0, WALL_H / 2.0, a.z)
			walls.add_child(Builder.part(Builder.box(size), wall_col if i % 2 == 0 else wall_col.darkened(0.05), center))
			walls.add_child(Builder.part(Builder.box(Vector3(size.x + 0.02, 0.08, c + 0.02)), wall_col.darkened(0.12), center + Vector3(0, WALL_H / 2.0, 0)))
			walls.add_child(Builder.part(Builder.box(Vector3(size.x + 0.04, 0.3, c + 0.04)), Color("3e403c"), Vector3(center.x, 0.15, center.z)))   # zócalo
			var sh := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = size
			sh.shape = bs
			sh.position = center
			body.add_child(sh)
	root.add_child(Builder.merge(walls))
	root.add_child(body)
	# lo demás, casilla a casilla
	var n_box := 0
	for i in g.size():
		var row := str(g[i])
		for j in row.length():
			var ch := row[j]
			var p := cell_pos(cfg, i, j)
			if ENEMIES.has(ch):
				out["enemies"].append([ENEMIES[ch], p])
			elif BOXES.has(ch) or ch == "k":
				var boxes: Dictionary = cfg.get("boxes", {})
				var kind: String = str(cfg.get("key", "soldado_caido_verde")) if ch == "k" else (str(cfg.get("vault", "caja_fuerte")) if ch == "X" else str(boxes.get(ch, BOXES[ch])))
				var rot := _wall_side(g, i, j)
				var off := Vector3.ZERO if ch == "k" else Vector3(0, 0, c * 0.32).rotated(Vector3.UP, rot * PI / 2.0)
				out["containers"].append([kind, Transform3D(Basis(Vector3.UP, rot * PI / 2.0 + PI), p + off), "%s|c%d" % [map_id, n_box]])
				n_box += 1
			elif ch == "L":
				_lamp(root, p, str(cfg.get("light", "ffd9a0")))
			elif ch == "v" or ch == "V":
				var vs: Array = cfg.get("veins", ["veta_hierro"]) if ch == "v" else cfg.get("rich", ["veta_hierro_rica"])
				out["resources"].append([str(vs[(i * 7 + j * 3) % vs.size()]), p])
			elif ch == "Y":   # barra de combustible del reactor (la pone world: ReactorRod)
				out["rods"].append(p)
			elif ch == "w":
				out["caveins"].append(p)
				_rubble(root, p, c, i * 31 + j)
			elif ch == "x":
				_cart(root, body, p, _wall_side(g, i, j))
			elif ch == "M":
				_engine(root, body, p, c)
			elif ch == "U" or ch == "D":
				var st := BunkerStairs.new()
				st.setup(ch == "U", cfg, map_id)
				st.position = p
				st.rotation.y = _wall_side(g, i, j) * PI / 2.0
				root.add_child(st)
			elif ch in ["1", "2", "3"]:
				var d := KeyDoor.new()
				var along_x := _ch(g, i - 1, j) == "#" and _ch(g, i + 1, j) == "#"   # pasillo E-O: la puerta mira al este
				d.setup(str(cfg.get("door", "tarjeta_verde")), "%s|d%s" % [map_id, ch], c, along_x)
				d.position = p
				root.add_child(d)
	if bool(cfg.get("timber", false)):
		_timber(root, cfg)
	return out


## Mina: marcos de madera (dos postes y una viga) cada dos casillas en los pasillos de una casilla de ancho.
static func _timber(root: Node3D, cfg: Dictionary) -> void:
	var g: Array = cfg["grid"]
	var c := cell_size(cfg)
	var wood := Color("6b4a2a")
	var n := Node3D.new()
	for i in g.size():
		for j in str(g[i]).length():
			if _ch(g, i, j) == "#" or (i + j) % 2 != 0:
				continue
			var ns := _ch(g, i - 1, j) == "#" and _ch(g, i + 1, j) == "#"   # pasillo este-oeste
			var ew := _ch(g, i, j - 1) == "#" and _ch(g, i, j + 1) == "#"   # pasillo norte-sur
			if not (ns or ew):
				continue
			var p := cell_pos(cfg, i, j)
			var axis := Vector3(0, 0, 1) if ns else Vector3(1, 0, 0)
			for sgn in [-1.0, 1.0]:
				n.add_child(Builder.part(Builder.box(Vector3(0.2, WALL_H + 0.2, 0.2)), wood, p + axis * sgn * (c / 2.0 - 0.15) + Vector3(0, (WALL_H + 0.2) / 2.0, 0)))
			var beam := Builder.part(Builder.box(Vector3(0.22, 0.2, c) if ns else Vector3(c, 0.2, 0.22)), wood.darkened(0.15), p + Vector3(0, WALL_H + 0.1, 0))
			n.add_child(beam)
	root.add_child(Builder.merge(n))


## Techo agrietado: piedras caídas y una viga rota en el suelo; avisa de que ahí se derrumba (world._update_caveins).
static func _rubble(root: Node3D, p: Vector3, c: float, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var n := Node3D.new()
	for k in 7:
		var r := Builder.part(Builder.sphere(rng.randf_range(0.12, 0.28), rng.randf_range(0.2, 0.4)), Color("6d6158").darkened(rng.randf() * 0.2),
			p + Vector3(rng.randf_range(-c * 0.4, c * 0.4), 0.06, rng.randf_range(-c * 0.4, c * 0.4)))
		n.add_child(r)
	var beam := Builder.part(Builder.box(Vector3(c * 0.7, 0.18, 0.18)), Color("5a3d22"), p + Vector3(0, 0.12, 0))
	beam.rotation = Vector3(0.2, rng.randf() * TAU, 0.15)
	n.add_child(beam)
	root.add_child(Builder.merge(n))


## Vagoneta de mina sobre su trozo de vía (sólida).
static func _cart(root: Node3D, body: StaticBody3D, p: Vector3, side: int) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = side * PI / 2.0
	for x in [-0.45, 0.45]:
		n.add_child(Builder.part(Builder.box(Vector3(0.08, 0.06, 2.4)), Color("4a4644"), Vector3(x, 0.05, 0)))
	for z in [-0.9, -0.3, 0.3, 0.9]:
		n.add_child(Builder.part(Builder.box(Vector3(1.2, 0.05, 0.18)), Color("5a3d22"), Vector3(0, 0.03, z)))
	n.add_child(Builder.part(Builder.box(Vector3(0.95, 0.6, 1.3)), Color("6e4b33"), Vector3(0, 0.55, 0)))
	n.add_child(Builder.part(Builder.box(Vector3(0.85, 0.12, 1.15)), Color("3a3634"), Vector3(0, 0.82, 0)))
	for x in [-0.45, 0.45]:
		for z in [-0.42, 0.42]:
			n.add_child(Builder.part(Builder.cyl(0.14, 0.14, 0.08), Color("2e2c2a"), Vector3(x, 0.18, z)))
			n.get_child(n.get_child_count() - 1).rotation_degrees.z = 90
	root.add_child(n)
	var sh := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.0, 1.0, 1.4)
	sh.shape = b
	sh.position = p + Vector3(0, 0.5, 0)
	sh.rotation.y = side * PI / 2.0
	body.add_child(sh)


static func _is_wall_face(g: Array, i: int, j: int) -> bool:
	if _ch(g, i, j) != "#":
		return false
	for di in [-1, 0, 1]:
		for dj in [-1, 0, 1]:
			if _ch(g, i + di, j + dj) != "#":
				return true
	return false


## Hacia qué pared se apoya un mueble (0 = norte, 1 = oeste, 2 = sur, 3 = este) para girarlo de espaldas a ella.
static func _wall_side(g: Array, i: int, j: int) -> int:
	if _ch(g, i - 1, j) == "#":
		return 0
	if _ch(g, i, j - 1) == "#":
		return 1
	if _ch(g, i + 1, j) == "#":
		return 2
	if _ch(g, i, j + 1) == "#":
		return 3
	return 0


## Foco de obra en trípode: alumbra la sala (pocas luces por planta: en el móvil cuestan).
static func _lamp(root: Node3D, p: Vector3, col: String) -> void:
	var n := Node3D.new()
	n.position = p
	root.add_child(n)
	for k in 3:
		var a := k * TAU / 3.0
		var leg := Builder.part(Builder.cyl(0.025, 0.025, 1.5), Color("2f3133"), Vector3(cos(a) * 0.22, 0.72, sin(a) * 0.22))
		leg.rotation = Vector3(sin(a) * 0.15, 0, -cos(a) * 0.15)
		n.add_child(leg)
	n.add_child(Builder.part(Builder.box(Vector3(0.42, 0.3, 0.2)), Color("c79a2a"), Vector3(0, 1.55, 0)))
	n.add_child(Builder.part(Builder.box(Vector3(0.34, 0.22, 0.03)), Color(str(col)), Vector3(0, 1.55, -0.11), 2.5))
	var l := OmniLight3D.new()
	l.light_color = Color(str(col))
	l.light_energy = 1.6
	l.omni_range = 9.0
	l.omni_attenuation = 1.1
	l.position = Vector3(0, 1.9, 0)
	n.add_child(l)


## Motor del barco: bloque de máquina con tuberías y volante (ocupa la casilla, con choque).
static func _engine(root: Node3D, body: StaticBody3D, p: Vector3, c: float) -> void:
	var n := Node3D.new()
	n.position = p
	root.add_child(n)
	var steel := Color("5d6a6e")
	var rust := Color("7a4a32")
	n.add_child(Builder.part(Builder.box(Vector3(c * 0.85, 1.2, c * 0.6)), steel, Vector3(0, 0.6, 0)))
	n.add_child(Builder.part(Builder.box(Vector3(c * 0.9, 0.12, c * 0.66)), rust, Vector3(0, 1.22, 0)))
	for k in 3:
		var cyl := Builder.part(Builder.cyl(0.16, 0.16, 0.5), steel.lightened(0.1), Vector3(-0.6 + k * 0.6, 1.5, 0))
		n.add_child(cyl)
	var pipe := Builder.part(Builder.cyl(0.07, 0.07, c * 0.9), rust.darkened(0.1), Vector3(0, 1.05, c * 0.34))
	pipe.rotation.z = PI / 2.0
	n.add_child(pipe)
	var wheel := Builder.part(Builder.cyl(0.22, 0.22, 0.04), Color("b8402e"), Vector3(c * 0.45, 0.9, 0))
	wheel.rotation.z = PI / 2.0
	n.add_child(wheel)
	var sh := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(c * 0.9, 1.6, c * 0.7)
	sh.shape = bs
	sh.position = p + Vector3(0, 0.8, 0)
	body.add_child(sh)
