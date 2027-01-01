extends Node
## For tests: SG1_CLOSE=SECONDS closes the game that long after a map has begun, as the menu does, and says which nodes nothing would free then.
## With SG1_NEXT=M02A,M02B,... it goes through these maps first and says how much there is in memory in each. What is left after the end is in the
## log when the engine runs with --verbose ("Leaked instance").
## SG1_EARLY=SECONDS closes the window that long after the start, also while the map is still read.
var main: Node3D
static var gone := 0                                       # maps that were left


func _ready() -> void:
	await get_tree().create_timer(float(OS.get_environment("SG1_CLOSE"))).timeout
	print("piece memory in %s: %d objects, %d nodes, %d of them outside the scene, %d resources, %d MB" % [main.MAP, Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	lost()
	var next := OS.get_environment("SG1_NEXT").split(",", false)
	if gone < next.size():
		Session.map = next[gone]
		gone += 1
		Loading.over(get_tree(), Session.map).change()
	else:
		Session.close(get_tree())


static func early(tree: SceneTree) -> void:
	await tree.create_timer(float(OS.get_environment("SG1_EARLY"))).timeout
	print("piece window closed at %.1f s, reading %s" % [Time.get_ticks_msec() / 1000.0, Session.reading])
	tree.root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)


const Session := preload("res://session.gd")
const Loading := preload("res://loading.gd")


## Nodes that are in no scene and that main.gd does not keep to copy from.
func lost() -> void:
	var kept: Array = main.models.values() + main.fetched.values()
	var count := {}
	for id in Node.get_orphan_node_ids():
		var n := instance_from_id(id) as Node
		if not n or n.get_parent() or n in kept:
			continue
		var s: Script = n.get_script()
		var file := n.scene_file_path if n.scene_file_path else s.resource_path if s else ""
		var what := "%s %s %s, holds %s" % [n.get_class(), n.name, file, n.get_children().slice(0, 4).map(func(c): return String(c.name))]
		count[what] = count.get(what, 0) + 1
	for j in main.get_children():
		if "weapon" in j and "person" in j and is_instance_valid(j.weapon) and not j.weapon.get_parent():
			print("piece no hand: %s has no bone for the weapon %s, at %s" % [j.person, j.arm_kind, j.global_position])
	for what in count:
		print("piece lost: %d x %s" % [count[what], what])
