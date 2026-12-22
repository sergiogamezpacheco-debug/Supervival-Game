class_name WeaponModels
## Modelos low poly de las armas del banco de armas (los usan la mano del personaje y los iconos).
## Cuerpo a cuerpo: mango en el origen y hoja hacia +Y (como las herramientas).
## A distancia: empuñadura en el origen, cañón hacia -Z y la parte de arriba hacia +Y.

const STEEL := Color("b7bfc4")
const STEEL_D := Color("5d656a")
const DARK := Color("2b2d2f")
const WOOD := Color("8a5a32")
const WOOD_D := Color("5e3b1f")
const LEATHER := Color("6b4a32")
const TAN := Color("b08a55")
const OLIVE := Color("5c6340")

const MELEE := ["cuchillo_combate", "maza_pinchos", "lanza_acero", "hacha_guerra", "espada"]
## Herramientas y armas sencillas que también se modelan aquí (hoja con perfil de verdad, no cajas).
const TOOLS := ["hacha_piedra", "pico_piedra", "hacha_hierro", "pico_hierro", "machete", "lanza"]
const EDGE := Color("e3e8ea")
const STONE := Color("8d8f8c")
const CORD := Color("b69a68")
const RANGED := ["arco_recurvo", "arco_compuesto", "ballesta", "pistola", "revolver", "escopeta_recortada",
	"escopeta", "subfusil", "fusil_asalto", "rifle_cerrojo"]


static func has(id: String) -> bool:
	return MELEE.has(id) or RANGED.has(id) or TOOLS.has(id)


static func is_ranged(id: String) -> bool:
	return RANGED.has(id)


