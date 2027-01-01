extends RefCounted
## Materials: the enlarged pictures and bump maps of ../content/hd on the shapes of the game.

const Anubis := preload("res://anubis.gd")
const HEAD := """shader_type spatial;
render_mode %s;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float relief = 1.0;
uniform float gloss = 1.0;
uniform float shine = 0.5;
uniform float glow = 0.0;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 mean = vec3(1.0);
uniform float cloth = 0.0;                                // how often the scan fits on the picture
uniform float rough_ = 0.7;                               // how much of its relief, and of its colour
uniform float tone = 0.0;
uniform float metal = 0.0;
uniform vec4 emblem = vec4(0.0);
uniform sampler2D weave2 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float cloth2 = 0.0;                               // the second stuff of a picture, where its alpha is a half
%s
global uniform float baked_light;
void fragment() {
	vec4 t = texture(picture, UV);
	vec4 b = texture(bumps, UV);
	float own = b.a;                                           // before the finer pattern is mixed in
	vec3 n = normalize(NORMAL);
	vec3 p1 = dFdx(VERTEX), p2 = dFdy(VERTEX);
	vec2 u1 = dFdx(UV), u2 = dFdy(UV);
	vec3 q1 = cross(p2, n), q2 = cross(n, p1);
	float side = sign(dot(n, cross(p1, p2)));
	vec3 tu = (q1 * u1.x + q2 * u2.x) * side, tv = (q1 * u1.y + q2 * u2.y) * side;
	float size = inversesqrt(max(max(dot(tu, tu), dot(tv, tv)), 1e-20));
	vec3 m = b.xyz * 2.0 - 1.0;
	if (cloth > 0.0) {
		vec4 w = texture(weave, UV * cloth);
		if (cloth2 > 0.0) {
			w = mix(texture(weave2, UV * cloth2), w, smoothstep(0.65, 0.9, t.a));
			w = mix(vec4(0.5, 0.5, 0.5, 1.0), w, smoothstep(0.3, 0.45, t.a));
		}
		m.xy += (w.xy * 2.0 - 1.0) * rough_;
		t.rgb *= mix(1.0, w.w, 0.7) * mix(vec3(1.0), clamp(texture(grain, UV * cloth).rgb / mean, 0.3, 2.2), tone);
		b.a = mix(b.a, 1.0 - w.z, 0.45);
	}
	METALLIC = metal;
	vec3 bent = normalize((tu * m.x + tv * m.y) * size * relief + n * max(m.z, 0.15));
	bent = normalize(bent + VIEW * max(0.06 - dot(bent, VIEW), 0.0));      // what turns away from the eye would shine white
	NORMAL = bent;
	ALBEDO = t.rgb;
	SPECULAR = shine;
	ROUGHNESS = clamp(1.0 - b.a * gloss, 0.08, 1.0);
	EMISSION = t.rgb * t.rgb * glow / max(0.35, max(t.r, max(t.g, t.b))) ;   // what glows keeps its colour: the pale parts of the picture do not wash out
	%s
}
"""
# The hull of a ship in space: one hard sun, the same as in outside(), and a little blue from the world below.
const OUTSIDE := """shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sun = vec3(-0.5624, 0.4067, 0.7199);
void fragment() {
	vec3 n = normalize(NORMAL), p1 = dFdx(VERTEX), p2 = dFdy(VERTEX);
	vec2 u1 = dFdx(UV), u2 = dFdy(UV);
	vec3 a = cross(p2, n), b = cross(n, p1);
	vec3 t = a * u1.x + b * u2.x, w = a * u1.y + b * u2.y;
	vec2 m = texture(bumps, UV).xy * 2.0 - 1.0;
	n = normalize(n + (t * m.x + w * m.y) * inversesqrt(max(max(dot(t, t), dot(w, w)), 1e-20)) * 1.6);
	vec3 s = normalize((VIEW_MATRIX * vec4(sun, 0.0)).xyz), up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 c = texture(picture, UV).rgb;
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.45);
	float lit = max(dot(n, s), 0.0);
	float gleam = pow(max(dot(n, normalize(s + VIEW)), 0.0), 40.0) * lit;
	ALBEDO = c * (vec3(1.0, 0.95, 0.88) * lit * 0.5 + vec3(0.10, 0.17, 0.28) * (0.30 - 0.22 * dot(n, up))) + vec3(0.10) * gleam;
}
"""
# The light the original has baked: twice picture times light, on values as the screen shows them. The relief is lit as if it came from above.
const FADE := """if (unseen > 0.3 && !IN_SHADOW_PASS && (unseen > 0.8 || unseen > 0.4 && arm > 0.3 || dot(VERTEX, VERTEX) < 0.1)) { discard; }
	if (gone > 0.0 && !IN_SHADOW_PASS && gone > fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) { discard; }
	"""
const LIT := """vec3 above = normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.25, 0.0)).xyz);
	float edge = clamp(1.0 + 1.3 * dot(bent - n, above), 0.35, 1.9);
	EMISSION += t.rgb * pow(clamp(COLOR.rgb, 0.0, 1.0) * 2.0 + 0.1, vec3(2.2)) * edge * baked_light;
	float much = max(EMISSION.r, max(EMISSION.g, EMISSION.b));      // white paint under a lamp and strips of light stay below what burns out
	EMISSION *= much > 0.3 ? (0.3 + (1.0 - exp((0.3 - much) * 1.2)) * 0.32) / much : 1.0;"""
