extends "res://scripts/ui/station_screen.gd"
## Ventana de la BETA (se abre tocando el sello BETA del HUD): tres pestañas con el estilo de las estaciones.
##   NOVEDADES  lista de data/novedades.json (se abre sola una vez cuando hay una entrada nueva)
##   INFORMAR DE UN FALLO  texto + captura de la pantalla de antes de abrir + registro → Firebase (Cloud.send_report)
##   TU OPINIÓN  estrellas + comentario → Firebase (Cloud.send_feedback); se ofrece sola tras SURVEY_AFTER de juego

const SURVEY_AFTER := 3.0 * 3600.0
const TABS := [["novedades", "NOVEDADES"], ["fallo", "INFORMAR DE UN FALLO"], ["encuesta", "TU OPINIÓN"]]

var mode := "novedades"
var shot := PackedByteArray()       # captura tomada al abrir (sin la ventana encima)
var stars := 0
var _tab_btns: Dictionary = {}
var _body: Control
var _news_box: VBoxContainer
var _news_scroll: ScrollContainer
var _text: TextEdit
var _send: Button
var _with_shot: CheckBox
var _star_btns: Array = []
var _status: Label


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
	_lbl("SUPERVIVAL · BETA %s" % version(), 32, PAPER.darkened(0.06), Vector2(28, 20))
	_close = _btn("X", Rect2(1186, 14, 64, 58), false, 34)
	_close.pressed.connect(func(): visible = false)
	var x := 28.0
	for t in TABS:
		var w := 170.0 if t[0] == "novedades" else (300.0 if t[0] == "fallo" else 190.0)
		var b := _btn(t[1], Rect2(x, 82, w, 52), false, 21)
		var id: String = t[0]
		b.pressed.connect(func(): show_mode(id))
		_tab_btns[id] = b
		x += w + 12.0
	_panel(Rect2(28, 146, 1224, 554))
	_body = Control.new()
	_body.position = Vector2(28, 146)
	_body.size = Vector2(1224, 554)
	_content.add_child(_body)
	visible = false


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.1"))


## Abre la ventana en una pestaña. Saca la captura ANTES de dibujar la ventana.
func open_tab(which: String) -> void:
	if which == "fallo" and not visible:
		shot = Cloud.screenshot(get_viewport())
	show_mode(which)
	visible = true
	if which == "novedades":
		SFX.settings["news_seen"] = latest_id()
		SFX.save_settings()


static func latest_id() -> String:
	var l: Array = DB.novedades.get("list", [])
	return str(l[0].get("id", "")) if not l.is_empty() else ""


## ¿Hay novedades sin ver? (el HUD abre la ventana sola la primera vez)
static func news_pending() -> bool:
	return latest_id() != "" and str(SFX.settings.get("news_seen", "")) != latest_id()


## ¿Toca ofrecer la encuesta? (tras 3 h de juego, una vez)
static func survey_due() -> bool:
	return not bool(SFX.settings.get("survey_done", false)) and float(GS.stats.get("play_s", 0.0)) >= SURVEY_AFTER


func show_mode(which: String) -> void:
	mode = which
	for id in _tab_btns:
		_tab_btns[id].button_pressed = id == which
		_tab_btns[id].modulate = Color(1, 1, 1) if id == which else Color(0.75, 0.72, 0.65)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_star_btns.clear()
	match which:
		"novedades":
			_build_news()
		"fallo":
			_build_report()
		"encuesta":
			_build_survey()


func _scroll_box() -> ScrollContainer:
	return _news_scroll if is_instance_valid(_news_scroll) and mode == "novedades" else null


func _build_news() -> void:
	_news_scroll = ScrollContainer.new()
	_news_scroll.position = Vector2(20, 16)
	_news_scroll.size = Vector2(1184, 522)
	_news_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_news_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(_news_scroll)
	_news_box = VBoxContainer.new()
	_news_box.custom_minimum_size = Vector2(1160, 0)
	_news_box.add_theme_constant_override("separation", 10)
	_news_scroll.add_child(_news_box)
	for e in DB.novedades.get("list", []):
		var h := Label.new()
		h.text = "%s  ·  %s" % [str(e.get("title", "")).to_upper(), str(e.get("id", ""))]
		h.add_theme_font_size_override("font_size", 25)
		h.add_theme_color_override("font_color", ORANGE)
		_news_box.add_child(h)
		for it in e.get("items", []):
			var l := Label.new()
			l.text = "•  " + str(it)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD
			l.custom_minimum_size = Vector2(1150, 0)
			l.add_theme_font_size_override("font_size", 20)
			l.add_theme_color_override("font_color", PAPER)
			_news_box.add_child(l)


