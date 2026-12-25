extends Node3D
## Refugio: cuadrícula de construcción.
##  - Cimientos y estaciones/cofres ocupan una casilla ("i,j").
##  - Paredes y puertas van en los bordes de las casillas ("i,j,d"):
##      d = 0 → borde horizontal (a lo largo de X) en z = j * celda
##      d = 1 → borde vertical (a lo largo de Z) en x = i * celda
##    y necesitan un cimiento al menos a un lado.

signal drop_items(pos: Vector3, items: Array)
signal changed   # una pieza rota en un asalto: hay que guardar

const StructureScript := preload("res://scripts/world/structure.gd")
const StationScript := preload("res://scripts/world/station.gd")
const FOUNDATION_H := 0.12

## Estaciones quitadas del juego y lo que costaban (se devuelve al cargar una partida que las tenía).
const REMOVED := {"almacenamiento": {"tablon": 12, "madera": 10, "clavos": 8}}

var cell := 2.0
var half := 18.0
var foundations: Dictionary = {}   # "i,j" -> estructura
var edges: Dictionary = {}         # "i,j,d" -> estructura
var objects: Dictionary = {}       # "i,j" -> estación o cofre
var town := ""                     # defensas de un pueblo (mega horda): solo piezas y solo el jueves/viernes antes del asedio
var blocked: Dictionary = {}       # "i,j" -> true: casillas con casas, muralla o muebles del pueblo (data/build_masks.json)


func _init(p_half: float = 18.0) -> void:
	half = p_half
	cell = float(DB.bal("grid_cell", 2.0))


func _ready() -> void:
	if town == "":   # el pueblo no lleva la cerca de la zona del refugio
		add_child(Builder.base_border(half))


## Pueblo: casillas tapadas a partir de la máscara de construcción (celdas de 1 m) de tools/scatter_mask.tscn.
func load_town_mask(zone: String) -> void:
	blocked.clear()
	if not FileAccess.file_exists("res://data/build_masks.json"):
		return
	var all = JSON.parse_string(FileAccess.get_file_as_string("res://data/build_masks.json"))
	if not all is Dictionary or not all.has(zone):
		return
	var d: Dictionary = all[zone]
	var n := int(d["n"])
	var hf := float(d["half"])
	var bits := Marshalls.base64_to_raw(str(d["bits"])).decompress(int(d["size"]), FileAccess.COMPRESSION_DEFLATE)
	for j in n:
		for i in n:
			if bits[j * n + i] != 0:
				blocked[ckey(cell_of(Vector3(i - hf + 0.5, 0, j - hf + 0.5)))] = true


## ¿Se puede construir ahora en este pueblo? "" o el motivo.
func town_open() -> String:
	if town == "":
		return ""
	if town == "penal":
		var w := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
		return w.prison.build_open() if w and w.prison else "Aquí no se puede construir"
	if Calendar.siege_town() != town or Calendar.siege_phase() != "prep":
		return "Las defensas del pueblo se construyen el jueves y el viernes antes de la mega horda"
	return ""


# ------------------------------------------------------------- geometría

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / cell), floori(p.z / cell))


func cell_center(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * cell, 0.0, (c.y + 0.5) * cell)


static func ckey(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]


static func ekey(e: Vector3i) -> String:
	return "%d,%d,%d" % [e.x, e.y, e.z]


