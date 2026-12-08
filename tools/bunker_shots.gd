extends Node
## Fotos del búnker de la Base Centinela y de la torreta casera del refugio.
##   xvfb-run ... res://tools/bunker_shots.tscn -- <dir>

var out := "/tmp"
var w: Node3D


func _shot(path: String) -> void:
	for i in 14:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("foto ", path)


func _cam(from: Vector3, at: Vector3, fov := 50.0) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.far = 500
	add_child(cam)
	cam.global_position = from
	cam.look_at(at, Vector3.UP)
	cam.make_current()
	return cam


func _zone(id: String, at := Vector3.INF) -> void:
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
	if at != Vector3.INF:
		w.player.global_position = at
		w.player.reset_physics_interpolation()
		w.camera.global_position = at + w.CAM_OFF * w.zoom()


func _put(p: Vector3, face: Vector3) -> void:
	w.player.global_position = p
	w.player.reset_physics_interpolation()
	if w.player.has_method("face_to"):
		w.player.face_to(face)
	w.camera.global_position = p + w.CAM_OFF * w.zoom()


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	out = args[0] if args.size() > 0 else "/tmp"
	GS.save_path = "user://bunker_shots.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	GS.new_game()
	GS.invulnerable = 99999.0
	# 1: la escotilla en la Base Centinela
	var hp_: Array = DB.maps["centinela"]["bunker_hatch"]
	var hatch := Vector3(float(hp_[0]), 0, float(hp_[1]))
	await _zone("centinela", hatch + Vector3(0, 0, 2.2))
	for c in get_tree().get_nodes_in_group("creature"):
		c.global_position = Vector3(50, 0, 50)
	await _shot("%s/1_escotilla.png" % out)
	# 2: planta -1 desde arriba
	await _zone("bunker_1")
	for c in get_tree().get_nodes_in_group("creature"):
		c.set_physics_process(false)
		c.set_process(false)
	w.hud.visible = false
	var cam := _cam(Vector3(0, 46, 14), Vector3(0, 0, 0), 55)
	await _shot("%s/2_planta1_plano.png" % out)
	cam.queue_free()
	w.camera.make_current()
	w.hud.visible = true
	# 3: entrada, como se juega
	await _shot("%s/3_planta1_entrada.png" % out)
	# 4: la puerta verde (con el botón)
	var door: Node3D = get_tree().get_nodes_in_group("key_door")[0]
	_put(door.global_position - door.global_basis.z * 1.8, door.global_position)
	await _shot("%s/4_puerta_verde.png" % out)
	# 5: el soldado caído con la tarjeta
	for b in get_tree().get_nodes_in_group("container"):
		if b.id == "soldado_caido_verde":
			_put(b.global_position + Vector3(0, 0, 2.2), b.global_position)
	await _shot("%s/5_soldado_tarjeta.png" % out)
	# 6: planta -2 con blindados
	await _zone("bunker_2")
	for c in get_tree().get_nodes_in_group("creature"):
		if c.kind == "blindado":
			_put(c.global_position + Vector3(-1.5, 0, 3.0), c.global_position)
			break
	for i in 30:
		await get_tree().physics_frame
	await _shot("%s/6_planta2.png" % out)
	# 7: planta -3: cámara acorazada abierta con la caja fuerte
	await _zone("bunker_3")
	for c in get_tree().get_nodes_in_group("creature"):
		c.global_position = Vector3(0, -50, 0)
		c.set_physics_process(false)
	GS.add_item("tarjeta_roja", 1)
	get_tree().get_nodes_in_group("key_door")[0].interact(w.player)
	for b in get_tree().get_nodes_in_group("container"):
		if b.id == "caja_fuerte":
			_put(b.global_position + Vector3(2.4, 0, 0), b.global_position)
	await _shot("%s/7_camara_acorazada.png" % out)
	# 8: el sargento de la -3
	await _zone("bunker_3")
	for c in get_tree().get_nodes_in_group("creature"):
		if c.kind == "sargento":
			_put(c.global_position + Vector3(2.0, 0, 3.5), c.global_position)
			c.set_physics_process(false)
	await _shot("%s/8_sargento.png" % out)
	# 9: torreta casera en el refugio disparando
	await _zone("refugio", Vector3(4, 0, 6))
	for c in get_tree().get_nodes_in_group("creature"):
		c.global_position = Vector3(42, 0, 42)
		c.home = c.global_position
	var tu: Node3D = w.base._spawn_station("torreta_casera", 2, w.base.ckey(Vector2i(0, 0)), 0)
	tu.fuel = 20.0
	var vg: Node3D = w.base._spawn_station("puesto_vigia", 2, w.base.ckey(Vector2i(3, -2)), 0)
	vg.fuel = 20.0
	for k in 2:
		var z: Node3D = w._spawn_event_zombie("infectado", Vector3(-7 + k * 2.5, 0, -7 + k), "prueba")
		z.hp = 9999.0
		z.set_physics_process(false)   # quietos para la foto (la torreta les dispara igual)
	for i in 50:
		await get_tree().physics_frame
	w.hud.visible = false
	cam = _cam(Vector3(5.5, 4.2, 6.5), Vector3(-2.5, 1.6, -2.5), 55)
	for i in 60:
		await get_tree().physics_frame
		if tu.guard._cd > tu.guard.interval - 0.08:
			break
	await _shot("%s/9_torreta.png" % out)
	get_tree().quit()
