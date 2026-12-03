shader_type canvas_item;
render_mode unshaded;

uniform sampler2D world_screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float pressure : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 world = texture(world_screen, SCREEN_UV).rgb;
	vec2 relative = (SCREEN_UV - vec2(0.5, 0.43)) * vec2(1.0, 0.68);
	float edge = smoothstep(0.10, 0.61, length(relative));
	float shade = mix(0.30, 0.94, edge) + pressure * 0.24;
	float value = dot(world, vec3(0.299, 0.587, 0.114));
	vec3 tint = mix(world, value * vec3(0.80, 0.62, 0.86), 0.76);
	vec3 darkness = mix(vec3(0.043, 0.028, 0.063), vec3(0.12, 0.035, 0.052), pressure);
	COLOR = vec4(mix(tint, darkness, clamp(shade, 0.0, 1.0)), strength);
}
