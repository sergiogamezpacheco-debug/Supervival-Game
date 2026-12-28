extends CanvasLayer
## Interfaz: barras de vida/comida/agua, joystick, botón de acción,
## mochila, fabricación a mano, construcción, estaciones y cofres.
## Todo creado por código.

signal build_selected(mode: String, id: String)   # mode: place | upgrade | demolish
signal build_action(action: String)               # rotate | confirm | exit
signal travel_requested(map_id: String)
signal walk_requested(map_id: String)
signal edit_look_requested
signal new_game_requested
signal missions_changed                         # aceptar/entregar: el mundo pone los objetos y suelta lo que no cabe

const LEVEL_COLORS := {
	"hogar": Color("e8d36a"), "verde": Color("5fbf4a"), "amarilla": Color("e6b83a"),
	"roja": Color("d9443c"), "radiactiva": Color("a35ee0"), "segura": Color("4aa3e0"),
}
const LEVEL_NAMES := {
	"hogar": "Tu refugio", "verde": "Peligro bajo", "amarilla": "Peligro medio",
	"roja": "Peligro alto", "radiactiva": "Radiación: solo en grupo", "segura": "Zona segura (supervivientes)",
}

const JoystickScript := preload("res://scripts/ui/joystick.gd")
const TouchButtonScript := preload("res://scripts/ui/touch_button.gd")
const InventoryScript := preload("res://scripts/ui/inventory_screen.gd")

var _open_seen := ""   # ventana abierta (para el registro del vigilante)
var joystick: Control
var detonate_button: Control   # botón DETONAR (cargas con detonador puestas en la zona)
var reload_chip: Control   # botón de recargar (arma a distancia): el cargador en el borde
var grab_button: Control   # con un arma equipada: botón del ARMA, encima del grande (que pasa a ser la mano, fijo)
var action_button: Control
var _bars: Dictionary = {}
var level_badge: Button
var _xp_bar: ProgressBar
var _xp_label: Label
var _xp_pop: Label
var _levelup: PanelContainer
var _levelup_title: Label
var _levelup_text: Label
var _levels_panel: PanelContainer
var _levels_list: VBoxContainer
var minimap: Control
var _stats_box: Control
var _side_box: Control
var _msg: Label
var _msg_timer := 0.0
var _pcts: Dictionary = {}
var _death: Label
var _inv_panel: Control
var inv_btn: Button
var crouch_button: Control
var dodge_button: Control = null   # ya no hay botón de esquivar
var settings_btn: Button
var _settings_panel: Control
var fps_label: Label
var settings_controls: Dictionary = {}
var _clock_icon: TextureRect
var location_label: Label
var _clock_label: Label
var _rain_icon: TextureRect
var _craft_panel: Control   # scripts/ui/craft_screen.gd
var _dialog_panel: PanelContainer   # hablar con un vecino (misiones)
var _dialog_box: VBoxContainer
var _dialog_title: Label
var dialog_npc: Node3D = null
var mission_label: Label           # misiones en curso, bajo el nombre de la zona
var _craft_list: VBoxContainer
var _root: Control
var _build_panel: PanelContainer
var _build_list: VBoxContainer
var _build_bar: PanelContainer
var _build_info: Label
var _build_rotate: Button
var _build_confirm: Button
var _station_panel: Control
var _chest_panel: PanelContainer
var _chest_title: Label
var _chest_left: Label
var _chest_grid: GridContainer
var _chest_bag_grid: GridContainer
var station: Node3D = null       # estación o cofre abierto
var _station_refresh := 0.0
var location := "refugio"
var _map_panel: Control
var _map_area: TextureRect
var _map_route: Control
var _map_marks: Control
var _map_name: Label
var _map_level: Label
var map_buttons: Dictionary = {}
var _map_info: Label
var _map_missions: VBoxContainer   # apartado «Misiones» de la ficha de la zona
var _map_seals: Control            # sellos rojos de las misiones en curso sobre el papel
var _mission_panel: Control        # ficha de una misión (se abre desde el mapa)
var _horse_panel: Control          # ventana del caballo (scripts/ui/horse_screen.gd)
var _horse_box: HBoxContainer      # montado: barras del caballo bajo las tuyas
var _horse_bars: Dictionary = {}
var _map_travel: Button
var _map_walk: Button
var _map_selected := ""
var _status: Label
var build_btn: Button
var craft_btn: Button
var map_btn: Button
var action_icon := ""          # icono que muestra ahora el botón de acción
var _gym_panel: PanelContainer
var _gym_info: Label
var _gym_rows: VBoxContainer


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font_size = 24
	_root.theme = th
	add_child(_root)

	_build_bars()
	_build_controls()
	_build_inventory()
	_build_crafting()
	_build_build_menu()
	_build_build_bar()
	_build_station_panel()
	_build_chest_panel()
	_build_map_panel()
	_build_gym_panel()
	_build_levels_panel()
	_build_dialog_panel()
	_horse_panel = load("res://scripts/ui/horse_screen.gd").new()
	_root.add_child(_horse_panel)
	_build_levelup_banner()
	add_to_group("hud")

	_msg = Label.new()
	_msg.anchor_left = 0.5
	_msg.anchor_right = 0.5
	_msg.offset_left = -320
	_msg.offset_right = 320
	_msg.offset_top = 110
	_msg.offset_bottom = 150
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.add_theme_color_override("font_outline_color", Color.BLACK)
	_msg.add_theme_constant_override("outline_size", 6)
	_root.add_child(_msg)

	_death = Label.new()
	_death.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_death.text = "HAS MUERTO\nTu mochila se ha quedado donde caíste"
	_death.add_theme_font_size_override("font_size", 40)
	_death.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
	_death.add_theme_color_override("font_outline_color", Color.BLACK)
	_death.add_theme_constant_override("outline_size", 10)
	_death.visible = false
	_root.add_child(_death)

	_build_beta_badge()
	_build_coop_badge()
	_build_events_badge()
	tutorial = load("res://scripts/ui/tutorial.gd").new(self)
	_root.add_child(tutorial)
	# El inventario ocupa toda la pantalla: va encima de todo (salvo los avisos).
	_root.move_child(_map_panel, -1)
	_root.move_child(_inv_panel, -1)
	_root.move_child(_station_panel, -1)
	_root.move_child(_settings_panel, -1)
	_root.move_child(_levelup, -1)
	_root.move_child(_msg, -1)
	_root.move_child(tutorial, -1)
	GS.stats_changed.connect(_refresh_stats)
	GS.inventory_changed.connect(_refresh_inventory)
	GS.inventory_changed.connect(refresh_missions)
	GS.message.connect(show_message)
	GS.xp_gained.connect(_on_xp)
	GS.leveled_up.connect(_on_level_up)
	_refresh_stats()
	_refresh_inventory()


# ------------------------------------------------------------------ barras

func _build_bars() -> void:
	var box := VBoxContainer.new()
	_stats_box = box
	box.position = Vector2(20, 16)
	box.add_theme_constant_override("separation", 6)
	_root.add_child(box)
	# Nivel: insignia redonda con anillo de experiencia y barra fina con los puntos
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 8)
	level_badge = Button.new()
	level_badge.flat = true
	level_badge.custom_minimum_size = Vector2(56, 56)
	level_badge.focus_mode = Control.FOCUS_NONE
	level_badge.draw.connect(func():
		var c := level_badge.size / 2.0
		var r := minf(c.x, c.y) - 2.0
		level_badge.draw_circle(c, r, Color(0.055, 0.07, 0.047, 0.9))
		if GS.frame_id != "madera" and GS.frame_ok(GS.frame_id):   # marco ganado con las medallas
			level_badge.draw_arc(c, r + 1.0, 0.0, TAU, 48, GS.frame_color(), 3.0, true)
		level_badge.draw_arc(c, r - 3.0, 0.0, TAU, 48, Color(0.91, 0.86, 0.72, 0.2), 5.0, true)
		level_badge.draw_arc(c, r - 3.0, -PI / 2.0, -PI / 2.0 + TAU * GS.xp_progress(), 48, Color("e8b84a"), 5.0, true)
		var f := level_badge.get_theme_default_font()
		var txt := str(GS.level)
		var fs := 24 if GS.level < 100 else 19
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		level_badge.draw_string(f, Vector2(c.x - w / 2.0, c.y + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("f3ead2"))
		if GS.skill_points() > 0:   # puntos de habilidad sin gastar: punto rojo
			level_badge.draw_circle(c + Vector2(r * 0.72, -r * 0.72), 8.0, Color("d6352a"))
			level_badge.draw_circle(c + Vector2(r * 0.72, -r * 0.72), 8.0, Color("1d1912"), false, 2.0))
	level_badge.pressed.connect(open_skills)
	lrow.add_child(level_badge)
	var lcol := VBoxContainer.new()
	lcol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lcol.add_theme_constant_override("separation", 2)
	_xp_label = Label.new()
	_xp_label.add_theme_font_size_override("font_size", 17)
	_xp_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_xp_label.add_theme_constant_override("outline_size", 5)
	lcol.add_child(_xp_label)
	var xrow := HBoxContainer.new()
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(176, 10)
	_xp_bar.show_percentage = false
	var xf := StyleBoxFlat.new()
	xf.bg_color = Color("e8b84a")
	xf.set_corner_radius_all(4)
	var xb := StyleBoxFlat.new()
	xb.bg_color = Color(0, 0, 0, 0.5)
	xb.set_corner_radius_all(4)
	_xp_bar.add_theme_stylebox_override("fill", xf)
	_xp_bar.add_theme_stylebox_override("background", xb)
	xrow.add_child(_xp_bar)
	_xp_pop = Label.new()
	_xp_pop.add_theme_font_size_override("font_size", 17)
	_xp_pop.add_theme_color_override("font_color", Color("f6d27e"))
	_xp_pop.add_theme_color_override("font_outline_color", Color.BLACK)
	_xp_pop.add_theme_constant_override("outline_size", 5)
	_xp_pop.modulate.a = 0.0
	xrow.add_child(_xp_pop)
	lcol.add_child(xrow)
	lrow.add_child(lcol)
	box.add_child(lrow)
	for def in [["health", "vida", Color("d9443c")], ["food", "comida", Color("e09a3a")], ["water", "agua", Color("3a8fe0")], ["stamina", "energia", Color("d6c22e")]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var ic := TextureRect.new()
		ic.texture = DB.ui_icon(def[1])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.custom_minimum_size = Vector2(30, 30)
		row.add_child(ic)
		var bar := ProgressBar.new()
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size = Vector2(210, 22)
		bar.show_percentage = false
		var fill := StyleBoxFlat.new()
		fill.bg_color = def[2]
		fill.set_corner_radius_all(6)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.5)
		bg.set_corner_radius_all(6)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", bg)
		row.add_child(bar)
		var pct := Label.new()
		pct.custom_minimum_size = Vector2(44, 0)
		pct.add_theme_font_size_override("font_size", 19)
		pct.add_theme_color_override("font_outline_color", Color.BLACK)
		pct.add_theme_constant_override("outline_size", 5)
		row.add_child(pct)
		box.add_child(row)
		_bars[def[0]] = bar
		_pcts[def[0]] = pct
	_build_horse_bars(box)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 20)
	_status.add_theme_color_override("font_color", Color("8fe36a"))
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	_status.add_theme_constant_override("outline_size", 5)
	box.add_child(_status)
	# Objetivos: las misiones aceptadas, siempre a la vista (se tocan para ver la ficha)
	objectives = VBoxContainer.new()
	objectives.add_theme_constant_override("separation", 0)
	objectives.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(objectives)
	var tm := Timer.new()
	tm.wait_time = 1.5
	tm.autostart = true
	tm.timeout.connect(refresh_objectives)
	add_child(tm)
	refresh_objectives.call_deferred()


var objectives: VBoxContainer
var _obj_sig := ""


func refresh_objectives() -> void:
	if objectives == null:
		return
	var ids: Array = GS.active_missions()
	var lines: Array = []
	for id in ids.slice(0, 3):
		lines.append(GS.objective_line(str(id)))
	var sig := "|".join(lines)
	if sig == _obj_sig:
		return
	_obj_sig = sig
	for c in objectives.get_children():
		c.queue_free()
	if lines.is_empty():
		return
	var head := Label.new()
	head.text = "OBJETIVOS" + ((" (+%d)" % (ids.size() - 3)) if ids.size() > 3 else "")
	head.add_theme_font_size_override("font_size", 15)
	head.add_theme_color_override("font_color", Color("e8b84a"))
	head.add_theme_color_override("font_outline_color", Color.BLACK)
	head.add_theme_constant_override("outline_size", 4)
	objectives.add_child(head)
	for i in lines.size():
		var b := Button.new()
		b.flat = true
		b.text = "• " + str(lines[i])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 26)
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_color", Color("8fe36a") if "¡hecha!" in str(lines[i]) else Color("f3ead2"))
		b.add_theme_color_override("font_outline_color", Color.BLACK)
		b.add_theme_constant_override("outline_size", 4)
		b.focus_mode = Control.FOCUS_NONE
		var mid: String = ids[i]
		b.pressed.connect(func(): open_mission_sheet(mid))
		objectives.add_child(b)


func _refresh_stats() -> void:
	var hb: ProgressBar = _bars["health"]
	var fb: ProgressBar = _bars["food"]
	var wb: ProgressBar = _bars["water"]
	hb.max_value = GS.max_health()
	fb.max_value = float(DB.bal("max_food", 100))
	wb.max_value = float(DB.bal("max_water", 100))
	hb.value = GS.health
	fb.value = GS.food
	wb.value = GS.water
	for k in ["health", "food", "water"]:
		_pcts[k].text = "%d" % roundi(100.0 * _bars[k].value / maxf(_bars[k].max_value, 1.0))
	_refresh_stamina()
	_refresh_level()


## Minimapa redondo bajo las barras (necesita el mundo para la cámara cenital).
func add_minimap(world: Node3D) -> void:
	_settings_panel.world = world
	minimap = load("res://scripts/ui/minimap.gd").new()
	# Esquina superior derecha; los botones del lateral van debajo
	minimap.anchor_left = 1.0
	minimap.anchor_right = 1.0
	minimap.offset_left = -16.0 - minimap.SIZE - minimap.EXTRA
	minimap.offset_right = -16.0
	minimap.offset_top = 12.0
	minimap.offset_bottom = 12.0 + minimap.SIZE
	_root.add_child(minimap)
	_root.move_child(minimap, 1)
	minimap.setup(world)
	_settings_panel.apply_graphics.call_deferred(world)


func _refresh_level() -> void:
	if _xp_bar == null:
		return
	_xp_bar.value = GS.xp_progress() * 100.0
	if GS.level >= DB.max_level():
		_xp_label.text = "Nivel %d (máximo)" % GS.level
	else:
		_xp_label.text = "Nivel %d · %d/%d" % [GS.level, GS.xp, GS.xp_needed()]
	level_badge.queue_redraw()


var _xp_acc := 0
var _xp_tween: Tween
func _on_xp(amount: int) -> void:
	_xp_acc += amount
	_xp_pop.text = " +%d" % _xp_acc
	_xp_pop.modulate.a = 1.0
	if _xp_tween:
		_xp_tween.kill()
	_xp_tween = create_tween()
	_xp_tween.tween_interval(1.2)
	_xp_tween.tween_property(_xp_pop, "modulate:a", 0.0, 0.5)
	_xp_tween.tween_callback(func(): _xp_acc = 0)
	_refresh_level()


# ------------------------------------------------------------------ niveles

func _build_levelup_banner() -> void:
	_levelup = PanelContainer.new()
	_levelup.anchor_left = 0.5
	_levelup.anchor_right = 0.5
	_levelup.offset_left = -330
	_levelup.offset_right = 330
	_levelup.offset_top = 150
	_levelup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.03, 0.88)
	sb.border_color = Color("e8b84a")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(18)
	_levelup.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_levelup.add_child(v)
	_levelup_title = Label.new()
	_levelup_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_levelup_title.add_theme_font_size_override("font_size", 46)
	_levelup_title.add_theme_color_override("font_color", Color("f6d27e"))
	v.add_child(_levelup_title)
	_levelup_text = Label.new()
	_levelup_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_levelup_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_levelup_text.add_theme_font_size_override("font_size", 21)
	_levelup_text.add_theme_color_override("font_color", Color("f3ead2"))
	v.add_child(_levelup_text)
	_levelup.visible = false
	_root.add_child(_levelup)


var _levelup_tween: Tween
var loading: LoadingScreen = null   # pantalla de carga al cambiar de zona (mapa, nombre, consejo y barra)


func show_loading(where: String, id := "") -> void:
	if loading == null:
		loading = LoadingScreen.new()
		_root.add_child(loading)
	loading.setup(id if id != "" else GS.current_map)
	loading.visible = true


func hide_loading() -> void:
	if loading:
		loading.queue_free()
		loading = null
	LoadingScreen.tip = ""
