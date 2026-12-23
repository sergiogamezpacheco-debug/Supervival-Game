class_name ReactorRod
extends StaticBody3D
## Barra de combustible del sótano del reactor: mientras está entera, cura al Guardián del reactor si lo tiene cerca
## (`creature._update_rods`). Se rompe a golpes (acción «Romper barra»): se apaga y deja de curarle.

var hp := 120.0
var _glow: MeshInstance3D
var _light: OmniLight3D


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("reactor_rod")
	var base := Builder.part(Builder.cyl(0.42, 0.5, 0.3), Color("3d4246"), Vector3(0, 0.15, 0))
	add_child(base)
	add_child(Builder.part(Builder.cyl(0.36, 0.36, 0.08), Color("c9a63a"), Vector3(0, 0.34, 0)))
	_glow = Builder.part(Builder.cyl(0.16, 0.16, 2.6), Color("8cff5a"), Vector3(0, 1.6, 0), 3.0)
	add_child(_glow)
	for k in 3:   # abrazaderas
		add_child(Builder.part(Builder.cyl(0.2, 0.2, 0.06), Color("5a5f5a"), Vector3(0, 0.7 + k * 0.85, 0)))
	_light = OmniLight3D.new()
	_light.light_color = Color("9cff6a")
	_light.omni_range = 3.5
	_light.light_energy = 1.0
	_light.position = Vector3(0, 1.6, 0)
	add_child(_light)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.5
	sh.height = 3.0
	cs.shape = sh
	cs.position.y = 1.5
	add_child(cs)
	if hp <= 0.0:
		_go_dark()


func alive() -> bool:
	return hp > 0.0


func can_interact() -> bool:
	return alive()


func interact_reach() -> float:
	return 1.6


func action_label() -> String:
	return "Romper barra"


func interact(_by: Node3D) -> void:
	take_hit(maxf(GS.hand_damage(), 10.0) * 1.5)


func take_hit(dmg: float, _from: Node3D = null) -> void:
	if not alive():
		return
	hp -= dmg
	SFX.play("golpe", -2.0, 0.15)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1.06, 0.96, 1.06), 0.05)
	tw.tween_property(self, "scale", Vector3.ONE, 0.08)
	if hp <= 0.0:
		_go_dark()
		SFX.play("romper")
		GS.message.emit("Barra de combustible rota: el guardián ya no se cura con ella")
		var w := get_tree().get_first_node_in_group("world")
		if w and w.has_method("rod_broken"):
			w.rod_broken(self)


func _go_dark() -> void:
	hp = 0.0
	if _glow:
		_glow.material_override = Builder.mat(Color("2e3a2a"))
	if _light:
		_light.visible = false
