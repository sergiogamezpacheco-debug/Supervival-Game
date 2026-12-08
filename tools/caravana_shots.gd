extends Node
## Fotos de la caravana de Ruperto en un camino: el campamento, llegando al mostrador y sus pestañas.
##   xvfb-run ... res://tools/caravana_shots.tscn -- <dir>

var out := "/tmp"
var w: Node3D


func _shot(path: String) -> void:
	for i in 14:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("foto ", path)


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	out = args[0] if args.size() > 0 else "/tmp"
	GS.save_path = "user://caravana_shots.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	GS.new_game()
	GS.invulnerable = 99999.0
	GS.dev_caravan_next = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.current_map = "r_refugio_arboleda"
	w = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	for i in 10:
		await get_tree().process_frame
	for c in get_tree().get_nodes_in_group("creature"):
		c.global_position = Vector3(300, 0, 300)
	var st: Node3D = get_tree().get_nodes_in_group("caravan")[0]
	# 1: el campamento
	w.hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 45
	add_child(cam)
	cam.global_position = st.global_position + Vector3(-7.5, 4.0, -5.5)
	cam.look_at(st.global_position + Vector3(-0.5, 1.0, 0.5), Vector3.UP)
	cam.make_current()
	await _shot("%s/1_caravana.png" % out)
	cam.queue_free()
	w.camera.make_current()
	w.hud.visible = true
	# 2: llegando al mostrador
	w.player.global_position = st.global_position + Vector3(-2.3, 0, -0.6)
	w.player.reset_physics_interpolation()
	w.camera.global_position = w.player.global_position + w.CAM_OFF * w.zoom()
	await _shot("%s/2_llegando.png" % out)
	# 3 y 4: sus pestañas
	GS.add_item("vale_atalaya", 40)
	GS.add_item("ficha_villamuralla", 25)
	w.hud.open_station(st)
	await _shot("%s/3_con_monedas.png" % out)
	var sp: Node = w.hud._station_panel
	sp.tab = "Cambio"
	sp.selected = 0
	sp.refresh()
	await _shot("%s/4_cambio.png" % out)
	get_tree().quit()
