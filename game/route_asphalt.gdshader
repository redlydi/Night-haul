shader_type spatial;
render_mode cull_disabled;
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float edge_line_metres = 4.36;
uniform vec4 reflection_horizon : source_color = vec4(0.29, 0.34, 0.39, 1.0);
uniform vec4 reflection_zenith : source_color = vec4(0.13, 0.19, 0.26, 1.0);

float stripe(float difference, float width, float footprint) {
	return clamp((width * 0.5 - abs(difference)) / footprint + 0.5, 0.0, 1.0)
		* min(1.0, width / footprint);
}

float cell_hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float standing_water(vec2 metres, float tracks, float grain) {
	vec2 cell_size = vec2(3.45, 9.6);
	vec2 cell = floor(metres / cell_size);
	float seed = cell_hash(cell);
	vec2 center = vec2(0.28 + 0.44 * cell_hash(cell + 27.0),
		0.31 + 0.38 * cell_hash(cell - 36.0));
	vec2 radius = mix(vec2(0.24, 0.69), vec2(0.74, 2.62), seed);
	vec2 p = (fract(metres / cell_size) - center) * cell_size / radius;
	float outline = length(p) + (grain - 0.60) * 0.43;
	return (1.0 - smoothstep(0.57, 1.0, outline)) * smoothstep(0.28, 0.51, seed - tracks * 0.14);
}

void fragment() {
	// UVs are metres along and across the actual crowned road.
	float x = abs(UV.x);
	vec3 stone = texture(aggregate, UV / 6.4).rgb;
	float broad = texture(weather, UV / vec2(8.0, 31.0)).r;
	float grain = texture(weather, UV / 1.65).r;
	float tracks = 1.0 - smoothstep(0.25, 0.71, min(abs(x - 1.20), abs(x - 3.04)));
	float shoulder = smoothstep(edge_line_metres + 0.13, edge_line_metres + 1.12, x);
	float damp = smoothstep(0.29, 0.76, broad + 0.14 * shoulder + 0.09 * tracks);
	float puddle = standing_water(UV, tracks, grain);
	float wetness = max(damp * 0.76, puddle);
	float footprint = max(0.004, fwidth(UV.x));
	float edge = (grain - 0.62) * 0.033;
	float seam = stripe(x - edge_line_metres - 5.78 + edge * 2.8, 0.045, footprint);
	vec3 pavement = stone * mix(0.83, 1.15, broad);
	pavement *= 1.0 - 0.18 * tracks - 0.35 * wetness - 0.25 * seam;
	pavement = mix(pavement, pavement * vec3(1.22, 1.14, 1.04), shoulder);
	float yellow = stripe(x - 0.157 + edge, 0.133, footprint);
	float white = stripe(x - edge_line_metres + edge, 0.151, footprint);
	float pigment = mix(0.59, 0.98, smoothstep(0.43, 0.68, grain)) * mix(0.80, 1.0, broad);
	float paint_mask = max(white, yellow) * pigment;
	vec3 paint = mix(vec3(0.91, 0.64, 0.16), vec3(0.83, 0.84, 0.76), white);
	ALBEDO = mix(pavement, paint, paint_mask);
	ROUGHNESS = mix(mix(0.85, 0.32, wetness), 0.17, puddle);
	SPECULAR = mix(0.28, 0.56, wetness);

	// Approximate the reflected sky in Compatibility, where screen reflections are unavailable.
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, normalize(NORMAL));
	vec3 sky = mix(reflection_horizon.rgb, reflection_zenith.rgb, smoothstep(0.02, 0.75, reflected.y));
	float clouds = texture(weather, reflected.xz * 0.43 + vec2(reflected.y * 0.65, 0.29)).r;
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 4.0);
	EMISSION = sky * mix(0.57, 1.27, clouds) * fresnel * (0.08 * damp + 0.42 * puddle)
		* (1.0 - paint_mask * 0.67);
}
