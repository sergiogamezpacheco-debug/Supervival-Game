extends Control
## Informe en papel de la mega horda: defensores con los infectados que abatió cada uno y cómo acabaron,
## totales, bajas humanas y recompensas. RECOGER da las recompensas (MegaHorde.claim) y lo da por visto.

const PAPER := Color("e9dcb8")
const INK := Color("2b2418")
const RED := Color("8a2a1e")

var report: Dictionary = {}
var _sheet: Control
var _list: VBoxContainer
var _title: Label
var _sub: Label
var _totals: Label
var _rew: Label
var _ok: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.02, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_sheet = Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = PAPER
	st.border_color = Color("8a7650")
	st.set_border_width_all(3)
	st.set_corner_radius_all(4)
	st.shadow_size = 12
	st.shadow_color = Color(0, 0, 0, 0.5)
	_sheet.add_theme_stylebox_override("panel", st)
	_sheet.set_anchors_preset(Control.PRESET_CENTER)
	_sheet.offset_left = -420
	_sheet.offset_right = 420
	_sheet.offset_top = -330
	_sheet.offset_bottom = 330
	_sheet.rotation_degrees = -0.6
	add_child(_sheet)
	_title = _lab(28, INK, Vector2(36, 20), 768)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub = _lab(19, INK.lightened(0.2), Vector2(36, 60), 768)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var head := _row("DEFENSOR", "", -1, "ESTADO")
	head.position = Vector2(50, 100)
	(head.get_child(1) as Label).text = "INFECTADOS"
	_sheet.add_child(head)
	var line := ColorRect.new()
	line.color = INK
	line.position = Vector2(50, 128)
	line.size = Vector2(740, 2)
	_sheet.add_child(line)
	var sc := ScrollContainer.new()
	sc.position = Vector2(50, 136)
	sc.size = Vector2(740, 300)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet.add_child(sc)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(720, 0)
	_list.add_theme_constant_override("separation", 2)
	sc.add_child(_list)
	_totals = _lab(20, INK, Vector2(56, 446), 728)
	_rew = _lab(19, RED, Vector2(56, 520), 728)
	_rew.autowrap_mode = TextServer.AUTOWRAP_WORD
	_rew.custom_minimum_size = Vector2(728, 0)
	_ok = Button.new()
	_ok.text = "RECOGER RECOMPENSAS"
	_ok.focus_mode = Control.FOCUS_NONE
	_ok.position = Vector2(270, 598)
	_ok.size = Vector2(300, 50)
	_ok.add_theme_font_size_override("font_size", 20)
	_ok.pressed.connect(_claim)
	_sheet.add_child(_ok)
	visible = false


func _lab(fs: int, col: Color, pos: Vector2, w: float) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.position = pos
	l.size = Vector2(w, fs + 10)
	_sheet.add_child(l)
	return l


func open_report(rep: Dictionary) -> void:
	report = rep
	_title.text = "INFORME DE LA MEGA HORDA · %s" % DB.map_name(str(rep.get("town", ""))).to_upper()
	_sub.text = "%s · %s%s" % [str(rep.get("date", "")), str(rep.get("result", "")).to_upper(),
		"" if bool(rep.get("live", false)) else " (no estabas: te lo contaron al volver)"]
	for c in _list.get_children():
		c.queue_free()
	for d in rep.get("defenders", []):
		_list.add_child(_row(str(d["name"]), str(d.get("weapon", "")), int(d.get("kills", 0)), str(d.get("status", "vivo"))))
	if int(rep.get("player_kills", 0)) > 0 or bool(rep.get("live", false)):
		_list.add_child(_row("Tú", "", int(rep.get("player_kills", 0)), "vivo"))
	_totals.text = "Infectados: %d de %d abatidos · Bajas humanas: %d" % [int(rep.get("kills", 0)), int(rep.get("zombies", 0)), int(rep.get("dead", 0))]
	var r: Dictionary = rep.get("rewards", {})
	var its: Array = []
	for it in r.get("items", []):
		its.append("%d %s" % [int(it[1]), DB.item_name(str(it[0]))])
	_rew.text = "RECOMPENSAS: +%d de experiencia · %d %s · +%d de confianza%s" % [int(r.get("xp", 0)), int(r.get("coins", 0)),
		DB.item_name(str(r.get("coin", "vale_atalaya"))), int(r.get("trust", 0)), (" · " + ", ".join(its)) if not its.is_empty() else ""]
	_ok.text = "CERRAR" if bool(rep.get("claimed", false)) else "RECOGER RECOMPENSAS"
	visible = true


## Fila en tres columnas fijas: nombre (y arma), infectados, estado.
func _row(name_: String, weapon: String, kills: int, status: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var col := RED if status == "caído" else INK
	var wn := (" (%s)" % DB.item_name(weapon)) if weapon != "" else ""
	for c in [[name_ + wn, 430, HORIZONTAL_ALIGNMENT_LEFT], [str(kills) if kills >= 0 else "", 150, HORIZONTAL_ALIGNMENT_CENTER],
			[status.to_upper(), 140, HORIZONTAL_ALIGNMENT_CENTER]]:
		var l := Label.new()
		l.text = str(c[0])
		l.custom_minimum_size = Vector2(float(c[1]), 0)
		l.horizontal_alignment = c[2]
		l.clip_text = true
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", col)
		h.add_child(l)
	return h


func _claim() -> void:
	MegaHorde.claim(report)
	GS.siege["report_seen"] = true
	visible = false
