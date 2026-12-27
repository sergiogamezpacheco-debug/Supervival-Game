extends Node3D
## Trampa colocada en el suelo. `item` dice cuál es:
## - trampa de pinchos: hiere a las criaturas que la pisan (a ti no); aguanta "durability" golpes y se rompe.
## - minas ("mine" en items.json): mina casera y de metralla saltan al pisarlas (a los 2 s de armarse);
##   la carga con detonador solo salta con el botón DETONAR. Su explosión la hace world.explosion (no rompe paredes).

var item := "trampa_pinchos"
var uses := 4
var net_id := 0        # motín en grupo: número que le da el anfitrión
var placed_by := ""    # uid de quien la puso (las cargas con detonador las detona su dueño)
var replica := false   # invitado: copia de una trampa del anfitrión (solo se ve; la que hiere es la del anfitrión)
var armed := 0.0       # minas: segundos hasta que queda armada (al colocarla)
var _cd := {}          # criatura -> segundos hasta que puede volver a herirla
var _visual: Node3D
var _light: Node3D
var _blink := 0.0
var _gone := false


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("trap")
	if is_mine():
		add_to_group("mine")
		_visual = MineModels.build(item)
		_visual.scale = Vector3.ONE * MineModels.WORLD_SCALE
		_light = _visual.get_node_or_null("Luz")
	else:
		_visual = StationModels.trap()
	add_child(_visual)


func mine() -> Dictionary:
	return DB.item(item).get("mine", {})


func is_mine() -> bool:
	return not mine().is_empty()


## Carga con detonador: no salta al pisarla.
func is_remote() -> bool:
	return bool(mine().get("remote", false))


func damage() -> float:
	return float(DB.item(item).get("damage", 40))


## Con enemigos cerca el botón no la recoge (para no quitarla en plena pelea).
func can_interact() -> bool:
	if _gone:
		return false
	var w := get_tree().get_first_node_in_group("world")
	return w == null or not w.enemies_near(6.0)


func action_label() -> String:
	return "Desarmar" if is_mine() else "Recoger"


func interact(_by: Node3D) -> void:
	if replica:   # copia: se la pides al anfitrión y te la quedas tú
		if GS.add_item(item, 1, uses if not is_mine() else -1) > 0:
			GS.message.emit("Inventario lleno")
			return
		Coop.send_req(Coop.host_uid, {"t": "untrap", "id": net_id})
		GS.message.emit("Mina desarmada" if is_mine() else "Trampa recogida")
		_gone = true
		remove_from_group("interactable")
		queue_free()
		return
	if GS.add_item(item, 1, uses if not is_mine() else -1) > 0:
		GS.message.emit("Inventario lleno")
		return
	GS.message.emit("Mina desarmada" if is_mine() else "Trampa recogida")
	_gone = true
	remove_from_group("interactable")
	queue_free()


func _physics_process(delta: float) -> void:
	if _gone:
		return
	if replica:   # solo el parpadeo del piloto
		_blink += delta
		if _light:
			_light.visible = armed > 0.0 or fmod(_blink, 1.0) < 0.25
		return
	if is_mine():
		_update_mine(delta)
		return
	for k in _cd.keys():
		_cd[k] = float(_cd[k]) - delta
		if float(_cd[k]) <= 0.0:
			_cd.erase(k)
	if uses > 0:
		check_creatures()


func _update_mine(delta: float) -> void:
	armed = maxf(armed - delta, 0.0)
	_blink += delta
	if _light:   # piloto: fijo mientras se arma, parpadea ya armada
		_light.visible = armed > 0.0 or fmod(_blink, 1.0) < 0.25
	if armed > 0.0 or is_remote():
		return
	var r := float(mine().get("trigger", 0.8))
	for c in get_tree().get_nodes_in_group("creature"):
		var node := c as Node3D
		if node == null or not node.visible or float(node.get("hp")) <= 0.0:
			continue
		if absf(node.global_position.y - global_position.y) > 1.2:
			continue
		if Vector2(node.global_position.x - global_position.x, node.global_position.z - global_position.z).length() <= r:
			explode()
			return


## Hacia dónde mira (la mina de metralla dispara hacia aquí).
func forward() -> Vector3:
	return -global_basis.z


## Salta: la explosión la hace el mundo (daño, fogonazo, humo, ruido, cadena) y la mina desaparece.
func explode() -> void:
	if _gone:
		return
	_gone = true
	remove_from_group("interactable")
	remove_from_group("trap")
	remove_from_group("mine")
	var w := get_tree().get_first_node_in_group("world")
	if w and w.has_method("explosion"):
		w.explosion(global_position, mine(), forward(), self)
	queue_free()


## Pincha a las criaturas que estén encima. Devuelve cuántas.
func check_creatures() -> int:
	var n := 0
	var r := float(DB.bal("trap_radius", 0.9))
	for c in get_tree().get_nodes_in_group("creature"):
		var node := c as Node3D
		if node == null or not node.visible or float(node.get("hp")) <= 0.0 or _cd.has(node.get_instance_id()):
			continue
		var d := Vector2(node.global_position.x - global_position.x, node.global_position.z - global_position.z).length()
		if d > r or absf(node.global_position.y - global_position.y) > 1.2:   # otra planta
			continue
		_cd[node.get_instance_id()] = float(DB.bal("trap_cooldown", 1.2))
		node.take_damage(damage(), false, false, "picar")
		uses -= 1
		n += 1
		var tw := create_tween()
		_visual.scale = Vector3(1.15, 1.35, 1.15)
		tw.tween_property(_visual, "scale", Vector3.ONE, 0.2)
		if uses <= 0:
			GS.message.emit("Una trampa de pinchos se ha roto")
			remove_from_group("interactable")
			remove_from_group("trap")
			queue_free()
			break
	return n


func to_dict() -> Dictionary:
	return {"pos": [global_position.x, global_position.z], "uses": uses, "rot": rotation.y, "item": item}


## ¿Es tuya? (para el botón DETONAR y el límite de cargas)
func mine_mine() -> bool:
	return placed_by == "" or placed_by == Coop.uid
