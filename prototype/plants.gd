extends Node3D
## What grows: grass near the player, scanned plants and stones where the ground is green, ferns in place of the original's fern cards, and real
## leaves on its palms. All of it stands on the ground of the map and has the light the map has painted there. Nothing here stops anybody.

const CELL := 8.0
const BED := 32.0
const WIND := """
global uniform vec4 walker;
global uniform vec4 wheels;
global uniform vec4 wheels_way;
float under_car(vec3 root) {                                   // pressed down where a car stands
	vec2 d = root.xz - wheels.xy;
	vec2 q = abs(vec2(dot(d, wheels_way.xy), dot(d, vec2(-wheels_way.y, wheels_way.x)))) - wheels_way.zw;
	return (1.0 - smoothstep(0.0, 0.3, max(q.x, q.y))) * step(abs(root.y - wheels.z), 1.8);
}
vec3 blown(vec3 v, vec3 root, float rise, float t) {
	float gust = sin(dot(root.xz, vec2(0.11, 0.07)) - t * 0.9) * 0.5 + 0.5;
	vec2 a = vec2(sin(t * 1.7 + root.x * 0.9 + root.z * 0.6), cos(t * 1.3 + root.z * 0.8 - root.x * 0.4));
	v.xz += (a * 0.35 + vec2(0.8, 0.5) * gust) * rise * rise;
	return v;
}
"""
const GRASS := """shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
global uniform float baked_light;
uniform float reach = 38.0;
varying vec3 light;
varying float up;
varying float own;
""" + WIND + """
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz + mat3(MODEL_MATRIX) * vec3(UV2.x, 0.0, UV2.y);
	float far = distance(root, CAMERA_POSITION_WORLD);
	light = INSTANCE_CUSTOM.rgb;
	up = UV.y;
	own = fract(UV.x + INSTANCE_CUSTOM.a);
	vec3 v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v = mix(root, v, 1.0 - smoothstep(reach * 0.6, reach, far + own * 5.0));          // it goes into the ground, blade by blade
	v += (v - vec3(root.x, v.y, root.z)) * smoothstep(8.0, reach, far) * 0.9;           // fewer pixels: wider blades
	float high = max(v.y - root.y, 0.0);
	v = blown(v, root, sqrt(high) * 0.55 * sqrt(up), TIME);
	vec2 off = v.xz - walker.xy;
	float near = (1.0 - smoothstep(0.15, 0.75, length(off))) * step(abs(root.y - walker.z), 1.0);
	v.xz += normalize(off + 0.001) * near * high * 0.9;
	v.y -= near * high * 0.6;
	v = mix(v, root, under_car(root) * 0.93);
	v = mix(root, v, smoothstep(0.55, 1.3, distance(root + vec3(0.0, 0.25, 0.0), CAMERA_POSITION_WORLD)));      // not into the lens
	VERTEX = (VIEW_MATRIX * vec4(v, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(mat3(MODEL_MATRIX) * NORMAL * 0.45 + vec3(0.0, 1.0, 0.0)));
	MODELVIEW_MATRIX = mat4(1.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
}
void fragment() {
	vec3 c = mix(vec3(0.012, 0.028, 0.008), mix(vec3(0.06, 0.125, 0.026), vec3(0.13, 0.15, 0.04), own * own * own), up);
	ALBEDO = c;
	ROUGHNESS = 0.55;
	SPECULAR = 0.25;
	BACKLIGHT = c * 0.7;
	AO = mix(0.35, 1.0, up);
	AO_LIGHT_AFFECT = 0.6;
	EMISSION = c * light * AO * baked_light * 1.1;
}
"""
const PLANT := """shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float baked_light;
uniform sampler2D scan_a : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D scan_n : filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(1.0);
uniform float soft = 1.0;
uniform float cut = 0.4;
varying vec3 light;
varying float high;
""" + WIND + """
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	light = INSTANCE_CUSTOM.rgb;
	high = max(v.y - root.y, 0.0);
	v = blown(v, root, min(high, 1.6) * 0.16 * soft, TIME);
	vec2 off = v.xz - walker.xy;
	float near = (1.0 - smoothstep(0.2, 0.8, length(off))) * step(abs(root.y - walker.z), 1.2) * soft;
	v.xz += normalize(off + 0.001) * near * min(high, 0.6) * 0.5;
	v.y = mix(v.y, root.y, under_car(root) * soft * 0.92);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(v, 1.0)).xyz;
}
void fragment() {
	vec4 t = texture(scan_a, UV), n = texture(scan_n, UV);
	if (cut > 0.0) { ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = cut; }
	if (!IN_SHADOW_PASS && smoothstep(0.35, 1.0, length(VERTEX)) < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) + 0.001) { discard; }
	NORMAL_MAP = vec3(n.xy, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	vec3 c = t.rgb * tint;
	ALBEDO = c;
	ROUGHNESS = clamp(n.z, 0.35, 1.0);
	SPECULAR = 0.35;
	BACKLIGHT = c * 0.6 * soft;
	AO = mix(0.45, 1.0, smoothstep(0.0, 0.35, high));
	AO_LIGHT_AFFECT = 0.5;
	EMISSION = c * light * AO * baked_light;
}
"""
# Small stones and fallen leaves near the player. A leaf has its shape from its place on the card, a stone its colour from where it lies.
const LOOSE := """shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
global uniform float baked_light;
uniform float reach = 18.0;
varying vec3 light;
varying float own;
varying float leaf;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	light = INSTANCE_CUSTOM.rgb;
	own = fract(INSTANCE_CUSTOM.a + COLOR.r * 7.31);
	leaf = COLOR.g;
	v = mix(root - vec3(0.0, 0.05, 0.0), v, 1.0 - smoothstep(reach * 0.65, reach, distance(root, CAMERA_POSITION_WORLD) + own * 4.0));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(v, 1.0)).xyz;
}
void fragment() {
	vec3 c;
	if (leaf > 0.5) {
		vec2 p = UV * 2.0 - 1.0;                                   // along and across
		float wide = (1.0 - p.x * p.x) * (0.62 - 0.22 * p.x);
		if (abs(p.y) > wide) { discard; }
		c = mix(vec3(0.075, 0.045, 0.02), vec3(0.045, 0.05, 0.018), step(0.72, own)) * mix(0.55, 1.35, fract(own * 13.7));
		c = mix(c, vec3(0.13, 0.09, 0.035), step(0.9, fract(own * 5.3)) * 0.8);
		c *= 0.6 * mix(0.7, 1.0, smoothstep(0.02, 0.09, abs(p.y)));
		BACKLIGHT = c * 0.3;
		ROUGHNESS = 0.72;
	} else {
		c = mix(vec3(0.06, 0.057, 0.05), vec3(0.13, 0.12, 0.1), fract(own * 9.1)) * mix(0.55, 1.05, clamp(UV.y, 0.0, 1.0));
		ROUGHNESS = 0.86;
	}
	ALBEDO = c;
	SPECULAR = 0.25;
	EMISSION = c * light * baked_light;
}
"""
# The leaves of the palms: no picture; each leaflet is there.
# Leaves of the palms (tools/trees.py). Corners: which leaf, how far out on the leaflet, how far out on the leaf, how old. From afar a leaf is a strip with its picture.
const PALM := """shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float baked_light;
instance uniform vec3 light = vec3(0.3);
uniform sampler2D strip : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool afar = false;
varying float own;
varying float tip;
varying float age;
varying float inner;
""" + WIND + """
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = COLOR.r; tip = COLOR.g; age = COLOR.a; inner = 1.0 - COLOR.b;
	float t = TIME;
	float loose = COLOR.b;                                     // how far out on the leaf
	v += (vec3(sin(t * 0.8 + root.x + own * 6.0), sin(t * 1.1 + own * 9.0) * 0.7, cos(t * 0.7 + root.z + own * 5.0)) * 0.2 + vec3(0.16, 0.0, 0.1) * sin(t * 0.35 + root.x * 0.05)) * loose * loose;
	v.y += sin(t * 2.7 + own * 40.0 + loose * 9.0) * 0.03 * tip;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(v, 1.0)).xyz;
}
void fragment() {
	float fold = abs(UV.x * 2.0 - 1.0), grey = mix(1.18, 0.86, smoothstep(0.0, 0.25, fold)) * mix(1.0, 1.14, smoothstep(0.4, 1.0, fold));
	if (afar) {
		vec4 p = texture(strip, UV);
		if (p.a * (1.0 + textureQueryLod(strip, UV).x * 0.3) < 0.4) { discard; }
		grey = p.r * 1.25;
	}
	float mine = fract(own * 7.3);
	vec3 c = mix(vec3(0.062, 0.1, 0.024), vec3(0.027, 0.056, 0.018), smoothstep(0.04, 0.38, age)) * mix(0.82, 1.2, mine);
	c = mix(c, vec3(0.085, 0.082, 0.026), smoothstep(0.62, 0.86, age) * 0.65 * mine + smoothstep(0.7, 1.0, tip) * 0.22);
	c = mix(c, vec3(0.105, 0.066, 0.034) * mix(0.7, 1.15, mine), smoothstep(0.9, 0.94, age));
	c *= grey;
	ALBEDO = c;
	ROUGHNESS = 0.62;                                          // smoother, and the moon turns whole leaves white
	SPECULAR = 0.2;
	BACKLIGHT = c * 0.7 * step(age, 0.9);
	float shut = mix(1.0, 0.5, inner * inner);                 // it is dark in the heart of a crown
	AO = shut; AO_LIGHT_AFFECT = 0.5;
	EMISSION = c * light * baked_light * shut * (0.75 + 0.5 * abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y));
}
"""
# Trunks and boughs. A palm has a ring where each leaf once was.
const WOOD := """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
global uniform float baked_light;
instance uniform vec3 light = vec3(0.3);
uniform sampler2D scan_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scan_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform vec2 laid = vec2(2.0, 0.8);
uniform float rings = 0.0;
uniform bool many = false;                                    // the light comes with each tree
varying vec3 lit;
varying vec3 at;
void vertex() {
	lit = many ? INSTANCE_CUSTOM.rgb : light;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = normalize(cross(vec3(0.02, 1.0, 0.03), NORMAL));
	BINORMAL = cross(NORMAL, TANGENT);
}
void fragment() {
	vec2 uv = UV * laid;
	vec4 c = texture(scan_a, uv), n = texture(scan_n, uv);
	float slow = texture(scan_a, uv * vec2(1.0, 0.13) + 0.3).r;
	float ring = fract(UV.y * 5.5 + slow * 0.9), scar = rings * smoothstep(0.72, 0.9, ring) * (1.0 - smoothstep(0.93, 1.0, ring));
	vec3 b = c.rgb * tint * mix(0.75, 1.2, slow) * (1.0 - scar * 0.45);
	b = mix(b, vec3(0.034, 0.045, 0.02), smoothstep(1.6, 0.1, UV.y) * 0.45 * rings);      // moss on the foot
	ALBEDO = b;
	NORMAL_MAP = vec3(n.xy + vec2(0.0, scar * 0.18), 1.0);
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = clamp(n.z, 0.6, 1.0);
	SPECULAR = 0.3;
	AO = COLOR.r; AO_LIGHT_AFFECT = 0.6;
	EMISSION = b * lit * baked_light * COLOR.r;
}
"""
# The crown of a tall tree: cards with a leaf each. Corners: which leaf, how far out in the crown, how high.
const CANOPY := """shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float baked_light;
uniform sampler2D scan_a : source_color, filter_linear_mipmap_anisotropic;
varying vec3 lit;
varying float mine;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	lit = INSTANCE_CUSTOM.rgb; mine = INSTANCE_CUSTOM.a;
	float t = TIME;
	vec3 sway = vec3(sin(t * 0.55 + root.x), 0.0, cos(t * 0.47 + root.z)) * 0.1 * COLOR.b + vec3(sin(t * 1.9 + COLOR.r * 40.0), sin(t * 2.3 + COLOR.r * 70.0), cos(t * 1.7 + COLOR.r * 50.0)) * 0.035 * COLOR.g;
	VERTEX += sway;
}
void fragment() {
	vec4 p = texture(scan_a, UV);
	float a = p.a * (1.0 + textureQueryLod(scan_a, UV).x * 0.32);
	if (a < 0.42) { discard; }
	vec3 c = p.rgb * mix(vec3(0.62, 0.78, 0.55), vec3(0.86, 0.88, 0.56), mine) * mix(0.8, 1.15, fract(COLOR.r * 13.7));
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;                 // a crown is lit as a whole, not each leaf for itself
	ALBEDO = c;
	ROUGHNESS = 0.75;
	SPECULAR = 0.15;
	BACKLIGHT = c * 0.7;
	float open = mix(0.42, 1.1, smoothstep(0.35, 1.0, COLOR.g)) * mix(0.7, 1.1, COLOR.b);
	AO = open; AO_LIGHT_AFFECT = 0.5;
	EMISSION = c * lit * open * baked_light;
}
"""
## What grows on hills as a bush: name, share, how tall in metres (times 0.75 to 1.7), how far it is seen.
const BUSHES := [["shrub_02", 0.5, 1.25, 110.0], ["pachira_aquatica_01", 0.22, 1.7, 90.0], ["shrub_04", 0.14, 0.9, 65.0], ["fern_02", 0.14, 0.8, 55.0]]
const NEAR := [0.0, 20.0, 50.0, 105.0, 0.0]                   # where each version of a tall tree begins
## Which plants a bed has: name, share, size from and to, how far they are seen, at least this far from the ways people walk.
const KINDS := [
	["fern_02", 0.36, 1.3, 2.5, 75.0, 0.9], ["anthurium_botany_01", 0.17, 1.2, 2.2, 60.0, 0.9], ["calathea_orbifolia_01", 0.13, 1.3, 2.2, 55.0, 0.8],
	["pachira_aquatica_01", 0.07, 0.9, 1.7, 110.0, 1.6], ["shrub_04", 0.08, 2.0, 3.6, 60.0, 0.9], ["shrub_03", 0.05, 1.2, 2.0, 45.0, 0.6],
	["nettle_plant", 0.05, 2.2, 3.6, 40.0, 0.6], ["shrub_sorrel_01", 0.04, 2.0, 3.5, 25.0, 0.0], ["dry_branches_medium_01", 0.03, 0.8, 1.5, 50.0, 0.6], ["rock_moss_set_02", 0.03, 0.12, 0.45, 70.0, 0.9],
	["rock_moss_set_01", 0.035, 0.25, 0.8, 70.0, 0.9], ["bark_debris_01", 0.02, 0.5, 0.9, 30.0, 0.3], ["tree_stump_01", 0.006, 0.5, 0.8, 80.0, 1.6], ["dead_tree_trunk", 0.006, 0.7, 1.1, 90.0, 1.8]]