# Skin: soft light under it, fine pores, and an oily shine that is stronger where it is paler. Where the picture has no skin (its alpha) it is hair.
const SKIN := """
	float bare = smoothstep(0.35, 0.75, t.a);
	float bright = dot(t.rgb, vec3(0.3, 0.6, 0.1));
	SSS_STRENGTH = 0.32 * bare;
	SPECULAR = mix(0.11, 0.36, bare);
	float blood = texture(weave, UV * cloth * 0.23).z - 0.5, spots = texture(weave, UV * cloth * 0.71 + 0.31).z - 0.5;
	ROUGHNESS = mix(0.62, clamp(0.55 - (b.a - 0.4) * 0.3 + spots * 0.22, 0.40, 0.74), bare);
	float lustre = smoothstep(0.08, 0.15, own);                   // none in the ears
	SPECULAR *= lustre;
	AO = mix(mix(0.38, 1.0, smoothstep(0.0, 0.08, own)), 1.0, lustre); AO_LIGHT_AFFECT = 1.0 - lustre;
	ROUGHNESS = mix(0.95, ROUGHNESS, lustre);
	RIM = 0.05 * bare * lustre; RIM_TINT = 0.6;
	ALBEDO = mix(vec3(bright) * vec3(1.08, 1.0, 0.9), t.rgb, max(bare, mix(0.85, 0.95, smoothstep(0.1, 0.25, bright))));     // hair is a little less red than skin
	ALBEDO *= mix(vec3(1.0), vec3(1.0 + blood * 0.08, 1.0 - blood * 0.17, 1.0 - blood * 0.2) * (1.0 + spots * 0.12), bare);
	float pore = texture(weave, UV * cloth * 4.0).z - 0.5;               // skin pores: fine grain in the gloss only
	ROUGHNESS = clamp(ROUGHNESS + pore * 0.06 * bare, 0.0, 1.0);
	SSS_TRANSMITTANCE_COLOR = vec4(0.9, 0.18, 0.08, 1.0); SSS_TRANSMITTANCE_DEPTH = 0.02; SSS_TRANSMITTANCE_BOOST = 0.0;
	if (emblem.z > 0.0) {
		float in_ = (1.0 - smoothstep(0.9, 1.0, length((UV - emblem.xy) / emblem.zw))) * smoothstep(0.2, 0.4, t.r - t.b);      // skin shows between its lines
		ALBEDO = mix(ALBEDO, vec3(0.92, 0.58, 0.20), in_);
		METALLIC = in_ * 0.7; ROUGHNESS = mix(ROUGHNESS, 0.36, in_); SSS_STRENGTH *= 1.0 - in_;
	}"""
# What tools/costumes.py wrote into the alpha: uniforms 1 ripstop, 0.5 nylon, 0.25 patches, 0 metal; Jaffa 1 plate, 0.5 mail, 0 leather and skin.
const UNIFORM := """
	float stuff = max(smoothstep(0.08, 0.2, t.a), 1.0 - smoothstep(0.03, 0.12, dot(t.rgb, vec3(0.3, 0.6, 0.1))));
	METALLIC = 0.0;                                            // buckles of black plastic
	ALBEDO = mix(vec3(0.012) + ALBEDO * 0.05, ALBEDO, stuff);
	ROUGHNESS = mix(0.48, mix(0.74, 0.9, smoothstep(0.6, 0.9, t.a)), stuff);
	SPECULAR = mix(0.5, 0.15, stuff);
	float hide = smoothstep(0.28, 0.31, t.a) * (1.0 - smoothstep(0.36, 0.40, t.a));      // boots (tools/kit.py) say themselves how smooth they are
	ROUGHNESS = mix(ROUGHNESS, clamp(1.0 - own, 0.25, 0.92), hide);
	SPECULAR = mix(SPECULAR, 0.42, hide);"""
const ARMOUR := """
	float iron = smoothstep(0.2, 0.42, t.a);
	METALLIC = mix(0.75, 0.94, smoothstep(0.6, 0.9, t.a)) * iron;
	ROUGHNESS = mix(0.62, mix(0.46, clamp(0.84 - own * 0.66, 0.2, 0.85), smoothstep(0.6, 0.9, t.a)), iron);     // tools/plate.py says how smooth each dot is
	SPECULAR = 0.45;"""
# People can fade before the camera (gone), or not be seen by themselves (unseen, only their arms from 0.4 on); what one sees of oneself has a narrower lens.
const PERSON := """instance uniform float gone = 0.0;
uniform float unseen = 0.0;
uniform float own_view = 0.0;
varying float arm;
void vertex() {
	arm = UV2.x;
	if (own_view > 0.0) {
		PROJECTION_MATRIX[0][0] *= own_view;
		PROJECTION_MATRIX[1][1] *= own_view;
		Z_CLIP_SCALE = 0.4;
	}
}"""
# Hair that stands: thin layers over the head, from which strands are cut (tools/hair.py). COLOR: how high the layer is, how thick the hair, which way it lies.
const FUR := """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform vec3 root;
uniform vec3 tip;
uniform vec3 scalp;
uniform float grey = 0.0;                                  // share of white hairs
uniform float lean = 0.004;                                // metres a strand goes aside
uniform float fine = 900.0;                                // strands on a metre
instance uniform float gone = 0.0;
uniform float unseen = 0.0;
const float arm = 0.0;
void vertex() {
	if (COLOR.r > 0.01 && distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD) > 16.0) { VERTEX = vec3(0.0); }
}
vec4 rnd(vec2 p) {
	vec4 q = fract(vec4(p.xyxy) * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	q += dot(q, q.wzxy + 33.33);
	return fract((q.xxyz + q.yzzw) * q.zywx);
}
void fragment() {
	%s
	float h = COLOR.r, thick = COLOR.g;
	if (IN_SHADOW_PASS && h > 0.4) { discard; }
	vec2 flow = COLOR.ba * 2.0 - 1.0;
	vec4 best = vec4(0.5);
	float shade = 1.0;
	if (h > 0.01) {
		float blurred = smoothstep(0.45, 1.3, max(length(dFdx(UV)), length(dFdy(UV))) * fine);
		bool hit = false;
		for (int k = 0; k < 3; k++) {
			vec2 p = (UV - flow * h * lean * (0.7 + 0.25 * float(k))) * fine * (1.0 - 0.13 * float(k)) + float(k) * 17.3;
			vec2 along = normalize(flow + vec2(0.001));
			p = vec2(dot(p, along) * 0.2, dot(p, vec2(-along.y, along.x)));
			vec2 cell = floor(p);
			vec4 r = rnd(cell + float(k) * 41.0);
			float tall = thick * mix(0.35, 1.0, r.z);
			vec2 off = p - cell - 0.5 - (r.xy - 0.5) * 0.5;
			float wide = mix(mix(0.5, 0.14, clamp(h / max(tall, 0.01), 0.0, 1.0)), 0.6, blurred);
			if (h < tall && length(off) < wide) { hit = true; best = r; break; }
		}
		if (!hit) { discard; }
		shade = mix(0.3, 1.0, h / max(thick, 0.05));
	}
	vec3 c = mix(root, tip, h) * mix(0.55, 1.45, best.w);
	c = mix(c, vec3(0.27, 0.262, 0.25) * mix(0.55, 1.15, best.x), step(1.0 - grey, best.y));
	if (h < 0.01) { c = mix(scalp, root * 0.8, smoothstep(0.1, 0.75, thick)); shade = mix(1.0, 0.55, thick); }
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + (best.xyz - 0.5) * 0.4 * step(0.01, h));
	ALBEDO = c * mix(shade, 1.0, 0.25);
	AO = shade; AO_LIGHT_AFFECT = 0.6;
	bool skin = h < 0.01 && thick < 0.4;
	ROUGHNESS = skin ? 0.55 : 0.68;
	SPECULAR = skin ? 0.4 : 0.1;
	SSS_STRENGTH = skin ? 0.34 : 0.0;
}
"""
# root, tip, scalp, share of white, lean, strands on a metre
const HAIRS := {"oneill": [Color(0.075, 0.063, 0.052), Color(0.16, 0.145, 0.13), Color(0.25, 0.15, 0.095), 0.4, 0.006, 1500.0], "carter": [Color(0.3, 0.2, 0.09), Color(0.52, 0.37, 0.18), Color(0.29, 0.184, 0.128), 0.0, 0.022, 1150.0],
	"jackson": [Color(0.05, 0.03, 0.017), Color(0.105, 0.062, 0.034), Color(0.268, 0.165, 0.11), 0.0, 0.018, 1100.0], "tealc": [Color(0.008, 0.007, 0.006), Color(0.018, 0.016, 0.014), Color(0.05, 0.03, 0.02), 0.0, 0.0015, 950.0],
	"grey": [Color(0.05, 0.03, 0.018), Color(0.1, 0.062, 0.036), Color(0.25, 0.15, 0.1), 0.0, 0.0015, 1000.0], "soldier": [Color(0.03, 0.019, 0.011), Color(0.07, 0.045, 0.026), Color(0.25, 0.15, 0.1), 0.0, 0.003, 900.0],
	"jaffa": [Color(0.009, 0.008, 0.007), Color(0.022, 0.019, 0.016), Color(0.05, 0.03, 0.02), 0.0, 0.002, 900.0]}
