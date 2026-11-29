extends Node
## Propuestas (no se exporta en el APK): misiones en el mapa y ventana de misión con retrato.
##   xvfb-run ... res://tools/propuestas_mision.tscn -- <carpeta>
## Saca: mapa con el apartado «Misiones» en la leyenda, la ficha de la misión al tocarlo y la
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
	# 1) mapa con el apartado de misiones en la leyenda
	hud.map_btn.pressed.emit()
	await _wait(6)
	var legend := _legend_box(hud)
	await _wait(4)
	await _shot("1_mapa_leyenda_misiones")
	# 2) al tocar la misión: ficha del mismo estilo que el mapa
	var sheet := _mission_sheet(hud, "medicinas_gasolinera")
	await _wait(4)
	await _shot("2_ficha_mision")
	sheet.queue_free()
	legend.queue_free()
	hud.close_panels()
	# 3) ventana de hablar con retrato
	var ines: Node3D = null
	for n in get_tree().get_nodes_in_group("npc"):
		if str(n.info.get("id", "")) == "rosa":
			ines = n
	var dlg := _portrait_dialog(hud, ines, "fotos_familia")
	await _wait(20)
	await _shot("3_hablar_con_retrato")
	dlg.queue_free()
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


## Apartado «Misiones» de la leyenda: abajo del todo, con la que llevas en curso (se toca).
func _legend_box(hud: CanvasLayer) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _paper())
	box.position = Vector2(24, 470)
	box.size = Vector2(380, 0)
	hud._map_panel.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	box.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(_seal(30))
	head.add_child(_label("Misiones", 24))
	v.add_child(head)
	var sep := ColorRect.new()
	sep.color = Color(INK, 0.5)
	sep.custom_minimum_size = Vector2(0, 2)
	v.add_child(sep)
	v.add_child(_label("En curso:", 16, Color("5a4a32")))
	var b := Button.new()
	b.custom_minimum_size = Vector2(352, 78)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color("dcc595")
	bs.border_color = RED
	bs.set_border_width_all(2)
	bs.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", bs)
	v.add_child(b)
	var row := HBoxContainer.new()
	row.position = Vector2(10, 8)
	row.add_theme_constant_override("separation", 10)
	b.add_child(row)
	var ic := TextureRect.new()
	ic.texture = DB.item_icon("botiquin_ines")
	ic.custom_minimum_size = Vector2(56, 56)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(ic)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -2)
	tv.add_child(_label("Medicinas de la gasolinera", 18))
	tv.add_child(_label("Inés · tienda de la gasolinera", 15, Color("5a4a32")))
	tv.add_child(_label("Toca para ver los detalles  ›", 14, RED))
	row.add_child(tv)
	# en el papel: el sello sobre la gasolinera y una línea de puntos desde La Atalaya
	var at: Vector2 = hud._map_pos("atalaya")
	var v2: Rect2 = hud.MAP_VIEWS[2]
	var gas: Vector2 = (Vector2(0.325, 0.545) - v2.position) / v2.size * hud.MAP_SIZE
	var line := Control.new()
	line.size = hud.MAP_SIZE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.draw.connect(func():
		var n := 22
		for k in range(0, n, 2):
			line.draw_line(at.lerp(gas, float(k) / n), at.lerp(gas, float(k + 1) / n), RED, 3.0, true))
	hud._map_area.add_child(line)
	var seal := _seal(36)
	seal.position = gas - Vector2(18, 44)
	hud._map_area.add_child(seal)
	box.tree_exiting.connect(func():
		line.queue_free()
		seal.queue_free())
	return box


