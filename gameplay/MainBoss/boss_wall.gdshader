shader_type canvas_item;

uniform sampler2D lit_wall : source_color, filter_linear;
uniform sampler2D open_wall : source_color, filter_linear;
uniform sampler2D door : source_color, filter_linear;

// Left to right: river, skulls, ruined house, fishing rod, flowers.
uniform int inserted = 0;
uniform bool unsealed = false;
uniform bool wall_flanks = false;
uniform bool recess_only = false;
uniform bool rolling_door = false;
uniform vec2 wall_top_left;
uniform vec2 wall_size = vec2(2652.0, 884.0);

varying vec2 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

bool placed(int slot) {
	return (inserted & (1 << slot)) != 0;
}

bool within(vec2 p, vec4 box) {
	return all(greaterThanEqual(p, box.xy)) && all(lessThanEqual(p, box.zw));
}

int guide_at(vec2 p) {
	if (within(p, vec4(368, 1167, 828, 1388))) { return 0; }
	if (within(p, vec4(1272, 1196, 1684, 1390))) { return 1; }
	if (within(p, vec4(2719, 205, 3310, 595))) { return 2; }
	if (within(p, vec4(4272, 1200, 4794, 1463))) { return 3; }
	if (within(p, vec4(5238, 1196, 5642, 1490))) { return 4; }
	return -1;
}

bool branch_is_lit(vec2 p) {
	// The two paths on either side meet before reaching the central stone.
	if (p.x < 1125.0) { return placed(0); }
	if (p.x < 1690.0) {
		return p.y < mix(1270.0, 1165.0, (p.x - 1125.0) / 565.0) ? placed(0) : placed(1);
	}
	if (p.x < 2400.0) {
		return p.y < 1260.0 ? placed(0) || placed(1) : placed(1);
	}
	if (p.x > 4900.0) { return placed(4); }
	if (p.x > 4520.0) {
		return p.y < mix(1380.0, 1530.0, (p.x - 4520.0) / 380.0) ? placed(4) : placed(3);
	}
	if (p.x > 3580.0) {
		return p.y < 1335.0 ? placed(3) || placed(4) : placed(3);
	}
	return placed(2);
}

float entrance_mask(vec2 uv, vec3 sample_color, vec3 interior_color) {
	if (!within(uv, vec4(0.360, 0.288, 0.639, 1.0))) {
		return 0.0;
	}
	return 1.0 - smoothstep(0.008, 0.047, distance(sample_color, interior_color));
}

float worn_foot(float x, float depth) {
	float scallops = 22.0 + sin(x * 0.012) * 14.0 + sin(x * 0.029 + 1.5) * 8.0;
	scallops += sin(x * 0.086) * 3.0;
	float worn = mix(4.0, scallops, smoothstep(1010.0, 1470.0, abs(x)));
	return smoothstep(worn - 1.5, worn + 1.5, depth);
}

vec4 center_surface(vec2 uv, vec4 empty_wall, vec4 opening) {
	vec2 pixel = uv * vec2(6000.0, 2000.0);
	vec4 surface = empty_wall;
	vec4 slab = texture(door, uv);
	if (unsealed) {
		surface = opening;
	} else if (slab.a > 0.5) {
		if (placed(2)) {
			surface = slab;
		}
	} else if (branch_is_lit(pixel)) {
		surface = opening;
	}

	int guide = guide_at(pixel);
	// The clue itself is gold in the original closed wall. Keep its connecting line in the branch.
	if (guide >= 0 && empty_wall.r - empty_wall.b > 0.035) {
		surface = placed(guide) ? texture(lit_wall, uv) : empty_wall;
	}
	return surface;
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	if (wall_flanks) {
		float x = (UV.x - 0.5) * 11532.0;
		// The foreground mural supplies the stone here, so the rolling door can pass behind it.
		art.a *= step(1140.0, abs(x)) * worn_foot(x, (1.0 - UV.y) * 884.0);
		COLOR = art;
	} else {
		vec2 uv = rolling_door ? (world_position - wall_top_left) / wall_size : UV;
		vec4 opening = texture(open_wall, uv);
		vec3 sample_dark = texture(open_wall, vec2(0.5, 0.75)).rgb;
		float aperture = entrance_mask(uv, opening.rgb, sample_dark);
		float depth = (1.0 - uv.y) * 884.0;
		float edge = worn_foot((uv.x - 0.5) * 2652.0, depth);
		if (rolling_door) {
			COLOR = vec4(art.rgb, art.a * aperture * edge);
		} else if (recess_only) {
			float threshold = smoothstep(0.62, 0.997, uv.y) * (1.0 - smoothstep(0.0, 0.16, abs(uv.x - 0.5)));
			vec3 tunnel = mix(vec3(0.025, 0.023, 0.022), vec3(0.19, 0.157, 0.105), threshold);
			COLOR = vec4(tunnel, aperture * smoothstep(3.0, 49.0, depth));
		} else {
			vec4 surface = center_surface(uv, art, opening);
			surface.a *= edge * (unsealed ? 1.0 - aperture : 1.0);
			COLOR = surface;
		}
	}
}
