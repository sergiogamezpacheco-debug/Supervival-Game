class_name Market
## Gran mercado con verbena (primer fin de semana de cada mes, pueblos por turnos; Calendar.market_*).
##   GS.market = {key, town, rented, stall [montones], earn, sold {id: n}, bought {receta: n}, last}
##   Puestos exclusivos: estaciones "mercado_<pueblo>" (recetas con "limit" por mercado, pagan en la moneda del pueblo).
##   Tu puesto ("puesto_jugador"): se alquila con la tasa (monedas de La Atalaya); lo que dejas se va vendiendo
##   solo con el tiempo (también con el juego cerrado), más rápido y más caro si está en LO MÁS BUSCADO.
##   Al acabar el mercado lo que no se vendió vuelve a tu mochila y se te paga lo pendiente.

static func cfg() -> Dictionary:
	return DB.market


static func sync() -> Dictionary:
	var key := Calendar.market_key()
	var m: Dictionary = GS.market
	if m.is_empty() or str(m.get("key", "")) != key or (bool(m.get("rented", false)) and not Calendar.market_active() and not m.get("stall", []).is_empty()):
		settle()
		m = {"key": key, "town": Calendar.market_town(), "rented": false, "stall": [], "earn": 0.0, "sold": {}, "bought": {}, "last": GS.now()}
		GS.market = m
	return GS.market


## Fin del mercado: lo no vendido vuelve y se cobra lo pendiente.
static func settle() -> void:
	var m: Dictionary = GS.market
	if m.is_empty():
		return
	var back := 0
	for st in m.get("stall", []):
		if st is Dictionary:
			var left := GS.add_item(str(st["id"]), int(st.get("qty", 1)))
			back += int(st.get("qty", 1)) - left
			if left > 0:
				GS.message.emit("No te cabe lo que no se vendió: %d de %s se pierden" % [left, DB.item_name(str(st["id"]))])
	var coins := floori(float(m.get("earn", 0.0)))
	if coins > 0:
		GS.add_item(coin(str(m.get("town", "atalaya"))), coins)
	if back > 0 or coins > 0:
		GS.message.emit("Fin del gran mercado: vuelven %d objetos sin vender y cobras %d monedas" % [back, coins])
	m["stall"] = []
	m["earn"] = 0.0


static func coin(town: String) -> String:
	return str(cfg().get("coin", {}).get(town, "vale_atalaya"))


## LO MÁS BUSCADO de este mercado (fijo para todo el fin de semana).
static func demand(key := "") -> Array:
	if key == "":
		key = Calendar.market_key()
	var pool: Array = cfg().get("demand_pool", []).duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key + "demanda")
	var out: Array = []
	while out.size() < int(cfg().get("demand_n", 6)) and not pool.is_empty():
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out


## Valor base de un objeto en monedas (por unidad).
static func value(id: String) -> float:
	var iv: Dictionary = cfg().get("item_values", {})
	if iv.has(id):
		return float(iv[id])
	var it: Dictionary = DB.item(id)
	var ty := str(it.get("type", "material"))
	if ty == "weapon" and it.get("ranged", false):
		ty = "weapon_ranged"
	return float(cfg().get("values", {}).get(ty, 1.0))


static func price(id: String) -> float:
	var p := value(id)
	if id in demand():
		p *= float(cfg().get("demand_mult", 1.8))
	return maxf(0.2, p)