func _on_level_up(lv: int, unlocks: Array, reward: Dictionary) -> void:
	var w := get_tree().get_first_node_in_group("world")
	if w and w.get("player") and not GS.loading:
		w.player.gesture("Yes", 1.4)   # celebra la subida de nivel
	_levelup_title.text = "¡NIVEL %d!" % lv
	var lines := PackedStringArray()
	if not unlocks.is_empty():
		lines.append("Desbloqueado: " + ", ".join(PackedStringArray(unlocks)))
	if not reward.is_empty():
		var parts := PackedStringArray()
		for id in reward:
			parts.append("%d %s" % [int(reward[id]), DB.item_name(str(id))])
		lines.append("Recompensa: " + ", ".join(parts))
	lines.append("Vida al máximo")
	var nx := DB.next_unlock_level(lv)
	if nx > 0 and unlocks.is_empty():
		lines.append("Próximo desbloqueo en el nivel %d" % nx)
	_levelup_text.text = "\n".join(lines)
	_levelup.visible = true
	_levelup.modulate.a = 1.0
	_levelup.scale = Vector2(0.85, 0.85)
	_levelup.pivot_offset = Vector2(330, 60)
	if _levelup_tween:
		_levelup_tween.kill()
	_levelup_tween = create_tween()
	_levelup_tween.tween_property(_levelup, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_levelup_tween.tween_interval(3.5)
	_levelup_tween.tween_property(_levelup, "modulate:a", 0.0, 0.6)
	_levelup_tween.tween_callback(func(): _levelup.visible = false)
	_refresh_level()
	if _levels_panel and _levels_panel.visible:
		_refresh_levels()


func _build_levels_panel() -> void:
	var parts := _panel("Niveles", Vector2(420, 300))
	_levels_panel = parts[0]
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(780, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parts[1].add_child(scroll)
	_levels_list = VBoxContainer.new()
	_levels_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_levels_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_levels_list)


func open_levels() -> void:
	close_panels()
	_refresh_levels()
	_levels_panel.visible = true


## Nivel actual, cuánto falta y lo que se va desbloqueando (los próximos 6 hitos).
func _refresh_levels() -> void:
	for c in _levels_list.get_children():
		c.queue_free()
	var head := Label.new()
	head.add_theme_font_size_override("font_size", 22)
	if GS.level >= DB.max_level():
		head.text = "Nivel %d: has llegado al máximo." % GS.level
	else:
		head.text = "Nivel %d · te faltan %d de experiencia para el %d" % [GS.level, GS.xp_needed() - GS.xp, GS.level + 1]
	_levels_list.add_child(head)
	var sk := Button.new()
	sk.text = "HABILIDADES (%d puntos)" % GS.skill_points()
	sk.custom_minimum_size = Vector2(320, 48)
	sk.add_theme_font_size_override("font_size", 20)
	sk.pressed.connect(open_skills)
	_levels_list.add_child(sk)
	var how := Label.new()
	how.autowrap_mode = TextServer.AUTOWRAP_WORD
	how.custom_minimum_size.x = 740
	how.add_theme_font_size_override("font_size", 17)
	how.add_theme_color_override("font_color", Color(0.91, 0.86, 0.72, 0.7))
	how.text = "Ganas experiencia recogiendo materiales, abatiendo infectados y animales, fabricando, construyendo, registrando cajas y visitando zonas nuevas. Al subir de nivel recuperas toda la vida."
	_levels_list.add_child(how)
	var shown := 0
	var lv := GS.level
	while shown < 6:
		lv = DB.next_unlock_level(lv)
		if lv == 0:
			break
		shown += 1
		var row := Label.new()
		row.autowrap_mode = TextServer.AUTOWRAP_WORD
		row.custom_minimum_size.x = 740
		row.add_theme_font_size_override("font_size", 19)
		row.text = "Nivel %d — %s" % [lv, ", ".join(PackedStringArray(DB.unlocks_at(lv)))]
		row.add_theme_color_override("font_color", Color("f6d27e") if shown == 1 else Color("f3ead2"))
		_levels_list.add_child(row)
	if shown == 0:
		var more := Label.new()
		more.text = "Todo desbloqueado por ahora. Llegarán zonas y objetos nuevos."
		_levels_list.add_child(more)


func _refresh_stamina() -> void:
	var sb: ProgressBar = _bars["stamina"]
	sb.max_value = GS.max_stamina()
	sb.value = GS.stamina
	_pcts["stamina"].text = "%d" % roundi(100.0 * GS.stamina / maxf(GS.max_stamina(), 1.0))


# --------------------------------------------------------------- controles

func _build_controls() -> void:
	joystick = JoystickScript.new()
	joystick.anchor_left = 0.0
	joystick.anchor_right = 0.45
	joystick.anchor_top = 0.35
	joystick.anchor_bottom = 1.0
	_root.add_child(joystick)

	action_button = TouchButtonScript.new()
	action_button.anchor_left = 1.0
	action_button.anchor_right = 1.0
	action_button.anchor_top = 1.0
	action_button.anchor_bottom = 1.0
	action_button.offset_left = -236
	action_button.offset_right = -46
	action_button.offset_top = -216
	action_button.offset_bottom = -26
	_root.add_child(action_button)

	# Arma a distancia: su icono con las balas; tocarlo recarga el cargador
	reload_chip = TouchButtonScript.new()
	reload_chip.name = "Recargar"
	reload_chip.anchor_left = 1.0
	reload_chip.anchor_right = 1.0
	reload_chip.anchor_top = 1.0
	reload_chip.anchor_bottom = 1.0
	reload_chip.offset_left = -360
	reload_chip.offset_right = -250
	reload_chip.offset_top = -262
	reload_chip.offset_bottom = -152
	reload_chip.base_color = Color(0.5, 0.42, 0.3)
	reload_chip.set_text("Recargar")
	reload_chip.set_icon(DB.ui_icon("recargar"))
	reload_chip.visible = false
	reload_chip.pressed_changed.connect(func(on: bool):
		if on:
			reload_pressed())
	_root.add_child(reload_chip)

	# Detonador: sale si tienes cargas puestas en la zona; hace saltar todas a la vez
	detonate_button = TouchButtonScript.new()
	detonate_button.name = "Detonar"
	detonate_button.anchor_left = 1.0
	detonate_button.anchor_right = 1.0
	detonate_button.anchor_top = 1.0
	detonate_button.anchor_bottom = 1.0
	detonate_button.offset_left = -480
	detonate_button.offset_right = -370
	detonate_button.offset_top = -262
	detonate_button.offset_bottom = -152
	detonate_button.base_color = Color(0.62, 0.22, 0.16)
	detonate_button.set_text("Detonar")
	detonate_button.set_icon(DB.ui_icon("detonar"))
	detonate_button.visible = false
	detonate_button.pressed_changed.connect(func(on: bool):
		if on:
			get_tree().call_group("world", "detonate"))
	_root.add_child(detonate_button)

	# La mano: con un arma en la mano el botón grande dispara; este coge, abre o habla con lo de al lado
	grab_button = TouchButtonScript.new()
	grab_button.name = "Mano"
	grab_button.anchor_left = 1.0
	grab_button.anchor_right = 1.0
	grab_button.anchor_top = 1.0
	grab_button.anchor_bottom = 1.0
	grab_button.offset_left = -330   # encima y a la izquierda del grande: sin pisar la columna de botones ni el de recargar
	grab_button.offset_right = -180
	grab_button.offset_top = -420
	grab_button.offset_bottom = -270
	grab_button.set_text("Atacar")
	grab_button.visible = false
	_root.add_child(grab_button)

	# Agacharse: más lento y silencioso; golpe por sorpresa x3
	crouch_button = TouchButtonScript.new()
	crouch_button.anchor_left = 1.0
	crouch_button.anchor_right = 1.0
	crouch_button.anchor_top = 1.0
	crouch_button.anchor_bottom = 1.0
	crouch_button.offset_left = -360
	crouch_button.offset_right = -250
	crouch_button.offset_top = -140
	crouch_button.offset_bottom = -30
	crouch_button.base_color = Color(0.45, 0.5, 0.4)
	crouch_button.set_text("Agachar")
	crouch_button.set_icon(DB.ui_icon("agachar"))
	crouch_button.pressed_changed.connect(func(on: bool):
		if on:
			toggle_crouch())
	_root.add_child(crouch_button)

	# (el botón de esquivar se quitó: el usuario no lo quería)

	# Ajustes
	settings_btn = _big_button("ajustes", "Ajustes")
	settings_btn.custom_minimum_size = Vector2(56, 56)
	settings_btn.anchor_left = 0.5
	settings_btn.anchor_right = 0.5
	settings_btn.offset_left = -28
	settings_btn.offset_right = 28
	settings_btn.offset_top = 6
	settings_btn.offset_bottom = 62
	settings_btn.pressed.connect(func(): _toggle(_settings_panel))
	_root.add_child(settings_btn)
	_build_settings()

	# Reloj: sol o luna, hora y lluvia
	var clock := PanelContainer.new()
	clock.anchor_left = 0.5
	clock.anchor_right = 0.5
	clock.offset_left = -95
	clock.offset_right = 95
	clock.offset_top = 10
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.055, 0.07, 0.047, 0.7)
	csb.set_corner_radius_all(22)
	csb.content_margin_left = 12
	csb.content_margin_right = 16
	csb.content_margin_top = 4
	csb.content_margin_bottom = 4
	clock.add_theme_stylebox_override("panel", csb)
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ch := HBoxContainer.new()
	ch.alignment = BoxContainer.ALIGNMENT_CENTER
	ch.add_theme_constant_override("separation", 8)
	clock.add_child(ch)
	_clock_icon = TextureRect.new()
	_clock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_clock_icon.custom_minimum_size = Vector2(36, 36)
	ch.add_child(_clock_icon)
	_clock_label = Label.new()
	_clock_label.add_theme_font_size_override("font_size", 26)
	ch.add_child(_clock_label)
	_rain_icon = TextureRect.new()
	_rain_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rain_icon.custom_minimum_size = Vector2(34, 34)
	_rain_icon.texture = DB.ui_icon("lluvia")
	ch.add_child(_rain_icon)
	_root.add_child(clock)
	clock.visible = false   # la hora, el tiempo y la temperatura van junto al minimapa
	# Zona en la que estás, debajo del reloj
	location_label = Label.new()
	location_label.anchor_left = 0.5
	location_label.anchor_right = 0.5
	location_label.offset_left = -160
	location_label.offset_right = 160
	location_label.offset_top = 62
	location_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	location_label.add_theme_font_size_override("font_size", 22)
	location_label.add_theme_color_override("font_color", Color("f3ead2"))
	location_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	location_label.add_theme_constant_override("outline_size", 6)
	location_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(location_label)

	# misiones en curso: a la izquierda, bajo las barras (en el centro tapaban los avisos)
	mission_label = Label.new()
	mission_label.custom_minimum_size = Vector2(430, 0)
	mission_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	mission_label.add_theme_font_size_override("font_size", 17)
	mission_label.add_theme_color_override("font_color", Color("f3c33a"))
	mission_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	mission_label.add_theme_constant_override("outline_size", 5)
	mission_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# ya no se ve: repetía lo mismo que OBJETIVOS y se montaba encima del estado (texto verde). Se sigue
	# rellenando porque otras partes (y los tests) leen su texto.
	mission_label.visible = false
	_root.add_child(mission_label)
	refresh_missions()

	var side := VBoxContainer.new()
	_side_box = side
	side.anchor_left = 1.0
	side.anchor_right = 1.0
	side.offset_left = -200
	side.offset_right = -24
	side.offset_top = 214   # debajo del minimapa
	side.add_theme_constant_override("separation", 6)
	_root.add_child(side)
	inv_btn = _make_inv_button()
	side.add_child(inv_btn)
	craft_btn = _big_button("fabricar", "Fabricar")
	craft_btn.pressed.connect(func():
		var opening := not _craft_panel.visible
		close_panels()
		if opening:
			_craft_panel.open_craft())
	side.add_child(craft_btn)
	build_btn = _big_button("construir", "Construir")
	build_btn.pressed.connect(func(): _toggle(_build_panel))
	side.add_child(build_btn)
	map_btn = _big_button("mapa", "Mapa")
	map_btn.pressed.connect(func():
		_toggle(_map_panel)
		_refresh_map())
	side.add_child(map_btn)


## Abre el mapa (al llegar al borde de una zona).
func open_map() -> void:
	if not _map_panel.visible:
		_toggle(_map_panel)
		_refresh_map()


## Botón redondo del lateral con un icono (sin texto).
func _big_button(icon_name: String, tip: String) -> Button:
	var b := Button.new()
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(70, 70)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.icon = DB.ui_icon(icon_name)   # lo dibuja el propio botón, centrado
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, empty)
	b.add_theme_constant_override("icon_max_width", 1)
	b.add_theme_color_override("icon_normal_color", Color(1, 1, 1, 0))
	b.add_theme_color_override("icon_hover_color", Color(1, 1, 1, 0))
	b.add_theme_color_override("icon_pressed_color", Color(1, 1, 1, 0))
	b.add_theme_color_override("icon_focus_color", Color(1, 1, 1, 0))
	b.draw.connect(func():
		var c := b.size / 2.0
		var r := minf(c.x, c.y) - 2.0
		b.draw_circle(c, r, Color(0.055, 0.07, 0.047, 0.92 if b.button_pressed or b.is_pressed() else 0.78))
		b.draw_arc(c, r - 1.0, 0.0, TAU, 48, Color(0.91, 0.86, 0.72, 0.3), 2.0, true)
		var sz := r * 1.3
		b.draw_texture_rect(b.icon, Rect2(c - Vector2(sz, sz) / 2.0, Vector2(sz, sz)), false))
	return b


## Botón de acción: icono de lo que se va a usar y borde con su estado.
## info viene de player.action_info(); "missing": falta la herramienta (se ve en gris).
## ¿El objetivo del jugador es algo que no se ataca? (con arma en la mano no debería pasar: va a la mano)
func player_target_is_thing() -> bool:
	var p := get_tree().get_first_node_in_group("player")
	var t = p.get("target") if p else null
	return t != null and is_instance_valid(t) and not t.is_in_group("creature")


## Botón que ataca o dispara: el de encima con un arma en la mano; si no, el grande.
func weapon_button() -> Control:
	return grab_button if GS.hand != null and grab_button != null else action_button


func set_action(label: String, info: Dictionary = {}) -> void:
	var btn: Control = weapon_button()
	if btn != action_button:   # el arma, encima: siempre se puede pulsar (sin objetivo golpea o dispara al frente)
		if label == "" or (player_target_is_thing()):
			label = "Disparar" if GS.hand_ranged() else ("Lanzar" if GS.hand_throws() else "Atacar")
		info = {"icon": str(GS.hand["id"]), "item": GS.hand, "ui": false}
	btn.set_text(label if label != "" else "Acción")
	btn.set_enabled(label != "" and not bool(info.get("missing", false)))
	if info.is_empty():
		return
	action_icon = str(info["icon"])
	btn.set_icon(DB.ui_icon(action_icon) if info["ui"] else (DB.stack_icon(info["item"]) if info.get("item") is Dictionary else DB.item_icon(action_icon)))
	var it = info["item"]
	var ring := -1.0
	if it != null and it.has("dur"):
		ring = float(it["dur"]) / maxf(float(DB.item(str(it["id"])).get("durability", 1)), 1.0)
	var badge := ""
	if GS.hand_ranged() and it == GS.hand:
		# arma de fuego o arco: el propio botón enseña las balas (borde = cargador o avance de la recarga)
		badge = ammo_text()
		var p := get_tree().get_first_node_in_group("player")
		var prog: float = p.reload_progress() if p else -1.0
		ring = prog if prog >= 0.0 else (float(GS.mag()) / maxf(float(GS.mag_size()), 1.0))
	btn.set_ring(ring)
	btn.set_badge(badge)
	_refresh_reload_chip()


## El icono del arma a distancia (con el cargador y las balas que llevas) junto al botón de acción.
## El botón DETONAR solo con cargas puestas en la zona (lo llama el mundo cada fotograma).
func refresh_detonate(n_charges: int) -> void:
	if detonate_button:
		detonate_button.visible = n_charges > 0 and not any_panel_open()


func _refresh_reload_chip() -> void:
	if reload_chip == null:
		return

	var p := get_tree().get_first_node_in_group("player")
	# las balas van en el botón de acción; este es solo para recargar (si cabe algo en el cargador)
	var show: bool = GS.hand_ranged() and not any_panel_open() and GS.mag_size() > 0 and (GS.mag() < GS.mag_size() or (p != null and p.reload_progress() >= 0.0))
	reload_chip.visible = show
	if not show:
		return
	var prog: float = p.reload_progress() if p else -1.0
	reload_chip.set_ring(prog if prog >= 0.0 else (float(GS.mag()) / maxf(float(GS.mag_size()), 1.0)))


