shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float speed = 0.0;
uniform float wetness = 0.85;
uniform float damage = 0.0;
uniform float headlamps = 0.0;

float hash_2d(vec2 cell) {
	return fract(sin(dot(cell, vec2(123.4, 267.5))) * 43758.54);
}

float rain_beads(vec2 uv, float t) {
	vec2 f = uv * vec2(35.0, 19.0);
	vec2 ci = floor(f);
	vec2 q = fract(f);
	float seed = hash_2d(ci);
	float drop_life = fract(t * (0.69 + seed * .46) + seed * 17.3);
	vec2 shift = vec2(0.21 + hash_2d(ci + 9.0) * .54, 0.78 - drop_life * 0.66);
	vec2 diff = q - shift;
	diff.x -= diff.y * 0.13;
	float dot_bead = 1.0 - smoothstep(0.035, 0.086, length(diff * vec2(1.8, 1.0)));
	float tail = (1.0 - smoothstep(0.002, 0.019, abs(diff.x))) * smoothstep(0.0, 0.04, diff.y)
		* (1.0 - smoothstep(0.085, .28, diff.y));
	return (dot_bead + tail * .44) * smoothstep(.1, .35, drop_life)
		* (1.0 - smoothstep(.76, .99, drop_life)) * step(0.34, seed);
}

float crack_segment(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float along = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return 1.0 - smoothstep(0.0008, 0.0026, length(p - a - ab * along));
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * (0.72 + speed * 0.82);
	float drops = rain_beads(uv, t);
	float grime = smoothstep(0.29, 0.68, abs(uv.x - 0.5) + abs(uv.y - 0.51) * 0.78);
	float cracks = 0.0;
	if (damage > 0.01) {
		vec2 p = vec2(uv.x * 2.05, uv.y);
		const vec2 origin = vec2(1.36, .57);
		cracks = max(cracks, crack_segment(p, origin, vec2(1.31, .67)));
		cracks = max(cracks, crack_segment(p, vec2(1.31, .67), vec2(1.23, .72)));
		cracks = max(cracks, crack_segment(p, origin, vec2(1.48, .51)));
		cracks = max(cracks, crack_segment(p, vec2(1.48, .51), vec2(1.54, .37)));
		cracks = max(cracks, crack_segment(p, origin, vec2(1.39, .37)));
		cracks = max(cracks, crack_segment(p, origin, vec2(1.26, .52)));
		if (damage > .21) {
			cracks = max(cracks, crack_segment(p, vec2(1.23, .72), vec2(1.18, .87)));
			cracks = max(cracks, crack_segment(p, vec2(1.54, .37), vec2(1.67, .24)));
			cracks = max(cracks, crack_segment(p, vec2(1.39, .37), vec2(1.35, .21)));
			cracks = max(cracks, crack_segment(p, origin, vec2(1.48, .72)));
			cracks = max(cracks, crack_segment(p, vec2(1.48, .72), vec2(1.56, .77)));
		}
		if (damage > .57) {
			cracks = max(cracks, crack_segment(p, vec2(1.26, .52), vec2(.95, .56)));
			cracks = max(cracks, crack_segment(p, vec2(.95, .56), vec2(.79, .44)));
		}
	}
	vec3 droplets_color = mix(vec3(.32, .41, .49), vec3(.49, .52, .55), headlamps);
	ALBEDO = mix(droplets_color, vec3(.64, .73, .70), cracks);
	ALPHA = min(.66, .017 + grime * wetness * .11 + drops * wetness * .17 + cracks * .62);
}