## Ventas desde la última vez (cada `sell_every` s una oportunidad por hueco; lo buscado se vende más).
static func simulate() -> int:
	var m: Dictionary = GS.market
	if m.is_empty() or not bool(m.get("rented", false)) or not Calendar.market_active():
		return 0
	var every := float(cfg().get("sell_every", 300))
	var steps := floori((GS.now() - float(m.get("last", GS.now()))) / every)
	if steps <= 0:
		return 0
	m["last"] = float(m.get("last", GS.now())) + steps * every
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(m["key"])) + int(m["last"])
	var sold := 0
	var dem := demand()
	for k in mini(steps, 288):
		for st in m.get("stall", []):
			if not st is Dictionary or int(st.get("qty", 0)) <= 0:
				continue
			var id := str(st["id"])
			var chance := float(cfg().get("sell_chance", 0.35)) * (1.6 if id in dem else 1.0)
			if rng.randf() < chance:
				var q := mini(int(st["qty"]), 5 if str(DB.item(id).get("type", "")) in ["ammo", "resource", "material"] else 1)
				st["qty"] = int(st["qty"]) - q
				m["earn"] = float(m.get("earn", 0.0)) + price(id) * q
				m["sold"][id] = int(m["sold"].get(id, 0)) + q
				sold += q
		m["stall"] = (m["stall"] as Array).filter(func(x): return x is Dictionary and int(x.get("qty", 0)) > 0)
	return sold


static func rent() -> String:
	var m := sync()
	if bool(m.get("rented", false)):
		return ""
	var fee := int(cfg().get("fee", 15))
	var fc := str(cfg().get("fee_coin", "vale_atalaya"))
	if GS.count(fc) < fee:
		return "La tasa del puesto son %d %s" % [fee, DB.item_name(fc)]
	GS.remove_item(fc, fee)
	m["rented"] = true
	m["last"] = GS.now()
	return ""


## Cobra lo vendido hasta ahora (monedas del pueblo del mercado).
static func collect() -> int:
	var m: Dictionary = GS.market
	var coins := floori(float(m.get("earn", 0.0)))
	if coins <= 0:
		return 0
	m["earn"] = float(m["earn"]) - coins
	var left := GS.add_item(coin(str(m.get("town", "atalaya"))), coins)
	return coins - left


## Lo que queda por vender de un recetario exclusivo ("limit" por mercado).
static func left_of(r: Dictionary) -> int:
	if not r.has("limit"):
		return 999
	return maxi(0, int(r["limit"]) - int(GS.market.get("bought", {}).get(str(r["id"]), 0)))


## Farolillos y banderines alrededor de la plaza (verbena).
static func decorate(root: Node3D, c: Vector3, r := 9.0) -> void:
	var n := Node3D.new()
	n.name = "Verbena"
	var cols := [Color("e8433a"), Color("f2c14e"), Color("4fa3e0"), Color("7ac74f"), Color("e07ad0")]
	var poles: Array = []
	for k in 6:
		var a := TAU * k / 6.0
		var p := c + Vector3(cos(a), 0, sin(a)) * r
		poles.append(p)
		n.add_child(Builder.part(Builder.cyl(0.07, 0.09, 4.2), Color("6b4a2a"), p + Vector3(0, 2.1, 0)))
	for k in poles.size():
		var a: Vector3 = poles[k] + Vector3(0, 4.0, 0)
		var b: Vector3 = poles[(k + 1) % poles.size()] + Vector3(0, 4.0, 0)
		var steps := 9
		for i in steps + 1:
			var f := float(i) / steps
			var p := a.lerp(b, f) - Vector3(0, sin(f * PI) * 0.7, 0)   # el cable cuelga
			if i % 2 == 0:
				n.add_child(Builder.part(Builder.sphere(0.13, 0.26), cols[(k + i) % cols.size()], p - Vector3(0, 0.15, 0), 2.2))
			else:
				var flag := Builder.part(Builder.box(Vector3(0.28, 0.32, 0.02)), cols[(k * 3 + i) % cols.size()], p - Vector3(0, 0.18, 0))
				flag.look_at_from_position(flag.position, flag.position + (b - a).cross(Vector3.UP), Vector3.UP)
				n.add_child(flag)
	root.add_child(n)
	var l := OmniLight3D.new()
	l.light_color = Color("ffcf80")
	l.light_energy = 1.4
	l.omni_range = r + 4.0
	l.position = c + Vector3(0, 4.5, 0)
	root.add_child(l)
