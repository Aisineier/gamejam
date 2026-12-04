shader_type canvas_item;

void fragment() {
	vec4 original = COLOR;
	float luminance = dot(original.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(clamp(mix(vec3(luminance), original.rgb, 1.15), 0.0, 1.0), original.a);
}
