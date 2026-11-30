extends Node
## Fotos de los encuentros (supervivientes en apuros), del rescate de Dani y de la ventana al hablar con ellos.
##   xvfb-run ... res://tools/encuentro_shots.tscn -- <dir>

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


func _look(at: Vector3, from: Vector3) -> void:
	w.player.global_position = from
	w.player.reset_physics_interpolation()
	for i in 20:
		await get_tree().physics_frame


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	out = args[0] if args.size() > 0 else "/tmp"
	GS.save_path = "user://encuentro_shots.json"
	GS.testing = true
	GS.test_events = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	GS.new_game()
	GS.trust = {}
	GS.map_pieces = 2
	# Nico huyendo en La Arboleda
	await _load("arboleda")
	var nico: Node3D = get_tree().get_nodes_in_group("ally")[0]
	for i in 40:
		await get_tree().physics_frame
	await _look(nico.global_position, nico.global_position + Vector3(1.5, 0, 4))
	await _shot("%s/1_nico_huye.png" % out)
	for c in get_tree().get_nodes_in_group("creature"):
		if c.has_meta("event"):
			c.take_damage(99999.0)
	w._update_encounters()
	nico.interact(w.player)
	await _shot("%s/2_nico_habla.png" % out)
	w.hud.close_panels()
	# La Atalaya cerrada
	GS.trust = {}
	await _load("atalaya")
	w.player.global_position = w._town_gate.center + Vector3(0, 0, 7.5)
	w.player.reset_physics_interpolation()
	await _shot("%s/3_atalaya_cerrada.png" % out)
	# la patrulla de Villamuralla rodeada en el pinar
	GS.map_pieces = 3
	GS.events = {"rescate_atalaya": {"done": true}}
	await _load("bosque")
	var sc: Array = get_tree().get_nodes_in_group("ally")
	for i in 30:
		await get_tree().physics_frame
	await _look(sc[0].global_position, sc[0].global_position + Vector3(1.5, 0, 4.5))
	await _shot("%s/4_patrulla_rodeada.png" % out)
	for c in get_tree().get_nodes_in_group("creature"):
		if c.has_meta("event"):
			c.take_damage(99999.0)
	w._update_encounters()
	sc[0].interact(w.player)
	await _shot("%s/5_patrulla_habla.png" % out)
	w.hud._dialog_box.find_child("Boton1", true, false).pressed.emit()
	# Dani en el refugio de montaña con Leo y Vera
	GS.test_events = false
	await _load("r_cantera_villamuralla", "cantera")
	var dani: Node3D = get_tree().get_nodes_in_group("ally").filter(func(a): return a.info.has("rescue_of"))[0]
	await _look(dani.global_position, dani.global_position + Vector3(0, 0, 4.5))
	await _shot("%s/6_dani_rodeado.png" % out)
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_position = dani.global_position + Vector3(0, 24, 10)
	cam.look_at(dani.global_position, Vector3.UP)
	cam.make_current()
	w.hud.visible = false
	await _shot("%s/6b_dani_alto.png" % out)
	w.hud.visible = true
	cam.clear_current()
	w.camera.make_current()
	for c in get_tree().get_nodes_in_group("creature"):
		if c.has_meta("event"):
			c.take_damage(99999.0)
	w._update_encounters()
	for i in 60:
		await get_tree().physics_frame
	dani.interact(w.player)
	await _shot("%s/7_dani_habla.png" % out)
	get_tree().quit()
