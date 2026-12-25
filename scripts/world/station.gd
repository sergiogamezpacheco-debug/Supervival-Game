extends StaticBody3D
## Estación de trabajo o cofre (data/stations.json).
## Las estaciones fabrican de una en una y con tiempo real: siguen trabajando
## aunque cierres el juego. El cofre guarda objetos.

const SIZES := {
	"provisiones": Vector3(2.6, 1.6, 1.6),
	"taller_motin": Vector3(2.7, 1.1, 1.2),
	"mercado_atalaya": Vector3(2.6, 1.6, 1.6),
	"mercado_villamuralla": Vector3(2.6, 1.6, 1.6),
	"puesto_jugador": Vector3(2.6, 1.6, 1.6),
	"banco_trabajo": Vector3(1.7, 1.0, 0.9),
	"carpinteria": Vector3(1.8, 1.0, 0.8),
	"cantero": Vector3(1.6, 1.0, 1.0),
	"hoguera": Vector3(1.2, 0.5, 1.2),
	"horno": Vector3(1.4, 1.4, 1.2),
	"aserradero": Vector3(1.7, 1.2, 0.9),
	"fundicion": Vector3(1.4, 2.0, 1.3),
	"mesa_costura": Vector3(1.4, 1.0, 0.8),
	"cofre": Vector3(1.2, 0.8, 0.7),
	"puesto_mercader": Vector3(2.6, 1.1, 1.0),
	"puesto_armero": Vector3(2.6, 1.1, 1.0),
	"armero_villamuralla": Vector3(2.6, 1.1, 1.0),
	"botica_villamuralla": Vector3(2.6, 1.1, 1.0),
	"caja_suministros": Vector3(1.0, 0.8, 0.8),
	"baul_madera": Vector3(1.3, 0.95, 0.8),
	"cofre_reforzado": Vector3(1.4, 1.0, 0.85),
	"estanteria_madera": Vector3(1.4, 2.1, 0.55),
	"estanteria_taller": Vector3(1.5, 1.7, 0.6),
	"estanteria_industrial": Vector3(1.5, 2.0, 0.6),
	"armario_madera": Vector3(1.2, 2.0, 0.65),
	"armario_metal": Vector3(1.2, 1.95, 0.55),
	"armario_reforzado": Vector3(1.4, 2.0, 0.75),
	"gimnasio": Vector3(2.2, 1.9, 1.0),
	"banco_armas": Vector3(1.8, 1.0, 0.9),
	"recolector_agua": Vector3(1.1, 1.4, 1.1),
	"secadero": Vector3(1.8, 1.7, 0.6),
	"huerto": Vector3(1.8, 0.4, 1.2),
	"pozo": Vector3(1.4, 1.9, 1.4),
	"gallinero": Vector3(2.2, 1.7, 1.6),
	"colmena": Vector3(0.7, 1.0, 0.7),
	"compostadora": Vector3(1.3, 1.0, 1.3),
	"mesa_medica": Vector3(1.6, 1.0, 0.9),
	"generador": Vector3(1.2, 1.0, 0.8),
	"recicladora": Vector3(1.6, 1.8, 1.4),
	"cocina": Vector3(1.3, 1.2, 0.8),
	"destileria": Vector3(1.5, 1.7, 1.0),
	"mesa_quimica": Vector3(1.6, 1.1, 0.9),
	"banco_electronica": Vector3(1.7, 1.2, 0.9),
	"puesto_vigia": Vector3(1.8, 5.45, 1.8),
	"torreta_casera": Vector3(1.6, 3.4, 1.6),
	"caravana": Vector3(3.6, 2.6, 2.0),
}

var id := ""
var level := 1
var key := ""
var remote_owner := ""   # refugio de otro de la sala: uid del dueño ("" = tuyo)
var remote_mode := "si"   # almacenamiento ajeno: "no" | "mirar" | "si" (lo fija el anfitrión)
var rot := 0                 # giro en pasos de 90º
var job: Dictionary = {}     # {"recipe": id, "end": unix}
var storage: Array = []      # solo cofres
var stage := 0               # fases de obra hechas (estaciones grandes); completa si == phases().size()
var water := 0.0             # recolector de agua: litros guardados…
var water_t := 0.0           # …hasta este momento (unix)
var fuel := 0.0              # generador: segundos de energía; cocina y destilería: segundos de fuego
var plots: Array = []        # huerto: huecos [{seed, start, end, fed}] o null
var hired_until := 0.0       # puesto de vigía: vigía contratado hasta esta hora (unix)…
var hired_from := ""         # …en este pueblo
var stock := 0.0             # granja (gallinero, colmena): lo producido sin recoger…
var stock_t := 0.0           # …puesto al día hasta este momento (unix)
var coal := 0.0              # parte del fuego que viene de un combustible rápido (carbón en la hoguera): cocina antes
var _visual: Node3D
var guard: Node3D = null     # puesto de vigía (Npc con ballesta) o torreta casera (Turret); gasta `fuel` = munición


