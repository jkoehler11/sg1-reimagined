extends RefCounted
## Scanned surfaces (content/free, see tools/fetch_free.py) on the shapes of the game. The original's picture says which colour a place has and, where it
## shows blocks, carvings or paint, still shows them; the scan gives grain, cracks, relief, shade and gloss. A scan is laid on from the three sides of the
## world, by metres, so nothing is stretched and all pieces have the same grain.

const Pictures := preload("res://pictures.gd")

## Part of a picture's name: scan, metres it covers, how much of the picture stays sharp, strength of the scan's colour, strength of its relief, moss on top.
const RULES := {
	"m02_gr_rocks": ["lichen_rock", 3.4, 0.0, 1.0, 1.5, 0.8],
	"m02_wall_mine_02": ["rock_face_03", 3.0, 0.0, 1.0, 1.4, 0.0],
	"m13_gr_rock01": ["rock_face_03", 2.6, 0.0, 1.0, 1.4, 0.0],
	"m02_gr_grass_01": ["forrest_ground_01", 2.2, 0.0, 1.0, 1.3, 0.0],
	"m02_gr_grass_02": ["brown_mud_leaves_01", 1.7, 0.35, 0.9, 1.3, 0.0],
	"m02_wall_mine_06": ["rock_boulder_dry", 1.3, 1.0, 0.75, 0.9, 0.0],
	"m02_rockwall": ["rock_boulder_dry", 1.5, 1.0, 0.8, 0.9, 0.35],
	"m02_wall_": ["rock_boulder_dry", 1.4, 1.0, 0.75, 0.9, 0.0],
	"m02_stone": ["rock_boulder_dry", 1.2, 1.0, 0.75, 0.9, 0.3],
	"m02_column": ["rock_boulder_dry", 1.2, 1.0, 0.75, 0.9, 0.0],
	"m02_step": ["rock_boulder_dry", 1.4, 1.0, 0.75, 0.9, 0.0],
	"m02_corridor_frame": ["rock_boulder_dry", 1.4, 1.0, 0.7, 0.8, 0.0],
	"m13b_crystalwalls": ["rock_face_03", 2.2, 1.0, 0.5, 0.7, 0.0],
	"m13b_crystal_floor_02_dusty": ["rock_boulder_dry", 1.6, 1.0, 0.6, 0.8, 0.0],
	"m13_gr_mud": ["brown_mud_leaves_01", 1.6, 0.6, 0.8, 1.0, 0.0],
	"m02_tree_palm": ["palm_bark", 3.2, 0.0, 0.9, 0.9, 0.0],
	"m02_mine_lift": ["rusty_painted_metal", 1.4, 1.0, 0.9, 0.7, 0.0],
	"m02_drill": ["rusty_painted_metal", 1.6, 1.0, 0.6, 0.6, 0.0],
	"m02_tent": ["stretch_poplin", 0.5, 1.0, 0.6, 1.2, 0.0],
	"m02_bridge": ["green_metal_rust", 1.6, 1.0, 0.55, 0.3, 0.0, 0.4],
	"m02_metal": ["green_metal_rust", 1.6, 1.0, 0.8, 0.3, 0.0, 0.4],
	"m02_fence": ["green_metal_rust", 1.2, 1.0, 0.5, 0.3, 0.0, 0.4],
	"m02_floorbarrier": ["green_metal_rust", 1.2, 1.0, 0.5, 0.3, 0.0, 0.4],
	"m02_cable": ["green_metal_rust", 1.2, 1.0, 0.5, 0.3, 0.0, 0.3],
	"m02_ring_platform": ["green_metal_rust", 1.6, 1.0, 0.5, 0.3, 0.0, 0.4],
	"m02_jaffa_grid": ["green_metal_rust", 1.6, 1.0, 0.5, 0.3, 0.0, 0.4],
	"m02_jaffa_table": ["green_metal_rust", 1.2, 1.0, 0.5, 0.3, 0.0, 0.3],
	"m02_alarm": ["green_metal_rust", 1.2, 1.0, 0.5, 0.3, 0.0, 0.4],
	"m05_metal": ["green_metal_rust", 1.6, 1.0, 0.45, 0.3, 0.0, 0.4],
	"m05_elevator": ["green_metal_rust", 1.6, 1.0, 0.45, 0.3, 0.0, 0.3],
	"m05_walkway": ["green_metal_rust", 1.6, 1.0, 0.45, 0.3, 0.0, 0.3],
	"m05_navy_blue": ["green_metal_rust", 1.6, 1.0, 0.45, 0.3, 0.0, 0.2],
	"m05_silo": ["green_metal_rust", 1.6, 1.0, 0.45, 0.3, 0.0, 0.2],
	"m05_stargate": ["green_metal_rust", 1.6, 1.0, 0.45, 0.3, 0.0, 0.4],
	"m17_blastdoors": ["green_metal_rust", 1.6, 1.0, 0.5, 0.3, 0.0, 0.3],
	"m17_crate": ["green_metal_rust", 1.2, 1.0, 0.5, 0.3, 0.0, 0.2],
	"m05_gate": ["green_metal_rust", 1.6, 1.0, 0.45, 0.3, 0.0, 0.4],
	"gate_": ["green_metal_rust", 1.6, 1.0, 0.5, 0.3, 0.0, 0.45],
	"crystal_floor": ["rock_boulder_dry", 1.6, 1.0, 0.6, 0.8, 0.0],
	"crystal_pile_dirt": ["rock_boulder_dry", 1.2, 1.0, 0.6, 0.8, 0.0],
	"m13_overhang": ["rock_face_03", 2.2, 1.0, 0.7, 0.9, 0.0],
	"m13_tree_trunk": ["palm_bark", 2.0, 1.0, 0.7, 0.9, 0.0],
	"m13b_chest": ["green_metal_rust", 1.2, 1.0, 0.5, 0.3, 0.0, 0.3],
	"m13b_symbiote": ["green_metal_rust", 1.2, 1.0, 0.5, 0.3, 0.0, 0.3],
	"m05_strips": ["green_metal_rust", 1.4, 1.0, 0.25, 0.35, 0.0, 0.1],
	"m05_piping_red": [],                                      # stays plain: the scan only dulled its red
	"m05_piping": ["green_metal_rust", 1.2, 1.0, 0.35, 0.35, 0.0, 0.3],
	"m05_barracks_locker": ["green_metal_rust", 1.4, 1.0, 0.25, 0.3, 0.0, 0.2],
	"m17_airduct_01": ["green_metal_rust", 1.4, 1.0, 0.45, 0.3, 0.0, 0.4],
	"m17_lab_blu": ["green_metal_rust", 1.6, 1.0, 0.15, 0.25, 0.0, 0.1],
	"m05_databank": ["green_metal_rust", 1.4, 1.0, 0.15, 0.25, 0.0, 0.2],
	"m05_hangar_door": ["green_metal_rust", 1.6, 1.0, 0.45, 0.3, 0.0, 0.3],
	"m05_pole": ["green_metal_rust", 1.2, 1.0, 0.45, 0.3, 0.0, 0.3],
	"m05_nut": ["green_metal_rust", 0.8, 1.0, 0.45, 0.3, 0.0, 0.4],
	"m05_electricalbox": ["green_metal_rust", 1.2, 1.0, 0.4, 0.3, 0.0, 0.2],
	"m05_monitorstand": ["green_metal_rust", 1.2, 1.0, 0.4, 0.3, 0.0, 0.3],
	"m17_skirting_board": ["green_metal_rust", 1.4, 1.0, 0.2, 0.3, 0.0, 0.1],
	"m17_metal_base": ["green_metal_rust", 1.6, 1.0, 0.45, 0.3, 0.0, 0.4],
	"m16_crate": ["green_metal_rust", 1.2, 1.0, 0.5, 0.35, 0.0, 0.1],
	"m05_green_drawer": ["green_metal_rust", 1.2, 1.0, 0.45, 0.3, 0.0, 0.2],
	"m05_barracks_bunk": ["stretch_poplin", 0.5, 1.0, 0.5, 0.9, 0.0],
	"tut_ammobox": ["green_metal_rust", 1.0, 1.0, 0.5, 0.35, 0.0, 0.2],
	"veh_fred": ["green_metal_rust", 1.2, 1.0, 0.45, 0.3, 0.0, 0.3],
	"veh_malp": ["green_metal_rust", 1.2, 1.0, 0.45, 0.3, 0.0, 0.3],
	"carpet": ["dirty_carpet", 0.75, 0.0, 0.8, 1.0, 0.0],           # the enlarging made cobbles of its threads
	"concrete": ["concrete_wall_006", 2.4, 1.0, 0.8, 0.8, 0.0],
	# Anubis' throne room: its walls and floor are one picture of 256, laid ten metres wide in places; its gold keeps its colour, for the scan has rust
	"m20_wall": ["concrete_wall_006", 1.8, 1.0, 0.5, 0.6, 0.0, 0.15],
	"m20_anubus_pillar": ["concrete_wall_006", 1.6, 1.0, 0.45, 0.45, 0.0, 0.2],
	"m19_wall_trim_gold": ["green_metal_rust", 1.4, 1.0, 0.08, 0.3, 0.0, 0.4],
	"m19_throne": ["green_metal_rust", 1.0, 1.0, 0.08, 0.3, 0.0, 0.3],
	"m20_symbol": ["green_metal_rust", 1.2, 1.0, 0.08, 0.3, 0.0, 0.4],
	"m20_jaffa_statue": ["green_metal_rust", 1.4, 1.0, 0.08, 0.3, 0.0, 0.5],
	"m20_light_fitting": ["green_metal_rust", 1.2, 1.0, 0.08, 0.3, 0.0, 0.3],
}
const MOSS := "forrest_ground_01"
## Laid so finely that 2048 already shows more than a screen can: 4096 would only fill the card (33 MB each).
const FINE_ENOUGH := ["stretch_poplin", "fabric_leather_01", "leather_white", "rubberized_track", "dirty_carpet"]
const COMMON := """
varying vec3 at;
varying vec3 way;
void lay(sampler2D a, sampler2D n, vec3 p, vec3 normal, vec3 dx, vec3 dy, inout vec4 colour, inout vec3 bend, inout vec2 rough) {
	vec3 real = abs(normalize(cross(dx, dy) + 1e-12));          // a face can be shaded round and yet be flat: never from a side it does not show
	vec3 w = pow(abs(normal), vec3(5.0)) * smoothstep(0.2, 0.5, real) + pow(real, vec3(5.0)) * 0.02;
	w /= w.x + w.y + w.z;
	w = max(w - 0.12, 0.0);
	w /= w.x + w.y + w.z;
	colour = vec4(0.0); bend = vec3(0.0); rough = vec2(0.0);
	if (w.x > 0.0) {
		vec4 t = textureGrad(n, vec2(p.z, -p.y), vec2(dx.z, -dx.y), vec2(dy.z, -dy.y));
		colour += w.x * textureGrad(a, vec2(p.z, -p.y), vec2(dx.z, -dx.y), vec2(dy.z, -dy.y));
		bend += w.x * vec3(0.0, t.y * 2.0 - 1.0, t.x * 2.0 - 1.0); rough += w.x * t.zw;
	}
	if (w.y > 0.0) {
		vec4 t = textureGrad(n, p.xz, dx.xz, dy.xz);
		colour += w.y * textureGrad(a, p.xz, dx.xz, dy.xz);
		bend += w.y * vec3(t.x * 2.0 - 1.0, 0.0, 1.0 - t.y * 2.0); rough += w.y * t.zw;
	}
	if (w.z > 0.0) {
		vec4 t = textureGrad(n, vec2(p.x, -p.y), vec2(dx.x, -dx.y), vec2(dy.x, -dy.y));
		colour += w.z * textureGrad(a, vec2(p.x, -p.y), vec2(dx.x, -dx.y), vec2(dy.x, -dy.y));
		bend += w.z * vec3(t.x * 2.0 - 1.0, t.y * 2.0 - 1.0, 0.0); rough += w.z * t.zw;
	}
}
"""
const WALL := """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scan_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scan_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 mean;
uniform vec3 moss_mean;
uniform float metres = 2.0;
uniform float keep_ = 1.0;
uniform float power = 1.0;
uniform float depth_ = 1.0;
uniform float moss = 0.0;
uniform float baked = 1.0;
uniform float own = 0.0;
uniform float metal = 0.0;
uniform float dull = 0.25;
uniform sampler2D high : filter_linear_mipmap, repeat_enable;   // tools/relief.py: how far the stone lies below its face
uniform float sunk = 0.0;                                   // metres from its face to the bottom of its joints
uniform float cloth = 0.0;                                  // black cloth with gold thread in it
uniform float painted = 2.0;                               // below this the picture has grass painted on it
global uniform float baked_light;
global uniform sampler2D ground_high : filter_linear, repeat_disable;
global uniform vec4 ground_at;
""" + COMMON + """
void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	at = own > 0.5 ? VERTEX * size : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = own > 0.5 ? NORMAL / size : MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	vec3 n = normalize(way);
	vec3 pv = dFdx(VERTEX), qv = dFdy(VERTEX);
	vec2 u1 = dFdx(UV), u2 = dFdy(UV);
	vec3 vn = normalize(NORMAL);
	vec3 q1 = cross(qv, vn), q2 = cross(vn, pv);
	float side = sign(dot(vn, cross(pv, qv)));
	vec3 tu = (q1 * u1.x + q2 * u2.x) * side, tv = (q1 * u1.y + q2 * u2.y) * side;
	float tall = max(dot(tu, tu), dot(tv, tv));
	vec3 lie = cross(tu, tv);
	float flat_ = dot(lie, lie) / max(tall, 1e-20);               // drawn out one way, or both ways laid along each other
	float keep = keep_ * smoothstep(0.05, 0.16, flat_ / max(tall, 1e-20));   // where the original pulls its picture into streaks, only the scan is seen
	vec3 p = at / metres, dx = dFdx(p), dy = dFdy(p);
	vec2 slide = vec2(0.0);
	float level = 1.0;
	float off = length(VERTEX);
	float near = sunk > 0.0 ? sunk * keep * COLOR.a * (1.0 - smoothstep(9.0, 16.0, off)) : 0.0;
	if (near > 0.001) {                                         // joints and carvings are deep: the eye runs along until it meets stone
		float det = dot(vn, cross(pv, qv));
		vec3 gu = (q1 * u1.x + q2 * u2.x) / det, gv = (q1 * u1.y + q2 * u2.y) / det;
		float nv = dot(VIEW, vn);
		near *= smoothstep(0.04, 0.2, nv);
		vec3 run = -(VIEW - vn * nv) / max(nv, 0.3) * near;
		const int STEPS = 9;
		vec2 go = vec2(dot(gu, run), dot(gv, run)) / float(STEPS);
		float lod = max(log2(512.0 * sqrt(max(dot(u1, u1), dot(u2, u2)))), 0.0);
		vec2 q = UV;
		float was = 1.0, h = 1.0, h_was = 1.0, gone_ = 0.0;
		level = 1.0;
		for (int i = 0; i <= STEPS; i++) {
			h = textureLod(high, q, lod).r;
			if (h >= level) { break; }
			h_was = h; was = level;
			q += go; gone_ += 1.0; level -= 1.0 / float(STEPS);
		}
		float back = gone_ > 0.0 ? clamp((h - level) / max((h - level) + (was - h_was), 0.001), 0.0, 1.0) : 0.0;
		slide = go * (gone_ - back);
		level = mix(1.0, h, near / sunk);
		p += (INV_VIEW_MATRIX * vec4(run * (gone_ - back) / float(STEPS), 0.0)).xyz / metres * (1.0 - own);
	}
	vec4 c; vec3 bend; vec2 rough;
	lay(scan_a, scan_n, p, n, dx, dy, c, bend, rough);
	vec4 far; vec3 bend2; vec2 rough2;                       // the same once more, larger, so that it is not seen to repeat
	lay(scan_a, scan_n, p.zyx * 0.23 + 0.37, n.zyx, dx.zyx * 0.23, dy.zyx * 0.23, far, bend2, rough2);
	bend += bend2.zyx * 0.5 * (1.0 - keep);
	vec3 grain = c.rgb / mean;
	grain *= mix(1.0, clamp(dot(far.rgb, vec3(0.33)) / dot(mean, vec3(0.33)), 0.4, 1.8), 0.6);
	vec2 uv = UV + slide;
	float row = fract(uv.y);
	if (row > painted) { uv.y += 2.0 * (painted - row); }        // the stones above it once more, upside down
	vec3 sharp = textureGrad(picture, uv, u1, u2).rgb, soft = textureLod(picture, uv, 5.5).rgb;
	vec3 colour = mix(soft, sharp, keep) * mix(vec3(1.0), grain, power);
	vec4 b = textureGrad(bumps, uv, u1, u2);
	if (row > painted) { b.y = 1.0 - b.y; }
	float size = inversesqrt(max(tall, 1e-20));
	vec3 m = b.xyz * 2.0 - 1.0;
	float shade = rough.y * mix(0.35, 1.0, smoothstep(0.0, 0.75, level));
	float worn = (1.0 - COLOR.a) * (1.0 - cloth);               // an edge has lost its skin: paler stone, and nothing grows there
	colour = mix(colour, max(soft, sharp) * mix(vec3(1.0), grain, power) * 1.25 + 0.012, worn * 0.75);
	if (cloth > 0.0) {
		float thread = smoothstep(0.1, 0.35, sharp.r - sharp.b);
		vec3 dark = vec3(0.02, 0.0185, 0.0175) * mix(vec3(1.0), grain, 0.8) + sharp * 0.25;
		colour = mix(dark, vec3(0.42, 0.27, 0.07), thread);
	}
	if (moss > 0.0) {
		vec3 q = at / 1.9;
		float on = smoothstep(0.42, 0.8, n.y - 0.12 + (far.a - 0.5) * 1.1 + (c.a - 0.5) * 0.8) * moss * (1.0 - worn * 0.7);
		if (on > 0.0) {
			vec4 g = texture(moss_a, q.xz), h = texture(moss_n, q.xz);
			vec3 green = mix(vec3(0.026, 0.046, 0.017), vec3(0.05, 0.058, 0.024), far.a) * g.rgb / moss_mean;
			colour = mix(colour, green, on);
			bend = mix(bend, vec3(h.x * 2.0 - 1.0, 0.0, 1.0 - h.y * 2.0) * 1.2, on);
			rough = mix(rough, vec2(0.95, h.w), on);
		}
	}
	if (own < 0.5) {                                           // earth lies against its foot, and moss creeps up from there
		float over = at.y - texture(ground_high, (at.xz - ground_at.xy) * ground_at.zw).r;
		float on = (1.0 - smoothstep(0.02, 0.5, over + (c.a - 0.5) * 0.5 + (far.a - 0.5) * 0.7)) * step(-1.2, over) * mix(1.0, 0.45, smoothstep(0.7, 0.95, n.y));
		if (on > 0.01) {
			vec3 q = at / 1.7;
			vec4 g = texture(moss_a, n.y > 0.6 ? q.xz : abs(n.x) > abs(n.z) ? q.zy : q.xy);
			on *= smoothstep(0.05, 0.4, on + (g.a - 0.5) * 0.7);
			vec3 soil = mix(vec3(0.045, 0.036, 0.025), vec3(0.035, 0.045, 0.02), smoothstep(0.1, 0.45, over)) * g.rgb / moss_mean;
			colour = mix(colour, soil, on * 0.92);
			keep *= 1.0 - on;
			rough = mix(rough, vec2(0.95, 0.8), on);
		}
	}
	mat3 seen = own > 0.5 ? mat3(normalize((VIEW_MATRIX * MODEL_MATRIX)[0].xyz), normalize((VIEW_MATRIX * MODEL_MATRIX)[1].xyz), normalize((VIEW_MATRIX * MODEL_MATRIX)[2].xyz)) : mat3(VIEW_MATRIX);
	vec3 bent = normalize((tu * m.x + tv * m.y) * size * keep * COLOR.a + seen * bend * depth_ + vn);
	NORMAL = bent;
	float bright = dot(colour, vec3(0.2126, 0.7152, 0.0722));      // pale stone stood nearly white in the moonlight
	colour *= bright > 0.13 ? (0.13 + (bright - 0.13) * 0.5) / bright : 1.0;
	colour.g -= max(colour.g - max(colour.r, colour.b) * 1.1, 0.0) * 0.6;      // and its painted moss was greener than any moss
	ALBEDO = colour;
	AO = shade;
	AO_LIGHT_AFFECT = 0.4;
	SPECULAR = 0.4;
	METALLIC = metal;
	ROUGHNESS = clamp(rough.x * mix(1.0, 1.15 - b.a * 0.45, keep), dull, 1.0);
	vec3 above = normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.25, 0.0)).xyz);
	float edge = clamp(1.0 + 1.35 * dot(bent - vn, above), 0.3, 1.9);
	EMISSION = colour * pow(clamp(COLOR.rgb, 0.0, 1.0) * 2.0 + 0.18, vec3(2.2)) * edge * shade * baked_light * baked + colour * 0.024 * shade;
	float much = max(EMISSION.r, max(EMISSION.g, EMISSION.b));
	EMISSION *= much > 0.3 ? (0.3 + (1.0 - exp((0.3 - much) * 1.2)) * 0.32) / much : 1.0;
}
"""
## What a ground is made of: scans that lie in one stack, so that a place can ask for any of them. The first four are those the map's own layers ask for.
const STACK := ["lichen_rock", "forrest_ground_01", "brown_mud_leaves_01", "rock_boulder_dry", "mud_forest", "rocky_trail", "forest_leaves_03", "rocks_ground_08"]
const LAID := [3.4, 2.2, 1.7, 1.3, 2.0, 2.6, 1.5, 3.6]       # metres each covers
const EARTH := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0.05, 0.039, 0.027), Vector3(0.092, 0.08, 0.062), Vector3(0.056, 0.05, 0.03), Vector3(0.082, 0.064, 0.046)]
const GROUND := """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
global uniform float baked_light;
global uniform sampler2D ground_mask : filter_linear, repeat_disable;
global uniform vec4 ground_at;
uniform sampler2DArray scan_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray scan_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 mean[8];
uniform vec3 earth[8];
uniform float laid[8];
uniform float hills = 0.0;                                  // whether the hills are worn: then COLOR.a says where earth and grass lie on them
uniform float deep = 0.075;                                  // metres from the lowest to the highest grain, from near
%s
varying vec3 at;
varying vec3 way;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; way = MODEL_NORMAL_MATRIX * NORMAL; }
void add(int k, float w, vec3 p, vec3 n, vec3 dx, vec3 dy, vec3 tint, inout vec3 colour, inout vec3 bend, inout vec2 rough, inout float total) {
	float m = 1.0 / laid[k];
	p *= m; dx *= m; dy *= m;
	vec4 c = textureGrad(scan_a, vec3(p.xz, float(k)), dx.xz, dy.xz);
	vec4 t = textureGrad(scan_n, vec3(p.xz, float(k)), dx.xz, dy.xz);
	vec3 b = vec3(t.x * 2.0 - 1.0, 0.0, 1.0 - t.y * 2.0);
	float side = 1.0 - smoothstep(0.62, 0.82, abs(n.y));
	if (side > 0.0) {                                          // steep: from the side as well, or it is drawn out into streaks
		bool x = abs(n.x) > abs(n.z);
		vec2 q = x ? vec2(p.z, -p.y) : vec2(p.x, -p.y), qx = x ? vec2(dx.z, -dx.y) : vec2(dx.x, -dx.y), qy = x ? vec2(dy.z, -dy.y) : vec2(dy.x, -dy.y);
		vec4 cs = textureGrad(scan_a, vec3(q, float(k)), qx, qy), ts = textureGrad(scan_n, vec3(q, float(k)), qx, qy);
		c = mix(c, cs, side); t = mix(t, ts, side);
		b = mix(b, x ? vec3(0.0, ts.y * 2.0 - 1.0, ts.x * 2.0 - 1.0) : vec3(ts.x * 2.0 - 1.0, ts.y * 2.0 - 1.0, 0.0), side);
	}
	if (k == 0 || k == 7) {                                    // rock seen from afar must not repeat: the same again, larger and turned
		vec2 q = side > 0.5 ? (abs(n.x) > abs(n.z) ? vec2(p.y, p.z) : vec2(p.y, p.x)) : p.zx;
		vec2 qx = side > 0.5 ? (abs(n.x) > abs(n.z) ? vec2(dx.y, dx.z) : vec2(dx.y, dx.x)) : dx.zx, qy = side > 0.5 ? (abs(n.x) > abs(n.z) ? vec2(dy.y, dy.z) : vec2(dy.y, dy.x)) : dy.zx;
		c = mix(c, textureGrad(scan_a, vec3(q * 0.21 + 0.37, float(k)), qx * 0.21, qy * 0.21), 0.5);
	}
	float g = w * (0.06 + c.a * c.a * 2.2);                    // the higher grain of one covers the lower of the other
	g *= g;
	vec3 grain = c.rgb / mean[k];
	grain /= 1.0 + max(dot(grain, vec3(0.333)) - 1.1, 0.0) * 0.75;      // pale lichen on dark stone is not frost
	colour += tint * mix(vec3(dot(grain, vec3(0.333))), grain, 0.75) * g; bend += b * g; rough += t.zw * g; total += g;
}
void fragment() {
	vec4 w4 = vec4(at, 1.0);
	vec3 n = normalize(way), dx = dFdx(at), dy = dFdy(at);
	vec4 mask = texture(ground_mask, (at.xz - ground_at.xy) * ground_at.zw);          // touched, trodden, hollow, bare
	float w[8]; vec3 tint[8];
	for (int i = 0; i < 8; i++) { w[i] = 0.0; tint[i] = earth[i]; }
	float left = 1.0;
	float share;
	vec2 uv;
	vec3 base;
%s
	float turf = COLOR.a * hills * w[0];
	tint[0] *= 1.0 - COLOR.a * hills; w[0] -= turf;
	tint[1] += vec3(0.044, 0.058, 0.024) * turf * 0.6; w[1] += turf * 0.6;
	tint[2] += vec3(0.05, 0.056, 0.028) * turf * 0.4; w[2] += turf * 0.4;
	for (int i = 0; i < 4; i++) { tint[i] /= max(w[i], 0.0001); tint[i].g -= max(tint[i].g - max(tint[i].r, tint[i].b) * 1.12, 0.0) * 0.65; tint[i] = max(tint[i], vec3(0.03, 0.036, 0.018)); }
	float big = textureLod(scan_a, vec3(at.xz * 0.021, 5.0), 3.0).a, mid = textureLod(scan_a, vec3(at.zx * 0.13, 4.0), 2.0).a;
	float soft = w[1] + w[2];
	float slope = 1.0 - abs(n.y);
	float bank = smoothstep(0.17, 0.3, slope + (mid - 0.5) * 0.16) * (soft + w[0] * 0.4);
	float path = smoothstep(0.32, 0.72, mask.g + (mid - 0.5) * 0.5) * soft;
	float bare = smoothstep(0.56, 0.74, mask.a + (mid - 0.5) * 0.2) * soft;
	float fallen = smoothstep(0.25, 0.8, mask.r * 0.9 + (mask.b - 0.5) * 0.9 + (big - 0.5) * 0.7) * soft;
	float keep = 1.0 - clamp(max(max(path, bare), fallen * 0.75), 0.0, 0.93);
	w[1] *= keep * (1.0 - bank); w[2] *= keep * (1.0 - bank); w[0] *= 1.0 - bank * 0.4;
	float stones = smoothstep(0.5, 0.74, big + (mask.a - 0.5) * 0.4);
	w[4] = max(path, bare) * (1.0 - fallen * 0.7) * (1.0 - bank) * (1.0 - stones * 0.75);
	w[5] = max(path, bare) * (1.0 - bank) * stones;
	w[6] = fallen * (1.0 - path * 0.6) * (1.0 - bank);
	w[7] = bank;
	float far = length(VERTEX);
	vec3 p = at;
	if (hills > 0.0) {                                         // layers in the stone, and moss where it can hold on
		float band = textureLod(scan_a, vec3(at.y * 0.07 + big * 0.5 + mid * 0.12, at.x * 0.011 + at.z * 0.007, 3.0), 4.0).a;
		float moss = smoothstep(0.52, 0.86, mid * 0.5 + big * 0.45 + (n.y - 0.55) * 0.6) * 0.6;
		vec3 stone = mix(vec3(1.0), mix(vec3(0.86, 0.88, 0.9), vec3(1.1, 1.04, 0.95), smoothstep(0.25, 0.75, band)), smoothstep(0.25, 0.6, slope));      // not on what is round and flat: there it looked like the lines of a map
		tint[0] = mix(tint[0] * stone, vec3(0.036, 0.046, 0.019), moss);
		tint[7] = mix(tint[7] * stone, vec3(0.036, 0.046, 0.019), moss);
	}
	int one = 0, two = 0;
	for (int i = 1; i < 8; i++) { if (w[i] > w[one]) { two = one; one = i; } else if (two == one || w[i] > w[two]) { two = i; } }
	float near = (1.0 - smoothstep(4.5, 9.0, far)) * smoothstep(0.7, 0.85, n.y);
	if (near > 0.0) {                                          // stones and leaves stand up from the ground: the eye runs along until it meets them
		vec3 v = normalize(at - CAMERA_POSITION_WORLD);
		const int STEPS = 7;
		vec2 go = v.xz / max(-v.y, 0.22) * deep * near / float(STEPS);
		float level = 1.0, was = 1.0, h = 0.0, h_was = 1.0;
		vec2 q = at.xz;
		float m1 = 1.0 / laid[one], m2 = 1.0 / laid[two];
		float lean = (w[one] - w[two]) * 0.5;
		bool both = w[two] > 0.2;
		float wide = float(textureSize(scan_a, 0).x) * sqrt(max(dot(dx.xz, dx.xz), dot(dy.xz, dy.xz))) * 0.6;
		float lod1 = max(log2(wide * m1), 0.0), lod2 = max(log2(wide * m2), 0.0);
		for (int i = 0; i <= STEPS; i++) {
			h = textureLod(scan_a, vec3(q * m1, float(one)), lod1).a;
			if (both) { h = max(h, textureLod(scan_a, vec3(q * m2, float(two)), lod2).a - lean); }
			if (h >= level) { break; }
			h_was = h; was = level;
			q += go; level -= 1.0 / float(STEPS);
		}
		float back = clamp((h - level) / max((h - level) + (was - h_was), 0.001), 0.0, 1.0);
		p.xz = q - go * back;
	}
	vec3 colour = vec3(0.0), bend = vec3(0.0); vec2 rough = vec2(0.0); float total = 0.0001;
	float least = mix(0.09, 0.34, smoothstep(8.0, 32.0, far));  // far off nobody sees what covers a tenth of the ground
	for (int i = 0; i < 8; i++) {
		if (w[i] > least || i == one) { add(i, w[i], p, n, dx, dy, tint[i], colour, bend, rough, total); }
	}
	colour /= total; bend /= total; rough /= total;
	colour *= 1.3 * mix(0.72, 1.22, big) * mix(1.0, 0.72, mask.r * 0.7) * mix(1.12, 0.8, smoothstep(0.35, 0.8, mask.b));
	vec3 vn = normalize(NORMAL);
	vec3 bent = normalize(mat3(VIEW_MATRIX) * bend * mix(1.5, 1.0, smoothstep(10.0, 40.0, far)) + vn);
	NORMAL = bent;
	ALBEDO = colour;
	AO = rough.y * mix(1.0, 0.6, mask.r);
	AO_LIGHT_AFFECT = 0.45;
	SPECULAR = 0.3;
	ROUGHNESS = clamp(rough.x, 0.68, 1.0);                      // damp earth, not a pool: smoother, and it mirrors the sky
	vec3 above = normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.25, 0.0)).xyz);
	float edge = clamp(1.0 + 1.35 * dot(bent - vn, above), 0.3, 1.9);
	EMISSION = colour * pow(clamp(COLOR.rgb, 0.0, 1.0) * 1.25 + 0.06, vec3(2.2)) * edge * AO * baked_light + colour * 0.022 * AO;
}
"""
## The big stones of tools/boulders.py. COLOR.rgb is the light on them as the ground has it, COLOR.a how far a place stands out of its cracks.
const BOULDER := """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scan_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scan_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D face_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D face_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 mean;
uniform vec3 face_mean;
uniform vec3 moss_mean;
global uniform float baked_light;
global uniform sampler2D ground_high : filter_linear, repeat_disable;
global uniform vec4 ground_at;
""" + COMMON + """
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; way = MODEL_NORMAL_MATRIX * NORMAL; }
void fragment() {
	vec3 n = normalize(way), dx = dFdx(at), dy = dFdy(at), vn = normalize(NORMAL);
	float far = length(VERTEX);
	float out_ = COLOR.a;
	float big = textureLod(moss_a, at.xz * 0.023 + at.y * 0.017, 4.0).a, mid = textureLod(scan_a, at.zx * 0.11 + at.y * 0.07, 3.0).a;
	vec4 c, f, l; vec3 b1, b2, b3; vec2 r1, r2, r3;
	lay(scan_a, scan_n, at / 3.4, n, dx / 3.4, dy / 3.4, c, b1, r1);
	lay(face_a, face_n, at.zyx / 2.7 + 0.31, n.zyx, dx.zyx / 2.7, dy.zyx / 2.7, f, b2, r2);
	lay(face_a, face_n, at / 11.0 + 0.17, n, dx / 11.0, dy / 11.0, l, b3, r3);      // the same again, larger, so that nothing is seen to repeat
	b2 = b2.zyx;
	vec3 lichen = c.rgb / mean;
	float pale = dot(lichen, vec3(0.333));
	lichen = mix(vec3(pale), lichen, 0.6) / (1.0 + max(pale - 0.9, 0.0) * 1.1);      // its white flecks were frost on coal
	vec3 bare = f.rgb / face_mean;
	bare = mix(vec3(dot(bare, vec3(0.333))), bare, 0.35);
	float old = smoothstep(0.36, 0.66, mid * 0.55 + big * 0.45 + (c.a - 0.5) * 0.35 + (out_ - 0.5) * 0.3);      // where the weather has been at it for long, lichen
	vec3 grain = mix(bare, 0.35 + lichen * 0.65, old * 0.75) * mix(1.0, clamp(dot(l.rgb, vec3(0.333)) / dot(face_mean, vec3(0.333)), 0.5, 1.6), 0.55);
	vec3 bend = mix(b2, b1, old * 0.7) * 1.25 + b3 * 0.6;
	vec2 rough = mix(r2, r1, old * 0.7);
	vec3 tone = max(textureLod(picture, vec2(0.5), 7.0).rgb, vec3(0.03));
	tone = mix(vec3(dot(tone, vec3(0.333))), tone, 0.6) * vec3(1.1, 1.0, 0.8);
	tone *= 0.084 / max(dot(tone, vec3(0.2126, 0.7152, 0.0722)), 0.001);
	float steep = 1.0 - smoothstep(0.35, 0.7, abs(n.y));
	float band = textureLod(face_a, vec2(at.y * 0.09 + mid * 0.16 + at.x * 0.012, at.z * 0.009 + 0.3), 4.0).a;
	vec3 colour = tone * grain * mix(vec3(0.86, 0.88, 0.92), vec3(1.12, 1.03, 0.92), smoothstep(0.3, 0.7, band));
	float side = abs(n.x) > abs(n.z) ? at.z : at.x;
	float run = smoothstep(0.5, 0.72, textureLod(scan_a, vec2(side * 0.21, at.y * 0.018 + big * 0.3), 2.0).a + (big - 0.5) * 0.5) * steep;
	colour *= 1.0 - run * 0.42;                                // where rain runs down
	colour *= mix(0.6, 1.1, smoothstep(0.0, 0.6, out_));
	// moss: on what is flat enough to stay wet, further down in the cracks, in cushions with bare stone between them
	float likes = (n.y - 0.32) * 1.0 + (0.5 - out_) * 0.7 + (mid - 0.5) * 1.1 + (big - 0.5) * 1.1;
	vec3 q = at / 1.9;
	vec4 g = texture(moss_a, q.xz), h = texture(moss_n, q.xz);
	if (n.y < 0.62) { vec2 w = abs(n.x) > abs(n.z) ? q.zy : q.xy; float s = smoothstep(0.62, 0.45, n.y); g = mix(g, texture(moss_a, w), s); h = mix(h, texture(moss_n, w), s); }
	float edge_ = (g.a - 0.5) * 0.55 + (0.5 - c.a) * 0.5 + (0.5 - f.a) * 0.45;
	float film = smoothstep(-0.12, 0.42, likes + edge_ * 0.6), on = smoothstep(0.16, 0.36, likes + edge_);
	vec3 green = mix(vec3(0.034, 0.045, 0.019), vec3(0.058, 0.06, 0.03), clamp(g.a * 0.5 + big * 0.6, 0.0, 1.0));
	colour = mix(colour, colour * vec3(0.72, 0.82, 0.55), film * 0.8);        // a green film first, then the cushions
	colour = mix(colour, green * mix(vec3(1.0), g.rgb / moss_mean, 0.85), on * 0.92);
	bend = mix(bend, vec3(h.x * 2.0 - 1.0, 0.0, 1.0 - h.y * 2.0) * 1.2, on * 0.85);
	rough = mix(rough, vec2(0.95, h.w), on);
	float over = at.y - texture(ground_high, (at.xz - ground_at.xy) * ground_at.zw).r;      // earth lies against its foot, and moss creeps up from there
	float foot = (1.0 - smoothstep(0.02, 0.7, over + (c.a - 0.5) * 0.6 + (mid - 0.5) * 0.9)) * step(-1.2, over) * mix(1.0, 0.45, smoothstep(0.7, 0.95, n.y));
	if (foot > 0.01) {
		foot *= smoothstep(0.05, 0.4, foot + (g.a - 0.5) * 0.7);
		vec3 soil = mix(vec3(0.045, 0.036, 0.025), vec3(0.035, 0.045, 0.02), smoothstep(0.1, 0.5, over)) * g.rgb / moss_mean;
		colour = mix(colour, soil, foot * 0.9);
		rough = mix(rough, vec2(0.95, 0.8), foot);
	}
	vec3 bent = normalize(mat3(VIEW_MATRIX) * bend * mix(1.4, 0.9, smoothstep(12.0, 50.0, far)) + vn);
	NORMAL = bent;
	ALBEDO = colour;
	float shade = rough.y * mix(0.6, 1.0, smoothstep(0.0, 0.5, out_));
	AO = shade;
	AO_LIGHT_AFFECT = 0.45;
	SPECULAR = 0.3;
	ROUGHNESS = clamp(rough.x - run * 0.12, 0.6, 1.0);
	vec3 above = normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.25, 0.0)).xyz);
	float edge = clamp(1.0 + 1.35 * dot(bent - vn, above), 0.3, 1.9);
	EMISSION = colour * pow(clamp(COLOR.rgb, 0.0, 1.0) * 1.31, vec3(2.2)) * edge * shade * baked_light + colour * 0.022 * shade;
}
"""
static var known := false
var folder: String
var about := {}
var textures := {}
var shaders := {}


