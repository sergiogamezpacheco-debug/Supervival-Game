extends Node
## Fotos del Puerto de la Caleta: vista general, muelle y barco, pescando, cubierta con la escotilla, bodega y
## sala de máquinas.
##   xvfb-run ... res://tools/puerto_shots.tscn -- <dir>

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


func _put(p: Vector3) -> void:
	w.player.global_position = p
	w.player.reset_physics_interpolation()
	w.camera.global_position = p + w.CAM_OFF * w.zoom()


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	out = args[0] if args.size() > 0 else "/tmp"
	GS.save_path = "user://puerto_shots.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	GS.new_game()
	GS.invulnerable = 99999.0
	GS.map_pieces = 3
	await _zone("puerto")
	for c in get_tree().get_nodes_in_group("creature"):
		if c.global_position.distance_to(Vector3(-15, 0, 35)) < 22.0:
			c.global_position = Vector3(-55, 0, -55)
	# 1: vista general
	w.hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 50
	cam.far = 400
	add_child(cam)
	cam.global_position = Vector3(22, 30, -14)
	cam.look_at(Vector3(-6, 0, 30), Vector3.UP)
	cam.make_current()
	await _shot("%s/1_puerto.png" % out)
	# 2: el barco desde el muelle
	cam.global_position = Vector3(-27, 6.5, 24)
	cam.look_at(Vector3(-11, 1.5, 40), Vector3.UP)
	await _shot("%s/2_barco.png" % out)
	cam.queue_free()
	w.camera.make_current()
	w.hud.visible = true
	# 3: pescando al final del muelle
	GS.add_item("cana_pescar", 1)
	var spot: Node3D = get_tree().get_nodes_in_group("fish_spot")[1]
	_put(spot.global_position + Vector3(0, 0, -1.7))
	spot.interact(w.player)
	w._fish["t"] = 0.05
	for i in 20:
		await get_tree().process_frame
	await _shot("%s/3_pescando.png" % out)
	w.stop_fishing()
	# 4: cubierta con la escotilla de carga
	_put(Vector3(-10.5, 0, 41.5))
	await _shot("%s/4_cubierta.png" % out)
	# 5: bodega
	await _zone("barco_bodega")
	var a: Node3D = null
	for c in get_tree().get_nodes_in_group("creature"):
		c.set_physics_process(false)
		if c.kind == "ahogado" and a == null and c.global_position.z > -5.0:
			a = c
	_put(a.global_position + Vector3(-1.5, 0, 3.0) if a else w.player.global_position)
	await _shot("%s/5_bodega.png" % out)
	# 6: sala de máquinas con el capitán y su cofre
	await _zone("barco_maquinas")
	for c in get_tree().get_nodes_in_group("creature"):
		c.set_physics_process(false)
	for b in get_tree().get_nodes_in_group("container"):
		if b.id == "cofre_capitan":
			_put(b.global_position + Vector3(1.2, 0, -2.6))
	await _shot("%s/6_sala_maquinas.png" % out)
	get_tree().quit()
