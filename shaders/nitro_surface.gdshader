shader_type spatial;
// Shader stylized Nitro Rush: cel-shading 3 tingkat, rim light, pantulan langit palsu, fog jarak, neon emissive.
// unshaded + cull_disabled => murah untuk GPU low-end (PowerVR GE8320).
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tiling = 1.0;
uniform float emis = 0.0;
uniform float rim = 0.2;
uniform float gloss = 1.0;
uniform vec4 fog_col : source_color = vec4(0.5, 0.6, 0.8, 1.0);
uniform float fog_dens = 0.004;

varying vec3 wn;
varying vec3 wp;

void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = texture(tex, UV * tiling).rgb * tint.rgb;
	vec3 n = normalize(wn);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 L = normalize(vec3(0.35, 0.85, 0.4));
	float ndl = abs(dot(n, L));
	float band = ndl < 0.30 ? 0.55 : (ndl < 0.65 ? 0.80 : 1.05);
	vec3 col = base * band;
	float r = pow(1.0 - clamp(abs(dot(n, v)), 0.0, 1.0), 3.0) * rim;
	col += r * fog_col.rgb * 1.2;
	vec3 refl = reflect(-v, n);
	float sky = clamp(refl.y * 0.5 + 0.5, 0.0, 1.0);
	col += gloss * 0.08 * sky * sky * fog_col.rgb * ndl;
	col += emis * base * 1.5;
	float d = distance(CAMERA_POSITION_WORLD, wp);
	float fog = clamp(exp2(-(fog_dens * d) * (fog_dens * d) * 1.4427), 0.0, 1.0);
	col = mix(fog_col.rgb, col, fog);
	ALBEDO = col;
}