## Con un arma en la mano: el botón grande es la mano (fijo: coge o abre lo que tienes cerca, en gris si no hay
## nada) y el del arma va encima. Sin arma, el de encima no sale.
func refresh_grab(w: Node3D) -> void:
	if grab_button == null:
		return
	var armed := GS.hand != null
	var show: bool = armed and not any_panel_open()
	grab_button.visible = show
	if not show and grab_button.held:
		grab_button._set_held(false)
	if not armed:
		return
	if show and tutorial:
		tutorial.tip("sistema:mano_armado")
	var t: Node3D = w.hand_target if w else null
	var ok: bool = t != null and is_instance_valid(t)
	action_button.set_text(t.action_label() if ok and t.has_method("action_label") else "Mano")
	var ring := -1.0
	var missing := false
	hand_icon = "mano"
	if ok and t.is_in_group("resource"):   # árbol, roca…: la herramienta que se usará (en gris si no la llevas)
		var info: Dictionary = w.player.action_info()
		hand_icon = str(info["icon"])
		missing = bool(info.get("missing", false))
		var it = info.get("item")
		if it is Dictionary and it.has("dur"):
			ring = float(it["dur"]) / maxf(float(DB.item(str(it["id"])).get("durability", 1)), 1.0)
		action_button.set_icon(DB.ui_icon(hand_icon) if info["ui"] else DB.item_icon(hand_icon))
	else:
		if ok and t.has_method("action_icon"):
			hand_icon = str(t.action_icon())
		action_button.set_icon(DB.ui_icon(hand_icon))
	action_button.set_enabled(ok and not missing)
	action_button.set_ring(ring)
	action_button.set_badge("")


## Tocar el arma: recarga el cargador (si cabe y hay munición).
func reload_pressed() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return
	match str(p.start_reload()):
		"":
			pass
		"lleno":
			GS.message.emit("El cargador está lleno")
		"sin munición":
			GS.message.emit("Sin munición: %s" % DB.item_name(GS.ammo_id()))
			SFX.play("error", -6.0)


## Balas del arma en la mano: "cargador/capacidad  en la mochila" (arcos: flechas que llevas).
static func ammo_text() -> String:
	if not GS.hand_ranged():
		return ""
	if GS.mag_size() <= 1:
		return str(GS.mag() + GS.ammo_left())
	return "%d/%d  %d" % [GS.mag(), GS.mag_size(), GS.ammo_left()]


func _toggle(panel: Control) -> void:
	var opening := not panel.visible
	close_panels()
	panel.visible = opening
	if opening:
		_refresh_inventory()


var hand_icon := ""   # con arma: lo que enseña el botón de la mano
var _open_sfx := ""   # lo que sonó al abrir el cofre que hay abierto (al cerrarlo suena su cierre)


func close_panels() -> void:
	if _chest_panel and _chest_panel.visible and _open_sfx != "":
		var cs := SFX.close_sound(_open_sfx)
		if cs != "":
			SFX.play(cs, -3.0)
	_open_sfx = ""
	for p in [_inv_panel, _craft_panel, _build_panel, _station_panel, _chest_panel, _map_panel, _gym_panel, _settings_panel, _levels_panel, _dialog_panel, _mission_panel, _horse_panel, _skills_panel, _ach_panel, _beta_panel, _coop_panel, _events_panel, _report_panel, _away_panel]:
		if p:
			p.visible = false
	station = null


func refresh_level_badge() -> void:
	if level_badge:
		level_badge.queue_redraw()


func any_panel_open() -> bool:
	for p in [_inv_panel, _craft_panel, _build_panel, _station_panel, _chest_panel, _map_panel, _gym_panel, _settings_panel, _levels_panel, _dialog_panel, _mission_panel, _horse_panel, _skills_panel, _ach_panel, _beta_panel, _coop_panel, _events_panel, _report_panel, _away_panel, _cine_layer]:
		if p and p.visible:
			return true
	return false


func show_message(t: String) -> void:
	_msg.text = t
	_msg.modulate.a = 1.0
	_msg_timer = 2.0


func show_death(v: bool) -> void:
	_death.visible = v


func _process(delta: float) -> void:
	GS.mark(GS.STEP_UI)
	var open_now := ""
	var panels := [_inv_panel, _craft_panel, _build_panel, _station_panel, _chest_panel, _map_panel, _gym_panel, _settings_panel, _levels_panel, _dialog_panel, _mission_panel, _horse_panel]
	var names := ["mochila", "fabricar", "construir", "estación", "cofre", "mapa", "gimnasio", "ajustes", "niveles", "hablar", "misión", "caballo"]
	for k in panels.size():
		if panels[k] and panels[k].visible:
			open_now = names[k]
	if open_now != _open_seen:
		_open_seen = open_now
		GS.event("ventana: %s" % (open_now if open_now != "" else "cerrada"))
	_refresh_stamina()
	_refresh_horse_bars()
	# Con cualquier ventana abierta (también cofre, gimnasio, construir o niveles) se ocultan los
	# controles: si no, el botón de acción tapaba la ventana y la volvía a abrir sin parar.
	var inv_open := any_panel_open()
	if fps_label and fps_label.visible:
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	joystick.visible = not inv_open
	action_button.visible = not inv_open
	if inv_open and action_button.held:
		action_button._set_held(false)   # aunque ya estuviera oculto al abrirse otra ventana
	crouch_button.visible = not inv_open
	if inv_open and reload_chip:
		reload_chip.visible = false
	if inv_open and grab_button:
		grab_button.visible = false
	# Con una ventana abierta solo se ve el mundo detrás (sin barras ni minimapa encima)
	for n in [_stats_box, _side_box, settings_btn, location_label, beta_badge, coop_badge, events_badge]:
		if n:
			n.visible = not inv_open
	_beta_t -= delta
	if _beta_t <= 0.0 and beta_badge:   # el punto rojo (novedades o encuesta) y, la primera vez, abrir las novedades
		_beta_t = 1.0
		beta_badge.queue_redraw()
		if coop_badge:
			coop_badge.queue_redraw()
		if events_badge:
			events_badge.queue_redraw()
		var BetaScreen = load("res://scripts/ui/beta_screen.gd")
		if not GS.testing and not inv_open and not _beta_auto and BetaScreen.news_pending() and not GS.loading and not tutorial_active():
			_beta_auto = true
			open_beta("novedades")
	if minimap:
		minimap.visible = not inv_open and bool(SFX.settings.get("minimap", true))
	if _gym_panel and _gym_panel.visible:
		_station_refresh -= delta
		if _station_refresh <= 0.0:
			_station_refresh = 0.5
			_refresh_gym()
	if _station_panel and _station_panel.visible:
		_station_refresh -= delta
		if _station_refresh <= 0.0:
			_station_refresh = 0.25
			_refresh_station_job()
	if _msg_timer > 0.0:
		_msg_timer -= delta
		if _msg_timer < 0.5:
			_msg.modulate.a = maxf(_msg_timer / 0.5, 0.0)


# ---------------------------------------------------------------- mochila

func _panel(title: String, half := Vector2(390, 280)) -> Array:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -half.x
	panel.offset_right = half.x
	panel.offset_top = -half.y
	panel.offset_bottom = half.y
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.11, 0.1, 0.84)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var head := HBoxContainer.new()
	var t := Label.new()
	t.text = title
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 30)
	head.add_child(t)
	var close := Button.new()
	close.text = "  X  "
	close.pressed.connect(func():
		panel.visible = false
		if panel == _station_panel or panel == _chest_panel or panel == _gym_panel:
			station = null)
	head.add_child(close)
	v.add_child(head)
	_root.add_child(panel)
	return [panel, v]


func _build_inventory() -> void:
	_inv_panel = InventoryScript.new()
	_root.add_child(_inv_panel)


func _refresh_inventory() -> void:
	GS.mark(GS.STEP_INVENTORY)
	if inv_btn:
		inv_btn.queue_redraw()
	if _inv_panel == null:
		return
	if _inv_panel.visible:
		_inv_panel.refresh()
	_refresh_crafting()
	_refresh_build_menu()
	if _chest_panel and _chest_panel.visible:
		_refresh_chest()
	if _station_panel and _station_panel.visible:
		_refresh_station()


# ---------------------------------------------------------------- ajustes

func _build_settings() -> void:
	_settings_panel = load("res://scripts/ui/settings_screen.gd").new()
	_root.add_child(_settings_panel)
	settings_controls = _settings_panel.controls
	_settings_panel.edit_look_requested.connect(func():
		close_panels()
		edit_look_requested.emit())
	_settings_panel.new_game_requested.connect(func(): new_game_requested.emit())
	# Contador de FPS (se activa en Ajustes > Gráficos)
	fps_label = Label.new()
	fps_label.position = Vector2(560, 100)
	fps_label.add_theme_font_size_override("font_size", 18)
	fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
	fps_label.add_theme_constant_override("outline_size", 5)
	fps_label.visible = false
	_root.add_child(fps_label)


func set_clock(text: String, night: bool, rain: bool) -> void:
	_clock_label.text = text
	_clock_icon.texture = DB.ui_icon("luna" if night else "sol")
	_rain_icon.visible = rain


func toggle_crouch() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return
	p.set_crouch(not p.crouching)
	crouch_button.base_color = Color(0.42, 0.62, 0.3) if p.crouching else Color(0.45, 0.5, 0.4)
	crouch_button.set_text("De pie" if p.crouching else "Agachar")
	crouch_button.set_icon(DB.ui_icon("de_pie" if p.crouching else "agachar"))
	crouch_button.queue_redraw()


## Elige una casilla del inventario (lo usan las herramientas de capturas).
func _select(i: int) -> void:
	_inv_panel.select_slot(i)


## Botón del HUD: icono de mochila con un anillo que se llena con la carga.
func _make_inv_button() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(80, 80)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.tooltip_text = "Inventario"
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, empty)
	var ic := TextureRect.new()
	ic.texture = DB.item_icon("mochila")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(19, 17)
	ic.size = Vector2(58, 58)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	b.draw.connect(func():
		var c := b.size / 2.0
		var r := minf(c.x, c.y) - 3.0
		b.draw_circle(c, r + 1.0, Color(0.055, 0.07, 0.047, 0.88))
		b.draw_arc(c, r - 3.0, 0.0, TAU, 64, Color(0.91, 0.86, 0.72, 0.2), 6.0, true)
		var f := minf(GS.load_ratio(), 1.0)
		if f > 0.0:
			b.draw_arc(c, r - 3.0, -PI / 2.0, -PI / 2.0 + TAU * f, 64, Color("e8b84a") if f < 1.0 else Color("d9534a"), 6.0, true))
	b.pressed.connect(func(): _toggle(_inv_panel))
	return b


# ------------------------------------------------------------- fabricación

var _skills_panel: Control
var _ach_panel: Control
var _beta_panel: Control
var tutorial = null   # Tutorial (scripts/ui/tutorial.gd)
var _coop_panel: Control
var coop_badge: Button
var _events_panel: Control
var events_badge: Button
var _report_panel: Control


## Informe en papel de la mega horda (MegaHorde).
func open_siege_report(rep: Dictionary) -> void:
	close_panels()
	if _report_panel == null:
		_report_panel = load("res://scripts/ui/siege_report.gd").new()
		_root.add_child(_report_panel)
	_report_panel.open_report(rep)


## EVENTOS (Calendar): semana, fin de semana cooperativo, mega horda y gran mercado.
func open_events() -> void:
	close_panels()
	if _events_panel == null:
		_events_panel = load("res://scripts/ui/events_screen.gd").new()
		_root.add_child(_events_panel)
	_events_panel.open_events()
	if tutorial:
		tutorial.tip("sistema:eventos")


func _build_events_badge() -> void:
	events_badge = Button.new()
	events_badge.name = "BotonEventos"
	events_badge.flat = true
	events_badge.focus_mode = Control.FOCUS_NONE
	events_badge.anchor_left = 0.5
	events_badge.anchor_right = 0.5
	events_badge.anchor_top = 1.0
	events_badge.anchor_bottom = 1.0
	events_badge.offset_left = 104
	events_badge.offset_right = 254
	events_badge.offset_top = -46
	events_badge.offset_bottom = -8
	events_badge.draw.connect(func():
		var r := Rect2(Vector2.ZERO, events_badge.size)
		var st := _beta_style()
		var hot := Calendar.siege_phase() == "live" or Calendar.market_active()
		st.border_color = Color("e05a3a") if hot else Color("e8b84a")
		events_badge.draw_style_box(st, r)
		var f := events_badge.get_theme_default_font()
		var fs := 17
		var w := f.get_string_size("EVENTOS", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		events_badge.draw_string(f, Vector2((r.size.x - w) / 2.0, r.size.y / 2.0 + fs * 0.36), "EVENTOS", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("f3ead2"))
		if Calendar.siege_phase() in ["prep", "live"]:
			events_badge.draw_circle(Vector2(r.size.x - 8, 8), 7.0, Color("d6352a")))
	events_badge.pressed.connect(open_events)
	_root.add_child(events_badge)


## Jugar con un amigo (Coop).
func open_coop() -> void:
	close_panels()
	if _coop_panel == null:
		_coop_panel = load("res://scripts/ui/coop_screen.gd").new()
		_root.add_child(_coop_panel)
	_coop_panel.open_coop()
	if tutorial:
		tutorial.tip("sistema:cooperativo")


## Botón «JUGAR CON AMIGO» abajo, a la izquierda del sello BETA (en sala: el código y si está tu amigo).
func _build_coop_badge() -> void:
	coop_badge = Button.new()
	coop_badge.name = "BotonAmigo"
	coop_badge.flat = true
	coop_badge.focus_mode = Control.FOCUS_NONE
	coop_badge.anchor_left = 0.5
	coop_badge.anchor_right = 0.5
	coop_badge.anchor_top = 1.0
	coop_badge.anchor_bottom = 1.0
	coop_badge.offset_left = -304
	coop_badge.offset_right = -104
	coop_badge.offset_top = -46
	coop_badge.offset_bottom = -8
	coop_badge.draw.connect(func():
		var r := Rect2(Vector2.ZERO, coop_badge.size)
		var st := _beta_style()
		st.border_color = Color("8fd4ff") if Coop.in_room() else Color("e8b84a")
		coop_badge.draw_style_box(st, r)
		var f := coop_badge.get_theme_default_font()
		var txt := "JUGAR CON AMIGO"
		if Coop.in_room():
			txt = "SALA %s · %d/2" % [Coop.room, 1 + Coop.players.size()]
		var fs := 17
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		coop_badge.draw_string(f, Vector2((r.size.x - w) / 2.0, r.size.y / 2.0 + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("f3ead2")))
	coop_badge.pressed.connect(open_coop)
	_root.add_child(coop_badge)
var beta_badge: Button
var _beta_t := 8.0
var _beta_auto := false


## ¿Está el tutorial guiado en marcha? (no se abren otras ventanas solas encima)
func tutorial_active() -> bool:
	return tutorial != null and tutorial.active()


## Ventana de la beta: "novedades" | "fallo" | "encuesta".
func open_beta(which := "novedades") -> void:
	if _beta_panel == null:
		_beta_panel = load("res://scripts/ui/beta_screen.gd").new()
		_root.add_child(_beta_panel)
	var shot_first := which == "fallo"
	if shot_first:   # la captura, sin la ventana encima
		_beta_panel.shot = Cloud.screenshot(get_viewport())
	close_panels()
	_beta_panel.open_tab(which)
	if shot_first:
		_beta_panel.show_mode("fallo")
	if beta_badge:
		beta_badge.queue_redraw()


## Sello BETA abajo en el centro: toca para novedades / informar de un fallo / opinión. Punto rojo si hay algo nuevo.
func _build_beta_badge() -> void:
	var BetaScreen = load("res://scripts/ui/beta_screen.gd")
	beta_badge = Button.new()
	beta_badge.name = "SelloBeta"
	beta_badge.flat = true
	beta_badge.focus_mode = Control.FOCUS_NONE
	beta_badge.anchor_left = 0.5
	beta_badge.anchor_right = 0.5
	beta_badge.anchor_top = 1.0
	beta_badge.anchor_bottom = 1.0
	beta_badge.offset_left = -92
	beta_badge.offset_right = 92
	beta_badge.offset_top = -46
	beta_badge.offset_bottom = -8
	beta_badge.draw.connect(func():
		var r := Rect2(Vector2.ZERO, beta_badge.size)
		beta_badge.draw_style_box(_beta_style(), r)
		var f := beta_badge.get_theme_default_font()
		var txt := "BETA %s" % BetaScreen.version()
		var fs := 19
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		beta_badge.draw_string(f, Vector2((r.size.x - w) / 2.0, r.size.y / 2.0 + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("f3ead2"))
		if BetaScreen.news_pending() or BetaScreen.survey_due():
			beta_badge.draw_circle(Vector2(r.size.x - 8, 8), 7.0, Color("d6352a")))
	beta_badge.pressed.connect(func():
		open_beta("encuesta" if BetaScreen.survey_due() and not BetaScreen.news_pending() else "novedades"))
	_root.add_child(beta_badge)


func _beta_style() -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.055, 0.07, 0.047, 0.72)
	st.border_color = Color("e8b84a")
	st.set_border_width_all(2)
	st.set_corner_radius_all(19)
	return st


## Logros (desde Habilidades).
func open_achievements() -> void:
	close_panels()
	if _ach_panel == null:
		_ach_panel = load("res://scripts/ui/achievements_screen.gd").new()
		_root.add_child(_ach_panel)
	_ach_panel.open_achievements()


func open_skills() -> void:
	close_panels()
	if _skills_panel == null:
		_skills_panel = load("res://scripts/ui/skills_screen.gd").new()
		_root.add_child(_skills_panel)
	_skills_panel.open_skills()


func _build_crafting() -> void:
	_craft_panel = load("res://scripts/ui/craft_screen.gd").new()
	_root.add_child(_craft_panel)
	_craft_panel.build_requested.connect(func(id: String): _pick_build("place", id))


func _refresh_crafting() -> void:
	if _craft_panel and _craft_panel.visible:
		var keep: int = _craft_panel.sel
		_craft_panel.refresh()
		_craft_panel._show(keep)


# ------------------------------------------------------------- construir

func _build_build_menu() -> void:
	var parts := _panel("Construir")
	_build_panel = parts[0]
	var v: VBoxContainer = parts[1]
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 12)
	var up := Button.new()
	up.text = "Mejorar estructura"
	up.pressed.connect(func(): _pick_build("upgrade", ""))
	tools.add_child(up)
	var all := Button.new()
	all.text = "Mejorar toda la casa"
	all.pressed.connect(func(): _pick_build("upgrade_all", ""))
	tools.add_child(all)
	var mv := Button.new()
	mv.text = "Mover"
	mv.pressed.connect(func(): _pick_build("move", ""))
	tools.add_child(mv)
	var dem := Button.new()
	dem.text = "Desmontar"
	dem.pressed.connect(func(): _pick_build("demolish", ""))
	tools.add_child(dem)
	v.add_child(tools)
	# reparar lo que han roto los asaltos (en otra fila: en una sola no caben)
	var tools2 := HBoxContainer.new()
	tools2.add_theme_constant_override("separation", 12)
	var rp := Button.new()
	rp.text = "Reparar"
	rp.pressed.connect(func(): _pick_build("repair", ""))
	tools2.add_child(rp)
	var rpa := Button.new()
	rpa.text = "Reparar todo"
	rpa.pressed.connect(func(): _pick_build("repair_all", ""))
	tools2.add_child(rpa)
	v.add_child(tools2)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(720, 330)
	v.add_child(scroll)
	_build_list = VBoxContainer.new()
	_build_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_build_list)


