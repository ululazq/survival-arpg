shader_type spatial;
render_mode unshaded, cull_back;
// Crystals: flat faces, a bright rim, light that gathers in the tip and cracks inside.
#include "res://shaders/light.gdshaderinc"
uniform sampler2D noise : filter_linear, repeat_enable;
varying vec3 way;
varying vec3 spot;
varying vec3 local;
varying vec3 lamp;

void vertex() {
	local = VERTEX;
	way = normalize(mat3(MODEL_MATRIX) * (NORMAL / vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz))));
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lamp = lamp_light(spot, way);
}

void fragment() {
	vec3 n = normalize(way);
	vec3 view = normalize(CAMERA_POSITION_WORLD - spot);
	vec3 c = COLOR.rgb;
	float d = dot(n, MOON) * 0.5 + 0.5;
	float inside = texture(noise, local.xy * 0.5 + local.z * 0.3 + n.xz * 0.2).r;
	vec3 tone = mix(c * c * 0.4, c, smoothstep(0.3, 0.75, d + local.y * 0.22 - 0.1));
	tone += vec3(0.75, 0.9, 1.0) * smoothstep(0.03, 0.0, abs(inside - 0.52)) * 0.3;
	tone = mix(tone, vec3(0.94, 0.99, 1.0), smoothstep(0.88, 0.93, dot(reflect(-view, n), MOON)));
	tone += mix(c, vec3(1.0), 0.5) * pow(1.0 - max(dot(n, view), 0.0), 2.5) * 0.55;
	ALBEDO = pow(max(tone, vec3(0.0)), vec3(2.2)) + lamp * 0.1;
}
