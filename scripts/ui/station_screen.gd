extends Control
## Pantalla de una estación según los diseños del usuario (docs/diseno_est_*.jpg):
## cabecera (icono, nombre, nivel, pestañas, cerrar); a la izquierda, el objeto elegido
## girando en un pedestal 3D, su descripción, la barra de progreso y la de energía; a la
## derecha, la lista (materiales en rojo si faltan), cantidad − 1 + y FABRICAR.
## Sirve también para obras por fases, el generador, el recolector y las reparaciones.
## Todo va con posiciones fijas (sin contenedores que se reajusten solos).

const GOLD := Color("e2c48a")
const PAPER := Color("efe2c0")
const ORANGE := Color("e6a83c")
const INK := Color("1d1912")
const RED := Color("e0705a")
const DESC := Color("e8a95a")
const ROW_BG := Color(0.13, 0.12, 0.095, 0.84)
const ROW_LINE := Color("4d4536")
const PANEL_BG := Color(0.07, 0.065, 0.05, 0.8)
const W := 1280.0
const TAB_ORDER := ["Obra", "Huecos", "Plantar", "Vigía", "Comprar", "Con monedas", "Con fichas", "Cambio", "Vender", "Herramientas", "Armas", "Distancia", "De fuego", "Munición", "Accesorios", "Trampas", "Ropa", "Mochilas", "Platos", "Comida", "Conservas",
	"Medicamentos", "Medicinas", "Explosivos", "Alquimia", "Líquidos", "Circuitos", "Energía", "Dispositivos",
	"Componentes", "Recursos", "Almacenamiento", "Baúles", "Estanterías", "Armarios", "Compost", "Residuos", "Suelo", "Combustible", "Agua", "Producción", "Comedero", "Fuego", "Reparar", "Mejorar"]

var station: Node3D
var entries: Array = []          # lo que se puede hacer aquí (pestaña actual)
var selected := 0
var qty := 1
var tab := ""
var tabs: Array = []
var action_btn: Button           # FABRICAR / AÑADIR / ECHAR / REPARAR / BEBER / RECOGER

var _content: Control
var _cond: FontVariation
var _icon: TextureRect
var _title: Label
var _level_pill: PanelContainer
var _level_label: Label
var _tabs_box: HBoxContainer
var _tabs_box2: HBoxContainer   # segunda fila de pestañas si no caben en una (banco de trabajo)
var _tabs_more: Array = []      # más filas (taller del patio del penal: las pestañas de todos los bancos)
var _close: Button
var _list: VBoxContainer
var _scroll: ScrollContainer
var _rows: Array = []
var _name: Label
var _time: Label
var _desc: Label
var _prog_label: Label
var _prog_time: Label
var _prog_bar: ProgressBar
var _prog_text: Label
var _energy_nodes: Array = []
var _energy_label: Label
var _energy_time: Label
var _energy_bar: ProgressBar
var _energy_text: Label
var _energy_icon: TextureRect
var _minus: Button
var _plus: Button
var _qty_label: Label
# Vista 3D
var _vp: SubViewport
var _pedestal: Node3D
var _item: Sprite3D
var _model_holder: Node3D
var _t := 0.0
# Arrastrar con el dedo para desplazar la lista (los botones se comían el gesto)
var _drag_idx := -1
var _drag_from := Vector2.ZERO
var _drag_scroll := 0
var dragged := false             # el último toque fue un arrastre: no cuenta como pulsar


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	_cond = FontVariation.new()
	_cond.base_font = get_theme_default_font()
	_cond.variation_transform = Transform2D(Vector2(0.88, 0), Vector2(0, 1), Vector2.ZERO)
	_cond.spacing_glyph = -2
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.02, 0.4)   # un poco transparente: se ve si te atacan
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_content = Control.new()
	_content.anchor_left = 0.5
	_content.anchor_right = 0.5
	_content.offset_left = -W / 2.0
	_content.offset_right = W / 2.0
	_content.anchor_bottom = 1.0
	add_child(_content)
	_build_header()
	_build_left()
	_build_right()


# ------------------------------------------------------------------ piezas

func _lbl(text: String, fs: int, col := GOLD, pos := Vector2.ZERO, parent: Control = null) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_override("font", _cond)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent else _content).add_child(l)
	return l


