extends "res://scripts/ui/station_screen.gd"
## Logros (data/achievements.json), con el estilo de la ventana de habilidades: a la izquierda el resumen de
## medallas, los créditos y la caja de amigos (tu código de invitación y el del amigo que te invitó); a la derecha
## la lista de logros con su progreso y sus tres medallas (bronce, plata, oro). Se abre desde Habilidades.

const ROW_H := 124.0
const MEDAL := [Color("b8733a"), Color("c9ccd2"), Color("e8c04a")]
const MEDAL_NAME := ["BRONCE", "PLATA", "ORO"]

var rows: Dictionary = {}          # id -> {"medals": Array, "line": Label, "bar": ProgressBar, "goal": Label}
var _summary: Label
var _sum_medals: Array = []
var _credits: Label
var _my_code: Label
var _friend_in: LineEdit
var _friend_ok: Button
var _friend_line: Label
var _alist: VBoxContainer
var _ascroll: ScrollContainer
var _look: Panel = null            # ventana de título y marco
var _title_lbl: Label
var _frame_lbl: Label
var _look_preview: Label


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
	_lbl("LOGROS DEL SUPERVIVIENTE", 36, PAPER.darkened(0.06), Vector2(28, 18))
	var back := _btn("HABILIDADES", Rect2(990, 16, 184, 54), false, 22)
	back.pressed.connect(func():
		visible = false
		get_tree().call_group("hud", "open_skills"))
	var tm := _btn("TÍTULO Y MARCO", Rect2(760, 16, 220, 54), false, 22)
	tm.name = "TituloMarco"
	tm.pressed.connect(open_look)
	_close = _btn("X", Rect2(1186, 14, 64, 58), false, 34)
	_close.pressed.connect(func(): visible = false)
	# izquierda: resumen y amigos
	_panel(Rect2(28, 84, 500, 616))
	var t := _lbl("RESUMEN", 26, PAPER, Vector2(28, 98))
	t.size = Vector2(500, 34)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for k in 3:
		var m := _Medal.new()
		m.tier = k + 1
		m.position = Vector2(70 + k * 140, 146)
		m.size = Vector2(70, 70)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_content.add_child(m)
		_sum_medals.append(m)
	_summary = _lbl("", 24, PAPER, Vector2(28, 222))
	_summary.size = Vector2(500, 32)
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits = _lbl("", 20, ORANGE, Vector2(28, 258))
	_credits.size = Vector2(500, 56)
	_credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits.autowrap_mode = TextServer.AUTOWRAP_WORD
	var fr := Panel.new()
	fr.position = Vector2(44, 324)
	fr.size = Vector2(468, 360)
	fr.add_theme_stylebox_override("panel", _box(ROW_BG, ROW_LINE, 14, 2))
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(fr)
	var ft := _lbl("AMIGOS", 26, DESC, Vector2(44, 334))
	ft.size = Vector2(468, 32)
	ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var how := _lbl("Pasa tu código. Cuenta como validado cuando tu amigo llegue al nivel %d y juguéis 10 minutos juntos en una sala: %d créditos." %
		[int(DB.achievements.get("friend_level", 5)), int(DB.achievements.get("list", {}).get("amistad", {}).get("per_unit", 5))],
		17, PAPER, Vector2(60, 370))
	how.autowrap_mode = TextServer.AUTOWRAP_WORD
	how.custom_minimum_size = Vector2(436, 0)
	how.size = Vector2(436, 50)
	_lbl("TU CÓDIGO", 18, DESC, Vector2(60, 430))
	_my_code = _lbl("", 34, PAPER, Vector2(60, 452))
	var copy := _btn("COPIAR", Rect2(340, 446, 156, 50), false, 20)
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(Cloud.invite_code())
		GS.message.emit("Código copiado")
		SFX.play("clic"))
	_lbl("¿TE INVITÓ ALGUIEN? ESCRIBE SU CÓDIGO", 18, DESC, Vector2(60, 512))
	_friend_in = LineEdit.new()
	_friend_in.position = Vector2(60, 538)
	_friend_in.size = Vector2(264, 54)
	_friend_in.max_length = 6
	_friend_in.placeholder_text = "ABC123"
	_friend_in.add_theme_font_size_override("font_size", 28)
	_friend_in.add_theme_stylebox_override("normal", _box(Color(0.05, 0.05, 0.04, 1), ROW_LINE, 10, 2))
	_friend_in.add_theme_stylebox_override("focus", _box(Color(0.05, 0.05, 0.04, 1), ORANGE, 10, 2))
	_friend_in.add_theme_color_override("font_color", PAPER)
	_content.add_child(_friend_in)
	_friend_ok = _btn("ACEPTAR", Rect2(340, 538, 156, 54), true, 22)
	_friend_ok.pressed.connect(_set_friend)
	_friend_line = _lbl("", 17, PAPER, Vector2(60, 604))
	_friend_line.autowrap_mode = TextServer.AUTOWRAP_WORD
	_friend_line.custom_minimum_size = Vector2(436, 0)
	_friend_line.size = Vector2(436, 70)
	# derecha: logros
	_panel(Rect2(548, 84, 704, 616))
	var t2 := _lbl("LOGROS", 26, PAPER, Vector2(548, 98))
	t2.size = Vector2(704, 34)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ascroll = ScrollContainer.new()
	_ascroll.position = Vector2(560, 140)
	_ascroll.size = Vector2(680, 548)
	_ascroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_ascroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(_ascroll)
	_alist = VBoxContainer.new()
	_alist.add_theme_constant_override("separation", 12)
	_alist.custom_minimum_size = Vector2(668, 0)
	_ascroll.add_child(_alist)
	for id in DB.achievements.get("list", {}):
		_row(str(id))
	visible = false


