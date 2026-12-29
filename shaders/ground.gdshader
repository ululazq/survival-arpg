shader_type spatial;
render_mode unshaded;
#include "res://shaders/light.gdshaderinc"
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float dirt_from = 0.55; // higher means less bare earth
uniform vec3 tone = vec3(0.8, 0.86, 1.08);
uniform sampler2D plan : filter_linear, repeat_disable; // white where one can walk
uniform vec2 plan_at;
uniform vec2 plan_size = vec2(1.0);
uniform float planned = 0.0;
uniform int deep = 0; // what lies beyond: 0 dark earth, 1 water, 2 abyss, 3 lava, 4 stars
uniform int rich = 0; // 1 adds relief, moss and drifting clouds, 2 adds puddles
uniform vec4 tile = vec4(0.0); // paved floor: width, depth, shift of each row, how dark every second tile is
uniform vec4 moss = vec4(0.62, 0.98, 0.5, 0.62); // colour and how much
uniform float pools = 1.0; // 0 is dry
uniform vec3 ember = vec3(0.0); // glows in the cracks
varying vec3 spot;
varying vec3 lamp;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lamp = lamp_light(spot, vec3(0.0, 1.0, 0.0));
}

void fragment() {
	vec2 at = spot.xz;
	float big = texture(noise, at / 61.0).r;
	float fine = texture(noise, at / 9.0).r;
	float dirt = smoothstep(dirt_from, dirt_from + 0.05, big + (fine - 0.5) * 0.22);
	vec3 a = texture(stone, at / 4.7).rgb;
	vec3 b = texture(earth, at / 4.7).rgb;
	bool paved = rich > 0 && tile.x > 0.0;
	float crack = 0.0;
	if (paved) {
		vec2 q = at / tile.xy;
		q.x += floor(q.y) * tile.z;
		vec2 id = floor(q);
		vec2 f = fract(q);
		float r = fract(sin(dot(id, vec2(12.99, 78.23))) * 43758.5);
		vec2 near = min(f, 1.0 - f) * tile.xy;
		float worn = (fine - 0.5) * 0.16;
		float joint = smoothstep(0.015, 0.06, min(near.x, near.y) + worn * 0.5);
		// Edges to the light are bright, the others dark.
		float bright = smoothstep(0.15, 0.05, min(f.x * tile.x, f.y * tile.y) + worn);
		float dark = smoothstep(0.15, 0.05, min((1.0 - f.x) * tile.x, (1.0 - f.y) * tile.y) + worn);
		float grain = texture(noise, at / 2.7 + r).r;
		crack = smoothstep(0.016, 0.004, abs(texture(noise, at / 15.0 + 0.7).r - 0.5)) * step(0.35, r);
		a = textureLod(stone, at / 4.7, 7.0).rgb * (0.62 + 0.55 * grain + 0.3 * r) * (1.0 + 0.4 * bright - 0.3 * dark);
		a *= mod(id.x + id.y, 2.0) > 0.5 ? 1.0 - tile.w : 1.0 + tile.w * 0.3;
		a *= mix(0.3, 1.0, joint) * (1.0 - 0.6 * crack);
		crack = max(crack, 1.0 - joint);
	}
	vec3 base = mix(a * tone, b * vec3(0.86, 0.72, 0.66), dirt);
	base *= mix(1.0, 0.55, smoothstep(0.05, 0.0, abs(big + (fine - 0.5) * 0.22 - dirt_from - 0.015))); // dark seam where earth meets stone
	base *= rich > 0 ? 1.02 : 0.72 + 0.6 * texture(noise, at / 27.0 + 0.4).r;
	vec3 moonlight = vec3(0.34, 0.36, 0.5);
	float wet = 0.0;
	if (rich > 0) {
		// The picture of the stones lit from one side, so joints and chips look carved.
		float here = dot(a, vec3(0.333));
		float beside = dot(texture(stone, (at + vec2(-0.05, 0.06)) / 4.7).rgb, vec3(0.333));
		base *= paved ? 1.0 : mix(clamp(1.0 + (here - beside) * 5.0, 0.55, 1.6), 1.0, dirt);
		float green = smoothstep(0.5, 0.85, texture(noise, at / 17.0 + 0.23).r + (fine - 0.5) * 0.4) * (1.0 - dirt * 0.6);
		base = mix(base, dot(base, vec3(0.333)) * moss.rgb, green * moss.a);
		moonlight *= mix(1.05, 1.5, smoothstep(0.35, 0.68, texture(noise, at / 47.0 + vec2(TIME * 0.005, TIME * 0.002)).r));
	}
	vec3 c = base * (moonlight + lamp);
	if (rich > 0 && ember.r > 0.0) {
		float seam = max(crack, smoothstep(0.03, 0.0, abs(big + (fine - 0.5) * 0.22 - dirt_from)));
		float heat = smoothstep(0.42, 0.7, texture(noise, at / 19.0 + vec2(TIME * 0.006, 0.0)).r);
		c += ember * seam * heat * (0.75 + 0.25 * sin(TIME * 1.3 + at.x * 0.6));
	}
	if (rich > 1 && pools > 0.0) {
		float from = 0.665 - (pools - 1.0) * 0.07;
		wet = smoothstep(from, from + 0.02, textureLod(noise, at / 27.0 + 0.61, 1.5).r + (fine - 0.5) * 0.05);
		if (wet > 0.0) {
			vec2 ripple = vec2(textureLod(noise, at / 7.0 + TIME * 0.012, 2.5).r, textureLod(noise, at / 6.0 - TIME * 0.014, 2.5).r) - 0.5;
			vec3 up = normalize(vec3(ripple.x * 0.16, 1.0, ripple.y * 0.16));
			vec3 mirror = reflect(normalize(spot - CAMERA_POSITION_WORLD), up);
			vec3 seen = vec3(0.012, 0.016, 0.035);
			// Moonlit clouds far above, seen upside down.
			float cloud = textureLod(noise, at / 26.0 + mirror.xz / mirror.y * 0.35 + TIME * 0.004, 1.5).r;
			seen += vec3(0.07, 0.09, 0.16) * smoothstep(0.42, 0.66, cloud) + vec3(0.1, 0.12, 0.17) * smoothstep(0.6, 0.72, cloud);
			for (int i = 0; i < 8; i++) {
				if (lamps[i].w > 0.0) {
					vec3 to = lamps[i].xyz - spot;
					float near = max(0.0, 1.0 - length(to) / (lamps[i].w * 1.3));
					seen += lamp_tints[i].rgb * near * pow(max(dot(mirror, normalize(to)), 0.0), 30.0) * 0.9;
				}
			}
			c = mix(c, c * 0.35 + seen, wet * 0.9);
			c += vec3(0.02, 0.024, 0.035) * smoothstep(0.5, 0.0, abs(wet - 0.5)); // a wet edge
		}
	}
	if (planned > 0.5) {
		float inside = texture(plan, (at - plan_at) / plan_size).r + (fine - 0.5) * 0.12;
		float off = smoothstep(0.5, 0.44, inside);
		if (off > 0.0) {
			vec3 below;
			if (deep == 1) {
				float ripple = texture(noise, at / 7.0 + vec2(TIME * 0.02, TIME * 0.013)).r * texture(noise, at / 5.0 - vec2(TIME * 0.016, TIME * 0.02)).r;
				below = vec3(0.008, 0.036, 0.05) + vec3(0.02, 0.075, 0.085) * smoothstep(0.24, 0.46, ripple) + lamp * vec3(0.02, 0.05, 0.05);
			} else if (deep == 2) {
				below = vec3(0.004, 0.005, 0.011) + vec3(0.02, 0.025, 0.04) * texture(noise, at / 23.0 + TIME * 0.006).r;
			} else if (deep == 3) {
				float crust = texture(noise, at / 8.0 + vec2(TIME * 0.008, 0.0)).r + 0.5 * texture(noise, at / 3.1 - vec2(0.0, TIME * 0.01)).r;
				below = mix(vec3(0.85, 0.17, 0.02), vec3(0.045, 0.014, 0.012), smoothstep(0.44, 0.6, crust));
			} else if (deep == 4) {
				vec2 cell = floor(at * 1.7);
				float r = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.5);
				float star = step(0.93, r) * smoothstep(0.2, 0.0, length(fract(at * 1.7) - 0.5)) * (0.7 + 0.3 * sin(TIME * 1.5 + r * 400.0));
				below = vec3(0.006, 0.007, 0.022) + vec3(0.035, 0.02, 0.07) * smoothstep(0.45, 0.75, big) + star * vec3(0.7, 0.8, 1.0);
			} else {
				below = b * vec3(0.075, 0.075, 0.095) + lamp * b * 0.12;
			}
			if (rich > 0 && deep == 1) {
				// Pale water that licks at the stone.
				float shore = smoothstep(0.12, 0.42, inside);
				below += vec3(0.02, 0.07, 0.07) * shore + vec3(0.1, 0.2, 0.19) * smoothstep(0.035, 0.0, abs(inside - 0.36 - 0.03 * sin(TIME * 0.9 + at.x * 0.7 + at.y * 0.5)));
			} else if (rich > 0 && deep == 2) {
				below += vec3(0.02, 0.024, 0.036) * smoothstep(0.4, 0.75, texture(noise, at / 37.0 + vec2(TIME * 0.008, 0.0)).r);
			} else if (rich > 0 && deep == 3) {
				below *= 0.8 + 0.9 * smoothstep(0.4, 0.7, texture(noise, at / 29.0 - TIME * 0.004).r);
			}
			// A worn kerb, then a dark drop.
			c *= mix(1.0, 0.45, smoothstep(0.62, 0.5, inside));
			c = mix(c, below, off);
		}
		if (rich > 0 && deep == 3) {
			c += base * vec3(0.5, 0.12, 0.02) * smoothstep(0.85, 0.5, inside) * (1.0 - off);
		}
	}
	ALBEDO = mix(c, NIGHT, night(spot));
}
