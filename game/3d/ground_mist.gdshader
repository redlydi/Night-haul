shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D variation : filter_linear_mipmap, repeat_enable;
uniform vec4 mist_color : source_color = vec4(0.41, 0.47, 0.54, 1.0);

void fragment() {
	float spread = sin(UV.x * 3.141593);
	float along = UV.y * 0.022;
	vec2 flow = vec2(UV.x * 0.33, along + TIME * 0.0034);
	float turbulence = texture(variation, flow).r;
	float wisps = smoothstep(0.24, 0.82, turbulence);
	float range = length(VERTEX);
	float distance_fade = smoothstep(6.0, 25.0, range) * (1.0 - smoothstep(74.0, 138.0, range));
	ALBEDO = mist_color.rgb;
	ALPHA = spread * wisps * distance_fade * COLOR.a;
}