## Ventana para elegir el título (logros con oro) y el marco del retrato (por medallas). Lo ve tu amigo en cooperativo.
func open_look() -> void:
	if _look == null:
		_look = Panel.new()
		_look.name = "VentanaTitulo"
		_look.position = Vector2(300, 150)
		_look.size = Vector2(680, 420)
		_look.add_theme_stylebox_override("panel", _box(Color(0.07, 0.065, 0.05, 0.98), ORANGE.darkened(0.2), 20, 3))
		_content.add_child(_look)
		_lbl("TÍTULO Y MARCO", 30, PAPER, Vector2(28, 18), _look)
		_lbl("Se ven sobre tu cabeza cuando juegas con un amigo.", 17, DESC, Vector2(28, 58), _look)
		for row in [["TÍTULO", 110, "title"], ["MARCO", 210, "frame"]]:
			_lbl(row[0], 20, DESC, Vector2(28, row[1]), _look)
			var prev := _btn("<", Rect2(28, row[1] + 30, 60, 54), false, 28)
			var next := _btn(">", Rect2(592, row[1] + 30, 60, 54), false, 28)
			prev.name = "Ant_" + row[2]
			next.name = "Sig_" + row[2]
			_look.add_child(prev)
			_look.add_child(next)
			var l := _lbl("", 26, PAPER, Vector2(96, row[1] + 38), _look)
			l.size = Vector2(488, 40)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if row[2] == "title":
				_title_lbl = l
				prev.pressed.connect(func(): _cycle_title(-1))
				next.pressed.connect(func(): _cycle_title(1))
			else:
				_frame_lbl = l
				prev.pressed.connect(func(): _cycle_frame(-1))
				next.pressed.connect(func(): _cycle_frame(1))
		_look_preview = _lbl("", 22, PAPER, Vector2(28, 300), _look)
		_look_preview.size = Vector2(624, 30)
		_look_preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var ok := _btn("LISTO", Rect2(240, 344, 200, 56), true, 24)
		ok.name = "Listo"
		_look.add_child(ok)
		ok.pressed.connect(func():
			_look.visible = false
			get_tree().call_group("hud", "refresh_level_badge"))
	_look.visible = true
	_refresh_look()


func _cycle_title(d: int) -> void:
	var ids: Array = [""]
	for t in GS.titles_unlocked():
		ids.append(t["id"])
	GS.title_id = ids[(maxi(ids.find(GS.title_id), 0) + d + ids.size()) % ids.size()]
	SFX.play("clic")
	_refresh_look()


func _cycle_frame(d: int) -> void:
	var ids: Array = []
	for f in GS.frames_unlocked():
		ids.append(str(f["id"]))
	if ids.is_empty():
		return
	GS.frame_id = ids[(maxi(ids.find(GS.frame_id), 0) + d + ids.size()) % ids.size()]
	SFX.play("clic")
	_refresh_look()