func setup(p_id: String, p_level: int, p_key: String, p_rot: int) -> void:
	id = p_id
	level = p_level
	key = p_key
	rot = p_rot
	add_to_group("interactable")
	add_to_group("station")
	water_t = GS.now()
	stock_t = GS.now()
	var shape := CollisionShape3D.new()
	shape.name = "Forma"
	var b := BoxShape3D.new()
	b.size = SIZES.get(id, Vector3(1.4, 1.0, 1.0))
	shape.shape = b
	shape.position.y = b.size.y / 2.0
	shape.rotation_degrees.y = rot * 90.0
	add_child(shape)
	_resize_storage()
	_rebuild()


## Puesto de vigía: una torre con un vigía que dispara con ballesta a lo que se acerque (gasta virotes).
func is_watch() -> bool:
	return DB.stations.get(id, {}).has("watch")


func watch_stat(key: String, fallback: float) -> float:
	var v: Variant = DB.stations.get(id, {}).get("watch", {}).get(key, fallback)
	if v is Array:
		return float((v as Array)[clampi(level - 1, 0, (v as Array).size() - 1)])
	return float(v)


## Almacenaje: cofre, baúles, estanterías y armarios (los que tienen "storage" en stations.json).
func is_chest() -> bool:
	return DB.station_level(id, 1).has("storage")


## Puesto de un comerciante (La Atalaya): las "recetas" son cambios al momento.
## Caravana: las ofertas raras cambian cada día (GS.caravan_offers).
func offer_today(r: Dictionary) -> bool:
	return not r.has("offer") or str(r["offer"]) in GS.caravan_offers(-1, id)


## Taller del patio del penal ("all" en stations.json): hace las recetas de todos los bancos y al momento.
func is_workshop() -> bool:
	return bool(DB.stations.get(id, {}).get("all", false))


func is_trader() -> bool:
	return bool(DB.stations.get(id, {}).get("trader", false))


func town() -> String:
	return str(DB.stations.get(id, {}).get("town", ""))


func is_gym() -> bool:
	return id == "gimnasio"


func is_collector() -> bool:
	return id == "recolector_agua" or bool(DB.stations.get(id, {}).get("water", false))


func is_generator() -> bool:
	return id == "generador"


## Cocina y destilería: tienen su propio fuego (leña, carbón o combustible).
func burns() -> bool:
	return bool(DB.stations.get(id, {}).get("burns", false))


# ----------------------------------------------------------- obra por fases

func phases() -> Array:
	return DB.station_phases(id)


func is_built() -> bool:
	return stage >= phases().size()


func next_phase() -> Dictionary:
	if is_built():
		return {}
	return phases()[stage]


## Paga la siguiente fase de la obra. Devuelve "" o el motivo.
func add_phase() -> String:
	if is_built():
		return "Ya está terminada"
	if not GS.build_pay(next_phase().get("cost", {})):
		return "Faltan materiales"
	stage += 1
	_rebuild()
	SFX.play("fabricar")
	GS.add_xp(int(DB.xp_value("build_phase", 10)))
	if is_built():
		GS.message.emit("¡%s terminado!" % DB.station_name(id))
		GS.add_xp(int(DB.xp_value("build_station", 20)))
	else:
		GS.message.emit("Fase %d de %d hecha" % [stage, phases().size()])
	return ""


# ------------------------------------------------- granja: gallinero, colmena

## Produce sola con el tiempo real ("farm" en stations.json): una unidad cada `every` segundos hasta `max`;
## si la estación tiene tabla "fuel", cada unidad gasta una ración de comida (station.fuel).
func is_farm() -> bool:
	return DB.stations.get(id, {}).has("farm")


func farm() -> Dictionary:
	return DB.stations.get(id, {}).get("farm", {})


func feeds() -> bool:
	return is_farm() and DB.stations[id].has("fuel")


func farm_max() -> float:
	return float(farm().get("max", 10))


## Segundos por unidad (la colmena va más deprisa con un huerto en el refugio).
func farm_every() -> float:
	var e := float(farm().get("every", 1800))
	var w := str(farm().get("faster_with", ""))
	if w != "" and _has_station(w):
		e *= float(farm().get("faster_mult", 0.6))
	return e


## Pone al día lo producido. Sin comida o lleno no se acumula tiempo.
func farm_update() -> void:
	var now := GS.now()
	if not is_farm() or not is_built():
		stock_t = now
		return
	var every := farm_every()
	var n := floorf(maxf(now - stock_t, 0.0) / every)
	var room := maxf(farm_max() - stock, 0.0)
	var cap := room
	if feeds():
		cap = minf(cap, floorf(fuel))
	if n >= cap:
		n = cap
		stock_t = now
	else:
		stock_t += n * every
	if n > 0.0:
		stock += n
		if feeds():
			fuel -= n


## Segundos que faltan para la siguiente unidad (-1 si está parada: llena o sin comida).
func farm_next() -> float:
	farm_update()
	if stock >= farm_max() or (feeds() and fuel < 1.0):
		return -1.0
	return maxf(farm_every() - (GS.now() - stock_t), 0.0)


