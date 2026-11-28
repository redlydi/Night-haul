shader_type sky;

uniform sampler2D cloud_density : filter_linear_mipmap, repeat_enable;
uniform float night_amount = 0.0;

void sky() {
	float elevation = EYEDIR.y;
	float gradient = pow(clamp(elevation * 2.7, 0.0, 1.0), 0.57);
	vec3 dusk = mix(vec3(0.245, 0.188, 0.211), vec3(0.131, 0.123, 0.169), gradient);
	vec3 night = mix(vec3(0.060, 0.079, 0.110), vec3(0.025, 0.033, 0.055), gradient);
	vec2 uv = SKY_COORDS + vec2(0.13, 0.0);
	vec3 cloud_map = texture(cloud_density, uv).rgb;
	float horizon_band = exp(-abs(elevation - 0.073) * 6.2);
	float cloud_mask = cloud_map.r * smoothstep(-0.05, 0.015, elevation);
	dusk -= cloud_mask * vec3(0.037, 0.036, 0.043);
	float warm_clouds = smoothstep(0.18, 0.52, cloud_map.g + (cloud_map.b - 0.5) * cloud_mask * 0.19);
	dusk += warm_clouds * horizon_band * vec3(0.23, 0.105, 0.058);
	night += cloud_mask * vec3(0.013, 0.016, 0.021);
	COLOR = mix(dusk, night, night_amount);
}
