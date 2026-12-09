shader_type canvas_item;
render_mode unshaded;

uniform sampler2D wall_depth : filter_nearest, repeat_enable;
uniform vec2 origin_uv = vec2(0.5);
uniform vec2 world_span = vec2(1940.0, 1080.0);
uniform float sight_radius = 790.0;

void fragment() {
	vec2 offset = (UV - origin_uv) * world_span;
	float distance_world = length(offset);
	float angle = atan(offset.y, offset.x);
	float wall_distance = texture(wall_depth, vec2(angle / TAU, 0.5)).r * sight_radius;
	float shadow = smoothstep(wall_distance + 18.0, wall_distance + 44.0, distance_world);
	float distance_fog = smoothstep(sight_radius * 0.46, sight_radius, distance_world);
	COLOR = vec4(vec3(0.018, 0.021, 0.034), max(shadow, distance_fog));
}