const GREEN := {"m02_gr_grass_01": 1.0, "m02_gr_grass_02": 0.7, "m02_wall_mine_06": 0.12, "m02_gr_rocks": 0.0}
var main: Node3D
var scans: RefCounted
var rng := RandomNumberGenerator.new()
var clump := FastNoiseLite.new()
var corners := PackedVector3Array()                       # the green triangles: three corners and lights each, and how green each corner is
var lights := PackedColorArray()
var green := PackedFloat32Array()
var stony := PackedFloat32Array()
var cells := {}                                            # which triangles are in a cell
var grown := {}                                            # the grass of a cell
var blades: Array[ArrayMesh] = []
var straw := ShaderMaterial.new()
var loose := ShaderMaterial.new()                          # small stones and leaves: their skin, their shapes, and what lies in each cell
var crumbs: Array[ArrayMesh] = []
var strewn := {}
var skins := {}
var ways := {}                                             # places of the map's paths, by cell
var reach := 38.0
var amount := 1.0
var shaders := {}
var hulls: Array[RID] = []
static var known := false


func _init() -> void:
	if not known:
		known = true
		RenderingServer.global_shader_parameter_add("walker", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, -1e6, 0))
		RenderingServer.global_shader_parameter_add("wheels", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, -1e6, 0))
		RenderingServer.global_shader_parameter_add("wheels_way", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1, 0, 1, 1))
	rng.seed = 7
	clump.seed = 3
	clump.frequency = 0.045
	clump.fractal_octaves = 3
	var codes := {"grass": GRASS, "plant": PLANT, "palm": PALM, "loose": LOOSE, "wood": WOOD, "canopy": CANOPY}
	for k in codes:
		shaders[k] = Shader.new()
		shaders[k].code = codes[k]
	straw.shader = shaders["grass"]
	loose.shader = shaders["loose"]


