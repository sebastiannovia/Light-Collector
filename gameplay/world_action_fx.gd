extends RefCounted

enum Kind { WOOD, STONE, HIT, LIGHT, BUILD, MAGIC_DUST }

const PROFILES := {
	Kind.WOOD: [9, 0.39, 133.0, 0.55, Color("d09158"), Color("ffe0a2")],
	Kind.STONE: [10, 0.37, 145.0, 0.62, Color("9b97aa"), Color("e1ddec")],
	Kind.HIT: [11, 0.25, 215.0, 0.55, Color("e9ab5d"), Color("fff3c2")],
	Kind.LIGHT: [13, 0.45, 122.0, 0.50, Color("e9ab5d"), Color("fff3c2")],
	Kind.BUILD: [18, 0.55, 168.0, 0.75, Color("a57e5e"), Color("efd1a0")],
	Kind.MAGIC_DUST: [30, 0.85, 125.0, 2.3, Color("302342"), Color("715696")],
}
static var _textures: Dictionary[Kind, ImageTexture] = {}


static func magic_cloud(parent: Node2D, at: Vector2, depth: int, tint: Color) -> void:
	burst(parent, at - Vector2(0, 26), Kind.MAGIC_DUST, depth, Vector2.UP, tint.darkened(0.58).lerp(Color("443057"), 0.45))
	burst(parent, at - Vector2(0, 22), Kind.LIGHT, depth + 1, Vector2.UP, tint.lightened(0.35))


static func burst(parent: Node2D, at: Vector2, kind: Kind, depth: int, direction := Vector2.UP, tint := Color.TRANSPARENT) -> void:
	var profile: Array = PROFILES[kind]
	var dust := kind == Kind.MAGIC_DUST
	var sparks := kind == Kind.LIGHT or kind == Kind.HIT
	var particles := CPUParticles2D.new()
	particles.name = "MagicDust" if dust else "ActionParticles"
	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.lifetime_randomness = 0.22
	particles.amount = profile[0]
	particles.lifetime = profile[1]
	particles.initial_velocity_min = float(profile[2]) * 0.35
	particles.initial_velocity_max = profile[2]
	particles.scale_amount_min = profile[3]
	particles.scale_amount_max = float(profile[3]) * 1.9
	particles.texture = _texture_for(kind)
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	particles.z_as_relative = false
	particles.z_index = clampi(depth, -4096, 4096)
	particles.position = parent.to_local(at)
	particles.direction = direction
	particles.spread = 180.0 if dust else (155.0 if kind == Kind.LIGHT else 55.0)
	particles.gravity = Vector2(0, -85) if sparks or dust else Vector2(0, 470)
	if dust:
		particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		particles.emission_sphere_radius = 30.0
		var grow := Curve.new()
		grow.max_value = 2.0
		grow.add_point(Vector2(0, 0.6))
		grow.add_point(Vector2(1, 1.8))
		particles.scale_amount_curve = grow
	particles.damping_min = 50.0
	particles.damping_max = 145.0
	if not sparks:
		particles.angular_velocity_min = -235.0
		particles.angular_velocity_max = 235.0
	var palette := Gradient.new()
	var dark: Color = profile[4] if tint.a == 0.0 else tint
	var bright: Color = profile[5] if tint.a == 0.0 else tint.darkened(0.35)
	palette.colors = PackedColorArray([dark, bright])
	particles.color_initial_ramp = palette
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	particles.color_ramp = fade
	var canvas_material := CanvasItemMaterial.new()
	canvas_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	particles.material = canvas_material
	particles.finished.connect(particles.queue_free)
	parent.add_child(particles, true)
	particles.emitting = true


static func _texture_for(kind: Kind) -> ImageTexture:
	if not _textures.has(kind):
		if kind == Kind.MAGIC_DUST:
			var puff := Image.create_empty(18, 18, false, Image.FORMAT_RGBA8)
			for y in range(puff.get_height()):
				for x in range(puff.get_width()):
					var distance := Vector2(x, y).distance_to(Vector2(8.5, 8.5)) / 9.0
					puff.set_pixel(x, y, Color(1, 1, 1, 0.42 * (1.0 - smoothstep(0.2, 1.0, distance))))
			_textures[kind] = ImageTexture.create_from_image(puff)
			return _textures[kind]
		var rows := ["..##..", ".####.", "######", ".####.", "..##.."]
		match kind:
			Kind.WOOD:
				rows = ["....##", "..###.", ".###..", "##....", "#....."]
			Kind.HIT, Kind.LIGHT:
				rows = ["..#...", "..#...", "#####.", "..#...", "..#..."]
		var pixels := Image.create_empty(6, 5, false, Image.FORMAT_RGBA8)
		for y in range(rows.size()):
			for x in range(rows[y].length()):
				if rows[y][x] == "#":
					pixels.set_pixel(x, y, Color.WHITE)
		_textures[kind] = ImageTexture.create_from_image(pixels)
	return _textures[kind]
