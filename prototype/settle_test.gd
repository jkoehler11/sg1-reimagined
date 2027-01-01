extends Node
## For tests (SG1_SETTLE=1): the weapon follows the zoom while it is held, and after the last round it stays at the shoulder for SETTLE
## (0.35 s) more of the magazine's own gap, not a fixed second and a third. One line per part.
var main: Node3D
var p: CharacterBody3D


func _ready() -> void:
	process_priority = 1000
	await get_tree().create_timer(2.0).timeout
	while main.mission and main.mission.scene_on:
		main.mission.skip = true
		await get_tree().process_frame
	p = main.player
	for f in main.squad:
		f.hide()
		f.process_mode = Node.PROCESS_MODE_DISABLED
		f.global_position += Vector3.UP * 60
	p.scripted = false
	p.free_will()
	await get_tree().create_timer(0.3).timeout
	Input.action_press("zoom")
	await get_tree().create_timer(0.3).timeout
	print("piece settle zoom held: aiming %s, up %s" % [p.aiming(), p.up])
	Input.action_release("zoom")
	await get_tree().create_timer(0.1).timeout
	print("piece settle zoom let go 0.1 s: aiming %s" % p.aiming())
	await get_tree().create_timer(0.4).timeout
	Input.action_press("fire")
	var last: int = p.clip
	var shots := 0
	var last_shot := Time.get_ticks_msec()
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 600:
		await get_tree().physics_frame
		if p.clip != last:
			last = p.clip
			shots += 1
			last_shot = Time.get_ticks_msec()
	Input.action_release("fire")
	started = Time.get_ticks_msec()
	var low_at := -1
	while Time.get_ticks_msec() - started < 4000:
		await get_tree().physics_frame
		if not p.aiming():
			low_at = Time.get_ticks_msec()
			break
	print("piece settle burst: %d shots, %.3f s from the last round to the weapon down (gap 0.10 + settle 0.35 = 0.45), up now %s" % [shots, (low_at - last_shot) / 1000.0 if low_at >= 0 else -1.0, p.up])
	print("piece settle after: aiming %s, up %s" % [p.aiming(), p.up])
	get_tree().quit()