static func light_of(c: Color, by := 1.25, plus := 0.06) -> Vector3:
	return Vector3(pow(c.r * by + plus, 2.2), pow(c.g * by + plus, 2.2), pow(c.b * by + plus, 2.2))


# ---- where it is green

## A terrain: its layers say how green each corner is.
func terrain(m: MeshInstance3D, t: Dictionary, pictures: String) -> void:
	var covers := []
	for l in t["layers"]:
		var i := Image.load_from_file(pictures.path_join(l["cover"] + ".png"))
		var kind := 0.0
		for k in GREEN:
			if String(l["picture"]).to_lower().contains(k):
				kind = GREEN[k]
		covers.append([i, kind, String(l["picture"]).to_lower().contains("rocks")])
	gather(m, 0, func(uv: Vector2) -> Vector2:
		var out := Vector2(covers[0][1], 1.0 if covers[0][2] else 0.0)
		for k in range(1, covers.size()):
			var i: Image = covers[k][0]
			if i:
				var a := i.get_pixel(clampi(int(uv.x * i.get_width()), 0, i.get_width() - 1), clampi(int(uv.y * i.get_height()), 0, i.get_height() - 1)).a
				out = out.lerp(Vector2(covers[k][1], 1.0 if covers[k][2] else 0.0), a)
		return out)


