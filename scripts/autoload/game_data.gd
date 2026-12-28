extends Node
## Datos del juego (autoload "DB"). Todo el contenido vive en data/*.json
## para poder añadir objetos, recetas y recursos sin tocar código.

var items: Dictionary = {}
var recipes: Array = []
var resources: Dictionary = {}
var balance: Dictionary = {}
var structures: Dictionary = {}
var stations: Dictionary = {}
var creatures: Dictionary = {}
var maps: Dictionary = {}
var containers: Dictionary = {}
var world_map: Dictionary = {}
var routes: Dictionary = {}     # tramos de camino entre zonas (se recorren andando)
var levels: Dictionary = {}
var info: Dictionary = {}
var missions: Dictionary = {}   # misiones de los poblados (data/missions.json)
var market: Dictionary = {}        # gran mercado (data/market.json, Market)
var prison: Dictionary = {}     # Motín en el Penal (data/prison.json)
var calendar: Dictionary = {}      # eventos por fecha (data/calendar.json, Calendar)
var tutorial: Dictionary = {}      # tutorial guiado y consejos (data/tutorial.json)
var novedades: Dictionary = {}     # novedades de la beta (data/novedades.json)
var terrains: Dictionary = {}      # temas de suelo (data/terrains.json, Terrain)
var achievements: Dictionary = {}  # logros (data/achievements.json)
var skills: Dictionary = {}     # habilidades del superviviente (data/skills.json)
var events: Dictionary = {}     # encuentros en las zonas: supervivientes en apuros (data/events.json)
var scenes: Dictionary = {}        # escenas cortas (data/escenas.json)


func _init() -> void:
	reload()


func reload() -> void:
	items = _load_json("res://data/items.json", {})
	recipes = _load_json("res://data/recipes.json", [])
	resources = _load_json("res://data/resources.json", {})
	balance = _load_json("res://data/balance.json", {})
	structures = _load_json("res://data/structures.json", {})
	stations = _load_json("res://data/stations.json", {})
	creatures = _load_json("res://data/creatures.json", {})
	maps = _load_json("res://data/maps.json", {})
	containers = _load_json("res://data/containers.json", {})
	world_map = _load_json("res://data/world_map.json", {})
	routes = _load_json("res://data/routes.json", {})
	levels = _load_json("res://data/levels.json", {})
	info = _load_json("res://data/info.json", {})
	missions = _load_json("res://data/missions.json", {})
	events = _load_json("res://data/events.json", {})
	scenes = _load_json("res://data/escenas.json", {})
	scenes.erase("_doc")
	skills = _load_json("res://data/skills.json", {})
	achievements = _load_json("res://data/achievements.json", {})
	terrains = _load_json("res://data/terrains.json", {})
	novedades = _load_json("res://data/novedades.json", {})
	tutorial = _load_json("res://data/tutorial.json", {})
	calendar = _load_json("res://data/calendar.json", {})
	market = _load_json("res://data/market.json", {})
	prison = _load_json("res://data/prison.json", {})
	events.erase("_doc")
	missions.erase("_doc")


func _load_json(path: String, fallback: Variant) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("No se pudo abrir %s" % path)
		return fallback
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed == null or typeof(parsed) != typeof(fallback):
		push_error("JSON inválido en %s" % path)
		return fallback
	return parsed


func item(id: String) -> Dictionary:
	if items.has(id):
		return items[id]
	return {}


## Icono del objeto (assets/icons/items/<id>.svg) o null si no tiene.
var _icons: Dictionary = {}
func item_icon(id: String) -> Texture2D:
	if not _icons.has(id):
		# Primero el icono recortado de los diseños (PNG); si no, el dibujado (SVG)
		_icons[id] = null
		for ext in ["png", "svg"]:
			var path := "res://assets/icons/items/%s.%s" % [id, ext]
			if ResourceLoader.exists(path):
				_icons[id] = load(path)
				break
	return _icons[id]


