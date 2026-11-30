extends Control
## Ventana del caballo (como el inventario del superviviente): a la izquierda el caballo en 3D con su nombre
## y sus barras (vida, hambre, sed, energía); a la derecha las alforjas y tu mochila (tocar un objeto lo pasa
## de un lado a otro); abajo MONTAR / BAJAR, DAR DE COMER, DAR DE BEBER y MANDAR A LA CUADRA.

const GOLD := Color("e8b84a")
const TXT := Color("f1ead6")
const MUT := Color("c9c1a8")

var _vp: SubViewport
var _model: HorseModel
var _model_coat := -1
var _name: Label
var _bars: Dictionary = {}
var _vals: Dictionary = {}
var _saddle_grid: GridContainer
var _bag_grid: GridContainer
var _saddle_label: Label
var mount_btn: Button
var feed_btn: Button
var drink_btn: Button
var home_btn: Button
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.043, 0.055, 0.035, 0.88)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# --- izquierda: el caballo
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", _box(Color(0.1, 0.12, 0.08, 0.9), Color("5a4a32"), 14, 14))
	left.position = Vector2(24, 24)
	left.size = Vector2(430, 590)
	add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	_name = _lbl("", 28, GOLD)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(_name)
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(400, 300)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv.add_child(svc)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = GS.msaa(Viewport.MSAA_2X)
	svc.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c8c0b0")
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 140, 0)
	sun.light_energy = 1.25
	_vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30
	_vp.add_child(cam)
	cam.transform = Transform3D(Basis(), Vector3(4.4, 1.9, -2.2)).looking_at(Vector3(0, 1.05, 0), Vector3.UP)
	for def in [["health", "Vida", "vida", Color("d9443c")], ["food", "Hambre", "comida", Color("e09a3a")],
			["water", "Sed", "agua", Color("3a8fe0")], ["energy", "Energía", "energia", Color("d6c22e")]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var ic := TextureRect.new()
		ic.texture = DB.ui_icon(def[2])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.custom_minimum_size = Vector2(28, 28)
		row.add_child(ic)
		var t := _lbl(def[1], 18, MUT)
		t.custom_minimum_size.x = 80
		row.add_child(t)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(200, 20)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.max_value = 100.0
		var fill := StyleBoxFlat.new()
		fill.bg_color = def[3]
		fill.set_corner_radius_all(6)
		var back := StyleBoxFlat.new()
		back.bg_color = Color(0, 0, 0, 0.5)
		back.set_corner_radius_all(6)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", back)
		row.add_child(bar)
		var v := _lbl("", 18, TXT)
		v.custom_minimum_size.x = 44
		row.add_child(v)
		lv.add_child(row)
		_bars[def[0]] = bar
		_vals[def[0]] = v
	# --- derecha: alforjas y mochila
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", _box(Color(0.1, 0.12, 0.08, 0.9), Color("5a4a32"), 14, 14))
	right.position = Vector2(474, 24)
	right.size = Vector2(782, 590)
	add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right.add_child(rv)
	var top := HBoxContainer.new()
	_saddle_label = _lbl("Alforjas", 24, GOLD)
	_saddle_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_saddle_label)
	var x := Button.new()
	x.name = "Cerrar"
	x.text = "  X  "
	x.custom_minimum_size = Vector2(60, 48)
	x.pressed.connect(func(): visible = false)
	top.add_child(x)
	rv.add_child(top)
	rv.add_child(_lbl("Toca un objeto para pasarlo de las alforjas a la mochila o al revés.", 16, MUT))
	_saddle_grid = GridContainer.new()
	_saddle_grid.columns = 8
	_saddle_grid.add_theme_constant_override("h_separation", 6)
	_saddle_grid.add_theme_constant_override("v_separation", 6)
	rv.add_child(_saddle_grid)
	rv.add_child(_lbl("Tu mochila", 22, GOLD))
	_bag_grid = GridContainer.new()
	_bag_grid.columns = 8
	_bag_grid.add_theme_constant_override("h_separation", 6)
	_bag_grid.add_theme_constant_override("v_separation", 6)
	rv.add_child(_bag_grid)
	# --- abajo: acciones
	var acts := HBoxContainer.new()
	acts.position = Vector2(24, 630)
	acts.size = Vector2(1232, 70)
	acts.add_theme_constant_override("separation", 14)
	add_child(acts)
	mount_btn = _action("MONTAR", Color("4f7a2e"), _toggle_mount)
	feed_btn = _action("DAR DE COMER", Color("6e4a2a"), func(): _give("food"))
	drink_btn = _action("DAR DE BEBER", Color("2e5a7a"), func(): _give("drink"))
	home_btn = _action("MANDAR A LA CUADRA", Color("7a1d14"), _send_home)
	for b in [mount_btn, feed_btn, drink_btn, home_btn]:
		acts.add_child(b)
	GS.inventory_changed.connect(func():
		if visible:
			refresh())


