extends Node
## Fotos de la pantalla de carga: antes de cambiar de escena (Montando la zona) y en la zona nueva mientras prepara
## los efectos, para una zona, un camino y la Central.
##   xvfb-run ... res://tools/carga_shots.tscn -- <dir>

var out := "/tmp/carga"
var w: Node3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	GS.save_path = "user://carga_shots.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.map_pieces = 3
	await _zone("refugio", false)
	w.hud.show_loading("", "estacion")
	await _shot("1_montando_estacion")
	w.hud.show_loading("", "r_via_puerto_estacion")
	await _shot("2_montando_camino")
	await _zone("central", true)
	for i in 30:
		if w.hud.loading and w.hud.loading._stage.text.begins_with("Preparando") and not w.hud.loading._stage.text.ends_with(" 55 %"):
			break
		await get_tree().process_frame
	await _shot("3_central_preparando_efectos")
	for i in 60:
		await get_tree().process_frame
		if w.hud.loading == null:
			break
	await _shot("4_central_ya_dentro")
	get_tree().quit()


func _zone(id: String, arrive: bool) -> void:
	if w:
		w.queue_free()
		for i in 3:
			await get_tree().process_frame
	GS.current_map = id
	GS.zone_change = arrive
	w = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	if not arrive:
		for i in 2:
			await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("captura ", name)
