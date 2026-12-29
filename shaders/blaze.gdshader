shader_type spatial;
render_mode unshaded, cull_back;
// Fire, smoke and dust with a body: solid shapes in three flat tones that burn away in holes.
// INSTANCE_CUSTOM is (age 0 to 1, seed, 0 tongue or 1 puff, heat).
uniform sampler2D noise : filter_linear, repeat_enable;
varying flat vec4 mark;
varying vec3 way;
varying vec3 spot;

void vertex() {
	mark = INSTANCE_CUSTOM;
	if (mark.z < 0.5) {
		float lick = TIME * 7.0 + mark.y * 40.0;
		VERTEX.x += sin(lick + UV.y * 4.0) * 0.26 * UV.y;
		VERTEX.z += cos(lick * 0.8 + UV.y * 3.3) * 0.2 * UV.y;
	} else {
		float n = textureLod(noise, NORMAL.xy * 0.33 + NORMAL.z * 0.21 + mark.y + mark.x * 0.12, 0.0).r;
		VERTEX += NORMAL * (n - 0.5) * 1.3;
	}
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float age = mark.x;
	bool tongue = mark.z < 0.5;
	vec2 at = tongue ? vec2(UV.x + mark.y, UV.y * 0.45 - TIME * 0.8) : vec2(UV.x, UV.y * 0.7 - age * 0.35) + mark.y;
	float n = smoothstep(0.28, 0.72, texture(noise, at).r);
	float gone = tongue ? age * 1.1 + UV.y * 0.55 - 0.42 : smoothstep(0.3, 1.0, age) * 1.04 - 0.02;
	if (n < gone) {
		discard;
	}
	float facing = max(dot(normalize(way), normalize(CAMERA_POSITION_WORLD - spot)), 0.0);
	float v = facing * 0.75 + (n - 0.5) * 0.8 + mark.w - age * (tongue ? 0.5 : 1.15) - (tongue ? UV.y * 0.35 : 0.0);
	vec3 c = COLOR.rgb;
	vec3 hot = min(mix(c, vec3(1.0), 0.35) + c * 0.36, vec3(1.0));
	vec3 low = tongue ? c * mix(c, vec3(0.8), 0.25) * 0.8 : mix(c * mix(c, vec3(0.8), 0.25) * 0.8, vec3(0.23, 0.2, 0.23), smoothstep(0.2, 0.6, age) * step(0.0, mark.w));
	vec3 tone = mix(low, c, smoothstep(0.34, 0.39, v));
	tone = mix(tone, hot, smoothstep(0.76, 0.81, v));
	// Edges glow where the shape burns away.
	tone = mix(tone, c, smoothstep(0.1, 0.03, n - gone) * step(0.02, gone) * COLOR.a);
	ALBEDO = pow(max(tone, vec3(0.0)), vec3(2.2));
}
