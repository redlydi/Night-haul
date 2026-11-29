shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float speed = 0.0;
uniform float wetness = 0.85;
uniform float damage = 0.0;
uniform float headlamps = 0.0;
uniform float wiper_phase = 0.0;
uniform float wipe_elapsed = 20.0;
uniform vec2 prior_wipe = vec2(1.0, 20.0);

varying vec3 glass_position;

const float WIPE_SECONDS = 0.8;
const vec3 GLASS_UP = vec3(0.0, 0.90687, 0.42141);

void vertex() {
	glass_position = VERTEX;
}

float hash_2d(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec2 rain_beads(vec2 uv, float t) {
	vec2 f = uv * vec2(36.0, 17.0);
	vec2 ci = floor(f);
	vec2 q = fract(f);
	float seed = hash_2d(ci);
	float drop_life = fract(t * (0.48 + seed * .62) + seed * 17.3);
	vec2 shift = vec2(0.19 + hash_2d(ci + 9.0) * .58, 0.77 - drop_life * 0.61);
	vec2 diff = q - shift;
	diff.x -= diff.y * (0.08 + speed * 0.12);
	vec2 bead_point = diff * vec2(1.4, 0.91);
	float size = mix(0.047, 0.113, seed);
	float bead = 1.0 - smoothstep(size * 0.73, size, length(bead_point));
	float highlight = 1.0 - smoothstep(size * 0.39, size * 0.77, length(bead_point - vec2(-0.015, 0.040)));
	float tail = (1.0 - smoothstep(0.008, 0.033, abs(diff.x))) * smoothstep(0.0, 0.055, diff.y)
		* (1.0 - smoothstep(0.11, 0.31, diff.y));
	float alive = smoothstep(0.04, 0.18, drop_life) * (1.0 - smoothstep(0.82, 0.99, drop_life)) * step(0.24, seed);
	return vec2(bead, max(highlight, tail * 0.52)) * alive;
}

float rain_traces(vec2 uv, float t) {
	vec2 grid = uv * vec2(65.0, 5.0);
	vec2 cell = floor(grid);
	vec2 q = fract(grid);
	float seed = hash_2d(cell + 51.0);
	float life = fract(seed * 27.8 + t * (0.15 + seed * 0.32));
	float head = 0.79 - life * 0.57;
	float path = 0.29 + hash_2d(cell - 24.0) * 0.44 + (q.y - head) * (0.12 + speed * 0.20);
	float trace = (1.0 - smoothstep(0.009, 0.065, abs(q.x - path))) * smoothstep(head - 0.035, head + 0.04, q.y);
	return trace * (1.0 - smoothstep(head + 0.045, head + 0.18, q.y))
		* smoothstep(0.0, 0.15, life) * (1.0 - smoothstep(0.72, 0.99, life)) * step(0.78, seed);
}

vec2 age_wake(float outward, float phase, float elapsed, float edge) {
	float inward = 1.0 - outward;
	float crossed = mix(outward, inward, step(inward, phase));
	float age = max(0.0, elapsed - crossed * WIPE_SECONDS);
	float passed = smoothstep(outward - 0.005, outward + 0.009, phase);
	float cleared = passed * (1.0 - smoothstep(0.17, 3.65, age));
	float rim = max(edge, exp(-age * 26.0));
	return vec2(cleared, cleared * rim * (1.0 - smoothstep(0.1, 0.88, age)));
}

vec2 blade_wake(vec3 pivot, float reach, float parked, float travel) {
	vec3 relative = glass_position - pivot;
	vec2 planar = vec2(relative.x, dot(relative, GLASS_UP));
	float radius = length(planar);
	float inner = reach * 0.52;
	float band = smoothstep(inner - 0.012, inner + 0.019, radius) * (1.0 - smoothstep(reach - 0.009, reach + 0.018, radius));
	float blade_height = mix(0.049, 0.069, clamp((radius - inner) / (reach - inner), 0.0, 1.0));
	float angle = atan(planar.y, -planar.x) - parked - atan(blade_height, max(radius, 0.001));
	float sweep = angle / travel;
	band *= smoothstep(-0.018, 0.013, sweep) * (1.0 - smoothstep(0.986, 1.014, sweep));
	float outward = asin(clamp(sweep, 0.0, 1.0)) / PI;
	float edge = 1.0 - smoothstep(0.009, 0.023, abs(radius - reach));
	float phase = wiper_phase > 0.0 ? wiper_phase : 1.0;
	vec2 wake = age_wake(outward, phase, wipe_elapsed, edge);
	if (prior_wipe.y < 4.0) {
		wake = max(wake, age_wake(outward, prior_wipe.x, prior_wipe.y, edge));
	}
	return wake * band;
}

float crack_segment(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float along = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return 1.0 - smoothstep(0.0008, 0.0026, length(p - a - ab * along));
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	vec2 drops = rain_beads(uv, t);
	float traces = rain_traces(uv, t);
	vec2 wake = vec2(0.0);
	if (wipe_elapsed < 4.0) {
		wake = max(blade_wake(vec3(-0.15, 1.724, -1.507), 0.791, 0.05, 1.60),
			blade_wake(vec3(0.902, 1.724, -1.507), 0.782, 0.03, 1.41));
	}
	float rain = wetness * (1.0 - wake.x * 0.90);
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
	vec3 droplets_color = mix(vec3(0.32, 0.41, 0.52), vec3(0.63, 0.65, 0.64), headlamps);
	float glint = clamp(drops.y * 1.28 + traces * 0.72 + wake.y * 0.85, 0.0, 1.0);
	vec3 water_color = mix(vec3(0.105, 0.145, 0.205), droplets_color, glint);
	ALBEDO = mix(water_color, vec3(0.64, 0.73, 0.70), cracks);
	ALPHA = min(0.72, 0.022 + grime * rain * 0.13 + rain * 0.047 +
		(drops.x * 0.25 + drops.y * 0.29 + traces * 0.23) * rain + wake.y * 0.12 + cracks * 0.62);
}
