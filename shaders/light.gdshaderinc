// Light for everything in the graveyard: moonlight in two flat bands, plus up to eight lamps.
uniform vec4 lamps[8];      // xyz position, w reach
uniform vec4 lamp_tints[8]; // linear colour
uniform vec3 eye_at;        // where the camera looks
const vec3 MOON = vec3(-0.373, 0.746, 0.552);
const vec3 NIGHT = vec3(0.0072, 0.0078, 0.0135);

vec3 paint(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

vec3 lamp_light(vec3 p, vec3 n) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		if (lamps[i].w > 0.0) {
			vec3 to = lamps[i].xyz - p;
			float near = max(0.0, 1.0 - length(to) / lamps[i].w);
			sum += lamp_tints[i].rgb * near * near * (0.45 + 0.55 * max(0.0, dot(n, normalize(to))));
		}
	}
	return sum;
}

float night(vec3 p) {
	return smoothstep(17.0, 40.0, length((p - eye_at).xz * vec2(0.85, 1.0)));
}

vec3 toon(vec3 base, vec3 n, vec3 view, vec3 lamp) {
	float d = dot(n, MOON);
	float band = smoothstep(-0.03, 0.05, d);
	vec3 light = mix(vec3(0.24, 0.24, 0.46), vec3(0.82, 0.84, 1.0), band) + vec3(0.2) * smoothstep(0.7, 0.76, d) + lamp;
	float rim = smoothstep(0.62, 0.78, 1.0 - max(dot(n, view), 0.0)) * smoothstep(-0.4, 0.5, n.y);
	return base * light + rim * (vec3(0.05, 0.07, 0.14) + lamp * 0.12);
}