static func parse_key(k: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for p in k.split(","):
		out.append(int(p))
	return out


## Lado de una casilla → borde. 0 norte, 1 este, 2 sur, 3 oeste.
func edge_of(c: Vector2i, side: int) -> Vector3i:
	match posmod(side, 4):
		0: return Vector3i(c.x, c.y, 0)
		1: return Vector3i(c.x + 1, c.y, 1)
		2: return Vector3i(c.x, c.y + 1, 0)
		_: return Vector3i(c.x, c.y, 1)


func edge_center(e: Vector3i) -> Vector3:
	if e.z == 0:
		return Vector3((e.x + 0.5) * cell, 0.0, e.y * cell)
	return Vector3(e.x * cell, 0.0, (e.y + 0.5) * cell)


func edge_cells(e: Vector3i) -> Array:
	if e.z == 0:
		return [Vector2i(e.x, e.y - 1), Vector2i(e.x, e.y)]
	return [Vector2i(e.x - 1, e.y), Vector2i(e.x, e.y)]


## Lado de la casilla más cercano a un punto.
func nearest_side(c: Vector2i, p: Vector3) -> int:
	var best := 0
	var best_d := INF
	for s in 4:
		var d := edge_center(edge_of(c, s)).distance_to(Vector3(p.x, 0, p.z))
		if d < best_d:
			best_d = d
			best = s
	return best


func in_base(c: Vector2i) -> bool:
	return c.x * cell >= -half and (c.x + 1) * cell <= half and c.y * cell >= -half and (c.y + 1) * cell <= half


func has_foundation(c: Vector2i) -> bool:
	return foundations.has(ckey(c))


func floor_height(p: Vector3) -> float:
	return FOUNDATION_H if has_foundation(cell_of(p)) else 0.0


static func is_edge_piece(id: String) -> bool:
	var k := str(DB.structures.get(id, {}).get("kind", ""))
	return k == "wall" or k == "door" or k == "spikes"


static func place_cost(id: String) -> Dictionary:
	if DB.structures.has(id):
		return GS.structure_cost(DB.structure_tier(id, 0).get("cost", {}))
	return DB.station_build_cost(id)


static func piece_name(id: String) -> String:
	if DB.structures.has(id):
		return str(DB.structure_tier(id, 0).get("name", id))
	return DB.station_name(id)


# ------------------------------------------------------------ colocación

func _blocked_by_world(pos: Vector3, radius: float) -> bool:
	for r in get_tree().get_nodes_in_group("resource"):
		var rr := float(r.data.get("radius", 0.0))
		if rr > 0.0 and Vector2(r.global_position.x - pos.x, r.global_position.z - pos.z).length() < radius + rr:
			return true
	for o in get_tree().get_nodes_in_group("obstacle"):
		if Vector2(o.global_position.x - pos.x, o.global_position.z - pos.z).length() < radius + 1.0:
			return true
	return false


## Devuelve "" si se puede colocar o el motivo por el que no.
## Nivel que pide colocar esta pieza (0 si no hay bloqueo).
static func unlock_level(id: String) -> int:
	if DB.structures.has(id):
		return DB.tier_unlock(id, 0)
	return DB.station_unlock(id)


## `rot` = giro del objeto (pasos de 90º); `ignore` = el objeto que se está moviendo (no se estorba a sí mismo).
func check_place(id: String, c: Vector2i, side: int, player_pos: Vector3, rot := 0, ignore: Node3D = null) -> String:
	if town == "penal" and not id in DB.prison.get("build", []):
		return "En el penal solo se levantan defensas"
	if GS.level < unlock_level(id) and town != "penal":
		return "Se desbloquea en el nivel %d" % unlock_level(id)
	if not in_base(c):
		return "Fuera de la zona del refugio" if town == "" else "Fuera de la zona de defensas"
	if town != "":
		var why := town_open()
		if why != "":
			return why
		if not DB.structures.has(id):
			return "En el pueblo solo se construyen defensas"
		if blocked.has(ckey(c)) or (is_edge_piece(id) and blocked.has(ckey(cell_of(edge_center(edge_of(c, side)) + Vector3(0.01, 0, 0.01))))):
			return "Ahí no se puede construir"
	if is_edge_piece(id):
		var e := edge_of(c, side)
		if edges.has(ekey(e)):
			return "Ya hay algo en ese borde"
		var cells := edge_cells(e)
		var spikes := str(DB.structures.get(id, {}).get("kind", "")) == "spikes"   # la valla de pinchos va sobre la tierra
		if not spikes and not (has_foundation(cells[0]) or has_foundation(cells[1])):
			return "Necesita un cimiento al lado"
		if spikes and _blocked_by_world(edge_center(e), 0.9):
			return "Hay árboles o rocas en medio"
		var ec := edge_center(e)
		var along := Vector2(player_pos.x - ec.x, player_pos.z - ec.z)
		var lateral := absf(along.x) if e.z == 0 else absf(along.y)
		var across := absf(along.y) if e.z == 0 else absf(along.x)
		if lateral < cell / 2.0 + 0.3 and across < 0.6:
			return "Apártate un poco"
		# un mueble pegado a la pared no estorba; uno que la atravesaría, sí
		for oc in cells:
			var o: Node3D = objects.get(ckey(oc))
			if o != null and o != ignore and _crosses_edge(o.id, o.rot, e.z):
				return "%s atraviesa ese borde: gíralo o muévelo" % DB.station_name(o.id)
		return ""
	if DB.structures.has(id):
		# el suelo se puede poner debajo de los muebles (suben con él)
		if has_foundation(c):
			return "Ya hay un cimiento"
		if _blocked_by_world(cell_center(c), cell * 0.7):
			return "Hay árboles o rocas en medio"
		return ""
	if DB.stations.has(id):
		if objects.has(ckey(c)) and objects[ckey(c)] != ignore:
			return "Ya hay un objeto en esa casilla"
		if _blocked_by_world(cell_center(c), 0.8):
			return "Hay árboles o rocas en medio"
		for sd in 4:
			if edges.has(ekey(edge_of(c, sd))) and _crosses_edge(id, rot, edge_of(c, sd).z):
				return "Atravesaría una pared: gíralo"
		if Vector2(player_pos.x - cell_center(c).x, player_pos.z - cell_center(c).z).length() < 1.0:
			return "Apártate un poco"
		return ""
	return "Pieza desconocida"


## Medio tamaño en planta (x, z) de un objeto con su giro.
static func footprint_half(id: String, rot: int) -> Vector2:
	var sz: Vector3 = StationScript.SIZES.get(id, Vector3(1.4, 1.0, 1.0))
	return Vector2(sz.z, sz.x) / 2.0 if posmod(rot, 2) == 1 else Vector2(sz.x, sz.z) / 2.0


## ¿Un objeto en el centro de su casilla llega a cruzar un borde? (`edge_dir` 0: borde a lo largo de x, 1: a lo largo de z)
func _crosses_edge(id: String, rot: int, edge_dir: int) -> bool:
	var h := footprint_half(id, rot)
	var reach := h.y if edge_dir == 0 else h.x
	return reach > cell / 2.0 - 0.12


## Coloca pagando el coste. Devuelve la pieza o null.
func place(id: String, c: Vector2i, side: int, rot: int, player_pos: Vector3) -> Node3D:
	var why := check_place(id, c, side, player_pos, rot)
	if why != "":
		GS.message.emit(why)
		return null
	if not GS.build_pay(place_cost(id)):
		GS.message.emit("Faltan materiales")
		return null
	var n: Node3D
	if is_edge_piece(id):
		n = _spawn_structure(id, 0, ekey(edge_of(c, side)), rot if str(DB.structures[id]["kind"]) == "door" else 0)
	elif DB.structures.has(id):
		n = _spawn_structure(id, 0, ckey(c))
	else:
		n = _spawn_station(id, 1, ckey(c), rot, 1)
	if n.is_in_group("station") and not n.is_built():
		GS.message.emit("Obra empezada: %s (fase 1 de %d). Tócala para seguir." % [piece_name(id), n.phases().size()])
		GS.add_xp(int(DB.xp_value("build_phase", 10)))
	elif n.is_in_group("station"):
		GS.message.emit("Construido: %s" % piece_name(id))
		GS.add_xp(int(DB.xp_value("build_station", 20)))
	else:
		GS.message.emit("Construido: %s" % piece_name(id))
		GS.add_xp(int(DB.xp_value("build_piece", 2)))
		GS.stat_add("built")
	return n


## Pieza que ha puesto (y pagado) un amigo en tu refugio: sin coste; si ya no cabe, no se pone.
func place_remote(id: String, c: Vector2i, side: int, rot: int) -> Node3D:
	if not (DB.structures.has(id) or DB.stations.has(id)):
		return null
	if check_place(id, c, side, Vector3(99999, 0, 99999), rot) != "":
		return null
	var n: Node3D
	if is_edge_piece(id):
		n = _spawn_structure(id, 0, ekey(edge_of(c, side)), rot if str(DB.structures[id]["kind"]) == "door" else 0)
	elif DB.structures.has(id):
		n = _spawn_structure(id, 0, ckey(c))
	else:
		n = _spawn_station(id, 1, ckey(c), rot, 1)
	return n


func _spawn_structure(id: String, tier: int, key: String, flip := 0) -> Node3D:
	var s := StructureScript.new()
	s.flip = posmod(flip, 4)
	s.setup(id, tier, key)
	var k := parse_key(key)
	if k.size() == 3:
		var e := Vector3i(k[0], k[1], k[2])
		s.position = edge_center(e) + Vector3(0, FOUNDATION_H, 0)
		s.rotation_degrees.y = 0.0 if e.z == 0 else 90.0
		edges[key] = s
	else:
		s.position = cell_center(Vector2i(k[0], k[1]))
		foundations[key] = s
	add_child(s)
	_refresh_heights()
	return s


func _spawn_station(id: String, level: int, key: String, rot: int, stage := -1) -> Node3D:
	var s := StationScript.new()
	s.stage = stage if stage >= 0 else DB.station_phases(id).size()
	s.setup(id, level, key, rot)
	var k := parse_key(key)
	s.position = cell_center(Vector2i(k[0], k[1]))
	objects[key] = s
	add_child(s)
	_refresh_heights()
	return s


func _refresh_heights() -> void:
	for k in objects:
		var o: Node3D = objects[k]
		o.position.y = FOUNDATION_H if foundations.has(k) else 0.0


# ------------------------------------------------- mejorar y desmontar

## Lo que hay en la casilla/borde apuntado: pared o puerta, objeto, cimiento.
func target_at(c: Vector2i, side: int) -> Node3D:
	var ek := ekey(edge_of(c, side))
	if edges.has(ek):
		return edges[ek]
	if objects.has(ckey(c)):
		return objects[ckey(c)]
	if foundations.has(ckey(c)):
		return foundations[ckey(c)]
	return null


func upgrade_cost(n: Node3D) -> Dictionary:
	if n == null:
		return {}
	if n.is_in_group("structure"):
		if n.tier >= n.max_tier():
			return {}
		return GS.structure_cost(DB.structure_tier(n.id, n.tier + 1).get("cost", {}))
	if n.level >= n.max_level():
		return {}
	return DB.station_level(n.id, n.level + 1).get("cost", {})


func upgrade_name(n: Node3D) -> String:
	if n.is_in_group("structure"):
		return str(DB.structure_tier(n.id, n.tier + 1).get("name", ""))
	return "%s nivel %d" % [DB.station_name(n.id), n.level + 1]


func upgrade(n: Node3D) -> bool:
	var cost := upgrade_cost(n)
	if cost.is_empty():
		GS.message.emit("Ya está al máximo")
		return false
	if n.is_in_group("structure") and GS.level < DB.tier_unlock(n.id, n.tier + 1):
		GS.message.emit("Se desbloquea en el nivel %d" % DB.tier_unlock(n.id, n.tier + 1))
		return false
	if not GS.build_pay(cost):
		GS.message.emit("Faltan materiales")
		return false
	if n.is_in_group("structure"):
		n.set_tier(n.tier + 1)
		GS.stat_add("upgrade_%d" % n.tier)   # logro Constructor
	else:
		n.set_level(n.level + 1)
	GS.message.emit("Mejorado: %s" % n.display_name())
	GS.add_xp(int(DB.xp_value("upgrade_piece", 4)))
	return true


## Mejorar toda la casa: las piezas del nivel más bajo que aún se pueden mejorar.
func upgrade_all_list() -> Array:
	var low := 99
	for d in [foundations, edges]:
		for k in d:
			var n: Node3D = d[k]
			if is_instance_valid(n) and n.tier < n.max_tier():
				low = mini(low, n.tier)
	var out: Array = []
	for d in [foundations, edges]:
		for k in d:
			var n: Node3D = d[k]
			if is_instance_valid(n) and n.tier == low and n.tier < n.max_tier():
				out.append(n)
	return out


func upgrade_all_cost(list: Array) -> Dictionary:
	var total := {}
	for n in list:
		var c: Dictionary = upgrade_cost(n)
		for k in c:
			total[k] = int(total.get(k, 0)) + int(c[k])
	return total


## Qué falta para mejorarlo todo ("" si se puede).
func upgrade_all_check(list: Array) -> String:
	if list.is_empty():
		return "No hay nada que mejorar"
	for n in list:
		if GS.level < DB.tier_unlock(n.id, n.tier + 1):
			return "%s se desbloquea en el nivel %d" % [DB.structure_tier(n.id, n.tier + 1).get("name", ""), DB.tier_unlock(n.id, n.tier + 1)]
	if not GS.build_has(upgrade_all_cost(list)):
		return "Faltan materiales"
	return ""


func upgrade_all() -> bool:
	var list := upgrade_all_list()
	var why := upgrade_all_check(list)
	if why != "":
		GS.message.emit(why)
		return false
	GS.build_pay(upgrade_all_cost(list))
	var to := str(DB.structure_tier(list[0].id, list[0].tier + 1).get("name", "")).split(" de ")[-1]
	for n in list:
		n.set_tier(n.tier + 1)
	GS.message.emit("Casa mejorada a %s: %d piezas" % [to, list.size()])
	GS.add_xp(int(DB.xp_value("upgrade_piece", 4)) * list.size())
	return true


## Mover un banco, estación o mueble a otra casilla (con todo lo que tenga dentro y su trabajo en marcha).
func move_station(n: Node3D, c: Vector2i, rot: int, player_pos: Vector3) -> bool:
	var why := check_place(n.id, c, 0, player_pos, rot, n)
	if why != "":
		GS.message.emit(why)
		return false
	objects.erase(n.key)
	n.key = ckey(c)
	objects[n.key] = n
	n.position = cell_center(c)
	n.set_rot(rot)
	_refresh_heights()
	GS.message.emit("Movido: %s" % n.display_name())
	return true


func refund_of(n: Node3D) -> Dictionary:
	if n.is_in_group("station") and DB.stations.get(n.id, {}).has("item"):
		return {str(DB.stations[n.id]["item"]): 1}   # el mueble entero vuelve a la mochila
	var cost: Dictionary
	if n.is_in_group("structure"):
		cost = DB.structure_tier(n.id, n.tier).get("cost", {})
	elif not n.phases().is_empty():
		cost = {}
		for i in mini(n.stage, n.phases().size()):
			var pc: Dictionary = n.phases()[i].get("cost", {})
			for k in pc:
				cost[k] = int(cost.get(k, 0)) + int(pc[k])
	else:
		cost = DB.station_level(n.id, n.level).get("cost", {})
	var out := {}
	var f := float(DB.bal("demolish_refund", 0.5))
	for id in cost:
		var q := int(floor(int(cost[id]) * f))
		if q > 0:
			out[id] = q
	return out


func can_demolish(n: Node3D) -> String:
	if n == null:
		return "No hay nada que desmontar"
	if n.is_in_group("structure") and n.kind == "foundation":
		var c := cell_of(n.position)
		if objects.has(ckey(c)):
			return "Quita antes lo que hay encima"
		for s in 4:
			var e := edge_of(c, s)
			if edges.has(ekey(e)) and edges[ekey(e)].kind != "spikes":
				var cells := edge_cells(e)
				var other: Vector2i = cells[0] if cells[1] == c else cells[1]
				if not has_foundation(other):
					return "Quita antes las paredes que sujeta"
	return ""


func demolish(n: Node3D) -> bool:
	var why := can_demolish(n)
	if why != "":
		GS.message.emit(why)
		return false
	var refund := {} if GS.remote_apply else refund_of(n)   # lo desmontó otro de la sala: se lo llevó él
	var drops: Array = []
	for id in refund:
		var left := GS.add_item(str(id), int(refund[id]))
		if left > 0:
			drops.append(GS.make_item(str(id), left))
	if n.is_in_group("station"):
		for it in n.storage:
			if it != null:
				drops.append(it)
		objects.erase(n.key)
	elif n.kind == "foundation":
		foundations.erase(n.key)
	else:
		edges.erase(n.key)
	if not drops.is_empty():
		drop_items.emit(n.global_position, drops)
	GS.message.emit("Desmontado: %s" % n.display_name())
	n.queue_free()
	_refresh_heights()
	return true


# ------------------------------------------------------------ asaltos

## Rota en un asalto (paredes, puertas, pinchos): se quita sin devolver nada y quedan unos restos.
func destroy(n: Node3D) -> void:
	if n == null or not is_instance_valid(n) or n.is_queued_for_deletion():
		return
	if n.kind == "foundation":
		foundations.erase(n.key)
	else:
		edges.erase(n.key)
	var bits: Array = []
	for id in (n.tier_data().get("cost", {}) as Dictionary):   # entre los escombros queda algo del material
		var q := int(floor(float(n.tier_data()["cost"][id]) * float(DB.bal("raid_debris", 0.25))))
		if q > 0:
			bits.append(GS.make_item(str(id), q))
	if not bits.is_empty():
		drop_items.emit(n.global_position, bits)
	GS.message.emit("¡Han roto: %s!" % n.display_name())
	GS.trace("asalto: rota %s (%s)" % [n.display_name(), n.key])
	n.remove_from_group("structure")
	n.queue_free()
	_refresh_heights()
	changed.emit()


## Piezas con daños (las que hay que reparar).
func damaged_list() -> Array:
	var out: Array = []
	for d in [edges, foundations]:
		for k in d:
			var n: Node3D = d[k]
			if is_instance_valid(n) and not n.is_queued_for_deletion() and n.damaged():
				out.append(n)
	return out


## Reparar cuesta la mitad de lo que costó la pieza en proporción al daño (al menos 1 de cada).
func repair_cost(n: Node3D) -> Dictionary:
	if n == null or not n.is_in_group("structure") or not n.damaged():
		return {}
	var lost: float = 1.0 - n.hp / n.max_hp()
	var out := {}
	var cost: Dictionary = n.tier_data().get("cost", {})
	for id in cost:
		out[id] = maxi(1, int(ceil(float(cost[id]) * float(DB.bal("repair_part", 0.5)) * lost)))
	return out


func repair_all_cost(list: Array) -> Dictionary:
	var out := {}
	for n in list:
		var c := repair_cost(n)
		for id in c:
			out[id] = int(out.get(id, 0)) + int(c[id])
	return out


func repair(n: Node3D) -> bool:
	var cost := repair_cost(n)
	if cost.is_empty():
		GS.message.emit("No tiene daños")
		return false
	if not GS.build_pay(cost):
		GS.message.emit("Faltan materiales")
		return false
	n.repair()
	GS.message.emit("Reparado: %s" % n.display_name())
	return true


func repair_all() -> bool:
	var list := damaged_list()
	if list.is_empty():
		GS.message.emit("No hay nada que reparar")
		return false
	if not GS.build_pay(repair_all_cost(list)):
		GS.message.emit("Faltan materiales")
		return false
	for n in list:
		n.repair()
	GS.message.emit("Reparadas %d piezas" % list.size())
	return true


# ----------------------------------------------------------------- guardado

func to_list() -> Array:
	var out: Array = []
	for d in [foundations, edges, objects]:
		for k in d:
			var n = d[k]
			if is_instance_valid(n) and not n.is_queued_for_deletion():
				var entry: Dictionary = n.to_dict()
				entry["type"] = "station" if n.is_in_group("station") else "structure"
				out.append(entry)
	return out


## Quita todas las piezas (refugio de un amigo que ha cambiado: se vuelve a montar con su foto nueva).
func clear_all() -> void:
	for d in [foundations, edges, objects]:
		for k in d:
			if is_instance_valid(d[k]):
				d[k].queue_free()
		d.clear()
	_refresh_heights()


func load_list(list: Array) -> void:
	for e in list:
		var id := str(e.get("id", ""))
		var key := str(e.get("key", ""))
		if str(e.get("type", "")) == "station" and REMOVED.has(id):
			# estación que ya no existe: sus materiales vuelven a la mochila (y desaparece al guardar)
			for k in REMOVED[id]:
				if not GS.remote_apply:
					GS.add_item(str(k), int(REMOVED[id][k]))
			GS.message.emit("El taller de almacenamiento ahora es el banco de trabajo: te devuelvo sus materiales")
			continue
		if str(e.get("type", "")) == "station" and DB.stations.has(id):
			var s := _spawn_station(id, int(e.get("level", 1)), key, int(e.get("rot", 0)), int(e.get("stage", DB.station_phases(id).size())))
			s.water = float(e.get("water", 0.0))
			s.water_t = float(e.get("water_t", GS.now()))
			s.plots = e.get("plots", [])
			s._refresh_plants()
			s.hired_until = float(e.get("hired_until", 0.0))
			s.hired_from = str(e.get("hired_from", ""))
			if s.is_watch() and s.guard == null and s.hired():
				s._place_guard()
			s.stock = float(e.get("stock", 0.0))
			s.stock_t = float(e.get("stock_t", GS.now()))
			s.fuel = float(e.get("fuel", 0.0))
			s.coal = float(e.get("coal", 0.0))
			var job: Dictionary = e.get("job", {})
			if not job.is_empty():
				s.job = {"recipe": str(job["recipe"]), "end": float(job["end"]), "time": float(job.get("time", DB.recipe(str(job["recipe"])).get("time", 1))), "count": int(job.get("count", 1))}
			var st: Array = e.get("storage", [])
			for i in mini(st.size(), s.storage.size()):
				var it = st[i]
				if it != null and DB.items.has(str(it.get("id", ""))):
					it["qty"] = int(it["qty"])
					if it.has("dur"):
						it["dur"] = int(it["dur"])
					s.storage[i] = it
		elif DB.structures.has(id):
			var tiers: Array = DB.structures[id]["tiers"]
			var n := _spawn_structure(id, clampi(int(e.get("tier", 0)), 0, tiers.size() - 1), key, int(e.get("flip", 0)))
			if e.has("hp"):
				n.hp = clampf(float(e["hp"]), 1.0, n.max_hp())
			if bool(e.get("open", false)):
				n.interact(null)
