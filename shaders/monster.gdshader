shader_type spatial;
render_mode unshaded;
#include "res://shaders/light.gdshaderinc"
#include "res://shaders/frames.gdshaderinc"
varying vec3 way;
varying vec3 lamp;
varying vec3 spot;
varying flat vec4 mark; // flash, eyes, fade

void vertex() {
	int id = int(UV2.x + 0.5);
	VERTEX = corner(id, INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.z, 0);
	NORMAL = normalize(corner(id, INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.z, 1));
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lamp = lamp_light(spot, way);
	mark = vec4(INSTANCE_CUSTOM.w, UV2.y, COLOR.a, 0.0);
}

void fragment() {
	if (mark.z < 0.99 && fract(sin(dot(floor(FRAGCOORD.xy * 0.5), vec2(12.98, 78.23))) * 43758.5) > mark.z) {
		discard;
	}
	vec3 base = paint(COLOR.rgb);
	vec3 c = toon(base, normalize(way), normalize(CAMERA_POSITION_WORLD - spot), lamp);
	c = mix(c, base * 1.8 + vec3(0.12, 0.02, 0.0), mark.y);
	c = mix(c, vec3(1.0, 0.95, 0.85), mark.x);
	ALBEDO = mix(c, NIGHT, night(spot));
}
