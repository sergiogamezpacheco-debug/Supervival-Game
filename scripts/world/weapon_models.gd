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
const RANGED := ["arco_recurvo", "arco_compuesto", "ballesta", "pistola", "revolver", "escopeta_recortada",
	"escopeta", "subfusil", "fusil_asalto", "rifle_cerrojo"]


static func has(id: String) -> bool:
	return MELEE.has(id) or RANGED.has(id)


static func is_ranged(id: String) -> bool:
	return RANGED.has(id)


static func _p(root: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := Builder.part(mesh, c, pos)
	m.rotation_degrees = rot
	root.add_child(m)
	return m


static func _b(root: Node3D, size: Vector3, c: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	return _p(root, Builder.box(size), c, pos, rot)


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
	match id:
		"cuchillo_combate":
			_b(r, Vector3(0.05, 0.16, 0.035), DARK, Vector3(0, 0.0, 0))
			_b(r, Vector3(0.12, 0.025, 0.05), STEEL_D, Vector3(0, 0.09, 0))
			_b(r, Vector3(0.045, 0.24, 0.012), STEEL, Vector3(0.005, 0.22, 0))
			_p(r, Builder.cyl(0.0, 0.03, 0.06), STEEL, Vector3(0.005, 0.37, 0), Vector3(0, 0, 0))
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
			_p(r, Builder.cyl(0.035, 0.035, 0.08), STEEL_D, Vector3(0, 1.42, 0))
			_b(r, Vector3(0.09, 0.32, 0.02), STEEL, Vector3(0, 1.62, 0))
			_p(r, Builder.cyl(0.0, 0.045, 0.12), STEEL, Vector3(0, 1.84, 0))
		"hacha_guerra":
			_p(r, Builder.cyl(0.035, 0.04, 0.95), WOOD_D, Vector3(0, 0.25, 0))
			_p(r, Builder.cyl(0.045, 0.045, 0.16), LEATHER, Vector3(0, -0.12, 0))
			_b(r, Vector3(0.1, 0.16, 0.08), STEEL_D, Vector3(0, 0.66, 0))
			_b(r, Vector3(0.05, 0.34, 0.26), STEEL, Vector3(0, 0.66, -0.17))
			_b(r, Vector3(0.052, 0.4, 0.04), Color("e3e8ea"), Vector3(0, 0.66, -0.31))
			_b(r, Vector3(0.05, 0.1, 0.12), STEEL_D, Vector3(0, 0.66, 0.1))
		"espada":
			_p(r, Builder.cyl(0.03, 0.03, 0.2), LEATHER, Vector3(0, 0.0, 0))
			_p(r, Builder.sphere(0.04), STEEL_D, Vector3(0, -0.12, 0))
			_b(r, Vector3(0.22, 0.035, 0.05), STEEL_D, Vector3(0, 0.12, 0))
			_b(r, Vector3(0.06, 0.82, 0.014), STEEL, Vector3(0, 0.55, 0))
			_b(r, Vector3(0.014, 0.8, 0.016), Color("e7ecee"), Vector3(0, 0.55, 0))
			_p(r, Builder.cyl(0.0, 0.032, 0.1), STEEL, Vector3(0, 1.01, 0))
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
			_b(r, Vector3(0.06, 0.08, 0.7), WOOD, Vector3(0, 0.02, -0.15))
			_b(r, Vector3(0.05, 0.14, 0.05), WOOD_D, Vector3(0, -0.07, 0.0))
			_b(r, Vector3(0.7, 0.03, 0.05), DARK, Vector3(0, 0.05, -0.45))
			_p(r, Builder.cyl(0.003, 0.003, 0.62), Color("e8e0c8"), Vector3(0, 0.07, -0.3), Vector3(0, 0, 90))
			_b(r, Vector3(0.012, 0.012, 0.42), Color("6b4a2b"), Vector3(0, 0.08, -0.38))
		"pistola":
			_b(r, Vector3(0.035, 0.12, 0.05), DARK, Vector3(0, -0.02, 0.0), Vector3(-12, 0, 0))
			_b(r, Vector3(0.037, 0.08, 0.035), Color("3f3a36"), Vector3(0, -0.025, 0.003), Vector3(-12, 0, 0))   # cachas
			_b(r, Vector3(0.04, 0.045, 0.2), STEEL_D, Vector3(0, 0.07, -0.06))
			_b(r, Vector3(0.036, 0.02, 0.19), DARK, Vector3(0, 0.04, -0.06))    # armazón
			for k in 4:   # estrías de la corredera
				_b(r, Vector3(0.042, 0.035, 0.005), DARK, Vector3(0, 0.07, 0.0 + k * 0.009))
			_b(r, Vector3(0.008, 0.012, 0.01), DARK, Vector3(0, 0.097, -0.15))   # punto de mira
			_b(r, Vector3(0.03, 0.012, 0.01), DARK, Vector3(0, 0.097, 0.03))
			_b(r, Vector3(0.012, 0.012, 0.06), DARK, Vector3(0, 0.0, -0.045))    # guardamonte
			_b(r, Vector3(0.012, 0.035, 0.012), DARK, Vector3(0, 0.015, -0.075))
			_b(r, Vector3(0.006, 0.03, 0.008), STEEL, Vector3(0, 0.022, -0.035))  # gatillo
			_b(r, Vector3(0.03, 0.03, 0.04), DARK, Vector3(0, 0.02, -0.03))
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
