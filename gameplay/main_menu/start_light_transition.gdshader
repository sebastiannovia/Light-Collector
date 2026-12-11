shader_type canvas_item;

uniform vec2 center = vec2(0.51, 0.42);
uniform float radius = -0.08;
uniform float edge_softness = 0.12;
uniform vec4 light_color : source_color = vec4(1.0, 0.94, 0.72, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.78, 0.38, 1.0);

void fragment() {
	float distance_from_source = distance(UV, center);
	float inside_light = 1.0 - smoothstep(radius - edge_softness, radius + edge_softness, distance_from_source);
	float edge_glow = smoothstep(0.0, edge_softness * 1.6, distance_from_source - radius + edge_softness)
		* (1.0 - smoothstep(edge_softness * 1.6, edge_softness * 3.2, distance_from_source - radius + edge_softness));
	vec3 color = mix(light_color.rgb, edge_color.rgb, edge_glow * 0.34);
	COLOR = vec4(color, inside_light * light_color.a);
}