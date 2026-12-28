extends Node3D
## Bolsa en el suelo: la mochila que dejas al morir o el botín de un infectado.

var items: Array = []
var is_player_bag := false
var pile := false   # montón de casquillos o flechas en el suelo (no una bolsa)


func setup(p_items: Array, p_player_bag: bool, p_pile := false) -> void:
	items = p_items
	is_player_bag = p_player_bag
	pile = p_pile
	add_to_group("interactable")
	add_to_group("bag")
	if pile:
		add_to_group("pile")
		add_child(Builder.pile_mesh())
	else:
		add_child(Builder.bag_mesh(is_player_bag))


## Junta en el montón (casquillos que caen al disparar, flechas recuperables).
func add_items(id: String, n: int) -> void:
	for it in items:
		if str(it["id"]) == id:
			it["qty"] = int(it["qty"]) + n
			return
	items.append(GS.make_item(id, n))


func can_interact() -> bool:
	return not items.is_empty()


func action_label() -> String:
	return "Recuperar" if is_player_bag else ("Recoger" if pile else "Saquear")


func interact(_by: Node3D) -> void:
	SFX.play("abrir_bolsa", -4.0)
	var remaining: Array = []
	var got := 0
	for it in items:
		var left := GS.add_stack(it)
		if left > 0:
			var rest: Dictionary = it.duplicate()
			rest["qty"] = left
			remaining.append(rest)
		if left < int(it["qty"]):
			got += 1
	items = remaining
	if items.is_empty():
		GS.message.emit("Bolsa recuperada" if is_player_bag else ("Recogido" if pile else "Botín recogido"))
		queue_free()
	elif got == 0:
		GS.message.emit("Inventario lleno")


func to_dict() -> Dictionary:
	return {"pos": [position.x, position.z], "items": items, "player": is_player_bag, "pile": pile}
