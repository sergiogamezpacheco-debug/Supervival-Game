extends Control
## Tutorial guiado (data/tutorial.json) y consejos de primera vez.
##   Pasos: una tarjeta arriba con el objetivo y su progreso, un aro que late sobre el botón del HUD que toca
##   y una flecha 3D encima del recurso más cercano. Se puede saltar. Estado en GS.tutorial (se guarda).
##   Consejos: la primera vez que entras en una zona («zona:<id>»), abres una estación («estacion:<id>») o usas
##   un sistema («sistema:<clave>») sale una tarjeta con ENTENDIDO. Se apuntan en GS.tutorial["seen"].

const ORANGE := Color("e8a24a")
const PAPER := Color("efe4c8")

var hud: Node
var _card: PanelContainer
var _title: Label
var _text: Label
var _progress: Label
var _ok: Button
var _skip: Button
var _ring: Control
var _arrow: MeshInstance3D
var _tips: Array = []          # cola de consejos pendientes
var _tip_now := ""
var _walk_last := Vector3.INF
var _check_t := 0.0
var _skip_armed := false


func _init(p_hud: Node) -> void:
	hud = p_hud
	name = "Tutorial"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS   # también mientras la zona se calienta en pausa


func _ready() -> void:
	_ring = _Ring.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.visible = false
	add_child(_ring)
	_card = PanelContainer.new()
	_card.name = "Tarjeta"
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.07, 0.05, 0.92)
	st.border_color = ORANGE
	st.set_border_width_all(2)
	st.set_corner_radius_all(14)
	st.set_content_margin_all(14)
	_card.add_theme_stylebox_override("panel", st)
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.offset_left = -265
	_card.offset_right = 265
	_card.offset_top = 104
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_card.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", ORANGE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_progress = Label.new()
	_progress.add_theme_font_size_override("font_size", 20)
	_progress.add_theme_color_override("font_color", PAPER)
	top.add_child(_progress)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_text.custom_minimum_size = Vector2(500, 0)
	_text.add_theme_font_size_override("font_size", 19)
	_text.add_theme_color_override("font_color", PAPER)
	v.add_child(_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	_skip = _button("SALTAR TUTORIAL")
	_skip.pressed.connect(_on_skip)
	row.add_child(_skip)
	_ok = _button("ENTENDIDO")
	_ok.pressed.connect(_on_ok)
	row.add_child(_ok)
	_refresh()


func _button(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 46)
	b.add_theme_font_size_override("font_size", 18)
	return b


# ------------------------------------------------------------ estado

static func steps() -> Array:
	return DB.tutorial.get("steps", [])


## ¿Está en marcha el tutorial guiado? (no los consejos)
func active() -> bool:
	return not bool(GS.tutorial.get("done", false)) and int(GS.tutorial.get("step", 0)) < steps().size()


func step_data() -> Dictionary:
	var i := int(GS.tutorial.get("step", 0))
	return steps()[i] if i < steps().size() else {}


func _advance() -> void:
	var i := int(GS.tutorial.get("step", 0)) + 1
	GS.tutorial["step"] = i
	GS.tutorial.erase("base")
	_walk_last = Vector3.INF
	if i >= steps().size():
		GS.tutorial["done"] = true
		GS.add_xp(30)
		GS.message.emit("Tutorial terminado: +30 de experiencia")
	else:
		SFX.play("clic")
	_start_step()
	_refresh()


## Al empezar un paso se apunta lo que ya había (para los objetivos «gain» y «built»).
func _start_step() -> void:
	var s := step_data()
	if s.is_empty():
		return
	var g: Dictionary = s.get("goal", {})
	match str(g.get("type", "")):
		"gain":
			GS.tutorial["base"] = GS.count(str(g["id"]))
		"built":
			GS.tutorial["base"] = int(GS.stats.get("built", 0))
		"walk":
			GS.tutorial["base"] = 0.0


func restart() -> void:
	GS.tutorial["step"] = 0
	GS.tutorial["done"] = false
	_start_step()
	_refresh()


func _on_skip() -> void:
	if not _skip_armed:
		_skip_armed = true
		_skip.text = "¿SEGURO?"
		return
	GS.tutorial["done"] = true
	_skip_armed = false
	_refresh()


func _on_ok() -> void:
	if _tip_now != "":
		_tip_now = ""
		_refresh()
		return
	var s := step_data()
	if str(s.get("goal", {}).get("type", "")) == "info":
		_advance()


## Progreso del paso actual: [hecho, total] (total 0 = sin contador).
func progress() -> Array:
	var s := step_data()
	var g: Dictionary = s.get("goal", {})
	match str(g.get("type", "")):
		"walk":
			return [int(float(GS.tutorial.get("base", 0.0))), int(g["n"])]
		"item":
			return [mini(GS.count(str(g["id"])), int(g["n"])), int(g["n"])]
		"gain":
			return [clampi(GS.count(str(g["id"])) - int(GS.tutorial.get("base", 0)), 0, int(g["n"])), int(g["n"])]
		"built":
			return [clampi(int(GS.stats.get("built", 0)) - int(GS.tutorial.get("base", 0)), 0, int(g["n"])), int(g["n"])]
	return [0, 0]


func goal_done() -> bool:
	var s := step_data()
	var g: Dictionary = s.get("goal", {})
	match str(g.get("type", "")):
		"walk", "item", "gain", "built":
			var p := progress()
			return p[0] >= p[1]
		"panel":
			return _panel_open(str(g["panel"]))
		"station":
			for st in get_tree().get_nodes_in_group("station"):
				if str(st.get("id")) == str(g["id"]):
					return true
			return false
	return false


func _panel_open(which: String) -> bool:
	var p = {"inventario": hud.get("_inv_panel"), "mapa": hud.get("_map_panel"), "habilidades": hud.get("_skills_panel"),
		"fabricar": hud.get("_craft_panel")}.get(which, null)
	return p != null and p.visible


# ------------------------------------------------------------ consejos

## Consejo de primera vez («zona:refugio», «estacion:hoguera», «sistema:cooperativo»). Se encola si hay otro.
func tip(key: String) -> void:
	if GS.testing and not GS.get("test_tutorial"):
		return
	var tips: Dictionary = DB.tutorial.get("tips", {})
	if not tips.has(key) or GS.tutorial.get("seen", {}).has(key) or key == _tip_now or key in _tips:
		return
	if not GS.tutorial.has("seen"):
		GS.tutorial["seen"] = {}
	GS.tutorial["seen"][key] = true
	_tips.append(key)
	_refresh()


# ------------------------------------------------------------ cada fotograma

func _process(delta: float) -> void:
	if _tip_now == "" and not _tips.is_empty():
		_tip_now = _tips.pop_front()
		_refresh()
	if active():
		var g: Dictionary = step_data().get("goal", {})
		if str(g.get("type", "")) == "walk":
			var w := _world()
			var pl = w.player if w else null
			if pl:
				var p: Vector3 = pl.global_position
				if _walk_last != Vector3.INF:
					var d := p.distance_to(_walk_last)
					if d < 3.0:
						GS.tutorial["base"] = float(GS.tutorial.get("base", 0.0)) + d
				_walk_last = p
		_check_t -= delta
		if _check_t <= 0.0:
			_check_t = 0.3
			if goal_done():
				_advance()
			else:
				_refresh_progress()
	_update_pointers()


func _refresh_progress() -> void:
	if _tip_now != "":
		return
	var p := progress()
	_progress.text = ("%d/%d" % [p[0], p[1]]) if p[1] > 0 else ""


func _refresh() -> void:
	if _card == null:
		return
	_skip_armed = false
	_skip.text = "SALTAR TUTORIAL"
	if _tip_now != "":
		_title.text = "CONSEJO"
		_text.text = str(DB.tutorial.get("tips", {}).get(_tip_now, ""))
		_progress.text = ""
		_ok.visible = true
		_skip.visible = false
		_card.visible = true
		return
	if not active():
		_card.visible = false
		return
	var s := step_data()
	var i := int(GS.tutorial.get("step", 0))
	_title.text = "TUTORIAL %d/%d · %s" % [i + 1, steps().size(), str(s.get("title", "")).to_upper()]
	_text.text = str(s.get("text", ""))
	_ok.visible = str(s.get("goal", {}).get("type", "")) == "info"
	_skip.visible = true
	_refresh_progress()
	_card.visible = true


## Aro sobre el botón del HUD y flecha 3D sobre el recurso del paso. Con una ventana abierta no se ve
## (salvo que el paso sea abrir esa ventana: entonces ya está hecho).
func _update_pointers() -> void:
	var open: bool = hud.any_panel_open()
	_card.visible = (_tip_now != "" or active()) and not open
	var target := str(step_data().get("target", "")) if active() and not open else ""
	var ctl: Control = _hud_target(target) if target.begins_with("hud:") else null
	_ring.visible = ctl != null and ctl.is_visible_in_tree()
	if _ring.visible:
		var r := ctl.get_global_rect()
		_ring.position = r.position - Vector2(10, 10)
		_ring.size = r.size + Vector2(20, 20)
		_ring.queue_redraw()
	var node: Node3D = _res_target(target.substr(4)) if target.begins_with("res:") else null
	if node == null:
		if _arrow:
			_arrow.visible = false
		return
	if _arrow == null or not is_instance_valid(_arrow):
		_arrow = MeshInstance3D.new()
		_arrow.name = "FlechaTutorial"
		var cone := CylinderMesh.new()
		cone.top_radius = 0.38
		cone.bottom_radius = 0.0
		cone.height = 0.8
		_arrow.mesh = cone
		var m := StandardMaterial3D.new()
		m.albedo_color = ORANGE
		m.emission_enabled = true
		m.emission = ORANGE * 0.6
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_arrow.material_override = m
		_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world().add_child(_arrow)
	_arrow.visible = true
	var t := Time.get_ticks_msec() / 1000.0
	_arrow.global_position = node.global_position + Vector3(0, 2.6 + sin(t * 4.0) * 0.25, 0)


func _world() -> Node3D:
	return get_tree().get_first_node_in_group("world") as Node3D


func _hud_target(t: String) -> Control:
	match t:
		"hud:joystick":
			return hud.joystick
		"hud:mochila":
			return hud.inv_btn
		"hud:fabricar":
			return hud.craft_btn
		"hud:construir":
			return hud.build_btn
		"hud:mapa":
			return hud.map_btn
		"hud:nivel":
			return hud.level_badge
		"hud:barras":
			return hud._stats_box
	return null


## Recurso más cercano que da ese objeto («res:madera» → ramas o árbol; «res:arbol» → ese tipo).
func _res_target(what: String) -> Node3D:
	var w := _world()
	if w == null or w.player == null:
		return null
	var best: Node3D = null
	var bd := 1e9
	for r in get_tree().get_nodes_in_group("resource"):
		if r.depleted or not r.visible:
			continue
		var ok: bool = r.kind == what or (str(r.data.get("yield", "")) == what and bool(r.data.get("hand_ok", true)))
		if not ok:
			continue
		var d: float = r.global_position.distance_to(w.player.global_position)
		if d < bd:
			bd = d
			best = r
	return best


class _Ring extends Control:
	func _draw() -> void:
		var t := Time.get_ticks_msec() / 1000.0
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0
		var a := 0.55 + 0.45 * sin(t * 5.0)
		draw_arc(c, r, 0, TAU, 48, Color(0.91, 0.64, 0.29, a), 5.0, true)
		draw_arc(c, r + 6.0 + 4.0 * sin(t * 5.0), 0, TAU, 48, Color(0.91, 0.64, 0.29, a * 0.4), 3.0, true)

	func _process(_d: float) -> void:
		if visible:
			queue_redraw()