static func _p(root: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := Builder.part(mesh, c, pos)
	m.rotation_degrees = rot
	root.add_child(m)
	return m


static func _b(root: Node3D, size: Vector3, c: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	return _p(root, Builder.box(size), c, pos, rot)


## Pieza plana con perfil: `pts` = contorno (x = hacia delante, que es -Z; y = arriba) y `half` = medio grosor en cada
## punto (más fino en el filo). Caras planas, como el resto del low poly.
static func _slab(root: Node3D, pts: PackedVector2Array, half: PackedFloat32Array, c: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var tri := Geometry2D.triangulate_polygon(pts)
	var n := pts.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var v := func(i: int, side: float) -> Vector3:
		return Vector3(side * half[i], pts[i].y, -pts[i].x)
	for k in range(0, tri.size(), 3):
		var a := tri[k]
		var b := tri[k + 1]
		var d := tri[k + 2]
		# las dos caras con el giro contrario para que miren hacia fuera
		for side in [1.0, -1.0]:
			var q := [a, b, d] if side > 0.0 else [a, d, b]
			if Geometry2D.is_polygon_clockwise(pts):
				q.reverse()
			for i in q:
				st.add_vertex(v.call(i, side))
	var cw := Geometry2D.is_polygon_clockwise(pts)
	for i in n:
		var j := (i + 1) % n
		var quad := [v.call(i, 1.0), v.call(i, -1.0), v.call(j, -1.0), v.call(j, 1.0)]
		if cw:
			quad.reverse()
		for t in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(quad[t])
	st.generate_normals()
	return _p(root, st.commit(), c, pos)


## Contorno curvo de punta a punta (brazos de un pico): centro en arco y grosor que se afila en las puntas.
static func _crescent(span: float, drop: float, thick: float, y: float, steps := 9, one_side := false) -> PackedVector2Array:
	var up := PackedVector2Array()
	var lo := PackedVector2Array()
	for k in steps + 1:
		var s := -1.0 + 2.0 * float(k) / float(steps)
		if one_side:
			s = float(k) / float(steps) * 1.15 - 0.15
		var c := Vector2(s * span, y - drop * s * s)
		var w := thick * (1.0 - pow(absf(s), 1.6)) + thick * 0.08
		var nrm := Vector2(-2.0 * drop * s / span, 1.0).normalized()
		up.append(c + nrm * w)
		lo.append(c - nrm * w)
	lo.reverse()
	return up + lo


## Medio grosor para cada punto: `base` y más fino (`edge`) en los puntos cuya x pasa de `from` (el filo).
static func _halves(pts: PackedVector2Array, base: float, edge: float, from: float) -> PackedFloat32Array:
	var h := PackedFloat32Array()
	for p in pts:
		h.append(edge if p.x > from else base)
	return h


## Medio grosor que se afila hacia las puntas (|x| grande).
static func _taper(pts: PackedVector2Array, base: float, tip: float, span: float) -> PackedFloat32Array:
	var h := PackedFloat32Array()
	for p in pts:
		h.append(lerpf(base, tip, clampf(absf(p.x) / span, 0.0, 1.0)))
	return h


## Mango de madera con empuñadura y anillo de remate.
static func _haft(r: Node3D, length: float, wood: Color, grip: Color) -> void:
	_p(r, Builder.cyl(0.028, 0.034, length), wood, Vector3(0, length * 0.5 - 0.25, 0))
	_p(r, Builder.cyl(0.038, 0.038, 0.18), grip, Vector3(0, -0.14, 0))
	_p(r, Builder.cyl(0.04, 0.036, 0.04), grip.darkened(0.3), Vector3(0, -0.25, 0))
	for k in 3:
		_p(r, Builder.cyl(0.04, 0.04, 0.012), grip.darkened(0.35), Vector3(0, -0.2 + k * 0.06, 0))


## Ligadura de cuerda alrededor del mango (herramientas de piedra).
static func _lash(r: Node3D, y: float, n: int) -> void:
	for k in n:
		var m := _p(r, Builder.cyl(0.045, 0.045, 0.022), CORD.darkened(0.08 * float(k % 2)), Vector3(0, y + (float(k) - n / 2.0) * 0.03, 0))
		m.rotation_degrees = Vector3(0, 0, 12.0 * (1 if k % 2 == 0 else -1))


static func _tool(r: Node3D, id: String) -> void:
	match id:
		"hacha_piedra":
			_haft(r, 0.85, WOOD, LEATHER)
			var head := PackedVector2Array([Vector2(-0.05, 0.62), Vector2(0.02, 0.66), Vector2(0.12, 0.69), Vector2(0.2, 0.67),
				Vector2(0.23, 0.6), Vector2(0.22, 0.5), Vector2(0.17, 0.45), Vector2(0.07, 0.47), Vector2(-0.04, 0.52)])
			_slab(r, head, _halves(head, 0.05, 0.016, 0.16), STONE)
			_lash(r, 0.57, 5)
		"pico_piedra":
			_haft(r, 0.85, WOOD, LEATHER)
			var head := _crescent(0.27, 0.07, 0.05, 0.62, 8, true)
			_slab(r, head, _taper(head, 0.045, 0.012, 0.3), STONE)
			_lash(r, 0.6, 5)
		"hacha_hierro":
			_haft(r, 0.92, WOOD, LEATHER)
			# cabeza barbada: ojo, cuello estrecho y filo curvo que cae hacia abajo
			var head := PackedVector2Array([Vector2(-0.07, 0.7), Vector2(0.04, 0.71), Vector2(0.1, 0.69), Vector2(0.18, 0.74),
				Vector2(0.24, 0.73), Vector2(0.27, 0.66), Vector2(0.27, 0.56), Vector2(0.24, 0.47), Vector2(0.2, 0.44),
				Vector2(0.15, 0.5), Vector2(0.1, 0.59), Vector2(0.04, 0.6), Vector2(-0.07, 0.61)])
			_slab(r, head, _halves(head, 0.034, 0.006, 0.2), STEEL)
			var edge := PackedVector2Array([Vector2(0.24, 0.73), Vector2(0.27, 0.66), Vector2(0.27, 0.56), Vector2(0.24, 0.47),
				Vector2(0.2, 0.44), Vector2(0.215, 0.475), Vector2(0.245, 0.56), Vector2(0.245, 0.66), Vector2(0.22, 0.715)])
			_slab(r, edge, _halves(edge, 0.008, 0.008, 9.0), EDGE)
			_b(r, Vector3(0.08, 0.12, 0.1), STEEL_D, Vector3(0, 0.655, 0.01))
		"pico_hierro":
			_haft(r, 0.92, WOOD, LEATHER)
			var head := _crescent(0.34, 0.1, 0.04, 0.72)
			_slab(r, head, _taper(head, 0.032, 0.008, 0.34), STEEL)
			_b(r, Vector3(0.085, 0.13, 0.11), STEEL_D, Vector3(0, 0.71, 0))
			_p(r, Builder.cyl(0.03, 0.03, 0.03), STEEL_D, Vector3(0, 0.785, 0))
		"machete":
			_p(r, Builder.cyl(0.026, 0.03, 0.22), DARK, Vector3(0, -0.06, 0))
			for k in 2:
				_p(r, Builder.sphere(0.012), STEEL, Vector3(0.028, -0.12 + k * 0.1, 0))
			_b(r, Vector3(0.04, 0.025, 0.09), STEEL_D, Vector3(0, 0.06, 0))
			var blade := PackedVector2Array([Vector2(-0.025, 0.07), Vector2(0.03, 0.07), Vector2(0.045, 0.3), Vector2(0.06, 0.52),
				Vector2(0.065, 0.62), Vector2(0.05, 0.68), Vector2(0.01, 0.7), Vector2(-0.03, 0.66), Vector2(-0.025, 0.3)])
			_slab(r, blade, _halves(blade, 0.007, 0.0015, 0.02), STEEL)
			var edge := PackedVector2Array([Vector2(0.03, 0.09), Vector2(0.045, 0.3), Vector2(0.06, 0.52), Vector2(0.065, 0.62),
				Vector2(0.05, 0.68), Vector2(0.04, 0.665), Vector2(0.05, 0.6), Vector2(0.045, 0.5), Vector2(0.033, 0.3), Vector2(0.02, 0.09)])
			_slab(r, edge, _halves(edge, 0.0035, 0.0035, 9.0), EDGE)
		"lanza":
			_p(r, Builder.cyl(0.026, 0.03, 1.6), WOOD, Vector3(0, 0.5, 0))
			_lash(r, 1.27, 4)
			var tip := PackedVector2Array([Vector2(0, 1.25), Vector2(0.05, 1.33), Vector2(0.045, 1.42), Vector2(0, 1.56),
				Vector2(-0.045, 1.42), Vector2(-0.05, 1.33)])
			_slab(r, tip, _taper(tip, 0.02, 0.006, 0.05), Color("cfc29a"))


## Cilindro tumbado a lo largo de Z (cañones).
static func _tube(root: Node3D, r: float, length: float, c: Color, pos: Vector3) -> MeshInstance3D:
	return _p(root, Builder.cyl(r, r, length), c, pos, Vector3(90, 0, 0))


const BOW_TIP := Vector3(0, 0.65, 0.08)   # punta de arriba del arco (la de abajo, con -y)
const BOW_PULL := 0.42                    # lo que se echa atrás el culatín a tope (m)


## Arco: tensa la cuerda (d 0..1: el culatín va hacia el arquero, +Z) y enseña la flecha montada.
## `root` puede ser el arco o cualquier nodo que lo lleve dentro (la mano).
## Dónde queda el culatín de la cuerda (global) con el arco tensado d (0..1); null si no hay arco.
static func nock_global(root: Node, d: float):
	var a := root.find_child("CuerdaA", true, false) as Node3D
	if a == null or not a.is_inside_tree():
		return null
	return (a.get_parent() as Node3D).to_global(Vector3(0, 0, BOW_TIP.z + BOW_PULL * clampf(d, 0.0, 1.0)))


## Si se da `hand` (posición global de la mano que tensa), el culatín va hacia ella: así la cuerda llega
## siempre a la mano aunque la pose no cuadre al centímetro.
static func set_draw(root: Node, d: float, nocked: bool, hand = null) -> void:
	var a := root.find_child("CuerdaA", true, false) as Node3D
	var b := root.find_child("CuerdaB", true, false) as Node3D
	if a == null or b == null:
		return
	var rest := Vector3(0, 0, BOW_TIP.z)
	var nock := Vector3(0, 0, BOW_TIP.z + BOW_PULL * clampf(d, 0.0, 1.0))
	if hand is Vector3 and a.get_parent() is Node3D and (a.get_parent() as Node3D).is_inside_tree():
		var to: Vector3 = (a.get_parent() as Node3D).to_local(hand)
		if to.z > rest.z:   # solo si la mano está detrás del arco
			nock = rest.lerp(to, clampf(d, 0.0, 1.0))
	for k in 2:
		var seg: Node3D = a if k == 0 else b
		var tip := Vector3(0, BOW_TIP.y * (1.0 if k == 0 else -1.0), BOW_TIP.z)
		var v := tip - nock
		seg.position = (tip + nock) / 2.0
		seg.rotation = Vector3(atan2(v.z, v.y), 0, 0)
		seg.scale = Vector3(1, v.length(), 1)
	var arrow := root.find_child("Flecha", true, false) as Node3D
	if arrow:
		arrow.visible = nocked
		var dir := (Vector3(0.012, 0, 0) - nock).normalized()   # del culatín al puño del arco
		arrow.transform = Transform3D(Basis.looking_at(dir, Vector3.UP) if absf(dir.y) < 0.99 else Basis(), nock + Vector3(0.012, 0, 0))


## Dónde van los accesorios en cada arma: punta del cañón, raíl de arriba y cargador [pos, giro x].
const MOUNTS := {
	"pistola": {"muzzle": Vector3(0, 0.07, -0.16), "top": Vector3(0, 0.105, -0.07), "mag": [Vector3(0, -0.1, 0.012), -12.0]},
	"revolver": {"top": Vector3(0, 0.105, -0.08)},
	"subfusil": {"muzzle": Vector3(0, 0.06, -0.35), "top": Vector3(0, 0.095, -0.09), "mag": [Vector3(0, -0.15, -0.123), 8.0]},
	"fusil_asalto": {"muzzle": Vector3(0, 0.06, -0.69), "top": Vector3(0, 0.165, -0.12), "mag": [Vector3(0, -0.16, -0.155), 12.0]},
	"rifle_cerrojo": {"muzzle": Vector3(0, 0.07, -0.85)},   # ya lleva mira de serie
	"ballesta": {"top": Vector3(0, 0.125, -0.12)},
}


## Pone el silenciador, la mira y el cargador ampliado montados en el modelo (mano e icono).
static func add_mods(r: Node3D, id: String, mods: Dictionary) -> void:
	var m: Dictionary = MOUNTS.get(id, {})
	if mods.has("silenciador") and m.has("muzzle"):
		var mz: Vector3 = m["muzzle"]
		_tube(r, 0.022, 0.16, DARK, mz + Vector3(0, 0, -0.08)).name = "Silenciador"
		_tube(r, 0.024, 0.012, STEEL_D, mz + Vector3(0, 0, -0.005))
	if mods.has("mira") and m.has("top"):
		var tp: Vector3 = m["top"]
		var scope := _tube(r, 0.02, 0.17, DARK, tp + Vector3(0, 0.035, 0))
		scope.name = "Mira"
		_tube(r, 0.026, 0.04, DARK, tp + Vector3(0, 0.035, -0.095))
		_p(r, Builder.cyl(0.02, 0.02, 0.004), Color("3f7fb0"), tp + Vector3(0, 0.035, -0.117), Vector3(90, 0, 0))
		for dz in [-0.04, 0.04]:
			_b(r, Vector3(0.016, 0.03, 0.016), STEEL_D, tp + Vector3(0, 0.012, dz))
	if mods.has("cargador") and m.has("mag"):
		var mg: Array = m["mag"]
		_b(r, Vector3(0.028, 0.16, 0.042), DARK, mg[0], Vector3(float(mg[1]), 0, 0)).name = "Cargador"
		_b(r, Vector3(0.032, 0.02, 0.046), STEEL_D, (mg[0] as Vector3) + Basis(Vector3.RIGHT, deg_to_rad(float(mg[1]))) * Vector3(0, -0.085, 0), Vector3(float(mg[1]), 0, 0))


static func build(id: String) -> Node3D:
	var r := Node3D.new()
	if TOOLS.has(id):
		_tool(r, id)
		return r
	match id:
		"cuchillo_combate":
			_p(r, Builder.cyl(0.024, 0.028, 0.15), DARK, Vector3(0, 0.0, 0))
			for k in 3:
				_p(r, Builder.cyl(0.03, 0.03, 0.012), Color("3d4144"), Vector3(0, -0.05 + k * 0.045, 0))
			_b(r, Vector3(0.035, 0.022, 0.12), STEEL_D, Vector3(0, 0.085, 0))
			# hoja con punta de recorte (clip point) y filo claro
			var blade := PackedVector2Array([Vector2(-0.022, 0.095), Vector2(0.024, 0.095), Vector2(0.026, 0.25),
				Vector2(0.015, 0.33), Vector2(-0.004, 0.37), Vector2(-0.01, 0.31), Vector2(-0.022, 0.28)])
			_slab(r, blade, _halves(blade, 0.008, 0.002, 0.01), STEEL)
			var edge := PackedVector2Array([Vector2(0.024, 0.1), Vector2(0.026, 0.25), Vector2(0.015, 0.33), Vector2(-0.004, 0.37),
				Vector2(0.006, 0.32), Vector2(0.015, 0.25), Vector2(0.014, 0.1)])
			_slab(r, edge, _halves(edge, 0.004, 0.004, 9.0), EDGE)
		"maza_pinchos":
			_p(r, Builder.cyl(0.035, 0.035, 0.75), WOOD, Vector3(0, 0.2, 0))
			_p(r, Builder.cyl(0.045, 0.045, 0.14), LEATHER, Vector3(0, -0.12, 0))
			_p(r, Builder.sphere(0.11), STEEL_D, Vector3(0, 0.62, 0))
			for k in 8:
				var a := float(k) * TAU / 8.0
				var spike := _p(r, Builder.cyl(0.0, 0.03, 0.1), STEEL, Vector3(cos(a) * 0.12, 0.62 + (0.04 if k % 2 == 0 else -0.04), sin(a) * 0.12))
				spike.rotation = Vector3(0, -a, -PI / 2.0)   # punta hacia fuera
		"lanza_acero":
			_p(r, Builder.cyl(0.03, 0.03, 1.7), WOOD, Vector3(0, 0.55, 0))
			_p(r, Builder.cyl(0.04, 0.04, 0.1), LEATHER, Vector3(0, 0.0, 0))
			_p(r, Builder.cyl(0.033, 0.038, 0.1), STEEL_D, Vector3(0, 1.43, 0))
			var tip := PackedVector2Array([Vector2(0, 1.46), Vector2(0.06, 1.56), Vector2(0.055, 1.68), Vector2(0, 1.9),
				Vector2(-0.055, 1.68), Vector2(-0.06, 1.56)])
			_slab(r, tip, _taper(tip, 0.02, 0.003, 0.06), STEEL)
		"hacha_guerra":
			_p(r, Builder.cyl(0.032, 0.04, 0.95), WOOD_D, Vector3(0, 0.25, 0))
			_p(r, Builder.cyl(0.045, 0.045, 0.16), LEATHER, Vector3(0, -0.12, 0))
			_p(r, Builder.cyl(0.0, 0.035, 0.08), STEEL_D, Vector3(0, 0.76, 0))
			# hoja ancha de media luna y pico de atrás
			var head := PackedVector2Array([Vector2(-0.05, 0.74), Vector2(0.06, 0.73), Vector2(0.16, 0.82), Vector2(0.27, 0.86),
				Vector2(0.33, 0.78), Vector2(0.35, 0.66), Vector2(0.33, 0.54), Vector2(0.27, 0.46), Vector2(0.16, 0.5),
				Vector2(0.06, 0.59), Vector2(-0.05, 0.58)])
			_slab(r, head, _halves(head, 0.036, 0.006, 0.26), STEEL)
			var edge := PackedVector2Array([Vector2(0.27, 0.86), Vector2(0.33, 0.78), Vector2(0.35, 0.66), Vector2(0.33, 0.54),
				Vector2(0.27, 0.46), Vector2(0.3, 0.535), Vector2(0.318, 0.66), Vector2(0.3, 0.775)])
			_slab(r, edge, _halves(edge, 0.008, 0.008, 9.0), EDGE)
			var spike := PackedVector2Array([Vector2(-0.04, 0.7), Vector2(-0.2, 0.64), Vector2(-0.04, 0.61)])
			_slab(r, spike, _taper(spike, 0.03, 0.005, 0.2), STEEL_D)
			_b(r, Vector3(0.085, 0.18, 0.1), STEEL_D, Vector3(0, 0.66, 0.0))
		"espada":
			_p(r, Builder.cyl(0.026, 0.03, 0.2), LEATHER, Vector3(0, 0.0, 0))
			_p(r, Builder.sphere(0.04), STEEL_D, Vector3(0, -0.12, 0))
			_b(r, Vector3(0.05, 0.035, 0.24), STEEL_D, Vector3(0, 0.12, 0))
			var blade := PackedVector2Array([Vector2(-0.032, 0.14), Vector2(0.032, 0.14), Vector2(0.026, 0.9),
				Vector2(0, 1.06), Vector2(-0.026, 0.9)])
			var half := PackedFloat32Array([0.006, 0.006, 0.005, 0.002, 0.005])
			_slab(r, blade, half, STEEL)
			var ridge := PackedVector2Array([Vector2(-0.006, 0.15), Vector2(0.006, 0.15), Vector2(0.005, 0.92), Vector2(0, 0.98), Vector2(-0.005, 0.92)])
			_slab(r, ridge, PackedFloat32Array([0.009, 0.009, 0.008, 0.004, 0.008]), EDGE)
		"arco_recurvo", "arco_compuesto":
			var comp := id == "arco_compuesto"
			var limb := DARK if comp else WOOD
			_b(r, Vector3(0.05, 0.22, 0.06), LEATHER if not comp else STEEL_D, Vector3(0, 0, 0))
			for sgn in [1.0, -1.0]:
				# pala: del puño hacia atrás (hacia el arquero) y la punta curvada hacia delante
				_b(r, Vector3(0.035, 0.42, 0.05), limb, Vector3(0, sgn * 0.305, 0.06), Vector3(sgn * 17.0, 0, 0))
				_b(r, Vector3(0.03, 0.16, 0.045), limb, Vector3(0, sgn * 0.57, 0.1), Vector3(sgn * -23.0, 0, 0))
				if comp:
					_p(r, Builder.cyl(0.045, 0.045, 0.03), STEEL, Vector3(0, sgn * 0.5, 0.12), Vector3(0, 0, 90))
			# cuerda en dos tramos (de cada punta al culatín) y la flecha montada: set_draw() los mueve al tensar
			for nm in ["CuerdaA", "CuerdaB"]:
				var seg := _b(r, Vector3(0.008, 1.0, 0.008), Color("e8e0c8"), Vector3.ZERO)
				seg.name = nm
			var arrow := Node3D.new()
			arrow.name = "Flecha"
			arrow.visible = false
			r.add_child(arrow)
			_b(arrow, Vector3(0.012, 0.012, 0.74), Color("8a6a40"), Vector3(0.0, 0, -0.37))
			_p(arrow, Builder.cyl(0.0, 0.022, 0.07), STEEL, Vector3(0, 0, -0.77), Vector3(-90, 0, 0))
			for k in 3:
				var fl := _b(arrow, Vector3(0.004, 0.035, 0.09), Color("c43a2e") if k == 0 else Color("e8e0c8"), Vector3(0, 0.018, -0.06))
				fl.rotation = Vector3(0, 0, k * TAU / 3.0)
				fl.position = Basis(Vector3.BACK, k * TAU / 3.0) * Vector3(0, 0.018, 0) + Vector3(0, 0, -0.06)
			set_draw(r, 0.0, false)
		"ballesta":
			var stock := PackedVector2Array([Vector2(-0.2, 0.06), Vector2(0.5, 0.06), Vector2(0.52, 0.03), Vector2(0.5, 0.0),
				Vector2(0.08, -0.01), Vector2(0.045, -0.13), Vector2(-0.015, -0.13), Vector2(-0.01, -0.03), Vector2(-0.12, -0.03),
				Vector2(-0.21, -0.075), Vector2(-0.24, -0.07), Vector2(-0.23, 0.04)])
			_slab(r, stock, _halves(stock, 0.028, 0.028, 9.0), WOOD)
			_b(r, Vector3(0.03, 0.012, 0.62), WOOD_D, Vector3(0, 0.066, -0.2))   # canal del virote
			_b(r, Vector3(0.05, 0.05, 0.06), DARK, Vector3(0, 0.07, 0.03))     # nuez
			var lever := PackedVector2Array([Vector2(0.06, 0.0), Vector2(0.075, 0.0), Vector2(0.06, -0.06), Vector2(0.05, -0.06)])
			_slab(r, lever, _halves(lever, 0.006, 0.006, 9.0), STEEL)
			_b(r, Vector3(0.08, 0.06, 0.06), DARK, Vector3(0, 0.05, -0.45))    # cabeza donde va el arco
			for sgn in [1.0, -1.0]:
				_b(r, Vector3(0.2, 0.035, 0.04), DARK, Vector3(sgn * 0.13, 0.05, -0.44), Vector3(0, -sgn * 8.0, 0))
				_b(r, Vector3(0.16, 0.028, 0.035), DARK, Vector3(sgn * 0.3, 0.05, -0.41), Vector3(0, -sgn * 22.0, 0))
				_p(r, Builder.sphere(0.014), STEEL, Vector3(sgn * 0.37, 0.05, -0.38))
			_p(r, Builder.cyl(0.003, 0.003, 0.74), Color("e8e0c8"), Vector3(0, 0.07, -0.38), Vector3(0, 0, 90))
			var stirrup := PackedVector2Array([Vector2(0.46, 0.08), Vector2(0.58, 0.09), Vector2(0.6, 0.0), Vector2(0.58, -0.08),
				Vector2(0.46, -0.07), Vector2(0.48, -0.05), Vector2(0.565, -0.055), Vector2(0.575, 0.0), Vector2(0.565, 0.065), Vector2(0.48, 0.06)])
			_slab(r, stirrup, _halves(stirrup, 0.005, 0.005, 9.0), STEEL_D)
			_b(r, Vector3(0.012, 0.012, 0.42), Color("6b4a2b"), Vector3(0, 0.08, -0.38))
		"pistola":
			# perfiles de lado (x = hacia delante): empuñadura inclinada, corredera y guardamonte de verdad
			var grip := PackedVector2Array([Vector2(-0.038, 0.046), Vector2(0.026, 0.046), Vector2(0.014, -0.082),
				Vector2(0.004, -0.09), Vector2(-0.05, -0.09), Vector2(-0.058, -0.075), Vector2(-0.046, 0.0)])
			_slab(r, grip, _halves(grip, 0.017, 0.017, 9.0), DARK)
			var cachas := PackedVector2Array([Vector2(-0.032, 0.03), Vector2(0.014, 0.03), Vector2(0.004, -0.072),
				Vector2(-0.045, -0.072), Vector2(-0.04, 0.0)])
			_slab(r, cachas, _halves(cachas, 0.0195, 0.0195, 9.0), Color("3f3a36"))
			var frame := PackedVector2Array([Vector2(-0.035, 0.052), Vector2(0.16, 0.052), Vector2(0.16, 0.032),
				Vector2(0.09, 0.03), Vector2(0.03, 0.03), Vector2(0.02, 0.04), Vector2(-0.035, 0.04)])
			_slab(r, frame, _halves(frame, 0.016, 0.016, 9.0), DARK)
			var slide := PackedVector2Array([Vector2(-0.042, 0.05), Vector2(0.168, 0.05), Vector2(0.168, 0.083),
				Vector2(0.158, 0.092), Vector2(-0.032, 0.092), Vector2(-0.042, 0.084)])
			_slab(r, slide, _halves(slide, 0.019, 0.019, 9.0), STEEL_D)
			var guard := PackedVector2Array([Vector2(0.02, 0.032), Vector2(0.03, 0.032), Vector2(0.032, 0.012),
				Vector2(0.07, 0.01), Vector2(0.078, 0.032), Vector2(0.09, 0.032), Vector2(0.08, 0.0), Vector2(0.024, 0.0)])
			_slab(r, guard, _halves(guard, 0.007, 0.007, 9.0), DARK)
			var trig := PackedVector2Array([Vector2(0.042, 0.031), Vector2(0.052, 0.031), Vector2(0.047, 0.014), Vector2(0.04, 0.016)])
			_slab(r, trig, _halves(trig, 0.004, 0.004, 9.0), STEEL)
			for k in 5:   # estrías de la corredera
				_b(r, Vector3(0.04, 0.03, 0.004), DARK, Vector3(0, 0.071, 0.025 - k * 0.009))
			_b(r, Vector3(0.042, 0.012, 0.004), DARK, Vector3(0, 0.067, -0.168))   # boca
			_b(r, Vector3(0.008, 0.012, 0.01), DARK, Vector3(0, 0.097, -0.15))   # punto de mira
			_b(r, Vector3(0.03, 0.012, 0.01), DARK, Vector3(0, 0.097, 0.03))
			_b(r, Vector3(0.012, 0.022, 0.012), DARK, Vector3(0, 0.07, 0.045))   # martillo
		"revolver":
			_b(r, Vector3(0.012, 0.012, 0.055), STEEL_D, Vector3(0, 0.0, -0.035))   # guardamonte
			_b(r, Vector3(0.006, 0.03, 0.008), STEEL, Vector3(0, 0.02, -0.03))
			_b(r, Vector3(0.012, 0.03, 0.025), STEEL_D, Vector3(0, 0.1, 0.035), Vector3(-30, 0, 0))   # martillo
			_b(r, Vector3(0.008, 0.014, 0.01), STEEL_D, Vector3(0, 0.094, -0.24))
			_b(r, Vector3(0.035, 0.11, 0.05), WOOD, Vector3(0, -0.02, 0.01), Vector3(-15, 0, 0))
			_p(r, Builder.cyl(0.035, 0.035, 0.06), STEEL_D, Vector3(0, 0.06, -0.04), Vector3(90, 0, 0))
			_tube(r, 0.014, 0.18, STEEL, Vector3(0, 0.075, -0.16))
			_b(r, Vector3(0.03, 0.03, 0.1), STEEL_D, Vector3(0, 0.07, 0.0))
		"escopeta_recortada":
			_b(r, Vector3(0.05, 0.1, 0.16), WOOD, Vector3(0, -0.03, 0.07), Vector3(-15, 0, 0))
			_b(r, Vector3(0.06, 0.06, 0.12), STEEL_D, Vector3(0, 0.04, -0.05))
			for sx in [-0.017, 0.017]:
				_tube(r, 0.018, 0.34, DARK, Vector3(sx, 0.05, -0.27))
			_b(r, Vector3(0.05, 0.04, 0.2), WOOD_D, Vector3(0, 0.01, -0.2))
		"escopeta":
			_b(r, Vector3(0.05, 0.1, 0.32), WOOD, Vector3(0, -0.02, 0.2), Vector3(-6, 0, 0))
			_b(r, Vector3(0.055, 0.07, 0.2), DARK, Vector3(0, 0.04, -0.06))
			_tube(r, 0.018, 0.62, STEEL_D, Vector3(0, 0.07, -0.47))
			_tube(r, 0.02, 0.5, DARK, Vector3(0, 0.035, -0.4))
			_b(r, Vector3(0.06, 0.05, 0.14), WOOD_D, Vector3(0, 0.035, -0.32))
		"subfusil":
			_b(r, Vector3(0.035, 0.1, 0.045), DARK, Vector3(0, -0.04, 0.0), Vector3(-10, 0, 0))
			_b(r, Vector3(0.05, 0.07, 0.3), DARK, Vector3(0, 0.05, -0.08))
			_b(r, Vector3(0.03, 0.16, 0.035), STEEL_D, Vector3(0, -0.06, -0.12), Vector3(8, 0, 0))
			_tube(r, 0.012, 0.12, STEEL_D, Vector3(0, 0.06, -0.29))
			_b(r, Vector3(0.02, 0.02, 0.2), STEEL_D, Vector3(0, 0.03, 0.18))
		"fusil_asalto":
			_b(r, Vector3(0.04, 0.11, 0.05), DARK, Vector3(0, -0.04, 0.0), Vector3(-15, 0, 0))
			_b(r, Vector3(0.05, 0.08, 0.36), DARK, Vector3(0, 0.05, -0.1))
			_b(r, Vector3(0.05, 0.1, 0.26), TAN, Vector3(0, 0.03, 0.27))
			_b(r, Vector3(0.035, 0.17, 0.06), TAN, Vector3(0, -0.07, -0.14), Vector3(12, 0, 0))
			_b(r, Vector3(0.055, 0.07, 0.22), OLIVE, Vector3(0, 0.05, -0.38))
			_tube(r, 0.012, 0.22, STEEL_D, Vector3(0, 0.06, -0.58))
			_b(r, Vector3(0.025, 0.04, 0.12), DARK, Vector3(0, 0.11, -0.05))
		"rifle_cerrojo":
			_b(r, Vector3(0.05, 0.1, 0.42), WOOD, Vector3(0, -0.01, 0.12), Vector3(-6, 0, 0))
			_b(r, Vector3(0.05, 0.06, 0.4), WOOD, Vector3(0, 0.02, -0.3))
			_b(r, Vector3(0.045, 0.05, 0.22), STEEL_D, Vector3(0, 0.06, -0.06))
			_tube(r, 0.013, 0.6, DARK, Vector3(0, 0.07, -0.55))
			_tube(r, 0.025, 0.26, DARK, Vector3(0, 0.13, -0.08))
			_p(r, Builder.cyl(0.012, 0.012, 0.06), STEEL, Vector3(0.05, 0.07, 0.0), Vector3(0, 0, 90))
	return r
