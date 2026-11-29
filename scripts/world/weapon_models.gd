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
			_p(r, Builder.cyl(0.004, 0.004, 1.3), Color("e8e0c8"), Vector3(0, 0, 0.08))
		"ballesta":
			_b(r, Vector3(0.06, 0.08, 0.7), WOOD, Vector3(0, 0.02, -0.15))
			_b(r, Vector3(0.05, 0.14, 0.05), WOOD_D, Vector3(0, -0.07, 0.0))
			_b(r, Vector3(0.7, 0.03, 0.05), DARK, Vector3(0, 0.05, -0.45))
			_p(r, Builder.cyl(0.003, 0.003, 0.62), Color("e8e0c8"), Vector3(0, 0.07, -0.3), Vector3(0, 0, 90))
			_b(r, Vector3(0.012, 0.012, 0.42), Color("6b4a2b"), Vector3(0, 0.08, -0.38))
		"pistola":
			_b(r, Vector3(0.035, 0.12, 0.05), DARK, Vector3(0, -0.02, 0.0), Vector3(-12, 0, 0))
			_b(r, Vector3(0.04, 0.045, 0.2), STEEL_D, Vector3(0, 0.07, -0.06))
			_b(r, Vector3(0.03, 0.03, 0.04), DARK, Vector3(0, 0.02, -0.03))
		"revolver":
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