func piece(m: MeshInstance3D, surface: int, picture: String) -> void:
	var low := picture.to_lower()
	for k in ["m02_gr_grass_01", "m02_gr_grass_02", "m02_wall_mine_06"]:
		if low.contains(k):
			var v := Vector2(GREEN[k], 0.2)
			gather(m, surface, func(_uv: Vector2) -> Vector2: return v)


func gather(m: MeshInstance3D, surface: int, ask: Callable) -> void:
	var d := m.mesh.surface_get_arrays(surface)
	var v: PackedVector3Array = d[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = d[Mesh.ARRAY_TEX_UV]
	var c: Variant = d[Mesh.ARRAY_COLOR]
	var index: PackedInt32Array = d[Mesh.ARRAY_INDEX]
	var by := m.global_transform
	var known_ := []
	var world := PackedVector3Array()
	for i in v.size():
		world.append(by * v[i])
		known_.append(ask.call(uv[i]) if uv.size() > i else Vector2.ZERO)
	for i in range(0, index.size() - 2, 3):
		var a := world[index[i]]
		var b := world[index[i + 1]]
		var e := world[index[i + 2]]
		var n := (b - a).cross(e - a)
		if absf(n.y) < 0.76 * n.length() or known_[index[i]].x + known_[index[i + 1]].x + known_[index[i + 2]].x < 0.05:
			var mid := (a + b + e) / 3.0                          # a hill: earth may lie on parts of it
			if absf(n.y) < 0.5 * n.length() or maxf(scans.turf(mid.x, mid.z), maxf(scans.turf((a.x + mid.x) * 0.5, (a.z + mid.z) * 0.5), maxf(scans.turf((b.x + mid.x) * 0.5, (b.z + mid.z) * 0.5), scans.turf((e.x + mid.x) * 0.5, (e.z + mid.z) * 0.5)))) < 0.1:
				continue
		var id := corners.size() / 3
		var low := Vector2(minf(a.x, minf(b.x, e.x)), minf(a.z, minf(b.z, e.z)))
		var top := Vector2(maxf(a.x, maxf(b.x, e.x)), maxf(a.z, maxf(b.z, e.z)))
		for x in range(floori(low.x / CELL), floori(top.x / CELL) + 1):
			for z in range(floori(low.y / CELL), floori(top.y / CELL) + 1):
				cells.get_or_add(Vector2i(x, z), PackedInt32Array()).append(id)
		for k in 3:
			var q := index[i + k]
			corners.append(world[q])
			lights.append(c[q] if c else Color(0.4, 0.4, 0.4))
			green.append(known_[q].x)
			stony.append(known_[q].y)


## A place in a cell on one of its triangles: [where, its light, how green, how stony, which way is up], or nothing.
func spot(cell: Vector2i, size: float) -> Array:
	var x := (cell.x + rng.randf()) * size
	var z := (cell.y + rng.randf()) * size
	for id in cells.get(Vector2i(floori(x / CELL), floori(z / CELL)), PackedInt32Array()):
		var a := corners[id * 3]
		var b := corners[id * 3 + 1]
		var e := corners[id * 3 + 2]
		var area := (b.x - a.x) * (e.z - a.z) - (e.x - a.x) * (b.z - a.z)
		if absf(area) < 1e-5:
			continue
		var s := ((x - a.x) * (e.z - a.z) - (e.x - a.x) * (z - a.z)) / area
		var t := ((b.x - a.x) * (z - a.z) - (x - a.x) * (b.z - a.z)) / area
		if s < 0 or t < 0 or s + t > 1:
			continue
		var r := 1.0 - s - t
		var i: int = id * 3
		var y := a.y * r + b.y * s + e.y * t
		if scans.wide_ > 0 and absf(scans.height(x, z) - y) < 3.6:      # the finer ground lies a little higher or lower, on a hill much
			y = scans.height(x, z)
		var turf: float = scans.turf(x, z)
		if (b - a).cross(e - a).normalized().abs().y < 0.76 and turf < 0.25:
			return []
		return [Vector3(x, y, z), lights[i] * r + lights[i + 1] * s + lights[i + 2] * t, maxf(green[i] * r + green[i + 1] * s + green[i + 2] * t, turf * 0.8),
			stony[i] * r + stony[i + 1] * s + stony[i + 2] * t, (b - a).cross(e - a).normalized()]
	return []


## Whether nothing lies on the ground there: a slab, a stair, a house.
func bare(at: Vector3, over := 2.2) -> bool:
	var ask := PhysicsRayQueryParameters3D.create(at + Vector3.UP * over, at + Vector3.DOWN * 0.3, 1)
	ask.exclude = hulls                                       # a car drives away again
	var hit := get_world_3d().direct_space_state.intersect_ray(ask)
	return hit.is_empty() or absf(hit["position"].y - at.y) < 0.12


# ---- grass

func blade_mesh(count: int, wide: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	for k in count:
		var root := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 0.34
		var out := Vector3(root.x, 0, root.y)
		var way := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var side := way.cross(Vector3.UP) * wide * rng.randf_range(0.7, 1.3)
		var high := rng.randf_range(0.14, 0.42)
		var bend := rng.randf_range(0.15, 0.65) * high
		var own := rng.randf()
		var first := v.size()
		for s in [0.0, 0.45, 0.8]:
			var mid: Vector3 = out + Vector3.UP * high * (s - 0.12 * s * s) + way * bend * s * s
			var w: float = 1.0 - float(s) * 0.55
			for e in [-1.0, 1.0]:
				v.append(mid + side * w * e)
				n.append((way * -0.7 + side.normalized() * e * 0.5).normalized())
				uv.append(Vector2(own, s))
				uv2.append(root)
		v.append(out + Vector3.UP * high * 0.88 + way * bend)
		n.append(way * -1.0)
		uv.append(Vector2(own, 1.0))
		uv2.append(root)
		for q in [0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4, 4, 5, 6]:
			index.append(first + q)
	var d := []
	d.resize(Mesh.ARRAY_MAX)
	d[Mesh.ARRAY_VERTEX] = v
	d[Mesh.ARRAY_NORMAL] = n
	d[Mesh.ARRAY_TEX_UV] = uv
	d[Mesh.ARRAY_TEX_UV2] = uv2
	d[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d)
	return m


func sow(cell: Vector2i) -> MultiMeshInstance3D:
	rng.seed = hash(cell) + 11
	var found := []
	for i in int(CELL * CELL * 7.0 * amount):
		var s := spot(cell, CELL)
		if s.is_empty():
			continue
		var lush := clampf(clump.get_noise_2d(s[0].x * 2.0, s[0].z * 2.0) * 1.4 + 0.75, 0.12, 1.0)
		if scans.wide_ > 0:                                        # hardly any on a path or on bare earth, more at the foot of things
			var g: Vector4 = scans.signs(s[0].x, s[0].z)
			lush = clampf(lush * (1.0 - 0.94 * maxf(smoothstep(0.3, 0.7, g.y), smoothstep(0.52, 0.72, g.w))) + g.x * 0.25, 0.0, 1.0)
		if rng.randf() < s[2] * lush and bare(s[0]):
			s.append(lush)
			found.append(s)
	if found.is_empty():
		return null
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = blades[absi(cell.x + cell.y * 3) % blades.size()]
	many.instance_count = found.size()
	for i in found.size():
		var s: Array = found[i]
		var up: Vector3 = (s[4] if s[4].y > 0 else -s[4])
		var lean := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU)
		many.set_instance_transform(i, Transform3D(lean.scaled(Vector3(1.0, rng.randf_range(0.6, 1.25) * lerpf(0.55, 1.15, s[5]), 1.0)), s[0] - up * 0.02))
		var l := light_of(s[1])
		many.set_instance_custom_data(i, Color(l.x, l.y, l.z, rng.randf()))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = straw
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 0.6
	add_child(node)
	return node


func add_quad(d: Array, a: Vector3, b: Vector3, c: Vector3, e: Vector3, n: Vector3, colour: Color, uv: Array) -> void:
	var first: int = d[Mesh.ARRAY_VERTEX].size()
	for i in 4:
		d[Mesh.ARRAY_VERTEX].append([a, b, c, e][i])
		d[Mesh.ARRAY_NORMAL].append(n)
		d[Mesh.ARRAY_COLOR].append(colour)
		d[Mesh.ARRAY_TEX_UV].append(uv[i])
	for i in [0, 1, 2, 0, 2, 3]:
		d[Mesh.ARRAY_INDEX].append(first + i)


func empty() -> Array:
	var d := []
	d.resize(Mesh.ARRAY_MAX)
	d[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	d[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	d[Mesh.ARRAY_COLOR] = PackedColorArray()
	d[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	d[Mesh.ARRAY_INDEX] = PackedInt32Array()
	return d


## A handful of leaves, each bent along its middle.
func leaves_mesh(count: int) -> ArrayMesh:
	var d := empty()
	for k in count:
		var r := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 0.42
		var by := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_euler(Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35)))
		var long := rng.randf_range(0.018, 0.045)
		var at := Vector3(r.x, rng.randf_range(0.006, 0.026), r.y)
		var c := Color(rng.randf(), 1.0, 0)
		var curl := rng.randf_range(0.1, 0.5) * long
		var up := by * Vector3.UP
		for s in [0.0, 0.5]:
			var x0: float = (s * 2.0 - 1.0) * long
			var x1: float = x0 + long
			var y0 := curl if s == 0.0 else 0.0
			var y1 := 0.0 if s == 0.0 else curl
			add_quad(d, at + by * Vector3(x0, y0, -long), at + by * Vector3(x1, y1, -long), at + by * Vector3(x1, y1, long), at + by * Vector3(x0, y0, long), (up + by * Vector3.RIGHT * (0.3 if s == 0.0 else -0.3)).normalized(), c,
				[Vector2(s, 0), Vector2(s + 0.5, 0), Vector2(s + 0.5, 1), Vector2(s, 1)])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d)
	return m


## A few small stones, no two of one shape.
func stones_mesh(count: int) -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 5
	ball.rings = 2
	var shape := ball.get_mesh_arrays()
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in count:
		var r := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 0.45
		var size := lerpf(0.008, 0.045, pow(rng.randf(), 3.0))
		var by := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size * rng.randf_range(0.8, 1.5), size * rng.randf_range(0.45, 0.8), size))
		var own := rng.randf()
		var seed_ := rng.randf() * 90.0
		for i in shape[Mesh.ARRAY_INDEX]:
			var v: Vector3 = shape[Mesh.ARRAY_VERTEX][i]
			var bump := 1.0 + 0.28 * sin(v.x * 4.1 + seed_) * cos(v.z * 3.7 + seed_ * 1.7) + 0.16 * sin(v.y * 6.0 + seed_)
			made.set_color(Color(own, 0, 0))
			made.set_uv(Vector2(0, v.y * 0.5 + 0.5))
			made.add_vertex(Vector3(r.x, size * 0.22, r.y) + by * (v * bump))
	made.generate_normals()
	return made.commit()


