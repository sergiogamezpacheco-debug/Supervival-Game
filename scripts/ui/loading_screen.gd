class_name LoadingScreen
extends Control
## Pantalla de carga entre zonas: el trozo del mapa de papel alrededor del destino con su marca de tinta, el nombre
## de la zona y su peligro, un consejo y una barra con la fase. La pinta la zona que se deja («Montando la zona…»,
## antes de cambiar de escena) y sigue en la nueva mientras prepara los efectos (`set_progress`), con el mismo consejo.

const PAPER_DARK := Color(0.05, 0.045, 0.035)
const INK := Color("f3ead2")
const GOLD := Color("f3c74a")

const LEVEL_COLORS := {
	"hogar": Color("e8d36a"), "verde": Color("5fbf4a"), "amarilla": Color("e6b83a"),
	"roja": Color("d9443c"), "radiactiva": Color("a35ee0"), "segura": Color("4aa3e0"),
}
const LEVEL_NAMES := {
	"hogar": "Tu refugio", "verde": "Peligro bajo", "amarilla": "Peligro medio",
	"roja": "Peligro alto", "radiactiva": "Radiación: lleva traje NBQ", "segura": "Zona segura (supervivientes)",
}

static var tip := ""        # el mismo consejo a los dos lados del cambio de escena
static var dest := ""       # zona a la que se va

var _bar: ColorRect
var _bar_bg: ColorRect
var _stage: Label
var _t := 0.0
var _stage_text := ""


## Dónde cae una zona (o un camino, o una planta de abajo) en el mapa de papel, de 0 a 1.
static func map_pos(id: String) -> Vector2:
	var wm: Dictionary = DB.world_map
	if wm.has(id) and wm[id] is Dictionary and wm[id].has("pos"):
		var p: Array = wm[id]["pos"]
		return Vector2(float(p[0]), float(p[1]))
	if DB.routes.has(id):   # camino: a medio trayecto
		return (map_pos(str(DB.routes[id]["from"])) + map_pos(str(DB.routes[id]["to"]))) / 2.0
	var m: Dictionary = DB.maps.get(id, {})
	if m.has("bunker"):
		return map_pos(str(m["bunker"].get("up", "refugio")))
	return Vector2(0.525, 0.53)


static func zone_name(id: String) -> String:
	return str(DB.maps.get(id, DB.routes.get(id, {})).get("name", id))


