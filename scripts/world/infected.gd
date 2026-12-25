class_name Infected
## Infectados hechos con el mismo cuerpo que el superviviente (CuerpoC): los comunes con la complexión delgada y
## los grandes con la musculada; ropa teñida y con jirones, sangre, tamaño, postura y añadidos (placas, púas, llagas).

const BLOOD := Color("5e1410")
const PUS := Color("d9b43a")
const PUS2 := Color("d0662e")
const BONE := Color("e6dcc2")
const METAL := Color("6c737a")

# cuerpo (complexión y lo que piden CuerpoC.infect() e infected_material()), look, físico, ropa, tinte de la ropa,
# escala y altura (para la barra de vida)
const KINDS := {
	"infectado": {"body": {"build": "delgado", "torn": 0.5},
		"look": {"sex": "m", "hair": 1, "hair_color": 0, "eyes": 4, "mouth": 4, "skin_color": Color("8a9a78")}, "phys": {"fuerza": 0.15}, "outfit": {"torso": "camiseta", "piernas": "pantalon_tela"}},
	"acorazado": {"body": {"build": "musculado", "torn": 0.45, "wounds": 1.0, "relief": 0.9, "bald": true},
		"look": {"sex": "m", "hair": 0, "eyes": 2, "mouth": 2, "skin_color": Color("8b97a0")}, "phys": {"fuerza": 1.0}, "outfit": {"piernas": "pantalon_cargo"}, "scale": Vector3(1.18, 1.1, 1.25), "top": 2.2},
	"corredora": {"body": {"build": "delgado", "torn": 0.65},
		"look": {"sex": "f", "hair": 2, "hair_color": 0, "eyes": 3, "mouth": 3, "skin_color": Color("a9ad9a")}, "phys": {}, "outfit": {"torso": "camiseta", "piernas": "pantalon_tela", "pies": "zapatillas"}, "top": 1.75},
	# Capataz infectado: jefe de la mina; corpulento, casco blanco, chaleco naranja y botas altas
	"capataz": {"body": {"build": "musculado", "torn": 0.25},
		"look": {"sex": "m", "hair": 0, "hair_color": 0, "eyes": 2, "mouth": 4, "skin_color": Color("8a8c70")}, "phys": {"fuerza": 1.0},
		"outfit": {"cabeza": "casco_obra", "torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
		"tint": {"casco_obra": Color("e8e4d8"), "chaleco": Color("d96a1e"), "pantalon_cargo": Color("3c4250"), "botas": Color("2a241e"), "guantes": Color("5a3e26")},
		"scale": Vector3(1.28, 1.2, 1.28), "top": 2.4},
	"minero": {"body": {"build": "delgado", "torn": 0.35},
		"look": {"sex": "m", "hair": 4, "hair_color": 0, "eyes": 4, "mouth": 4, "skin_color": Color("93957a")}, "phys": {"fuerza": 0.4}, "outfit": {"cabeza": "casco_obra", "torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas"}},
	# Gritona: melena canosa, camiseta verde, vaqueros claros y zapatillas rosas
	"gritona": {"body": {"build": "delgado", "torn": 0.4, "eye": Color("efeadb")},
		"look": {"sex": "f", "hair": 2, "hair_color": 4, "eyes": 2, "mouth": 2, "skin_color": Color("c9c1c6")}, "phys": {}, "outfit": {"torso": "camiseta", "piernas": "pantalon_tela", "pies": "zapatillas"},
		"tint": {"camiseta": Color("5f8a3a"), "pantalon_tela": Color("c4b48e"), "zapatillas": Color("d9a3ad")}, "top": 1.8},
	# Acechador: piel parda, flaco, púas de hueso en el lomo y garras
	"acechador": {"body": {"build": "delgado", "torn": 0.95, "wounds": 0.8, "relief": 0.9, "bald": true, "eye": Color("e8c34a")},
		"look": {"sex": "m", "hair": 0, "hair_color": 0, "eyes": 3, "mouth": 3, "skin_color": Color("6b4a3a")}, "phys": {}, "outfit": {"piernas": "pantalon_tela"},
		"tint": {"pantalon_tela": Color("4e3527")}, "top": 1.3},
	# Purulento: vigilante obeso con uniforme beige, insignia y pústulas en la tripa
	"purulento": {"body": {"build": "normal", "torn": 0.3, "belly": 0.17},
		"look": {"sex": "m", "hair": 1, "hair_color": 1, "eyes": 4, "mouth": 2, "skin_color": Color("9fae6c")}, "phys": {"fuerza": 0.5}, "outfit": {"torso": "camiseta", "piernas": "pantalon_tela", "pies": "botas"},
		"tint": {"camiseta": Color("cfc39c"), "pantalon_tela": Color("5c4834"), "botas": Color("3a2e24")}, "scale": Vector3(1.12, 1.0, 1.12), "top": 2.05},
	# Blindado: casco amarillo, ropa gris y placas de chatarra atadas con correas
	"blindado": {"body": {"build": "normal", "torn": 0.2},
		"look": {"sex": "m", "hair": 1, "hair_color": 0, "eyes": 4, "mouth": 4, "skin_color": Color("85988a")}, "phys": {"fuerza": 0.6}, "outfit": {"cabeza": "casco_obra", "torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
		"tint": {"chaqueta_piel": Color("5f666e"), "pantalon_cargo": Color("575d64"), "botas": Color("33302c"), "guantes": Color("3a3d40")}},
	# Soldado infectado: uniforme de camuflaje oliva, casco y chaleco militar
	"soldado": {"body": {"build": "delgado", "torn": 0.25},
		"look": {"sex": "m", "hair": 0, "hair_color": 0, "eyes": 4, "mouth": 4, "skin_color": Color("8e9a7e")}, "phys": {"fuerza": 0.5},
		"outfit": {"cabeza": "casco_obra", "torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
		"tint": {"casco_obra": Color("4b5a3a"), "chaleco": Color("5a6545"), "pantalon_cargo": Color("4f5a3c"), "botas": Color("2e2a24"), "guantes": Color("2e2a24")}},
	# Sargento infectado: el jefe de la base, grande, con uniforme negro, casco y blindaje de antidisturbios
	"sargento": {"body": {"build": "musculado", "torn": 0.15},
		"look": {"sex": "m", "hair": 0, "hair_color": 0, "eyes": 2, "mouth": 4, "skin_color": Color("7f8c73")}, "phys": {"fuerza": 1.0},
		"outfit": {"cabeza": "casco_obra", "torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
		"tint": {"casco_obra": Color("2b2f2a"), "chaleco": Color("33382f"), "pantalon_cargo": Color("3a3f33"), "botas": Color("1f1c18"), "guantes": Color("1f1c18")},
		"scale": Vector3(1.32, 1.24, 1.32), "top": 2.45},
	# Penal de Sierra Quebrada: el antidisturbios (uniforme negro, casco, peto y escudo), la Reclusa (flaca, naranja) y el Recluso 1
	"antidisturbios": {"body": {"build": "musculado", "torn": 0.1},
		"look": {"sex": "m", "hair": 0, "hair_color": 0, "eyes": 2, "mouth": 4, "skin_color": Color("7d8a72")}, "phys": {"fuerza": 1.0},
		"outfit": {"cabeza": "casco_obra", "torso": "chaleco", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
		"tint": {"casco_obra": Color("1d2023"), "chaleco": Color("23282c"), "pantalon_cargo": Color("2a2e31"), "botas": Color("151412"), "guantes": Color("151412")},
		"scale": Vector3(1.3, 1.22, 1.3), "top": 2.4},
	"reclusa": {"body": {"build": "delgado", "torn": 0.55, "blood": 0.5, "wounds": 0.6, "eye": Color("f0e08a")},
		"look": {"sex": "f", "hair": 2, "hair_color": 0, "eyes": 3, "mouth": 3, "skin_color": Color("a3a894")}, "phys": {},
		"outfit": {"torso": "camiseta", "piernas": "pantalon_tela"}, "tint": {"camiseta": Color("d9702a"), "pantalon_tela": Color("c4642a")},
		"scale": Vector3(1.0, 1.08, 1.0), "top": 1.9},
	"recluso_1": {"body": {"build": "musculado", "torn": 0.7, "blood": 0.5, "wounds": 1.0, "relief": 1.0, "bald": true},
		"look": {"sex": "m", "hair": 0, "hair_color": 0, "eyes": 2, "mouth": 4, "skin_color": Color("8a927c")}, "phys": {"fuerza": 1.0},
		"outfit": {"piernas": "pantalon_tela"}, "tint": {"pantalon_tela": Color("d06a28")},
		"scale": Vector3(1.6, 1.45, 1.6), "top": 2.9},
	# Ahogado: hinchado, piel verdosa y empapada, ropa de faena rota y oscura
	"ahogado": {"body": {"build": "normal", "torn": 0.5, "belly": 0.06, "blood": 0.35, "wet": 1.0},
		"look": {"sex": "m", "hair": 1, "hair_color": 0, "eyes": 4, "mouth": 2, "skin_color": Color("6f8a74")}, "phys": {"fuerza": 0.3},
		"outfit": {"torso": "camiseta", "piernas": "pantalon_tela", "pies": "botas"},
		"tint": {"camiseta": Color("3d4a44"), "pantalon_tela": Color("394450"), "botas": Color("2a2a24")}, "scale": Vector3(1.15, 1.0, 1.15), "top": 2.0},
	# Capitán ahogado: el del barco del Puerto; enorme, con gorra y chaquetón de capitán empapados
	"capitan_ahogado": {"body": {"build": "musculado", "torn": 0.2, "belly": 0.05, "blood": 0.4, "wet": 1.0},
		"look": {"sex": "m", "hair": 1, "hair_color": 3, "eyes": 4, "mouth": 4, "skin_color": Color("63806c")}, "phys": {"fuerza": 1.0},
		"outfit": {"cabeza": "gorra", "torso": "chaqueta_piel", "piernas": "pantalon_tela", "pies": "botas"},
		"tint": {"gorra": Color("1f2a3a"), "chaqueta_piel": Color("24324a"), "pantalon_tela": Color("2a3038"), "botas": Color("1d1a16")},
		"scale": Vector3(1.4, 1.3, 1.4), "top": 2.55},
	# Mutante de la Central: flaco, calvo, piel verde amarillenta con llagas que brillan y pantalón hecho jirones
	"mutante": {"body": {"build": "delgado", "torn": 0.85, "blood": 0.5, "wounds": 1.0, "relief": 0.9, "bald": true, "eye": Color("b8f07a")},
		"look": {"sex": "m", "hair": 0, "hair_color": 0, "eyes": 3, "mouth": 3, "skin_color": Color("93a37e")}, "phys": {"fuerza": 0.3},
		"outfit": {"piernas": "pantalon_tela"}, "tint": {"pantalon_tela": Color("4e4a3a")}, "scale": Vector3(1.0, 1.06, 1.0), "top": 2.0},
	# Mutante alfa: enorme, encorvado, con placas de hueso en los hombros y el lomo lleno de llagas
	"mutante_alfa": {"body": {"build": "musculado", "torn": 0.8, "blood": 0.6, "wounds": 1.0, "relief": 1.0, "bald": true, "eye": Color("b8f07a")},
		"look": {"sex": "m", "hair": 0, "hair_color": 0, "eyes": 2, "mouth": 4, "skin_color": Color("7f8a6a")}, "phys": {"fuerza": 1.0},
		"outfit": {"piernas": "pantalon_cargo"}, "tint": {"pantalon_cargo": Color("3a3a2e")}, "scale": Vector3(1.65, 1.5, 1.65), "top": 3.0},
	# Trepador: muy flaco y alto, calvo, brazos largos, harapos; piel grisácea
	"trepador": {"body": {"build": "delgado", "torn": 0.95, "blood": 0.45, "rot": 0.6, "wounds": 0.7, "bald": true, "eye": Color("e8e0a0")},
		"look": {"sex": "m", "hair": 0, "hair_color": 0, "eyes": 3, "mouth": 3, "skin_color": Color("9a9a8c")}, "phys": {"fuerza": 0.0},
		"outfit": {"piernas": "pantalon_tela"}, "tint": {"pantalon_tela": Color("3e3a34")}, "scale": Vector3(0.92, 1.12, 0.92), "top": 2.15},
	# Guardián del reactor: mole con la piel encendida por la radiación, placas de hueso y llagas por todo el cuerpo
	"guardian_reactor": {"body": {"build": "musculado", "torn": 1.0, "blood": 0.3, "wounds": 1.0, "relief": 1.0, "bald": true, "eye": Color("d8ff9a")},
		"look": {"sex": "m", "hair": 0, "hair_color": 0, "eyes": 2, "mouth": 4, "skin_color": Color("9fc48a")}, "phys": {"fuerza": 1.0},
		"outfit": {"piernas": "pantalon_cargo"}, "tint": {"pantalon_cargo": Color("2e3a2a")}, "scale": Vector3(1.85, 1.62, 1.85), "top": 3.3},
	# Coloso: gigante azulado sin camisa, hombreras de chapa y cicatrices
	"coloso": {"body": {"build": "musculado", "torn": 0.5, "wounds": 1.0, "relief": 1.0, "bald": true},
		"look": {"sex": "m", "hair": 0, "hair_color": 1, "eyes": 2, "mouth": 4, "skin_color": Color("7e8fa8")}, "phys": {"fuerza": 1.0}, "outfit": {"piernas": "pantalon_cargo", "pies": "botas"},
		"tint": {"pantalon_cargo": Color("9a8a5e"), "botas": Color("4a3a2c")}, "scale": Vector3(1.95, 1.62, 1.95), "top": 3.2},
}


static func has(kind: String) -> bool:
	return KINDS.has(kind)


static func top(kind: String) -> float:
	return float(KINDS[kind].get("top", 1.95))


static func build(kind: String) -> CharacterModel:
	var k: Dictionary = KINDS[kind]
	var c := CharacterModel.new(k["look"], k.get("phys", {}), k.get("outfit", {}))
	c.infected = k["body"]
	c.tint = k.get("tint", {})
	c.scale = k.get("scale", Vector3.ONE)
	c.set_meta("kind", kind)
	return c


static var _glow_mat: StandardMaterial3D


## Llaga radiactiva: un bulto verde que brilla (mutantes de la Central).
static func _glow(parent: Node3D, pos: Vector3, r: float) -> void:
	if _glow_mat == null:
		_glow_mat = StandardMaterial3D.new()
		_glow_mat.albedo_color = Color("8cff5a")
		_glow_mat.emission_enabled = true
		_glow_mat.emission = Color("6fe04a")
		_glow_mat.emission_energy_multiplier = 1.4
	var w := MeshInstance3D.new()
	w.mesh = Nature.blob(31, 0.2, 8, 5, false)
	w.material_override = _glow_mat
	w.position = pos
	w.scale = Vector3(r, r * 0.8, r * 0.5)
	parent.add_child(w)


static func _blob(parent: Node3D, seed_: int, color: Color, pos: Vector3, scl: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var w := MeshInstance3D.new()
	w.mesh = Nature.blob(seed_, 0.3, 6, 3, false)
	w.material_override = CharacterModel.mat(color)
	w.position = pos
	w.scale = scl
	w.rotation = rot
	parent.add_child(w)
	return w


static func _plate(parent: Node3D, color: Color, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var w := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	w.mesh = bm
	w.material_override = CharacterModel.mat(color)
	w.position = pos
	w.rotation = rot
	parent.add_child(w)
	return w


## Púa o garra: cono facetado de 4 lados.
static func _spike(parent: Node3D, color: Color, pos: Vector3, length: float, radius: float, rot := Vector3.ZERO) -> void:
	var w := MeshInstance3D.new()
	w.mesh = CharacterModel.loft([[0.0, radius, radius], [length, 0.002, 0.002]], 4)
	w.material_override = CharacterModel.mat(color)
	w.position = pos
	w.rotation = rot
	parent.add_child(w)


## Hombrera de chapa: casquete abollado sobre el hombro, con una lama debajo.
static func _pauldron(arm: Node3D, side: float, color: Color, size: float) -> void:
	for d in [[[[-0.045, 0.086, 0.088], [0.0, 0.082, 0.084], [0.04, 0.06, 0.062], [0.06, 0.0, 0.0]], 0.0, color],
			[[[-0.07, 0.074, 0.078], [-0.02, 0.078, 0.082]], -0.045, color.darkened(0.18)]]:
		var w := MeshInstance3D.new()
		w.mesh = CharacterModel.loft(d[0], 7)
		w.material_override = CharacterModel.mat(d[2])
		w.position = Vector3(side * 0.012, 0.0 + float(d[1]), 0.0)
		w.rotation.z = side * -0.35
		w.scale = Vector3.ONE * size
		arm.add_child(w)


## Añadidos de cada tipo. Se llama una vez, con el modelo ya en el árbol. La sangre, las heridas y los jirones van
## en la propia malla (CuerpoC.infect); aquí solo lo que tiene bulto, apoyado en la superficie del cuerpo.
static func dress(c: CharacterModel) -> void:
	if c.j.is_empty() or c.j["spine"].has_meta("dressed"):
		return
	c.j["spine"].set_meta("dressed", true)
	if c.cuerpo == null:   # cuerpo de piezas (herramientas): sin añadidos
		return
	var kind := str(c.get_meta("kind", "infectado"))
	var sp: Node3D = c.j["spine"]
	var hd: Node3D = c.j["head"]
	var spo := c._rest_global(sp).origin
	var hdo := c._rest_global(hd).origin
	var chest := func(x: float, y: float, out := 0.0) -> Vector3: return c.cuerpo.surface(spo, x, y) + Vector3(0, 0, -out)
	var back := func(x: float, y: float, out := 0.0) -> Vector3: return c.cuerpo.surface(spo, x, y, false) + Vector3(0, 0, out)
	var face := func(x: float, y: float, out := 0.0) -> Vector3: return c.cuerpo.surface(hdo, x, y) + Vector3(0, 0, -out)
	match kind:
		"mutante", "mutante_alfa", "guardian_reactor":
			# llagas verdes que brillan por la espalda, el pecho, los brazos y la cabeza
			var big := kind != "mutante"
			var spots := [[sp, back.call(0.06, 0.3)], [sp, back.call(-0.07, 0.15)], [sp, back.call(0.0, 0.42)],
				[sp, chest.call(0.08, 0.22)], [sp, chest.call(-0.05, 0.36)], [hd, face.call(0.045, 0.15)],
				[c.j["arm_l"], Vector3(-0.045, -0.1, 0.02)], [c.j["arm_r"], Vector3(0.045, -0.16, -0.01)]]
			var k := 0
			for sp_ in spots:
				_glow(sp_[0], sp_[1], (0.022 + 0.008 * (k % 3)) * (1.0 if not big else 0.8))
				k += 1
			if big:
				for side in [-1.0, 1.0]:
					var arm: Node3D = c.j["arm_l" if side < 0.0 else "arm_r"]
					_spike(arm, BONE, Vector3(side * 0.05, 0.04, 0.0), 0.13, 0.03, Vector3(0.2, 0, side * -1.2))
					_spike(arm, BONE, Vector3(side * 0.07, -0.02, 0.03), 0.1, 0.024, Vector3(0.5, 0, side * -1.0))
				for i in 4:
					_spike(sp, BONE, back.call(0.0, 0.12 + i * 0.09, -0.02), 0.1 + 0.02 * (i % 2), 0.024, Vector3(1.2, 0, 0))
			if kind == "guardian_reactor":   # brilla entero: más llagas y una luz verde que le sigue
				for i in 10:
					var fx := (float(i % 5) - 2.0) * 0.04
					_glow(sp, (chest if i < 5 else back).call(fx, 0.1 + 0.08 * float(i / 5) + 0.04 * float(i % 2)), 0.026)
				for leg in ["leg_l", "leg_r", "arm_l", "arm_r"]:
					if c.j.has(leg):
						_glow(c.j[leg], Vector3(0.0, -0.14, 0.04), 0.03)
				var l := OmniLight3D.new()
				l.light_color = Color("9cff6a")
				l.omni_range = 4.5
				l.light_energy = 1.2
				l.position = Vector3(0, 1.4, 0)
				c.add_child(l)
		"gritona":
			# Boca abierta de par en par, con los dientes de arriba
			_blob(hd, 6, Color("2a0806"), face.call(0.0, 0.022, -0.012), Vector3(0.021, 0.032, 0.016))
			_plate(hd, Color("e9e1d0"), face.call(0.0, 0.022, 0.0) + Vector3(0, 0.02, 0), Vector3(0.026, 0.006, 0.006))
		"acechador":
			# Púas de hueso por el lomo, los hombros y la cabeza
			for i in 6:
				_spike(sp, BONE, back.call(0.0, 0.04 + i * 0.08, -0.015), 0.1 + 0.035 * (i % 3), 0.024, Vector3(1.1 + i * 0.05, 0, 0))
			for side in [-1.0, 1.0]:
				var arm: Node3D = c.j["arm_l" if side < 0.0 else "arm_r"]
				_spike(arm, BONE, Vector3(side * 0.02, 0.02, 0.03), 0.13, 0.022, Vector3(0.6, 0, side * -0.9))
				_spike(arm, BONE, Vector3(side * 0.03, -0.06, 0.03), 0.08, 0.016, Vector3(0.9, 0, side * -1.2))
				var hand: Node3D = c.j["hand_l" if side < 0.0 else "hand_r"]
				for k in 4:   # garras
					_spike(hand, BONE, Vector3(0.0, -0.13, (k - 1.5) * 0.02), 0.07, 0.007, Vector3(PI + 0.25, 0, 0))
			_spike(hd, BONE, c.cuerpo.surface(hdo, 0.0, 0.17, false) + Vector3(0, 0, -0.015), 0.07, 0.018, Vector3(1.2, 0, 0))
		"purulento":
			# La tripa va en la malla ("belly"); encima, pústulas, botones, bolsillos e insignia del uniforme
			var shirt: Color = c.tint["camiseta"]
			for y in [0.04, 0.13, 0.22, 0.31]:
				_blob(sp, 15, shirt.darkened(0.45), chest.call(0.0, y), Vector3.ONE * 0.009)
			for side in [-1.0, 1.0]:
				_plate(sp, shirt.darkened(0.12), chest.call(side * 0.075, 0.36, 0.002), Vector3(0.06, 0.05, 0.012), Vector3(0.15, side * -0.2, 0))
			_blob(sp, 13, Color("c9a640"), chest.call(-0.08, 0.42, 0.002), Vector3(0.018, 0.022, 0.008))
			var spots := [[0.08, 0.12, 0.034], [0.12, 0.07, 0.024], [0.13, 0.17, 0.021], [0.05, 0.08, 0.019], [0.07, 0.2, 0.018], [0.1, 0.02, 0.016], [-0.09, 0.24, 0.021], [-0.05, 0.16, 0.015]]
			for i in spots.size():
				_blob(sp, 20 + i, PUS if i % 3 != 1 else PUS2, chest.call(float(spots[i][0]), float(spots[i][1])), Vector3.ONE * float(spots[i][2]))
			_blob(hd, 30, PUS, face.call(0.05, 0.03), Vector3.ONE * 0.016)
			_blob(hd, 31, PUS2, face.call(-0.035, 0.13), Vector3.ONE * 0.012)
			_blob(hd, 32, Color("c9d050"), face.call(0.0, -0.025), Vector3(0.014, 0.026, 0.008))   # babas
		"blindado", "sargento":
			# Peto y espaldar de chapa con correas cruzadas
			var f := Vector3.ZERO
			var b := Vector3.ZERO
			for q in [[0.06, 0.36], [0.1, 0.32], [0.05, 0.2], [0.11, 0.4]]:   # lo que más sobresale del pecho y la espalda
				f.z = minf(f.z, chest.call(q[0], q[1], 0.01).z)
				b.z = maxf(b.z, back.call(q[0], q[1], 0.01).z)
			_plate(sp, METAL, Vector3(0, 0.27, f.z), Vector3(0.3, 0.3, 0.025), Vector3(0.06, 0, 0))
			_plate(sp, METAL.darkened(0.15), Vector3(0, 0.27, b.z), Vector3(0.3, 0.32, 0.025))
			var wide := 1.25 if kind == "sargento" else 1.0
			for side in [-1.0, 1.0]:
				_plate(sp, Color("6a4a2a"), Vector3(side * 0.06, 0.28, f.z - 0.017), Vector3(0.025, 0.42, 0.012), Vector3(0, 0, side * 0.45))
				var tag := "l" if side < 0.0 else "r"
				_pauldron(c.j["arm_" + tag], side, METAL.lightened(0.05), wide)
				_plate(c.j["elbow_" + tag], METAL, Vector3(side * 0.012, -0.12, -0.01), Vector3(0.085, 0.14, 0.09) * wide)     # brazal
				_plate(c.j["knee_" + tag], METAL.darkened(0.08), Vector3(0, -0.16, -0.062 * wide), Vector3(0.1, 0.2, 0.025))     # espinillera
				_plate(c.j["knee_" + tag], METAL.lightened(0.08), Vector3(0, 0.0, -0.07 * wide), Vector3(0.09, 0.08, 0.03))      # rodillera
			_plate(sp, Color("6a4a2a"), Vector3(0, 0.12, f.z - 0.016), Vector3(0.3, 0.03, 0.012))
			_blob(sp, 44, BLOOD, Vector3(-0.08, 0.36, f.z - 0.016), Vector3(0.03, 0.045, 0.006))
			_blob(sp, 45, BLOOD, Vector3(0.05, 0.22, f.z - 0.012), Vector3(0.022, 0.03, 0.006))
		"antidisturbios":
			# escudo rectangular en el brazo izquierdo con visor y franja amarilla, y peto
			var f2: Vector3 = chest.call(0.06, 0.3, 0.03)
			_plate(sp, METAL.darkened(0.25), Vector3(0, 0.27, f2.z), Vector3(0.3, 0.3, 0.025))
			var sh := c.j["elbow_l"] as Node3D
			_plate(sh, Color("3a4248"), Vector3(-0.02, -0.12, -0.16), Vector3(0.48, 0.82, 0.035))
			_plate(sh, Color("9fb4c0"), Vector3(-0.02, 0.08, -0.18), Vector3(0.3, 0.12, 0.01))
			_plate(sh, Color("d9b21f"), Vector3(-0.02, -0.38, -0.18), Vector3(0.44, 0.05, 0.01))
		"recluso_1":
			# grilletes y cadenas rotas en muñecas y tobillos
			for side in [-1.0, 1.0]:
				var tag := "l" if side < 0.0 else "r"
				_plate(c.j["elbow_" + tag], METAL, Vector3(0, -0.22, 0), Vector3(0.11, 0.05, 0.11))
				_plate(c.j["knee_" + tag], METAL, Vector3(0, -0.36, 0), Vector3(0.12, 0.05, 0.12))
				for k in 3:
					_plate(c.j["elbow_" + tag], METAL.darkened(0.2), Vector3(side * 0.02, -0.27 - k * 0.05, 0.02), Vector3(0.03, 0.04, 0.015), Vector3(0, 0, k * 0.6))
			_blob(sp, 46, BLOOD, chest.call(0.03, 0.3), Vector3(0.04, 0.05, 0.008))
		"coloso":
			for side in [-1.0, 1.0]:
				_pauldron(c.j["arm_l" if side < 0.0 else "arm_r"], side, Color("70777e"), 1.35)
	c.merge_parts()   # unir también los añadidos de cada tipo


## Postura y animación: phase/amount del paso, attack 0..1 (golpe),
## special 0..1 (grito, salto o pisotón según el tipo).
static func pose(c: CharacterModel, phase: float, amount: float, attack := 0.0, special := 0.0, seed := 0.0) -> void:
	if c.j.is_empty():
		return
	dress(c)
	var kind := str(c.get_meta("kind", "infectado"))
	var j := c.j
	c.animate_walk(phase, amount)
	var sway := sin(phase * 0.5) * 0.08 * amount
	match kind:
		"acorazado", "coloso":
			j["spine"].rotation = Vector3(-0.12, 0, sway * 1.5)
			j["head"].rotation.x = -0.15
			j["arm_l"].rotation = Vector3(0.15 + j["arm_l"].rotation.x * 0.4, 0, -0.35)
			j["arm_r"].rotation = Vector3(0.3 + j["arm_r"].rotation.x * 0.4, 0, 0.35)
			j["elbow_l"].rotation.x = 0.5
			j["elbow_r"].rotation.x = 0.6
			if kind == "coloso" and special > 0.0:   # pisotón: brazos arriba y caída
				var up := sin(special * PI)
				j["arm_l"].rotation = Vector3(2.6 * up, 0, -0.5)
				j["arm_r"].rotation = Vector3(2.6 * up, 0, 0.5)
				j["spine"].rotation.x = 0.15 * up - 0.35 * (1.0 - up) * float(special > 0.5)
				j["leg_r"].rotation.x = 0.8 * up
				j["knee_r"].rotation.x = -0.9 * up
		"purulento":   # tambaleo con los brazos separados de la tripa
			j["spine"].rotation = Vector3(0.08, 0, sway * 2.0)
			j["head"].rotation = Vector3(0.2, 0.15, 0.25)
			j["arm_l"].rotation = Vector3(0.2 + j["arm_l"].rotation.x * 0.3, 0, -0.5)
			j["arm_r"].rotation = Vector3(0.25 + j["arm_r"].rotation.x * 0.3, 0, 0.5)
			j["elbow_l"].rotation.x = 0.35
			j["elbow_r"].rotation.x = 0.4
		"corredora":
			j["spine"].rotation.x = -0.55
			j["head"].rotation.x = 0.45
			j["arm_l"].rotation = Vector3(-0.7, 0, -0.25)
			j["arm_r"].rotation = Vector3(-0.5, 0, 0.25)
			j["elbow_l"].rotation.x = 0.9
			j["elbow_r"].rotation.x = 1.1
		"gritona":   # piernas flexionadas, brazos abiertos con las palmas hacia fuera
			var g := maxf(special, 0.25)
			for side in ["l", "r"]:
				j["leg_" + side].rotation.x += 0.35
				j["knee_" + side].rotation.x -= 0.6
				j["leg_" + side].rotation.z = 0.12 if side == "l" else -0.12
			j["hips"].position.y -= 0.07
			j["spine"].rotation.x = 0.05 + 0.1 * g
			j["head"].rotation.x = -0.25 - 0.35 * g
			j["arm_l"].rotation = Vector3(0.25, 0, -0.75 - 0.35 * g)
			j["arm_r"].rotation = Vector3(0.25, 0, 0.75 + 0.35 * g)
			j["elbow_l"].rotation = Vector3(0.9, 0, 0)
			j["elbow_r"].rotation = Vector3(0.9, 0, 0)
		"acechador":   # agazapado, brazos colgando hasta el suelo
			j["hips"].position.y -= 0.32
			j["spine"].rotation.x = -0.95
			j["head"].rotation.x = 0.85
			for side in ["l", "r"]:
				j["leg_" + side].rotation.x += 1.0
				j["knee_" + side].rotation.x -= 1.6
				j["foot_" + side].rotation.x = 0.55
				j["arm_" + side].rotation = Vector3(0.95 + j["arm_" + side].rotation.x * 0.5, 0, -0.18 if side == "l" else 0.18)
				j["elbow_" + side].rotation.x = 0.35
			if special > 0.0:   # salto: se estira hacia delante con las garras
				j["spine"].rotation.x = -1.25
				j["arm_l"].rotation.x = 2.3
				j["arm_r"].rotation.x = 2.3
				j["elbow_l"].rotation.x = 0.0
				j["elbow_r"].rotation.x = 0.0
				for side in ["l", "r"]:
					j["knee_" + side].rotation.x = -0.4
		"blindado", "sargento":   # erguido, puños cerrados y brazos algo abiertos
			j["spine"].rotation = Vector3(-0.08, 0, sway)
			j["head"].rotation = Vector3(0.1, 0.1, 0.15)
			j["arm_l"].rotation = Vector3(0.25 + j["arm_l"].rotation.x * 0.4, 0, -0.32)
			j["arm_r"].rotation = Vector3(0.3 + j["arm_r"].rotation.x * 0.4, 0, 0.32)
			j["elbow_l"].rotation.x = 0.45
			j["elbow_r"].rotation.x = 0.5
		_:   # común y minero: andar, reposo y zarpazo de zombi de la librería 2, cada uno a su ritmo
			var tt := Time.get_ticks_msec() / 1000.0 * (0.85 + fmod(seed, 0.3)) + seed
			c.pose("Zombie_Idle_Loop", fmod(tt, c.clip_length("Zombie_Idle_Loop")), 1.0 - c._move)
			if c._move > 0.001:
				var u := fposmod(phase + seed, TAU) / TAU
				c.pose("Zombie_Walk_Fwd_Loop", u * c.clip_length("Zombie_Walk_Fwd_Loop"), c._move)
			j["head"].rotation.z += 0.18 * sin(seed)   # cabeza ladeada, cada uno a un lado
			if fmod(seed, 1.0) < 0.3:   # algunos con un brazo colgando
				j["arm_l"].rotation = j["arm_l"].rotation.lerp(Vector3(0.1, 0, -0.08), 0.7)
				j["elbow_l"].rotation.x = 0.15
			if attack > 0.0:
				c.pose("Zombie_Scratch", attack * c.clip_length("Zombie_Scratch"), sin(attack * PI) * 0.5 + 0.5 * float(attack > 0.1 and attack < 0.9), CharacterModel.UPPER, false)
			return
	if attack > 0.0 and kind != "gritona":
		var a := sin(attack * PI)
		j["arm_r"].rotation.x += 0.9 * a
		j["arm_l"].rotation.x += 0.7 * a
		j["spine"].rotation.x -= 0.25 * a