# An eye is drawn whole: white with fine veins, iris with its threads and dark edge, pupil, and wet on top.
# Locks of hair (tools/groom.py): light runs along the hairs in two bands, a pale narrow one and a wide one in the colour of the hair, and some goes through.
# COLOR: how this lock differs in colour, and how much light gets there. Edges are dithered where the picture is smoothed over time.
const LOCKS := """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float smooth_edges;
instance uniform float gone = 0.0;
uniform float unseen = 0.0;
const float arm = 0.0;
varying vec3 strand;
varying float shift;
varying float open;
void fragment() {
	%s
	vec4 t = texture(picture, UV);
	vec4 b = texture(bumps, UV);
	float small = max(length(dFdx(UV)), length(dFdy(UV))) * 2048.0;
	float cover = t.a * (1.0 + 0.35 * clamp(log2(max(small, 1.0)), 0.0, 4.0));
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy + 5.588238 * floor(mod(TIME * 60.0, 64.0)), vec2(0.06711056, 0.00583715))));
	if (cover < (IN_SHADOW_PASS ? 0.45 : 0.42 + (grain - 0.5) * 0.7 * smooth_edges)) { discard; }
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 p1 = dFdx(VERTEX), p2 = dFdy(VERTEX);
	vec2 u1 = dFdx(UV), u2 = dFdy(UV);
	vec3 q1 = cross(p2, n), q2 = cross(n, p1);
	float side = sign(dot(n, cross(p1, p2)));
	vec3 tu = normalize((q1 * u1.x + q2 * u2.x) * side + vec3(1e-9)), tv = normalize((q1 * u1.y + q2 * u2.y) * side + vec3(1e-9));
	strand = normalize(tv + tu * (b.x - 0.5) * 0.3);
	shift = b.a - 0.5;
	open = COLOR.a;
	NORMAL = normalize(n + tu * (b.x * 2.0 - 1.0) * 0.6 / max(1.0, small * 0.25));      // from afar a hair has no sides
	ALBEDO = t.rgb * COLOR.rgb;
	AO = mix(0.35, 1.0, open);
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 0.7;
	SPECULAR = 0.12;
}
void light() {
	float to = dot(NORMAL, LIGHT);
	float shade = mix(0.3, 1.0, open);
	vec3 power = ATTENUATION * LIGHT_COLOR / PI * shade;
	DIFFUSE_LIGHT += clamp((to + 0.3) / 1.3, 0.0, 1.0) * power;
	DIFFUSE_LIGHT += pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 5.0) * 0.5 * open * power;
	vec3 h = normalize(LIGHT + VIEW);
	float a = dot(normalize(strand + NORMAL * (shift * 0.22 - 0.10)), h);
	float c = dot(normalize(strand + NORMAL * (shift * 0.30 + 0.14)), h);
	float lit = smoothstep(-0.15, 0.35, to);
	SPECULAR_LIGHT += (vec3(mix(0.010, 0.075, smoothstep(0.01, 0.12, ALBEDO.g))) * pow(max(1.0 - a * a, 0.0), 90.0) + ALBEDO * 0.5 * pow(max(1.0 - c * c, 0.0), 14.0)) * lit * power;
}
"""
const EYE := """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 iris : source_color = vec3(0.3, 0.2, 0.1);
uniform vec3 sclera : source_color = vec3(0.72, 0.68, 0.65);
uniform float gloss_rough = 0.18;
uniform float gloss_spec = 0.12;
instance uniform float gone = 0.0;
uniform float unseen = 0.0;
const float arm = 0.0;
float rnd(float x) { return fract(sin(x * 127.1) * 43758.5); }
float line(float x, float many) { float a = x * many; float i = floor(a); return mix(rnd(mod(i, many)), rnd(mod(i + 1.0, many)), smoothstep(0.0, 1.0, fract(a))); }
void fragment() {
	%s
	vec2 d = UV - vec2(0.5, 0.49);
	float r = length(d) / 0.215;
	float a = atan(d.y, d.x) / TAU + 0.5;
	float threads = 0.55 * line(a, 90.0) + 0.45 * line(a + r * 0.02, 37.0);
	vec3 coloured = iris * (0.4 + 0.75 * threads) * mix(1.2, 0.75, smoothstep(0.35, 0.95, r));
	coloured *= 1.0 - 0.75 * smoothstep(0.8, 1.0, r);
	coloured = mix(vec3(0.004), coloured, smoothstep(0.36, 0.42, r));
	float vein = pow(line(a, 23.0), 6.0) * smoothstep(1.3, 2.2, r);
	vec3 white = mix(sclera, vec3(0.66, 0.40, 0.36), clamp(smoothstep(1.7, 2.5, r) * 0.7 + vein * 0.35, 0.0, 1.0));
	ALBEDO = mix(coloured, white, smoothstep(0.96, 1.08, r)) * COLOR.r;      // the lids keep light from it
	NORMAL = normalize(NORMAL);
	ROUGHNESS = gloss_rough;
	SPECULAR = gloss_spec * smoothstep(0.3, 0.8, COLOR.r);
}
"""
# per-person eye finish: rough, specular, sclera colour (defaults in the EYE shader: 0.18, 0.12, warm off-white)
const EYES := {"carter": [0.22, 0.07, Color(0.70, 0.66, 0.635)], "shifu": [0.2, 0.1, Color(0.60, 0.55, 0.52)], "jacob": [0.2, 0.09, Color(0.60, 0.54, 0.50)], "hammond": [0.2, 0.09, Color(0.60, 0.55, 0.51)], "siler": [0.2, 0.09, Color(0.62, 0.57, 0.53)]}
const IRIS := {"oneill": Color(0.27, 0.34, 0.38), "tealc": Color(0.17, 0.09, 0.05), "carter": Color(0.36, 0.41, 0.435), "jackson": Color(0.28, 0.36, 0.44),
	"grey": Color(0.31, 0.41, 0.4), "soldier": Color(0.36, 0.3, 0.17), "hammond": Color(0.33, 0.375, 0.39), "siler": Color(0.31, 0.36, 0.35), "doctor": Color(0.24, 0.155, 0.085), "jaffa": Color(0.14, 0.075, 0.04), "walter": Color(0.3, 0.2, 0.11), "shifu": Color(0.32, 0.19, 0.095), "jacob": Color(0.20, 0.115, 0.06)}
