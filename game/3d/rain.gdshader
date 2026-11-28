shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 drop_color : source_color = vec4(0.52, 0.63, 0.70, 0.32);
uniform float travel_rate = 0.0;
uniform float lamp_amount = 1.0;
varying float distance_fade;

void vertex() {
	vec4 drop = INSTANCE_CUSTOM;
	float advance = TIME * (4.0 + travel_rate * 0.36);
	float depth = 2.0 + 26.0 * fract(drop.y - advance / 26.0);
	float x = (drop.x - 0.5) * (6.0 + depth * 0.55);
	VERTEX.x += x + VERTEX.y * 0.22;
	VERTEX.y += 0.6 + 5.2 * fract(drop.z - TIME * (1.2 + drop.w * 0.7));
	VERTEX.z -= depth;
	distance_fade = 1.0 - smoothstep(7.0, 27.0, depth);
}

void fragment() {
	ALBEDO = drop_color.rgb;
	ALPHA = drop_color.a * sin(UV.y * 3.1416) * distance_fade * mix(0.34, 1.0, lamp_amount);
}
