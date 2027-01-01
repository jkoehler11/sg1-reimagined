extends SceneTree
## Once, after tools/fetch_free.py: packs the scans of content/free/raw for the graphics card and gives the plants coarser versions for afar.
##   bake-free.sh
## A surface becomes NAME_a.res (colour, and in alpha how high) and NAME_n.res (x and y of its relief, roughness, shade); a plant NAME_1.res and so on.

const PLANTS := ["fern_02", "anthurium_botany_01", "calathea_orbifolia_01", "weed_plant_02", "shrub_03", "shrub_04", "nettle_plant", "pachira_aquatica_01",
	"shrub_sorrel_01", "dry_branches_medium_01", "rock_moss_set_02", "rock_moss_set_01", "bark_debris_01", "dead_tree_trunk", "tree_stump_01", "shrub_02"]
const SKINS := {"jacaranda_tree": {"leaves": "alpha_leaves_alpha.png", "trunk": ""}}      # only the pictures: tools/trees.py makes the shape
const GREYED := ["dirty_carpet"]                           # yellow threads run through it: only its loops are wanted, the colour is the game's
var folder := ProjectSettings.globalize_path("res://").path_join("../content/free")
var about := {}
var lock := Mutex.new()


func _init() -> void:
	var jobs := []
	if FileAccess.file_exists(folder + "/about.json"):        # what is packed already stays; delete about.json to do all again
		about = JSON.parse_string(FileAccess.get_file_as_string(folder + "/about.json"))
	for n in DirAccess.get_directories_at(folder + "/raw"):
		if FileAccess.file_exists("%s/raw/%s/diff.jpg" % [folder, n]) and not about.has(n):
			jobs.append(surface.bind(n))
	for n in PLANTS:
		if not about.has(n):
			plant(n, jobs)
	for n in SKINS:
		if not about.has(n) and DirAccess.dir_exists_absolute("%s/raw/%s" % [folder, n]):
			about[n] = {"skins": SKINS[n].keys()}
			for part: String in SKINS[n]:                       # types, since the jobs run side by side (CLAUDE.md: Threads)
				var alpha: String = SKINS[n][part]
				jobs.append(func():
					var from := "%s/raw/%s/" % [folder, n]
					var c := picture("%stextures/%s_%s_diff_1k.jpg" % [from, n, part])
					if alpha:
						mix(c, 3, picture(from + alpha), 0)
						c.fix_alpha_edges()
					var nor := picture("%stextures/%s_%s_nor_gl_1k.jpg" % [from, n, part])
					mix(nor, 2, picture("%stextures/%s_%s_arm_1k.jpg" % [from, n, part]), 1)
					pack(c, "%s_%s_a" % [n, part], true)
					pack(nor, "%s_%s_n" % [n, part], false))
	var work := WorkerThreadPool.add_group_task(func(i): jobs[i].call(), jobs.size(), 8)
	WorkerThreadPool.wait_for_group_task_completion(work)
	var f := FileAccess.open(folder + "/about.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(about, " "))
	print("baked: ", about.keys())
	quit()


func picture(path: String) -> Image:
	var i := Image.load_from_file(path)
	i.convert(Image.FORMAT_RGBA8)
	return i


func pack(i: Image, name_: String, colour: bool) -> void:
	i.generate_mipmaps(not colour)
	i.compress(Image.COMPRESS_S3TC if false else Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_SRGB if colour else Image.COMPRESS_SOURCE_GENERIC)
	ResourceSaver.save(i, "%s/%s.res" % [folder, name_], ResourceSaver.FLAG_COMPRESS)


## Puts one channel of a picture into another one.
func mix(into: Image, channel: int, from: Image, which: int) -> void:
	if from.get_size() != into.get_size():
		from.resize(into.get_width(), into.get_height())
	var a := into.get_data()
	var b := from.get_data()
	for k in range(0, a.size(), 4):
		a[k + channel] = b[k + which]
	into.set_data(into.get_width(), into.get_height(), false, Image.FORMAT_RGBA8, a)


## Without its colours, and so that the yellow threads come out as bright as the others.
static func greyed(i: Image) -> Image:
	var d := i.get_data()
	for k in range(0, d.size(), 4):
		var v := (d[k + 1] * 42 + d[k + 2] * 58) / 100
		d[k] = v
		d[k + 1] = v
		d[k + 2] = v
	return Image.create_from_data(i.get_width(), i.get_height(), false, Image.FORMAT_RGBA8, d)


func surface(n: String) -> void:
	var from := "%s/raw/%s/" % [folder, n]
	var c := picture(from + "diff.jpg")
	if n in GREYED:
		c = greyed(c)
	mix(c, 3, picture(from + "disp.jpg"), 0)
	var small: Image = c.duplicate()
	small.resize(64, 64, Image.INTERPOLATE_TRILINEAR)
	var sum := Vector3.ZERO
	for y in 64:
		for x in 64:
			var p := small.get_pixel(x, y).srgb_to_linear()
			sum += Vector3(p.r, p.g, p.b) / 4096.0
	var nor := picture(from + "nor.jpg")
	var arm := picture(from + "arm.jpg")
	mix(nor, 2, arm, 1)
	mix(nor, 3, arm, 0)
	pack(c, n + "_a", true)
	pack(nor, n + "_n", false)
	lock.lock()
	about[n] = {"mean": [sum.x, sum.y, sum.z]}
	lock.unlock()


func plant(n: String, jobs: Array) -> void:
	var from := "%s/raw/%s/" % [folder, n]
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(from + n + ".gltf", state) != OK:
		push_error(n)
		return
	var scene := doc.generate_scene(state)
	var j := state.json
	var names := []                                           # the pictures of each material
	for m in j["materials"]:
		var base: Dictionary = m["pbrMetallicRoughness"]
		var file := func(t: Dictionary) -> String: return j["images"][j["textures"][t["index"]]["source"]]["uri"].get_file() if t else ""
		names.append([m["name"], file.call(base.get("baseColorTexture", {})), file.call(m.get("normalTexture", {})), file.call(base.get("metallicRoughnessTexture", {}))])
	for k in names:
		var alpha := ""
		for f in DirAccess.get_files_at(from):
			if f.begins_with("alpha_") and (names.size() == 1 or String(k[0]).contains(f.trim_prefix("alpha_").get_slice("_", 0).to_lower())):
				alpha = f
		var called: String = k[0]                            # types, since the jobs run side by side (CLAUDE.md: Threads)
		var colour: String = k[1]
		var relief: String = k[2]
		var rough: String = k[3]
		jobs.append(func():
			var c := picture(from + "textures/" + colour)
			if alpha:
				mix(c, 3, picture(from + alpha), 0)
				c.fix_alpha_edges()
			var nor := picture(from + "textures/" + relief)
			mix(nor, 2, picture(from + "textures/" + rough), 1)
			pack(c, called + "_a", true)
			pack(nor, called + "_n", false))
	var groups := {}                                          # bark and leaves of one plant belong together
	for m in scene.find_children("*", "MeshInstance3D", true, false):
		var key := String(m.name).replace("_bark", "").replace("_leaves", "")
		groups.get_or_add(key, []).append(m)
	var list := []
	for key in groups:
		var made := ImporterMesh.new()
		var low := Vector3(INF, INF, INF)
		var used := []
		for m in groups[key]:
			for s in m.mesh.get_surface_count():
				var d: Array = m.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = d[Mesh.ARRAY_VERTEX]
				var b: Basis = m.global_transform.basis if m.is_inside_tree() else m.transform.basis
				var norm: PackedVector3Array = d[Mesh.ARRAY_NORMAL]
				for i in v.size():
					v[i] = b * v[i]
					norm[i] = (b * norm[i]).normalized()
					low = low.min(v[i])
				d[Mesh.ARRAY_VERTEX] = v
				d[Mesh.ARRAY_NORMAL] = norm
				var bare: Array = []
				bare.resize(Mesh.ARRAY_MAX)
				for part in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
					bare[part] = d[part]
				var mat: String = m.mesh.surface_get_material(s).resource_name
				made.add_surface(Mesh.PRIMITIVE_TRIANGLES, bare, [], {}, null, mat)
				used.append(mat)
		made.generate_lods(40.0, 0.0, [])
		var mesh: ArrayMesh = made.get_mesh()
		var title := "%s_%d" % [n, list.size() + 1]
		var tris := []
		for s in made.get_surface_count():
			tris.append([made.get_surface_arrays(s)[Mesh.ARRAY_INDEX].size() / 3, range(made.get_surface_lod_count(s)).map(func(l): return made.get_surface_lod_indices(s, l).size() / 3)])
		ResourceSaver.save(mesh, "%s/%s.res" % [folder, title], ResourceSaver.FLAG_COMPRESS)
		list.append({"mesh": title, "skins": used, "high": mesh.get_aabb().size.y, "wide": maxf(mesh.get_aabb().size.x, mesh.get_aabb().size.z), "low": low.y})
		print(title, " ", used, " ", tris, " ", mesh.get_aabb().size)
	about[n] = {"plants": list}
	scene.free()