func strew(cell: Vector2i) -> Node3D:
	rng.seed = hash(cell) + 77
	var found := [[], []]
	for i in int(CELL * CELL * 2.6 * amount):
		var s := spot(cell, CELL)
		if s.is_empty() or s[2] < 0.05:
			continue
		var g: Vector4 = scans.signs(s[0].x, s[0].z)
		var trod := maxf(smoothstep(0.3, 0.7, g.y), smoothstep(0.52, 0.72, g.w))
		var leaf := clampf(g.x * 0.8 + (g.z - 0.5) * 0.9 + 0.14, 0.0, 0.9)
		if rng.randf() < maxf(leaf, trod * 0.42) and bare(s[0]):
			found[0 if rng.randf() < leaf / (leaf + trod * 0.42 + 0.001) else 1].append(s)
	var out := Node3D.new()
	add_child(out)
	for k in 2:
		if found[k].is_empty():
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = crumbs[k * 3 + absi(cell.x + cell.y * 2) % 3]
		many.instance_count = found[k].size()
		for i in many.instance_count:
			var s: Array = found[k][i]
			var up: Vector3 = s[4] if s[4].y > 0 else -s[4]
			many.set_instance_transform(i, Transform3D((Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU)).scaled(Vector3.ONE * rng.randf_range(0.75, 1.35)), s[0]))
			var l := light_of(s[1])
			many.set_instance_custom_data(i, Color(l.x, l.y, l.z, rng.randf()))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = loose
		node.visibility_range_end = 18.0 + CELL
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.add_child(node)
	return out