func _refresh_build_menu() -> void:
	if _build_list == null:
		return
	for c in _build_list.get_children():
		c.queue_free()
	_section(_build_list, "Estructuras")
	for id in DB.structures:
		_build_row(str(id), str(DB.structure_tier(str(id), 0).get("name", id)), DB.structure_tier(str(id), 0).get("cost", {}))
	# Bancos, estaciones y cofres: en Fabricar (pestaña Estaciones); aquí solo las piezas del refugio
	var hint := Label.new()
	hint.text = "Bancos de trabajo, estaciones y cofres: en Fabricar → Estaciones."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.add_theme_font_size_override("font_size", 17)
	hint.add_theme_color_override("font_color", Color(0.8, 0.75, 0.62))
	_build_list.add_child(hint)


func _section(box: VBoxContainer, title: String) -> void:
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", Color(0.95, 0.8, 0.4))
	box.add_child(l)


func _build_row(id: String, title: String, cost: Dictionary) -> void:
	var row := HBoxContainer.new()
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	lbl.custom_minimum_size.x = 480
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.text = title
	col.add_child(lbl)
	col.add_child(_cost_chips(cost))
	row.add_child(col)
	var b := Button.new()
	b.text = "Colocar"
	b.custom_minimum_size = Vector2(140, 56)
	b.disabled = not GS.build_has(cost)
	var need_lv := DB.tier_unlock(id, 0) if DB.structures.has(id) else DB.station_unlock(id)
	if GS.level < need_lv:
		b.disabled = true
		b.text = "Nivel %d" % need_lv
		row.modulate = Color(1, 1, 1, 0.55)
	b.pressed.connect(func(): _pick_build("place", id))
	row.add_child(b)
	_build_list.add_child(row)


func _pick_build(mode: String, id: String) -> void:
	close_panels()
	build_selected.emit(mode, id)


func _build_build_bar() -> void:
	_build_bar = PanelContainer.new()
	_build_bar.anchor_left = 0.5
	_build_bar.anchor_right = 0.5
	_build_bar.anchor_top = 1.0
	_build_bar.anchor_bottom = 1.0
	_build_bar.offset_left = -330
	_build_bar.offset_right = 330
	_build_bar.offset_top = -150
	_build_bar.offset_bottom = -12
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.08, 0.85)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(10)
	_build_bar.add_theme_stylebox_override("panel", style)
	_build_bar.visible = false
	var v := VBoxContainer.new()
	_build_bar.add_child(v)
	_build_info = Label.new()
	_build_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_build_info.add_theme_font_size_override("font_size", 19)
	v.add_child(_build_info)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	_build_rotate = Button.new()
	_build_rotate.text = "Girar"
	_build_rotate.custom_minimum_size = Vector2(140, 56)
	_build_rotate.pressed.connect(func(): build_action.emit("rotate"))
	h.add_child(_build_rotate)
	_build_confirm = Button.new()
	_build_confirm.text = "Colocar"
	_build_confirm.custom_minimum_size = Vector2(170, 56)
	_build_confirm.pressed.connect(func(): build_action.emit("confirm"))
	h.add_child(_build_confirm)
	var ex := Button.new()
	ex.text = "Salir"
	ex.custom_minimum_size = Vector2(140, 56)
	ex.pressed.connect(func(): build_action.emit("exit"))
	h.add_child(ex)
	_root.add_child(_build_bar)


## La llama el mundo cada frame mientras se está construyendo.
func set_build_info(visible_bar: bool, mode: String, text: String, ok: bool) -> void:
	_build_bar.visible = visible_bar
	if not visible_bar:
		return
	_build_info.text = text
	_build_info.add_theme_color_override("font_color", Color(0.75, 1.0, 0.75) if ok else Color(1.0, 0.6, 0.55))
	_build_rotate.visible = mode == "place" or mode == "moving" or mode == "trap"
	_build_confirm.disabled = not ok
	match mode:
		"place", "trap": _build_confirm.text = "Colocar"
		"upgrade": _build_confirm.text = "Mejorar"
		"upgrade_all": _build_confirm.text = "Mejorar todo"
		"repair": _build_confirm.text = "Reparar"
		"repair_all": _build_confirm.text = "Reparar todo"
		"demolish": _build_confirm.text = "Desmontar"
		"move": _build_confirm.text = "Coger"
		"moving": _build_confirm.text = "Dejar aquí"


# -------------------------------------------------------------- estaciones

func open_station(s: Node3D) -> void:
	close_panels()
	station = s
	if tutorial and s.get("id") != null:
		tutorial.tip("estacion:" + str(s.id))
	if s.has_method("is_gym") and s.is_gym():   # los contenedores de las zonas no tienen gimnasio
		_gym_panel.visible = true
		_refresh_gym()
	elif s.is_chest():
		_chest_panel.visible = true
		_refresh_chest()
		_open_sfx = SFX.open_sound(str(s.get("id")) if s.get("id") != null else "", s.get("data") if s.get("data") is Dictionary else {})
		SFX.play(_open_sfx)
	else:
		_station_panel.open(s)


## Pantalla de estación (diseño docs/diseno_est_*.jpg): scripts/ui/station_screen.gd
func _build_station_panel() -> void:
	_station_panel = load("res://scripts/ui/station_screen.gd").new()
	_root.add_child(_station_panel)


func _refresh_station() -> void:
	if _station_panel and _station_panel.visible:
		var keep: int = _station_panel.selected
		_station_panel.refresh()
		_station_panel._select(keep)


func _refresh_station_job() -> void:
	if _station_panel:
		_station_panel.tick()


func _time_text(t: float) -> String:
	var s := int(round(t))
	if s < 60:
		return "%ds" % s
	return "%d:%02d min" % [s / 60, s % 60]


## Materiales con icono y "tengo/necesito" (verde si llega, rojo si falta), en filas de 4.
func _cost_chips(cost: Dictionary) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var line: HBoxContainer = null
	var n := 0
	for id in cost:
		if n % 4 == 0:
			line = HBoxContainer.new()
			line.add_theme_constant_override("separation", 10)
			box.add_child(line)
		n += 1
		var need := int(cost[id])
		var have := GS.count(str(id))
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 3)
		chip.tooltip_text = DB.item_name(str(id))
		var ic := TextureRect.new()
		ic.texture = DB.item_icon(str(id))
		ic.custom_minimum_size = Vector2(30, 30)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		chip.add_child(ic)
		var l := Label.new()
		l.text = "%d/%d" % [have, need]
		l.add_theme_font_size_override("font_size", 17)
		l.add_theme_color_override("font_color", Color("9fd36a") if have >= need else Color("e0705a"))
		chip.add_child(l)
		line.add_child(chip)
	box.set_meta("cost", cost)
	return box


# ---------------------------------------------------------------- gimnasio

func _build_gym_panel() -> void:
	var parts := _panel("Gimnasio")
	_gym_panel = parts[0]
	var v: VBoxContainer = parts[1]
	_gym_info = Label.new()
	_gym_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_gym_info.custom_minimum_size = Vector2(720, 0)
	_gym_info.add_theme_font_size_override("font_size", 19)
	v.add_child(_gym_info)
	_gym_rows = VBoxContainer.new()
	_gym_rows.add_theme_constant_override("separation", 14)
	v.add_child(_gym_rows)


func _refresh_gym() -> void:
	if station == null or not is_instance_valid(station) or not station.is_gym():
		return
	var title := (_gym_panel.get_child(0).get_child(0) as HBoxContainer).get_child(0) as Label
	title.text = station.display_name()
	var lv := DB.station_level("gimnasio", station.level)
	_gym_info.text = "Cada sesión cuesta %d de comida y %d de agua. Fuera del gimnasio también mejoras: golpear y talar da fuerza; correr con la mochila cargada da resistencia." % [int(DB.bal("train_food", 8)), int(DB.bal("train_water", 10))]
	for c in _gym_rows.get_children():
		c.queue_free()
	for def in [["fuerza", "Fuerza", "Pesas: más daño y cargas más sin ir lento."], ["resistencia", "Resistencia", "Saco de boxeo: más aguante y lo recuperas antes."]]:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.custom_minimum_size.x = 100
		lbl.add_theme_font_size_override("font_size", 20)
		var val := float(GS.physique[def[0]])
		lbl.text = "%s  %d%%\n   %s" % [def[1], roundi(val * 100.0), def[2]]
		row.add_child(lbl)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(160, 22)
		bar.max_value = 1.0
		bar.value = val
		bar.show_percentage = false
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("e8b84a")
		fill.set_corner_radius_all(6)
		var bgs := StyleBoxFlat.new()
		bgs.bg_color = Color(0, 0, 0, 0.45)
		bgs.set_corner_radius_all(6)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", bgs)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var b := Button.new()
		b.custom_minimum_size = Vector2(190, 60)
		var wait := float(GS.train_ready.get(def[0], 0.0)) - GS.now()
		if wait > 0.0:
			b.text = "Descanso %ds" % ceili(wait)
			b.disabled = true
		else:
			b.text = "Entrenar +%d%%" % roundi(float(lv.get("gain", 0.03)) * (1.0 - val * 0.5) * 100.0)
			b.disabled = val >= 1.0
		var stat: String = def[0]
		b.pressed.connect(func(): train(stat))
		row.add_child(b)
		_gym_rows.add_child(row)


## Entrena en el gimnasio abierto. Devuelve "" si se pudo.
func train(stat: String) -> String:
	if station == null or not is_instance_valid(station) or not station.is_gym():
		return "No hay gimnasio"
	var why := GS.train(stat, station.level)
	if why != "":
		show_message(why)
		return why
	close_panels()
	var p := get_tree().get_first_node_in_group("player")
	if p:
		p.start_training(float(DB.bal("train_seconds", 3.0)))
	return ""


# ------------------------------------------------------------------- cofre

var chest_buttons: Dictionary = {}


func _build_chest_panel() -> void:
	var parts := _panel("Cofre", Vector2(560, 300))
	_chest_panel = parts[0]
	var v: VBoxContainer = parts[1]
	_chest_title = (v.get_child(0) as HBoxContainer).get_child(0) as Label
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	var hint := Label.new()
	hint.text = "Toca un objeto para pasarlo de un lado a otro."
	hint.add_theme_font_size_override("font_size", 18)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hint)
	chest_buttons = {}
	for k in [["ordenar", "ORDENAR"], ["coger", "COGER TODO"], ["guardar", "GUARDAR TODO"]]:
		var b := Button.new()
		b.text = k[1]
		b.custom_minimum_size = Vector2(150, 40)
		b.add_theme_font_size_override("font_size", 17)
		b.tooltip_text = "Guarda todo menos herramientas y armas" if k[0] == "guardar" else ""
		var what: String = k[0]
		b.pressed.connect(func():
			if station == null or not is_instance_valid(station) or not station.is_chest():
				return
			match what:
				"ordenar":
					station.sort_storage()
				"coger":
					station.take_all()
				"guardar":
					station.store_all()
			SFX.play("clic")
			_refresh_chest())
		top.add_child(b)
		chest_buttons[what] = b
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	v.add_child(h)
	var left := VBoxContainer.new()
	_chest_left = Label.new()
	_chest_left.text = "Cofre"
	left.add_child(_chest_left)
	_chest_grid = GridContainer.new()
	_chest_grid.columns = 8   # 8 x 56 px: caben cofre y mochila táctica enteros en pantalla
	left.add_child(_chest_grid)
	h.add_child(left)
	var right := VBoxContainer.new()
	var rt := Label.new()
	rt.text = "Inventario"
	right.add_child(rt)
	_chest_bag_grid = GridContainer.new()
	_chest_bag_grid.columns = 8
	right.add_child(_chest_bag_grid)
	h.add_child(right)


func _slot_button(s: Variant, px := 64) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(px, px)
	b.add_theme_font_size_override("font_size", 15)
	b.clip_text = true
	if s != null:
		var tex := DB.stack_icon(s)   # con los accesorios montados, si los lleva
		if tex:
			b.icon = tex
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_theme_constant_override("icon_max_width", int(px * 0.72))
			b.tooltip_text = DB.item_name(str(s["id"]))
			if int(s["qty"]) > 1:
				var q := Label.new()
				q.text = str(int(s["qty"]))
				q.position = Vector2(px - 34, px - 24)
				q.size = Vector2(30, 20)
				q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				q.add_theme_font_size_override("font_size", 15)
				q.add_theme_color_override("font_outline_color", Color.BLACK)
				q.add_theme_constant_override("outline_size", 4)
				q.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(q)
		else:
			b.text = DB.item_name(str(s["id"]))
	return b


