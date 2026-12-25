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
var _penal: Button
var _quick: Array = []
var _busy := false
var _right_title: Label
var _hint: Label
var _cfg_rows: Array = []      # [etiqueta, botón, clave]
var _lobby_rows: Array = []    # [etiqueta, botón]
var _lobby_refresh: Button
var _lobby: Array = []
const CFG_ROWS := [["public", "Sala"], ["ff", "Fuego amigo"], ["storage", "Cofres ajenos"], ["build", "Construir en refugios ajenos"]]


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
	_penal = _btn("MOTÍN EN EL PENAL", Rect2(52, 330, 552, 64), true, 24)
	_penal.pressed.connect(_start_penal)
	_leave = _btn("SALIR DE LA SALA", Rect2(52, 410, 552, 64), false, 22)
	_leave.pressed.connect(func():
		await Coop.leave_room()
		refresh())
	_friend_lbl = _lbl("", 18, PAPER, Vector2(52, 494))
	_friend_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_friend_lbl.custom_minimum_size = Vector2(552, 0)
	_friend_lbl.size = Vector2(552, 190)
	# derecha: ajustes de la sala (dentro) o salas públicas (fuera), y mensajes rápidos
	_panel(Rect2(648, 84, 604, 616))
	_right_title = _lbl("", 26, PAPER, Vector2(648, 98))
	_right_title.size = Vector2(604, 34)
	_right_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in CFG_ROWS.size():
		var l := _lbl(str(CFG_ROWS[i][1]), 20, PAPER, Vector2(672, 156 + i * 64))
		l.size = Vector2(300, 52)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var b := _btn("", Rect2(968, 150 + i * 64, 260, 52), false, 19)
		var k := str(CFG_ROWS[i][0])
		b.pressed.connect(func(): _cycle_cfg(k))
		_cfg_rows.append([l, b, k])
	for i in Coop.QUICK.size():
		var b := _btn(Coop.QUICK[i].to_upper(), Rect2(672 + (i % 3) * 188, 416 + (i / 3) * 56, 180, 48), false, 15)
		var k := i
		b.pressed.connect(func():
			Coop.say(k)
			SFX.play("clic"))
		_quick.append(b)
	_hint = _lbl("Regalar: en la mochila toca un objeto y elige «Regalar».\nAmistad: si te invitó con su código, tras 10 minutos jugando juntos cuentas como amigo validado (+5 créditos para él).",
		16, PAPER.darkened(0.08), Vector2(672, 590))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	_hint.custom_minimum_size = Vector2(556, 0)
	_hint.size = Vector2(556, 100)
	for i in 6:
		var l := _lbl("", 19, PAPER, Vector2(672, 150 + i * 72))
		l.size = Vector2(380, 60)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var b := _btn("UNIRSE", Rect2(1068, 154 + i * 72, 160, 52), true, 19)
		b.pressed.connect(func(): _join_public(i))
		_lobby_rows.append([l, b])
	_lobby_refresh = _btn("ACTUALIZAR", Rect2(672, 600, 556, 60), false, 21)
	_lobby_refresh.pressed.connect(_load_lobby)
	Coop.room_changed.connect(refresh)
	visible = false


func open_coop() -> void:
	refresh()
	visible = true
	if not Coop.in_room():
		_load_lobby()


static func cfg_text(k: String, v) -> String:
	match k:
		"public":
			return "PÚBLICA" if bool(v) else "PRIVADA (CÓDIGO)"
		"storage":
			return {"no": "NO", "mirar": "SOLO MIRAR", "si": "PERMITIDO"}.get(str(v), "NO")
	return "SÍ" if bool(v) else "NO"


## El anfitrión toca un ajuste y pasa al siguiente valor.
func _cycle_cfg(k: String) -> void:
	if not Coop.is_host:
		return
	if k == "storage":
		var i := Coop.STORAGE.find(str(Coop.cfg.get(k, "no")))
		Coop.set_cfg(k, Coop.STORAGE[(i + 1) % Coop.STORAGE.size()])
	else:
		Coop.set_cfg(k, not bool(Coop.cfg.get(k, false)))
	SFX.play("clic")
	refresh()