func _init(content: String) -> void:
	folder = content.path_join("free")
	var f := folder.path_join("about.json")
	if FileAccess.file_exists(f):
		about = JSON.parse_string(FileAccess.get_file_as_string(f))


func here() -> bool:
	return not about.is_empty()


func texture(name_: String) -> Texture2D:
	if not textures.has(name_):
		var file := folder.path_join("fine/" + name_ + ".res")      # 4096 wide, if wanted and there
		if Pictures.fine < 2 or name_.left(-2) in FINE_ENOUGH or not FileAccess.file_exists(file):
			file = folder.path_join(name_ + ".res")
		var i: Image = Pictures.fit(ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE)) if FileAccess.file_exists(file) else null
		textures[name_] = ImageTexture.create_from_image(i) if i else null
	return textures[name_]


func mean(name_: String) -> Vector3:
	var m: Array = about[name_]["mean"]
	return Vector3(m[0], m[1], m[2])


func rule(picture: String) -> Array:
	var low := picture.to_lower()
	if here():
		for k in RULES:
			if low.contains(k):
				return RULES[k] if RULES[k] and about.has(RULES[k][0]) else []       # a scan that came later may not be fetched yet
	return []


func shader(key: String, code: String) -> Shader:
	if not shaders.has(key):
		shaders[key] = Shader.new()
		shaders[key].code = code
	return shaders[key]