## Recoge lo producido. Devuelve "" o el motivo.
func harvest() -> String:
	farm_update()
	var n := int(stock)
	if n <= 0:
		return "Todavía no hay nada que recoger"
	var make: Dictionary = farm().get("make", {})
	for k in make:
		var q := int(make[k]) * n
		var left := GS.add_item(str(k), q)
		if left > 0:
			GS.message.emit("Inventario lleno")
			n -= ceili(float(left) / maxf(float(make[k]), 1.0))
		GS.message.emit("+%d %s" % [q - left, DB.item_name(str(k))])
	if n <= 0:
		return ""
	var bonus: Dictionary = farm().get("bonus", {})
	for k in bonus:
		var x := float(bonus[k]) * n
		var q := int(x) + (1 if randf() < x - floorf(x) else 0)
		if q > 0:
			GS.add_item(str(k), q)
			GS.message.emit("+%d %s" % [q, DB.item_name(str(k))])
	stock -= n
	GS.stat_add("harvests", n)
	var sting := float(farm().get("sting", 0))
	if sting > 0.0 and GS.count("antorcha") <= 0:
		GS.damage(sting)
		GS.message.emit("¡Te pican las abejas! Con una antorcha en la mochila las calmas con humo")
	GS.add_xp(n * int(DB.xp_value("harvest", 2)))
	SFX.play("recoger")
	return ""


# -------------------------------------------------------- recolector de agua

func water_now() -> float:
	var lv := DB.station_level(id, level)
	var cap := float(lv.get("capacity", 100))
	var mult: float = float(DB.bal("collector_rain_mult", 4.0)) if GS.raining() and not DB.stations[id].get("no_rain", false) else 1.0
	var dt := maxf(GS.now() - water_t, 0.0)
	return minf(cap, water + float(lv.get("rate", 20)) * mult * dt / 3600.0)


func water_capacity() -> float:
	return float(DB.station_level(id, level).get("capacity", 100))


## Llena botellas vacías con el agua guardada (agua sucia). Devuelve "" o el motivo.
func fill_bottles(n: int) -> String:
	var per := float(DB.bal("bottle_water", 10))
	water = water_now()
	water_t = GS.now()
	n = mini(n, mini(GS.count("botella_vacia"), int(water / per)))
	if GS.count("botella_vacia") <= 0:
		return "No tienes botellas vacías"
	if n <= 0:
		return "No hay agua suficiente"
	GS.remove_item("botella_vacia", n)
	var left := GS.add_item("agua_sucia", n)
	if left > 0:
		GS.add_item("botella_vacia", left)
	water -= per * float(n - left)
	GS.message.emit("+%d %s" % [n - left, DB.item_name("agua_sucia")])
	return "" if left == 0 else "Inventario lleno"


## Bebe lo que haga falta (y haya). Devuelve lo bebido.
func drink() -> float:
	water = water_now()
	water_t = GS.now()
	var take := minf(water, 100.0 - GS.water)
	if take < 1.0:
		GS.message.emit("No hay agua" if water < 1.0 else "No tienes sed")
		return 0.0
	water -= take
	GS.drink(take)
	GS.message.emit("Has bebido agua (%d)" % roundi(take))
	return take


# ---------------------------------------------------------------- generador

## Qué se puede echar y cuántos segundos de energía o de fuego da cada unidad.
func fuel_table() -> Dictionary:
	if is_watch():
		return DB.stations[id].get("ammo", {"virote": 1})
	if DB.stations.get(id, {}).has("fuel"):   # la hoguera lleva su propia tabla (troncos, leña, carbón)
		return DB.stations[id]["fuel"]
	if burns():
		return DB.bal("stove_fuel", {"madera": 60, "carbon": 180})
	return DB.bal("generator_fuel", {"carbon": 300, "madera": 90})


func fuel_max() -> float:
	if is_watch():
		return float(DB.stations[id].get("ammo_max", 40))
	if DB.stations.get(id, {}).has("fuel_max"):
		return float(DB.stations[id]["fuel_max"])
	return float(DB.bal("stove_max", 1800)) if burns() else float(DB.bal("generator_max", 3600))


## Echa combustible (troncos, carbón o bidón) al generador o al fuego de la estación.
func add_fuel(item_id: String) -> String:
	if is_farm():
		farm_update()
	var per := fuel_table()
	if not per.has(item_id):
		return "Eso no sirve de munición" if is_watch() else ("No se lo comen" if is_farm() else "Eso no sirve de combustible")
	if fuel >= fuel_max():
		if is_watch():
			return "El vigía ya tiene todos los virotes que le caben"
		if is_farm():
			return "El comedero está lleno"
		return "El depósito está lleno" if not burns() else "El fuego ya está al máximo"
	if not GS.remove_item(item_id, 1):
		return "No tienes %s" % DB.item_name(item_id)
	fuel = minf(fuel + float(per[item_id]), fuel_max())
	if _speeds().has(item_id):
		coal = minf(coal + float(per[item_id]), fuel)
	return ""


func _speeds() -> Dictionary:
	return DB.stations.get(id, {}).get("fuel_speed", {})


## Lo que tarda de verdad: con el fuego de carbón la hoguera cocina más rápido (con troncos, igual).
func cook_time(r: Dictionary, count := 1) -> float:
	var t := recipe_time(r) * count
	if burns() and not _speeds().is_empty() and coal >= t - 0.001:
		return t * float(_speeds().values().min())
	return t


## Generador terminado del refugio (o null).
func _generator() -> Node3D:
	for s in get_tree().get_nodes_in_group("station"):
		if s.id == "generador" and s.is_built():
			return s
	return null


