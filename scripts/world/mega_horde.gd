class_name MegaHorde
## Mega horda de los viernes (Calendar.siege_*): lo que no es «en directo».
##   provisiones: qué hay en el puesto de la plaza (GS.siege["stock"]) → armas para los defensores, munición,
##                medicinas, comida (moral) y armas cuerpo a cuerpo (menos daño al trepar)
##   resolve():   si no estabas en el pueblo durante el asedio, se calcula el resultado con las provisiones y las
##                defensas que construiste; el directo (world) rellena el mismo informe
##   rewards():   experiencia, monedas del pueblo, confianza y objetos según el resultado y lo que aportaste

const COIN := {"atalaya": "vale_atalaya", "villamuralla": "ficha_villamuralla"}
const TIERS := {"arco_recurvo": 1.0, "arco_compuesto": 1.15, "ballesta": 1.3, "pistola": 1.4, "revolver": 1.5, "escopeta_recortada": 1.6,
	"escopeta": 1.7, "subfusil": 1.9, "rifle_cerrojo": 2.0, "fusil_asalto": 2.2}


static func cfg() -> Dictionary:
	return DB.calendar.get("siege", {})


## Pone al día el estado de esta semana (otra semana = estado nuevo; lo de la anterior sin recoger se pierde).
static func sync() -> Dictionary:
	var key := Calendar.siege_key()
	if str(GS.siege.get("key", "")) != key:
		GS.siege = {"key": key, "town": Calendar.siege_town(), "stock": [], "warned": false, "done": false}
	return GS.siege


## Resumen de lo entregado: {weapons: [ids a distancia de mejor a peor], melee, ammo{tipo: n}, meds, food, value}
static func supplies(stock: Array) -> Dictionary:
	var out := {"weapons": [], "melee": 0, "ammo": {}, "meds": 0, "food": 0, "value": 0}
	for st in stock:
		if not st is Dictionary:
			continue
		var id := str(st["id"])
		var q := int(st.get("qty", 1))
		var it: Dictionary = DB.item(id)
		var ty := str(it.get("type", ""))
		if ty == "weapon" and it.get("ranged", false):
			for k in q:
				out["weapons"].append(id)
			out["value"] += 6 * q
		elif ty == "weapon":
			out["melee"] += q
			out["value"] += 3 * q
		elif ty == "ammo":
			out["ammo"][id] = int(out["ammo"].get(id, 0)) + q
			out["value"] += maxi(1, q / 5)
		elif ty == "consumable" and (id in ["venda", "botiquin", "vendas_avanzadas", "antidoto", "estimulante"]):
			out["meds"] += q * (2 if id == "botiquin" else 1)
			out["value"] += 2 * q
		elif ty == "consumable" and float(it.get("food", 0)) > 0.0:
			out["food"] += q
			out["value"] += q
	out["weapons"].sort_custom(func(a, b): return float(TIERS.get(a, 1.0)) > float(TIERS.get(b, 1.0)))
	return out


## Defensores de la muralla: [{name, weapon, ammo_type, kills, status}] (los mejores con las armas que llevaste).
static func defenders(town: String, sup: Dictionary) -> Array:
	var names: Array = cfg().get("defenders", {}).get(town, [])
	var base_w := "arco_recurvo" if town == "atalaya" else "rifle_cerrojo"
	var out: Array = []
	var ws: Array = sup.get("weapons", []).duplicate()
	for i in names.size():
		var w := base_w
		if not ws.is_empty():
			var cand := str(ws[0])
			var at := str(DB.item(cand).get("ammo", ""))
			if at in ["flecha", "virote"] or int(sup["ammo"].get(at, 0)) > 0:   # un arma de fuego sin balas no sirve
				w = cand
			ws.pop_front()
		out.append({"name": str(names[i]), "weapon": w, "kills": 0, "status": "vivo"})
	return out


static func total_zombies() -> int:
	var n := 0
	for wv in cfg().get("waves", []):
		for sp in wv.get("spawn", []):
			n += int(sp[1])
	return n


