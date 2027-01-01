extends Node
## SG1_STAFF=1: O'Neill fires the staff in the open and close to walls; says how far its tip is from pointing where he aims, and takes pictures.
var main: Node3D


func _ready() -> void:
	go()


func go() -> void:
	while not main.begun:
		await get_tree().process_frame
	while main.mission and main.mission.scene_on:
		main.mission.skip = true
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(1.0).timeout
	var p: CharacterBody3D = main.player
	p.pick_up("staff", 40)
	p.take_up("staff")
	await get_tree().create_timer(1.2).timeout
	var worst := 0.0
	for i in 12:
		p.yaw = i * TAU / 12
		Input.action_press("forward")                          # up to whatever is there
		await get_tree().create_timer(0.8).timeout
		Input.action_release("forward")
		Input.action_press("fire")
		await get_tree().create_timer(0.7).timeout
		var way: Vector3 = (p.staff_.global_basis * p.staff_axis).normalized() if p.staff_ else Vector3.UP
		var up := rad_to_deg(asin(clampf(way.y, -1, 1)))
		worst = maxf(worst, absf(up))
		print("piece staff %d: tilted %.0f degrees, drawn back %.2f, health %d" % [i, up, p.drawn, p.health])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("m%02d-staff.jpg" % i), 0.85)
		Input.action_release("fire")
		await get_tree().create_timer(0.3).timeout
	print("piece staff worst tilt %.0f" % worst)
	get_tree().quit()