const WATER := """shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
uniform sampler2D waves : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D behind : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture;
void fragment() {
	vec2 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec3 a = texture(waves, at * 0.16 + TIME * vec2(0.012, 0.018)).xyz + texture(waves, at * 0.31 - TIME * vec2(0.02, 0.011)).xyz - 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(a.x * 0.35, 1.0, a.y * 0.35, 0.0)).xyz);
	vec4 far = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	float deep = clamp((VERTEX.z - far.z / far.w) * 0.45, 0.0, 1.0);
	vec3 under = textureLod(behind, SCREEN_UV + a.xy * 0.02 * deep, deep * 2.0).rgb;
	float graze = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	float shore = 1.0 - smoothstep(0.0, 0.16, deep);
	float froth = smoothstep(0.5, 0.95, shore + (a.x + a.y) * 0.9) * shore;
	ALBEDO = mix(vec3(0.01, 0.03, 0.035), vec3(0.45, 0.5, 0.5), froth * 0.5);
	EMISSION = mix(under * exp(-deep * vec3(3.2, 1.3, 1.0)), vec3(0.002, 0.011, 0.012), deep * 0.8) * (1.0 - 0.8 * graze);
	ROUGHNESS = mix(0.05, 0.6, froth);
	SPECULAR = 0.6;
}
"""

const GROUND := """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
global uniform float baked_light;
%s
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 w = vec4(world, 1.0);
	vec4 t = vec4(0.0), b = vec4(0.5, 0.5, 1.0, 0.0);
%s
	vec3 n = normalize(NORMAL);
	vec3 tu = (VIEW_MATRIX * vec4(u0.xyz, 0.0)).xyz, tv = (VIEW_MATRIX * vec4(v0.xyz, 0.0)).xyz;
	tu = normalize(tu - n * dot(tu, n) + 1e-6);
	tv = normalize(tv - n * dot(tv, n) + 1e-6);
	vec3 m = b.xyz * 2.0 - 1.0;
	vec3 bent = normalize(tu * m.x + tv * m.y + n * max(m.z, 0.15));
	NORMAL = bent;
	ALBEDO = t.rgb;
	SPECULAR = 0.35;
	ROUGHNESS = clamp(1.0 - b.a * 0.7, 0.3, 1.0);
	%s
}
"""
# The original paints its sky on a small room that is always seen from the middle.
const SKY := """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 eye;
uniform vec3 haze = vec3(0.0);
uniform float plain = 0.0;
uniform bool once = false;
uniform vec2 first;
uniform vec2 span = vec2(1.0);
varying vec3 way;
void vertex() {
	way = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - eye;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * way * 100.0, 1.0);
	POSITION.z = POSITION.w * 1e-7;
}
void fragment() {
	float low = 1.0 - smoothstep(-0.05, 0.42, normalize(way).y);
	low *= low;
	vec2 half_ = 0.5 / vec2(textureSize(picture, 0));
	vec2 at = once ? clamp((UV - first) / span, half_, 1.0 - half_) : UV;     // a wall that has one picture: its edge would mix with the other edge, and a line stood in the sky
	ALBEDO = mix(textureGrad(picture, at, dFdx(UV), dFdy(UV)).rgb * 0.75, haze, max(low, plain));
}
"""

var scans: RefCounted
var folder: String
var shaders := {}
var textures := {}
var larger := {}                                            # what was read smaller than it is there: name to [file, side now, side there]
var plan := []                                             # and how large each becomes: [name, file, side]
var one_by_one := Mutex.new()
const Pictures := preload("res://pictures.gd")
const Space := preload("res://space.gd")
var blank: ImageTexture
static var known := false


func _init(content: String) -> void:
	folder = content.path_join("hd")
	scans = load("res://scans.gd").new(content)
	var i := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	i.fill(Color(0.35, 0.5, 0.6))
	blank = ImageTexture.create_from_image(i)
	if not known:
		known = true
		RenderingServer.global_shader_parameter_add("smooth_edges", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)
		RenderingServer.global_shader_parameter_add("baked_light", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.8)


## Reads the large versions of these pictures, if there are any.
func need(names: Array) -> void:
	one_by_one.lock()                                        # several threads read a map (main.fetch)
	read_in(names)
	one_by_one.unlock()


