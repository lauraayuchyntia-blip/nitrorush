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
	// cel lembut: 3 tingkat dengan transisi halus (tidak bergerigi)
	float lit = smoothstep(0.10, 0.24, ndl) * 0.28 + smoothstep(0.45, 0.62, ndl) * 0.30;
	// cahaya langit (atas) vs pantulan tanah (bawah)
	float hemi = n.y * 0.5 + 0.5;
	vec3 amb = mix(vec3(0.30, 0.26, 0.24), mix(fog_col.rgb, vec3(1.0), 0.45), hemi);
	vec3 col = base * (0.42 + lit + amb * 0.20);
	// matahari hangat di sisi terang
	col += base * vec3(1.0, 0.82, 0.55) * smoothstep(0.62, 0.95, ndl) * 0.16;
	// sorot spekular bergaya (blinn, 2 tingkat) untuk cat mengkilap
	vec3 h = normalize(L + v);
	float sp = pow(max(abs(dot(n, h)), 0.0), 56.0);
	col += vec3(1.0) * (smoothstep(0.35, 0.55, sp) * 0.22 + smoothstep(0.80, 0.92, sp) * 0.35) * gloss * 0.45;
	// rim & pantulan langit (fresnel)
	float fr = pow(1.0 - clamp(abs(dot(n, v)), 0.0, 1.0), 3.0);
	col += fr * rim * fog_col.rgb * 1.3;
	vec3 refl = reflect(-v, n);
	float sky = clamp(refl.y * 0.5 + 0.5, 0.0, 1.0);
	col += gloss * (0.05 + 0.25 * fr) * sky * sky * mix(fog_col.rgb, vec3(1.0), 0.5);
	// AO palsu: gelap dekat tanah
	col *= mix(0.78, 1.0, smoothstep(-0.2, 1.4, wp.y - floor(wp.y / 40.0) * 0.0 + 0.0));
	col += emis * base * 1.6;
	// tonemap ringan + sedikit saturasi supaya warna "pop"
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, 1.12);
	col = col / (1.0 + max(col - 1.0, 0.0) * 0.6);
	float d = distance(CAMERA_POSITION_WORLD, wp);
	float fog = clamp(exp2(-(fog_dens * d) * (fog_dens * d) * 1.4427), 0.0, 1.0);
	col = mix(fog_col.rgb, col, fog);
	ALBEDO = col;
}