func needs_power() -> bool:
	return bool(DB.stations.get(id, {}).get("power", false))


func _has_station(sid: String) -> bool:
	for s in get_tree().get_nodes_in_group("station"):
		if s.id == sid and s.is_built():
			return true
	return false


## Tiempo real que tardará una receta aquí (el huerto va más rápido con agua).
func recipe_time(r: Dictionary) -> float:
	if is_workshop():
		return 0.0
	var t := float(r.get("time", 5)) * GS.skill_mult("craft_time")
	if id == "huerto" and (_has_station("recolector_agua") or _has_station("pozo")):
		t *= float(DB.bal("garden_water_mult", 0.5))
	return t


func display_name() -> String:
	var n := DB.station_name(id)
	if max_level() > 1:
		n += " (Nv %d)" % level
	return n


func max_level() -> int:
	return (DB.stations[id]["levels"] as Array).size()


## Mejorar la estación al nivel siguiente desde su propia ventana (pestaña MEJORAR). "" si se ha podido.
func upgrade() -> String:
	if not is_built() or level >= max_level():
		return "Ya está al máximo"
	var nxt := DB.station_level(id, level + 1)
	var need := DB.station_level_unlock(id, level + 1)
	if GS.level < need:
		return "Se desbloquea en el nivel %d" % need
	if not GS.build_pay(nxt.get("cost", {})):
		return "Faltan materiales"
	set_level(level + 1)
	GS.add_xp(int(DB.xp_value("upgrade_piece", 4)))
	GS.message.emit("Mejorado: %s nivel %d" % [DB.station_name(id), level])
	return ""


## Lo que se desbloquea al pasar al nivel "lv" (nombres de lo que se podrá fabricar).
func unlocks_at(lv: int) -> Array:
	var out: Array = []
	for r in DB.recipes_for(id):
		if int(r.get("level", 1)) == lv:
			out.append(DB.item_name(str(r["result"])))
	return out


func set_level(l: int) -> void:
	level = l
	_resize_storage()
	_rebuild()


func _resize_storage() -> void:
	if not is_chest():
		return
	var n := int(DB.station_level(id, level).get("storage", 12))
	while storage.size() < n:
		storage.append(null)


## Girar al moverlo en el modo construir.
func set_rot(r: int) -> void:
	rot = posmod(r, 4)
	var shape := get_node_or_null("Forma")
	if shape:
		shape.rotation_degrees.y = rot * 90.0
	_rebuild()


func _rebuild() -> void:
	if _visual:
		_visual.queue_free()
	_visual = Builder.station_mesh(id, level)
	if not is_built():
		_visual = StationModels.under_construction(_visual, stage, phases().size(), SIZES.get(id, Vector3(1.4, 1.0, 1.0)))
	_visual = Builder.merge(_visual)
	_visual.rotation_degrees.y = rot * 90.0
	add_child(_visual)
	if is_watch():
		_place_guard()


## El vigía arriba de la torre (vuelve con toda su vida al cargar la zona o al mejorarla).
func _place_guard() -> void:
	if guard and is_instance_valid(guard):
		guard.queue_free()
	guard = null
	if not is_built():
		return
	if DB.stations[id]["watch"].get("turret", false):
		var t := Turret.new()
		t.ammo_src = self
		t.reach = watch_stat("range", 13.0)
		t.hp = watch_stat("hp", 200.0)
		t.damage = watch_stat("damage", 30.0)
		t.interval = watch_stat("interval", 1.1)
		t.head = _visual.find_child("Cabeza", true, false) as Node3D
		t.died.connect(func(_n): GS.message.emit("¡Han destrozado tu torreta! Volverá a funcionar cuando vuelvas al refugio"))
		add_child(t)
		guard = t
		return
	if not hired():
		return   # la torre se construye vacía: el vigía se contrata en un pueblo aliado
	guard = Npc.new("vigia")
	var g: Npc = guard
	g.weapon = "ballesta"
	g.ammo_src = self
	g.reach = watch_stat("range", 18.0)
	g.hp = watch_stat("hp", 140.0)
	g.position = Vector3(0, watch_stat("height", 3.1), 0)
	g.died.connect(func(_n): GS.message.emit("¡Han abatido a tu vigía! Volverá a su puesto cuando vuelvas al refugio"))
	add_child(g)

# ------------------------------------------------- huerto: huecos con semillas

## Huecos del huerto ("plots" en stations.json; con más nivel, "plots" del nivel).
func plot_count() -> int:
	var lv: Dictionary = DB.station_level(id, level)
	return int(lv.get("plots", DB.stations.get(id, {}).get("plots", 0)))


func has_plots() -> bool:
	return plot_count() > 0


func _fit_plots() -> void:
	while plots.size() < plot_count():
		plots.append(null)


func free_plot() -> int:
	_fit_plots()
	for k in plot_count():
		if plots[k] == null:
			return k
	return -1


