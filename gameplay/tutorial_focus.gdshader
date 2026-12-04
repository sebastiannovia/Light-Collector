shader_type canvas_item;
render_mode unshaded;

uniform vec2 focus_uv = vec2(0.5);
uniform float aspect = 1.0;
uniform float strength = 0.0;
uniform float radius = 0.19;

void fragment() {
	vec2 offset = (UV - focus_uv) * vec2(aspect, 1.0);
	float distance_to_focus = length(offset);
	float shade = smoothstep(radius * 0.6, radius * 2.45, distance_to_focus);
	float glow = 1.0 - smoothstep(0.0, radius, distance_to_focus);
	COLOR = mix(vec4(0.025, 0.035, 0.08, shade * strength),
		vec4(1.0, 0.82, 0.53, glow * strength * 0.19), glow);
}
