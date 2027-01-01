extends Node
## Plays with a controller (SG1_PAD=1): the events come as a pad would send them, nothing is pressed by name.
var main: Node3D
var bad := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	play()


func wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


func button(b: int, long := 0.12) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await wait(long)


func stick(axis: int, to: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = to
	Input.parse_input_event(e)


func say(what: String, good: bool, more := "") -> void:
	bad += int(not good)
	print("piece pad %s: %s %s" % [what, "works" if good else "FAILS", more])


func play() -> void:
	while not main.begun:
		await get_tree().process_frame
	var p: CharacterBody3D = main.player
	p.health = 100000.0
	p.always = false                                         # as for a player: he walks until he is asked to run
	await wait(1.5)
	var walked := {}
	for much in [1.0, 0.5]:                                  # the longest of four ways, one of them has no wall
		for way in [[JOY_AXIS_LEFT_Y, -1], [JOY_AXIS_LEFT_Y, 1], [JOY_AXIS_LEFT_X, -1], [JOY_AXIS_LEFT_X, 1]]:
			var from := p.global_position
			stick(way[0], way[1] * much)
			await wait(1.0)
			walked[much] = maxf(walked.get(much, 0.0), from.distance_to(p.global_position))
			stick(way[0], 0.0)
			await wait(0.3)
	say("left stick", walked[1.0] > 1.6 and walked[1.0] < 2.6 and walked[0.5] > 0.6 and walked[0.5] < walked[1.0] * 0.8, "full %.1f m, half %.1f m in a second" % [walked[1.0], walked[0.5]])
	var ran := 0.0
	for way in [[JOY_AXIS_LEFT_Y, -1], [JOY_AXIS_LEFT_Y, 1], [JOY_AXIS_LEFT_X, -1], [JOY_AXIS_LEFT_X, 1]]:
		var from := p.global_position
		stick(way[0], way[1])
		await button(JOY_BUTTON_LEFT_STICK)
		await wait(1.0)
		ran = maxf(ran, from.distance_to(p.global_position))
		stick(way[0], 0.0)
		await wait(0.5)
	say("left stick pressed runs, until he stops", ran > 3.0 and not p.run_on, "%.1f m" % ran)
	var yaw: float = p.yaw
	stick(JOY_AXIS_RIGHT_X, 1.0)
	await wait(0.5)
	stick(JOY_AXIS_RIGHT_X, 0.0)
	say("right stick sideways", yaw - p.yaw > 0.5, "%.2f" % (p.yaw - yaw))
	stick(JOY_AXIS_RIGHT_Y, -1.0)
	await wait(0.2)
	stick(JOY_AXIS_RIGHT_Y, 0.0)
	say("right stick up", p.pitch > 0.1, "%.2f" % p.pitch)
	yaw = p.yaw
	stick(JOY_AXIS_RIGHT_X, 0.12)
	await wait(0.6)
	stick(JOY_AXIS_RIGHT_X, 0.0)
	say("a worn stick at rest", absf(p.yaw - yaw) < 0.01)
	var clip: int = p.clip
	stick(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait(0.8)
	stick(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	say("right trigger", p.clip < clip, "%d to %d rounds" % [clip, p.clip])
	stick(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await wait(0.5)
	say("left trigger", Input.is_action_pressed("zoom"))
	stick(JOY_AXIS_TRIGGER_LEFT, 0.0)
	clip = p.clip
	await button(JOY_BUTTON_X)
	await wait(4.0)
	say("X", p.clip > clip, "%d to %d rounds" % [clip, p.clip])
	var arm: String = p.arm_now
	await button(JOY_BUTTON_DPAD_RIGHT)
	await wait(1.2)
	var other: String = p.arm_now
	await button(JOY_BUTTON_DPAD_LEFT)
	await wait(1.2)
	say("D-pad left and right", other != arm and p.arm_now == arm, "%s, %s, %s" % [arm, other, p.arm_now])
	var torch_: bool = p.torch_on
	await button(JOY_BUTTON_DPAD_UP)
	say("D-pad up", p.torch_on != torch_)
	var view_: bool = p.first
	await button(JOY_BUTTON_RIGHT_STICK)
	await wait(0.3)
	say("right stick pressed", p.first != view_)
	await button(JOY_BUTTON_RIGHT_STICK)
	var low := p.global_position.y
	button(JOY_BUTTON_A)
	var top := low
	for i in 40:
		await get_tree().process_frame
		top = maxf(top, p.global_position.y)
	say("A", top - low > 0.3, "%.2f m high" % (top - low))
	await wait(1.0)
	button(JOY_BUTTON_B, 0.6)
	await wait(0.4)
	say("B", p.crouched)
	await wait(1.2)
	for pair in [[JOY_BUTTON_Y, "use"], [JOY_BUTTON_LEFT_SHOULDER, "order"], [JOY_BUTTON_DPAD_DOWN, "info"]]:
		var seen := [false]
		button(pair[0])
		for i in 12:
			seen[0] = seen[0] or Input.is_action_pressed(pair[1])
			await get_tree().process_frame
		say(pair[1], seen[0])
		await wait(0.2)
	if not main.squad.is_empty():
		await button(JOY_BUTTON_LEFT_SHOULDER, 0.7)
		await wait(1.5)
		say("LB held, the team into cover", main.squad.any(func(x): return x.covering))
	await button(JOY_BUTTON_START)
	await wait(0.6)
	var held := get_tree().paused
	var first := get_viewport().gui_get_focus_owner()
	await button(JOY_BUTTON_DPAD_DOWN)
	await wait(0.2)
	var second := get_viewport().gui_get_focus_owner()
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("pause.jpg"))
	await button(JOY_BUTTON_START)
	await wait(0.6)
	say("Start", held and not get_tree().paused, "paused, and going on again")
	await button(JOY_BUTTON_START)
	await wait(0.4)
	held = get_tree().paused
	await button(JOY_BUTTON_B)
	await wait(0.5)
	say("B in the pause menu", held and not get_tree().paused)
	await button(JOY_BUTTON_START)
	await wait(0.4)
	low = p.global_position.y
	await button(JOY_BUTTON_A)
	await wait(0.2)
	say("A on the first line of the pause menu", not get_tree().paused and p.global_position.y < low + 0.1)
	say("choosing in the menu", first != null and second != null and first != second, "%s, %s" % [first, second])
	print("piece pad: %d of these fail" % bad)
	get_tree().quit()
