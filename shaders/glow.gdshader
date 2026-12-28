shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_premul_alpha, shadows_disabled;
// Every flat mark, spark, flame and beam. INSTANCE_CUSTOM is (shape, how much it adds light, value, seed).
uniform sampler2D noise : filter_linear, repeat_enable;
varying flat vec4 mark;

float ring(float l, float at, float w) {
	return smoothstep(w, w * 0.35, abs(l - at));
}

void vertex() {
	mark = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float l = length(p);
	float a = 0.0;
	vec3 c = COLOR.rgb;
	int shape = int(mark.x + 0.5);
	if (shape == 0) { // disc
		a = smoothstep(1.0, 0.96, l);
	} else if (shape == 1) { // ring, value = thickness
		a = ring(l, 0.95 - mark.z, max(mark.z, 0.02));
	} else if (shape == 2) { // soft light
		a = pow(max(0.0, 1.0 - l), 1.8);
	} else if (shape == 3) { // splinter
		a = smoothstep(1.0, 0.8, abs(p.y) * 3.2 + abs(p.x));
		c = mix(c, vec3(1.0), smoothstep(0.6, 0.0, abs(p.y) * 6.0 + abs(p.x)) * 0.7);
	} else if (shape == 4) { // cracks, value = age 0 to 1
		float turn = atan(p.y, p.x);
		float n = texture(noise, vec2(turn * 0.31 + mark.w, l * 0.16)).r;
		float spokes = abs(fract(turn / 6.2832 * 7.0 + (n - 0.5) * 1.6 + mark.w) - 0.5) * l * 2.2;
		float line = smoothstep(0.17 * (1.1 - l), 0.0, spokes) * smoothstep(1.0, 0.75, l);
		float scorch = smoothstep(0.95, 0.1, l + (n - 0.5) * 0.5) * 0.55;
		a = max(line, scorch) * (1.0 - mark.z);
		c = mix(vec3(0.02, 0.015, 0.02), c * 1.6, line * smoothstep(0.55, 0.0, mark.z));
	} else if (shape == 5) { // beam along x
		float ends = smoothstep(1.0, 0.86, abs(p.x));
		float core = exp(-p.y * p.y * 26.0);
		a = max(exp(-p.y * p.y * 5.0) * 0.55, core) * ends * smoothstep(1.0, 0.7, abs(p.y));
		c = mix(c, vec3(1.0), core * 0.85);
	} else if (shape == 6) { // smoke
		float n = texture(noise, p * 0.22 + mark.w).r;
		a = smoothstep(1.0, 0.25, l + (n - 0.5) * 1.1) * smoothstep(1.0, 0.7, l);
	} else if (shape == 7) { // rune circle, value = turn
		float turn = atan(p.y, p.x) + mark.z;
		a = max(ring(l, 0.94, 0.03), ring(l, 0.7, 0.02));
		float glyph = step(0.42, texture(noise, vec2(floor(turn / 6.2832 * 24.0) * 0.173, floor(l * 26.0) * 0.21) + mark.w).r);
		a = max(a, glyph * step(0.76, l) * step(l, 0.88) * step(0.25, fract(turn / 6.2832 * 24.0)));
		a = max(a, smoothstep(0.03, 0.01, abs(abs(p.x * cos(mark.z) - p.y * sin(mark.z)) + abs(p.x * sin(mark.z) + p.y * cos(mark.z)) - 0.68)) * step(l, 0.7));
	} else if (shape == 8) { // flame, value = age
		float n = texture(noise, p * vec2(0.2, 0.14) + vec2(mark.w, mark.w - mark.z * 0.5)).r;
		float body = 1.0 - l + (n - 0.5) * 1.3 - mark.z * 0.9;
		body -= smoothstep(0.55, 1.0, l) * 0.8; // never reaches the edge of its square
		a = smoothstep(0.0, 0.18, body) * step(l, 1.0);
		c = mix(c * vec3(0.95, 0.5, 0.35), mix(c, vec3(1.0, 0.95, 0.7), smoothstep(0.35, 0.8, body)), smoothstep(0.02, 0.4, body));
	}
	if (shape == 9) { // slab along x
		a = smoothstep(1.0, 0.97, abs(p.x)) * smoothstep(1.0, 0.94, abs(p.y));
		a *= 0.75 + 0.25 * smoothstep(0.86, 0.94, abs(p.y));
	} else if (shape == 10) { // wedge around the x axis, value = half its angle
		float turn = abs(atan(p.y, p.x));
		a = smoothstep(1.0, 0.985, l) * smoothstep(mark.z, mark.z - 0.02, turn);
	} else if (shape == 11) { // band, value = where it begins
		a = smoothstep(1.0, 0.985, l) * smoothstep(mark.z - 0.012, mark.z + 0.003, l);
	}
	a = clamp(a * COLOR.a, 0.0, 1.0);
	ALBEDO = pow(max(c * a, vec3(0.0)), vec3(2.2));
	ALPHA = a * (1.0 - mark.y);
}