## Ficha de la misión: mesa de madera y hoja de papel como el mapa.
func _mission_sheet(hud: CanvasLayer, id: String) -> Control:
	var m: Dictionary = DB.missions[id]
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud._root.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color("2b1d13")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var sheet := PanelContainer.new()
	var ss := _paper(PAPER, 3)
	ss.set_content_margin_all(26)
	ss.shadow_color = Color(0, 0, 0, 0.5)
	ss.shadow_size = 10
	sheet.add_theme_stylebox_override("panel", ss)
	sheet.position = Vector2(40, 24)
	sheet.size = Vector2(1200, 672)
	root.add_child(sheet)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	sheet.add_child(cols)
	# izquierda: historia y objetivos
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 640
	left.add_theme_constant_override("separation", 10)
	cols.add_child(left)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(_seal(44))
	head.add_child(_label(str(m["title"]), 34))
	left.add_child(head)
	left.add_child(_label("Te la encargó Inés, la doctora · La Atalaya", 18, Color("5a4a32")))
	var story := _label("«" + str(m["text"]) + "»", 19, Color("3d3222"))
	story.autowrap_mode = TextServer.AUTOWRAP_WORD
	story.custom_minimum_size.x = 620
	left.add_child(story)
	left.add_child(_label("Qué tienes que hacer", 22))
	for step in [["✓", "Hablar con Inés en La Atalaya", true],
			["", "Ir a la tienda de la gasolinera (Carretera Vieja, entre el refugio y la Base Centinela)", false],
			["", "Coger el botiquín de Inés: está en un bulto con bengala roja", false],
			["", "Volver a La Atalaya y entregárselo a Inés", false]]:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 10)
		var box := PanelContainer.new()
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0, 0, 0, 0)
		bs.border_color = INK
		bs.set_border_width_all(2)
		box.add_theme_stylebox_override("panel", bs)
		box.custom_minimum_size = Vector2(28, 28)
		var tick := _label("x" if step[2] else "", 20, RED)
		tick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(tick)
		r.add_child(box)
		var t := _label(str(step[1]), 18, INK if not step[2] else Color(INK, 0.5))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD
		t.custom_minimum_size.x = 580
		r.add_child(t)
		left.add_child(r)
	left.add_child(_label("Recompensa", 22))
	var rw := HBoxContainer.new()
	rw.add_theme_constant_override("separation", 18)
	for k in m["reward"]:
		var cell := VBoxContainer.new()
		var ic := TextureRect.new()
		ic.texture = DB.item_icon(str(k))
		ic.custom_minimum_size = Vector2(64, 64)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.add_child(ic)
		var n := _label("×%d" % int(m["reward"][k]), 18)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(n)
		rw.add_child(cell)
	var tr := VBoxContainer.new()
	tr.add_child(_label("+%d" % int(m["trust"]), 30, Color("3f7d3a")))
	tr.add_child(_label("confianza", 16, Color("3f7d3a")))
	rw.add_child(tr)
	left.add_child(rw)
	# derecha: recorte del mapa con el sitio marcado
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	cols.add_child(right)
	right.add_child(_label("Dónde", 22))
	var crop := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = load("res://assets/ui/mapa_piezas_2.jpg")
	var tex_size: Vector2 = atlas.atlas.get_size()
	var v2: Rect2 = hud.MAP_VIEWS[2]
	var gas: Vector2 = (Vector2(0.325, 0.545) - v2.position) / v2.size * tex_size
	atlas.region = Rect2(gas - Vector2(230, 200), Vector2(460, 400))
	crop.texture = atlas
	crop.custom_minimum_size = Vector2(460, 400)
	crop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	right.add_child(crop)
	var frame := Panel.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0, 0, 0, 0)
	fs.border_color = INK
	fs.set_border_width_all(3)
	frame.add_theme_stylebox_override("panel", fs)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crop.add_child(frame)
	var ring := Control.new()
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.draw.connect(func():
		ring.draw_arc(Vector2(230, 200), 46, 0, TAU, 32, RED, 4.0, true)
		ring.draw_arc(Vector2(230, 200), 52, 0.3, 2.6, 16, RED, 2.0, true))
	crop.add_child(ring)
	var seal := _seal(34)
	seal.position = Vector2(213, 140)
	crop.add_child(seal)
	var where := _label("Tienda de la gasolinera · Carretera Vieja\n(tramo a pie del refugio a la Base Centinela)", 17, Color("3d3222"))
	where.autowrap_mode = TextServer.AUTOWRAP_WORD
	where.custom_minimum_size.x = 460
	right.add_child(where)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	for bt in [["Ver en el mapa", Color("4a3a24")], ["Volver", Color("7a1d14")]]:
		var b := Button.new()
		b.text = str(bt[0])
		b.custom_minimum_size = Vector2(220, 58)
		var bs := StyleBoxFlat.new()
		bs.bg_color = bt[1]
		bs.set_corner_radius_all(8)
		b.add_theme_stylebox_override("normal", bs)
		b.add_theme_color_override("font_color", Color("f1e2bc"))
		btns.add_child(b)
	right.add_child(btns)
	var close := Button.new()
	close.text = "X"
	close.position = Vector2(1208, 16)
	close.size = Vector2(56, 52)
	root.add_child(close)
	return root


