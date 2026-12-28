shader_type spatial;
render_mode unshaded, cull_disabled;
// Props, gems, ice, blades, stones. INSTANCE_CUSTOM is (glow, molten, sway, 0).
#include "res://shaders/light.gdshaderinc"
varying vec3 way;
varying vec3 lamp;
varying vec3 spot;
varying vec3 local;
varying flat vec4 mark;

void vertex() {
	mark = INSTANCE_CUSTOM;
	local = VERTEX;
	way = normalize(mat3(MODEL_MATRIX) * (NORMAL / vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz))));
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lamp = lamp_light(spot, way);
}

void fragment() {
	vec3 base = paint(COLOR.rgb);
	vec3 c = toon(base, normalize(way), normalize(CAMERA_POSITION_WORLD - spot), lamp);
	c = mix(c, base * 1.5, mark.x);
	if (mark.y > 0.0) {
		float veins = abs(sin(local.x * 5.0 + sin(local.y * 6.0) * 1.7) * sin(local.z * 6.0 + local.y * 4.0));
		c = mix(vec3(3.0, 0.75, 0.1), vec3(0.09, 0.03, 0.02), smoothstep(0.1, 0.34, veins));
	}
	ALBEDO = mix(c, NIGHT, night(spot) * (1.0 - mark.x));
}