func _refresh_look() -> void:
	var tn := GS.title_name()
	var n := GS.titles_unlocked().size()
	_title_lbl.text = ("«%s»" % tn) if tn != "" else ("Sin título" if n > 0 else "Sin título (consigue un oro)")
	var fname := "Marco de madera"
	var next := ""
	for f in DB.achievements.get("frames", []):
		if str(f["id"]) == GS.frame_id:
			fname = str(f["name"])
		if next == "" and GS.medal_count() < int(f.get("medals", 0)):
			next = "%s con %d medallas" % [str(f["name"]), int(f["medals"])]
	_frame_lbl.text = fname
	_frame_lbl.add_theme_color_override("font_color", GS.frame_color())
	_look_preview.text = "Tienes %d medallas%s" % [GS.medal_count(), (" · siguiente: " + next) if next != "" else " · todos los marcos"]


func _scroll_box() -> ScrollContainer:
	return _ascroll


func _set_friend() -> void:
	var why := Cloud.set_invited_by(_friend_in.text)
	GS.message.emit(why if why != "" else "Código apuntado: cuando llegues al nivel %d tu amigo recibirá sus créditos" % Cloud.validation_level())
	SFX.play("clic")
	_friend_in.release_focus()
	refresh()


func _row(id: String) -> void:
	var a: Dictionary = DB.achievements["list"][id]
	var p := Panel.new()
	p.custom_minimum_size = Vector2(668, ROW_H)
	p.add_theme_stylebox_override("panel", _box(ROW_BG, ROW_LINE, 14, 2))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alist.add_child(p)
	var frame := Panel.new()
	frame.position = Vector2(12, 12)
	frame.size = Vector2(100, 100)
	frame.add_theme_stylebox_override("panel", _box(Color(0.1, 0.12, 0.16, 1), ORANGE, 12, 3))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(frame)
	var ic := TextureRect.new()
	ic.texture = _ach_icon(str(a.get("icon", "")))
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(20, 20)
	ic.size = Vector2(84, 84)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ic)
	_lbl(str(a["name"]).to_upper(), 26, DESC, Vector2(126, 8), p)
	var line := _lbl("", 18, PAPER, Vector2(126, 42), p)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD
	line.custom_minimum_size = Vector2(330, 0)
	line.size = Vector2(330, 46)
	var bar := ProgressBar.new()
	bar.position = Vector2(126, 92)
	bar.size = Vector2(250, 18)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _box(Color(0.05, 0.05, 0.04, 1), ROW_LINE, 8, 1))
	bar.add_theme_stylebox_override("fill", _box(ORANGE, ORANGE, 8, 0))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(bar)
	var goal := _lbl("", 16, Color(0.91, 0.86, 0.72, 0.8), Vector2(384, 90), p)
	var medals: Array = []
	for k in 3:
		var m := _Medal.new()
		m.tier = k + 1
		m.position = Vector2(470 + k * 64, 24)
		m.size = Vector2(56, 56)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(m)
		medals.append(m)
		var cr := _lbl(_reward_text(a, k), 14, PAPER, Vector2(460 + k * 64, 84), p)
		cr.size = Vector2(76, 20)
		cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows[id] = {"medals": medals, "line": line, "bar": bar, "goal": goal}


## Lo que da cada medalla: "" / "+1 cr." / "+5 cr." (amigos: "+5/amigo").
static func _reward_text(a: Dictionary, k: int) -> String:
	if a.has("per_unit"):
		return "+%d/amigo" % int(a["per_unit"])
	var cr := int((a.get("credits", DB.achievements.get("tier_credits", [0, 1, 5])) as Array)[k])
	return ("+%d cr." % cr) if cr > 0 else ""


func _ach_icon(name_: String) -> Texture2D:
	if name_.begins_with("res://"):
		return _tex(name_)
	return DB.item_icon(name_)


func open_achievements() -> void:
	GS.ach_check()
	refresh()
	visible = true
	if Cloud.configured():
		await Cloud.sync_friends(get_tree())
		GS.ach_check()
		if visible:
			refresh()