func _box(bg: Color, line: Color, radius := 14, border := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = line
	sb.set_border_width_all(border)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb


func _panel(rect: Rect2) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel", _box(PANEL_BG, Color("3a3428"), 20, 2))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(p)
	return p


func _btn(text: String, rect: Rect2, primary := false, fs := 24) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", _cond)
	b.add_theme_font_size_override("font_size", fs)
	var bg := ORANGE if primary else Color(0.1, 0.095, 0.075, 0.95)
	b.add_theme_stylebox_override("normal", _box(bg, ORANGE.darkened(0.3) if primary else ROW_LINE, 14, 2))
	b.add_theme_stylebox_override("hover", _box(bg, ORANGE.darkened(0.3) if primary else ROW_LINE, 14, 2))
	b.add_theme_stylebox_override("pressed", _box(bg.darkened(0.15), ORANGE, 14, 2))
	b.add_theme_stylebox_override("disabled", _box(bg.darkened(0.45) if primary else bg, ROW_LINE, 14, 2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var fg := INK if primary else PAPER
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_color_override("font_disabled_color", fg.darkened(0.2) if primary else Color(0.6, 0.55, 0.45))
	_content.add_child(b)
	return b


func _bar(pos: Vector2, w: float, fill: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.position = pos
	b.size = Vector2(w, 36)
	b.max_value = 1.0
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", _box(Color(0.05, 0.05, 0.04), Color("57503f"), 10, 2))
	var f := _box(fill, fill, 9, 0)
	b.add_theme_stylebox_override("fill", f)
	_content.add_child(b)
	return b


func _tex(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


# ----------------------------------------------------------------- cabecera

func _build_header() -> void:
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.position = Vector2(22, 12)
	_icon.size = Vector2(66, 62)
	_content.add_child(_icon)
	_title = _lbl("", 44, PAPER.darkened(0.06), Vector2(98, 12))
	_level_pill = PanelContainer.new()
	var psb := _box(ORANGE, ORANGE, 16, 0)
	psb.content_margin_left = 14
	psb.content_margin_right = 14
	psb.content_margin_top = 2
	psb.content_margin_bottom = 2
	_level_pill.add_theme_stylebox_override("panel", psb)
	_level_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_label = Label.new()
	_level_label.add_theme_font_override("font", _cond)
	_level_label.add_theme_font_size_override("font_size", 22)
	_level_label.add_theme_color_override("font_color", INK)
	_level_pill.add_child(_level_label)
	_content.add_child(_level_pill)
	_tabs_box = HBoxContainer.new()
	_tabs_box.add_theme_constant_override("separation", 6)
	_content.add_child(_tabs_box)
	_tabs_box2 = HBoxContainer.new()
	_tabs_box2.add_theme_constant_override("separation", 6)
	_content.add_child(_tabs_box2)
	var close := _btn("X", Rect2(1186, 16, 64, 58), false, 30)
	_close = close
	close.add_theme_stylebox_override("normal", _box(Color(0.02, 0.02, 0.02, 0.95), Color("3a3a36"), 12, 2))
	close.pressed.connect(func():
		GS.trace("estación: X pulsada (%s)" % (station.id if station else "?"))
		visible = false)
	visibility_changed.connect(func():
		if station:
			GS.trace("estación %s: %s" % [station.id, "abierta" if visible else "cerrada"]))


# --------------------------------------------------------------- izquierda

func _build_left() -> void:
	_panel(Rect2(24, 90, 592, 614))
	# Vista 3D: pedestal girando con el objeto encima
	var view := SubViewportContainer.new()
	view.position = Vector2(54, 98)
	view.size = Vector2(532, 262)
	view.stretch = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(view)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = GS.msaa(Viewport.MSAA_2X)
	view.add_child(_vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.62, 0.68)
	env.environment.ambient_light_energy = 0.75
	_vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.light_energy = 1.15
	_vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 32
	cam.position = Vector3(0, 2.1, 4.6)
	_vp.add_child(cam)
	cam.look_at(Vector3(0, 0.7, 0), Vector3.UP)
	_pedestal = Node3D.new()
	_pedestal.visible = false   # sin peana: solo el objeto, como en los diseños
	_vp.add_child(_pedestal)
	var stone := Color("6d655c")
	StationModels._p(_pedestal, StationModels._cyl(1.25, 1.35, 0.18, 12), stone.darkened(0.15), Vector3(0, 0.09, 0))
	StationModels._p(_pedestal, StationModels._cyl(1.0, 1.08, 0.16, 12), stone, Vector3(0, 0.26, 0))
	var arrow := MeshInstance3D.new()
	var am := PrismMesh.new()
	am.size = Vector3(0.28, 0.2, 0.03)
	arrow.mesh = am
	arrow.material_override = Builder.mat(Color("d9cdb0"))
	arrow.position = Vector3(-0.95, 0.19, 0.75)
	arrow.rotation_degrees = Vector3(-90, 0, 55)
	_pedestal.add_child(arrow)
	_item = Sprite3D.new()
	_item.pixel_size = 0.0125
	_item.position = Vector3(0, 0.7, 0)
	_item.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_item.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_item.shaded = false
	_vp.add_child(_item)
	_model_holder = Node3D.new()
	_model_holder.position = Vector3(0, 0.05, 0)
	_model_holder.rotation.y = -0.55   # tres cuartos, quieto
	_vp.add_child(_model_holder)
	# Nombre, tiempo y descripción
	_name = _lbl("", 30, PAPER, Vector2(48, 370))
	_time = _lbl("", 24, GOLD, Vector2(420, 374))
	_time.size = Vector2(176, 30)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_desc = _lbl("", 21, DESC, Vector2(48, 410))
	_desc.size = Vector2(548, 80)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	var sep := ColorRect.new()
	sep.color = Color("3a3428")
	sep.position = Vector2(44, 500)
	sep.size = Vector2(552, 2)
	_content.add_child(sep)
	# Progreso
	_prog_label = _lbl("PROGRESO", 24, GOLD, Vector2(104, 512))
	_prog_time = _lbl("", 24, GOLD, Vector2(380, 512))
	_prog_time.size = Vector2(216, 30)
	_prog_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var pi := TextureRect.new()
	pi.texture = _tex("res://assets/icons/estaciones/progreso.png")
	pi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pi.position = Vector2(44, 544)
	pi.size = Vector2(48, 48)
	_content.add_child(pi)
	_prog_bar = _bar(Vector2(104, 550), 492, Color("8a7a5c"))
	_prog_text = _lbl("", 22, PAPER, Vector2(104, 552))
	_prog_text.size = Vector2(492, 30)
	_prog_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Energía
	_energy_label = _lbl("ENERGÍA", 24, GOLD, Vector2(104, 604))
	_energy_time = _lbl("", 24, GOLD, Vector2(380, 604))
	_energy_time.size = Vector2(216, 30)
	_energy_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_energy_icon = TextureRect.new()
	_energy_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_energy_icon.position = Vector2(46, 636)
	_energy_icon.size = Vector2(44, 48)
	_content.add_child(_energy_icon)
	_energy_bar = _bar(Vector2(104, 642), 492, Color("f0c43a"))
	_energy_text = _lbl("", 22, PAPER, Vector2(104, 644))
	_energy_text.size = Vector2(492, 30)
	_energy_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_energy_nodes = [_energy_label, _energy_time, _energy_icon, _energy_bar, _energy_text]


# ----------------------------------------------------------------- derecha

func _build_right() -> void:
	_panel(Rect2(640, 90, 616, 614))
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(656, 104)
	_scroll.size = Vector2(590, 486)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE   # se desplaza con _input (arrastrar)
	_content.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(570, 0)
	_list.add_theme_constant_override("separation", 10)
	_scroll.add_child(_list)
	var sep := ColorRect.new()
	sep.color = Color("3a3428")
	sep.position = Vector2(656, 600)
	sep.size = Vector2(584, 2)
	_content.add_child(sep)
	_minus = _btn("−", Rect2(660, 614, 76, 76), false, 40)
	_minus.pressed.connect(func(): set_qty(qty - 1))
	var qbox := Panel.new()
	qbox.position = Vector2(746, 614)
	qbox.size = Vector2(76, 76)
	qbox.add_theme_stylebox_override("panel", _box(Color(0.1, 0.095, 0.075, 0.95), ROW_LINE, 14, 2))
	qbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(qbox)
	_qty_label = _lbl("1", 32, PAPER, Vector2(746, 630))
	_qty_label.size = Vector2(76, 40)
	_qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plus = _btn("+", Rect2(832, 614, 76, 76), false, 40)
	_plus.pressed.connect(func(): set_qty(qty + 1))
	action_btn = _btn("FABRICAR", Rect2(930, 614, 314, 80), true, 34)
	action_btn.icon = _tex("res://assets/icons/estaciones/martillo.png")
	action_btn.add_theme_constant_override("icon_max_width", 46)
	action_btn.add_theme_constant_override("h_separation", 14)
	action_btn.pressed.connect(_on_action)


# ---------------------------------------------------------------- abrir

func open(s: Node3D) -> void:
	station = s
	qty = 1
	selected = 0
	tab = ""
	visible = true
	refresh()


## Icono de la tarjeta: el de los diseños de estaciones si lo hay, si no el del objeto.
func recipe_icon(id: String) -> Texture2D:
	var t := _tex("res://assets/icons/recetas/%s.png" % id)
	return t if t else DB.item_icon(id)


## Imagen grande de la izquierda: la del diseño si la hay, si no el icono de la tarjeta.
func preview_tex(id: String) -> Texture2D:
	var t := _tex("res://assets/icons/preview/%s.png" % id)
	return t if t else recipe_icon(id)


func _station_icon(id: String) -> Texture2D:
	return _tex("res://assets/icons/estaciones/%s.png" % id)


## Categoría de una receta: "cat" en recipes.json o según el tipo del resultado.
## Taller del patio (penal): pestaña de cada categoría de receta. El orden de las pestañas sale del de las recetas;
## lo que no esté aquí va a «Materiales».
const WORKSHOP_TABS := {
	"Trampas": "Trampas", "Armas": "Armas", "Distancia": "Armas", "De fuego": "Armas", "Munición": "Armas",
	"Accesorios": "Armas", "Explosivos": "Armas", "Medicamentos": "Curas", "Medicinas": "Curas", "Alquimia": "Curas",
	"Platos": "Comida", "Comida": "Comida", "Conservas": "Comida", "Líquidos": "Comida", "Agua": "Comida",
	"Herramientas": "Equipo", "Ropa": "Equipo", "Mochilas": "Equipo", "Almacenamiento": "Equipo",
}
const WORKSHOP_ORDER := ["Trampas", "Armas", "Curas", "Comida", "Equipo", "Materiales"]


static func recipe_cat(r: Dictionary) -> String:
	if r.has("cat"):
		return str(r["cat"])
	var d := DB.item(str(r["result"]))
	match str(d.get("type", "")):
		"weapon":
			return "Armas"
		"tool":
			return "Herramientas"
		"wear":
			return "Mochilas" if str(d.get("slot", "")) == "espalda" else "Ropa"
		"consumable":
			return "Medicinas" if d.has("heal") else "Comida"
	return "Recursos"


## Todo lo que se puede hacer en la estación, agrupado por pestaña.
func _all_entries() -> Array:
	var out: Array = []
	if not station.is_built():
		var ph: Array = station.phases()
		for i in ph.size():
			out.append({"kind": "phase", "i": i, "tab": "Obra", "name": "Fase %d: %s" % [i + 1, ph[i].get("name", "")],
				"cost": ph[i].get("cost", {}), "desc": DB.stations[station.id].get("desc", ""), "done": i < station.stage})
		return out
	if station.is_generator():
		_fuel_entries(out, "Combustible", "Cada unidad da %s de energía a la recicladora, la mesa química y el banco de electrónica.")
		return out
	if station.has_plots() and station.is_built():
		station._fit_plots()
		for k in station.plot_count():
			var p = station.plots[k]
			if p == null:
				out.append({"kind": "plot", "idx": k, "tab": "Huecos", "name": "Hueco %d · libre" % (k + 1), "cost": {}, "icon": "",
					"desc": "Hueco libre: planta semillas en la pestaña Plantar."})
			else:
				var crop := str(DB.item(str(p["seed"]))["seed"]["grows"])
				out.append({"kind": "plot", "idx": k, "tab": "Huecos", "name": "Hueco %d · %s" % [k + 1, DB.item_name(crop)], "cost": {}, "icon": crop,
					"desc": "%s creciendo%s. Con compost tarda un 25 %% menos lo que le queda y con humus la mitad (una vez por siembra)." % [
						DB.item_name(crop), " (abonado)" if p.get("fed", false) else ""]})
		for sid in DB.items:
			var sd: Dictionary = DB.item(str(sid)).get("seed", {})
			if sd.is_empty():
				continue
			var crop2 := str(sd["grows"])
			out.append({"kind": "plant", "id": str(sid), "tab": "Plantar", "name": "Plantar %s" % DB.item_name(crop2).to_lower(),
				"cost": {str(sid): 1}, "icon": crop2,
				"desc": "Da %d-%d de %s en %d minutos (y a veces semillas para repetir). %s llena %d de hambre." % [int(sd["qty"][0]), int(sd["qty"][1]),
					DB.item_name(crop2).to_lower(), int(float(sd["time"]) / 60.0), DB.item_name(crop2), int(DB.item(crop2).get("food", 0))]})
	if station.is_farm():
		var f: Dictionary = station.farm()
		var mk := str((f.get("make", {}) as Dictionary).keys()[0])
		var extra: Array = []
		for b in f.get("bonus", {}):
			extra.append(DB.item_name(str(b)).to_lower())
		out.append({"kind": "harvest", "tab": "Producción", "name": "Recoger %s" % DB.item_name(mk).to_lower(), "cost": {}, "icon": mk,
			"desc": "%s Sale %s cada %s (como mucho %d sin recoger)%s." % [DB.stations[station.id].get("desc", ""), DB.item_name(mk).to_lower(),
				"%d min" % roundi(station.farm_every() / 60.0), int(station.farm_max()), (", y a veces " + ", ".join(extra)) if not extra.is_empty() else ""]})
		if station.feeds():
			var per: Dictionary = station.fuel_table()
			for fid in per:
				out.append({"kind": "fuel", "id": str(fid), "tab": "Comedero", "name": "Echar %s" % DB.item_name(str(fid)).to_lower(),
					"cost": {str(fid): 1}, "icon": str(fid),
					"desc": "Cada unidad da para %s. En el comedero caben %d raciones." % [
						("%d huevos" % int(per[fid])) if int(per[fid]) != 1 else "1 huevo", int(station.fuel_max())]})
		return out
	if station.is_collector():
		out.append({"kind": "water", "tab": "Agua", "name": "Beber agua", "cost": {},
			"desc": "%s Bebe hasta quitarte la sed." % DB.stations[station.id].get("desc", ""), "icon": ""})
		out.append({"kind": "fill", "tab": "Agua", "name": "Llenar botellas", "cost": {"botella_vacia": 1}, "icon": "agua_sucia",
			"desc": "Cada botella vacía se llena con %d de agua: sale agua sucia, que se hierve en la cocina de campo o se destila." % int(DB.bal("bottle_water", 10))})
		return out
	if station.is_watch() and not station.hire_info().is_empty():
		var h: Dictionary = station.hire_info()
		for town in h.get("towns", {}):
			var coin := str(h["towns"][town])
			out.append({"kind": "hire", "town": str(town), "tab": "Vigía", "name": "Vigía de %s" % DB.map_name(str(town)),
				"cost": {coin: int(h.get("price", 50))}, "icon": coin,
				"desc": "Un vigía de %s con su ballesta durante %d h. Cuesta %d (%s) y pide %d de confianza con el pueblo (tienes %d). Volver a pagar alarga el turno." % [
					DB.map_name(str(town)), int(h.get("hours", 24)), int(h.get("price", 50)), DB.item_name(coin),
					int(h.get("trust", 50)), GS.trust_of(str(town))]})
	if station.is_watch():
		var who := "La torreta" if station.watch_stat("turret", 0.0) > 0.0 else "El vigía"
		for fid in station.fuel_table():
			out.append({"kind": "fuel", "id": str(fid), "tab": "Munición", "name": "Dejar %s" % DB.item_name(str(fid)).to_lower(),
				"cost": {str(fid): 1}, "icon": str(fid),
				"desc": "%s gasta uno por disparo. Le caben %d." % [who, int(station.fuel_max())]})
	for r in DB.recipes_for(station.id):
		if not station.offer_today(r):
			continue   # caravana: hoy no trae esto
		var rtab := recipe_cat(r)
		if station.is_workshop():   # taller del patio: las de todos los bancos en pocas pestañas grandes
			rtab = WORKSHOP_TABS.get(rtab, "Materiales")
		out.append({"kind": "recipe", "r": r, "tab": rtab, "name": DB.item_name(str(r["result"])),
			"cost": r.get("cost", {}), "desc": str(DB.item(str(r["result"])).get("desc", "")), "icon": str(r["result"])})
	if station.burns():
		_fuel_entries(out, "Fuego", "Cada unidad da %s de fuego. Lo que fabricas gasta el fuego que dura.")
	if not station.is_trader() and not station.is_chest() and station.level < station.max_level():
		var nl: int = station.level + 1
		var opens: Array = station.unlocks_at(nl)
		out.append({"kind": "upgrade", "tab": "Mejorar", "name": "Mejorar a nivel %d" % nl, "icon": "",
			"cost": DB.station_level(station.id, nl).get("cost", {}),
			"desc": ("Desbloquea: %s." % ", ".join(opens)) if not opens.is_empty() else str(DB.stations[station.id].get("desc", ""))})
	if station.id in ["banco_trabajo", "banco_armas", "mesa_costura"]:
		for ref in GS.damaged_items(station.id):
			var it: Dictionary = ref["item"]
			var mx := maxi(int(DB.item(str(it["id"])).get("durability", 1)), 1)
			out.append({"kind": "repair", "ref": ref, "tab": "Reparar", "icon": str(it["id"]),
				"name": "Reparar %s (%d%%)" % [DB.item_name(str(it["id"])), roundi(100.0 * float(it["dur"]) / mx)],
				"cost": GS.repair_cost(it), "desc": "Vuelve a dejarlo como nuevo."})
	return out


func _fuel_entries(out: Array, tab_name: String, desc: String) -> void:
	var per: Dictionary = station.fuel_table()
	var meat := DB.recipe("carne_asada")
	var meat_t: float = station.recipe_time(meat) if str(meat.get("station", "")) == station.id else 0.0
	for fid in per:
		var d := desc % _clock(float(per[fid]))
		if meat_t > 0.0:   # hoguera: se entiende mejor en carnes asadas que en segundos
			d = "Cada unidad da fuego para asar %s de carne%s." % [_portion(float(per[fid]) / meat_t),
				" y en la mitad de tiempo" if DB.stations[station.id].get("fuel_speed", {}).has(fid) else ""]
		out.append({"kind": "fuel", "id": str(fid), "tab": tab_name, "name": "Echar %s" % DB.item_name(str(fid)).to_lower(),
			"cost": {str(fid): 1}, "desc": d, "icon": str(fid)})


static func _portion(x: float) -> String:
	if x >= 1.0:
		return "%d piezas" % roundi(x) if roundi(x) != 1 else "1 pieza"
	return "1/%d" % roundi(1.0 / maxf(x, 0.01))


func refresh() -> void:
	GS.mark(GS.STEP_RECIPES)
	if station == null or not is_instance_valid(station):
		visible = false
		return
	var all := _all_entries()
	tabs = []
	for e in all:
		if not tabs.has(e["tab"]):
			tabs.append(e["tab"])
	var order: Array = WORKSHOP_ORDER if station.is_workshop() else TAB_ORDER
	tabs.sort_custom(func(a, b): return order.find(a) < order.find(b))
	if not tabs.has(tab):
		tab = tabs[0] if not tabs.is_empty() else ""
	entries = all.filter(func(e): return e["tab"] == tab)
	if not station.is_built():
		selected = clampi(station.stage, 0, maxi(entries.size() - 1, 0))
	selected = clampi(selected, 0, maxi(entries.size() - 1, 0))
	# Cabecera
	_icon.texture = _station_icon(station.id)
	_title.text = DB.station_name(station.id).to_upper()
	var tw := _cond.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	_level_label.text = "Nivel %d" % station.level if station.is_built() else "En obra %d/%d" % [station.stage, station.phases().size()]
	_level_pill.position = Vector2(98 + tw + 24, 28)
	_level_pill.size = Vector2.ZERO   # que se ajuste al texto nuevo
	_build_tabs()
	_build_rows()
	_select(selected)


func _build_tabs() -> void:
	GS.mark(GS.STEP_RECIPES)
	for box in [_tabs_box, _tabs_box2] + _tabs_more:
		for c in box.get_children():
			box.remove_child(c)   # fuera ya: si no, la caja sigue midiendo lo de antes y crece hasta tapar la X
			c.queue_free()
		box.size = Vector2.ZERO
		box.visible = false
	_tabs_box.visible = tabs.size() > 1
	var widths: float = float(_tab_widths(21).reduce(func(a, x): return a + x, 0.0)) + 6.0 * maxf(tabs.size() - 1, 0)
	var pill_end := _level_pill.position.x + _level_pill.get_combined_minimum_size().x + 16.0
	var beside := 1172.0 - widths >= pill_end
	# Si no caben junto al nombre van dentro del panel derecho, en tantas filas como hagan falta; con muchas
	# (el taller del patio, que tiene las de todos los bancos) la letra baja para que quepan sin salirse
	var fs := 21
	var rows: Array = [range(tabs.size())]
	if not beside:
		for f in [21, 18, 16, 14]:
			fs = f
			rows = _wrap_tabs(_tab_widths(f), 584.0)
			if rows.size() <= (2 if f == 21 else (3 if f > 14 else 99)):
				break
	var h := 56 if rows.size() == 1 else (48 if rows.size() == 2 else 40)
	while _tabs_more.size() < rows.size() - 2:
		var extra := HBoxContainer.new()
		extra.add_theme_constant_override("separation", 6)
		_content.add_child(extra)
		_tabs_more.append(extra)
	var boxes: Array = [_tabs_box, _tabs_box2] + _tabs_more
	for ri in rows.size():
		for i in rows[ri]:
			var t = tabs[i]
			var b := Button.new()
			b.text = str(t).to_upper()
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(0, h)
			b.add_theme_font_override("font", _cond)
			b.add_theme_font_size_override("font_size", fs)
			var on: bool = t == tab
			var bg := ORANGE if on else Color(0.1, 0.095, 0.075, 0.95)
			for st in ["normal", "hover", "pressed"]:
				var sb := _box(bg, ORANGE.darkened(0.3) if on else ROW_LINE, 14, 2)
				sb.content_margin_left = 14 if fs >= 18 else 9
				sb.content_margin_right = 14 if fs >= 18 else 9
				b.add_theme_stylebox_override(st, sb)
			b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			for k in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(k, INK if on else GOLD)
			var tid: String = t
			b.pressed.connect(func():
				tab = tid
				selected = 0
				qty = 1
				refresh())
			boxes[ri].add_child(b)
	# por encima del panel (si no se ven apagadas), pero sin tapar la X: la caja no recoge toques y la X va encima
	for box in boxes:
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_content.move_child(box, -1)
	if _close and _close.get_parent() == _content:
		_content.move_child(_close, -1)
	if beside:
		_tabs_box.position = Vector2(1172 - widths, 18)
		_scroll.position = Vector2(656, 104)
		_scroll.size = Vector2(590, 486)
		return
	var y := 100.0
	for ri in rows.size():
		boxes[ri].visible = tabs.size() > 1
		boxes[ri].position = Vector2(656, y)
		y += h + 6.0
	_scroll.position = Vector2(656, y + 6.0)
	_scroll.size = Vector2(590, 590.0 - (y + 6.0))


## Ancho de cada pestaña con esa letra.
func _tab_widths(fs: int) -> Array:
	var pad := 34.0 if fs >= 18 else 24.0
	return tabs.map(func(t): return _cond.get_string_size(str(t).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + pad)


## Reparte las pestañas en filas que no pasen de `maxw` (índices por fila).
func _wrap_tabs(ws: Array, maxw: float) -> Array:
	var rows: Array = [[]]
	var acc := 0.0
	for i in ws.size():
		var add: float = ws[i] + (6.0 if not rows[-1].is_empty() else 0.0)
		if acc + add > maxw and not rows[-1].is_empty():
			rows.append([])
			acc = 0.0
			add = ws[i]
		rows[-1].append(i)
		acc += add
	return rows


func _locked_text(e: Dictionary) -> String:
	if e["kind"] != "recipe":
		return ""
	var r: Dictionary = e["r"]
	if GS.level < DB.recipe_unlock(r):
		return "Se desbloquea en el nivel %d" % DB.recipe_unlock(r)
	if not station.recipe_unlocked(r):
		return "Requiere %s de nivel %d" % [DB.station_name(station.id).to_lower(), int(r.get("level", 1))]
	if station.is_trader() and GS.trust_of(station.town()) < int(r.get("trust", 0)):
		return "Necesita %d de confianza" % int(r.get("trust", 0))
	return ""


func _build_rows() -> void:
	GS.mark(GS.STEP_RECIPES)
	for c in _list.get_children():
		c.queue_free()
	_rows.clear()
	for i in entries.size():
		var e: Dictionary = entries[i]
		var row := Button.new()
		row.custom_minimum_size = Vector2(570, 112)
		row.focus_mode = Control.FOCUS_NONE
		row.toggle_mode = false
		var idx := i
		row.pressed.connect(func():
			if not dragged:
				_select(idx))
		# Icono en su caja
		var ib := Panel.new()
		ib.position = Vector2(12, 12)
		ib.size = Vector2(88, 88)
		ib.add_theme_stylebox_override("panel", _box(Color(0.09, 0.085, 0.07), ROW_LINE, 14, 2))
		ib.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ib)
		var ic := TextureRect.new()
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(20, 20)
		ic.size = Vector2(72, 72)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon_id := str(e.get("icon", ""))
		ic.texture = recipe_icon(icon_id) if icon_id != "" else (_station_icon(station.id) if e["kind"] != "water" else DB.ui_icon("agua"))
		row.add_child(ic)
		var ok := (GS.build_has(e["cost"]) if e["kind"] in ["upgrade", "phase"] or (e["kind"] == "recipe" and not station.is_trader()) else GS.has_cost(e["cost"])) and _locked_text(e) == ""
		var name_col := PAPER if ok or e.get("done", false) else RED
		var nm := _lbl(str(e["name"]).to_upper(), 27, name_col, Vector2(114, 10), row)
		nm.size = Vector2(440, 34)
		nm.clip_text = true
		var lock := _locked_text(e)
		if e.get("done", false):
			_lbl("Hecha", 21, Color("9fd36a"), Vector2(116, 56), row)
		elif lock != "":
			_lbl(lock, 21, RED, Vector2(116, 56), row)
		else:
			_cost_line(row, e["cost"], Vector2(116, 52))
		_rows.append(row)
		_list.add_child(row)
	if entries.is_empty():
		var l := Label.new()
		l.text = "Nada que hacer aquí todavía."
		l.add_theme_color_override("font_color", GOLD)
		_list.add_child(l)


## Materiales en una o dos líneas: icono pequeño + "Nombre xN" (en rojo si no llega).
func _cost_line(row: Control, cost: Dictionary, at: Vector2) -> void:
	var x := at.x
	var y := at.y
	for id in cost:
		var need := int(cost[id])
		var have := GS.count(str(id))
		var txt := "%s x%d" % [DB.item_name(str(id)), need]
		var w := _cond.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 34.0
		if x + w > 560.0 and x > at.x:
			x = at.x
			y += 28.0
		var ic := TextureRect.new()
		ic.texture = DB.item_icon(str(id))
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(x, y + 1)
		ic.size = Vector2(24, 24)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)
		_lbl(txt, 20, PAPER if have >= need else RED, Vector2(x + 28, y), row)
		x += w + 10.0


func _select(i: int) -> void:
	GS.mark(GS.STEP_RECIPES)
	selected = clampi(i, 0, maxi(entries.size() - 1, 0))
	for j in _rows.size():
		var on := j == selected
		var bg := Color(0.2, 0.17, 0.11, 0.95) if on else ROW_BG
		var line := Color("c9a15a") if on else ROW_LINE
		for st in ["normal", "hover", "pressed"]:
			(_rows[j] as Button).add_theme_stylebox_override(st, _box(bg, line, 16, 2))
	if entries.is_empty():
		_name.text = ""
		_desc.text = ""
		_item.texture = null
		return
	var e: Dictionary = entries[selected]
	_name.text = str(e["name"]).to_upper()
	_desc.text = str(e["desc"])
	if e["kind"] == "recipe" and str(DB.item(str(e["r"].get("result", ""))).get("type", "")) == "storage":
		# muebles de almacenaje: como en el diseño, la capacidad junto al nombre
		var cap := int(DB.station_level(str(DB.item(str(e["r"]["result"])).get("place", "")), 1).get("storage", 0))
		_time.text = "Capacidad: %d slots" % cap
	elif e["kind"] == "recipe" and station.is_trader():
		var need := int(e["r"].get("trust", 0))
		_time.text = ("Confianza %d" % need) if need > 0 else ("x%d" % int(e["r"].get("qty", 1)))
	elif e["kind"] == "recipe" and GS.recipe_blueprint(e["r"]) != "":
		_time.text = "Necesita: %s" % DB.item_name(GS.recipe_blueprint(e["r"]))
	elif e["kind"] == "recipe":
		_time.text = "Al momento" if station.is_workshop() else "Tiempo: %s" % _clock(station.cook_time(e["r"]))
	else:
		_time.text = ""
	_show_preview(e)
	qty = clampi(qty, 1, _max_qty())
	tick()


func _show_preview(e: Dictionary) -> void:
	GS.mark(GS.STEP_RECIPES)
	for c in _model_holder.get_children():
		c.queue_free()
	var icon_id := str(e.get("icon", ""))
	if e["kind"] == "phase" or e["kind"] == "water" or e["kind"] == "upgrade" or icon_id == "":
		_item.texture = null
		var m := Builder.station_mesh(station.id, station.level + (1 if e["kind"] == "upgrade" else 0))
		for l in m.find_children("*", "Light3D", true, false):
			l.queue_free()
		var size: Vector3 = StationScript().SIZES.get(station.id, Vector3(1.4, 1.0, 1.0))
		var k := 1.5 / maxf(maxf(size.x, size.z), size.y * 1.1)
		m.scale = Vector3.ONE * k
		_model_holder.add_child(m)
	else:
		_item.texture = preview_tex(icon_id)
		var tw := float(_item.texture.get_width()) if _item.texture else 128.0
		var big := ResourceLoader.exists("res://assets/icons/preview/%s.png" % icon_id)
		_item.pixel_size = (2.5 if big else 2.1) / maxf(tw, 1.0)


func _max_qty() -> int:
	if entries.is_empty():
		return 1
	var e: Dictionary = entries[selected]
	if e["kind"] == "recipe":
		return maxi(1, StationScript().max_times(e["r"]))
	if e["kind"] == "fuel" and (station.is_watch() or station.is_farm()):
		return clampi(mini(GS.count(str(e["id"])), int(station.fuel_max() - station.fuel)), 1, 40)
	if e["kind"] == "fuel":
		return clampi(GS.count(str(e["id"])), 1, 20)
	if e["kind"] == "fill":
		return clampi(mini(GS.count("botella_vacia"), int(station.water_now() / float(DB.bal("bottle_water", 10)))), 1, 20)
	return 1


static func StationScript() -> GDScript:
	return load("res://scripts/world/station.gd")


func _cur_kind() -> String:
	return str(entries[selected].get("kind", "")) if selected < entries.size() else ""


func set_qty(n: int) -> void:
	qty = clampi(n, 1, _max_qty())
	tick()


func _clock(t: float) -> String:
	var s := maxi(int(ceil(t)), 0)
	return "%02d:%02ds" % [s / 60, s % 60]


## Barras, textos y botón (se llama cada fotograma con la pantalla abierta).
func tick() -> void:
	if not visible or station == null or not is_instance_valid(station):
		return
	_qty_label.text = str(qty)
	var e: Dictionary = entries[selected] if not entries.is_empty() else {}
	var kind := str(e.get("kind", ""))
	var uses_qty := kind == "recipe" or kind == "fuel" or kind == "fill"
	_minus.disabled = not uses_qty or qty <= 1
	_plus.disabled = not uses_qty or qty >= _max_qty()
	# Progreso
	_prog_label.text = "PROGRESO"
	if not station.is_built():
		var n: int = station.phases().size()
		_prog_bar.value = float(station.stage) / float(n)
		_prog_text.text = "Obra: %d de %d fases" % [station.stage, n]
		_prog_time.text = ""
	elif station.has_plots() and station.is_built() and _cur_kind() in ["plot", "plant"]:
		var busy := 0
		for p in station.plots:
			busy += 1 if p != null else 0
		_prog_label.text = "HUECOS"
		var pe: Dictionary = entries[selected] if selected < entries.size() else {}
		if pe.get("kind", "") == "plot" and station.plots[int(pe["idx"])] != null:
			var k := int(pe["idx"])
			_prog_bar.value = station.plot_progress(k)
			_prog_text.text = "%d %%" % int(station.plot_progress(k) * 100.0)
			_prog_time.text = "¡Listo!" if station.plot_ready(k) else "Faltan " + _clock(float(station.plots[k]["end"]) - GS.now())
		else:
			_prog_bar.value = float(busy) / maxf(station.plot_count(), 1.0)
			_prog_text.text = "%d/%d ocupados" % [busy, station.plot_count()]
			_prog_time.text = ""
	elif station.is_farm():
		station.farm_update()
		var mx: float = station.farm_max()
		_prog_label.text = str(station.farm().get("label", "PRODUCCIÓN"))
		_prog_bar.value = station.stock / mx
		_prog_text.text = "%d/%d" % [int(station.stock), int(mx)] + (("  ·  comida %d" % int(station.fuel)) if station.feeds() else "")
		var nx: float = station.farm_next()
		_prog_time.text = "Lleno" if station.stock >= mx else ("Sin comida" if nx < 0.0 else "Próximo " + _clock(nx))
	elif station.is_collector():
		var w: float = station.water_now()
		_prog_label.text = "AGUA"
		_prog_bar.value = w / station.water_capacity()
		_prog_text.text = "%d/%d" % [int(w), int(station.water_capacity())]
		_prog_time.text = "Lloviendo" if GS.raining() else ""
	elif station.is_generator():
		_prog_bar.value = 0.0
		_prog_text.text = ""
		_prog_time.text = ""
	elif station.is_watch():
		var g: Node3D = station.guard
		var mh: float = station.watch_stat("hp", 140.0)
		_prog_label.text = str(DB.stations[station.id]["watch"].get("label", "VIGÍA"))
		_prog_bar.value = (g.hp / mh) if g and is_instance_valid(g) else 0.0
		_prog_text.text = ("Vida %d/%d" % [maxi(int(g.hp), 0), int(mh)]) if g and is_instance_valid(g) and g.alive() else ("Rota" if g is Turret else "Abatido")
		_prog_time.text = "Alcance %d m" % int(station.watch_stat("range", 18.0))
		if not station.hire_info().is_empty():
			if station.hired():
				_prog_time.text = "Contratado: %s" % station.hire_left_text()
			else:
				_prog_text.text = "Sin vigía"
				_prog_time.text = "Sin contratar"
	elif station.is_trader() and station.town() == "":   # caravana: sin confianza; qué trae hoy
		_prog_label.text = "HOY TRAE"
		_prog_bar.value = 1.0
		_prog_text.text = "%d cosas raras" % GS.caravan_offers().size()
		_prog_time.text = "Cambian mañana"
	elif station.is_trader():
		var tv := GS.trust_of(station.town())
		_prog_label.text = "CONFIANZA"
		_prog_bar.value = float(tv) / float(DB.bal("trust_max", 100))
		_prog_text.text = "%d/%d" % [tv, int(DB.bal("trust_max", 100))]
		_prog_time.text = str(DB.world_map.get(station.town(), {}).get("name", ""))
	elif station.job.is_empty():
		_prog_bar.value = 0.0
		_prog_text.text = "0%"
		_prog_time.text = "Libre"
		if kind == "recipe" and str(DB.item(str(e["r"]["result"])).get("type", "")) == "storage":
			_prog_time.text = "Al momento" if station.is_workshop() else "Tiempo: %s" % _clock(station.cook_time(e["r"]))
	else:
		_prog_bar.value = station.progress()
		_prog_text.text = "%d%%" % int(floor(station.progress() * 100.0))
		var nm := DB.item_name(str(DB.recipe(str(station.job["recipe"])).get("result", "")))
		_prog_time.text = ("%s listo" % nm) if station.is_done() else ("Tiempo: %s" % _clock(station.time_left()))
	# Energía: el generador (y lo que gasta energía); el resto no la necesita
	var gen: Node3D = station if station.is_generator() and station.is_built() else (station._generator() if station.is_built() and station.needs_power() else null)
	var show_energy: bool = station.is_built() and (station.is_generator() or station.needs_power() or station.burns() or station.is_watch())
	for n in _energy_nodes:
		n.visible = show_energy
	_energy_label.text = "MUNICIÓN" if station.is_watch() else ("FUEGO" if station.burns() else "ENERGÍA")
	if show_energy and station.is_watch():
		var aid: String = str(station.fuel_table().keys()[0])
		var aname: String = str(DB.stations[station.id]["watch"].get("ammo_label", "MUNICIÓN"))
		_energy_icon.texture = DB.item_icon(aid)
		_energy_bar.value = station.fuel / station.fuel_max()
		_energy_text.text = "%d/%d" % [int(station.fuel), int(station.fuel_max())]
		_energy_time.text = aname if station.fuel >= 1.0 else "¡SIN %s!" % aname
	elif show_energy and station.burns():
		_energy_icon.texture = _tex("res://assets/icons/estaciones/llama.png")
		var fm: float = station.fuel_max()
		_energy_bar.value = station.fuel / fm
		_energy_text.text = "%d/100" % roundi(100.0 * station.fuel / fm)
		_energy_time.text = "TIEMPO: %s" % _clock(station.fuel)
	elif show_energy:
		_energy_icon.texture = _tex("res://assets/icons/estaciones/bateria.png")
		var mx := float(DB.bal("generator_max", 3600))
		var f: float = gen.fuel if gen else 0.0
		_energy_bar.value = f / mx
		_energy_text.text = "%d/100" % roundi(100.0 * f / mx) if gen else "Sin generador"
		_energy_time.text = "TIEMPO: %s" % _clock(f)
	# Botón
	action_btn.disabled = false
	action_btn.icon = _tex("res://assets/icons/estaciones/martillo.png")
	match kind:
		"recipe":
			var lock := _locked_text(e)
			if station.is_trader():
				action_btn.text = "CAMBIAR" if lock == "" else ("CONF. %d" % int(e["r"].get("trust", 0)))
				action_btn.disabled = lock != "" or not (GS.has_cost(StationScript().cost_times(e["r"], qty)) if station.is_trader() else GS.build_has(StationScript().cost_times(e["r"], qty)))
			elif station.is_done():
				action_btn.text = "RECOGER"
			elif lock != "":
				action_btn.text = ("NIVEL %d" % DB.recipe_unlock(e["r"])) if GS.level < DB.recipe_unlock(e["r"]) else "MEJORAR"
				action_btn.disabled = GS.level < DB.recipe_unlock(e["r"]) or station.level >= station.max_level()
			elif GS.recipe_blueprint(e["r"]) != "":
				action_btn.text = "SIN PLANO"
				action_btn.disabled = true
			elif not station.job.is_empty():
				action_btn.text = "OCUPADO"
				action_btn.disabled = true
			else:
				action_btn.text = "FABRICAR"
				action_btn.disabled = not (GS.has_cost(StationScript().cost_times(e["r"], qty)) if station.is_trader() else GS.build_has(StationScript().cost_times(e["r"], qty)))
		"upgrade":
			action_btn.text = "MEJORAR"
			var need := DB.station_level_unlock(station.id, station.level + 1)
			action_btn.disabled = GS.level < need or not GS.build_has(e["cost"])
		"phase":
			action_btn.text = "AÑADIR"
			action_btn.disabled = e.get("done", false) or int(e["i"]) != station.stage or not GS.build_has(e["cost"])
		"fuel":
			action_btn.text = "DEJAR" if station.is_watch() else "ECHAR"
			action_btn.disabled = GS.count(str(e["id"])) <= 0
		"repair":
			action_btn.text = "REPARAR"
			action_btn.disabled = not GS.has_cost(e["cost"])
		"plot":
			var k := int(e["idx"])
			if station.plots[k] == null:
				action_btn.text = "LIBRE"
				action_btn.disabled = true
			elif station.plot_ready(k):
				action_btn.text = "RECOGER"
				action_btn.disabled = false
			else:
				action_btn.text = "ABONAR"
				action_btn.disabled = bool(station.plots[k].get("fed", false)) or (GS.count("compost") + GS.count("humus")) <= 0
		"plant":
			action_btn.text = "PLANTAR"
			action_btn.disabled = GS.count(str(e["id"])) <= 0 or station.free_plot() < 0
		"hire":
			var hb: String = station.hire_block(str(e["town"]))
			action_btn.text = ("AMPLIAR" if station.hired() and station.hired_from == str(e["town"]) else "CONTRATAR") if hb == "" else (
				"CONF. %d" % int(station.hire_info().get("trust", 50)) if "confianza" in hb else ("FALTAN MONEDAS" if "monedas" in hb else "OCUPADO"))
			action_btn.disabled = hb != ""
		"harvest":
			action_btn.text = "RECOGER"
			action_btn.disabled = station.stock < 1.0
		"water":
			action_btn.text = "BEBER"
			action_btn.disabled = station.water_now() < 1.0
		"fill":
			action_btn.text = "LLENAR"
			action_btn.disabled = GS.count("botella_vacia") <= 0 or station.water_now() < float(DB.bal("bottle_water", 10))
		_:
			action_btn.text = "FABRICAR"
			action_btn.disabled = true


func _on_action() -> void:
	if entries.is_empty():
		return
	var e: Dictionary = entries[selected]
	var why := ""
	match str(e["kind"]):
		"recipe":
			if station.is_done():
				station.collect()
			elif not station.recipe_unlocked(e["r"]) and not station.is_trader():
				# receta de un nivel más alto: MEJORAR lleva a la pestaña de mejora con lo que pide
				tab = "Mejorar"
				selected = 0
				refresh()
				return
			else:
				why = station.start(str(e["r"]["id"]), qty)
		"upgrade":
			why = station.upgrade()
			if why == "":
				tab = ""
		"phase":
			why = station.add_phase()
		"fuel":
			for i in qty:
				why = station.add_fuel(str(e["id"]))
				if why != "":
					break
		"repair":
			why = GS.repair(e["ref"])
		"plot":
			var k := int(e["idx"])
			why = station.harvest_plot(k) if station.plot_ready(k) else station.fertilize(k)
			refresh()
		"plant":
			why = station.plant(str(e["id"]))
			refresh()
		"hire":
			why = station.hire(str(e["town"]))
		"harvest":
			why = station.harvest()
		"water":
			station.drink()
		"fill":
			why = station.fill_bottles(qty)
	if why != "":
		GS.message.emit(why)
	var keep := selected
	refresh()
	_select(keep)


## Lista que se desplaza arrastrando (la de recetas; la pantalla de fabricación usa la de tarjetas).
func _scroll_box() -> ScrollContainer:
	return _scroll


func _input(ev: InputEvent) -> void:
	if not visible:
		return
	GS.mark(GS.STEP_RECIPES)
	# La X cierra al tocarla aunque el botón no llegue a recibir el toque (en el banco de armas no cerraba)
	if ev is InputEventScreenTouch and not ev.pressed and _close and _close.is_visible_in_tree():
		var lp: Vector2 = _close.get_global_transform_with_canvas().affine_inverse() * ev.position
		if Rect2(Vector2.ZERO, _close.size).has_point(lp):
			GS.trace("estación: X tocada (%s)" % (station.id if station else "?"))
			visible = false
			get_viewport().set_input_as_handled()
			return
	var sc := _scroll_box()
	if sc == null or not sc.is_visible_in_tree():
		return
	var inv := sc.get_global_transform_with_canvas().affine_inverse()
	if ev is InputEventScreenTouch:
		if ev.pressed and _drag_idx == -1 and Rect2(Vector2.ZERO, sc.size).has_point(inv * ev.position):
			_drag_idx = ev.index
			_drag_from = ev.position
			_drag_scroll = sc.scroll_vertical
			dragged = false
		elif not ev.pressed and ev.index == _drag_idx:
			_drag_idx = -1
	elif ev is InputEventScreenDrag and ev.index == _drag_idx:
		var dy: float = inv.basis_xform(ev.position - _drag_from).y
		if absf(dy) > 14.0:
			dragged = true
		if dragged:
			sc.scroll_vertical = _drag_scroll - int(dy)
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	GS.mark(GS.STEP_RECIPES)
	_t += delta
	# la vista de la izquierda va quieta: el dibujo girando se notaba plano (2D)
	tick()