func read_in(names: Array) -> void:
	var files := []
	for n in names:
		for end in ["_c", "_n", "_h"]:
			if not textures.has(n + end) and not files.has(n + end + ".png") and (FileAccess.file_exists(folder.path_join(n + end + ".png")) or FileAccess.file_exists(folder.path_join("../people/" + n + end + ".png")) or FileAccess.file_exists(folder.path_join("../packed/" + n + end + ".res"))):      # packed alone: while it is made anew
				files.append(n + end + ".png")
	if files.is_empty():
		return
	var images := []
	images.resize(files.size())
	var work := WorkerThreadPool.add_group_task(func(n):
		var file: String = files[n]                          # with its type: without one, "+" can crash when several threads come to it first (CLAUDE.md: Threads)
		var better := folder.path_join("../people/" + file)      # what tools/people.py made of it
		images[n] = Pictures.read(better if FileAccess.file_exists(better) else folder.path_join(file)), files.size(), 6)
	WorkerThreadPool.wait_for_group_task_completion(work)
	for n in files.size():
		var i: Image = images[n]
		var name_: String = files[n].get_basename()
		var better := folder.path_join("../people/" + files[n])
		var of_people := FileAccess.file_exists(better)
		var first: int = Pictures.SIDE[1 if of_people or name_.contains("Hummer") or name_.contains("elevator_door") else 0]      # enough to begin with, sharpen() does the rest
		var there := maxi(i.get_width(), i.get_height()) if i else 0
		if there > first and i.has_mipmaps():
			larger[name_] = [better if of_people else folder.path_join(files[n]), first, there]
			i = Pictures.fit(i, first)
		textures[name_] = ImageTexture.create_from_image(i)


const FIRST := ["_sky_", "wep_P90", "M02_rockwall_02", "M05_elevator_wall"]      # a sky fills the screen, the P90 is close to it, and these walls are all around


## Gives the pictures their full size as far as the graphics card has room, for all of them at 4096 do not fit on one with 8 GB, and then everything gets very slow.
## Those of FIRST get theirs at once, then all go to 2048, and then to 4096. `gain` is from tools/sharpest.py: what shows most of it comes first; people and weapons are not in it and come before the walls.
## Does a few at each call, for the loading screen to move; true if there is more to do.
func sharpen(gain: Dictionary, most := 6) -> bool:
	if larger:
		var names := larger.keys()
		var worth := {}
		for n: String in names:
			var picture := n.left(-2)
			worth[n] = gain[picture] * (0.25 if scans.rule(picture) else 1.0) if gain.has(picture) else 1e6      # under a scan little of it is seen
		names.sort_custom(func(a, b): return worth[a] > worth[b])
		var room := float(Pictures.room())
		var becomes := {}
		var first := names.filter(func(n): return FIRST.any(func(k): return (n.left(-2) + "_").contains(k if k.ends_with("_") else k + "_")))
		for go in [[first, 4096], [names, 2048], [names, 4096]]:
			var side: int = go[1]
			for n in go[0]:
				var now: int = becomes.get(n, larger[n][1])
				var cost: float = (side * side - now * now) * 4.0 / 3.0 / 1048576.0      # a byte for each point, and its smaller sizes
				if larger[n][2] >= side and now < side and cost < room:
					becomes[n] = side
					room -= cost
		for n in becomes:
			plan.append([n, larger[n][0], becomes[n]])
		var at := func(side: int) -> int: return names.filter(func(n): return becomes.get(n, larger[n][1]) == side).size()
		print("pictures read at 4096: %d, at 2048: %d, at 1024: %d; %d there at 4096; %d MB to spare" % [at.call(4096), at.call(2048), at.call(1024), names.filter(func(n): return larger[n][2] == 4096).size(), room])
		larger.clear()
	var now := plan.slice(0, most)
	plan = plan.slice(most)
	var images := []
	images.resize(now.size())
	if now:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(k): images[k] = Pictures.fit(Pictures.read(now[k][1]), now[k][2]), now.size(), 6))
	for k in now.size():
		textures[now[k][0]].set_image(images[k])             # the same texture, so every material has it
	return not plan.is_empty()


func shader(modes: String, more: String, person := false) -> Shader:
	var key := modes + more
	if not shaders.has(key):
		var s := Shader.new()
		s.code = HEAD % [modes, PERSON if person else "", more]
		shaders[key] = s
	return shaders[key]


var fits := {}


## Skin seen from near is not smooth.
func pores() -> Texture2D:
	if not textures.has("pores"):
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.frequency = 0.13
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		var i := n.get_seamless_image(256, 256)
		i.convert(Image.FORMAT_RGBA8)
		i.bump_map_to_normal_map(3.0)
		var d := i.get_data()
		var slow := FastNoiseLite.new()
		slow.frequency = 0.02
		slow.fractal_octaves = 4
		var cloud := slow.get_seamless_image(256, 256).get_data()
		for k in range(0, d.size(), 4):
			d[k + 2] = clampi(150 + (cloud[k / 4] - 128) * 2 / 3, 60, 235)      # how rough, and no shade
			d[k + 3] = 255
		i.set_data(256, 256, false, Image.FORMAT_RGBA8, d)
		i.generate_mipmaps()
		textures["pores"] = ImageTexture.create_from_image(i)
	return textures["pores"]


## Old bronze, for a thing that has to be seen and has no picture.
func bronze() -> StandardMaterial3D:
	if not textures.has("bronze"):
		var n := FastNoiseLite.new()
		n.frequency = 0.03
		n.fractal_octaves = 5
		var i := n.get_seamless_image(256, 256)
		var bumps := i.duplicate() as Image
		bumps.convert(Image.FORMAT_RGBA8)
		bumps.bump_map_to_normal_map(0.7)
		bumps.generate_mipmaps()
		i.convert(Image.FORMAT_RGB8)
		for y in 256:
			for x in 256:
				var v := i.get_pixel(x, y).r
				i.set_pixel(x, y, Color(0.44, 0.33, 0.18).lerp(Color(0.3, 0.27, 0.17), smoothstep(0.35, 0.8, v)) * (0.9 + 0.2 * v))
		i.generate_mipmaps()
		textures["bronze"] = ImageTexture.create_from_image(i)
		textures["bronze_n"] = ImageTexture.create_from_image(bumps)
	var out := StandardMaterial3D.new()
	out.albedo_texture = textures["bronze"]
	out.normal_enabled = true
	out.normal_texture = textures["bronze_n"]
	out.metallic = 0.55
	out.roughness = 0.5
	out.uv1_triplanar = true
	out.uv1_scale = Vector3.ONE * 2.5
	return out


