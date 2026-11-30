extends Node
## Fotos del asedio de los Chatarreros (coches blindados, restos con el mapa), la puerta con botón, El Desguace,
## la emboscada de una exploración y el rastro del nieto de Rosa.
##   xvfb-run ... res://tools/asedio_shots.tscn -- <dir>

var out := "/tmp"
var w: Node3D


func _shot(path: String) -> void:
	for i in 14:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("foto ", path)


func _load(map_id: String, from := "") -> void:
	if w:
		w.queue_free()
		for i in 3:
			await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.current_map = map_id
	GS.route_from = from
	w = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	for i in 10:
		await get_tree().process_frame


func _cam(from: Vector3, at: Vector3, fov := 50.0) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.far = 500
	add_child(cam)
	cam.global_position = from
	cam.look_at(at, Vector3.UP)
	cam.make_current()
	return cam


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	out = args[0] if args.size() > 0 else "/tmp"
	GS.save_path = "user://asedio_shots.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	GS.new_game()
	GS.invulnerable = 9999.0
	GS.events = {"rescate_atalaya": {"done": true}}
	GS.map_pieces = 2
	GS.trust = {"atalaya": 40}
	GS.missions = {"senales_oeste": {"state": "done", "t": GS.now()}}
	GS.accept_mission("asedio_chatarreros")
	await _load("atalaya")
	# la puerta con su botón
	w.player.global_position = w._town_gate.center + Vector3(1.0, 0, -3.0)
	w.player.reset_physics_interpolation()
	await _shot("%s/1_puerta_boton.png" % out)
	# llegan los coches
	w._update_siege(20.0)
	w._update_siege(1.0)
	var cars := get_tree().get_nodes_in_group("vehicle")
	for c in cars:
		c.global_position = c.goal + Vector3(0, 0, 5)
	for i in 90:
		await get_tree().physics_frame
	w.player.global_position = Vector3(0, 0, 12)
	w.player.reset_physics_interpolation()
	w.hud.visible = false
	var cam := _cam(Vector3(0, 16, 50), Vector3(0, 1, 26))
	await _shot("%s/2_asedio.png" % out)
	cam.queue_free()
	var mcar: Node3D = cars.filter(func(c): return c.carries_map)[0]
	cam = _cam(mcar.global_position + Vector3(5.5, 3.2, 5.5), mcar.global_position + Vector3(0, 1.2, 0), 45)
	await _shot("%s/3_coche_blindado.png" % out)
	cam.queue_free()
	mcar.take_damage(99999.0)
	cam = _cam(mcar.global_position + Vector3(5.0, 4.5, 6.0) if is_instance_valid(mcar) else Vector3(-7, 5, 38), Vector3(-7, 1, 31), 50)
	await _shot("%s/4_restos.png" % out)
	cam.queue_free()
	w.camera.make_current()
	w.hud.visible = true
	# El Desguace
	GS.map_pieces = 3
	GS.missions = {}
	await _load("desguace")
	for c in get_tree().get_nodes_in_group("creature"):
		c.process_mode = Node.PROCESS_MODE_DISABLED
	w.hud.visible = false
	cam = _cam(Vector3(0, 85, 95), Vector3(0, 0, -8), 50)
	await _shot("%s/5_desguace_vista.png" % out)
	cam.global_position = Vector3(0, 14, 62)
	cam.look_at(Vector3(0, 2, 30), Vector3.UP)
	await _shot("%s/6_desguace_puerta.png" % out)
	cam.global_position = Vector3(-6, 12, -22)
	cam.look_at(Vector3(0, 0, -40), Vector3.UP)
	await _shot("%s/7_desguace_nave.png" % out)
	cam.global_position = Vector3(30, 9, 2)
	cam.look_at(Vector3(20, 0, 10), Vector3.UP)
	await _shot("%s/8_desguace_garaje.png" % out)
	cam.queue_free()
	w.camera.make_current()
	w.hud.visible = true
	w.player.global_position = Vector3(0, 0, -40)
	w.player.reset_physics_interpolation()
	await _shot("%s/9_desguace_dentro.png" % out)
	# emboscada en la Carretera del Desguace
	GS.missions = {"asedio_chatarreros": {"state": "done", "t": GS.now()}}
	GS.trust = {"atalaya": 50}
	GS.accept_mission("ojos_desguace")
	await _load("r_centinela_desguace", "centinela")
	w.player.global_position = w._ambush["pos"] + Vector3(0, 0, 9)
	w.player.reset_physics_interpolation()
	await _shot("%s/10_exploracion_humo.png" % out)
	w.player.global_position = w._ambush["pos"] + Vector3(0, 0, 3)
	w.player.reset_physics_interpolation()
	w._update_ambush()
	for i in 60:
		await get_tree().physics_frame
	await _shot("%s/11_emboscada.png" % out)
	# el rastro del nieto de Rosa
	GS.missions = {}
	GS.trust = {"atalaya": 20}
	GS.accept_mission("vecino_desaparecido")
	await _load("bosque")
	var rastro: Node3D = w.get_node("Rastro")
	var mid: Vector3 = rastro.get_child(rastro.get_child_count() / 2).global_position
	w.player.global_position = mid
	w.player.reset_physics_interpolation()
	await _shot("%s/12_rastro.png" % out)
	get_tree().quit()