func setup(id: String) -> void:
	dest = id
	if tip == "":
		var tips: Array = DB.info.get("tips", [])
		tip = str(tips[randi() % tips.size()]) if not tips.is_empty() else ""
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for c in get_children():
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = PAPER_DARK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# el mapa de papel, centrado en el destino
	var pieces := clampi(GS.map_pieces, 1, 3)
	var tex: Texture2D = load("res://assets/ui/mapa_piezas_%d.jpg" % pieces)
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	var sz := tex.get_size()
	var w := sz.x * 0.34
	var h := w * 9.0 / 16.0
	var c := map_pos(id) * sz
	atlas.region = Rect2(clampf(c.x - w / 2.0, 0.0, sz.x - w), clampf(c.y - h / 2.0, 0.0, sz.y - h), w, h)
	var mark := (c - atlas.region.position) / atlas.region.size   # dónde queda la marca (0..1) si no está centrada
	var map := TextureRect.new()
	map.texture = atlas
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	map.modulate = Color(0.78, 0.74, 0.66)
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map)
	# viñeta: bordes oscuros y la franja de abajo para el texto
	var vig := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.0))
	g.set_color(1, Color(0.04, 0.03, 0.02, 0.85))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.42)
	gt.fill_to = Vector2(1.05, 1.0)
	gt.width = 256
	gt.height = 144
	vig.texture = gt
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig)
	var band := TextureRect.new()
	var g2 := Gradient.new()
	g2.set_color(0, Color(0.04, 0.03, 0.02, 0.0))
	g2.set_color(1, Color(0.04, 0.03, 0.02, 0.96))
	var gt2 := GradientTexture2D.new()
	gt2.gradient = g2
	gt2.fill_from = Vector2(0, 0)
	gt2.fill_to = Vector2(0, 1)
	gt2.width = 4
	gt2.height = 64
	band.texture = gt2
	band.anchor_left = 0.0
	band.anchor_right = 1.0
	band.anchor_top = 0.55
	band.anchor_bottom = 1.0
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)
	# marca de tinta sobre el destino
	var m := _Mark.new()
	m.anchor_left = mark.x
	m.anchor_right = mark.x
	m.anchor_top = mark.y
	m.anchor_bottom = mark.y
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(m)
	# textos
	var lvl := str(DB.world_map.get(id, {}).get("level", "")) if DB.world_map.get(id) is Dictionary else ""
	var col: Color = LEVEL_COLORS.get(lvl, INK)
	var box := VBoxContainer.new()
	box.anchor_left = 0.0
	box.anchor_right = 1.0
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = 70
	box.offset_right = -70
	box.offset_top = -250
	box.offset_bottom = -30
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var sub := _label(_subtitle(id, lvl), 22, col)
	box.add_child(sub)
	var title := _label(zone_name(id), 56, INK)
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	box.add_child(title)
	if tip != "":
		var t := _label("Consejo: " + tip, 21, Color("cfc4a8"))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(t)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 10
	box.add_child(spacer)
	_stage = _label("", 18, Color("b9ae92"))
	_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_stage)
	_bar_bg = ColorRect.new()
	_bar_bg.color = Color(1, 1, 1, 0.12)
	_bar_bg.custom_minimum_size.y = 8
	_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_bar_bg)
	_bar = ColorRect.new()
	_bar.color = GOLD
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bg.add_child(_bar)
	var beta := _label("BETA %s" % str(ProjectSettings.get_setting("application/config/version", "")), 18, GOLD)
	beta.name = "Beta"
	beta.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	beta.position = Vector2(-200, 18)
	beta.size = Vector2(180, 30)
	beta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(beta)
	set_progress(0.08, "Montando la zona")


static func _subtitle(id: String, lvl: String) -> String:
	var parts: Array = []
	if DB.routes.has(id):
		parts.append("Camino de %s a %s" % [zone_name(str(DB.routes[id]["from"])), zone_name(str(DB.routes[id]["to"]))])
	elif LEVEL_NAMES.has(lvl):
		parts.append(str(LEVEL_NAMES[lvl]))
	var un := int(DB.maps.get(id, {}).get("unlock", 0))
	if un > 1:
		parts.append("desde el nivel %d" % un)
	return "  ·  ".join(parts).to_upper()


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## v 0..1 y la fase que se ve sobre la barra («Preparando efectos»).
func set_progress(v: float, text: String) -> void:
	_stage_text = text
	if _bar and _bar_bg:
		_bar.size = Vector2(maxf(_bar_bg.size.x, 1140.0) * clampf(v, 0.0, 1.0), 8)
	if _stage:
		_stage.text = "%s…  %d %%" % [text, int(clampf(v, 0.0, 1.0) * 100.0)]


func _process(delta: float) -> void:
	_t += delta


## Marca de tinta roja (círculo a mano y una cruz) sobre el destino.
class _Mark extends Control:
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var ink := Color("b3261e")
		var r := 46.0 + sin(_t * 2.4) * 3.0
		draw_arc(Vector2.ZERO, r, 0.3, TAU + 0.1, 48, ink, 5.0, true)
		draw_arc(Vector2(2, 1), r - 5.0, 1.0, TAU - 0.4, 40, Color(ink, 0.55), 3.0, true)
		draw_line(Vector2(-12, -12), Vector2(12, 12), ink, 5.0, true)
		draw_line(Vector2(12, -12), Vector2(-12, 12), ink, 5.0, true)