## `own`: the grain goes with the piece, for what moves.
func wall(r: Array, picture: Texture2D, bumps: Texture2D, baked: bool, own: bool, high: Texture2D = null) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader("wall", WALL)
	m.set_shader_parameter("picture", picture)
	m.set_shader_parameter("bumps", bumps)
	m.set_shader_parameter("scan_a", texture(r[0] + "_a"))
	m.set_shader_parameter("scan_n", texture(r[0] + "_n"))
	m.set_shader_parameter("mean", mean(r[0]))
	m.set_shader_parameter("moss_a", texture(MOSS + "_a"))
	m.set_shader_parameter("moss_n", texture(MOSS + "_n"))
	m.set_shader_parameter("moss_mean", mean(MOSS))
	for v in [["metres", 1], ["keep_", 2], ["power", 3], ["depth_", 4], ["moss", 5]]:
		m.set_shader_parameter(v[0], r[v[1]])
	m.set_shader_parameter("metal", r[6] if r.size() > 6 else 0.0)
	m.set_shader_parameter("painted", 2.0)
	if high:
		m.set_shader_parameter("high", high)
		m.set_shader_parameter("sunk", 0.05)
	m.set_shader_parameter("dull", 0.66 if r[0] in ["forrest_ground_01", "brown_mud_leaves_01"] else 0.25)
	m.set_shader_parameter("baked", 1.0 if baked else 0.0)
	m.set_shader_parameter("own", 1.0 if own else 0.0)
	return m