func _process(_delta: float) -> void:
	var c := get_viewport().get_camera_3d()
	if c == null or not main.player:
		return
	var p: Vector3 = main.player.global_position
	RenderingServer.global_shader_parameter_set("walker", Vector4(p.x, p.z, p.y, 0.0))
	var car: Node3D = null
	for one in main.cars:
		if is_instance_valid(one) and (car == null or one.global_position.distance_squared_to(p) < car.global_position.distance_squared_to(p)):
			car = one
	if car:
		var ahead := -car.global_basis.z
		RenderingServer.global_shader_parameter_set("wheels", Vector4(car.global_position.x, car.global_position.z, car.global_position.y, 0.0))
		RenderingServer.global_shader_parameter_set("wheels_way", Vector4(ahead.x, ahead.z, car.long * 0.55, car.broad * 0.6))
	if amount <= 0.0 or blades.is_empty():
		return
	var at := c.global_position
	var here := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	var far := ceili(reach / CELL)
	for n in 3:                                                # the nearest that are missing
		if not next(at, here, far):
			break
	if scans.wide_ > 0 and not crumbs.is_empty():
		var made := false
		for ring in ceili(18.0 / CELL) + 1:                     # one more cell in a picture, from near to far
			for x in range(-ring, ring + 1):
				for z in range(-ring, ring + 1):
					var cell := here + Vector2i(x, z)
					if maxi(absi(x), absi(z)) == ring and not made and not strewn.has(cell) and cells.has(cell):
						strewn[cell] = strew(cell)
						made = true
			if made:
				break
		for cell in strewn.keys():
			if Vector2(cell - here).length() > 5:
				strewn[cell].queue_free()
				strewn.erase(cell)
	for cell in grown.keys():
		if Vector2(cell - here).length() > far + 4:
			if grown[cell]:
				grown[cell].queue_free()
			grown.erase(cell)


func next(at: Vector3, here: Vector2i, far: int) -> bool:
	var best := Vector2i.ZERO
	var near := INF
	for x in range(here.x - far, here.x + far + 1):
		for z in range(here.y - far, here.y + far + 1):
			var cell := Vector2i(x, z)
			var d := Vector2(at.x, at.z).distance_to((Vector2(cell) + Vector2.ONE * 0.5) * CELL)
			if d < reach + CELL * 0.7 and not grown.has(cell) and cells.has(cell) and d < near:
				near = d
				best = cell
	if near < INF:
		grown[best] = sow(best)
	return near < 14.0


# ---- plants

func skin(name_: String) -> ShaderMaterial:
	if not skins.has(name_):
		var m := ShaderMaterial.new()
		m.shader = shaders["plant"]
		m.set_shader_parameter("scan_a", scans.texture(name_ + "_a"))
		m.set_shader_parameter("scan_n", scans.texture(name_ + "_n"))
		var hard := name_.contains("rock") or name_.contains("branches") or name_.contains("bark")
		m.set_shader_parameter("soft", 0.0 if hard else 1.0)
		m.set_shader_parameter("cut", 0.0 if hard else 0.4)
		m.set_shader_parameter("tint", Vector3(0.55, 0.6, 0.5) if hard else Vector3(0.5, 0.58, 0.5))
		skins[name_] = m
	return skins[name_]


func mesh_of(entry: Dictionary) -> Mesh:
	if not entry.has("ready"):
		var m: ArrayMesh = ResourceLoader.load(scans.folder.path_join(entry["mesh"] + ".res"), "", ResourceLoader.CACHE_MODE_IGNORE)
		for s in m.get_surface_count():
			m.surface_set_material(s, skin(entry["skins"][s]))
		entry["ready"] = m
	return entry["ready"]


func choose() -> Array:
	var r := rng.randf()
	for k in KINDS:
		r -= k[1]
		if r < 0:
			return k
	return KINDS[0]


## How far the nearest way of the map's people is.
func from_way(at: Vector3) -> float:
	var out := 9.0
	for x in [-1, 0, 1]:
		for z in [-1, 0, 1]:
			for p in ways.get(Vector2i(floori(at.x / 4.0) + x, floori(at.z / 4.0) + z), []):
				out = minf(out, Vector2(p.x - at.x, p.z - at.z).length())
	return out