## Planta una semilla en el primer hueco libre. "" o el motivo.
func plant(seed: String) -> String:
	if not is_built():
		return "Termina antes la obra"
	var sd: Dictionary = DB.item(seed).get("seed", {})
	if sd.is_empty():
		return "Eso no se planta"
	var k := free_plot()
	if k < 0:
		return "No quedan huecos libres: recoge lo que esté listo"
	if GS.count(seed) <= 0:
		return "No tienes %s" % DB.item_name(seed).to_lower()
	GS.remove_item(seed, 1)
	var t := float(sd.get("time", 600)) * GS.skill_mult("craft_time")
	plots[k] = {"seed": seed, "start": GS.now(), "end": GS.now() + t}
	SFX.play("recoger")
	GS.message.emit("Plantado en el hueco %d: %s" % [k + 1, DB.item_name(str(sd["grows"])).to_lower()])
	_refresh_plants()
	return ""


func plot_progress(k: int) -> float:
	var p = plots[k] if k < plots.size() else null
	if p == null:
		return 0.0
	return clampf((GS.now() - float(p["start"])) / maxf(float(p["end"]) - float(p["start"]), 1.0), 0.0, 1.0)


func plot_ready(k: int) -> bool:
	return k < plots.size() and plots[k] != null and GS.now() >= float(plots[k]["end"])


## Abona un hueco que está creciendo: compost (−25 %) o humus (−50 %) de lo que le queda. Una vez por siembra.
func fertilize(k: int) -> String:
	var p = plots[k] if k < plots.size() else null
	if p == null or plot_ready(k):
		return "Ahí no hay nada creciendo"
	if bool(p.get("fed", false)):
		return "Ese hueco ya está abonado"
	var best := ""
	for f in ["humus", "compost"]:
		if GS.count(f) > 0:
			best = f
			break
	if best == "":
		return "No tienes compost ni humus"
	GS.remove_item(best, 1)
	var left := float(p["end"]) - GS.now()
	p["end"] = GS.now() + left * float(DB.item(best).get("fertilizer", 0.75))
	p["fed"] = true
	GS.message.emit("Hueco %d abonado con %s" % [k + 1, DB.item_name(best).to_lower()])
	return ""


## Recoge un hueco maduro: la cosecha y, a veces, semillas para volver a plantar.
func harvest_plot(k: int) -> String:
	if not plot_ready(k):
		return "Aún no está listo"
	var seed := str(plots[k]["seed"])
	var sd: Dictionary = DB.item(seed)["seed"]
	var q: Array = sd.get("qty", [3, 3])
	var n := randi_range(int(q[0]), int(q[1]))
	var left := GS.add_item(str(sd["grows"]), n)
	if left == n:
		return "Inventario lleno"
	GS.message.emit("+%d %s" % [n - left, DB.item_name(str(sd["grows"]))])
	if randf() < float(sd.get("seed_back", 0.6)):
		GS.add_item(seed, 1)
		GS.message.emit("+1 %s" % DB.item_name(seed))
	GS.add_xp(int(float(sd.get("time", 600)) / 120.0))
	GS.stat_add("harvests")
	plots[k] = null
	SFX.play("recoger")
	_refresh_plants()
	return ""


var _plants_sig := ""


## Lo plantado se ve en el cajón: brotes que crecen y, maduros, con su fruto.
func _refresh_plants() -> void:
	if not has_plots() or _visual == null:
		return
	_fit_plots()
	var sig := ""
	for k in plots.size():
		var p = plots[k]
		sig += "-" if p == null else "%s%d" % [p["seed"], int(plot_progress(k) * 4.0)]
	if sig == _plants_sig:
		return
	_plants_sig = sig
	var old := get_node_or_null("Plantas")
	if old:
		old.free()
	var root := Node3D.new()
	root.name = "Plantas"
	add_child(root)
	var n := plot_count()
	var cols := 2 if n <= 4 else 3
	var rows := ceili(float(n) / cols)
	var sz: Vector3 = SIZES.get(id, Vector3(1.8, 0.4, 1.2))
	for k in n:
		var p = plots[k] if k < plots.size() else null
		if p == null:
			continue
		var c := Vector3((float(k % cols) + 0.5) / cols - 0.5, 0, (float(k / cols) + 0.5) / rows - 0.5) * Vector3(sz.x * 0.8, 0, sz.z * 0.8)
		c.y = sz.y + 0.01
		var g := plot_progress(k)
		var crop := str(DB.item(str(p["seed"])).get("seed", {}).get("grows", ""))
		var h := lerpf(0.06, 0.32, g)
		for a in 4:
			var leaf := Builder.part(Builder.cyl(0.0, 0.04, h), Color("4f8a2e").lerp(Color("6aa536"), g), c + Vector3(cos(a * 1.6) * 0.05, h / 2.0, sin(a * 1.6) * 0.05))
			leaf.rotation = Vector3(sin(a * 1.6) * 0.35, 0, cos(a * 1.6) * 0.35)
			root.add_child(leaf)
		if g >= 1.0:
			var col: Color = {"baya": Color("6b2a8a"), "cebolla": Color("e9dfc8"), "zanahoria": Color("e8742a"), "tomate": Color("d6352a")}.get(crop, Color.RED)
			for b in 3:
				var off := Vector3(cos(b * 2.1) * 0.08, 0.05 if crop in ["cebolla", "zanahoria"] else h * 0.7, sin(b * 2.1) * 0.08)
				root.add_child(Builder.part(Builder.sphere(0.035 if crop == "baya" else 0.055), col, c + off))


