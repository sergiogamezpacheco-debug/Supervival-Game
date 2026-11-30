extends Node
## Capturas: cuadra de La Atalaya, caballo que te sigue, su ventana, montado (barras bajo las tuyas),
## vecinos trabajando y el recinto de los supervivientes de la Base Centinela.
##   xvfb-run ... res://tools/caballo_shots.tscn -- <carpeta>

var out := "/tmp/caballo_shots"
var w: Node3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	GS.save_path = "user://caballo_shots.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.trust["atalaya"] = 30
	GS.current_map = "atalaya"
	w = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	await _wait(10)
	for c in get_tree().get_nodes_in_group("creature"):
		c.queue_free()
	_stand(Vector3(12.5, 0, 14.5))
	await _wait(8)
	await _shot("1_cuadra")
	var stall := get_tree().get_nodes_in_group("horse").filter(func(h): return h.mode == "stall")
	stall[0].interact(w.player)
	w.horse_node = stall[0]
	GS.add_item("hortalizas", 4)
	GS.add_item("agua_sucia", 2)
	GS.add_item("piedra", 12)
	GS.horse_put(0)
	_stand(Vector3(4, 0, 6))
	await _wait(40)
	await _shot("2_te_sigue")
	w.hud.open_horse()
	await _wait(12)
	await _shot("3_ventana_caballo")
	w.hud._horse_panel.mount_btn.pressed.emit()
	await _wait(4)
	for i in 40:
		w.player.move_input = Vector2(-0.6, -0.8)
		await get_tree().physics_frame
	w.player.move_input = Vector2.ZERO
	await _wait(4)
	await _shot("4_montado")
	w.dismount_horse()
	_stand(Vector3(-18, 0, 13))
	await _wait(8)
	await _shot("5_lenador")
	_stand(Vector3(18.5, 0, 6))
	await _wait(8)
	await _shot("6_herrero")
	# Base Centinela
	w.queue_free()
	await _wait(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.horse = {}
	GS.current_map = "centinela"
	w = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	await _wait(10)
	_stand(Vector3(14.5, 0, 2.5))
	for c in get_tree().get_nodes_in_group("creature"):
		c.process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(8)
	await _shot("7_recinto_cerrado")
	for c in get_tree().get_nodes_in_group("creature"):
		c.hp = 0.0
		c.visible = false
	w._check_camp_cleared()
	await _wait(50)
	_stand(Vector3(14.5, 0, -9))
	await _wait(8)
	await _shot("8_recinto_abierto")
	get_tree().quit()


func _stand(p: Vector3) -> void:
	w.player.global_position = p
	w.player._visual.rotation.y = 0.0
	w.player.reset_physics_interpolation()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("captura ", name)