func put(beds: Dictionary, kind: Array, at: Vector3, light: Vector3, up: Vector3) -> void:
	var list: Array = scans.about[kind[0]]["plants"]
	var bed := Vector2i(floori(at.x / BED), floori(at.z / BED))
	var entry: Dictionary = list[(absi(hash(bed)) + rng.randi() % 2) % list.size()]      # two shapes of a kind in a bed: each one costs the processor
	var size := rng.randf_range(kind[2], kind[3])
	var need: float = size * entry["wide"] * 0.48                # as large as there is room for
	var space := get_world_3d().direct_space_state
	var free := need
	var from := at + Vector3.UP * minf(0.35, size * entry["high"] * 0.6)
	for i in 6:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(need, 0, 0).rotated(Vector3.UP, i * TAU / 6.0), 1))
		if hit and absf(hit["normal"].y) < 0.7:
			free = minf(free, hit["position"].distance_to(from))
	var over := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * size * entry["high"], 1))
	if over:
		free = minf(free, need * from.distance_to(over["position"]) / (size * entry["high"]))
	size *= free / need
	if size < kind[2] * 0.4:
		return
	var lean := Basis(Quaternion(Vector3.UP, Vector3.UP.lerp(up, 0.6).normalized())) * Basis(Vector3.UP, rng.randf() * TAU)
	var key := [bed, entry["mesh"]]
	beds.get_or_add(key, {"entry": entry, "far": kind[4], "list": []})["list"].append([Transform3D(lean.scaled(Vector3.ONE * size), at - up * 0.03 * size), light])


## Once, when the ground can be felt.
func plant(cards: Array) -> void:
	if not scans.here():
		return
	for c in main.cars:
		hulls.append(c.hull.get_rid())
	var began := Time.get_ticks_msec()
	for n in 3:
		blades.append(blade_mesh(16, 0.0065))
	for n in 3:
		crumbs.append(leaves_mesh(14))
	for n in 3:
		crumbs.append(stones_mesh(9))
	for a in main.actors.values():
		if a["class"] in ["PathNode", "PlayerStart"] and a["properties"].has("Location"):
			var p: Vector3 = main.place(a["properties"]["Location"])
			ways.get_or_add(Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)), []).append(p)
	var beds := {}
	rng.seed = 23
	for cell in cells:
		for i in int(CELL * CELL * 0.55):
			var s := spot(cell, CELL)
			if s.is_empty() or s[2] < 0.2:
				continue
			var patch := clump.get_noise_2d(s[0].x, s[0].z)
			var edge: float = 4.0 * s[3] * (1.0 - s[3])                # where grass meets rock
			if scans.wide_ > 0:
				var g: Vector4 = scans.signs(s[0].x, s[0].z)
				edge = maxf(edge, g.x)
				if g.y > 0.45 or g.w > 0.7 and rng.randf() < 0.8:
					continue
			if rng.randf() > (smoothstep(0.02, 0.4, patch) * 0.34 + 0.02 + edge * 0.16) * s[2]:
				continue
			var kind := choose()
			if (kind[5] > 0 and from_way(s[0]) < kind[5]) or not bare(s[0]):
				continue
			put(beds, kind, s[0], light_of(s[1]), s[4] if s[4].y > 0 else -s[4])
	var grown_ := 0
	woods(beds)
	for card in cards:                                        # the original's flat ferns
		var m: MeshInstance3D = card
		var box := m.get_aabb()
		var c: Variant = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var mean := Color(0, 0, 0)
		for i in c.size() if c else 0:
			mean += c[i] / c.size()
		m.hide()
		for i in 34:
			var r := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 0.46
			var at := m.global_transform * (box.get_center() + Vector3(r.x * box.size.x, 0, r.y * box.size.z))
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.6, at + Vector3.DOWN * 2.5, 1))
			if hit and hit["normal"].y > 0.6:
				put(beds, KINDS[[0, 0, 0, 1, 1, 2, 4][rng.randi() % 7]], hit["position"], light_of(mean, 2.0, 0.1), hit["normal"])
	for key in beds:
		var bed: Dictionary = beds[key]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = mesh_of(bed["entry"])
		many.instance_count = bed["list"].size()
		for i in many.instance_count:
			many.set_instance_transform(i, bed["list"][i][0])
			var l: Vector3 = bed["list"][i][1]
			many.set_instance_custom_data(i, Color(l.x, l.y, l.z, rng.randf()))
		grown_ += many.instance_count
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.visibility_range_end = bed["far"] + BED * 0.7
		node.lod_bias = 0.6
		node.add_to_group("plants")
		if key.size() > 2:
			node.add_to_group("bushes")
			node.lod_bias = 0.22
		add_child(node)
	print("grows: %d plants in %d beds, %d green triangles, in %d ms" % [grown_, beds.size(), corners.size() / 3, Time.get_ticks_msec() - began])


# ---- palms and trees

func shapes(file: String) -> Dictionary:
	var out := {}
	var scene: Node3D = main.load_scene(file) if FileAccess.file_exists(file) else null
	if scene:
		for m in scene.find_children("*", "MeshInstance3D", true, false):
			out[String(m.name)] = m.mesh
		scene.free()
	return out