# ------------------------------------------------- vigía contratado

## Datos de contratación ("hire" en stations.json): horas, confianza, precio y moneda de cada pueblo.
func hire_info() -> Dictionary:
	return DB.stations.get(id, {}).get("hire", {})


func hired() -> bool:
	return hire_info().is_empty() or GS.now() < hired_until


## Por qué no se puede contratar en ese pueblo ("" si se puede).
func hire_block(town: String) -> String:
	var h := hire_info()
	if not is_built():
		return "Termina primero la torre"
	if GS.trust_of(town) < int(h.get("trust", 50)):
		return "Necesitas %d de confianza con %s (tienes %d)" % [int(h.get("trust", 50)), DB.map_name(town), GS.trust_of(town)]
	if hired() and hired_from != "" and hired_from != town:
		return "Ya tienes contratado al vigía de %s" % DB.map_name(hired_from)
	var coin := str(h["towns"][town])
	if GS.count(coin) < int(h.get("price", 50)):
		return "Faltan monedas: %d %s" % [int(h.get("price", 50)), DB.item_name(coin)]
	return ""


## Contrata (o alarga) el vigía por `hours` horas reales pagando en la moneda del pueblo.
func hire(town: String) -> String:
	var why := hire_block(town)
	if why != "":
		return why
	var h := hire_info()
	GS.remove_item(str(h["towns"][town]), int(h.get("price", 50)))
	hired_until = maxf(hired_until, GS.now()) + float(h.get("hours", 24)) * 3600.0
	hired_from = town
	GS.message.emit("Vigía de %s contratado: %s" % [DB.map_name(town), hire_left_text()])
	if guard == null or not is_instance_valid(guard):
		_place_guard()
	return ""


func hire_left_text() -> String:
	var left := maxf(hired_until - GS.now(), 0.0)
	return "%d h %02d min" % [int(left / 3600.0), int(fmod(left, 3600.0) / 60.0)]


## Cada segundo desde world: si se acabó el contrato, el vigía se marcha.
func hire_check() -> void:
	if hire_info().is_empty() or hired_until <= 0.0:
		return
	if not hired() and guard and is_instance_valid(guard):
		guard.queue_free()
		guard = null
		GS.message.emit("Se acabó el turno del vigía de %s: contrátalo otra vez en la torre" % DB.map_name(hired_from))
		hired_from = ""


# ------------------------------------------------------------ interacción

func can_interact() -> bool:
	return true


func action_label() -> String:
	if not is_built():
		return "Construir"
	if is_chest():
		return "Abrir"
	if is_trader():
		return "Comerciar"
	if is_gym():
		return "Entrenar"
	if is_done():
		return "Recoger"
	return "Usar"


func interact(_by: Node3D) -> void:
	if remote_owner != "":   # refugio de un amigo: solo sus cofres y según los permisos del anfitrión
		if not is_chest():
			GS.message.emit("Es de %s: no puedes usarlo" % Coop.name_of(remote_owner))
			return
		if remote_mode == "no":
			GS.message.emit("El anfitrión no deja abrir cofres ajenos")
			return
		get_tree().call_group("hud", "open_station", self)
		return
	if bool(DB.stations.get(id, {}).get("market_stall", false)):   # tu puesto del mercado: alquilar / cobrar / ver
		get_tree().call_group("world", "market_stall_dialog", self)
		return
	if is_built() and not is_chest() and is_done():
		collect()
		return
	get_tree().call_group("hud", "open_station", self)


# ------------------------------------------------------------ fabricación

func recipe_unlocked(r: Dictionary) -> bool:
	if is_workshop():
		return true
	return int(r.get("level", 1)) <= level


## Coste de fabricar "count" veces una receta.
static func cost_times(r: Dictionary, count: int) -> Dictionary:
	var out := {}
	var c: Dictionary = r.get("cost", {})
	for k in c:
		out[k] = int(c[k]) * maxi(count, 1)
	return out


## Cuántas veces se puede fabricar con lo que llevas (máx. 10).
static func max_times(r: Dictionary) -> int:
	var n := 10
	if bool(SFX.settings.get("dev_free_build", false)) and not DB.stations.get(str(r.get("station", "")), {}).get("trader", false):
		return n   # «fabricar sin materiales»: antes salía 0 y la cantidad se quedaba en 1
	var c: Dictionary = r.get("cost", {})
	for k in c:
		n = mini(n, GS.count(str(k)) / maxi(int(c[k]), 1))
	return n


