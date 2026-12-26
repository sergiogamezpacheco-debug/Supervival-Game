class_name MineModels
## Modelos de las minas (en el suelo, la sombra al colocarlas y los iconos de tools/item_render).
## Cada modelo lleva un nodo "Luz" (piloto que parpadea cuando está armada).

const IDS := ["mina_casera", "mina_metralla", "carga_detonador"]
const WORLD_SCALE := 1.7   # en el suelo se ven algo más grandes que a tamaño real (con la cámara alta no se veían)


static func has(id: String) -> bool:
	return id in IDS


static func build(id: String) -> Node3D:
	var n := Node3D.new()
	match id:
		"mina_casera":   # lata abollada con cinta, clavos alrededor y la chapa de presión arriba
			var tin := Color("9aa0a3")
			n.add_child(Builder.part(Builder.cyl(0.13, 0.14, 0.17), tin, Vector3(0, 0.085, 0)))
			n.add_child(Builder.part(Builder.cyl(0.142, 0.142, 0.05), Color("2c2c2a"), Vector3(0, 0.07, 0)))   # cinta americana
			n.add_child(Builder.part(Builder.cyl(0.135, 0.135, 0.012), tin.darkened(0.2), Vector3(0, 0.172, 0)))
			n.add_child(Builder.part(Builder.cyl(0.05, 0.05, 0.03), Color("a8322a"), Vector3(0, 0.19, 0)))     # chapa de presión
			for k in 10:
				var a := k * TAU / 10.0
				var nail := Builder.part(Builder.cyl(0.008, 0.008, 0.11), Color("6d6f70"),
					Vector3(cos(a) * 0.15, 0.06 + (k % 2) * 0.05, sin(a) * 0.15))
				nail.rotation = Vector3(0, -a, PI / 2.0)
				n.add_child(nail)
			var wire := Builder.part(Builder.box(Vector3(0.16, 0.012, 0.012)), Color("c23a2a"), Vector3(0.1, 0.18, 0.05))
			wire.rotation.y = 0.6
			n.add_child(wire)
			_light(n, Vector3(0.0, 0.215, 0.0))
		"mina_metralla":   # caja curva verde oliva sobre dos patas en tijera; la cara curva mira hacia delante (-Z)
			var olive := Color("4d5a32")
			for s in [-1.0, 1.0]:
				var half := Builder.part(Builder.box(Vector3(0.15, 0.17, 0.05)), olive, Vector3(s * 0.07, 0.2, 0.012))
				half.rotation.y = s * 0.22
				n.add_child(half)
			n.add_child(Builder.part(Builder.box(Vector3(0.27, 0.02, 0.06)), olive.darkened(0.2), Vector3(0, 0.29, 0.01)))
			for s in [-1.0, 1.0]:   # patas
				var leg := Builder.part(Builder.box(Vector3(0.012, 0.15, 0.012)), Color("3a3d38"), Vector3(s * 0.1, 0.07, 0.03))
				leg.rotation = Vector3(-0.35, 0, s * 0.25)
				n.add_child(leg)
				var leg2 := Builder.part(Builder.box(Vector3(0.012, 0.15, 0.012)), Color("3a3d38"), Vector3(s * 0.1, 0.07, -0.01))
				leg2.rotation = Vector3(0.35, 0, s * 0.25)
				n.add_child(leg2)
			n.add_child(Builder.part(Builder.cyl(0.015, 0.015, 0.05), Color("b89b3c"), Vector3(-0.06, 0.32, 0.01)))   # detonadores
			n.add_child(Builder.part(Builder.cyl(0.015, 0.015, 0.05), Color("b89b3c"), Vector3(0.06, 0.32, 0.01)))
			n.add_child(Builder.part(Builder.box(Vector3(0.09, 0.015, 0.004)), Color("c8c09a"), Vector3(0, 0.23, -0.028)))  # flecha del frente
			_light(n, Vector3(0.0, 0.31, 0.03))
		"carga_detonador":   # tres cartuchos rojos con cinta negra y un receptor con antena y piloto
			var red := Color("b8352c")
			for k in 3:
				var st := Builder.part(Builder.cyl(0.045, 0.045, 0.3), red.darkened(0.05 * k), Vector3(-0.09 + k * 0.09, 0.05, 0))
				st.rotation.z = PI / 2.0
				st.rotation.y = PI / 2.0
				n.add_child(st)
			for x in [-0.08, 0.08]:   # cinta negra
				n.add_child(Builder.part(Builder.box(Vector3(0.3, 0.105, 0.035)), Color("1f1f1f"), Vector3(0, 0.05, x)))
			n.add_child(Builder.part(Builder.box(Vector3(0.12, 0.06, 0.09)), Color("3b4044"), Vector3(0, 0.13, 0)))   # receptor
			n.add_child(Builder.part(Builder.cyl(0.005, 0.005, 0.2), Color("222222"), Vector3(0.045, 0.25, -0.03)))  # antena
			var cable := Builder.part(Builder.box(Vector3(0.012, 0.012, 0.12)), Color("2f6fb5"), Vector3(-0.07, 0.11, 0.0))
			cable.rotation.x = 0.5
			n.add_child(cable)
			_light(n, Vector3(-0.03, 0.165, 0.0))
	return n


## Piloto: verde (tuya) que parpadea cuando la mina está armada.
static func _light(n: Node3D, pos: Vector3) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 1.0, 0.35)
	m.emission_enabled = true
	m.emission = Color(0.2, 1.0, 0.35)
	m.emission_energy_multiplier = 2.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := MeshInstance3D.new()
	mi.name = "Luz"
	var sm := SphereMesh.new()
	sm.radius = 0.018
	sm.height = 0.036
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	n.add_child(mi)
