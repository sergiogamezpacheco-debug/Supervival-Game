extends Node
## Fotos de los arreglos: paredes de los tres niveles (la de hormigón con ladrillos), puerta abierta, el personaje
## pegado a una pared, el gesto de mirar al muerto con el trozo de mapa, los gritos de La Atalaya y el generador.
##   xvfb-run ... res://tools/arreglos_shots.tscn -- <dir>

var out := "/tmp/arreglos"
var w: Node3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	GS.save_path = "user://arreglos_shots.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	SFX.settings["dev_free_build"] = true
	w = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	await _wait(10)
	for c in get_tree().get_nodes_in_group("creature"):
		c.queue_free()
	var base: Node3D = w.base
	var pp := Vector3(1, 0, 1)
	# tres casillas con paredes de madera, piedra y hormigón (y una puerta abierta)
	for k in 3:
		var c := Vector2i(1 + k, 2)
		base.place("cimiento", c, 0, 0, pp)
		var wall: Node3D = base.place("pared", c, 0, 0, pp)
		if wall:
			wall.set_tier(k)
	base.place("cimiento", Vector2i(4, 2), 0, 0, pp)
	var door: Node3D = base.place("puerta", Vector2i(4, 2), 0, 0, pp)
	if door:
		door.set_tier(2)
		door.interact(w.player)
	var c0: Vector3 = base.cell_center(Vector2i(2, 2))
	var cam := Camera3D.new()
	cam.fov = 45
	add_child(cam)
	cam.global_position = c0 + Vector3(1.0, 3.2, 7.5)
	cam.look_at(c0 + Vector3(1.0, 1.0, -1.0), Vector3.UP)
	cam.make_current()
	w.hud.visible = false
	await _shot("1_paredes")
	# de cerca, la de hormigón
	var c3: Vector3 = base.cell_center(Vector2i(3, 2))
	cam.global_position = c3 + Vector3(0.6, 1.6, 3.2)
	cam.look_at(c3 + Vector3(0, 1.3, -1.0), Vector3.UP)
	await _shot("2_pared_hormigon")
	cam.queue_free()
	w.camera.make_current()
	w.hud.visible = true
	# el personaje empujando contra la pared
	w.player.global_position = c0 + Vector3(0, 0, 0.2)
	w.player.reset_physics_interpolation()
	for i in 40:
		w.player.move_input = Vector2(0, -1)
		await get_tree().physics_frame
	w.player.move_input = Vector2.ZERO
	print("distancia a la pared: ", w.player.global_position.z - (c0.z - 1.0))
	await _shot("3_contra_la_pared")
	# los gritos de La Atalaya
	w.alert_scene("Se oyen gritos de socorro provenientes de la arboleda")
	await get_tree().create_timer(2.0).timeout
	await _shot("4_gritos")
	# el gesto de mirar al muerto
	w.player.play_scene("Fixing_Kneeling", 2.6)
	w.player.say("Vaya, parece una parte del mapa", 3.5)
	await get_tree().create_timer(1.2).timeout
	await _shot("5_trozo_mapa")
	get_tree().quit()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("captura ", name)
