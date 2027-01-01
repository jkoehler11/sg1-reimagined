extends CanvasLayer
## The end of a lost mission: O'Neill or one of his team has fallen. As in the original the picture goes dark, "MISSION FAILED" comes up, and he may
## try again from the last checkpoint, begin this part of the mission again, or go to the main menu.
## The tutorial and the survival map have no such end, and neither has a test, unless it runs with SG1_OVER=1 (over_test.gd).
const Options := preload("res://options.gd")
const Session := preload("res://session.gd")
const Loading := preload("res://loading.gd")
const SLOW := 1.7                                          # seconds one sees him fall
var main: Node3D
var on := false
var buttons := []
var page := Control.new()
var reason := Label.new()
var clock := 0.0
var shown := false


func _init() -> void:
	layer = 4                                                # over the picture, under the settings
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()


func _ready() -> void:
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	page.draw.connect(paint)
	add_child(page)
	var title := Label.new()
	title.name = "title"
	title.text = "MISSION FAILED"
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(1.0, 0.36, 0.3))
	reason.add_theme_font_size_override("font_size", 26)
	reason.add_theme_color_override("font_color", Color(0.86, 0.92, 0.96))
	for l in [title, reason]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size.x = 900
		page.add_child(l)
	for one in [["Retry from the last checkpoint", again], ["Restart this part of the mission", restart], ["Return to the main menu", leave]]:
		var b := Button.new()
		b.text = one[0]
		b.size = Vector2(420, 52)
		b.pressed.connect(one[1])
		Options.dress(b)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		page.add_child(b)
		buttons.append(b)
	page.resized.connect(fit)
	fit()


## Somebody has fallen. Whoever falls after him changes nothing.
func begin(who: Node3D) -> void:
	if on:
		return
	on = true
	shown = false
	clock = 0.0
	reason.text = "O'Neill has been killed in action." if who == main.player else main.full_name(who.tag) + " has been killed in action."
	page.modulate.a = 0.0
	show()
	for b in buttons:
		b.disabled = true


func _process(delta: float) -> void:
	if not on or main.paused_by_menu:
		return
	clock += delta
	page.modulate.a = smoothstep(SLOW * 0.45, SLOW, clock)
	page.queue_redraw()
	if clock >= SLOW and not shown:
		shown = true
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		for b in buttons:
			b.disabled = false
		buttons[0].grab_focus()


func paint() -> void:
	var s := page.size
	page.draw_rect(Rect2(Vector2.ZERO, s), Color(0.015, 0.0, 0.0, 0.8))
	var y := s.y * 0.5 - 118.0 * page_scale()
	var wide := 330.0 * page_scale() * smoothstep(SLOW * 0.6, SLOW * 1.3, clock)
	page.draw_rect(Rect2(s.x / 2.0 - wide, y, wide * 2.0, 2.0), Color(1.0, 0.36, 0.3, 0.8))


func page_scale() -> float:
	return clampf(page.size.y / 1080.0, 0.5, 2.0)


func fit() -> void:
	var k := page_scale()
	var x := page.size.x / 2.0
	var y := page.size.y / 2.0
	var title: Label = page.get_node("title")
	for l in [title, reason]:
		l.scale = Vector2.ONE * k
	title.position = Vector2(x - 450.0 * k, y - 212.0 * k)
	reason.position = Vector2(x - 450.0 * k, y - 100.0 * k)
	for i in buttons.size():
		buttons[i].scale = Vector2.ONE * k
		buttons[i].position = Vector2(x - 210.0 * k, y + (-20.0 + i * 64.0) * k)


func away() -> void:
	on = false
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Everybody stands up at the last checkpoint. Whom he has beaten stays beaten.
func again() -> void:
	away()
	main.screen.fade(1.0, 0.0)
	main.revive()
	main.screen.fade(0.0, 0.7)


## The map anew, with the weapons he came with.
func restart() -> void:
	Session.map = main.MAP
	Session.kit = Session.began.duplicate(true)
	Session.arm = Session.began_arm
	go(Session.map)


func leave() -> void:
	Session.map = ""
	go("")


func go(to: String) -> void:
	for b in buttons:
		b.disabled = true
	Loading.over(get_tree(), to).change()