## Icono de un montón concreto: un arma con accesorios lleva sus iconos pequeños abajo a la izquierda.
func stack_icon(it: Variant) -> Texture2D:
	if it == null:
		return null
	var id := str(it["id"])
	var mods: Dictionary = it.get("mods", {}) if it is Dictionary else {}
	if mods.is_empty():
		return item_icon(id)
	var keys: Array = mods.values()
	keys.sort()
	var key := "mods:%s:%s" % [id, ",".join(keys)]
	if _icons.has(key):
		return _icons[key]
	# icono renderizado del arma con sus accesorios montados (tools/item_render.tscn, «pistola__cargador+mira»)
	var slots_: Array = mods.keys()
	slots_.sort()
	var png := "res://assets/icons/items/mods/%s__%s.png" % [id, "+".join(slots_)]
	if ResourceLoader.exists(png):
		_icons[key] = load(png)
		return _icons[key]
	var base := item_icon(id)
	if base == null:
		return null
	var img: Image = base.get_image().duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var sz := int(w * 0.36)
	var x := int(w * 0.02)
	for m in keys:
		var t := item_icon(str(m))
		if t == null:
			continue
		var mi: Image = t.get_image().duplicate()
		if mi.is_compressed():
			mi.decompress()
		mi.convert(Image.FORMAT_RGBA8)
		mi.resize(sz, sz, Image.INTERPOLATE_BILINEAR)
		# chapa oscura detrás para que se lea sobre el arma
		for yy in sz:
			for xx in sz:
				var d := Vector2(xx - sz / 2.0, yy - sz / 2.0).length()
				if d < sz * 0.5:
					var px := Vector2i(x + xx, w - sz - int(w * 0.02) + yy)
					var bg := img.get_pixelv(px)
					img.set_pixelv(px, bg.blend(Color(0.08, 0.08, 0.07, 0.85)))
		img.blend_rect(mi, Rect2i(0, 0, sz, sz), Vector2i(x, w - sz - int(w * 0.02)))
		x += sz - int(sz * 0.12)
	_icons[key] = ImageTexture.create_from_image(img)
	return _icons[key]


func ui_icon(name_: String) -> Texture2D:
	var key := "ui:" + name_
	if not _icons.has(key):
		var path := "res://assets/icons/ui/%s.svg" % name_
		_icons[key] = load(path) if ResourceLoader.exists(path) else null
	return _icons[key]


## Nombre de una zona (maps.json) o de un pueblo.
func map_name(id: String) -> String:
	return str(maps.get(id, {}).get("name", id.capitalize()))


func item_name(id: String) -> String:
	return str(item(id).get("name", id))


func stack_size(id: String) -> int:
	return int(item(id).get("stack", 1))


func bal(key: String, fallback: Variant = 0) -> Variant:
	return balance.get(key, fallback)


func creature(id: String) -> Dictionary:
	if creatures.has(id):
		return creatures[id]
	return {}


## Recetas de una estación ("" = a mano), ordenadas por nivel.
func recipes_for(station: String) -> Array:
	var out: Array = []
	var all_ := bool(stations.get(station, {}).get("all", false))   # taller del patio del penal: lo de todos los bancos
	var skip: Array = stations.get(station, {}).get("skip", [])
	for r in recipes:
		var sid := str(r.get("station", ""))
		if sid == station:
			out.append(r)
		elif all_ and (sid == "" or (stations.has(sid) and not bool(stations[sid].get("trader", false)) and not stations[sid].has("farm") and not sid in skip)):
			out.append(r)
	out.sort_custom(func(a, b): return int(a.get("level", 0)) < int(b.get("level", 0)))
	return out


func station_name(id: String) -> String:
	return str(stations.get(id, {}).get("name", id))


# ------------------------------------------------------------ niveles

func max_level() -> int:
	return int(levels.get("max_level", 100))


## Experiencia para pasar del nivel L al L+1.
func xp_to_next(lv: int) -> int:
	var c: Dictionary = levels.get("curve", {})
	var v := float(c.get("base", 30)) + float(c.get("mult", 14)) * pow(float(maxi(lv - 1, 0)), float(c.get("exp", 1.85)))
	if (lv + 1) % 10 == 0:
		v *= float(c.get("round_bonus", 0.85))
	return maxi(5, int(round(v / 5.0)) * 5)


func xp_value(key: String, fallback: float = 0.0) -> float:
	return float(levels.get("xp", {}).get(key, fallback))


func recipe_unlock(r: Dictionary) -> int:
	return int(r.get("unlock", 1))


func station_unlock(id: String) -> int:
	return int(stations.get(id, {}).get("unlock", 1))


func tier_unlock(id: String, tier: int) -> int:
	return int(structure_tier(id, tier).get("unlock", 1))


func map_unlock(id: String) -> int:
	return int(maps.get(id, {}).get("unlock", 1))