func start(recipe_id: String, count := 1) -> String:
	count = maxi(count, 1)
	if is_chest():
		return "Esto es para guardar cosas"
	if not is_built():
		return "Termina antes la obra"
	if GS.level < DB.recipe_unlock(DB.recipe(recipe_id)):
		return "Se desbloquea en el nivel %d" % DB.recipe_unlock(DB.recipe(recipe_id))
	var r := DB.recipe(recipe_id)
	if r.is_empty() or (str(r.get("station", "")) != id and not (is_workshop() and DB.recipes_for(id).has(r))):
		return "Receta no disponible aquí"
	if is_trader():
		return _trade(r, count)
	if not job.is_empty():
		return "La estación está ocupada"
	if not recipe_unlocked(r):
		return "Mejora la estación a nivel %d" % int(r.get("level", 1))
	if GS.recipe_blueprint(r) != "":
		return "Necesitas el %s" % DB.item_name(GS.recipe_blueprint(r)).to_lower()
	if is_workshop():   # taller del patio: al momento, sin fuego ni corriente
		if not GS.build_pay(cost_times(r, count)):
			return "Faltan materiales"
		job = {"recipe": recipe_id, "end": GS.now(), "time": 0.0, "count": count}
		collect()
		var ww := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
		if ww and ww.has_method("craft_gesture"):
			ww.craft_gesture(id)
		return ""
	var t := recipe_time(r) * count
	var gen: Node3D = null
	if needs_power():
		gen = _generator()
		if gen == null:
			return "Necesita un generador terminado"
		if gen.fuel < t:
			return "Al generador le falta combustible"
	if burns() and fuel < t:
		return "Echa troncos o carbón: al fuego le falta para esto"
	if not GS.build_pay(cost_times(r, count)):
		return "Faltan materiales"
	var real_t := cook_time(r, count)
	if gen:
		gen.fuel -= t
	if burns():
		if real_t < t:
			coal -= t
		fuel -= t
		coal = clampf(coal, 0.0, maxf(fuel, 0.0))
	job = {"recipe": recipe_id, "end": GS.now() + real_t, "time": real_t, "count": count}
	if not is_trader():
		var w := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
		if w and w.has_method("craft_gesture"):
			w.craft_gesture(id)
	return ""


## Cambio con un comerciante: al momento. Sube la confianza con el poblado.
func _trade(r: Dictionary, count: int) -> String:
	if r.has("offer") and not offer_today(r):
		return "Hoy no trae eso"
	if GS.trust_of(town()) < int(r.get("trust", 0)):
		return "Necesitas %d de confianza con el poblado" % int(r.get("trust", 0))
	if r.has("limit") and Market.left_of(r) < count:   # gran mercado: unidades contadas
		return "Agotado: ya no quedan" if Market.left_of(r) == 0 else "Solo quedan %d" % Market.left_of(r)
	if not GS.pay(cost_times(r, count)):
		return "No tienes lo que pide"
	if r.has("limit"):
		Market.sync()
		GS.market["bought"][str(r["id"])] = int(GS.market["bought"].get(str(r["id"]), 0)) + count
	var left := GS.add_item(str(r["result"]), int(r.get("qty", 1)) * count)
	if left > 0:
		get_tree().call_group("world", "spawn_bag", global_position + Vector3(0, 0, -1.2), [GS.make_item(str(r["result"]), left)], false)
		GS.message.emit("No te cabe todo: lo dejo en el suelo")
	if town() != "":
		GS.add_trust(town(), int(r.get("trust_gain", 1)) * count)
	SFX.play("fabricar")
	return ""


func time_left() -> float:
	if job.is_empty():
		return 0.0
	return maxf(float(job["end"]) - GS.now(), 0.0)


func progress() -> float:
	if job.is_empty():
		return 0.0
	var total := float(job.get("time", DB.recipe(str(job["recipe"])).get("time", 1)))
	return clampf(1.0 - time_left() / maxf(total, 0.01), 0.0, 1.0)


func is_done() -> bool:
	return not job.is_empty() and time_left() <= 0.0


func collect() -> bool:
	if not is_done():
		return false
	var r := DB.recipe(str(job["recipe"]))
	var result := str(r["result"])
	var times := int(job.get("count", 1))
	var qty := int(r.get("qty", 1)) * times
	var left := GS.add_item(result, qty)
	if left == qty:
		GS.message.emit("Inventario lleno")
		return false
	if not is_trader():
		GS.stat_add("harvests" if id == "huerto" else "crafted", qty - left)
	if left > 0:
		GS.message.emit("Inventario lleno: parte se ha perdido")
	job = {}
	GS.message.emit("+%d %s" % [qty - left, DB.item_name(result)])
	GS.add_xp(GS.craft_xp(r) * times)
	return true


# ------------------------------------------------------------------ cofre

## En el cofre de un amigo no se puede sacar con «Solo mirar»; con permiso se le pide y te llega como regalo.
func _remote_blocked() -> bool:
	if remote_owner == "":
		return false
	if remote_mode != "si":
		GS.message.emit("Solo puedes mirar este cofre")
		return true
	return false


func chest_to_bag(i: int) -> void:
	var s = storage[i]
	if s == null or _remote_blocked():
		return
	if remote_owner != "":
		Coop.send_req(remote_owner, {"t": "take", "key": key, "slot": i, "id": str(s["id"]), "qty": int(s.get("qty", 1))})
		storage[i] = null
		GS.message.emit("Pedido a %s: te llega en un momento" % Coop.name_of(remote_owner))
		GS.inventory_changed.emit()
		return
	var left := GS.add_stack(s)
	if left == 0:
		storage[i] = null
	else:
		s["qty"] = left
		GS.message.emit("Inventario lleno")
	GS.inventory_changed.emit()


