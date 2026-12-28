// Reads a corner of an animated monster. INSTANCE_CUSTOM is (frame, next frame, mix, flash).
uniform sampler2D frames : filter_nearest, repeat_disable;

vec3 corner(int id, float a, float b, float k, int row) {
	return mix(texelFetch(frames, ivec2(id, int(a + 0.5) * 2 + row), 0).xyz, texelFetch(frames, ivec2(id, int(b + 0.5) * 2 + row), 0).xyz, k);
}
