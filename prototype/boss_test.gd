extends Node
## The bar of the bosses (boss.gd). SG1_BOSS=QueenComes on M01A fires that event, stands O'Neill before the boss who comes, wounds him in four steps and
## compares the bar with his health; pictures of each step. SG1_BOSS=here takes who is there already, SG1_BOSS=ship the Al'kesh of M10B, and what follows a / is the name of the one meant,
## as in "1stprimecutscene/First Prime".
const Kinds := preload("res://kinds.gd")
var main: Node3D
var who: Node3D
var held := false


func _physics_process(_delta: float) -> void:
	main.player.health = main.player.FULL                     # this is not about him
	if held and is_instance_valid(who) and who.dead <= 0:
		var d: Vector3 = who.global_position + Vector3.UP * 1.3 - main.player.camera.global_position
		main.player.yaw = atan2(-d.x, -d.z)
		main.player.pitch = atan2(d.y, Vector2(d.x, d.z).length())


func shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join(name_ + ".jpg"), 0.88)


func _ready() -> void:
	await get_tree().create_timer(2.0).timeout
	var view: Control = main.screen.get_node("Bosses")
	var asked := OS.get_environment("SG1_BOSS").get_slice("/", 0)
	var name_ := OS.get_environment("SG1_BOSS").get_slice("/", 1) if OS.get_environment("SG1_BOSS").contains("/") else ""
	if asked == "ship":                                       # a script of the map would turn it against him
		for f in main.devices.flyers:
			if f.file == "alkesh":
				f.show()
				f.side(1)
				f.arm(true)
	elif asked != "here":
		main.mission.fire(asked)
	for i in 40:
		await get_tree().create_timer(0.1).timeout
		for x in get_tree().get_nodes_in_group("team1"):
			if x.health > 0 and Kinds.boss(x) and (name_ == "" or Kinds.boss(x) == name_) and (who == null or x.global_position.distance_to(main.player.global_position) < who.global_position.distance_to(main.player.global_position)):
				who = x
		if who:
			break
	if who == null:
		print("piece boss: nobody came for ", asked)
		get_tree().quit()
		return
	var called := Kinds.boss(who)
	print("piece boss %s: health %.0f of %.0f, wakes by himself %s, kept alive by a script %s, scene %s" % [called, who.health, who.full, who.awake, who.get("holy"), main.screen.film_on])
	who.set("holy", false)
	main.screen.cinema(false)
	var far := 60.0 if who.get("file") in Kinds.FLIES else 9.0
	var map := main.get_world_3d().navigation_map
	var at := NavigationServer3D.map_get_closest_point(map, who.global_position - who.global_basis.z * far)
	main.player.put(at + Vector3.UP * 0.4)
	who.awake = true
	held = true
	await get_tree().create_timer(1.2).timeout
	await shot("0-full")
	var right := true
	for step in 4:
		if not is_instance_valid(who):
			break
		var way: Vector3 = who.global_basis.z                   # from the front: the queen feels nothing else
		who.hurt(who.full * 0.27, way, main.player)
		await get_tree().create_timer(0.2).timeout
		var bar: Array = view.shown.filter(func(b): return b["name"] == called)
		var real: float = maxf(who.health, 0.0) / who.full if is_instance_valid(who) else 0.0
		var said: float = bar[0]["share"] if bar else -1.0
		right = right and absf(real - said) < 0.02
		print("piece bar %s: he has %.0f%%, it says %.0f%%, before the hit %.0f%%" % [called, real * 100, said * 100, bar[0]["late"] * 100 if bar else -1.0])
		await shot("%d-hit" % (step + 1))
		await get_tree().create_timer(0.9).timeout
	for n in 8:                                               # how he falls
		await shot("8-fall-%d" % n)
		await get_tree().create_timer(0.35).timeout
	var left: int = view.shown.filter(func(b): return is_same(b["who"], who) or b["over"] >= 0.0).size()
	print("piece boss %s: the bar was %s, and %s afterwards" % [called, "right" if right else "WRONG", "gone" if left == 0 else "STILL THERE"])
	await shot("9-after")
	get_tree().quit()
