extends Control
## Under the compass: the name and the health of whoever leads the enemies (kinds.gd, boss), as long as he fights and is near. What the last hits took stays
## pale for a moment before it goes. Two may stand there at once. Whom a script still wants alive has none: his would never run out.
const Team := preload("res://team.gd")
const Kinds := preload("res://kinds.gd")
const MOST := 2
const WIDE := 560.0
const HIGH := 16.0
const TOP := 95.0                                          # below the compass
const ROW := 46.0                                          # from one to the next
const NEAR := 50.0
const NEAR_SHIP := 350.0
const LASTS := 2.6                                         # how long an empty one stays
var main: Node3D
var font := ThemeDB.fallback_font
var name_font := FontVariation.new()
var made := Shader.new()
var shown := []                                            # each: who, name, share, late, seen, hit, over, and its bar
var look := 0.0
var note_at := INF                                         # where the messages of the game stand when there is no boss


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	made.code = Team.BAR
	name_font.base_font = font
	name_font.variation_embolden = 0.6
	name_font.spacing_glyph = 2


## Does he fight, and near enough to be the one the fight is about?
func fights(who: Variant) -> bool:
	if not is_instance_valid(who) or not who.is_inside_tree() or who.team != 1 or who.dead > 0 or who.health <= 0 or who.get("holy") or not who.awake or not who.visible:
		return false
	return who.global_position.distance_to(main.player.global_position) < (NEAR_SHIP if who.get("file") in Kinds.FLIES else NEAR)


## Who has no bar yet, the nearest first.
func new_ones() -> Array:
	look = 0.2
	var all := get_tree().get_nodes_in_group("team1").filter(func(x): return fights(x) and Kinds.boss(x) and not shown.any(func(b): return is_same(b["who"], x)))
	var here: Vector3 = main.player.global_position
	all.sort_custom(func(a, b): return a.global_position.distance_squared_to(here) < b.global_position.distance_squared_to(here))
	return all


func _process(delta: float) -> void:
	visible = main.player != null and not main.screen.film_on
	if not main.player:
		return
	look -= delta
	for who in new_ones() if look <= 0.0 and shown.size() < MOST else []:
		if shown.size() < MOST:
			var bar := ColorRect.new()
			bar.material = ShaderMaterial.new()
			bar.material.shader = made
			bar.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(bar)
			var share: float = clampf(who.health / who.full, 0.0, 1.0)
			shown.append({"who": who, "name": Kinds.boss(who), "share": share, "late": share, "seen": 0.0, "hit": 0.0, "over": -1.0, "still": 0.0, "bar": bar})
	for b in shown:
		var who: Variant = b["who"]
		var alive: bool = is_instance_valid(who) and who.dead <= 0 and who.health > 0
		var share: float = clampf(who.health / who.full, 0.0, 1.0) if alive else 0.0
		if share < b["share"]:
			b["hit"] = 1.0
			b["still"] = 0.45
		b["share"] = share
		b["hit"] = move_toward(b["hit"], 0.0, delta * 6.0)
		b["still"] -= delta
		if b["still"] <= 0.0:
			b["late"] = maxf(move_toward(b["late"], share, delta * 0.5), share)
		if not alive:                                           # -1 as long as he lives, then what is left of the time
			b["over"] = LASTS if b["over"] < 0.0 else maxf(b["over"] - delta, 0.0)
		var stays: bool = fights(who) if alive else b["over"] > 0.0
		b["seen"] = move_toward(b["seen"], 1.0 if stays else 0.0, delta * (3.0 if stays else 1.2))
	for b in shown.filter(func(x): return x["seen"] <= 0.0 and not fights(x["who"])):
		b["bar"].queue_free()
		shown.erase(b)
	var note: Label = main.hud["note"]                        # what the game has to say goes below
	if note_at == INF:
		note_at = note.offset_top
	var lower := 0.0
	for b in shown:
		lower += b["seen"]
	note.position.y = note_at + lower * ROW
	queue_redraw()


func _draw() -> void:
	var wide := minf(WIDE, size.x * 0.36)
	for i in shown.size():
		var b: Dictionary = shown[i]
		var a: float = smoothstep(0.0, 1.0, b["seen"])
		var y := TOP + i * ROW
		var open := wide * lerpf(0.55, 1.0, a) if b["over"] < 0.0 else wide      # it opens from its middle
		var mid := size.x / 2
		var bar: ColorRect = b["bar"]
		bar.position = Vector2(mid - open / 2, y + 18.0)
		bar.size = Vector2(open, HIGH)
		bar.modulate.a = a
		var m: ShaderMaterial = bar.material
		m.set_shader_parameter("size", bar.size)
		m.set_shader_parameter("share", b["share"])
		m.set_shader_parameter("late", b["late"])
		m.set_shader_parameter("hit", b["hit"])
		m.set_shader_parameter("tint", Color(0.92, 0.20, 0.13))
		var done: bool = b["over"] >= 0.0
		var words: String = String(b["name"]).to_upper() + ("   DEFEATED" if done else "")
		var long := name_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var at := Vector2(mid - long / 2, y + 10.0)
		draw_string_outline(name_font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0, 0, 0, 0.65 * a))
		draw_string(name_font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(Team.LIGHT, 0.97 * a))
		for s in [-1, 1]:                                       # a mark on each side of the name, and a line that thins out
			var from := Vector2(mid + s * (long / 2 + 16.0), y + 4.0)
			var to := Vector2(mid + s * open / 2, y + 4.0)
			draw_colored_polygon(PackedVector2Array([from + Vector2(0, -5), from + Vector2(5, 0), from + Vector2(0, 5), from + Vector2(-5, 0)]), Color(0.95, 0.30, 0.20, a))
			if absf(to.x - from.x) > 20.0 and (to.x - from.x) * s > 0.0:
				draw_polyline_colors(PackedVector2Array([from + Vector2(s * 10.0, 0), to]), PackedColorArray([Color(Team.LIGHT, 0.45 * a), Color(Team.LIGHT, 0.0)]), 1.5)
