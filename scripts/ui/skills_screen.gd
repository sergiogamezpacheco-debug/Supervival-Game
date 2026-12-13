extends "res://scripts/ui/station_screen.gd"
## Habilidades del superviviente (data/skills.json), con el estilo de las estaciones: a la izquierda el resumen
## de puntos, el personaje en su pedestal y su físico; a la derecha el árbol de habilidades con sus rangos
## (rombos) y SUBIR NIVEL. Se abre tocando el nivel del HUD (y desde la ventana de Niveles).

const ROW_H := 132.0

var rows: Dictionary = {}          # id -> {"btn": Button, "pips": Array, "line": Label}
var _points: Label
var _phys: Label
var _lv_chip: Label
var _reset: Button
var _credits: Label
var _tree: VBoxContainer
var _sscroll: ScrollContainer
var _preview_vp: SubViewport
var _pivot: Node3D


func _ready() -> void:
	_cond = FontVariation.new()
	_cond.base_font = get_theme_default_font()
	_cond.variation_transform = Transform2D(Vector2(0.88, 0), Vector2(0, 1), Vector2.ZERO)
	_cond.spacing_glyph = -2
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.02, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_content = Control.new()
	_content.anchor_left = 0.5
	_content.anchor_right = 0.5
	_content.offset_left = -W / 2.0
	_content.offset_right = W / 2.0
	_content.anchor_bottom = 1.0
	add_child(_content)
	_lbl("HABILIDADES DEL SUPERVIVIENTE", 36, PAPER.darkened(0.06), Vector2(28, 18))
	var chip := Panel.new()
	chip.position = Vector2(620, 20)
	chip.size = Vector2(128, 44)
	chip.add_theme_stylebox_override("panel", _box(Color(0.1, 0.095, 0.075, 0.95), ORANGE, 22, 2))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(chip)
	_lv_chip = _lbl("Nivel 1", 24, PAPER, Vector2(620, 26))
	_lv_chip.size = Vector2(128, 32)
	_lv_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ach := _btn("LOGROS", Rect2(790, 16, 184, 54), false, 22)
	ach.pressed.connect(func():
		visible = false
		get_tree().call_group("hud", "open_achievements"))
	var unl := _btn("DESBLOQUEOS", Rect2(990, 16, 184, 54), false, 22)
	unl.pressed.connect(func():
		visible = false
		get_tree().call_group("hud", "open_levels"))
	_close = _btn("X", Rect2(1186, 14, 64, 58), false, 34)
	_close.pressed.connect(func(): visible = false)
	# izquierda: resumen
	_panel(Rect2(28, 84, 500, 616))
	var t := _lbl("RESUMEN DE PUNTOS", 26, PAPER, Vector2(28, 98))
	t.size = Vector2(500, 34)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_points = _lbl("PUNTOS DE HABILIDAD: 0", 28, ORANGE, Vector2(28, 150))
	_points.size = Vector2(500, 36)
	_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var how := _lbl("Ganas un punto cada %d niveles." % int(DB.skills.get("points_every", 2)), 18, DESC, Vector2(28, 190))
	how.size = Vector2(500, 26)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_preview()
	_phys = _lbl("", 26, DESC, Vector2(312, 330))
	_reset = _btn("REINICIAR HABILIDADES", Rect2(92, 620, 372, 62), false, 24)
	_reset.pressed.connect(func():
		var why: String = GS.skills_reset()
		if why != "":
			GS.message.emit(why)
		SFX.play("clic")
		refresh())
	_credits = _lbl("", 20, PAPER, Vector2(28, 584))
	_credits.size = Vector2(500, 28)
	_credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# derecha: árbol
	_panel(Rect2(548, 84, 704, 616))
	var t2 := _lbl("ÁRBOL DE HABILIDADES", 26, PAPER, Vector2(548, 98))
	t2.size = Vector2(704, 34)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sscroll = ScrollContainer.new()
	_sscroll.position = Vector2(560, 140)
	_sscroll.size = Vector2(680, 548)
	_sscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sscroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(_sscroll)
	_tree = VBoxContainer.new()
	_tree.add_theme_constant_override("separation", 12)
	_tree.custom_minimum_size = Vector2(668, 0)
	_sscroll.add_child(_tree)
	for id in DB.skills.get("skills", {}):
		_row(str(id))
	visible = false


func _scroll_box() -> ScrollContainer:
	return _sscroll


## Personaje en su pedestal: un SubViewport con el modelo del jugador.
func _build_preview() -> void:
	var svc := SubViewportContainer.new()
	svc.position = Vector2(48, 232)
	svc.size = Vector2(260, 345)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(svc)
	_preview_vp = SubViewport.new()
	_preview_vp.transparent_bg = true
	_preview_vp.size = Vector2i(260, 345)
	_preview_vp.own_world_3d = true
	_preview_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_preview_vp.msaa_3d = GS.msaa(Viewport.MSAA_2X)
	svc.add_child(_preview_vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.05, 3.4)
	cam.fov = 36
	_preview_vp.add_child(cam)
	cam.look_at(Vector3(0, 0.85, 0))
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 25, 0)
	_preview_vp.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 0.93, 0.8)
	env.environment.ambient_light_energy = 0.7
	_preview_vp.add_child(env)
	var base := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.75
	disc.bottom_radius = 0.8
	disc.height = 0.1
	base.mesh = disc
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("3a342a")
	base.material_override = m
	base.position.y = -0.05
	_preview_vp.add_child(base)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.66
	tor.outer_radius = 0.72
	ring.mesh = tor
	var rm := StandardMaterial3D.new()
	rm.albedo_color = ORANGE
	rm.emission_enabled = true
	rm.emission = ORANGE * 0.2
	ring.material_override = rm
	ring.position.y = 0.0
	_preview_vp.add_child(ring)
	_pivot = Node3D.new()
	_preview_vp.add_child(_pivot)