## Thor's ship in mission 1 lies above the Earth: the walls of its sky, the pane of the bridge and the great window of the stasis room show what is out there (space.gd), not the pictures the map names.
func outside(name_: String) -> bool:
	if not (name_.contains("_lite_space") or name_.contains("_lite_stars") or name_.contains("_lite_moon") or name_.contains("_lite_earth") or name_.contains("_lite_dome")):
		return false
	if not shaders.has("outside"):
		var at := func(heading: float, up: float) -> Vector3: return Vector3(0, 0, -1).rotated(Vector3.RIGHT, deg_to_rad(up)).rotated(Vector3.UP, -deg_to_rad(heading))
		shaders["outside"] = Space.view(folder.get_base_dir(), "Prologue.earth", at.call(342.0, -20.0) * 0.70, at.call(72.0, 14.0) * 0.045, at.call(218.0, 24.0), at.call(20.0, 30.0))
	return true


func dress(source: Material, baked: bool, moves := false, person := false) -> ShaderMaterial:
	var old := source as BaseMaterial3D
	if old and old.resource_name in ["none", "Engine.BlackTexture"]:      # the original does not draw what has no material
		if not shaders.has("nothing"):
			var s := Shader.new()
			s.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled;\nuniform bool gone = true;\nvoid fragment() { if (gone) { discard; } ALBEDO = vec3(0.0); }"
			shaders["nothing"] = s
		var empty := ShaderMaterial.new()
		empty.shader = shaders["nothing"]
		empty.set_shader_parameter("gone", old.resource_name == "none")
		return empty
	if old and old.resource_name.contains("M03_hull_"):      # the Asgard ships seen from their windows: in the sun, and none of the light of the rooms reaches them
		var hull := ShaderMaterial.new()
		if not shaders.has("hull"):
			var s := Shader.new()
			s.code = OUTSIDE
			shaders["hull"] = s
		hull.shader = shaders["hull"]
		var its_ := String(old.get_meta("picture", ""))
		hull.set_shader_parameter("picture", textures.get(its_ + "_c", old.albedo_texture))
		hull.set_shader_parameter("bumps", textures.get(its_ + "_n"))
		return hull
	if person and old and old.resource_name.contains(" fur "):
		if not shaders.has("fur"):
			var s := Shader.new()
			s.code = FUR % FADE
			shaders["fur"] = s
		var hair := ShaderMaterial.new()
		hair.shader = shaders["fur"]
		var h: Array = HAIRS[old.resource_name.get_slice(" fur ", 1).to_lower()]
		for i in 6:
			hair.set_shader_parameter(["root", "tip", "scalp", "grey", "lean", "fine"][i], Vector3(h[i].r, h[i].g, h[i].b) if i < 3 else h[i])
		var own := old.albedo_color.srgb_to_linear()
		hair.set_shader_parameter("scalp", Vector3(own.r, own.g, own.b))
		return hair
	var plain := String(old.get_meta("picture", "")) if old else ""
	if old and old.resource_name == "energy" or plain.contains("Anubis_Torso") or plain.contains("Anubis_Face"):
		return anubis(plain)
	var r: Array = scans.rule(plain)
	if r and not person and textures.has(plain + "_c") and old.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		var wall: ShaderMaterial = scans.wall(r, textures[plain + "_c"], textures[plain + "_n"], baked, moves, textures.get(plain + "_h"))
		if plain.contains("M02_tent"):
			wall.set_shader_parameter("cloth", 1.0)
		if plain.contains("M17_airduct_01"):                 # its walls face inwards, for whoever crawls through it, but the tutorial's hang open under the ceiling
			wall.shader = scans.shader("wall both", scans.WALL.replace("specular_schlick_ggx;", "specular_schlick_ggx, cull_disabled;"))
		for k in PAINTED:
			if plain.ends_with(k):
				wall.set_shader_parameter("painted", PAINTED[k])
		return wall
	var modes := "diffuse_burley, specular_schlick_ggx"
	var more := FADE if person else LIT if baked else ""
	var skin: bool = person and ["head", "hands", "face", "thomas"].any(func(k): return plain.to_lower().contains(k)) and not plain.to_lower().contains("serpent") and not plain.to_lower().contains("hair") and not plain.to_lower().contains("glove")
	if skin:
		more += SKIN
	elif person and ["oneill_torso", "oneill_legs", "tealc_torso", "sg1_packs", "hud_sleeve"].any(func(k): return plain.contains(k)):
		more += UNIFORM
	elif person and plain.contains("light_serpent"):
		more += ARMOUR
	elif plain.contains("strands") or (old and old.resource_name.contains("strands")):
		more += "\n	ROUGHNESS = 0.68; SPECULAR = 0.1; ALBEDO *= COLOR.rgb; AO = COLOR.a; AO_LIGHT_AFFECT = 0.45; TANGENT = normalize(tu); BINORMAL = normalize(tv); ANISOTROPY = -0.75;"
	if person and plain.to_lower().contains("eye"):
		var wet := ShaderMaterial.new()
		if not shaders.has("eye"):
			var s := Shader.new()
			s.code = EYE % FADE
			shaders["eye"] = s
		wet.shader = shaders["eye"]
		for k in IRIS:
			if plain.to_lower().contains(k):
				wet.set_shader_parameter("iris", IRIS[k])
				if EYES.has(k):
					wet.set_shader_parameter("gloss_rough", EYES[k][0])
					wet.set_shader_parameter("gloss_spec", EYES[k][1])
					wet.set_shader_parameter("sclera", EYES[k][2])
		return wet
	if old and (old.resource_name.contains("strands") or old.resource_name.contains("_scalp")) and textures.has(String(old.get_meta("picture", "")) + "_c"):
		var hair := ShaderMaterial.new()
		if not shaders.has("locks"):
			var s := Shader.new()
			s.code = LOCKS % FADE
			shaders["locks"] = s
		hair.shader = shaders["locks"]
		var its := String(old.get_meta("picture", ""))
		hair.set_shader_parameter("picture", textures[its + "_c"])
		hair.set_shader_parameter("bumps", textures[its + "_n"])
		return hair
	if old and old.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		modes += ", cull_disabled, alpha_to_coverage"
		more += "\n	ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.4; if (!FRONT_FACING) { NORMAL = -NORMAL; } BACKLIGHT = t.rgb * %s;" % ("0.1" if plain.contains("strands") else "0.35")
	elif old and old.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		modes += ", cull_disabled, depth_draw_opaque"
		more += "\n	ALPHA = t.a;"
	var out := ShaderMaterial.new()
	out.shader = shader(modes, more, person)
	var picture: Texture2D = old.albedo_texture if old else null
	var name_ := String(old.get_meta("picture", "")) if old else ""
	if textures.has(name_ + "_c"):
		out.set_shader_parameter("picture", textures[name_ + "_c"])
		if textures.has(name_ + "_n"):
			out.set_shader_parameter("bumps", textures[name_ + "_n"])
	elif old and old.resource_name.contains("camo"):
		var i := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		i.fill(Color(0.24, 0.26, 0.17))
		out.set_shader_parameter("picture", ImageTexture.create_from_image(i))
		out.set_shader_parameter("gloss", 0.0)
		return out
	else:
		out.set_shader_parameter("picture", picture if picture else blank)
	var low := (name_ + " " + (old.resource_name if old else "")).to_lower()
	if skin:
		var made := folder.path_join("../people/skin.png")      # by tools/faces.py, and how often it fits on each picture
		if FileAccess.file_exists(made):
			if not textures.has("skin"):
				textures["skin"] = ImageTexture.create_from_image(Pictures.read(made))
				fits = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("../people/skin.json")))
			out.set_shader_parameter("weave", textures["skin"])
			out.set_shader_parameter("cloth", float(fits.get("new" if plain.begins_with("new_") else plain, 12.0)) * (0.7 if plain.ends_with("_back") else 1.0))
			out.set_shader_parameter("rough_", 0.8)
		else:
			out.set_shader_parameter("weave", pores())
			out.set_shader_parameter("cloth", 40.0)
			out.set_shader_parameter("rough_", 0.7)
		if plain == "new_tealc_head":
			out.set_shader_parameter("emblem", Vector4(0.5, 0.115, 0.09, 0.06))
		elif plain.contains("tealc_head") and not plain.begins_with("new_"):
			out.set_shader_parameter("emblem", Vector4(0.5, 0.362, 0.09, 0.06))
	elif person and stuff(plain, out):
		pass
	elif scans.here():
		for d in DETAIL:
			if d[0].any(func(k): return low.contains(k)):
				out.set_shader_parameter("weave", scans.texture(d[1] + "_n"))
				out.set_shader_parameter("grain", scans.texture(d[1] + "_a"))
				out.set_shader_parameter("mean", scans.mean(d[1]))
				for i in 4:
					out.set_shader_parameter(["cloth", "rough_", "tone", "metal"][i], d[2 + i])
				break
	var is_crystal := low.contains("crystal") and not low.contains("floor") and not low.contains("dirt")
	if is_crystal or not picture:
		out.set_shader_parameter("gloss", 1.7)
		out.set_shader_parameter("shine", 0.9)
		out.set_shader_parameter("relief", 0.6)
	elif low.contains("head") or low.contains("hands"):
		out.set_shader_parameter("gloss", 0.75)
		out.set_shader_parameter("relief", 0.5)
	elif low.contains("wep_") or low.contains("serpent_torso"):
		out.set_shader_parameter("gloss", 1.35)
		out.set_shader_parameter("shine", 0.8)
	if (low.contains("sg_command_") or low.contains("siler_walter")) and (low.contains("torso") or low.contains("legs")):      # plain cloth
		out.set_shader_parameter("gloss", 0.35)
		out.set_shader_parameter("shine", 0.25)
	if low.contains("replicator_"):                         # bare metal
		out.set_shader_parameter("metal", 0.85)
		out.set_shader_parameter("gloss", 1.1)
		out.set_shader_parameter("shine", 0.9)
	if low.contains("supersoldier_"):                       # dull black plate
		out.set_shader_parameter("gloss", 0.7)
		out.set_shader_parameter("shine", 0.35)
	if low.contains("hud_hands_glove"):                     # worn leather, not lacquer
		out.set_shader_parameter("gloss", 0.45)
		out.set_shader_parameter("shine", 0.3)
	if low.contains("m01b_"):                             # Thor's ship: lacquer and stone polished so smooth that the picture's small errors would show in it
		out.set_shader_parameter("relief", 0.8 if low.contains("flutes") or low.contains("tiles") else 0.3)
		if low.contains("steel") or low.contains("tiles") or low.contains("copper"):
			out.set_shader_parameter("metal", 0.45)
	if low.contains("_lite_"):                            # strips of light on ships, doors and stands
		out.set_shader_parameter("glow", 1.0)
	if low.contains("position_device"):
		out.set_shader_parameter("metal", 0.85)
		out.set_shader_parameter("gloss", 1.3)
		out.set_shader_parameter("glow", 1.0 if low.contains("lines") else 0.0)
	if low.contains("light") and low.contains("crystal") or low.contains("redlight") or not picture:
		out.set_shader_parameter("glow", 0.5)
	return out