func wood(name_: String, tint: Vector3, laid: Vector2, rings: float, many: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shaders["wood"]
	m.set_shader_parameter("scan_a", scans.texture(name_ + "_a"))
	m.set_shader_parameter("scan_n", scans.texture(name_ + "_n"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("laid", laid)
	m.set_shader_parameter("rings", rings)
	m.set_shader_parameter("many", many)
	return m


## All palms of the original are one and the same group of three. Its lines are kept (it still stops people and shots), what is drawn comes from tools/trees.py.
func palms(list: Array) -> void:
	var made := shapes(main.content.path_join("palms.glb")) if list else {}
	if made.is_empty():
		return
	var bark := wood("palm_bark", Vector3(0.8, 0.82, 0.66), Vector2(3.0, 0.7), 1.0, false)
	var near := ShaderMaterial.new()
	near.shader = shaders["palm"]
	var afar: ShaderMaterial = near.duplicate()
	var strip := Image.load_from_file(main.content.path_join("palm_leaf.png"))
	strip.generate_mipmaps()
	afar.set_shader_parameter("strip", ImageTexture.create_from_image(strip))
	afar.set_shader_parameter("afar", true)
	for i in list.size():
		var m: MeshInstance3D = list[i][0]
		var c: Variant = m.mesh.surface_get_arrays(list[i][1])[Mesh.ARRAY_COLOR]
		var mean := Color(0, 0, 0)
		for k in c.size() if c else 0:
			mean += c[k] / c.size()
		var light := light_of(mean, 2.0, 0.1)
		var kind := "palm%d_" % (i % 3)
		m.mesh = made[kind + "trunk"]
		m.set_surface_override_material(0, bark)
		m.set_instance_shader_parameter("light", light)
		for k in 3:                                            # from near, from afar, and what throws the shadow while it is near
			var top := MeshInstance3D.new()
			top.mesh = made[kind + ("near" if k == 0 else "far")]
			top.material_override = near if k == 0 else afar
			top.set_instance_shader_parameter("light", light)
			top.extra_cull_margin = 1.0
			top.visibility_range_begin = 30.0 if k == 1 else 0.0
			top.visibility_range_end = [30.0, m.visibility_range_end, 70.0][k]
			top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if k == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			top.add_to_group("crowns")
			m.add_child(top)


## The light the ground has at a place.
func lit(x: float, z: float) -> Vector3:
	for id in cells.get(Vector2i(floori(x / CELL), floori(z / CELL)), PackedInt32Array()):
		var i: int = id * 3
		if Geometry2D.point_is_inside_triangle(Vector2(x, z), Vector2(corners[i].x, corners[i].z), Vector2(corners[i + 1].x, corners[i + 1].z), Vector2(corners[i + 2].x, corners[i + 2].z)):
			return light_of((lights[i] + lights[i + 1] + lights[i + 2]) / 3.0)
	return light_of(Color(0.32, 0.4, 0.5))


## A group of trees of one shape. list: [where, its light].
func stand(shape: Mesh, list: Array, skin_: Material) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = shape
	many.instance_count = list.size()
	for i in list.size():
		many.set_instance_transform(i, list[i][0])
		many.set_instance_custom_data(i, Color(list[i][1].x, list[i][1].y, list[i][1].z, fmod(absf(list[i][0].origin.x) * 7.13, 1.0)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = skin_
	node.add_to_group("trees")
	add_child(node)
	return node


## What tools/ground.py has planted on the hills. Bushes go into the beds with the other plants.
func woods(beds: Dictionary) -> void:
	var file: String = main.content.path_join(main.MAP + "/woods.json")
	if not FileAccess.file_exists(file):
		return
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	for b in all["bush"]:
		var at := Vector3(b[0], b[1], b[2])
		var bed := Vector2i(floori(at.x / BED), floori(at.z / BED))
		var r := fmod(absi(hash([bed, rng.randi() % 2])) * 0.000137, 1.0)      # two kinds in a bed
		var kind: Array = BUSHES[0]
		for k in BUSHES:
			r -= k[1]
			if r < 0.0:
				kind = k
				break
		if not scans.about.has(kind[0]):
			continue
		var plants: Array = scans.about[kind[0]]["plants"]
		var entry: Dictionary = plants[absi(hash(bed)) % plants.size()]
		var size: float = kind[2] * b[3] / maxf(entry["high"], 0.2)
		var turn := Basis(Quaternion(Vector3.UP, Vector3(b[5], 1.0, b[6]).normalized())) * Basis(Vector3.UP, b[4])
		var afar: bool = absi(hash(at)) % 5 < 2                   # two of five are seen from afar, the others only from near
		beds.get_or_add([bed, entry["mesh"], afar], {"entry": entry, "far": kind[3] if afar else kind[3] * 0.4, "list": []})["list"].append([Transform3D(turn.scaled(Vector3.ONE * size), at), lit(at.x, at.z)])
	var made := shapes(scans.folder.path_join("canopy.glb"))
	if made.is_empty():
		return
	var bark := wood("jacaranda_tree_trunk", Vector3(0.62, 0.6, 0.55), Vector2(5.0, 0.35), 0.0, true)
	var leaves := ShaderMaterial.new()
	leaves.shader = shaders["canopy"]
	leaves.set_shader_parameter("scan_a", scans.texture("jacaranda_tree_leaves_a"))
	var groups := {}
	var firm := StaticBody3D.new()
	firm.set_meta("stuff", "wood")
	add_child(firm)
	for t in all["tree"]:
		var at := Vector3(t[0], t[1], t[2])
		var turn := Basis(Quaternion(Vector3.UP, Vector3(t[5], 1.0, t[6]).normalized())) * Basis(Vector3.UP, t[4])
		groups.get_or_add(Vector2i(floori(at.x / 24.0), floori(at.z / 24.0)), []).append([Transform3D(turn.scaled(Vector3.ONE * t[3]), at), lit(at.x, at.z)])
		var stem := CollisionShape3D.new()
		stem.shape = CylinderShape3D.new()
		stem.shape.radius = 0.75 * t[3]
		stem.shape.height = 4.0 * t[3]
		firm.add_child(stem)
		stem.position = at + Vector3.UP * 2.0 * t[3]
	for g in groups.values():
		for part in ["wood", "leaves"]:
			var skin_ := bark if part == "wood" else leaves
			for step in 4:
				var node := stand(made["canopy%d_%s" % [step, part]], g, skin_)
				node.visibility_range_begin = NEAR[step]
				node.visibility_range_end = NEAR[step + 1]
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var dark := stand(made["canopy2_%s" % part], g, skin_)      # a coarser version throws the shadow
			dark.visibility_range_end = 70.0
			dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	print("on the hills: %d trees, %d bushes" % [all["tree"].size(), all["bush"].size()])


func level(q: Dictionary) -> void:
	amount = q.get("grass", 1.0)
	reach = q.get("reach", 38.0)
	straw.set_shader_parameter("reach", reach)
	for n in get_tree().get_nodes_in_group("plants"):
		n.visible = amount > 0.0
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q.get("cast", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for cell in grown:
		if grown[cell]:
			grown[cell].queue_free()
	grown.clear()
	for cell in strewn:
		strewn[cell].queue_free()
	strewn.clear()
