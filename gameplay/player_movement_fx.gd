extends RefCounted

enum Dust { STEP, BRAKE, DASH_START, DASH_TRAIL, SPLASH }

static var _dust_texture: ImageTexture
static var _splash_texture: ImageTexture


static func splash(parent: Node2D, at: Vector2, heading: Vector2, depth: int) -> void:
	dust(parent, at, heading, depth, Color("a1d9e8"), Dust.SPLASH)


static func dust(parent: Node2D, at: Vector2, heading: Vector2, depth: int, color: Color, kind: Dust) -> void:
	var particles := CPUParticles2D.new()
	particles.name = "ShoreSplash" if kind == Dust.SPLASH else "%sDust" % str(Dust.keys()[kind]).to_pascal_case()
	particles.emitting = false
	particles.one_shot = true
	particles.lifetime_randomness = 0.2
	particles.explosiveness = 1.0
	particles.local_coords = false
	particles.texture = _get_dust_texture()
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	particles.z_as_relative = false
	particles.z_index = depth
	particles.position = parent.to_local(at)
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.direction = -heading
	particles.gravity = Vector2(0.0, -85.0)
	particles.initial_velocity_min = 24.0
	particles.damping_min = 45.0
	particles.damping_max = 105.0
	particles.scale_amount_min = 0.9
	match kind:
		Dust.STEP:
			particles.amount = 5
			particles.lifetime = 0.34
			particles.emission_rect_extents = Vector2(7.0, 3.0)
			particles.spread = 42.0
			particles.initial_velocity_max = 76.0
			particles.scale_amount_max = 1.4
		Dust.BRAKE:
			particles.amount = 8
			particles.lifetime = 0.36
			particles.emission_rect_extents = Vector2(10.0, 4.0)
			particles.spread = 60.0
			particles.initial_velocity_max = 118.0
			particles.scale_amount_max = 1.55
		Dust.DASH_START:
			particles.amount = 14
			particles.lifetime = 0.42
			particles.emission_rect_extents = Vector2(11.0, 5.0)
			particles.spread = 52.0
			particles.initial_velocity_max = 165.0
			particles.scale_amount_max = 1.8
		Dust.DASH_TRAIL:
			particles.amount = 4
			particles.lifetime = 0.30
			particles.emission_rect_extents = Vector2(9.0, 4.0)
			particles.spread = 28.0
			particles.initial_velocity_max = 120.0
			particles.scale_amount_max = 1.35
		Dust.SPLASH:
			particles.texture = _get_splash_texture()
			particles.amount = 7
			particles.lifetime = 0.26
			particles.emission_rect_extents = Vector2(9.0, 3.0)
			particles.direction = Vector2(-heading.x * 0.5, -1.0)
			particles.spread = 65.0
			particles.gravity = Vector2(0.0, 440.0)
			particles.initial_velocity_min = 48.0
			particles.initial_velocity_max = 120.0
			particles.scale_amount_max = 1.65
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 0.68, 1.0])
	fade.colors = PackedColorArray([color, color, Color(color.darkened(0.22), color.a * 0.52), Color(color, 0.0)])
	particles.color_ramp = fade
	particles.finished.connect(particles.queue_free)
	parent.add_child(particles, true)
	particles.emitting = true


static func _get_splash_texture() -> ImageTexture:
	if not _splash_texture:
		var pixels := Image.create_empty(4, 5, false, Image.FORMAT_RGBA8)
		pixels.set_pixel(1, 0, Color.WHITE)
		pixels.fill_rect(Rect2i(1, 1, 2, 4), Color.WHITE)
		pixels.fill_rect(Rect2i(0, 2, 4, 2), Color.WHITE)
		_splash_texture = ImageTexture.create_from_image(pixels)
	return _splash_texture


static func _get_dust_texture() -> ImageTexture:
	if not _dust_texture:
		var rows := ["...##....", "..####...", ".######..", "########.", "#######++", ".#####++.", "..+++++.."]
		var pixels := Image.create_empty(9, rows.size(), false, Image.FORMAT_RGBA8)
		for y in range(rows.size()):
			for x in range(rows[y].length()):
				match rows[y][x]:
					"#":
						pixels.set_pixel(x, y, Color.WHITE)
					"+":
						pixels.set_pixel(x, y, Color(0.65, 0.65, 0.65, 0.85))
		_dust_texture = ImageTexture.create_from_image(pixels)
	return _dust_texture