## Icono pequeño para las filas de recetas.
func _row_icon(id: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = DB.item_icon(id)
	t.custom_minimum_size = Vector2(52, 52)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t


func _refresh_chest() -> void:
	if station == null or not is_instance_valid(station) or not station.is_chest():
		return
	_chest_title.text = station.display_name()
	var used := 0
	for it in station.storage:
		if it != null:
			used += 1
	var nm: String = DB.station_name(station.id) if station.is_in_group("station") else str(station.data.get("name", station.id))
	_chest_left.text = "%s  %d/%d" % [nm, used, station.storage.size()]
	for c in _chest_grid.get_children():
		c.queue_free()
	for c in _chest_bag_grid.get_children():
		c.queue_free()
	for i in station.storage.size():
		var b := _slot_button(station.storage[i], 56)
		b.pressed.connect(func(): station.chest_to_bag(i))
		_chest_grid.add_child(b)
	for i in GS.slots.size():
		var b := _slot_button(GS.slots[i], 56)
		b.pressed.connect(func(): station.bag_to_chest(i))
		_chest_bag_grid.add_child(b)


# ------------------------------------------------------------------ estado

func set_status(t: String) -> void:
	if _status.text != t:
		_status.text = t


# ------------------------------------------------------------------- mapa
# Versión funcional: el diseño definitivo se elegirá entre las 3 propuestas.

func set_location(id: String) -> void:
	location = id
	if location_label:
		location_label.text = str(DB.maps.get(id, DB.routes.get(id, {})).get("name", id))
	# Solo se construye en el refugio.
	if build_btn:   # en los pueblos, solo el jueves y el viernes antes de su mega horda
		var md: Dictionary = DB.maps.get(id, {})
		build_btn.visible = md.get("base_half", 0) > 0 or (md.get("defense_half", 0) > 0 and Calendar.siege_town() == id and Calendar.siege_phase() == "prep")


const MAP_INK := Color("2b2418")
const MAP_COLORS := {
	"hogar": Color("a87c12"), "verde": Color("3f7d3a"), "amarilla": Color("b86a0c"),
	"roja": Color("b3261e"), "radiactiva": Color("6b3fa0"), "segura": Color("1f5f99"),
}
const MAP_SIZE := Vector2(962, 664)     # el mapa en papel (2000x1380, tools/mapa/mapa.py) en la pantalla


## Mapa del Valle: papel antiguo a pantalla completa con un marcador por zona.
func _build_map_panel() -> void:
	_map_panel = Control.new()
	_map_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_panel.visible = false
	_root.add_child(_map_panel)
	var bg := ColorRect.new()   # mesa de madera oscura
	bg.color = Color("2b1d13")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_panel.add_child(bg)
	_map_area = TextureRect.new()
	_map_area.texture = load("res://assets/ui/mapa_piezas_1.jpg")
	_map_area.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_area.position = Vector2(14, 28)
	_map_area.size = MAP_SIZE
	_map_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_panel.add_child(_map_area)
	_map_route = Control.new()
	_map_route.size = MAP_SIZE
	_map_route.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_route.draw.connect(_draw_map)
	_map_area.add_child(_map_route)
	_map_marks = Control.new()
	_map_marks.size = MAP_SIZE
	_map_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_area.add_child(_map_marks)
	# marcas propias: con el botón de la chincheta activado, tocar el papel pone o quita una chincheta roja.
	# Apagado, los toques llegan a las zonas (para elegir adónde ir): antes esta capa se los comía todos.
	_map_pins = Control.new()
	_map_pins.size = MAP_SIZE
	_map_pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_pins.draw.connect(_draw_pins)
	_map_pins.gui_input.connect(_on_pins_input)
	_map_area.add_child(_map_pins)
	_map_seals = Control.new()
	_map_seals.size = MAP_SIZE
	_map_seals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_area.add_child(_map_seals)
	pin_button = Button.new()
	pin_button.name = "Chincheta"
	pin_button.toggle_mode = true
	pin_button.icon = DB.ui_icon("chincheta")
	pin_button.expand_icon = true
	pin_button.text = "Marcas"
	pin_button.add_theme_font_size_override("font_size", 20)
	pin_button.add_theme_constant_override("icon_max_width", 40)
	pin_button.position = Vector2(30, 28 + MAP_SIZE.y - 72)
	pin_button.size = Vector2(170, 58)
	for stn in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color("8c1c12") if stn in ["pressed", "hover_pressed"] else Color(0.17, 0.12, 0.08, 0.92)
		bs.border_color = Color("e8d6b0")
		bs.set_border_width_all(2)
		bs.set_corner_radius_all(12)
		pin_button.add_theme_stylebox_override(stn, bs)
	pin_button.add_theme_color_override("font_color", Color("f1e2bc"))
	pin_button.add_theme_color_override("font_pressed_color", Color.WHITE)
	pin_button.toggled.connect(set_pin_mode)
	_map_panel.add_child(pin_button)
	_pin_hint = Label.new()
	_pin_hint.text = "Toca el mapa para poner una chincheta; tócala otra vez para quitarla"
	_pin_hint.position = Vector2(212, 28 + MAP_SIZE.y - 58)
	_pin_hint.add_theme_font_size_override("font_size", 18)
	_pin_hint.add_theme_color_override("font_color", Color("f1e2bc"))
	_pin_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_pin_hint.add_theme_constant_override("outline_size", 6)
	_pin_hint.visible = false
	_map_panel.add_child(_pin_hint)

	# Ficha de la zona: una hoja de cuaderno a la derecha
	var note := PanelContainer.new()
	note.position = Vector2(992, 84)
	note.size = Vector2(272, 616)
	var ns := StyleBoxFlat.new()
	ns.bg_color = Color("e6d3a6")
	ns.border_color = Color("8a6f43")
	ns.set_border_width_all(2)
	ns.set_corner_radius_all(6)
	ns.set_content_margin_all(16)
	ns.shadow_color = Color(0, 0, 0, 0.5)
	ns.shadow_size = 8
	note.add_theme_stylebox_override("panel", ns)
	_map_panel.add_child(note)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	note.add_child(v)
	_map_name = Label.new()
	_map_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	_map_name.add_theme_font_size_override("font_size", 26)
	_map_name.add_theme_color_override("font_color", MAP_INK)
	v.add_child(_map_name)
	_map_level = Label.new()
	_map_level.add_theme_font_size_override("font_size", 18)
	v.add_child(_map_level)
	_map_info = Label.new()
	_map_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_map_info.add_theme_font_size_override("font_size", 18)
	_map_info.add_theme_color_override("font_color", Color("3d3222"))
	v.add_child(_map_info)
	# debajo de «Estás aquí»: las misiones de esa zona (se tocan para ver la ficha)
	var ms := ScrollContainer.new()
	ms.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ms.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(ms)
	_map_missions = VBoxContainer.new()
	_map_missions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_missions.add_theme_constant_override("separation", 4)
	ms.add_child(_map_missions)
	var pin_hint := Label.new()
	pin_hint.text = "Con «Marcas» (abajo a la izquierda) pones o quitas chinchetas (hasta 6)."
	pin_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	pin_hint.add_theme_font_size_override("font_size", 15)
	pin_hint.add_theme_color_override("font_color", Color("6a5a3e"))
	v.add_child(pin_hint)
	_map_travel = Button.new()
	_map_travel.text = "Viajar"
	_map_travel.custom_minimum_size = Vector2(0, 62)
	_map_travel.add_theme_font_size_override("font_size", 21)
	for st in [["normal", Color("7a1d14")], ["hover", Color("8c2419")], ["pressed", Color("5e150e")], ["disabled", Color(0.35, 0.3, 0.24, 0.5)]]:
		var bs := StyleBoxFlat.new()
		bs.bg_color = st[1]
		bs.set_corner_radius_all(8)
		_map_travel.add_theme_stylebox_override(st[0], bs)
	_map_travel.add_theme_color_override("font_color", Color("f1e2bc"))
	_map_travel.pressed.connect(func():
		if _map_selected == "refugio" and _map_refuge != "":
			travel_requested.emit("refugio@" + _map_refuge)
		elif _map_selected != "":
			travel_requested.emit(_map_selected))
	v.add_child(_map_travel)
	_map_walk = _map_travel.duplicate()
	_map_walk.text = "Ir andando"
	for st in [["normal", Color("4a3a24")], ["hover", Color("5a4830")], ["pressed", Color("3a2c1a")], ["disabled", Color(0.35, 0.3, 0.24, 0.5)]]:
		var ws := StyleBoxFlat.new()
		ws.bg_color = st[1]
		ws.set_corner_radius_all(8)
		_map_walk.add_theme_stylebox_override(st[0], ws)
	_map_walk.pressed.connect(func():
		if _map_selected != "":
			walk_requested.emit(_map_selected))
	v.add_child(_map_walk)
	var close := Button.new()
	close.text = "X"
	close.position = Vector2(1208, 16)
	close.size = Vector2(56, 52)
	close.pressed.connect(func(): _map_panel.visible = false)
	_map_panel.add_child(close)


var _map_pins: Control


## Del punto en la pantalla del mapa a coordenadas del papel entero (0-1) y al revés.
func map_to_paper(local: Vector2) -> Vector2:
	var v: Rect2 = MAP_VIEWS[clampi(GS.map_pieces, 1, 3)]
	return v.position + local / MAP_SIZE * v.size


func paper_to_map(p: Vector2) -> Vector2:
	var v: Rect2 = MAP_VIEWS[clampi(GS.map_pieces, 1, 3)]
	return (p - v.position) / v.size * MAP_SIZE


var pin_button: Button   # mapa: activa poner y quitar chinchetas (apagado, tocar elige zona)
var _pin_hint: Label


func set_pin_mode(on: bool) -> void:
	if pin_button and pin_button.button_pressed != on:
		pin_button.set_pressed_no_signal(on)
	_map_pins.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	if _pin_hint:
		_pin_hint.visible = on
	SFX.play("clic")


var _last_pin_ms := -1000
var _last_pin_pos := Vector2.INF


func _on_pins_input(ev: InputEvent) -> void:
	var pos := Vector2.INF
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position
	elif ev is InputEventScreenTouch and ev.pressed:
		pos = ev.position
	if pos == Vector2.INF:
		return
	_map_pins.accept_event()
	# en el móvil cada toque llega dos veces (el dedo y el ratón que Android emula): la segunda quitaba la marca
	var now := Time.get_ticks_msec()
	if now - _last_pin_ms < 350 and pos.distance_to(_last_pin_pos) < 40.0:
		return
	_last_pin_ms = now
	_last_pin_pos = pos
	place_map_mark(pos)
	_map_pins.accept_event()


## Pone o quita una marca donde se ha tocado el mapa (coordenadas del mapa en pantalla).
func place_map_mark(local: Vector2) -> void:
	var added := GS.toggle_map_mark(map_to_paper(local))
	SFX.play("clic")
	GS.message.emit("Marca puesta en el mapa" if added else "Marca quitada")
	_map_pins.queue_redraw()


func _draw_pins() -> void:
	var font := ThemeDB.fallback_font
	for i in GS.map_marks.size():
		var m: Array = GS.map_marks[i]
		var c := paper_to_map(Vector2(float(m[0]), float(m[1])))
		if c.x < 0 or c.y < 0 or c.x > MAP_SIZE.x or c.y > MAP_SIZE.y:
			continue
		# chincheta roja: aguja clavada, cabeza con brillo y su número
		_map_pins.draw_circle(c + Vector2(2, 1), 4.0, Color(0, 0, 0, 0.35))
		_map_pins.draw_line(c, c + Vector2(0, -22), Color("8a8f94"), 3.0)
		_map_pins.draw_circle(c + Vector2(0, -30), 12.0, Color("c8281e"))
		_map_pins.draw_circle(c + Vector2(0, -30), 12.0, Color("5a0e0a"), false, 2.0)
		_map_pins.draw_circle(c + Vector2(-4, -34), 3.0, Color("ffb3a8"))
		_map_pins.draw_string(font, c + Vector2(-5 if i < 9 else -9, -25), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)


## Parte del papel que se ve según las piezas (igual que VISTAS en tools/mapa/mapa.py).
const MAP_VIEWS := {1: Rect2(0.32, 0.28, 0.46, 0.46), 2: Rect2(0.12, 0.0, 0.88, 0.88), 3: Rect2(0.0, 0.0, 1.0, 1.0)}


func _map_pos(id: String) -> Vector2:
	var p: Array = DB.world_map[id]["pos"]
	var v: Rect2 = MAP_VIEWS[clampi(GS.map_pieces, 1, 3)]
	return (Vector2(float(p[0]), float(p[1])) - v.position) / v.size * MAP_SIZE


## Dónde estás para el mapa (yendo por un camino, la zona de la que saliste).
func _map_here() -> String:
	if DB.routes.has(location):
		return GS.route_from if GS.route_from != "" else str(DB.routes[location]["from"])
	return location


## Ruta a lápiz rojo desde donde estás hasta la zona elegida.
func _draw_map() -> void:
	if _map_selected == "" or _map_selected == _map_here() or not DB.world_map.has(_map_here()):
		return
	var a := _map_pos(_map_here())
	var b := _map_pos(_map_selected)
	var mid := (a + b) / 2.0 + (b - a).orthogonal().normalized() * 26.0
	var pts := PackedVector2Array()
	for k in 25:
		var t := float(k) / 24.0
		pts.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t))
	for k in range(0, pts.size() - 1, 2):
		_map_route.draw_line(pts[k], pts[k + 1], Color("8c1c12"), 3.5, true)


var _map_news_box: Control = null


## Al abrir el mapa con un trozo recién cosido: hoja que explica qué hay de nuevo (GS.map_news).
## Resumen al volver al juego: qué se ha terminado, cosechado o llenado mientras estaba cerrado.
var _away_panel: PanelContainer = null


func open_away(seconds: float, lines: Array) -> void:
	close_panels()
	if _away_panel:
		_away_panel.queue_free()
	var box := PanelContainer.new()
	box.name = "MientrasNoEstabas"
	var st := StyleBoxFlat.new()
	st.bg_color = SEAL_PAPER
	st.border_color = MAP_INK
	st.set_border_width_all(3)
	st.set_content_margin_all(22)
	st.shadow_color = Color(0, 0, 0, 0.55)
	st.shadow_size = 12
	box.add_theme_stylebox_override("panel", st)
	box.custom_minimum_size = Vector2(720, 0)
	box.position = Vector2(280, 90)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	box.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(_seal(40))
	head.add_child(_ink("Mientras no estabas", 30))
	v.add_child(head)
	v.add_child(_ink("Has estado fuera %s." % GS.span_text(seconds), 19, Color("6b3a1e")))
	var shown := lines.slice(0, 9)
	for t in shown:
		var l := _ink("•  " + str(t), 18, Color("3d3222"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size.x = 670
		v.add_child(l)
	if lines.size() > shown.size():
		v.add_child(_ink("…y %d cosas más." % (lines.size() - shown.size()), 17, Color("6b5a40")))
	if lines.is_empty():
		v.add_child(_ink("Todo sigue tranquilo en el refugio.", 18, Color("3d3222")))
	var ok := Button.new()
	ok.name = "Entendido"
	ok.text = "ENTENDIDO"
	ok.custom_minimum_size = Vector2(220, 56)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.add_theme_font_size_override("font_size", 22)
	ok.pressed.connect(func():
		_away_panel.visible = false)
	v.add_child(ok)
	add_child(box)
	_away_panel = box


# ------------------------------------------------------------- escenas (Cutscene)
var _cine_layer: Control = null
var _boss_box: VBoxContainer = null
var _tint: ColorRect = null


## Franjas negras arriba y abajo y «Toca para saltar» mientras dura una escena; un toque la salta.
func cine_show(on: bool) -> void:
	if _cine_layer == null:
		_cine_layer = Control.new()
		_cine_layer.name = "Escena"
		_cine_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cine_layer.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(_cine_layer)
		for top in [true, false]:
			var bar := ColorRect.new()
			bar.color = Color(0, 0, 0, 0.92)
			bar.anchor_right = 1.0
			if top:
				bar.offset_bottom = 70
			else:
				bar.anchor_top = 1.0
				bar.anchor_bottom = 1.0
				bar.offset_top = -70
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_cine_layer.add_child(bar)
		var sk := Label.new()
		sk.name = "Saltar"
		sk.text = "Toca para saltar  »"
		sk.anchor_left = 1.0
		sk.anchor_right = 1.0
		sk.anchor_top = 1.0
		sk.anchor_bottom = 1.0
		sk.offset_left = -300
		sk.offset_top = -52
		sk.offset_right = -24
		sk.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sk.add_theme_font_size_override("font_size", 22)
		sk.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
		_cine_layer.add_child(sk)
		_cine_layer.gui_input.connect(func(e: InputEvent):
			if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
				var w := get_tree().get_first_node_in_group("world")
				if w and w.get("cine") and is_instance_valid(w.cine):
					w.cine.skip())
	_cine_layer.visible = on
	if not on and _boss_box:
		_boss_box.visible = false


## Nombre del jefe en grande (y una línea debajo).
func show_boss_title(title: String, sub: String, seconds: float) -> void:
	if _boss_box == null:
		_boss_box = VBoxContainer.new()
		_boss_box.name = "TituloJefe"
		_boss_box.anchor_left = 0.5
		_boss_box.anchor_right = 0.5
		_boss_box.offset_left = -520
		_boss_box.offset_right = 520
		_boss_box.offset_top = 470
		_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_boss_box)
		for k in 2:
			var l := Label.new()
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.add_theme_font_size_override("font_size", 64 if k == 0 else 24)
			l.add_theme_color_override("font_color", Color("f3d27a") if k == 0 else Color(1, 1, 1, 0.85))
			l.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
			l.add_theme_constant_override("outline_size", 14 if k == 0 else 8)
			_boss_box.add_child(l)
	(_boss_box.get_child(0) as Label).text = title
	(_boss_box.get_child(1) as Label).text = sub
	_boss_box.visible = true
	_boss_box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_boss_box, "modulate:a", 1.0, 0.35)
	tw.tween_interval(maxf(seconds - 0.7, 0.3))
	tw.tween_property(_boss_box, "modulate:a", 0.0, 0.35)


## Tinte de pantalla un momento (verde de radiación, negro al dormir, blanco del relámpago…).
var _join_box: PanelContainer