## Resultado calculado (sin estar en el pueblo). `defense_pts` = piezas que construiste en el pueblo.
static func resolve(town: String, stock: Array, defense_pts: int, seed_: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var sup := supplies(stock)
	var ds := defenders(town, sup)
	var z := total_zombies()
	var morale := minf(0.3, float(sup["food"]) * 0.02)
	var power := 0.0
	var pw: Array = []
	for dd in ds:
		var w := str(dd["weapon"])
		var p := float(TIERS.get(w, 1.0))
		var at := str(DB.item(w).get("ammo", ""))
		if not at in ["flecha", "virote"]:   # armas de fuego: rinden según las balas que haya
			p *= clampf(float(sup["ammo"].get(at, 0)) / 25.0, 0.4, 1.0)
		pw.append(p)
		power += p
	power *= 1.0 + morale
	power += float(defense_pts) * 0.35
	var frac := clampf(power / (float(z) * 0.2), 0.35, 1.0)
	var kills := int(round(z * frac))
	# reparto de bajas de infectados entre los defensores (más el que mejor arma tiene)
	var left := kills
	for i in ds.size():
		var share := int(round(kills * pw[i] / maxf(0.01, power - float(defense_pts) * 0.35) * rng.randf_range(0.8, 1.2) / (1.0 + morale)))
		share = mini(share, left)
		ds[i]["kills"] = share
		left -= share
	if left > 0 and not ds.is_empty():
		ds[0]["kills"] = int(ds[0]["kills"]) + left
	# bajas humanas: los que trepan; las medicinas y las armas cuerpo a cuerpo salvan vidas
	var climbed := float(z - kills) * 0.18 + 1.5
	climbed -= float(sup["meds"]) * 0.5 + float(sup["melee"]) * 0.4 + float(defense_pts) * 0.05
	var dead := clampi(int(round(climbed)), 0, ds.size() - 1)
	var order := range(ds.size())
	order.shuffle()
	for k in dead:
		ds[order[k]]["status"] = "caído"
	var hurt := clampi(int(round(climbed * 0.8)), 0, ds.size() - dead)
	for k in range(dead, dead + hurt):
		if k < order.size():
			ds[order[k]]["status"] = "herido"
	return make_report(town, ds, z, kills, 0, sup, defense_pts, false)


static func make_report(town: String, ds: Array, z: int, kills: int, player_kills: int, sup: Dictionary, defense_pts: int, live: bool) -> Dictionary:
	var dead := ds.filter(func(d): return d["status"] == "caído").size()
	var frac := float(kills) / maxf(1.0, z)
	var result := "Victoria" if frac >= 0.95 and dead <= 1 else ("Resistido" if frac >= 0.7 else "Duro golpe")
	var contrib := int(sup.get("value", 0)) + defense_pts * 2 + player_kills * 2 + (40 if live else 0)
	return {"town": town, "date": Calendar.date_text(Calendar.dt()), "defenders": ds, "zombies": z, "kills": kills,
		"player_kills": player_kills, "dead": dead, "result": result, "live": live, "contrib": contrib,
		"rewards": rewards(town, result, contrib)}


## Recompensas: cuanto más aportas (provisiones, defensas, bajas tuyas, estar allí) y mejor sale, más.
static func rewards(town: String, result: String, contrib: int) -> Dictionary:
	var rc: Dictionary = cfg().get("rewards", {})
	var q: float = clampf(float(contrib) / 120.0, 0.0, 1.0) * float({"Victoria": 1.0, "Resistido": 0.75, "Duro golpe": 0.45}.get(result, 0.5))
	var lerp_i := func(k: String) -> int:
		var a: Array = rc.get(k, [0, 0])
		return int(round(lerp(float(a[0]), float(a[1]), q)))
	var items: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Calendar.siege_key() + town)
	var pool: Array = rc.get("items", [])
	for k in 1 + int(q * 3.0):
		if pool.is_empty():
			break
		var it: Array = pool[rng.randi() % pool.size()]
		items.append([str(it[0]), rng.randi_range(int(it[1]), int(it[2]))])
	if result == "Victoria" and q > 0.5:
		var vp: Array = rc.get("victory_items", [])
		if not vp.is_empty():
			var v: Array = vp[rng.randi() % vp.size()]
			items.append([str(v[0]), int(v[1])])
	return {"xp": lerp_i.call("xp"), "coins": lerp_i.call("coins"), "coin": COIN.get(town, "vale_atalaya"), "trust": lerp_i.call("trust"), "items": items}


## Da las recompensas del informe (una vez).
static func claim(report: Dictionary) -> void:
	if bool(report.get("claimed", false)):
		return
	report["claimed"] = true
	var r: Dictionary = report.get("rewards", {})
	GS.add_xp(int(r.get("xp", 0)))
	if int(r.get("coins", 0)) > 0:
		GS.add_item(str(r.get("coin", "vale_atalaya")), int(r["coins"]))
	var town := str(report.get("town", ""))
	GS.trust[town] = minf(100.0, float(GS.trust.get(town, 0.0)) + float(r.get("trust", 0)))
	for it in r.get("items", []):
		var left := GS.add_item(str(it[0]), int(it[1]))
		if left > 0:
			GS.message.emit("No te cabe todo: %d de %s se quedan en el puesto" % [left, DB.item_name(str(it[0]))])
			GS.siege["stock"].append({"id": str(it[0]), "qty": left})
	GS.message.emit("Recompensas de la mega horda: +%d de experiencia, %d monedas, +%d de confianza" % [int(r.get("xp", 0)), int(r.get("coins", 0)), int(r.get("trust", 0))])