func boulder(picture: Texture2D) -> ShaderMaterial:
	var key := "boulder%d" % picture.get_instance_id()
	if not textures.has(key):
		var m := ShaderMaterial.new()
		m.shader = shader("boulder", BOULDER)
		m.set_shader_parameter("picture", picture)
		for k in [["scan", "mean", "lichen_rock"], ["face", "face_mean", "rock_face_03"], ["moss", "moss_mean", MOSS]]:
			m.set_shader_parameter(k[0] + "_a", texture(k[2] + "_a"))
			m.set_shader_parameter(k[0] + "_n", texture(k[2] + "_n"))
			m.set_shader_parameter(k[1], mean(k[2]))
		textures[key] = m
	return textures[key]


func stack(end: String) -> Texture2DArray:
	if not textures.has("stack" + end):
		var list: Array[Image] = []
		for n in STACK:
			var file := folder.path_join("fine/" + n + end + ".res")
			if Pictures.fine < 2 or not FileAccess.file_exists(file):
				file = folder.path_join(n + end + ".res")
			list.append(Pictures.fit(ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE)))
		for i in list:                                          # a stack is of one size
			if i.get_size() != list[0].get_size():
				push_error("the scans of the ground differ in size")
		var t := Texture2DArray.new()
		t.create_from_images(list)
		textures["stack" + end] = t
	return textures["stack" + end]


