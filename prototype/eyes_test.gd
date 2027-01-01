extends Node
## For tests (SG1_EYES=p90,staff,...): what O'Neill sees of his hands and weapons, on a plain stage: still, looking down the sights, in steps, at a shot,
## at each part of a reload and while he changes weapons. One sheet for each weapon.
var main: Node3D
var p: CharacterBody3D
var from := Vector3.ZERO
var pics := []


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func snap() -> void:
	await RenderingServer.frame_post_draw
	var i := get_viewport().get_texture().get_image()
	i.convert(Image.FORMAT_RGB8)
	i.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	pics.append(i)


func back() -> void:
	for k in ["forward", "zoom", "walk", "left", "right", "fire", "back"]:
		Input.action_release(k)
	p.put(from + Vector3.UP * 0.1)
	p.velocity = Vector3.ZERO
	p.yaw = -PI / 2
	p.pitch = 0.0
	p.since_shot = 99.0


func _ready() -> void:
	await wait(1.0)
	p = main.player
	for f in main.squad:
		f.process_mode = Node.PROCESS_MODE_DISABLED
		f.hide()
	for c in main.find_children("*", "CanvasLayer", true, false):
		c.visible = OS.has_environment("SG1_HUD")
	var g: Node = load("res://gym.gd").new()
	g.main = main
	from = g.stage(p.global_position + Vector3.UP * 150.0)
	main.options.values["first"] = true
	p.look_from(true)
	for kind in OS.get_environment("SG1_EYES").split(","):
		pics = []
		if not p.kit.has(kind):
			p.pick_up(kind, 0)
		p.change_to("pistol" if kind != "pistol" else "p90")
		back()
		await wait(1.0)
		p.change_to(kind)
		await wait(0.33); await snap()                       # comes up
		await wait(1.0); await snap()                        # still
		Input.action_press("zoom"); await wait(0.7); await snap()
		Input.action_press("fire"); await wait(0.06); await snap(); Input.action_release("fire"); await wait(0.3); back()
		await wait(0.9)
		Input.action_press("fire"); await wait(0.07); await snap(); Input.action_release("fire"); await wait(1.4); back()
		p.pitch = -1.1; await wait(0.7); await snap(); back()       # down at himself
		Input.action_press("walk"); Input.action_press("forward"); await wait(0.8); await snap(); back()
		await wait(0.9)
		Input.action_press("forward"); await wait(1.0); await snap(); await wait(0.15); await snap(); await wait(0.15); await snap(); back()
		await wait(0.4)
		Input.action_press("right"); await wait(0.6); await snap(); back()
		await wait(0.3)
		p.clip = maxi(p.clip - 3, 1)
		Input.action_press("reload"); await wait(0.05); Input.action_release("reload")
		for i in 4:
			await wait(0.42); await snap()
		print("piece eyes %s: holds %s, in sight %s, mouth %s from the eye" % [kind, p.arm_now, p.view.visible, (p.camera.global_transform.affine_inverse() * p.view.mouth()).snappedf(0.01)])
		await wait(1.0)
		var sheet := Image.create(960 * 4, 540 * ceili(pics.size() / 4.0), false, Image.FORMAT_RGB8)
		for i in pics.size():
			sheet.blit_rect(pics[i], Rect2i(0, 0, 960, 540), Vector2i(i % 4 * 960, i / 4 * 540))
		sheet.save_jpg(OS.get_environment("SG1_TEST").path_join("e-%s.jpg" % kind), 0.88)
	get_tree().quit()