## Nivel que pide subir una estación a "lv" (0 si nada).
func station_level_unlock(id: String, lv: int) -> int:
	return int(station_level(id, lv).get("unlock", 0))


## Lo que se desbloquea justo al llegar a ese nivel (nombres para enseñar).
func unlocks_at(lv: int) -> Array:
	var out: Array = []
	for id in maps:
		if map_unlock(id) == lv and lv > 1:
			out.append("Viaje: %s" % maps[id].get("name", id))
	for id in stations:
		if station_unlock(id) == lv:
			out.append(str(stations[id].get("name", id)))
	for id in structures:
		var tiers: Array = structures[id].get("tiers", [])
		for t in tiers.size():
			if int(tiers[t].get("unlock", 1)) == lv and lv > 1:
				out.append(str(tiers[t].get("name", id)))
	for r in recipes:
		if recipe_unlock(r) == lv and not out.has(item_name(str(r["result"]))):
			out.append(item_name(str(r["result"])))
	return out


## Próximo nivel en el que se desbloquea algo (o 0).
func next_unlock_level(lv: int) -> int:
	for l in range(lv + 1, max_level() + 1):
		if not unlocks_at(l).is_empty():
			return l
	return 0


func weight(id: String) -> float:
	return float(item(id).get("weight", 0.5))


func structure_tier(id: String, tier: int) -> Dictionary:
	var tiers: Array = structures.get(id, {}).get("tiers", [])
	if tier >= 0 and tier < tiers.size():
		return tiers[tier]
	return {}


## Fases de obra de una estación grande (vacío si se construye de una vez).
func station_phases(id: String) -> Array:
	return stations.get(id, {}).get("phases", [])


## Lo que cuesta colocarla: la primera fase si va por fases, si no el nivel 1.
func station_build_cost(id: String) -> Dictionary:
	var ph := station_phases(id)
	if not ph.is_empty():
		return ph[0].get("cost", {})
	return station_level(id, 1).get("cost", {})


func station_level(id: String, level: int) -> Dictionary:
	var levels: Array = stations.get(id, {}).get("levels", [])
	if level >= 1 and level <= levels.size():
		return levels[level - 1]
	return {}


func cost_text(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	for id in cost:
		parts.append("%s %d/%d" % [item_name(str(id)), GS.count(str(id)), int(cost[id])])
	return ", ".join(parts)


func recipe(id: String) -> Dictionary:
	for r in recipes:
		if str(r.get("id", "")) == id:
			return r
	return {}


## Coste de viajar entre dos lugares del mapa del mundo: {"food", "water"}.
## Tramo de camino que une dos zonas (en cualquier sentido), o "".
func route_between(a: String, b: String) -> String:
	for id in routes:
		var r: Dictionary = routes[id]
		if (r["from"] == a and r["to"] == b) or (r["from"] == b and r["to"] == a):
			return str(id)
	return ""


## Pieza del mapa en la que está una zona (1 al empezar).
func map_piece(id: String) -> int:
	return int(world_map.get(id, {}).get("piece", maps.get(id, {}).get("piece", 1)))


## Energía de viaje rápido entre dos zonas (según la distancia en el mapa).
func travel_energy_cost(from_id: String, to_id: String) -> int:
	if to_id == "penal" or from_id == "penal":   # el motín no gasta energía de viaje
		return 0
	var a: Array = world_map.get(from_id, {}).get("pos", [0.5, 0.5])
	var b: Array = world_map.get(to_id, {}).get("pos", [0.5, 0.5])
	var d := Vector2(float(a[0]), float(a[1])).distance_to(Vector2(float(b[0]), float(b[1])))
	return maxi(int(bal("travel_energy_min", 10)), roundi(d * float(bal("travel_energy_per_unit", 120)) * GS.skill_mult("travel_energy")))


func travel_cost(from_id: String, to_id: String) -> Dictionary:
	var a: Array = world_map.get(from_id, {}).get("pos", [0.5, 0.5])
	var b: Array = world_map.get(to_id, {}).get("pos", [0.5, 0.5])
	var d := Vector2(float(a[0]), float(a[1])).distance_to(Vector2(float(b[0]), float(b[1])))
	var mn := int(bal("travel_min_cost", 3))
	return {
		"food": maxi(mn, roundi(d * float(bal("travel_food_per_unit", 30)))),
		"water": maxi(mn, roundi(d * float(bal("travel_water_per_unit", 40)))),
	}
