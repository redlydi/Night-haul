shader_type canvas_item;
render_mode unshaded;

uniform sampler2D picture : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength = 0.42;
uniform float tracking = 0.0;

float noise(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	float frame = floor(TIME * 24.0);
	float line = floor(FRAGCOORD.y * 0.25);
	float pulse = step(0.977, noise(vec2(floor(TIME * 2.7), 13.0)));
	float band = abs(uv.y - fract(TIME * 0.31));
	float tear = (1.0 - smoothstep(0.004, 0.045, band)) * (pulse * strength + tracking);
	uv.x += px.x * (sin(uv.y * 12.0 + TIME * 2.3) * strength + (noise(vec2(line, frame)) - 0.5) * tear * 15.0);
	vec2 shift = vec2(px.x * (0.38 + strength * 1.45 + tear * 2.0), 0.0);
	vec3 origin = texture(picture, uv).rgb;
	vec3 spread = vec3(texture(picture, uv + shift).r, origin.g, texture(picture, uv - shift).b);
	vec3 color = mix(origin, spread, strength);
	float grain = noise(vec2(floor(FRAGCOORD.x * 0.83), FRAGCOORD.y) + frame * 2.39) - 0.5;
	float scan = 0.5 + 0.5 * cos(3.14159 * FRAGCOORD.y);
	float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
	color = mix(color, vec3(luma), strength * 0.11) * vec3(1.021, 1.006, 0.983);
	color += strength * (grain * (0.028 + tear * 0.054) - scan * 0.011 + 0.003);
	COLOR = vec4(clamp(color, 0.0, 1.0), 1.0);
}
