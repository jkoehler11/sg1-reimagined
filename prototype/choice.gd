extends Control
## One line of the settings: a name at the left; at the right a choice with arrows, a slider or a switch. Mouse, arrow keys and controller all work it.
signal picked(value: Variant)
var kind := "choice"
var title := ""
var about := ""
var names: Array = []
var kept: Array = []                                       # what each name stands for
var value: Variant
var low := 0.0
var high := 1.0
var step := 0.05
var unit := ""
var off := false                                           # it has no use at the moment
var warm := 0.0
var knob := 0.0
var held := false
var pointed := 0
const LIGHT := Color(0.88, 0.95, 1.0)
const BLUE := Color(0.42, 0.82, 1.0)
const WIDE := 330.0


func _ready() -> void:
	custom_minimum_size = Vector2(760, 46)
	focus_mode = FOCUS_ALL
	mouse_entered.connect(grab_focus)
	mouse_exited.connect(func(): pointed = 0; queue_redraw())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	knob = 1.0 if kind == "switch" and value else 0.0


func _process(delta: float) -> void:
	var to := 1.0 if has_focus() else 0.0
	var k := 1.0 if kind == "switch" and value else 0.0
	if warm != to or knob != k:
		warm = move_toward(warm, to, delta * 7.0)
		knob = move_toward(knob, k, delta * 8.0)
		queue_redraw()


func at_value() -> int:
	return maxi(kept.find(value), 0)


func give(v: Variant) -> void:
	if off or v == value:
		return
	value = v
	queue_redraw()
	picked.emit(v)


func shift(way: int) -> void:
	match kind:
		"choice":
			give(kept[posmod(at_value() + way, kept.size())])
		"slider":
			give(clampf(snappedf(value + way * step, step), low, high))
		"switch":
			give(way > 0)


func box() -> Rect2:
	return Rect2(size.x - WIDE - 14, 0, WIDE, size.y)


func track() -> Rect2:
	var b := box()
	return Rect2(b.position.x + 4, size.y / 2 - 3, b.size.x - 78, 6)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left", true):
		shift(-1)
	elif event.is_action_pressed("ui_right", true):
		shift(1)
	elif event.is_action_pressed("ui_accept"):
		if kind == "switch":
			give(not value)
		elif kind == "choice":
			shift(1)
	elif event is InputEventMouseMotion:
		if held and kind == "slider":
			slide(event.position.x)
		var now: int = 0 if kind != "choice" or not box().has_point(event.position) else -1 if event.position.x < box().get_center().x else 1
		if now != pointed:
			pointed = now
			queue_redraw()
		return
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		held = event.pressed
		if not event.pressed:
			return
		grab_focus()
		if kind == "switch":
			give(not value)
		elif box().has_point(event.position):
			if kind == "slider":
				slide(event.position.x)
			else:
				shift(-1 if event.position.x < box().get_center().x else 1)
	else:
		return
	accept_event()


func slide(x: float) -> void:
	var t := track()
	give(clampf(snappedf(lerpf(low, high, clampf((x - t.position.x) / t.size.x, 0.0, 1.0)), step), low, high))


func words() -> String:
	if kind == "slider":
		return "%d%s" % [roundi(value), unit] if step >= 1.0 else "%d%%" % roundi(value * 100.0)
	return "On" if value else "Off"


func _draw() -> void:
	var font := get_theme_default_font()
	var dim := 0.35 if off else 1.0
	if warm > 0.0:
		var glow := Color(BLUE, 0.17 * warm)
		var none := Color(BLUE, 0.02 * warm)
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([glow, none, none, glow]))
		draw_rect(Rect2(0, 0, 3, size.y), Color(BLUE, warm))
	draw_line(Vector2(0, size.y), Vector2(size.x, size.y), Color(LIGHT, 0.07), 1.0)
	var y := size.y / 2 + 7
	draw_string(font, Vector2(18, y), title, HORIZONTAL_ALIGNMENT_LEFT, box().position.x - 30, 20, Color(LIGHT.lerp(Color.WHITE, warm), (0.72 + 0.28 * warm) * dim))
	var b := box()
	match kind:
		"choice":
			var middle := b.get_center().x
			draw_string(font, Vector2(b.position.x + 26, y), String(names[at_value()]), HORIZONTAL_ALIGNMENT_CENTER, b.size.x - 52, 20, Color(LIGHT, dim))
			for way in [-1, 1]:
				var tip := Vector2(b.position.x + 8 if way < 0 else b.end.x - 8, size.y / 2)
				var c := Color(BLUE, 1.0) if pointed == way else Color(LIGHT, (0.35 + 0.5 * warm) * dim)
				draw_polyline(PackedVector2Array([tip + Vector2(-way * 7, -7), tip, tip + Vector2(-way * 7, 7)]), c, 2.2, true)
			if names.size() > 1 and names.size() < 9:             # which of how many
				var each := minf(22.0, (b.size.x - 90) / names.size())
				for i in names.size():
					draw_rect(Rect2(middle + (i - names.size() / 2.0) * each + 2, size.y - 9, each - 4, 2), Color(BLUE, 0.95 * dim) if i == at_value() else Color(LIGHT, 0.16))
		"slider":
			var t := track()
			var share := inverse_lerp(low, high, value)
			draw_rect(t, Color(LIGHT, 0.14))
			draw_rect(Rect2(t.position, Vector2(t.size.x * share, t.size.y)), Color(BLUE, (0.65 + 0.35 * warm) * dim))
			draw_circle(Vector2(t.position.x + t.size.x * share, size.y / 2), 7.0 + 2.0 * warm, Color(LIGHT, dim))
			draw_string(font, Vector2(b.end.x - 66, y), words(), HORIZONTAL_ALIGNMENT_RIGHT, 66, 18, Color(LIGHT, 0.9 * dim))
		"switch":
			var r := Rect2(b.end.x - 54, size.y / 2 - 12, 54, 24)
			var s := StyleBoxFlat.new()
			s.set_corner_radius_all(12)
			s.bg_color = Color(0.1, 0.16, 0.2, 0.9).lerp(Color(0.16, 0.5, 0.72, 1.0), knob)
			s.border_color = Color(LIGHT, 0.25 + 0.3 * warm)
			s.set_border_width_all(1)
			draw_style_box(s, r)
			draw_circle(Vector2(lerpf(r.position.x + 12, r.end.x - 12, knob), size.y / 2), 8.0, Color(LIGHT, dim))
			draw_string(font, Vector2(r.position.x - 60, y), words(), HORIZONTAL_ALIGNMENT_RIGHT, 48, 18, Color(LIGHT, 0.8 * dim))
