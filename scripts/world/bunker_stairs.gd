class_name BunkerStairs
extends Node3D
## Escalera del búnker (y la escotilla de la Base Centinela): «Bajar» o «Subir» a otra planta.
## Te deja al lado de la escalera de llegada (`Bunker.arrive_at`). La escotilla pide el nivel de la planta -1.

var up := true
var dest := ""                 # zona a la que lleva
var at := Vector3.ZERO         # dónde apareces allí
var hatch := false             # escotilla en la Base Centinela (o la de carga del barco del Puerto)
var style := "bunker"          # "bunker" | "barco"


func setup(p_up: bool, cfg: Dictionary, _map_id: String) -> void:
	up = p_up
	add_to_group("interactable")
	add_to_group("bunker_stairs")
	if up:
		dest = str(cfg.get("up", "centinela"))
		var dcfg: Dictionary = DB.maps.get(dest, {}).get("bunker", {})
		if dcfg.is_empty():   # la planta -1 sale a la escotilla de la Base Centinela
			var h: Array = DB.maps.get(dest, {}).get("bunker_hatch", [0, 0])   # en el Puerto: la escotilla del barco
			at = Vector3(float(h[0]), 0, float(h[1]) + 2.2)
		else:
			at = Bunker.arrive_at(dcfg, "D")
	else:
		dest = str(cfg.get("down", ""))
		at = Bunker.arrive_at(DB.maps.get(dest, {}).get("bunker", {}), "U")
	_model()


## La escotilla de la Base Centinela, que baja a la planta -1.
func setup_hatch(to: String, p_style := "bunker") -> void:
	style = p_style
	hatch = true
	up = false
	dest = to
	at = Bunker.arrive_at(DB.maps.get(dest, {}).get("bunker", {}), "U")
	add_to_group("interactable")
	add_to_group("bunker_stairs")
	_model()


func can_interact() -> bool:
	return dest != ""


func interact_reach() -> float:
	return 1.4


func action_label() -> String:
	if hatch:
		if style == "mina":
			return "Entrar en la mina"
		if style == "barco" or style == "reactor":
			return "Bajar a la bodega" if style == "barco" else "Bajar al reactor"
		var st := GS.bunker_status()
		return "Bajar al búnker" + ((" (%s)" % st) if st != "" else "")
	return "Subir" if up else "Bajar"


func interact(_by: Node3D) -> void:
	var need := int(DB.maps.get(dest, {}).get("unlock", 1))
	if hatch and GS.level < need:
		GS.message.emit("La escotilla está atrancada: necesitas nivel %d" % need)
		SFX.play("error")
		return
	var w := get_tree().get_first_node_in_group("world")
	if hatch:
		SFX.play("escotilla")
	if w and w.has_method("go_floor"):
		w.go_floor(dest, at)