## Aviso de la sala: «LUCÍA HA ENTRADO EN LA SALA» (y debajo, si se puede, el motín del penal).
func show_join(title: String, sub: String) -> void:
	if _join_box == null:
		_join_box = PanelContainer.new()
		_join_box.name = "AvisoSala"
		_join_box.anchor_left = 0.5
		_join_box.anchor_right = 0.5
		_join_box.offset_left = -360
		_join_box.offset_right = 360
		_join_box.offset_top = 150
		_join_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.08, 0.05, 0.86)
		sb.border_color = Color("f3d27a")
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		_join_box.add_theme_stylebox_override("panel", sb)
		var vb := VBoxContainer.new()
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_join_box.add_child(vb)
		for k in 2:
			var l := Label.new()
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD
			l.add_theme_font_size_override("font_size", 30 if k == 0 else 19)
			l.add_theme_color_override("font_color", Color("f3d27a") if k == 0 else Color("f1e2bc"))
			vb.add_child(l)
		add_child(_join_box)
	var vb2 := _join_box.get_child(0)
	(vb2.get_child(0) as Label).text = title
	(vb2.get_child(1) as Label).text = sub
	(vb2.get_child(1) as Label).visible = sub != ""
	_join_box.visible = true
	_join_box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_join_box, "modulate:a", 1.0, 0.3)
	tw.tween_interval(4.0)
	tw.tween_property(_join_box, "modulate:a", 0.0, 0.5)


func flash_tint(c: Color, seconds: float) -> void:
	if _tint == null:
		_tint = ColorRect.new()
		_tint.name = "Tinte"
		_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_tint)
	_tint.color = Color(c.r, c.g, c.b, 1.0)
	_tint.modulate.a = 0.0
	var peak := c.a if c.a < 1.0 else 1.0
	var tw := create_tween()
	tw.tween_property(_tint, "modulate:a", peak * (0.55 if c.a < 1.0 else 1.0), seconds * 0.35)
	tw.tween_property(_tint, "modulate:a", 0.0, seconds * 0.65)


func _show_map_news() -> void:
	if GS.map_news <= 0 or _map_panel == null or not _map_panel.visible or _map_news_box != null:
		return
	var n := GS.map_news
	var places: Array = []
	for id in DB.world_map:
		var wm: Dictionary = DB.world_map[id]
		if wm is Dictionary and int(wm.get("piece", 1)) == n and wm.has("name"):
			places.append(str(wm["name"]))
	var box := PanelContainer.new()
	box.name = "NovedadMapa"
	var st := StyleBoxFlat.new()
	st.bg_color = SEAL_PAPER
	st.border_color = MAP_INK
	st.set_border_width_all(3)
	st.set_content_margin_all(22)
	st.shadow_color = Color(0, 0, 0, 0.55)
	st.shadow_size = 12
	box.add_theme_stylebox_override("panel", st)
	box.position = Vector2(300, 150)
	box.custom_minimum_size = Vector2(680, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	box.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(_seal(40))
	head.add_child(_ink("¡Trozo %s del mapa!" % ["", "I", "II", "III"][clampi(n, 0, 3)], 30))
	v.add_child(head)
	var txt := "Lo has cosido al tuyo: el mapa ya llega más lejos."
	if not places.is_empty():
		txt += " Ahora aparecen: %s." % ", ".join(places)
	txt += "\nToca un sitio para ver qué hay y cómo llegar: andando por los caminos que salen del borde de cada zona, o con el viaje rápido (gasta energía de viaje)."
	var l := _ink(txt, 19, Color("3d3222"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 640
	v.add_child(l)
	var ok := Button.new()
	ok.name = "Entendido"
	ok.text = "ENTENDIDO"
	ok.custom_minimum_size = Vector2(220, 56)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.add_theme_font_size_override("font_size", 22)
	ok.pressed.connect(func():
		GS.map_news = 0
		box.queue_free()
		_map_news_box = null)
	v.add_child(ok)
	_map_panel.add_child(box)
	_map_news_box = box


func _refresh_map() -> void:
	if _map_area == null:
		return
	_show_map_news.call_deferred()
	if tutorial:
		tutorial.tip("sistema:mapa_marcas")
	if pin_button and pin_button.button_pressed:   # al abrir, tocar vuelve a elegir zona
		pin_button.set_pressed_no_signal(false)
		_map_pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pin_hint.visible = false
	# el papel con los trozos que llevas cosidos
	var pieces := clampi(GS.map_pieces, 1, 3)
	if _map_pieces_shown != pieces:
		_map_pieces_shown = pieces
		_map_area.texture = load("res://assets/ui/mapa_piezas_%d.jpg" % pieces)
	for c in _map_marks.get_children():
		c.queue_free()
	map_buttons = {}
	_map_route.queue_redraw()
	if _map_pins:
		_map_pins.queue_redraw()
	var here_id := _map_here()
	for id in DB.world_map:
		if DB.map_piece(id) > pieces:
			continue   # aún no tienes ese trozo
		var here: bool = id == here_id
		var picked: bool = id == _map_selected
		var r := 34.0
		var b := Button.new()
		b.size = Vector2(r, r) * 2.0
		b.position = _map_pos(id) - Vector2(r, r)
		b.tooltip_text = str(DB.world_map[id]["name"])
		var sb := StyleBoxFlat.new()   # el lugar ya está dibujado: solo un aro al elegirlo
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = Color("8c1c12") if picked else Color(0, 0, 0, 0)
		sb.set_border_width_all(5)
		sb.set_corner_radius_all(int(r))
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		if here:   # «tú»: marca roja encima
			var me := Label.new()
			me.text = "Estás aquí"
			me.add_theme_font_size_override("font_size", 15)
			me.add_theme_color_override("font_color", Color("f1e2bc"))
			var ms := StyleBoxFlat.new()
			ms.bg_color = Color("8c1c12")
			ms.set_corner_radius_all(8)
			ms.content_margin_left = 8
			ms.content_margin_right = 8
			me.add_theme_stylebox_override("normal", ms)
			me.position = Vector2(r - 42.0, -22.0)
			me.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(me)
		var mid := str(id)
		b.pressed.connect(func(): _select_map(mid))
		_map_marks.add_child(b)
		map_buttons[id] = b
	_refresh_map_seals()
	_refresh_map_refuges()
	if _map_selected == "" or not map_buttons.has(_map_selected):
		_select_map(here_id)
	else:
		_update_map_info()


var _map_pieces_shown := 0
var _map_refuge := ""   # uid del refugio de la sala elegido en el mapa ("" = la zona normal)


## Sala con más gente: una etiqueta por refugio (el tuyo y el de cada amigo) junto al refugio del mapa.
func _refresh_map_refuges() -> void:
	if not Coop.in_room() or Coop.players.is_empty() or not DB.world_map.has("refugio"):
		_map_refuge = ""
		return
	var list: Array = [[Coop.uid, "Tu refugio"]]
	for u in Coop.players:
		list.append([u, "Refugio de " + Coop.name_of(u)])
	var p0 := _map_pos("refugio") + Vector2(44, -40)
	for i in list.size():
		var u := str(list[i][0])
		var b := Button.new()
		b.text = str(list[i][1])
		b.add_theme_font_size_override("font_size", 15)
		var picked := _map_selected == "refugio" and (_map_refuge == u or (_map_refuge == "" and u == Coop.uid))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("8c1c12") if picked else Color("4a3a24")
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_color_override("font_color", Color("f1e2bc"))
		b.position = p0 + Vector2(0, 34 * i)
		b.pressed.connect(func():
			_map_refuge = "" if u == Coop.uid else u
			_select_map("refugio", true))
		_map_marks.add_child(b)
		map_buttons["refugio@" + u] = b


var _map_icons: Dictionary = {}
func _map_icon(id: String) -> Texture2D:
	if not _map_icons.has(id):
		var path := "res://assets/icons/map/%s.svg" % id
		_map_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _map_icons[id]


func _select_map(id: String, keep_refuge := false) -> void:
	if not keep_refuge:
		_map_refuge = ""
	_map_selected = id
	_refresh_map()


func _update_map_info() -> void:
	var d: Dictionary = DB.world_map.get(_map_selected, {})
	var lvl := str(d.get("level", ""))
	_map_name.text = str(d.get("name", ""))
	_map_level.text = str(LEVEL_NAMES.get(lvl, ""))
	_map_level.add_theme_color_override("font_color", MAP_COLORS.get(lvl, MAP_INK))
	var txt := str(d.get("desc", ""))
	var can := false
	var walk := false
	var here_id := _map_here()
	var energy := int(GS.travel_energy_now())
	var sel_key := ("refugio@" + (_map_refuge if _map_refuge != "" else Coop.uid)) if _map_selected == "refugio" and Coop.in_room() and not Coop.players.is_empty() else _map_selected
	if _map_refuge != "" and _map_selected == "refugio":
		_map_name.text = "Refugio de " + Coop.name_of(_map_refuge)
		txt = "El refugio de tu amigo tal como lo dejó. Lo que puedes hacer dentro lo decide el anfitrión."
	if sel_key == Coop.zone_key() or (_map_selected == here_id and not sel_key.begins_with("refugio@")):
		txt += "\n\nEstás aquí."
	elif not DB.maps.has(_map_selected):
		txt += "\n\nTodavía no se puede ir: próximamente."
	else:
		var cost := DB.travel_energy_cost(here_id, _map_selected)
		txt += "\n\nViaje rápido: %d de energía (tienes %d de %d)." % [cost, energy, int(DB.bal("travel_energy_max", 100))]
		can = energy >= cost
		var rid := DB.route_between(here_id, _map_selected)
		walk = rid != "" and not DB.routes.has(location)
		if walk:
			txt += "\nAndando: %s (%d m)." % [str(DB.routes[rid]["name"]), int(DB.routes[rid]["length"])]
		elif not can:
			txt += "\nNo hay camino directo: viaja desde una zona vecina."
		var need_lv := DB.map_unlock(_map_selected)
		if GS.level < need_lv:
			txt += "\nBloqueado: necesitas nivel %d." % need_lv
			can = false
			walk = false
		if DB.maps[_map_selected].get("needs_train", false):
			if GS.rail_fixed():
				txt += "\nEn tren desde la Estación: gasta combustible del depósito, no energía."
			else:
				txt += "\nBloqueado: la vía está cortada hasta que arregles el tren de la Estación."
				can = false
				walk = false
		var key := str(DB.maps[_map_selected].get("key_item", ""))
		if key != "":
			var has_key := false
			for alt in key.split("|"):
				if GS.count(alt) > 0:
					has_key = true
			txt += "\n%s %s." % ["Llevas" if has_key else "Bloqueado: tienes que llevar", str(DB.maps[_map_selected].get("key_text", key))]
			if not has_key:
				can = false
				walk = false
	if DB.maps.get(_map_selected, {}).has("cycle"):   # Valdecruces: se vacía y se vuelve a llenar
		var left := float(GS.cleared.get("vacio|%s" % _map_selected, 0.0)) - GS.now()
		if left > 0.0:
			txt += "\nLimpio: se vuelve a llenar en %d h %d min." % [int(left / 3600.0), int(fmod(left, 3600.0) / 60.0)]
		else:
			txt += "\nLleno de infectados: si lo limpias entero, quedará vacío unas horas."
	_map_travel.text = "Viajar (-%d energía)" % DB.travel_energy_cost(here_id, _map_selected) if can else "Viajar"
	_map_walk.visible = walk
	_map_info.text = txt
	_map_travel.disabled = not can
	_refresh_map_missions()


# ------------------------------------------------------------- hablar (misiones)

## Ventana de hablar: a la izquierda el retrato (cara y torso del vecino en 3D, en un marco de madera),
## a la derecha lo que dice en un bocadillo, lo que pide, dónde, la recompensa y ACEPTAR / ENTREGAR.
var _portrait_vp: SubViewport
var _portrait_model: Node3D
var _portrait_name: Label
var _portrait_trust: Label


func _build_dialog_panel() -> void:
	_dialog_panel = PanelContainer.new()
	_dialog_panel.anchor_left = 0.5
	_dialog_panel.anchor_right = 0.5
	_dialog_panel.anchor_top = 0.5
	_dialog_panel.anchor_bottom = 0.5
	_dialog_panel.offset_left = -490
	_dialog_panel.offset_right = 490
	_dialog_panel.offset_top = -290
	_dialog_panel.offset_bottom = 290
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.1, 0.11, 0.1, 0.92)
	ps.set_corner_radius_all(14)
	ps.set_content_margin_all(18)
	_dialog_panel.add_theme_stylebox_override("panel", ps)
	_dialog_panel.visible = false
	_root.add_child(_dialog_panel)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	_dialog_panel.add_child(cols)
	# retrato
	var frame := PanelContainer.new()
	var fr := StyleBoxFlat.new()
	fr.bg_color = Color("3a2a1c")
	fr.border_color = Color("8a6440")
	fr.set_border_width_all(6)
	fr.set_corner_radius_all(10)
	fr.set_content_margin_all(6)
	frame.add_theme_stylebox_override("panel", fr)
	cols.add_child(frame)
	var pv := VBoxContainer.new()
	frame.add_child(pv)
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(300, 400)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(svc)
	_portrait_vp = SubViewport.new()
	_portrait_vp.own_world_3d = true
	_portrait_vp.msaa_3d = GS.msaa(Viewport.MSAA_2X)
	svc.add_child(_portrait_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("6f8a6a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c8c0b0")
	env.ambient_light_energy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	_portrait_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 150, 0)
	sun.light_energy = 1.3
	_portrait_vp.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10, -20, 0)
	rim.light_energy = 0.5
	rim.light_color = Color("ffd9a0")
	_portrait_vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 24
	_portrait_vp.add_child(cam)
	cam.transform = Transform3D(Basis(), Vector3(0.1, 1.42, -2.3)).looking_at(Vector3(0, 1.3, 0), Vector3.UP)
	_portrait_name = Label.new()
	_portrait_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	_portrait_name.custom_minimum_size.x = 300
	_portrait_name.add_theme_font_size_override("font_size", 22)
	_portrait_name.add_theme_color_override("font_color", Color("f3ead2"))
	pv.add_child(_portrait_name)
	_portrait_trust = Label.new()
	_portrait_trust.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_trust.add_theme_font_size_override("font_size", 16)
	_portrait_trust.add_theme_color_override("font_color", Color("8fe36a"))
	pv.add_child(_portrait_trust)
	# derecha: X arriba y las misiones de este vecino
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 610
	right.add_theme_constant_override("separation", 8)
	cols.add_child(right)
	var top := HBoxContainer.new()
	_dialog_title = Label.new()
	_dialog_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialog_title.add_theme_font_size_override("font_size", 16)
	_dialog_title.add_theme_color_override("font_color", Color(0.91, 0.86, 0.72, 0.7))
	top.add_child(_dialog_title)
	var x := Button.new()
	x.text = "  X  "
	x.pressed.connect(func(): _dialog_panel.visible = false)
	top.add_child(x)
	right.add_child(top)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_dialog_box = VBoxContainer.new()
	_dialog_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialog_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dialog_box.add_theme_constant_override("separation", 18)
	scroll.add_child(_dialog_box)


## Lo llama el vecino al tocar «Hablar» (Npc.interact).
func open_dialog(npc: Node3D) -> void:
	close_panels()
	dialog_npc = npc
	# retrato: el mismo aspecto que el vecino, respirando
	if _portrait_model:
		_portrait_model.queue_free()
	_portrait_model = Npc.make_model(str(npc.get("role")))
	_portrait_model.auto_idle = true
	_portrait_model.rotation.y = 0.35
	_portrait_vp.add_child(_portrait_model)
	_refresh_dialog()
	_dialog_panel.visible = true


const MISSION_STATE_TEXT := {
	"available": "Nueva", "active": "En curso", "ready": "Lista para entregar",
	"locked": "Necesitas más confianza", "cooldown": "Vuelve más tarde", "done": "Cumplida",
}


func _refresh_dialog() -> void:
	for c in _dialog_box.get_children():
		_dialog_box.remove_child(c)
		c.queue_free()
	if dialog_npc == null:
		return
	var town := ""
	var ids: Array = dialog_npc.missions()
	if not ids.is_empty():
		town = str(DB.missions.get(str(ids[0]), {}).get("town", ""))
	var town_name := str(DB.world_map.get(town, {}).get("name", DB.maps.get(town, {}).get("name", town)))
	_portrait_name.text = str(dialog_npc.display_name())
	_portrait_trust.text = "Confianza con %s: %d" % [town_name, GS.trust_of(town)]
	_dialog_title.text = town_name
	for raw in ids:
		_dialog_box.add_child(_mission_card(str(raw)))


func _mission_card(id: String) -> Control:
	var m: Dictionary = DB.missions.get(id, {})
	var st := GS.mission_state(id)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	var t := Label.new()
	t.text = str(m.get("title", id))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 28)
	t.add_theme_color_override("font_color", Color("f3ead2"))
	top.add_child(t)
	var stl := Label.new()
	stl.text = MISSION_STATE_TEXT.get(st, st)
	stl.add_theme_font_size_override("font_size", 17)
	stl.add_theme_color_override("font_color", Color("8fe36a") if st == "ready" else Color("f3c33a"))
	top.add_child(stl)
	v.add_child(top)
	# bocadillo con lo que te dice (según cómo vaya la misión)
	var say := str(m.get("text", ""))
	match st:
		"locked":
			say = "Aún no te conozco lo bastante. Ayuda a la gente de %s y luego hablamos. (Confianza %d de %d)" % [
				str(DB.world_map.get(str(m.get("town", "")), {}).get("name", "")), GS.trust_of(str(m.get("town", ""))), int(m.get("min_trust", 0))]
			if GS.trust_of(str(m.get("town", ""))) >= int(m.get("min_trust", 0)):
				if GS.map_pieces < int(m.get("piece", 0)):
					say = "Para esto necesitas el mapa de esa tierra (trozo %s). Cuando lo tengas, vuelve." % ["I", "II", "III"][clampi(int(m.get("piece", 1)) - 1, 0, 2)]
				else:
					say = "Antes tengo otra cosa que pedirte, o habla con otros vecinos. Esto vendrá después."
		"active":
			say = "¿Lo tienes ya? " + (("Está en: %s." % str(m["where"])) if m.has("where") else "Te espero aquí.")
			match str(m.get("type", "")):
				"defend":
					say = "¡Están al llegar! Prepárate en %s." % str(m.get("where", ""))
				"explore":
					say = "Ve a %s: busca la columna de humo y cuidado con las emboscadas." % str(m.get("where", ""))
				"escort":
					say = "Vamos a %s. Tú abre camino, que yo te sigo." % str(m.get("where", ""))
				"rescue":
					say = "Date prisa, por favor: %s." % str(m.get("where", ""))
			if str(m.get("type", "")) == "clear":
				say = "¿Cómo va? Llevas %d de %d infectados en %s." % [int(GS.missions.get(id, {}).get("kills", 0)), int(m.get("kill", 1)), str(m.get("where", ""))]
		"ready":
			say = "¡Lo has conseguido! Dámelo y te pagaré lo prometido."
		"cooldown":
			var left := float(m.get("repeat", 0)) - (GS.now() - float(GS.missions.get(id, {}).get("t", 0.0)))
			say = "Gracias por lo de antes. Vuelve dentro de %d min, que me hará falta más." % ceili(maxf(left, 0.0) / 60.0)
		"done":
			say = "Gracias otra vez. No lo olvidaré."
	var bubble := PanelContainer.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color("efe4c8")
	bs.set_corner_radius_all(14)
	bs.set_content_margin_all(16)
	bubble.add_theme_stylebox_override("panel", bs)
	var sl := Label.new()
	sl.text = "«%s»" % say
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD
	sl.custom_minimum_size.x = 570
	sl.add_theme_font_size_override("font_size", 19)
	sl.add_theme_color_override("font_color", Color("2b2418"))
	bubble.add_child(sl)
	v.add_child(bubble)
	# lo que pide, dónde y la recompensa (con iconos)
	var info := GridContainer.new()
	info.columns = 2
	info.add_theme_constant_override("h_separation", 14)
	info.add_theme_constant_override("v_separation", 8)
	var need := GS.mission_needs(id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for k in need:
		row.add_child(_dialog_icon(str(k)))
		var n := int(need[k])
		var txt := DB.item_name(str(k))
		if str(m.get("type", "")) == "bring":
			txt += " %d/%d" % [mini(GS.count(str(k)), n), n]
		row.add_child(_dialog_text(txt))
	if str(m.get("type", "")) == "clear":
		var what := "Abatir infectados" if not m.has("kill_kind") else ("Cazar jabalíes" if str(m["kill_kind"]) == "jabali" else "Acabar con %s" % str(DB.creature(str(m["kill_kind"])).get("name", "")))
		row.add_child(_dialog_text("%s %d/%d" % [what, mini(int(GS.missions.get(id, {}).get("kills", 0)), int(m.get("kill", 1))), int(m.get("kill", 1))]))
	elif str(m.get("type", "")) == "defend":
		row.add_child(_dialog_text("Defender %s" % str(m.get("where", ""))))
	elif str(m.get("type", "")) == "explore":
		row.add_child(_dialog_text("Explorar y salir vivo"))
	elif str(m.get("type", "")) == "escort":
		row.add_child(_dialog_text("Escoltar hasta %s" % str(m.get("where", ""))))
	elif str(m.get("type", "")) == "rescue":
		row.add_child(_dialog_text("Rescatar a %s" % str(m.get("rescue", {}).get("name", ""))))
	_dialog_info_row(info, "Te pide", row)
	var gs: Array = m.get("guards", [])
	if not gs.is_empty():   # escoltas del poblado que van contigo
		var alive: Array = GS.mission_guards(id).map(func(g): return str(g.get("id", ""))) if GS.missions.get(id, {}).has("guards") else gs.map(func(g): return str(g.get("id", "")))
		var gr := HBoxContainer.new()
		gr.add_theme_constant_override("separation", 8)
		for g in gs:
			var gl := _dialog_text(str(g.get("name", "")) + ("" if str(g.get("id", "")) in alive else " (caído)"))
			if not str(g.get("id", "")) in alive:
				gl.add_theme_color_override("font_color", Color("d9443c"))
			gr.add_child(gl)
			gr.add_child(_dialog_icon(str(g.get("weapon", ""))))
		_dialog_info_row(info, "Te acompañan", gr)
	if m.has("where"):
		var wr := HBoxContainer.new()
		var wl := _dialog_text(str(m["where"]))
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD
		wl.custom_minimum_size.x = 440
		wr.add_child(wl)
		_dialog_info_row(info, "Dónde", wr)
	var rr := HBoxContainer.new()
	rr.add_theme_constant_override("separation", 8)
	var reward: Dictionary = m.get("reward", {})
	for k in reward:
		rr.add_child(_dialog_icon(str(k)))
		rr.add_child(_dialog_text("×%d" % int(reward[k])))
	var tl := _dialog_text("  +%d confianza" % int(m.get("trust", 0)))
	tl.add_theme_color_override("font_color", Color("8fe36a"))
	rr.add_child(tl)
	_dialog_info_row(info, "Recompensa", rr)
	v.add_child(info)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 12)
	var later := Button.new()
	later.text = "AHORA NO" if st == "available" else "CERRAR"
	later.custom_minimum_size = Vector2(200, 60)
	later.pressed.connect(func(): _dialog_panel.visible = false)
	btns.add_child(later)
	if st == "available" or st == "ready":
		var b := Button.new()
		b.name = "Boton"
		b.text = "ACEPTAR" if st == "available" else "ENTREGAR"
		b.custom_minimum_size = Vector2(240, 60)
		var oks := StyleBoxFlat.new()
		oks.bg_color = Color("4f7a2e")
		oks.set_corner_radius_all(8)
		b.add_theme_stylebox_override("normal", oks)
		b.pressed.connect(func(): _mission_pressed(id, st))
		btns.add_child(b)
	v.add_child(btns)
	v.set_meta("mission", id)
	return v


