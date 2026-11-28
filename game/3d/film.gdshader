shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 point = (UV - vec2(0.5)) * vec2(1.06, 0.91);
	float edge = smoothstep(0.30, 0.69, length(point));
	float seed = dot(floor(FRAGCOORD.xy * 0.72), vec2(12.9898, 78.233));
	float grain = fract(sin(seed + floor(TIME * 18.0)) * 43758.5453) - 0.5;
	float tone = grain * 0.033 - edge * 0.20;
	COLOR = vec4(vec3(tone > 0.0 ? 0.56 : 0.0), abs(tone));
}
