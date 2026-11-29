extends Node
## Capturas de las misiones (no se exporta en el APK): mapa, ficha de la misión y ventana de hablar con retrato.
##   xvfb-run ... res://tools/propuestas_mision.tscn -- <carpeta>
## Saca: el apartado «Misiones» de la ficha de la zona en el mapa, la ficha de una misión y la
## ventana de hablar con la cara y el torso de quien te habla.

const INK := Color("2b2418")
const PAPER := Color("e8d6b0")
const RED := Color("8c1c12")

var out := "/tmp/propuestas"
var world: Node3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	GS.save_path = "user://propuestas_save.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.map_pieces = 2
	GS.current_map = "atalaya"
	world = load("res://scenes/main.tscn").instantiate()
	add_child(world)
	await _wait(10)
	for c in get_tree().get_nodes_in_group("creature"):
		c.process_mode = Node.PROCESS_MODE_DISABLED
	GS.accept_mission("medicinas_gasolinera")
	var hud: CanvasLayer = world.hud
	GS.add_item("botiquin_ines", 1)   # ya cogido: los dos primeros pasos salen tachados
	# 1) mapa: apartado «Misiones» bajo «Estás aquí» (las de La Atalaya, la de en curso en tarjeta)
	hud.map_btn.pressed.emit()
	await _wait(8)
	await _shot("1_mapa_misiones_atalaya")
	# 2) al tocar la misión: su ficha
	hud._map_missions.find_child("Mision_medicinas_gasolinera", true, false).pressed.emit()
	await _wait(6)
	await _shot("2_ficha_mision")
	hud.close_mission_sheet()
	# 3) otra zona: la Base Centinela (allí está el objetivo de la de Tomás)
	GS.trust["atalaya"] = 6
	GS.accept_mission("herramientas_centinela")
	hud._refresh_map()
	hud._select_map("centinela")
	await _wait(6)
	await _shot("3_mapa_misiones_centinela")
	hud.close_panels()
	# 3) ventana de hablar con retrato
	var ines: Node3D = null
	for n in get_tree().get_nodes_in_group("npc"):
		if str(n.info.get("id", "")) == "rosa":
			ines = n
	hud.open_dialog(ines)
	await _wait(20)
	await _shot("4_hablar_con_retrato")
	hud.close_panels()
	get_tree().quit()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("captura ", name)


func _paper(fill := PAPER, border := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = INK
	s.set_border_width_all(border)
	s.set_content_margin_all(12)
	return s


func _label(t: String, size: int, col := INK) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


## Sello rojo de misión (círculo con «!»), el mismo en la leyenda y en el mapa.
func _seal(size: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.draw.connect(func():
		var r := size / 2.0
		c.draw_circle(Vector2(r, r), r, RED)
		c.draw_arc(Vector2(r, r), r - 3, 0, TAU, 24, PAPER, 2.0, true)
		c.draw_rect(Rect2(r - 2.5, r * 0.45, 5, r * 0.75), PAPER)
		c.draw_circle(Vector2(r, r * 1.5), 3.0, PAPER))
	return c


func _icon(id: String, s: int) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = DB.item_icon(id)
	ic.custom_minimum_size = Vector2(s, s)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return ic