func _dialog_info_row(grid: GridContainer, title: String, value: Control) -> void:
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(0.91, 0.86, 0.72, 0.7))
	grid.add_child(l)
	grid.add_child(value)


func _dialog_icon(id: String) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = DB.item_icon(id)
	ic.custom_minimum_size = Vector2(44, 44)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return ic


func _dialog_text(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 19)
	l.add_theme_color_override("font_color", Color("f3ead2"))
	return l


## Lo que te dice alguien que no es un vecino con encargos (superviviente rescatado, patrulla…): retrato, bocadillo
## y botones [texto, Callable o null]. Cualquier botón cierra la ventana después de hacer lo suyo.
func open_speech(role: String, who: String, title: String, text: String, buttons: Array) -> void:
	close_panels()
	dialog_npc = null
	if _portrait_model:
		_portrait_model.queue_free()
	if role == "perro":   # el retrato es tu perro (más grande para que llene el marco)
		_portrait_model = DogModel.new(int(GS.dog.get("coat", 0)), true)
		_portrait_model.scale = Vector3.ONE * 0.62
		_portrait_model.position = Vector3(-0.1, 0.92, 0.1)
		_portrait_model.auto_idle = true
		_portrait_model.rotation.y = 0.75
	else:
		_portrait_model = Npc.make_model(role)
		_portrait_model.auto_idle = true
		_portrait_model.rotation.y = 0.35
	_portrait_vp.add_child(_portrait_model)
	_portrait_name.text = who
	_portrait_trust.text = ""
	_dialog_title.text = title
	for c in _dialog_box.get_children():
		_dialog_box.remove_child(c)
		c.queue_free()
	var bubble := PanelContainer.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color("efe4c8")
	bs.set_corner_radius_all(14)
	bs.set_content_margin_all(16)
	bubble.add_theme_stylebox_override("panel", bs)
	var sl := Label.new()
	sl.name = "Texto"
	sl.text = "«%s»" % text
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD
	sl.custom_minimum_size.x = 570
	sl.add_theme_font_size_override("font_size", 21)
	sl.add_theme_color_override("font_color", Color("2b2418"))
	bubble.add_child(sl)
	_dialog_box.add_child(bubble)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 12)
	var k := 0
	for bdef in buttons:
		var b := Button.new()
		b.name = "Boton%d" % k
		b.text = str(bdef[0])
		b.custom_minimum_size = Vector2(240 if buttons.size() < 3 else 185, 60)
		if k == buttons.size() - 1:
			var oks := StyleBoxFlat.new()
			oks.bg_color = Color("4f7a2e")
			oks.set_corner_radius_all(8)
			b.add_theme_stylebox_override("normal", oks)
		var cb: Variant = bdef[1] if bdef.size() > 1 else null
		b.pressed.connect(func():
			_dialog_panel.visible = false
			if cb is Callable:
				(cb as Callable).call()
			refresh_missions())
		btns.add_child(b)
		k += 1
	_dialog_box.add_child(btns)
	_dialog_panel.visible = true


## Ventana de tu perro: salud, dar de comer, rastrear y quedarse en el refugio (o curarlo si está tumbado).
func open_dog(d: Node3D) -> void:
	if not GS.has_dog():
		return
	var n := str(GS.dog.get("name", "Perro"))
	var w := get_tree().get_first_node_in_group("world")
	if d.mode == "down":
		open_speech("perro", n, "Tu perro", "Está herido y no se puede levantar. Con una venda volverá a ponerse en pie.",
			[["Cerrar"], ["Curar (venda)", func(): d.heal()]])
		return
	var stay := bool(GS.dog.get("stay", false))
	var txt := "Salud %d/100. Ladra cuando huele enemigos, los marca y muerde a lo que se te acerca. Una vez al día puede rastrear un alijo enterrado en cada zona." % int(GS.dog.get("health", 100.0))
	open_speech("perro", n, "Tu perro", txt, [
		["Dar de comer", func(): d.feed()],
		["Ven conmigo" if stay else "Quédate en el refugio", func(): w.dog_stay(not stay)],
		["Rastrear", func(): w.dog_track()],
	])


func _mission_pressed(id: String, st: String) -> void:
	if st == "ready" and str(DB.missions.get(id, {}).get("type", "")) == "choice":
		open_choice(id)
		return
	var ok := GS.accept_mission(id) if st == "available" else GS.deliver_mission(id)
	if ok:
		missions_changed.emit()
		if dialog_npc and dialog_npc.has_method("refresh_mark"):
			dialog_npc.refresh_mark()
	_refresh_dialog()
	refresh_missions()


## Misión de elegir (¿quién es el chivato?): una opción por botón; luego la respuesta de quien la da.
func open_choice(id: String) -> void:
	var m: Dictionary = DB.missions[id]
	var role := str(dialog_npc.get("role")) if dialog_npc else "lider"
	var who := _giver_name(m)
	var buttons: Array = []
	var opts: Array = m.get("options", [])
	for k in opts.size():
		var o: Dictionary = opts[k]
		buttons.append([str(o.get("label", "")), func():
			var right := GS.mission_choose(id, k)
			missions_changed.emit()
			open_speech.call_deferred(role, who, str(m.get("title", "")), str(o.get("say", "")), [["Cerrar"]])
			if right:
				SFX.play("nivel", -6.0)])
	open_speech(role, who, str(m.get("title", "")), str(m.get("text", "")), buttons)


## Línea bajo el nombre de la zona con las misiones en curso.
func refresh_missions() -> void:
	if mission_label == null:
		return
	var parts: Array = []
	for id in GS.active_missions():
		var m: Dictionary = DB.missions[id]
		if GS.mission_state(id) == "ready":
			parts.append("» %s: vuelve con %s" % [str(m.get("title", id)), _giver_name(m)])
		elif m.has("where"):
			parts.append("» %s · %s" % [str(m.get("title", id)), str(m["where"])])
		else:
			parts.append("» %s" % str(m.get("title", id)))
	mission_label.text = "\n".join(parts.slice(0, 3))


func _giver_name(m: Dictionary) -> String:
	var town := str(m.get("town", ""))
	var npcs: Array = DB.maps.get(town, {}).get("settlement", {}).get("npcs", [])
	for n in npcs:
		if str(n.get("id", "")) == str(m.get("giver", "")):
			return str(n.get("name", m.get("giver", "")))
	return str(m.get("giver", ""))


# ------------------------------------------------------- misiones en el mapa

const SEAL_RED := Color("8c1c12")
const SEAL_PAPER := Color("e8d6b0")


## Sello rojo de misión (círculo con «!»): en la ficha de la zona, sobre el papel y en la ficha de la misión.
func _seal(size: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var r := size / 2.0
		c.draw_circle(Vector2(r, r), r, SEAL_RED)
		c.draw_arc(Vector2(r, r), r - maxf(2.0, size * 0.09), 0, TAU, 24, SEAL_PAPER, maxf(1.5, size * 0.06), true)
		c.draw_rect(Rect2(r - size * 0.075, r * 0.45, size * 0.15, r * 0.75), SEAL_PAPER)
		c.draw_circle(Vector2(r, r * 1.5), size * 0.09, SEAL_PAPER))
	return c


## Zona del mapa donde está el objetivo de una misión ("" si no tiene sitio): la zona o los dos
## extremos del camino.
func _mission_zones(id: String) -> Array:
	var m: Dictionary = DB.missions.get(id, {})
	var place: Dictionary = m.get("place", {})
	if place.has("map"):
		return [str(place["map"])]
	if place.has("route") and DB.routes.has(str(place["route"])):
		var r: Dictionary = DB.routes[str(place["route"])]
		return [str(r.get("from", "")), str(r.get("to", ""))]
	return []


## Misiones de una zona: las que dan sus vecinos y las que tienes en curso con el objetivo allí.
func missions_for_zone(zone: String) -> Array:
	var out: Array = []
	for id in DB.missions:
		if id.begins_with("_"):
			continue
		var m: Dictionary = DB.missions[id]
		var st := GS.mission_state(id)
		if str(m.get("town", "")) == zone:
			out.append(id)
		elif (st == "active" or st == "ready") and zone in _mission_zones(id):
			out.append(id)
	return out


func _refresh_map_missions() -> void:
	if _map_missions == null:
		return
	for c in _map_missions.get_children():
		_map_missions.remove_child(c)
		c.queue_free()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(_seal(26))
	var hl := Label.new()
	hl.text = "Misiones"
	hl.add_theme_font_size_override("font_size", 22)
	hl.add_theme_color_override("font_color", MAP_INK)
	head.add_child(hl)
	_map_missions.add_child(head)
	var line := ColorRect.new()
	line.color = Color(MAP_INK, 0.5)
	line.custom_minimum_size = Vector2(0, 2)
	_map_missions.add_child(line)
	var ids := missions_for_zone(_map_selected)
	var done := 0
	var shown := 0
	# primero las que llevas en curso (tarjeta), luego el resto (una línea)
	ids.sort_custom(func(a, b): return _mission_order(a) < _mission_order(b))
	for id in ids:
		var st := GS.mission_state(id)
		if st == "done":
			done += 1
			continue
		_map_missions.add_child(_mission_entry(id, st))
		shown += 1
	if shown == 0:
		var none := Label.new()
		none.text = "No hay misiones aquí." if done == 0 else "Ya no queda nada por hacer aquí."
		none.add_theme_font_size_override("font_size", 16)
		none.add_theme_color_override("font_color", Color("5a4a32"))
		_map_missions.add_child(none)
	if done > 0:
		var dl := Label.new()
		dl.text = "Cumplidas: %d" % done
		dl.add_theme_font_size_override("font_size", 15)
		dl.add_theme_color_override("font_color", Color("3f7d3a"))
		_map_missions.add_child(dl)


func _mission_order(id: String) -> int:
	return {"ready": 0, "active": 1, "available": 2, "cooldown": 3, "locked": 4}.get(GS.mission_state(id), 5)


const MAP_MISSION_STATE := {"available": "Nueva", "locked": "Falta confianza", "cooldown": "Más tarde",
	"active": "En curso", "ready": "Para entregar"}


