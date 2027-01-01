extends RefCounted
## Anubis: what fills his hood, and the cloth of his cloak. The model and the relief are made by tools/anubis.py.

## No face: black smoke that turns slowly, seen through five layers, with a few faint glints. It stirs more while he speaks (voice).
const ENERGY := """shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
instance uniform float gone = 0.0;
instance uniform float voice = 0.0;
uniform float unseen = 0.0;
const float arm = 0.0;
varying vec3 at;
varying vec3 eye;
void vertex() {
	at = VERTEX;
	eye = VERTEX - (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}
float rnd(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(rnd(i), rnd(i + vec3(1, 0, 0)), f.x), mix(rnd(i + vec3(0, 1, 0)), rnd(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(rnd(i + vec3(0, 0, 1)), rnd(i + vec3(1, 0, 1)), f.x), mix(rnd(i + vec3(0, 1, 1)), rnd(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float smoke(vec3 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 7.0) * 0.27 + noise(p * 4.3 + 3.0) * 0.15 + noise(p * 9.0) * 0.08;
}
void fragment() {
	%s
	vec3 run = normalize(eye) * 0.017;
	vec2 to = UV * 2.0 - 1.0;
	float inside = 1.0 - smoothstep(0.35, 0.95, length(to * vec2(1.05, 0.95)));      // black towards the cloth
	vec3 sum = vec3(0.0);
	float left = 1.0;
	for (int i = 0; i < 5; i++) {
		vec3 p = (at + run * float(i)) * vec3(13.0, 7.0, 13.0);
		vec3 bend = vec3(noise(p * 0.8 + vec3(0.0, TIME * 0.21, 4.0)), noise(p * 0.7 + vec3(9.0, 0.0, TIME * 0.17)), noise(p * 0.8 + vec3(TIME * 0.13, 5.0, 0.0))) - 0.5;
		p += bend * 3.2 + vec3(0.0, -TIME * 0.28, TIME * 0.07);
		float d = smoothstep(0.44, 0.76, smoke(p * 1.5));
		float vein = pow(1.0 - abs(noise(p * 2.6 + 11.0) * 2.0 - 1.0), 9.0) * smoothstep(0.4, 0.75, noise(p * 0.6 + 21.0));
		sum += left * (d * vec3(0.0092, 0.0080, 0.0105) + vein * vec3(0.0125, 0.0115, 0.0150));
		left *= 1.0 - d * 0.45;
	}
	vec3 q = vec3(at.x * 75.0, at.y * 30.0, TIME * 0.45);
	float glint = pow(noise(q + vec3(noise(q * 1.7) * 1.6, -TIME * 0.35, 0.0)), 11.0) * (1.0 - smoothstep(0.0, 0.5, abs(to.x)));
	sum += glint * vec3(0.30, 0.29, 0.31);
	ALBEDO = sum * inside * (1.0 + 1.1 * voice);
}
"""

## Thin cloth that was crushed: nearly black, but it shines on every crease. The strip down his front is blue and violet, the hood's rim a dull red.
const CLOAK := """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crinkle : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float robe = 0.0;                                  // 1 on the robe, 0 on hood and hands
instance uniform float gone = 0.0;
uniform float unseen = 0.0;
const float arm = 0.0;
void fragment() {
	%s
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 p1 = dFdx(VERTEX), p2 = dFdy(VERTEX);
	vec2 u1 = dFdx(UV), u2 = dFdy(UV);
	vec3 q1 = cross(p2, n), q2 = cross(n, p1);
	float side = sign(dot(n, cross(p1, p2)));
	vec3 tu = normalize((q1 * u1.x + q2 * u2.x) * side + vec3(1e-9)), tv = normalize((q1 * u1.y + q2 * u2.y) * side + vec3(1e-9));
	vec3 c = texture(picture, UV).rgb;
	vec2 uv = UV * mix(vec2(1.3), vec2(1.5), robe);
	vec4 a = texture(crinkle, uv), b = texture(crinkle, uv.yx * 3.1 + 0.37);
	vec2 lean = (a.xy * 2.0 - 1.0) * 0.62 + (b.yx * 2.0 - 1.0) * 0.16;
	float violet = robe * (1.0 - smoothstep(0.044, 0.05, fract(UV.x)));
	float red = (1.0 - robe) * smoothstep(1.5, 2.4, c.r / (c.b + 0.0004)) * smoothstep(0.0002, 0.0012, c.r);
	float high = a.a * 0.7 + b.a * 0.3;
	NORMAL = normalize(n + tu * lean.x + tv * lean.y);
	vec3 dark = c * 0.5 + vec3(0.0075, 0.005, 0.0055);
	dark = mix(dark, mix(vec3(0.012, 0.010, 0.05), vec3(0.055, 0.032, 0.13), b.a), violet);
	dark = mix(dark, vec3(0.105, 0.020, 0.021), red * 0.9);
	ALBEDO = dark * mix(0.45, 1.35, high);
	ROUGHNESS = mix(mix(0.55, 0.30, high), 0.62, red);
	SPECULAR = mix(mix(0.42, 0.7, violet), 0.2, red);
	AO = mix(0.5, 1.0, high);
	AO_LIGHT_AFFECT = 0.4;
}
"""


static func energy(fade: String) -> String:
	return ENERGY % fade


static func cloak(fade: String) -> String:
	return CLOAK % fade
