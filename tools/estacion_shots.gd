extends Node
## Fotos de la Estación de tren y la Central Nuclear: vista general, la locomotora averiada y arreglada, hablando con
## el maquinista, el taller, la Central desde arriba, un charco radiactivo con el traje NBQ y el sótano del reactor.
##   xvfb-run ... res://tools/estacion_shots.tscn -- <dir>

var out := "/tmp"
var w: Node3D


func _shot(path: String) -> void:
	for i in 14:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("foto ", path)


func _zone(id: String) -> void:
	if w:
		w.queue_free()
		for i in 3:
			await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.current_map = id
	w = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	for i in 10:
		await get_tree().process_frame
	for i in 3:
		await get_tree().physics_frame   # que se vistan (llagas, púas)
	for c in get_tree().get_nodes_in_group("creature"):
		c.set_physics_process(false)
		if c._model is CharacterModel:
			Infected.dress(c._model)


func _put(p: Vector3) -> void:
	w.player.global_position = p
	w.player.reset_physics_interpolation()
	w.camera.global_position = p + w.CAM_OFF * w.zoom()


func _air(from: Vector3, to: Vector3, path: String) -> void:
	w.hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 50
	cam.far = 400
	add_child(cam)
	cam.global_position = from
	cam.look_at(to, Vector3.UP)
	cam.make_current()
	await _shot(path)
	cam.queue_free()
	w.camera.make_current()
	w.hud.visible = true


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	out = args[0] if args.size() > 0 else "/tmp"
	GS.save_path = "user://estacion_shots.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	GS.new_game()
	GS.invulnerable = 99999.0
	GS.map_pieces = 3
	GS.rail = {}
	await _zone("estacion")
	for c in get_tree().get_nodes_in_group("creature"):
		if c.global_position.distance_to(Vector3(0, 0, -6)) < 25.0:
			c.global_position = Vector3(-55, 0, 55)
	# 1: vista general de la estación
	await _air(Vector3(20, 34, 34), Vector3(-2, 0, -8), "%s/1_estacion.png" % out)
	# 2: la locomotora averiada desde el andén
	await _air(Vector3(16, 5.5, 4), Vector3(4, 2, -6), "%s/2_locomotora_averiada.png" % out)
	# 3: hablando con Teodoro
	var loco: Node3D = get_tree().get_nodes_in_group("locomotive")[0]
	_put(Locomotive.platform_spot(Vector3(8, 0, -6)))
	loco.interact(w.player)
	await _shot("%s/3_maquinista.png" % out)
	w.hud.close_panels()
	# 4: el taller y la locomotora de maniobras
	await _air(Vector3(46, 16, 22), Vector3(38, 0, -4), "%s/4_taller.png" % out)
	# 5: vagones volcados
	_put(Vector3(-17, 0, -22))
	await _shot("%s/5_volcados.png" % out)
	# 6: la locomotora arreglada (faros y humo)
	GS.rail = {"stage": 4, "fuel": 20, "at": "estacion"}
	loco.refresh()
	await _air(Vector3(18, 5, 2), Vector3(6, 2.5, -6), "%s/6_locomotora_arreglada.png" % out)
	# 7: la Central desde arriba
	GS.rail["at"] = "central"
	await _zone("central")
	for c in get_tree().get_nodes_in_group("creature"):
		if c.global_position.distance_to(Vector3(-22, 0, 32)) < 20.0 or c.global_position.distance_to(Vector3(24, 0, -30)) < 14.0:
			c.global_position = Vector3(-60, 0, -60)
	await _air(Vector3(-10, 55, 70), Vector3(4, 0, -16), "%s/7_central.png" % out)
	# 8: en el andén de la Central
	_put(Locomotive.platform_spot(Vector3(-22, 0, 30)))
	await _shot("%s/8_anden_central.png" % out)
	# 9: con traje NBQ y contador en un charco radiactivo
	for id in ["traje_nbq", "mascara_gas"]:
		GS.add_item(id, 1)
		for i in GS.slots.size():
			if GS.slots[i] != null and GS.slots[i]["id"] == id:
				GS.wear_slot(i)
				break
	w.player.refresh_look()
	GS.add_item("contador_geiger", 1)
	GS.rad = 37.0
	_put(Vector3(22, 0, -27))
	await _shot("%s/9_charco.png" % out)
	# 10: un grupo de mutantes
	var muts := get_tree().get_nodes_in_group("creature").filter(func(c): return c.kind == "mutante")
	if not muts.is_empty():
		_put(muts[0].global_position + Vector3(0, 0, 4))
		await _shot("%s/10_mutantes.png" % out)
		var mp: Vector3 = muts[0].global_position
		await _air(mp + Vector3(1.2, 1.9, 2.6), mp + Vector3(0, 1.0, 0), "%s/10b_mutante_cerca.png" % out)
		var pp: Vector3 = w.player.global_position
		await _air(pp + Vector3(1.2, 1.6, 2.4), pp + Vector3(0, 1.0, 0), "%s/10c_traje_nbq.png" % out)
		w.player._visual.rotation.y = 0.0
		await _air(pp + Vector3(0.3, 1.6, -1.6), pp + Vector3(0, 1.4, 0), "%s/10d_mascara.png" % out)
	# 11: el sótano del reactor con el alfa
	await _zone("central_reactor")
	for c in get_tree().get_nodes_in_group("creature"):
		if c.kind == "mutante_alfa":
			_put(c.global_position + Vector3(-1.5, 0, 3.5))
	await _shot("%s/11_reactor.png" % out)
	get_tree().quit()