## Una misión en la ficha de la zona: en curso, tarjeta con su icono; si no, una línea con el estado.
func _mission_entry(id: String, st: String) -> Button:
	var m: Dictionary = DB.missions[id]
	var b := Button.new()
	b.name = "Mision_" + id
	b.focus_mode = Control.FOCUS_NONE
	var bs := StyleBoxFlat.new()
	var active := st == "active" or st == "ready"
	bs.bg_color = Color("dcc595") if active else Color(0, 0, 0, 0)
	bs.border_color = SEAL_RED if active else Color(0, 0, 0, 0)
	bs.set_border_width_all(2)
	bs.set_corner_radius_all(6)
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, bs)
	b.pressed.connect(func(): open_mission_sheet(id))
	var row := HBoxContainer.new()
	row.position = Vector2(6, 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	b.add_child(row)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", -3)
	var title := Label.new()
	title.text = str(m.get("title", id))
	title.add_theme_font_size_override("font_size", 16 if active else 14)
	title.add_theme_color_override("font_color", MAP_INK)
	title.custom_minimum_size.x = 172 if active else 162
	title.autowrap_mode = TextServer.AUTOWRAP_WORD if active else TextServer.AUTOWRAP_OFF
	if not active:
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.size.x = 162
	col.add_child(title)
	if active:
		var ic := TextureRect.new()
		ic.texture = DB.item_icon(_mission_icon(id))
		ic.custom_minimum_size = Vector2(46, 46)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)
		var sub := Label.new()
		sub.text = "%s · %s" % [_giver_name(m).split(",")[0], MAP_MISSION_STATE[st]]
		sub.add_theme_font_size_override("font_size", 13)
		sub.add_theme_color_override("font_color", Color("5a4a32"))
		col.add_child(sub)
		var more := Label.new()
		more.text = "Toca para ver los detalles  ›"
		more.add_theme_font_size_override("font_size", 13)
		more.add_theme_color_override("font_color", SEAL_RED)
		col.add_child(more)
		row.add_child(col)
		b.custom_minimum_size = Vector2(236, 30 + 18 * 2 + (18 if title.text.length() > 20 else 0))
	else:
		row.add_child(col)
		var stl := Label.new()
		stl.text = MAP_MISSION_STATE.get(st, "")
		stl.add_theme_font_size_override("font_size", 13)
		stl.add_theme_color_override("font_color", SEAL_RED if st == "available" else Color("7a6a50"))
		row.add_child(stl)
		b.custom_minimum_size = Vector2(236, 28)
	return b


## Icono de la misión: lo que hay que traer.
func _mission_icon(id: String) -> String:
	var need := GS.mission_needs(id)
	return str(need.keys()[0]) if not need.is_empty() else "vale_atalaya"


## Sobre el papel: sello rojo en el sitio de cada misión en curso.
func _refresh_map_seals() -> void:
	if _map_seals == null:
		return
	for c in _map_seals.get_children():
		_map_seals.remove_child(c)
		c.queue_free()
	var v: Rect2 = MAP_VIEWS[clampi(GS.map_pieces, 1, 3)]
	for id in GS.active_missions():
		var mp: Array = DB.missions[id].get("map_pos", [])
		if mp.size() != 2:
			continue
		var n := Vector2(float(mp[0]), float(mp[1]))
		if not v.has_point(n):
			continue   # aún no tienes ese trozo del mapa
		var seal := _seal(34)
		seal.name = "Sello_" + id
		seal.position = (n - v.position) / v.size * MAP_SIZE - Vector2(17, 40)
		_map_seals.add_child(seal)


## Ficha de una misión: mesa de madera y hoja de papel, como el mapa.
func open_mission_sheet(id: String) -> void:
	if _mission_panel:
		_root.remove_child(_mission_panel)
		_mission_panel.queue_free()
	var m: Dictionary = DB.missions[id]
	var st := GS.mission_state(id)
	var root := Control.new()
	root.name = "FichaMision"
	root.set_meta("mission", id)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(root)
	_mission_panel = root
	var bg := ColorRect.new()
	bg.color = Color("2b1d13")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var sheet := PanelContainer.new()
	var ss := StyleBoxFlat.new()
	ss.bg_color = SEAL_PAPER
	ss.border_color = MAP_INK
	ss.set_border_width_all(3)
	ss.set_content_margin_all(24)
	ss.shadow_color = Color(0, 0, 0, 0.5)
	ss.shadow_size = 10
	sheet.add_theme_stylebox_override("panel", ss)
	sheet.position = Vector2(40, 24)
	sheet.size = Vector2(1160, 672)
	root.add_child(sheet)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	sheet.add_child(cols)
	# izquierda: historia, pasos y recompensa
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 620
	left.add_theme_constant_override("separation", 9)
	cols.add_child(left)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(_seal(42))
	head.add_child(_ink(str(m.get("title", id)), 32))
	left.add_child(head)
	var town := str(m.get("town", ""))
	var town_name := str(DB.world_map.get(town, {}).get("name", town))
	left.add_child(_ink("Te la encargó %s · %s · %s" % [_giver_name(m), town_name, MAP_MISSION_STATE.get(st, MISSION_STATE_TEXT.get(st, ""))], 17, Color("5a4a32")))
	var story := _ink("«%s»" % str(m.get("text", "")), 18, Color("3d3222"))
	story.autowrap_mode = TextServer.AUTOWRAP_WORD
	story.custom_minimum_size.x = 600
	left.add_child(story)
	left.add_child(_ink("Qué tienes que hacer", 21))
	for step in mission_steps(id):
		left.add_child(_step_row(str(step[0]), bool(step[1])))
	left.add_child(_ink("Recompensa", 21))
	var rw := HBoxContainer.new()
	rw.add_theme_constant_override("separation", 16)
	var reward: Dictionary = m.get("reward", {})
	for k in reward:
		var cell := VBoxContainer.new()
		var ic := TextureRect.new()
		ic.texture = DB.item_icon(str(k))
		ic.custom_minimum_size = Vector2(60, 60)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.add_child(ic)
		var nl := _ink("×%d" % int(reward[k]), 17)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(nl)
		rw.add_child(cell)
	var tr := VBoxContainer.new()
	tr.add_child(_ink("+%d" % int(m.get("trust", 0)), 28, Color("3f7d3a")))
	tr.add_child(_ink("confianza", 15, Color("3f7d3a")))
	rw.add_child(tr)
	left.add_child(rw)
	# derecha: recorte del mapa con el sitio
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	cols.add_child(right)
	right.add_child(_ink("Dónde", 21))
	var mp: Array = m.get("map_pos", DB.world_map.get(town, {}).get("pos", [0.5, 0.5]))
	var pieces := clampi(GS.map_pieces, 1, 3)
	var atlas := AtlasTexture.new()
	atlas.atlas = load("res://assets/ui/mapa_piezas_%d.jpg" % pieces)
	var ts: Vector2 = atlas.atlas.get_size()
	var v: Rect2 = MAP_VIEWS[pieces]
	var at: Vector2 = (Vector2(float(mp[0]), float(mp[1])) - v.position) / v.size * ts
	var crop_px := Vector2(440, 380)
	var reg := Rect2(at - crop_px / 2.0, crop_px)
	reg.position = reg.position.clamp(Vector2.ZERO, ts - crop_px)
	atlas.region = reg
	var crop := TextureRect.new()
	crop.texture = atlas
	crop.custom_minimum_size = crop_px
	crop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	right.add_child(crop)
	var frame := Panel.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0, 0, 0, 0)
	fs.border_color = MAP_INK
	fs.set_border_width_all(3)
	frame.add_theme_stylebox_override("panel", fs)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crop.add_child(frame)
	var spot := at - reg.position
	var ring := Control.new()
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(func():
		ring.draw_arc(spot, 46, 0, TAU, 32, SEAL_RED, 4.0, true)
		ring.draw_arc(spot, 52, 0.3, 2.6, 16, SEAL_RED, 2.0, true))
	crop.add_child(ring)
	var seal := _seal(32)
	seal.position = spot - Vector2(16, 62)
	crop.add_child(seal)
	var where := _ink(str(m.get("where", "%s (con %s)" % [town_name, _giver_name(m)])), 17, Color("3d3222"))
	where.autowrap_mode = TextServer.AUTOWRAP_WORD
	where.custom_minimum_size.x = 440
	right.add_child(where)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(sp)
	var back := Button.new()
	back.name = "Volver"
	back.text = "Volver al mapa"
	back.custom_minimum_size = Vector2(440, 60)
	back.add_theme_font_size_override("font_size", 21)
	for k in [["normal", Color("7a1d14")], ["hover", Color("8c2419")], ["pressed", Color("5e150e")]]:
		var bs := StyleBoxFlat.new()
		bs.bg_color = k[1]
		bs.set_corner_radius_all(8)
		back.add_theme_stylebox_override(k[0], bs)
	back.add_theme_color_override("font_color", Color("f1e2bc"))
	back.pressed.connect(close_mission_sheet)
	right.add_child(back)
	var close := Button.new()
	close.text = "X"
	close.position = Vector2(1208, 16)
	close.size = Vector2(56, 52)
	close.pressed.connect(close_mission_sheet)
	root.add_child(close)


func close_mission_sheet() -> void:
	if _mission_panel:
		_mission_panel.visible = false


## Pasos de la misión, con los ya hechos tachados: [texto, hecho].
func mission_steps(id: String) -> Array:
	var m: Dictionary = DB.missions[id]
	var st := GS.mission_state(id)
	var accepted := st == "active" or st == "ready" or st == "done" or st == "cooldown"
	var giver := _giver_name(m).split(",")[0]
	var town := str(DB.world_map.get(str(m.get("town", "")), {}).get("name", ""))
	var out: Array = []
	if st == "locked":
		out.append(["Ganar confianza con %s (necesitas %d, tienes %d)" % [town, int(m.get("min_trust", 0)), GS.trust_of(str(m.get("town", "")))], false])
	if not m.get("hidden", false):
		out.append(["Hablar con %s en %s y aceptar el encargo" % [giver, town], accepted])
	var finished := st == "done" or st == "cooldown"
	var gs: Array = m.get("guards", [])
	if not gs.is_empty():
		var names: Array = gs.map(func(g): return str(g.get("name", "")))
		var lost := gs.size() - GS.mission_guards(id).size() if GS.missions.has(id) and GS.missions[id].has("guards") else 0
		out.append(["Ir con %s y que vuelvan con vida%s" % [", ".join(names), (" (han caído %d)" % lost) if lost > 0 else ""], finished and lost == 0])
	if str(m.get("type", "")) == "clear":
		var k := int(GS.missions.get(id, {}).get("kills", 0))
		var n := int(m.get("kill", 1))
		out.append(["Abatir %d infectados en %s: %d/%d" % [n, str(m.get("where", "")), mini(k, n), n], st == "ready" or finished])
	elif str(m.get("type", "")) == "rescue":
		var who := str(m.get("rescue", {}).get("name", ""))
		var stt: Dictionary = GS.missions.get(id, {})
		var saved := finished or bool(stt.get("rescued", false))
		if m.get("trail", false):
			out.append(["Seguir el rastro de sangre en %s" % str(m.get("where", "")).split(" (")[0], saved])
		else:
			out.append(["Ir a: %s" % str(m.get("where", "")), saved])
		out.append(["Acabar con los que rodean a %s y hablar con él" % who, saved])
		if m.get("bring_home", false):
			var home := str(DB.world_map.get(str(m.get("home", m.get("town", ""))), {}).get("name", town))
			out.append(["Llevarle con vida a %s%s" % [home, " (o dejarle ir)" if m.has("reward_free") else ""], finished])
			return out
		out.append(["Ir con ellos a %s" % town, finished])
		return out
	elif str(m.get("type", "")) == "defend":
		var won := finished or bool(GS.missions.get(id, {}).get("won", false))
		out.append(["Estar en %s cuando lleguen" % str(m.get("where", "")), won])
		var cars := 0
		for w in m.get("siege", {}).get("waves", []):
			cars += (w.get("cars", []) as Array).size()
		if cars > 0:
			out.append(["Destruir los %d coches blindados (las flechas no les hacen nada; el fuego sí)" % cars, won])
			out.append(["Registrar el coche de mando (banderín rojo): lleva el mapa", GS.map_pieces >= 3])
		out.append(["Acabar con todos los atacantes", won])
	elif str(m.get("type", "")) == "explore":
		var ex := finished or bool(GS.missions.get(id, {}).get("explored", false))
		out.append(["Ir a: %s (columna de humo)" % str(m.get("where", "")), ex])
		out.append(["Salir vivo de la emboscada", ex])
	elif str(m.get("type", "")) == "escort":
		var vip := ""
		for gg in m.get("guards", []):
			if gg.get("vip", false):
				vip = str(gg.get("name", ""))
		out.append(["Llevar a %s hasta %s sin que muera" % [vip, str(m.get("where", ""))], finished])
		return out
	elif str(m.get("type", "")) == "fetch":
		var has := GS.count(str(m["item"])) > 0 or st == "done" or st == "cooldown"
		out.append(["Ir a: %s" % str(m.get("where", "")), has])
		out.append(["Coger «%s»: está en un bulto con una bengala roja" % DB.item_name(str(m["item"])), has])
	else:
		var need: Dictionary = m.get("items", {})
		for k in need:
			var n := int(need[k])
			out.append(["Reunir %s: %d/%d" % [DB.item_name(str(k)).to_lower(), mini(GS.count(str(k)), n), n], GS.count(str(k)) >= n or st == "done" or st == "cooldown"])
	out.append(["Volver a %s y entregárselo a %s" % [town, giver], st == "done" or st == "cooldown"])
	return out


func _ink(t: String, size: int, col := MAP_INK) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _step_row(t: String, done: bool) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	var box := PanelContainer.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0, 0, 0, 0)
	bs.border_color = MAP_INK
	bs.set_border_width_all(2)
	box.add_theme_stylebox_override("panel", bs)
	box.custom_minimum_size = Vector2(26, 26)
	box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var tick := _ink("x" if done else "", 18, SEAL_RED)
	tick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tick)
	r.add_child(box)
	var l := _ink(t, 17, MAP_INK if not done else Color(MAP_INK, 0.5))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 570
	r.add_child(l)
	return r


# ------------------------------------------------------------------- caballo

## Montado: un círculo con la cabeza del caballo y sus cuatro barras (vida, hambre, sed, energía)
## debajo de las tuyas. Tocar el círculo abre su ventana.
func _build_horse_bars(box: VBoxContainer) -> void:
	_horse_box = HBoxContainer.new()
	_horse_box.name = "BarrasCaballo"
	_horse_box.add_theme_constant_override("separation", 8)
	_horse_box.visible = false
	box.add_child(_horse_box)
	var head := Button.new()
	head.name = "Cabeza"
	head.flat = true
	head.focus_mode = Control.FOCUS_NONE
	head.custom_minimum_size = Vector2(64, 64)
	var tex: Texture2D = load("res://assets/icons/ui/caballo.png") if ResourceLoader.exists("res://assets/icons/ui/caballo.png") else null
	head.draw.connect(func():
		var c := head.size / 2.0
		var r := minf(c.x, c.y) - 2.0
		head.draw_circle(c, r, Color(0.055, 0.07, 0.047, 0.9))
		head.draw_arc(c, r - 3.0, 0.0, TAU, 48, Color(0.91, 0.86, 0.72, 0.2), 5.0, true)
		head.draw_arc(c, r - 3.0, -PI / 2.0, -PI / 2.0 + TAU * GS.horse_stat("energy") / 100.0, 48, Color("d6c22e"), 5.0, true)
		if tex:
			var sz := r * 1.45
			head.draw_texture_rect(tex, Rect2(c - Vector2(sz, sz) / 2.0, Vector2(sz, sz)), false))
	head.pressed.connect(open_horse)
	_horse_box.add_child(head)
	var col := VBoxContainer.new()
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 3)
	_horse_box.add_child(col)
	for def in [["health", "vida", Color("d9443c")], ["food", "comida", Color("e09a3a")], ["water", "agua", Color("3a8fe0")], ["energy", "energia", Color("d6c22e")]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var ic := TextureRect.new()
		ic.texture = DB.ui_icon(def[1])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.custom_minimum_size = Vector2(16, 16)
		row.add_child(ic)
		var bar := ProgressBar.new()
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size = Vector2(150, 11)
		bar.show_percentage = false
		bar.max_value = 100.0
		var fill := StyleBoxFlat.new()
		fill.bg_color = def[2]
		fill.set_corner_radius_all(4)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.5)
		bg.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", bg)
		row.add_child(bar)
		col.add_child(row)
		_horse_bars[def[0]] = bar


func _refresh_horse_bars() -> void:
	if _horse_box == null:
		return
	var on := GS.horse_mounted()
	_horse_box.visible = on
	if mission_label:
		mission_label.position.y = 300.0 if on else 226.0
	if not on:
		return
	for k in _horse_bars:
		(_horse_bars[k] as ProgressBar).value = GS.horse_stat(k)
	_horse_box.get_node("Cabeza").queue_redraw()


func open_horse() -> void:
	if not GS.has_horse():
		return
	close_panels()
	_horse_panel.open()