## Guardar todo: pasa al cofre lo de la mochila menos herramientas y armas (lo que usas fuera). Devuelve cuántos montones.
func store_all() -> int:
	if _remote_blocked():
		return 0
	if remote_owner != "":
		var c := 0
		for i in GS.slots.size():
			var s0 = GS.slots[i]
			if s0 != null and not str(DB.item(str(s0["id"])).get("type", "")) in ["tool", "weapon"]:
				bag_to_chest(i)
				c += 1
		return c
	var n := 0
	var full := false
	for i in GS.slots.size():
		var s = GS.slots[i]
		if s == null or str(DB.item(str(s["id"])).get("type", "")) in ["tool", "weapon"]:
			continue
		var left := _store(s)
		if left == 0:
			GS.slots[i] = null
			n += 1
		else:
			s["qty"] = left
			full = true
	if full:
		GS.message.emit("%s: no cabe todo" % DB.station_name(id))
	GS.inventory_changed.emit()
	return n


## Coger todo lo del cofre que quepa en la mochila.
func take_all() -> int:
	if _remote_blocked():
		return 0
	if remote_owner != "":
		var c := 0
		for i in storage.size():
			if storage[i] != null:
				chest_to_bag(i)
				c += 1
		return c
	var n := 0
	for i in storage.size():
		var s = storage[i]
		if s == null:
			continue
		var left := GS.add_stack(s)
		if left == 0:
			storage[i] = null
			n += 1
		else:
			s["qty"] = left
	if storage.any(func(x): return x != null):
		GS.message.emit("Inventario lleno")
	GS.inventory_changed.emit()
	return n


## Ordena el cofre como la mochila.
func sort_storage() -> void:
	if remote_owner != "":
		return
	var stacks: Array = GS.merge_stacks(storage)
	for i in storage.size():
		storage[i] = stacks[i] if i < stacks.size() else null
	GS.inventory_changed.emit()


func bag_to_chest(i: int) -> void:
	var s = GS.slots[i]
	if s == null or _remote_blocked():
		return
	if remote_owner != "":   # se lo das: sale de tu mochila y entra en su cofre (si no cabe, te vuelve)
		Coop.send_req(remote_owner, {"t": "put", "key": key, "id": str(s["id"]), "qty": int(s.get("qty", 1))})
		_store(s.duplicate())
		GS.slots[i] = null
		GS.inventory_changed.emit()
		return
	var left := _store(s)
	if left == 0:
		GS.slots[i] = null
	else:
		s["qty"] = left
		GS.message.emit("%s: no cabe más" % DB.station_name(id))
	GS.inventory_changed.emit()


func _store(it: Dictionary) -> int:
	var id_ := str(it["id"])
	var max_stack := DB.stack_size(id_)
	var left := int(it["qty"])
	if max_stack > 1:
		for s in storage:
			if left <= 0:
				break
			if s != null and s["id"] == id_ and int(s["qty"]) < max_stack:
				var add := mini(max_stack - int(s["qty"]), left)
				s["qty"] = int(s["qty"]) + add
				GS.merge_rot(s, float(it.get("rot", -1.0)))
				left -= add
	for i in storage.size():
		if left <= 0:
			break
		if storage[i] == null:
			var copy: Dictionary = it.duplicate()
			copy["qty"] = mini(max_stack, left)
			left -= int(copy["qty"])
			storage[i] = copy
	return left


## Lo que ha hecho esta estación desde `since` (unix) mientras el juego estaba cerrado: líneas para el resumen al volver.
func away_lines(since: float) -> Array:
	var out: Array = []
	var now := GS.now()
	var nm := display_name()
	if not job.is_empty() and not is_trader():
		var r := DB.recipe(str(job["recipe"]))
		var qty := int(r.get("qty", 1)) * int(job.get("count", 1))
		var what := "%d %s" % [qty, DB.item_name(str(r.get("result", "")))]
		var end := float(job.get("end", 0.0))
		if end <= now and end > since:
			out.append("%s: %s, listo para recoger" % [nm, what])
		elif end > now:
			out.append("%s: %s, termina en %s" % [nm, what, GS.span_text(end - now)])
	if is_farm() and is_built():
		var before := stock
		farm_update()
		var got := int(stock) - int(before)
		if got > 0:
			out.append("%s: +%d %s" % [nm, got, DB.item_name(str(farm().get("make", "")))])
		elif feeds() and fuel < 1.0:
			out.append("%s: se ha quedado sin comida" % nm)
	if is_collector():
		var got_w := water_now() - water
		if got_w >= 1.0:
			out.append("%s: +%d L de agua (tiene %d)" % [nm, int(got_w), int(water_now())])
	var ready := 0
	for p in plots:
		if p != null and float(p.get("end", 0.0)) <= now and float(p.get("end", 0.0)) > since:
			ready += 1
	if ready > 0:
		out.append("%s: %d %s para cosechar" % [nm, ready, "planta lista" if ready == 1 else "plantas listas"])
	if hired_until > since and hired_until <= now:
		out.append("%s: el vigía contratado ha terminado su turno" % nm)
	return out


func to_dict() -> Dictionary:
	return {"id": id, "key": key, "level": level, "rot": rot, "job": job, "storage": storage, "stage": stage, "water": water, "water_t": water_t, "stock": stock, "stock_t": stock_t, "hired_until": hired_until, "hired_from": hired_from, "plots": plots, "fuel": fuel, "coal": coal}