func _load_lobby() -> void:
	_lobby_refresh.disabled = true
	_lobby = await Coop.list_lobby()
	_lobby_refresh.disabled = false
	refresh()


## Mega evento de la sala: el anfitrión lo propone y van todos al Penal cuando aceptan.
func _start_penal() -> void:
	var why := PrisonEvent.can_start()
	if why != "":
		GS.message.emit(why)
		return
	var w := get_tree().get_first_node_in_group("world")
	if w:
		visible = false
		w.travel_to("penal")


func _join_public(i: int) -> void:
	if i >= _lobby.size():
		return
	_code_in.text = str(_lobby[i]["code"])
	_on_join()


func refresh() -> void:
	var inside := Coop.in_room()
	_create.visible = not inside
	_code_in.visible = not inside
	_join.visible = not inside
	_leave.visible = inside
	_penal.visible = inside and Coop.is_host
	_penal.disabled = PrisonEvent.can_start() != ""
	_code_lbl.text = Coop.room if inside else "—"
	if not Coop.online():
		_info.text = "Sin conexión con la nube: hace falta internet (y Firebase configurado) para jugar con un amigo."
	elif inside:
		_info.text = ("Eres el anfitrión: los demás aparecen donde estés, juegan tus zonas con tu progreso y tus misiones. Para viajar, aceptan todos." if Coop.is_host
			else "Juegas en el mundo del anfitrión (sus zonas, misiones y progreso). Tu partida vuelve a ser la tuya al salir.")
	else:
		_info.text = "Crea una sala y pasa el código, o escribe el código de la sala de tu amigo. Hasta %d jugadores; las salas públicas salen a la derecha." % Coop.MAX_PLAYERS + ""
	_create.disabled = _busy or not Coop.online()
	_join.disabled = _busy or not Coop.online()
	var others := not Coop.players.is_empty()
	for q in _quick:
		q.visible = inside
		q.disabled = not others
	_hint.visible = inside
	_right_title.text = "AJUSTES DE LA SALA" if inside else "SALAS PÚBLICAS"
	for r in _cfg_rows:
		r[0].visible = inside
		r[1].visible = inside
		r[1].text = cfg_text(r[2], Coop.cfg.get(r[2], Coop.CFG_DEFAULT[r[2]]))
		r[1].disabled = not Coop.is_host
	for i in _lobby_rows.size():
		var show: bool = not inside and i < _lobby.size()
		_lobby_rows[i][0].visible = show
		_lobby_rows[i][1].visible = show
		_lobby_rows[i][1].disabled = _busy
		if show:
			_lobby_rows[i][0].text = "%s · nivel %d · %d/%d" % [str(_lobby[i]["n"]), int(_lobby[i]["lv"]), int(_lobby[i]["c"]), Coop.MAX_PLAYERS]
	_lobby_refresh.visible = not inside
	if not inside and _lobby.is_empty():
		_lobby_rows[0][0].visible = true
		_lobby_rows[0][0].text = "No hay salas públicas abiertas ahora."
	if not inside:
		_friend_lbl.text = ""
		return
	var lines: Array = ["%s%s · tú" % ["★ " if Coop.is_host else "", GS.player_name]]
	for u in Coop.players:
		var f: Dictionary = Coop.players[u]
		var z := str(f.get("z", ""))
		var zn := ("Refugio de " + Coop.name_of(z.trim_prefix("refugio@"))) if z.begins_with("refugio@") else DB.map_name(z)
		lines.append("%s%s · nv %d · %s%s · vida %d" % ["★ " if u == Coop.host_uid else "", str(f.get("n", "Amigo")), int(f.get("lv", 1)), zn,
			" (contigo)" if z == Coop.zone_key() else "", int(f.get("hp", 100))])
	if not others:
		lines.append("Esperando a que entre alguien…")
	_friend_lbl.text = "\n".join(lines)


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
