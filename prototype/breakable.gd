extends StaticBody3D
## A thing of the map that can be shot to pieces: barrels, doors, crystals, pods. What happens then is told to it by devices.gd.

var health := 100.0
var full := 100.0
var broken := false
var struck := Vector3.INF
var only := ""                                             # hurt by nothing but this weapon, where the original says so
var at_hit := Callable()                                   # every hit, with what is left
var at_end := Callable()


func hurt(amount: float, _way: Vector3, by: Node3D = null) -> void:
	if broken or amount <= 0.0:
		return
	if only and (by == null or String(by.get("arm_kind") if by.get("arm_kind") else by.get("arm_now")) != only):
		return
	health -= amount
	if at_hit.is_valid():
		at_hit.call(health)
	if health <= 0.0 and not broken:
		broken = true
		if at_end.is_valid():
			at_end.call()