## His hood and his cloak (tools/anubis.py, anubis.gd).
func anubis(picture: String) -> ShaderMaterial:
	var what := "cloak" if picture else "energy"
	if not shaders.has(what):
		var s := Shader.new()
		s.code = Anubis.cloak(FADE) if picture else Anubis.energy(FADE)
		shaders[what] = s
	var out := ShaderMaterial.new()
	out.shader = shaders[what]
	if picture:
		if not textures.has("anubis_crinkle"):
			textures["anubis_crinkle"] = ImageTexture.create_from_image(Pictures.read(folder.path_join("anubis_crinkle_n.png")))
		out.set_shader_parameter("crinkle", textures["anubis_crinkle"])
		out.set_shader_parameter("picture", textures.get(picture + "_c", blank))
		out.set_shader_parameter("robe", 1.0 if picture.contains("Torso") else 0.0)
	return out


## Weave, mail and plate that tools/costumes.py made: which two, and how often they fit on the picture.
const STUFFS := {"oneill_torso": ["ripstop", 23.0, "nylon", 17.0], "oneill_legs": ["ripstop", 23.0, "nylon", 17.0], "tealc_torso": ["ripstop", 23.0, "nylon", 17.0],
	"sg1_packs": ["ripstop", 30.0, "nylon", 22.0], "light_serpent": ["plate", 9.0, "mail", 11.0], "hud_sleeve": ["ripstop", 11.0, "nylon", 9.0]}


