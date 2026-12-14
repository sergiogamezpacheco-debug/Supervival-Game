extends "res://scripts/ui/station_screen.gd"
## EVENTOS: lo que pasa esta semana según la fecha real (Calendar): evento semanal, fin de semana cooperativo,
## mega horda del viernes y gran mercado del mes. Se abre con el botón EVENTOS del HUD.

var _ev_rows: Dictionary = {}   # id -> [título Label, texto Label, estado Label]
var _rt := 0.0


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
	_lbl("EVENTOS", 36, PAPER.darkened(0.06), Vector2(28, 18))
	_close = _btn("X", Rect2(1186, 14, 64, 58), false, 34)
	_close.pressed.connect(func(): visible = false)
	var ids := ["semana", "coop", "horda", "mercado"]
	for k in ids.size():
		var x := 28.0 + (k % 2) * 622.0
		var y := 84.0 + (k / 2) * 310.0
		_panel(Rect2(x, y, 602, 296))
		var t := _lbl("", 26, ORANGE, Vector2(x + 22, y + 14))
		var st := _lbl("", 20, Color("8fd4ff"), Vector2(x + 22, y + 52))
		st.autowrap_mode = TextServer.AUTOWRAP_WORD
		st.custom_minimum_size = Vector2(558, 0)
		st.size = Vector2(558, 60)
		var d := _lbl("", 19, PAPER, Vector2(x + 22, y + 118))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD
		d.custom_minimum_size = Vector2(558, 0)
		d.size = Vector2(558, 160)
		_ev_rows[ids[k]] = [t, d, st]
	visible = false


func open_events() -> void:
	refresh()
	visible = true


func refresh() -> void:
	var w := Calendar.weekly()
	_put("semana", "ESTA SEMANA: " + str(w.get("name", "—")).to_upper(), str(w.get("desc", "")),
		_weekly_status(w) + " · termina en " + Calendar.left_text(Calendar.week_left()))
	var cw: Dictionary = DB.calendar.get("coop_weekend", {})
	_put("coop", str(cw.get("name", "Fin de semana cooperativo")).to_upper(), str(cw.get("desc", "")),
		"¡ACTIVO AHORA!" if Calendar.coop_weekend() else "Empieza el viernes a las %d:00" % int(cw.get("from_hour", 15)))
	var town := Calendar.siege_town()
	_put("horda", "MEGA HORDA: " + DB.map_name(town).to_upper(), siege_desc(town), siege_status())
	var mt := Calendar.market_town()
	if Calendar.market_active():
		_put("mercado", "GRAN MERCADO: " + DB.map_name(mt).to_upper(), market_desc(), "¡Hoy hay mercado y verbena!")
	else:
		var nd := Calendar.next_market()
		var ntown := Calendar.market_town(nd) if not nd.is_empty() else mt
		_put("mercado", "GRAN MERCADO: " + DB.map_name(ntown).to_upper(), market_desc(), "Próximo: %s (primer fin de semana del mes)" % Calendar.date_text(nd))


func _put(id: String, title: String, desc: String, status: String) -> void:
	_ev_rows[id][0].text = title
	_ev_rows[id][1].text = desc
	_ev_rows[id][2].text = status


static func _weekly_status(w: Dictionary) -> String:
	match str(w.get("id", "")):
		"convoy":
			var z := str(w.get("zones", [""])[posmod(Calendar.day_index(), (w.get("zones", [""]) as Array).size())])
			return "Hoy está en %s" % DB.map_name(z)
		"fiebre":
			return "En %s" % DB.map_name(str(w.get("zone", "")))
	return "Activa"


static func siege_desc(town: String) -> String:
	return "Cada viernes a las %d:00 una mega horda ataca un pueblo (se alternan La Atalaya y Villamuralla). El jueves y el viernes puedes construir defensas en el pueblo y llevar armas, munición, medicinas y comida al puesto de provisiones de la plaza. Sube por las escaleras a la muralla para ayudar." % int(DB.calendar.get("siege", {}).get("hour", 20))


static func siege_status() -> String:
	match Calendar.siege_phase():
		"prep":
			return "¡Prepárate! Llega en %s" % Calendar.left_text(Calendar.siege_left())
		"live":
			return "¡ESTÁ ATACANDO AHORA! Ve a defender el pueblo"
		"after":
			var sg: Dictionary = GS.siege if GS.get("siege") is Dictionary else {}
			return "Informe listo en el pueblo" if not bool(sg.get("report_seen", false)) and sg.has("report") else "Ya pasó esta semana"
	return "Empieza a prepararse el jueves"


static func market_desc() -> String:
	return "Una vez al mes, mercado con verbena en un pueblo (por turnos): productos exclusivos que solo se compran con la moneda de ese pueblo, y puedes montar tu propio puesto pagando una tasa en monedas de La Atalaya."


func tick() -> void:
	pass


func _process(delta: float) -> void:
	if visible:
		_rt -= delta
		if _rt <= 0.0:
			_rt = 1.0
			refresh()
