extends "res://tools/infectados_shots.gd"
## Lámina de la ropa (fase 3) sobre el hombre y la mujer, de frente, de espaldas y en movimiento.
##   xvfb-run godot --audio-driver Dummy --rendering-driver opengl3 res://tools/ropa_shots.tscn -- <dir> [cerca <n>…]

const SETS := [
	{"torso": "camiseta", "piernas": "pantalon_tela", "pies": "zapatillas"},
	{"torso": "camiseta", "piernas": "pantalon_tela", "pies": "botas", "cabeza": "gorra"},
	{"torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas", "manos": "guantes"},
	{"torso": "chaleco", "piernas": "pantalon_cargo", "pies": "zapatillas", "cabeza": "casco_obra"},
	{"torso": "abrigo_invierno", "piernas": "pantalon_cargo", "pies": "botas", "cabeza": "gorro_lana"},
	{"torso": "traje_buzo"},
	{"torso": "traje_nbq", "pies": "botas", "manos": "guantes", "cabeza": "mascara_gas"},
	{"torso": "chaqueta_piel", "piernas": "pantalon_tela", "pies": "zapatillas", "cabeza": "sombrero_paja", "espalda": "mochila"},
]


func _sheet(args: PackedStringArray) -> void:
	if args.size() > 1 and args[1] == "cerca":
		for k in args.slice(2):
			for s in ["m", "f"]:
				_clear()
				await _dress(SETS[int(k)], s, 0.0, 0.45, "quieto")
				await _shot("ropa%s_%s_cuerpo" % [k, s], Vector2i(560, 900), Vector3(0, 1.1, -3.6), Vector3(0, 0.92, 0))
				await _shot("ropa%s_%s_busto" % [k, s], Vector2i(560, 560), Vector3(0, 1.75, -1.5), Vector3(0, 1.45, 0))
				await _shot("ropa%s_%s_pies" % [k, s], Vector2i(560, 340), Vector3(0, 0.55, -1.4), Vector3(0, 0.18, 0))
		return
	var n := SETS.size()
	for s in ["m", "f"]:
		for v in [["frente", 0.35, "quieto"], ["espalda", PI + 0.4, "quieto"], ["corre", 1.0, "corre"], ["agachado", 0.7, "agachado"], ["apunta", 0.6, "apunta"]]:
			_clear()
			for i in n:
				await _dress(SETS[i], s, ((n - 1) / 2.0 - i) * 1.05, v[1], v[2])
			await _shot("%s_%s" % [s, v[0]], Vector2i(1800, 520), Vector3(0, 1.6, -14.5), Vector3(0, 0.95, 0), 9.5)


func _dress(o: Dictionary, s: String, x: float, ry: float, pose: String) -> void:
	var c := CharacterModel.new({"sex": s, "hair": 1 if s == "m" else 2, "hair_color": 1}, {}, o)
	c.position.x = x
	c.rotation.y = ry
	stage.add_child(c)
	await get_tree().process_frame
	c.animate_walk(0.0, 0.0)
	match pose:
		"corre":
			c.animate_walk(1.3, 1.0, 1.0)
		"agachado":
			c.pose("Crouch_Idle_Loop", 0.3)
		"apunta":
			c.pose("Pistol_Idle_Loop", 0.2)
		_:
			c.animate_idle(0.5, 1.0)
	c._sync_pose()