## The layers of a terrain meet where the higher grain of one covers the other, as earth between stones does. Paths are trodden, leaves gather where
## something stands, patches are bare and banks show their earth: tools/ground.py has worked out where.
## Whether there is a scan for every layer of this ground. Snow or sand has none, and would be drawn as leaves and mud: it keeps the original's picture.
func knows(t: Dictionary) -> bool:
	for l in t["layers"]:
		var r := rule(l["picture"])
		if r.is_empty() or not r[0] in STACK:
			return false
	return true


func ground(t: Dictionary, pictures: String, large: Dictionary, blank: Texture2D) -> ShaderMaterial:
	var layers: Array = t["layers"]
	var head := ""
	var body := ""
	var n := layers.size()
	for i in n:
		head += "uniform sampler2D c%d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;\nuniform sampler2D a%d : filter_linear, repeat_enable;\nuniform vec4 u%d; uniform vec4 v%d; uniform int k%d; uniform float sharp%d;\n" % [i, i, i, i, i, i]
	for i in range(n - 1, -1, -1):
		body += """	share = left * %s; left -= share;
	uv = vec2(dot(u%d, w4), dot(v%d, w4));
	base = mix(textureLod(c%d, uv, 5.5).rgb, texture(c%d, uv).rgb, sharp%d);
	tint[k%d] += base * share; w[k%d] += share;
""" % ["1.0" if i == 0 else "texture(a%d, UV).a" % i, i, i, i, i, i, i, i]
	var m := ShaderMaterial.new()
	m.shader = shader("ground%d" % n, GROUND % [head, body])
	m.set_shader_parameter("scan_a", stack("_a"))
	m.set_shader_parameter("scan_n", stack("_n"))
	m.set_shader_parameter("mean", PackedVector3Array(STACK.map(func(s): return mean(s))))
	m.set_shader_parameter("earth", PackedVector3Array(EARTH))
	m.set_shader_parameter("laid", PackedFloat32Array(LAID))
	m.set_shader_parameter("hills", 1.0 if FileAccess.file_exists(pictures.get_base_dir().path_join("woods.json")) else 0.0)
	for i in n:
		var l: Dictionary = layers[i]
		var r := rule(l["picture"])
		if r.is_empty() or not r[0] in STACK:
			r = RULES["m02_gr_grass_02"]
		m.set_shader_parameter("c%d" % i, large.get(l["picture"] + "_c", blank))
		var cover := Image.load_from_file(pictures.path_join(l["cover"] + ".png"))
		m.set_shader_parameter("a%d" % i, ImageTexture.create_from_image(cover) if cover else blank)
		m.set_shader_parameter("k%d" % i, STACK.find(r[0]))
		m.set_shader_parameter("sharp%d" % i, r[2])
		m.set_shader_parameter("u%d" % i, Vector4(l["u"][0], l["u"][1], l["u"][2], l["u"][3]))
		m.set_shader_parameter("v%d" % i, Vector4(l["v"][0], l["v"][1], l["v"][2], l["v"][3]))
	return m


