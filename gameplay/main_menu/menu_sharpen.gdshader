shader_type canvas_item;

uniform float sharpness : hint_range(0.0, 2.0, 0.05) = 1.45;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Work in texture space, with a radius large enough to cover a screen pixel.
	vec2 step_uv = max(TEXTURE_PIXEL_SIZE * 3.0, vec2(length(dFdx(UV)), length(dFdy(UV))) * 1.5);
	vec2 dx = vec2(step_uv.x, 0.0);
	vec2 dy = vec2(0.0, step_uv.y);
	vec4 base = texture(TEXTURE, UV, -0.5);
	vec3 left = texture(TEXTURE, UV - dx, -0.5).rgb;
	vec3 right = texture(TEXTURE, UV + dx, -0.5).rgb;
	vec3 top = texture(TEXTURE, UV - dy, -0.5).rgb;
	vec3 bottom = texture(TEXTURE, UV + dy, -0.5).rgb;
	vec3 average = (left + right + top + bottom) * 0.25;
	vec3 detail = base.rgb - average;
	float edge_strength = max(abs(detail.r), max(abs(detail.g), abs(detail.b)));
	float strength = sharpness * smoothstep(0.008, 0.065, edge_strength);

	// Limit overshoot near dark outlines and bright highlights.
	vec3 low = min(base.rgb, min(min(left, right), min(top, bottom)));
	vec3 high = max(base.rgb, max(max(left, right), max(top, bottom)));
	vec3 sharpened = clamp(base.rgb + detail * strength, low - 0.025, high + 0.025);
	COLOR = vec4(clamp(sharpened, vec3(0.0), vec3(1.0)), base.a) * tint;
}
