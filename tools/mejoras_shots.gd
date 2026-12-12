extends Node
## Fotos de las mejoras: inventario (filtros y ordenar), cofre, mapa con marcas, objetivos, gallinero y frío.
##   xvfb-run ... res://tools/mejoras_shots.tscn -- <dir>

var out := "/tmp/mejoras"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	GS.save_path = "user://mejoras_shots.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var w: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	for i in 5:
		await get_tree().process_frame
	var hud = w.hud
	for id in ["madera", "piedra", "baya", "huevo", "miel", "cera", "pluma", "fibra"]:
		GS.add_item(id, 5)
	GS.add_item("pistola", 1)
	GS.add_item("silenciador", 1)
	GS.add_item("abrigo_invierno", 1)
	for id in DB.missions:
		if str(DB.missions[id].get("type", "")) == "clear":
			GS.missions[id] = {"state": "active", "kills": 2}
			break
	for id in DB.missions:
		if str(DB.missions[id].get("type", "")) == "bring" and GS.active_missions().size() < 2:
			GS.missions[id] = {"state": "active"}
	GS.forced_weather = "ola_frio"
	GS.forced_hour = 6.0
	w._update_weather(1.0)
	hud.refresh_objectives()
	for i in 8:
		await get_tree().process_frame
	await _shot("1_hud_objetivos_frio")
	GS.forced_weather = ""
	GS.forced_hour = 12.0
	hud.inv_btn.pressed.emit()
	await get_tree().process_frame
	hud._inv_panel.set_filter("Comida")
	await _shot("2_inventario_filtro")
	hud.close_panels()
	var base = w.base
	var pp := Vector3(30, 0, 30)
	w.player.global_position = pp
	var chest := _place(base, "cofre", pp)
	hud.open_station(chest)
	await _shot("3_cofre")
	hud.close_panels()
	var coop := _place(base, "gallinero", pp)
	coop.stock = 4.0
	coop.stock_t = GS.now()
	coop.fuel = 6.0
	hud.open_station(coop)
	await _shot("4_gallinero")
	hud.close_panels()
	hud.open_map()
	await get_tree().process_frame
	for p in [Vector2(320, 260), Vector2(520, 420), Vector2(700, 200)]:
		hud.place_map_mark(p)
	await _shot("5_mapa_marcas")
	get_tree().quit()


func _place(base, id: String, pp: Vector3) -> Node3D:
	SFX.settings["dev_free_build"] = true
	for ph in DB.station_phases(id):
		for k in ph["cost"]:
			GS.add_item(str(k), int(ph["cost"][k]))
	for k in DB.station_build_cost(id):
		GS.add_item(str(k), int(DB.station_build_cost(id)[k]))
	for j in range(-8, 8, 2):
		for i in range(-8, 8, 2):
			if base.check_place(id, Vector2i(i, j), 0, pp) == "":
				var st: Node3D = base.place(id, Vector2i(i, j), 0, 0, pp)
				for k in 5:
					if st == null or st.is_built():
						break
					st.add_phase()
				SFX.settings["dev_free_build"] = false
				return st
	return null


func _shot(name: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("captura ", name)