var wide_ := 0                                                # the ground from above: how many pixels, where it begins and how large one is
var deep_ := 0
var from_ := Vector2.ZERO
var cell_ := 1.0
var heights := PackedFloat32Array()
var masks := PackedByteArray()
var turfs := PackedByteArray()                                # where earth and grass lie on a hill


## Reads what tools/ground.py has seen from above, and tells the shaders.
func survey(file: String) -> bool:
	if not known:
		known = true
		RenderingServer.global_shader_parameter_add("ground_high", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, null)
		RenderingServer.global_shader_parameter_add("ground_mask", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, null)
		RenderingServer.global_shader_parameter_add("ground_at", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 1, 1))
	var there := here() and FileAccess.file_exists(file)
	var high := Image.create_from_data(1, 1, false, Image.FORMAT_RF, PackedFloat32Array([-1e4]).to_byte_array())
	var mask := Image.create_from_data(1, 1, false, Image.FORMAT_RGBA8, PackedByteArray([0, 0, 128, 0]))
	var at := Vector4(0, 0, 1, 1)
	if there:
		var f := FileAccess.open(file, FileAccess.READ)
		wide_ = f.get_32()
		deep_ = f.get_32()
		from_ = Vector2(f.get_float(), f.get_float())
		cell_ = f.get_float()
		var raw := f.get_buffer(wide_ * deep_ * 4)
		masks = f.get_buffer(wide_ * deep_ * 4)
		turfs = f.get_buffer(wide_ * deep_)                    # older files end before it
		heights = raw.to_float32_array()
		high = Image.create_from_data(wide_, deep_, false, Image.FORMAT_RF, raw)
		mask = Image.create_from_data(wide_, deep_, false, Image.FORMAT_RGBA8, masks)
		at = Vector4(from_.x, from_.y, 1.0 / (wide_ * cell_), 1.0 / (deep_ * cell_))
	textures["high"] = ImageTexture.create_from_image(high)
	textures["mask"] = ImageTexture.create_from_image(mask)
	RenderingServer.global_shader_parameter_set("ground_high", textures["high"])
	RenderingServer.global_shader_parameter_set("ground_mask", textures["mask"])
	RenderingServer.global_shader_parameter_set("ground_at", at)
	return there


func pixel(x: float, z: float) -> int:
	return clampi(int((z - from_.y) / cell_), 0, deep_ - 1) * wide_ + clampi(int((x - from_.x) / cell_), 0, wide_ - 1)


## The height of the ground at a place, evened out between the pixels.
func height(x: float, z: float) -> float:
	var u := (x - from_.x) / cell_ - 0.5
	var v := (z - from_.y) / cell_ - 0.5
	var i := clampi(int(u), 0, wide_ - 2)
	var j := clampi(int(v), 0, deep_ - 2) * wide_
	var s := clampf(u - i, 0.0, 1.0)
	return lerpf(lerpf(heights[j + i], heights[j + i + 1], s), lerpf(heights[j + wide_ + i], heights[j + wide_ + i + 1], s), clampf(v - int(v), 0.0, 1.0))


func turf(x: float, z: float) -> float:
	return turfs[pixel(x, z)] / 255.0 if turfs.size() == wide_ * deep_ and wide_ > 0 else 0.0


## Touched, trodden, hollow and bare, each from 0 to 1.
func signs(x: float, z: float) -> Vector4:
	var k := pixel(x, z) * 4
	return Vector4(masks[k], masks[k + 1], masks[k + 2], masks[k + 3]) / 255.0
