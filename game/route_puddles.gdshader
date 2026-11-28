shader_type spatial;
render_mode cull_disabled, depth_draw_never;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float moisture = 1.0 - smoothstep(0.36, 1.0, length(p));
	ALBEDO = vec3(0.075, 0.09, 0.105);
	ALPHA = 0.42 * moisture;
	ROUGHNESS = 0.22 + (1.0 - moisture) * 0.29;
	METALLIC = 0.08;
	SPECULAR = 0.58;
}
