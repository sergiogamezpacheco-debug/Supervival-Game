extends Node
## Fotos del perro de compañía: herido en el camino, siguiéndote, ladrando y marcando, mordiendo, escarbando un alijo,
## su ventana y tumbado.
##   xvfb-run ... res://tools/perro_shots.tscn -- <dir>

var out := "/tmp"
var w: Node3D


func _shot(path: String) -> void:
	for i in 14:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("foto ", path)


func _cam(from: Vector3, at: Vector3, fov := 45.0) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.far = 300
	add_child(cam)
	cam.global_position = from
	cam.look_at(at, Vector3.UP)
	cam.make_current()
	return cam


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
	for c in get_tree().get_nodes_in_group("creature"):
		c.global_position = Vector3(300, 0, 300)
		c.home = c.global_position


func _put(p: Vector3) -> void:
	w.player.global_position = p
	w.player.reset_physics_interpolation()
	w.camera.global_position = p + w.CAM_OFF * w.zoom()


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	out = args[0] if args.size() > 0 else "/tmp"
	GS.save_path = "user://perro_shots.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	GS.new_game()
	GS.invulnerable = 99999.0
	# 1: herido junto al camino
	await _zone("r_refugio_arboleda")
	var d: Node3D = w._maybe_hurt_dog(true)
	_put(d.global_position + Vector3(-1.6, 0, 1.4))
	await _shot("%s/1_perro_herido.png" % out)
	GS.add_item("venda", 3)
	GS.add_item("carne_cruda", 3)
	d.interact(w.player)
	# 2: te sigue (de cerca)
	await _zone("arboleda")
	d = w.dog_node
	_put(Vector3(2, 0, 2))
	d.global_position = Vector3(0.6, 0, 3.2)
	d.reset_physics_interpolation()
	w.hud.visible = false
	var cam := _cam(Vector3(4.5, 2.2, 6.5), Vector3(1.2, 0.6, 2.6), 40)
	await _shot("%s/2_te_sigue.png" % out)
	cam.queue_free()
	w.camera.make_current()
	w.hud.visible = true
	# 3: ladra y marca
	_put(Vector3(2, 0, 2))
	d.global_position = Vector3(1, 0, 3)
	d.reset_physics_interpolation()
	var z: Node3D = w._spawn_event_zombie("infectado", Vector3(-8, 0, -6), "prueba")
	z.hp = 9999.0
	z.set_physics_process(false)
	for i in 20:
		await get_tree().physics_frame
	await _shot("%s/3_ladra_y_marca.png" % out)
	# 4: muerde
	z.global_position = Vector3(0.5, 0, 0.5)
	z.aware = true
	for i in 90:
		await get_tree().physics_frame
	w.hud.visible = false
	cam = _cam(Vector3(4.0, 2.6, 4.5), Vector3(0.6, 0.6, 0.8), 40)
	await _shot("%s/4_muerde.png" % out)
	cam.queue_free()
	w.camera.make_current()
	w.hud.visible = true
	z.take_damage(999999.0)
	# 5: escarba y deja un alijo
	GS.dog["dug"] = {}
	w.dog_track()
	d.dig_at = Vector3(4, 0, -2)
	for i in 120:
		await get_tree().physics_frame
	w.hud.visible = false
	cam = _cam(Vector3(7.0, 2.8, 1.5), Vector3(4, 0.3, -2), 40)
	await _shot("%s/5_escarba.png" % out)
	for i in 200:
		await get_tree().physics_frame
		if d.mode != "track":
			break
	for i in 20:
		await get_tree().physics_frame
	await _shot("%s/6_alijo.png" % out)
	cam.queue_free()
	w.camera.make_current()
	w.hud.visible = true
	# 6: su ventana
	w.hud.open_dog(d)
	await _shot("%s/7_ventana_perro.png" % out)
	w.hud.close_panels()
	# 7: tumbado
	d.take_hit(999.0)
	_put(d.global_position + Vector3(-1.4, 0, 1.2))
	await _shot("%s/8_herido_en_combate.png" % out)
	get_tree().quit()
