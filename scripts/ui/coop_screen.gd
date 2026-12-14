extends "res://scripts/ui/station_screen.gd"
## Jugar con un amigo (Coop): crear o unirse a una sala con código, ver dónde está tu amigo, mensajes rápidos.
## Regalar: desde la mochila (acción «Regalar» con alguien en la sala).

var _code_lbl: Label
var _info: Label
var _friend_lbl: Label
var _code_in: LineEdit
var _create: Button
var _join: Button
var _leave: Button
var _quick: Array = []
var _busy := false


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
	_lbl("JUGAR CON UN AMIGO", 36, PAPER.darkened(0.06), Vector2(28, 18))
	_close = _btn("X", Rect2(1186, 14, 64, 58), false, 34)
	_close.pressed.connect(func(): visible = false)
	# izquierda: sala
	_panel(Rect2(28, 84, 600, 616))
	var t := _lbl("SALA", 26, PAPER, Vector2(28, 98))
	t.size = Vector2(600, 34)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_lbl = _lbl("", 64, ORANGE, Vector2(28, 140))
	_code_lbl.size = Vector2(600, 80)
	_code_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info = _lbl("", 19, PAPER, Vector2(52, 226))
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info.custom_minimum_size = Vector2(552, 0)
	_info.size = Vector2(552, 90)
	_create = _btn("CREAR SALA", Rect2(52, 330, 552, 64), true, 24)
	_create.pressed.connect(_on_create)
	_code_in = LineEdit.new()
	_code_in.position = Vector2(52, 410)
	_code_in.size = Vector2(330, 64)
	_code_in.max_length = 6
	_code_in.placeholder_text = "CÓDIGO"
	_code_in.add_theme_font_size_override("font_size", 32)
	_code_in.add_theme_stylebox_override("normal", _box(Color(0.05, 0.05, 0.04, 1), ROW_LINE, 10, 2))
	_code_in.add_theme_stylebox_override("focus", _box(Color(0.05, 0.05, 0.04, 1), ORANGE, 10, 2))
	_code_in.add_theme_color_override("font_color", PAPER)
	_content.add_child(_code_in)
	_join = _btn("UNIRSE", Rect2(396, 410, 208, 64), false, 24)
	_join.pressed.connect(_on_join)
	_leave = _btn("SALIR DE LA SALA", Rect2(52, 410, 552, 64), false, 22)
	_leave.pressed.connect(func():
		await Coop.leave_room()
		refresh())
	_friend_lbl = _lbl("", 20, PAPER, Vector2(52, 494))
	_friend_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_friend_lbl.custom_minimum_size = Vector2(552, 0)
	_friend_lbl.size = Vector2(552, 190)
	# derecha: mensajes rápidos y regalos
	_panel(Rect2(648, 84, 604, 616))
	var t2 := _lbl("MENSAJES RÁPIDOS", 26, PAPER, Vector2(648, 98))
	t2.size = Vector2(604, 34)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in Coop.QUICK.size():
		var b := _btn(Coop.QUICK[i].to_upper(), Rect2(672 + (i % 2) * 284, 146 + (i / 2) * 76, 272, 64), false, 21)
		var k := i
		b.pressed.connect(func():
			Coop.say(k)
			SFX.play("clic"))
		_quick.append(b)
	var gl := _lbl("REGALAR: abre la mochila, toca un objeto y elige «Regalar». Tu amigo lo recibe en unos segundos.\n\n" +
		"AMISTAD: si te invitó con su código, cuando llevéis 10 minutos jugando juntos en la misma sala contarás como amigo validado (+5 créditos para él).",
		18, PAPER.darkened(0.08), Vector2(672, 470))
	gl.autowrap_mode = TextServer.AUTOWRAP_WORD
	gl.custom_minimum_size = Vector2(556, 0)
	gl.size = Vector2(556, 210)
	Coop.room_changed.connect(refresh)
	visible = false


func open_coop() -> void:
	refresh()
	visible = true


func refresh() -> void:
	var inside := Coop.in_room()
	_create.visible = not inside
	_code_in.visible = not inside
	_join.visible = not inside
	_leave.visible = inside
	_code_lbl.text = Coop.room if inside else "—"
	if not Coop.online():
		_info.text = "Sin conexión con la nube: hace falta internet (y Firebase configurado) para jugar con un amigo."
	elif inside:
		_info.text = "Pásale este código a tu amigo para que entre. Cada uno juega su partida; cuando estéis en la misma zona os veréis."
	else:
		_info.text = "Crea una sala y pasa el código, o escribe el código de la sala de tu amigo. Máximo 2 jugadores."
	_create.disabled = _busy or not Coop.online()
	_join.disabled = _busy or not Coop.online()
	var f := Coop.friend()
	for b in _quick:
		b.disabled = f.is_empty()
	if not inside:
		_friend_lbl.text = ""
	elif f.is_empty():
		_friend_lbl.text = "Esperando a tu amigo…"
	else:
		var zone := DB.map_name(str(f.get("z", "")))
		var same := str(f.get("z", "")) == GS.current_map
		_friend_lbl.text = "%s · nivel %d · %s%s\nVida %d · jugando juntos %d min" % [str(f.get("n", "Amigo")), int(f.get("lv", 1)), zone,
			" (aquí contigo)" if same else "", int(f.get("hp", 100)), int(Coop.together / 60.0)]


func _on_create() -> void:
	_busy = true
	refresh()
	var why: String = await Coop.create_room()
	_busy = false
	if why != "":
		GS.message.emit(why)
	refresh()


func _on_join() -> void:
	_busy = true
	refresh()
	var why: String = await Coop.join_room(_code_in.text)
	_busy = false
	if why != "":
		GS.message.emit(why)
	_code_in.release_focus()
	refresh()


func tick() -> void:
	pass


var _rt := 0.0


func _process(delta: float) -> void:
	if visible:
		_rt -= delta
		if _rt <= 0.0:
			_rt = 1.0
			refresh()
