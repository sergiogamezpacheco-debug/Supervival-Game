class_name RepairSpot
extends StaticBody3D
## Quien te pide arreglar algo por fases ("repairs" en maps.json): Marina junto al faro, Andrés junto a su barco.
## Hablar con ella o con él abre `world.repair_dialog(key)`.

var key := ""
var cfg: Dictionary = {}
var model: CharacterModel


func setup(p_key: String, p_cfg: Dictionary) -> void:
	key = p_key
	cfg = p_cfg
	name = "Reparar_" + key
	add_to_group("interactable")
	add_to_group("repair_spot")
	var npc: Dictionary = cfg.get("npc", {})
	model = Npc.make_model(str(npc.get("role", "vecina")))
	model.auto_idle = true
	add_child(model)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)


func can_interact() -> bool:
	return true


func interact_reach() -> float:
	return 2.0


func action_label() -> String:
	return "Hablar con %s" % str(cfg.get("npc", {}).get("name", "")).get_slice(",", 0)


func interact(_by: Node3D) -> void:
	var w := get_tree().get_first_node_in_group("world")
	if w and w.has_method("repair_dialog"):
		w.repair_dialog(key)
