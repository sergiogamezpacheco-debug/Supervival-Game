class_name VehicleModels
## Vehículos hechos por código. El coche blindado de los Chatarreros: un todoterreno con chapas soldadas por encima,
## parachoques con pinchos, rendijas con rejilla y un tirador con fusil en la torreta del techo. Mira a -Z.

const RUST := Color("8a4a2a")
const STEEL := Color("5d646a")
const STEEL_D := Color("3e4448")
const TIRE := Color("1e1e1e")


## `burnt`: los restos (negros, sin tirador, humeando). `flag`: el que lleva el mapa (antena con banderín rojo).
static func armored_car(burnt := false, flag := false, gunner := true) -> Node3D:
	var r := Node3D.new()
	r.name = "CocheBlindado"
	var k := 0.6 if burnt else 0.0
	var body := Color("6d5a3a").darkened(k)
	# chasis y carrocería
	r.add_child(Builder.part(Builder.box(Vector3(2.1, 0.55, 4.6)), STEEL_D.darkened(k), Vector3(0, 0.55, 0)))
	r.add_child(Builder.part(Builder.box(Vector3(2.0, 0.85, 4.4)), body, Vector3(0, 1.1, 0.0)))
	r.add_child(Builder.part(Builder.box(Vector3(1.9, 0.6, 2.4)), body.darkened(0.08), Vector3(0, 1.8, 0.4)))
	# chapas soldadas, de colores distintos y algo torcidas
	var cols := [STEEL, RUST, Color("7a7f6a"), Color("6f5640"), STEEL.lightened(0.1)]
	var i := 0
	for side in [-1.0, 1.0]:
		for z in [-1.5, -0.5, 0.5, 1.5]:
			var p := Builder.part(Builder.box(Vector3(0.06, 0.75, 0.98)), (cols[i % cols.size()] as Color).darkened(k), Vector3(side * 1.04, 1.15, z))
			p.rotation_degrees = Vector3(0, 0, side * 3.0 * ((i % 3) - 1))
			r.add_child(p)
			for rz in [-0.38, 0.38]:   # remaches
				r.add_child(Builder.part(Builder.box(Vector3(0.05, 0.06, 0.06)), Color("2a2c2e"), Vector3(side * 1.08, 1.45, z + rz)))
			i += 1
	# cristales tapados con chapa y rendijas con rejilla
	r.add_child(Builder.part(Builder.box(Vector3(1.8, 0.5, 0.08)), STEEL.darkened(k), Vector3(0, 1.85, -0.83)))
	r.add_child(Builder.part(Builder.box(Vector3(1.4, 0.1, 0.1)), Color("111111"), Vector3(0, 1.88, -0.88)))
	for side in [-1.0, 1.0]:
		r.add_child(Builder.part(Builder.box(Vector3(0.06, 0.45, 2.2)), STEEL.darkened(0.1 + k), Vector3(side * 0.96, 1.85, 0.4)))
	# morro: parachoques con pinchos y faros rejados
	r.add_child(Builder.part(Builder.box(Vector3(2.3, 0.4, 0.25)), STEEL_D.darkened(k), Vector3(0, 0.6, -2.35)))
	for x in [-0.9, -0.45, 0.0, 0.45, 0.9]:
		var sp := Builder.part(Builder.cyl(0.0, 0.07, 0.45), Color("9aa0a4").darkened(k), Vector3(x, 0.62, -2.62))
		sp.rotation_degrees.x = -90
		r.add_child(sp)
	for x in [-0.7, 0.7]:
		r.add_child(Builder.part(Builder.box(Vector3(0.3, 0.2, 0.05)), Color("e8d9a0") if not burnt else Color("222222"), Vector3(x, 1.2, -2.21), 0.0 if burnt else 0.6))
	# ruedas grandes
	for x in [-1.05, 1.05]:
		for z in [-1.45, 1.45]:
			var w := Builder.part(Builder.cyl(0.46, 0.46, 0.38), TIRE, Vector3(x, 0.46 if not burnt else 0.36, z))
			w.rotation_degrees.z = 90
			r.add_child(w)
			var hub := Builder.part(Builder.cyl(0.18, 0.18, 0.4), STEEL.darkened(k), Vector3(x, 0.46 if not burnt else 0.36, z))
			hub.rotation_degrees.z = 90
			r.add_child(hub)
	# bidones y rueda de repuesto atrás
	r.add_child(Builder.part(Builder.cyl(0.4, 0.4, 0.22), TIRE, Vector3(0, 1.2, 2.32)))
	for x in [-0.7, 0.7]:
		r.add_child(Builder.part(Builder.cyl(0.18, 0.18, 0.55), Color("8c1c12").darkened(k), Vector3(x, 2.35, 1.3)))
	# torreta con escudo de chapa
	var tur := Node3D.new()
	tur.name = "Torreta"
	tur.position = Vector3(0, 2.1, 0.3)
	r.add_child(tur)
	tur.add_child(Builder.part(Builder.cyl(0.55, 0.6, 0.18), STEEL_D.darkened(k), Vector3.ZERO))
	tur.add_child(Builder.part(Builder.box(Vector3(1.3, 0.6, 0.08)), STEEL.darkened(k), Vector3(0, 0.38, -0.55)))
	var barrel := Builder.part(Builder.cyl(0.05, 0.05, 1.0), Color("222222"), Vector3(0, 0.5, -0.95))
	barrel.rotation_degrees.x = 90
	tur.add_child(barrel)
	if not burnt and gunner:
		var g := Npc.make_model("chatarrero")
		g.position = Vector3(0, -0.95, 0.05)
		g.ready.connect(func(): g.hand.add_child(Builder.tool_mesh("fusil_asalto")))   # la mano existe al entrar en escena
		tur.add_child(g)
		tur.set_meta("gunner", g)
	if flag:   # el coche de mando: antena con banderín rojo (lleva el mapa)
		r.add_child(Builder.part(Builder.cyl(0.02, 0.02, 2.2), Color("2a2c2e"), Vector3(-0.8, 3.2, 1.6)))
		var f := Builder.part(Builder.box(Vector3(0.04, 0.4, 0.6)), Color("c8322b").darkened(k), Vector3(-0.8, 4.05, 1.9))
		r.add_child(f)
	if burnt:   # humo y brasas
		var sm := Builder.part(Builder.cyl(0.9, 0.3, 3.5), Color(0.2, 0.2, 0.2, 0.35), Vector3(0.2, 3.6, 0.2))
		r.add_child(sm)
		r.add_child(Builder.part(Builder.box(Vector3(0.6, 0.12, 0.6)), Color(1.0, 0.45, 0.15), Vector3(0.3, 1.55, -0.6), 2.0))
	return r
