shader_type spatial;
render_mode cull_disabled;
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap_anisotropic;

float stripe(float difference, float width, float footprint) {
	return clamp((width * 0.5 - abs(difference)) / footprint + 0.5, 0.0, 1.0)
		* min(1.0, width / footprint);
}

void fragment() {
	// UVs are metres along and across the actual crowned road.
	float x = abs(UV.x);
	vec3 stone = texture(aggregate, UV / 6.4).rgb;
	float broad = texture(weather, UV / vec2(9.6, 33.0)).r;
	float grain = texture(weather, UV / 1.9).r;
	float tracks = 1.0 - smoothstep(0.20, 0.66, min(abs(x - 1.25), abs(x - 3.02)));
	float shoulder = smoothstep(4.50, 5.28, x);
	float damp = smoothstep(0.58, 0.80, broad + tracks * 0.08);
	vec3 pavement = stone * mix(0.83, 1.15, broad) * (1.0 - 0.22 * tracks - 0.22 * damp);
	pavement = mix(pavement, pavement * vec3(1.23, 1.15, 1.03), shoulder);
	float footprint = max(0.004, fwidth(UV.x));
	float edge = (grain - 0.62) * 0.033;
	float yellow = stripe(x - 0.153 + edge, 0.137, footprint);
	float white = stripe(x - 4.36 + edge, 0.145, footprint);
	float pigment = mix(0.18, 0.94, smoothstep(0.44, 0.68, grain)) * mix(0.72, 1.0, broad);
	vec3 paint = mix(vec3(0.89, 0.61, 0.15), vec3(0.80, 0.81, 0.75), white);
	ALBEDO = mix(pavement, paint, max(white, yellow) * pigment);
	ROUGHNESS = mix(0.86, 0.38, damp) - tracks * 0.05;
	SPECULAR = mix(0.28, 0.50, damp);
}
