shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform sampler2D rear_view : filter_linear, repeat_disable;
uniform vec2 panel_center;
uniform vec2 panel_size = vec2(1.0);
uniform bool feed_ready = false;

varying vec2 mirror_uv;

void vertex() {
	// A rear-facing camera swaps left and right relative to the reflection.
	mirror_uv = vec2(-1.0) * (VERTEX.xy - panel_center) / panel_size + vec2(0.5);
}

void fragment() {
	vec3 silver = vec3(0.044, 0.063, 0.083);
	vec3 reflected = feed_ready ? texture(rear_view, mirror_uv).rgb : silver;
	float edge = smoothstep(0.39, 0.51, max(abs(mirror_uv.x - 0.5), abs(mirror_uv.y - 0.5)));
	ALBEDO = mix(reflected * vec3(0.78, 0.83, 0.86), silver, 0.18 + edge * 0.45);
}