func _build_report() -> void:
	_lbl("Cuéntanos qué ha pasado: qué hacías, dónde estabas y qué esperabas que pasara.", 20, PAPER, Vector2(24, 18), _body)
	_text = _textbox(Rect2(24, 56, 1176, 300), "Ej.: al entrar en la casa del puerto el personaje se quedó atascado en la puerta…")
	_with_shot = CheckBox.new()
	_with_shot.text = "Adjuntar captura de la pantalla" + ("" if shot.size() > 0 else " (no disponible)")
	_with_shot.button_pressed = shot.size() > 0
	_with_shot.disabled = shot.size() == 0
	_with_shot.position = Vector2(24, 370)
	_with_shot.add_theme_font_size_override("font_size", 20)
	_with_shot.add_theme_color_override("font_color", PAPER)
	_body.add_child(_with_shot)
	_lbl("Se envían también tu ID de jugador, la versión, el modelo del móvil y el final del registro de errores.", 17,
		PAPER.darkened(0.2), Vector2(24, 410), _body)
	_status = _lbl("" if Cloud.configured() else "Sin conexión con la nube: no se puede enviar todavía.", 19, ORANGE, Vector2(24, 470), _body)
	_send = _btn("ENVIAR", Rect2(1000, 470, 200, 60), true, 24)
	_send.reparent(_body)
	_send.position = Vector2(1000, 470)
	_send.pressed.connect(_send_report)


func _build_survey() -> void:
	_lbl("¿Qué te está pareciendo Supervival?", 24, PAPER, Vector2(24, 18), _body)
	for i in 5:
		var b := Button.new()
		b.text = "★"
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(24 + i * 74, 58)
		b.size = Vector2(68, 68)
		b.add_theme_font_size_override("font_size", 52)
		var n := i + 1
		b.pressed.connect(func():
			stars = n
			_paint_stars())
		_body.add_child(b)
		_star_btns.append(b)
	_paint_stars()
	_text = _textbox(Rect2(24, 140, 1176, 250), "Lo que más te gusta, lo que cambiarías, lo que echas en falta…")
	_status = _lbl("" if Cloud.configured() else "Sin conexión con la nube: no se puede enviar todavía.", 19, ORANGE, Vector2(24, 470), _body)
	_send = _btn("ENVIAR", Rect2(1000, 470, 200, 60), true, 24)
	_send.reparent(_body)
	_send.position = Vector2(1000, 470)
	_send.pressed.connect(_send_survey)


func _paint_stars() -> void:
	for i in _star_btns.size():
		var on := i < stars
		_star_btns[i].add_theme_color_override("font_color", Color("e8c04a") if on else Color("5e5644"))
		_star_btns[i].add_theme_color_override("font_hover_color", Color("e8c04a") if on else Color("7a705a"))
		_star_btns[i].add_theme_color_override("font_pressed_color", Color("e8c04a"))


func _textbox(r: Rect2, hint: String) -> TextEdit:
	var t := TextEdit.new()
	t.position = r.position
	t.size = r.size
	t.placeholder_text = hint
	t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	t.add_theme_font_size_override("font_size", 21)
	t.add_theme_color_override("font_color", PAPER)
	t.add_theme_stylebox_override("normal", _box(Color(0.05, 0.05, 0.04, 1), ROW_LINE, 10, 2))
	t.add_theme_stylebox_override("focus", _box(Color(0.05, 0.05, 0.04, 1), ORANGE, 10, 2))
	_body.add_child(t)
	return t


func _send_report() -> void:
	if _text.text.strip_edges().length() < 5:
		_status.text = "Escribe un poco qué ha pasado."
		return
	_send.disabled = true
	_status.text = "Enviando…"
	var why: String = await Cloud.send_report(get_tree(), _text.text, shot if _with_shot.button_pressed else PackedByteArray())
	if not is_instance_valid(_status):
		return
	_send.disabled = false
	_status.text = "¡Gracias! Lo revisaremos." if why == "" else why
	if why == "":
		_text.text = ""


func _send_survey() -> void:
	if stars == 0:
		_status.text = "Elige de 1 a 5 estrellas."
		return
	_send.disabled = true
	_status.text = "Enviando…"
	var why: String = await Cloud.send_feedback(get_tree(), stars, _text.text)
	if not is_instance_valid(_status):
		return
	_send.disabled = false
	_status.text = "¡Gracias por tu opinión!" if why == "" else why
	if why == "":
		SFX.settings["survey_done"] = true
		SFX.save_settings()


func tick() -> void:
	pass


func _process(_delta: float) -> void:
	pass