func _model() -> void:
	var metal := Color("5b6064")
	if hatch and style == "mina":
		# boca de la mina (dentro del túnel de la Cantera): vía que se mete en la oscuridad, cartel y farol
		for x in [-0.5, 0.5]:
			add_child(Builder.part(Builder.box(Vector3(0.08, 0.06, 3.6)), Color("4a4644"), Vector3(x, 0.05, 0.4)))
		for z in [-1.2, -0.5, 0.2, 0.9, 1.6]:
			add_child(Builder.part(Builder.box(Vector3(1.3, 0.05, 0.2)), Color("5a3d22"), Vector3(0, 0.03, z)))
		add_child(Builder.part(Builder.box(Vector3(1.6, 0.4, 0.06)), Color("8a6a3a"), Vector3(0, 3.05, 1.95)))
		add_child(Builder.part(Builder.box(Vector3(1.0, 0.12, 0.07)), Color("2a2420"), Vector3(0, 3.07, 1.97)))
		var lamp := Builder.part(Builder.box(Vector3(0.18, 0.26, 0.18)), Color("ffb35a"), Vector3(1.3, 2.6, 1.9), 2.0)
		add_child(lamp)
		var l := OmniLight3D.new()
		l.light_color = Color("ffb35a")
		l.light_energy = 1.2
		l.omni_range = 5.0
		l.position = Vector3(1.3, 2.5, 2.1)
		add_child(l)
		return
	if hatch and style == "barco":
		# escotilla de carga del barco: brocal de chapa, tapa de tablas abierta y escalerilla
		add_child(Builder.part(Builder.box(Vector3(2.2, 0.4, 2.2)), Color("6e4a3a"), Vector3(0, 0.2, 0)))
		add_child(Builder.part(Builder.box(Vector3(1.6, 0.42, 1.6)), Color("0d0e0d"), Vector3(0, 0.21, 0)))
		var tapa := Builder.part(Builder.box(Vector3(1.7, 0.08, 1.7)), Color("7a5a3a"), Vector3(0, 0.95, -1.0))
		tapa.rotation_degrees.x = 75
		add_child(tapa)
		for x in [-0.5, 0.0, 0.5]:
			var tabla := Builder.part(Builder.box(Vector3(0.06, 0.1, 1.7)), Color("5a3d22"), Vector3(x, 0.97, -0.95))
			tabla.rotation_degrees.x = 75
			add_child(tabla)
		for x in [-0.25, 0.25]:
			add_child(Builder.part(Builder.cyl(0.025, 0.025, 0.7), Color("9a9a90"), Vector3(x, 0.55, 0.55)))
		var sbb := StaticBody3D.new()
		var shb := CollisionShape3D.new()
		var bb := BoxShape3D.new()
		bb.size = Vector3(2.0, 0.6, 2.0)
		shb.shape = bb
		shb.position.y = 0.3
		sbb.add_child(shb)
		add_child(sbb)
		return
	if hatch:
		# escotilla de hormigón con tapa de acero abierta y barandilla
		add_child(Builder.part(Builder.box(Vector3(2.2, 0.35, 2.2)), Color("8d8c84"), Vector3(0, 0.17, 0)))
		add_child(Builder.part(Builder.box(Vector3(1.3, 0.37, 1.3)), Color("111311"), Vector3(0, 0.18, 0)))
		var lid := Builder.part(Builder.box(Vector3(1.35, 0.1, 1.35)), metal, Vector3(0, 0.75, -0.95))
		lid.rotation_degrees.x = 70
		add_child(lid)
		add_child(Builder.part(Builder.box(Vector3(0.9, 0.04, 0.12)), Color("c9a12a"), Vector3(0, 0.77, -0.78)))
		for x in [-0.55, 0.55]:
			add_child(Builder.part(Builder.cyl(0.03, 0.03, 0.9), Color("b0402e"), Vector3(x, 0.8, 0.6)))
		add_child(Builder.part(Builder.cyl(0.03, 0.03, 1.1), Color("b0402e"), Vector3(0, 1.25, 0.6)))
		get_child(get_child_count() - 1).rotation_degrees.z = 90
		var sb := StaticBody3D.new()
		var sh := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(2.0, 0.6, 2.0)
		sh.shape = b
		sh.position.y = 0.3
		sb.add_child(sh)
		add_child(sb)
		return
	# escalera metálica que sube (o baja) contra la pared: peldaños y barandillas
	if up:
		for k in 6:   # peldaños que suben hacia la pared
			add_child(Builder.part(Builder.box(Vector3(1.4, 0.06, 0.3)), metal.lightened(0.1 if k % 2 == 0 else 0.0),
				Vector3(0, 0.15 + k * 0.32, 0.9 - k * 0.32)))
		for x in [-0.72, 0.72]:
			var rail := Builder.part(Builder.cyl(0.03, 0.03, 2.3), Color("c9a12a"), Vector3(x, 1.4, 0.1))
			rail.rotation_degrees.x = -45
			add_child(rail)
	else:
		# hueco oscuro en el suelo con la barandilla amarilla
		add_child(Builder.part(Builder.box(Vector3(1.8, 0.07, 1.9)), Color("0d0e0d"), Vector3(0, 0.03, 0)))
		for x in [-0.95, 0.95]:
			add_child(Builder.part(Builder.box(Vector3(0.06, 0.9, 1.9)), Color("c9a12a"), Vector3(x, 0.45, 0)))
	var sign := Builder.part(Builder.box(Vector3(0.7, 0.25, 0.04)), Color("2f7a3a"), Vector3(0, 1.45, -1.15), 1.2)
	add_child(sign)
