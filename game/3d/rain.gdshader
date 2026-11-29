shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 drop_color : source_color = vec4(0.50, 0.59, 0.69, 0.27);
uniform float travel_rate = 0.0;
uniform float road_distance = 0.0;
uniform float lamp_amount = 1.0;
varying float distance_fade;

void vertex() {
	vec4 drop = INSTANCE_CUSTOM;
	float advance = TIME * 3.2 + road_distance * 0.56;
	float depth = 2.8 + 27.0 * fract(drop.y - advance / 27.0);
	float x = (drop.x - 0.5) * (6.0 + depth * 0.62);
	VERTEX.y *= mix(0.48, 1.46, drop.w);
	VERTEX.x *= mix(0.73, 1.34, drop.z);
	VERTEX.x += x + VERTEX.y * (0.15 + drop.x * 0.19);
	VERTEX.y += 0.45 + 5.6 * fract(drop.z - TIME * (1.10 + drop.w * 0.72));
	VERTEX.z -= depth + VERTEX.y * travel_rate * 0.034;
	distance_fade = smoothstep(2.8, 5.0, depth) * (1.0 - smoothstep(8.0, 29.8, depth));
}

void fragment() {
	ALBEDO = drop_color.rgb;
	ALPHA = drop_color.a * sin(UV.y * 3.1416) * distance_fade * mix(0.34, 1.0, lamp_amount);
}
