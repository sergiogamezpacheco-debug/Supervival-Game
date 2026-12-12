extends Node
## Capturas del arco: apuntando, tensando a medias (aro que se llena en rojo) y a tope.
##   xvfb-run ... res://tools/bow_shots.tscn -- <carpeta>

var out := "/tmp/arco"
var w: Node3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	GS.save_path = "user://bow_shots_save.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	w = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	await _wait(10)
	for c in get_tree().get_nodes_in_group("creature"):
		c.queue_free()
	GS.hand = GS.make_item("arco_recurvo")
	GS.hand["mag"] = 1
	GS.add_item("flecha", 12)
	GS.inventory_changed.emit()
	w.player.global_position = Vector3(4, 0, 14)
	w.player._visual.rotation.y = 0.0
	w.player.reset_physics_interpolation()
	var c = load("res://scripts/world/creature.gd").new()
	c.setup("infectado")
	c.data = c.data.duplicate()
	c.data["speed"] = 0.0
	w.add_child(c)
	c.global_position = w.player.global_position + Vector3(1, 0, -6)
	await _wait(8)
	await _shot("1_apuntando")
	# mantener pulsado: se tensa (línea roja en el botón) y al llegar a tope sale la flecha
	w.hud.action_button.held = true
	var got_half := false
	for i in 400:
		await get_tree().physics_frame
		var p: float = w.player.draw_progress()
		if not got_half and p >= 0.45:
			got_half = true
			await _shot("2_tensando_mitad")
		elif got_half and p >= 0.88:
			await _shot("3_casi_a_tope")
			break
	w.hud.action_button.held = false
	await _wait(3)
	await _shot("4_soltado")
	get_tree().quit()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("captura ", name)
