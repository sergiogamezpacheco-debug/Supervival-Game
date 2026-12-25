class_name NavRooms
## Mapa de habitaciones de un edificio grande (pabellón del penal): los infectados no tienen navegación, así que
## dentro del edificio van de habitación en habitación por sus puertas y la escalera. La distribución lleva
## "rooms" ([id, planta (0, 1; -1 = tramo de escalera), x0, z0, x1, z1] en coordenadas de la casa) y "links"
## ([a, b, x, z]: hueco de paso entre a y b; "out" = fuera). world.nav_goal() usa next_point().


static func layout_of(house: Node3D) -> Dictionary:
	return RouteBuilder.LAYOUTS.get(str(house.get_meta("layout", "")), {})


## Habitación en la que está un punto del mundo ("out" si está fuera del edificio).
static func room_of(house: Node3D, gp: Vector3) -> String:
	var lay := layout_of(house)
	var half: Vector2 = house.get_meta("half")
	var lp := house.to_local(gp)
	if absf(lp.x) > half.x + 0.1 or absf(lp.z) > half.y + 0.1:
		return "out"
	var h := float(lay.get("upper", {}).get("h", 2.8))
	var level := 1 if lp.y > h * 0.5 else 0
	var best := "out"
	var best_d := INF
	for r in lay.get("rooms", []):
		var rl := int(r[1])
		var x0 := float(r[2])
		var z0 := float(r[3])
		var x1 := float(r[4])
		var z1 := float(r[5])
		if rl == -1:   # tramo de escalera: vale en cualquier planta
			if lp.x >= x0 - 0.05 and lp.x <= x1 + 0.05 and lp.z >= z0 and lp.z <= z1 and lp.y > 0.25 and lp.y < h - 0.25:
				return str(r[0])
			continue
		if rl != level:
			continue
		var dx := maxf(maxf(x0 - lp.x, lp.x - x1), 0.0)
		var dz := maxf(maxf(z0 - lp.z, lp.z - z1), 0.0)
		var d := dx * dx + dz * dz
		if d < best_d:
			best_d = d
			best = str(r[0])
	return best


## Siguiente punto (en el mundo) para ir de `from` a `to` por dentro del edificio; Vector3.INF si están en la misma
## habitación (o los dos fuera) o no hay camino.
static func next_point(house: Node3D, from: Vector3, to: Vector3) -> Vector3:
	var a := room_of(house, from)
	var b := room_of(house, to)
	if a == b:
		return Vector3.INF
	var links: Array = layout_of(house).get("links", [])
	# anchura primero (son una docena de habitaciones)
	var prev := {a: ""}
	var queue: Array = [a]
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		if cur == b:
			break
		for l in links:
			var other := ""
			if str(l[0]) == cur:
				other = str(l[1])
			elif str(l[1]) == cur:
				other = str(l[0])
			if other != "" and not prev.has(other):
				prev[other] = cur
				queue.append(other)
	if not prev.has(b):
		return Vector3.INF
	var step := b
	while str(prev[step]) != a:
		step = str(prev[step])
	if a == "out":   # desde fuera: por la puerta que menos rodeo da (delantera o laterales)
		var best := Vector3.INF
		var best_d := INF
		for l in links:
			if str(l[0]) == "out" or str(l[1]) == "out":
				var room := str(l[1]) if str(l[0]) == "out" else str(l[0])
				var gp := house.to_global(Vector3(float(l[2]), 0.0, float(l[3])))
				var dd := Vector2(gp.x - from.x, gp.z - from.z).length() + Vector2(gp.x - to.x, gp.z - to.z).length()
				if room == step:
					dd -= 0.5
				if dd < best_d:
					best_d = dd
					best = gp
		return best
	for l in links:
		if (str(l[0]) == a and str(l[1]) == step) or (str(l[1]) == a and str(l[0]) == step):
			return house.to_global(Vector3(float(l[2]), 0.0, float(l[3])))
	return Vector3.INF