func _action(t: String, col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(296, 64)
	b.add_theme_font_size_override("font_size", 21)
	for k in [["normal", col], ["hover", col.lightened(0.1)], ["pressed", col.darkened(0.2)], ["disabled", col.darkened(0.5)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = k[1]
		sb.set_corner_radius_all(10)
		b.add_theme_stylebox_override(k[0], sb)
	b.add_theme_color_override("font_color", Color("f1e2bc"))
	b.pressed.connect(cb)
	return b


func _box(c: Color, border: Color, radius: int, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb


func _lbl(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func open() -> void:
	visible = true
	refresh()


func refresh() -> void:
	if not GS.has_horse():
		visible = false
		return
	var coat := int(GS.horse.get("coat", 0))
	if coat != _model_coat:
		_model_coat = coat
		if _model:
			_model.queue_free()
		_model = HorseModel.new(coat, true)
		_vp.add_child(_model)
	_name.text = str(GS.horse.get("name", "Caballo"))
	for k in _bars:
		(_bars[k] as ProgressBar).value = GS.horse_stat(k)
		(_vals[k] as Label).text = str(int(round(GS.horse_stat(k))))
	var hs: Array = GS.horse.get("slots", [])
	var used := 0
	for it in hs:
		if it != null:
			used += 1
	_saddle_label.text = "Alforjas  %d/%d" % [used, hs.size()]
	_fill(_saddle_grid, hs, func(i: int): GS.horse_take(i))
	_fill(_bag_grid, GS.slots, func(i: int): GS.horse_put(i))
	mount_btn.text = "BAJAR DEL CABALLO" if GS.horse_mounted() else "MONTAR"
	var w := get_tree().get_first_node_in_group("world")
	mount_btn.disabled = w == null or w.horse_node == null


func _fill(grid: GridContainer, arr: Array, cb: Callable) -> void:
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	for i in arr.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(70, 70)
		b.focus_mode = Control.FOCUS_NONE
		var it = arr[i]
		if it != null:
			b.icon = DB.item_icon(str(it["id"]))
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_theme_constant_override("icon_max_width", 50)
			if int(it["qty"]) > 1:
				var q := _lbl(str(int(it["qty"])), 16, TXT)
				q.position = Vector2(30, 48)
				q.size = Vector2(36, 20)
				q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				q.add_theme_color_override("font_outline_color", Color.BLACK)
				q.add_theme_constant_override("outline_size", 4)
				q.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(q)
			var ii: int = i
			b.pressed.connect(func(): cb.call(ii))
		grid.add_child(b)


func _process(delta: float) -> void:
	if not visible or _model == null:
		return
	_t += delta
	_model.animate(0.0, 0.0)
	_model.animate_idle(_t)
	_model.rotation.y = sin(_t * 0.3) * 0.25
	if Engine.get_process_frames() % 20 == 0:
		for k in _bars:
			(_bars[k] as ProgressBar).value = GS.horse_stat(k)
			(_vals[k] as Label).text = str(int(round(GS.horse_stat(k))))


func _toggle_mount() -> void:
	var w := get_tree().get_first_node_in_group("world")
	if w == null:
		return
	if GS.horse_mounted():
		w.dismount_horse()
	else:
		w.mount_horse()
	visible = false


func _give(kind: String) -> void:
	var msg := GS.horse_give(kind)
	if msg != "":
		GS.message.emit(msg)
	refresh()


func _send_home() -> void:
	var w := get_tree().get_first_node_in_group("world")
	if w:
		w.send_horse_home()
	visible = false