func stuff(picture: String, out: ShaderMaterial) -> bool:
	for k in STUFFS:
		if not picture.contains(k) or not FileAccess.file_exists(folder.path_join("../people/" + STUFFS[k][0] + ".png")):
			continue
		for i in [0, 2]:
			var name_: String = STUFFS[k][i]
			if not textures.has(name_):
				textures[name_] = ImageTexture.create_from_image(Pictures.read(folder.path_join("../people/" + name_ + ".png")))
			out.set_shader_parameter("weave" if i == 0 else "weave2", textures[name_])
			out.set_shader_parameter("cloth" if i == 0 else "cloth2", STUFFS[k][i + 1])
		out.set_shader_parameter("rough_", 0.8)
		return true
	return false


## Pictures of walls with grass painted at the foot, and where it begins.
const PAINTED := {"M02_rockwall_11": 0.73, "M02_rockwall_temple_02": 0.69, "M02_wall_01": 0.68}
## What lies on the enlarged pictures of things that move: parts of names, scan, how often on the picture, relief, colour, metal.
const DETAIL := [
	[["doctor_torso", "hammond_torso", "walter_torso", "walter_legs"], "stretch_poplin", 9.0, 0.6, 0.0, 0.0],
	[["shifu_robe", "shifu_sleeves"], "stretch_poplin", 7.0, 0.9, 0.0, 0.0],
	[["jacob_limbs"], "stretch_poplin", 7.0, 0.8, 0.0, 0.0],
	[["jacob_dress"], "fabric_leather_01", 7.0, 0.45, 0.15, 0.0],
	[["oneill_torso", "oneill_legs", "tealc_torso", "sg1_packs"], "stretch_poplin", 9.0, 0.7, 0.0, 0.0],
	[["hud_hands_glove"], "fabric_leather_01", 5.0, 0.8, 0.25, 0.0],
	[["serpent"], "fabric_leather_01", 4.0, 0.9, 0.5, 0.25],
	[["p90_redlight"], "leather_white", 1.0, 0.0, 0.0, 0.0],
	[["wep_p90"], "leather_white", 7.0, 0.5, 0.2, 0.1],
	[["wep_staff"], "green_metal_rust", 3.0, 0.35, 0.4, 0.55],
	[["hummer_wheel"], "rubberized_track", 5.0, 0.9, 0.4, 0.0],
	[["hummer"], "green_metal_rust", 3.0, 0.35, 0.6, 0.15],
	[["semektet"], "green_metal_rust", 3.0, 0.35, 0.55, 0.5],
	[["gate_"], "green_metal_rust", 3.0, 0.35, 0.5, 0.45],
	[["captain_torso"], "fabric_leather_01", 5.0, 0.7, 0.35, 0.2],
	[["supersoldier_"], "fabric_leather_01", 6.0, 0.6, 0.3, 0.1],
]


func ground(t: Dictionary, pictures: String) -> ShaderMaterial:
	if scans.here() and scans.knows(t):
		return scans.ground(t, pictures, textures, blank)
	var layers: Array = t["layers"]
	var head := ""
	var body := ""
	for i in layers.size():
		head += "uniform sampler2D c%d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;\nuniform sampler2D n%d : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;\nuniform sampler2D a%d : filter_linear, repeat_disable;\nuniform vec4 u%d; uniform vec4 v%d;\n" % [i, i, i, i, i]
		body += "	{ vec2 at = vec2(dot(u%d, w), dot(v%d, w)); float a = %s; t = mix(t, texture(c%d, at), a); b = mix(b, texture(n%d, at), a); }\n" % [i, i, "1.0" if i == 0 else "texture(a%d, UV).a" % i, i, i]
	var m := ShaderMaterial.new()
	var key := "ground%d" % layers.size()
	if not shaders.has(key):
		var s := Shader.new()
		s.code = GROUND % [head, body, LIT.replace("* 2.0 + 0.1", "* 1.25 + 0.06")]        # a guess: with twice the light, as on walls, it outshines them
		shaders[key] = s
	m.shader = shaders[key]
	for i in layers.size():
		var l: Dictionary = layers[i]
		m.set_shader_parameter("c%d" % i, textures.get(l["picture"] + "_c", blank))
		m.set_shader_parameter("n%d" % i, textures.get(l["picture"] + "_n"))
		var cover := Image.load_from_file(pictures.path_join(l["cover"] + ".png"))
		m.set_shader_parameter("a%d" % i, ImageTexture.create_from_image(cover) if cover else blank)
		m.set_shader_parameter("u%d" % i, Vector4(l["u"][0], l["u"][1], l["u"][2], l["u"][3]))
		m.set_shader_parameter("v%d" % i, Vector4(l["v"][0], l["v"][1], l["v"][2], l["v"][3]))
	return m


func sky(source: Material, eye: Vector3, haze: Color, places: PackedVector2Array) -> ShaderMaterial:
	var old := source as BaseMaterial3D
	var m := ShaderMaterial.new()
	if not shaders.has("sky"):
		var s := Shader.new()
		s.code = SKY
		shaders["sky"] = s
	m.shader = shaders["sky"]
	var name_ := String(old.get_meta("picture", "")) if old else ""
	m.set_shader_parameter("picture", textures.get(name_ + "_c", old.albedo_texture if old and old.albedo_texture else blank))
	var part := Rect2(places[0], Vector2.ZERO) if places else Rect2()
	for p in places:
		part = part.expand(p)
	m.set_shader_parameter("once", (part.size - Vector2.ONE).length() < 0.02)       # the numbers are kept in 16 bits, and are off by some points of the picture
	m.set_shader_parameter("span", part.size)
	m.set_shader_parameter("first", part.position)
	m.set_shader_parameter("eye", eye)
	m.set_shader_parameter("haze", Vector3(haze.r, haze.g, haze.b))
	m.set_shader_parameter("plain", 0.0 if old and old.albedo_texture else 1.0)
	return m


func water() -> ShaderMaterial:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var waves := NoiseTexture2D.new()
	waves.width = 512
	waves.height = 512
	waves.seamless = true
	waves.as_normal_map = true
	waves.bump_strength = 6.0
	waves.generate_mipmaps = true
	waves.noise = noise
	var s := Shader.new()
	s.code = WATER
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("waves", waves)
	return m


static func soft(inner := Color.WHITE, outer := Color(1, 1, 1, 0), size := 64) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, inner)
	g.set_color(1, outer)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = size
	t.height = size
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	return t