## Ventana de hablar con la cara y el torso de quien te habla (modelo 3D en un recuadro).
func _portrait_dialog(hud: CanvasLayer, npc: Node3D, id: String) -> Control:
	var m: Dictionary = DB.missions[id]
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud._root.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.1, 0.11, 0.1, 0.92)
	ps.set_corner_radius_all(14)
	ps.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", ps)
	panel.position = Vector2(150, 70)
	panel.size = Vector2(980, 580)
	root.add_child(panel)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	panel.add_child(cols)
	# retrato: marco de madera con el personaje de cintura para arriba
	var portrait := PanelContainer.new()
	var fr := StyleBoxFlat.new()
	fr.bg_color = Color("3a2a1c")
	fr.border_color = Color("8a6440")
	fr.set_border_width_all(6)
	fr.set_corner_radius_all(10)
	fr.set_content_margin_all(6)
	portrait.add_theme_stylebox_override("panel", fr)
	cols.add_child(portrait)
	var pv := VBoxContainer.new()
	portrait.add_child(pv)
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(300, 400)
	svc.stretch = true
	pv.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = GS.msaa(Viewport.MSAA_2X)
	svc.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("6f8a6a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c8c0b0")
	env.ambient_light_energy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 150, 0)
	sun.light_energy = 1.3
	vp.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10, -20, 0)
	rim.light_energy = 0.5
	rim.light_color = Color("ffd9a0")
	vp.add_child(rim)
	var d: Dictionary = Npc.LOOKS.get(str(npc.role), Npc.LOOKS["vecina"])
	var model := CharacterModel.new(d["look"], {}, d["outfit"])
	model.auto_idle = true
	model.rotation.y = 0.35
	vp.add_child(model)
	var cam := Camera3D.new()
	cam.fov = 24
	vp.add_child(cam)
	cam.transform = Transform3D(Basis(), Vector3(0.1, 1.42, -2.3)).looking_at(Vector3(0, 1.3, 0), Vector3.UP)
	var name_l := _label(str(npc.display_name()), 22, Color("f3ead2"))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(name_l)
	var tl := _label("Confianza con La Atalaya: %d" % GS.trust_of("atalaya"), 16, Color("8fe36a"))
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(tl)
	# derecha: lo que dice (bocadillo), lo que pide y la recompensa
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.custom_minimum_size.x = 600
	cols.add_child(right)
	var top := HBoxContainer.new()
	var title := _label(str(m["title"]), 28, Color("f3ead2"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var x := Button.new()
	x.text = "  X  "
	top.add_child(x)
	right.add_child(top)
	var bubble := PanelContainer.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color("efe4c8")
	bs.set_corner_radius_all(14)
	bs.set_content_margin_all(16)
	bubble.add_theme_stylebox_override("panel", bs)
	var say := _label("«" + str(m["text"]) + "»", 20, Color("2b2418"))
	say.autowrap_mode = TextServer.AUTOWRAP_WORD
	say.custom_minimum_size.x = 560
	bubble.add_child(say)
	right.add_child(bubble)
	var tail := Control.new()   # pico del bocadillo hacia el retrato
	tail.custom_minimum_size = Vector2(0, 0)
	bubble.add_child(tail)
	tail.draw.connect(func():
		tail.draw_colored_polygon(PackedVector2Array([Vector2(-16, 40), Vector2(2, 28), Vector2(2, 58)]), Color("efe4c8")))
	var info := GridContainer.new()
	info.columns = 2
	info.add_theme_constant_override("h_separation", 14)
	info.add_theme_constant_override("v_separation", 8)
	for pair in [["Te pide", m["item"]], ["Dónde", ""], ["Recompensa", ""]]:
		info.add_child(_label(str(pair[0]), 18, Color(0.91, 0.86, 0.72, 0.7)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		if pair[0] == "Te pide":
			row.add_child(_icon(str(m["item"]), 44))
			row.add_child(_label(DB.item_name(str(m["item"])), 19, Color("f3ead2")))
		elif pair[0] == "Dónde":
			row.add_child(_label(str(m["where"]), 19, Color("f3ead2")))
		else:
			for k in m["reward"]:
				row.add_child(_icon(str(k), 44))
				row.add_child(_label("×%d" % int(m["reward"][k]), 19, Color("f3ead2")))
			row.add_child(_label("  +%d confianza" % int(m["trust"]), 19, Color("8fe36a")))
		info.add_child(row)
	right.add_child(info)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(sp)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 12)
	var later := Button.new()
	later.text = "AHORA NO"
	later.custom_minimum_size = Vector2(200, 60)
	btns.add_child(later)
	var ok := Button.new()
	ok.text = "ACEPTAR"
	ok.custom_minimum_size = Vector2(240, 60)
	var oks := StyleBoxFlat.new()
	oks.bg_color = Color("4f7a2e")
	oks.set_corner_radius_all(8)
	ok.add_theme_stylebox_override("normal", oks)
	btns.add_child(ok)
	right.add_child(btns)
	return root


func _icon(id: String, s: int) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = DB.item_icon(id)
	ic.custom_minimum_size = Vector2(s, s)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return ic