func refresh() -> void:
	var count := [0, 0, 0]
	var list: Dictionary = DB.achievements.get("list", {})
	for id in rows:
		var a: Dictionary = list[id]
		var r: Dictionary = rows[id]
		var got := int(GS.ach.get(id, 0))
		for k in 3:
			r["medals"][k].on = k < got
			r["medals"][k].queue_redraw()
			if k < got:
				count[k] += 1
		var tiers: Array = a["tiers"]
		var descs: Array = a.get("desc", [])
		var nxt := mini(got, tiers.size() - 1)
		var need := GS.ach_need(tiers[nxt])
		var have := minf(GS.ach_value(str(tiers[nxt]["stat"])), need)
		if got >= tiers.size():
			r["line"].text = "¡Completado! " + str(descs[tiers.size() - 1] if descs.size() >= tiers.size() else "")
			r["bar"].max_value = 1
			r["bar"].value = 1
			r["goal"].text = MEDAL_NAME[2]
		else:
			r["line"].text = "%s: %s" % [MEDAL_NAME[got].capitalize(), str(descs[got]) if descs.size() > got else ""]
			r["bar"].max_value = maxf(need, 1.0)
			r["bar"].value = have
			r["goal"].text = _amount(str(tiers[nxt]["stat"]), have, need)
	_summary.text = "Bronce %d · Plata %d · Oro %d" % count
	for k in 3:
		_sum_medals[k].on = count[k] > 0
		_sum_medals[k].queue_redraw()
	_credits.text = "Créditos: %d · plata da 1 crédito, oro 5 y cada amigo validado 5" % GS.credits
	_my_code.text = Cloud.invite_code()
	var by := Cloud.invited_by()
	_friend_in.editable = by == ""
	_friend_ok.disabled = by != ""
	if by != "":
		_friend_in.text = by
	var st := "Amigos validados: %d." % GS.friends
	if not Cloud.configured():
		st += " Falta configurar Firebase: los amigos aún no se pueden validar."
	elif by != "" and not bool(Cloud._load_state().get("validated", false)):
		st += " Te invitó %s: cuenta al llegar al nivel %d y jugar 10 minutos juntos en una sala." % [by, Cloud.validation_level()]
	_friend_line.text = st


## "3/10", "1,2/10 km", "2/3".
static func _amount(stat: String, have: float, need: float) -> String:
	if stat == "horse_m":
		return "%s/%s km" % [String.num(have / 1000.0, 1), String.num(need / 1000.0, 0)]
	if stat.begins_with("mission:"):
		return "hecho" if have >= need else "pendiente"
	return "%d/%d" % [int(have), int(need)]


func tick() -> void:
	pass


func _process(_delta: float) -> void:
	pass


## Medalla: disco con cinta; color bronce/plata/oro si está conseguida, apagada si no.
class _Medal extends Control:
	const COLS := [Color("b8733a"), Color("c9ccd2"), Color("e8c04a")]
	var tier := 1
	var on := false

	func _draw() -> void:
		var c := size / 2.0 + Vector2(0, size.y * 0.08)
		var r := size.x * 0.36
		var col: Color = COLS[tier - 1] if on else Color(0.24, 0.22, 0.18)
		var line: Color = col.lightened(0.35) if on else Color("6b604c")
		# cinta
		var rib := Color(0.62, 0.18, 0.14) if on else Color(0.2, 0.18, 0.15)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.75, -r * 2.1 + r), c + Vector2(-r * 0.1, -r * 2.1 + r),
			c + Vector2(r * 0.15, -r * 0.6), c + Vector2(-r * 0.45, -r * 0.6)]), rib)
		draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.75, -r * 2.1 + r), c + Vector2(r * 0.1, -r * 2.1 + r),
			c + Vector2(-r * 0.15, -r * 0.6), c + Vector2(r * 0.45, -r * 0.6)]), rib.darkened(0.15))
		draw_circle(c, r, col)
		draw_arc(c, r, 0, TAU, 32, line, 2.5, true)
		draw_arc(c, r * 0.72, 0, TAU, 28, col.darkened(0.25) if on else Color("4d4536"), 1.5, true)
		var font := ThemeDB.fallback_font
		var s := str(tier)
		var fs := int(r * 0.95)
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w / 2.0, fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(0.16, 0.12, 0.06) if on else Color("6b604c"))
