extends Node
## For tests: SG1_OVER=player or the name of one of the team (carter, tealc, jackson ...): he is killed, and the end of the mission is photographed.
## Then "Retry" is pressed: who stands where, and how well. Then he falls once more and this part begins again; the second time the weapons are counted.
const Session := preload("res://session.gd")
var main: Node3D
static var before := {}


func _ready() -> void:
	await get_tree().create_timer(float(OS.get_environment("SG1_WAIT")) if OS.has_environment("SG1_WAIT") else 6.0).timeout
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("piece over: %s, %s with %s" % [main.MAP, "again" if before else "first time", main.player.kit.keys()])
	if before:
		print("piece over: weapons as at the start: ", before["kit"] == main.player.kit.keys())
		Session.close(get_tree())
		return
	before = {"kit": main.player.kit.keys()}
	main.player.pick_up("spas12", 20)
	print("piece over: found one, now ", main.player.kit.keys())
	await kill()
	await shot("over-1", 0.8)
	await shot("over-2", 2.0)
	print("piece over: paused %s, reason \"%s\", chosen \"%s\"" % [get_tree().paused, main.lost.reason.text, get_viewport().gui_get_focus_owner().text if get_viewport().gui_get_focus_owner() else ""])
	main.menu(true)
	print("piece over: the settings stay away: ", not main.options.visible)
	main.lost.buttons[0].pressed.emit()
	await get_tree().create_timer(2.5).timeout
	print("piece over: after a new try he has %d, paused %s, team %s" % [main.player.health, get_tree().paused, main.team_here().map(func(w): return [w.tag, roundi(w.health), w.down, snappedf(w.global_position.distance_to(main.player.global_position), 0.1)])])
	await shot("over-3", 0.1)
	await kill()
	await get_tree().create_timer(3.0).timeout
	main.lost.buttons[1].pressed.emit()


func kill() -> void:
	var who: Node3D = main.player
	var name_ := OS.get_environment("SG1_OVER").to_lower()
	for w in main.team_here():
		if String(w.tag).to_lower() == name_:
			who = w
	while who.health > 0:
		who.hurt(300.0, Vector3.FORWARD, null)
		await get_tree().create_timer(0.1).timeout


func shot(called: String, after: float) -> void:
	await get_tree().create_timer(after).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join(called + ".jpg"), 0.92)