func _refresh_model() -> void:
	for c in _pivot.get_children():
		c.queue_free()
	var cm := CharacterModel.new()
	cm.look = GS.look.duplicate()
	cm.physique = GS.physique.duplicate()
	cm.outfit = GS.outfit.duplicate()
	_pivot.add_child(cm)
	_pivot.rotation_degrees.y = 180.0 + 18.0   # el modelo mira a -Z: de frente a la cámara


func _row(id: String) -> void:
	var sk: Dictionary = DB.skills["skills"][id]
	var p := Panel.new()
	p.custom_minimum_size = Vector2(668, ROW_H)
	p.add_theme_stylebox_override("panel", _box(ROW_BG, ROW_LINE, 14, 2))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tree.add_child(p)
	var frame := Panel.new()
	frame.position = Vector2(12, 12)
	frame.size = Vector2(108, 108)
	frame.add_theme_stylebox_override("panel", _box(Color(0.1, 0.12, 0.16, 1), ORANGE, 12, 3))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(frame)
	var ic := TextureRect.new()
	ic.texture = _skill_icon(str(sk.get("icon", "")))
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(20, 20)
	ic.size = Vector2(92, 92)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ic)
	_lbl(str(sk["name"]).to_upper(), 28, DESC, Vector2(134, 8), p)
	var d := _lbl(str(sk["desc"]), 18, PAPER, Vector2(134, 44), p)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.custom_minimum_size = Vector2(326, 0)
	d.size = Vector2(326, 52)
	var line := _lbl("", 16, Color(0.91, 0.86, 0.72, 0.7), Vector2(300, 100), p)
	var pips: Array = []
	for k in int(sk.get("max", 5)):
		var pip := _Pip.new()
		pip.position = Vector2(136 + k * 26, 102)
		pip.size = Vector2(22, 22)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(pip)
		pips.append(pip)
	var b := Button.new()
	b.text = "SUBIR NIVEL"
	b.position = Vector2(470, 34)
	b.size = Vector2(184, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", _cond)
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_stylebox_override("normal", _box(ORANGE, ORANGE.darkened(0.3), 14, 2))
	b.add_theme_stylebox_override("hover", _box(ORANGE, ORANGE.darkened(0.3), 14, 2))
	b.add_theme_stylebox_override("pressed", _box(ORANGE.darkened(0.15), ORANGE, 14, 2))
	b.add_theme_stylebox_override("disabled", _box(ORANGE.darkened(0.55), ROW_LINE, 14, 2))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, INK)
	b.add_theme_color_override("font_disabled_color", Color(0.75, 0.68, 0.52))
	b.pressed.connect(func():
		if dragged:
			return
		var why := GS.skill_up(id)
		if why != "":
			GS.message.emit(why)
		SFX.play("clic")
		refresh())
	p.add_child(b)
	rows[id] = {"btn": b, "pips": pips, "line": line}


func _skill_icon(name_: String) -> Texture2D:
	var path := "res://assets/icons/habilidades/%s.png" % name_
	return _tex(path) if ResourceLoader.exists(path) else DB.item_icon(name_)


func open_skills() -> void:
	_refresh_model()
	refresh()
	visible = true


func refresh() -> void:
	_lv_chip.text = "Nivel %d" % GS.level
	_points.text = "PUNTOS DE HABILIDAD: %d" % GS.skill_points()
	_phys.text = "FUERZA: %d\nRESISTENCIA: %d\nVIDA MÁX.: %d" % [1 + roundi(float(GS.physique["fuerza"]) * 9.0),
		1 + roundi(float(GS.physique["resistencia"]) * 9.0), roundi(GS.max_health())]
	var cost := int(DB.skills.get("reset_cost", 1))
	_reset.disabled = GS.skill_points_used() == 0
	_reset.text = "REINICIAR (%d CRÉDITO%s)" % [cost, "" if cost == 1 else "S"]
	_credits.text = "Créditos: %d · se ganan en asaltos, misiones y logros" % GS.credits
	for id in rows:
		var sk: Dictionary = DB.skills["skills"][id]
		var r: Dictionary = rows[id]
		var rank := GS.skill_rank(id)
		for k in r["pips"].size():
			r["pips"][k].on = k < rank
			r["pips"][k].queue_redraw()
		var full := rank >= int(sk.get("max", 5))
		r["btn"].text = "AL MÁXIMO" if full else "SUBIR NIVEL"
		r["btn"].disabled = full or GS.skill_points() <= 0
		var first: float = absf(float((sk["per"] as Dictionary).values()[0])) * 100.0 * rank
		r["line"].text = ("Ahora: " + str(sk.get("line", "%d %%")) % roundi(first)) if rank > 0 else ""


func tick() -> void:
	pass


func _process(_delta: float) -> void:
	pass   # el personaje va quieto (girando se veía plano)


## Rombo de rango: dorado si está conseguido, hueco si no.
class _Pip extends Control:
	var on := false

	func _draw() -> void:
		var c := size / 2.0
		var r := size.x * 0.45
		var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.9, -r * 0.5), c + Vector2(r * 0.9, r * 0.5),
			c + Vector2(0, r), c + Vector2(-r * 0.9, r * 0.5), c + Vector2(-r * 0.9, -r * 0.5)])
		if on:
			draw_colored_polygon(pts, Color("c9a04a"))
		pts.append(pts[0])
		draw_polyline(pts, Color("e2c48a") if on else Color("6b604c"), 2.0, true)
