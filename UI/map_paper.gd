extends PanelContainer

const PAPER_COLOR := Color("99703f")
const INK_COLOR := Color("0f0f0f")
const TITLE_SIZE := 24
const BODY_SIZE := 22
const SUPPORT_SIZE := 15

@export var content_padding := Vector2(24.0, 18.0)

func _ready() -> void:
	var margins := StyleBoxEmpty.new()
	margins.content_margin_left = content_padding.x
	margins.content_margin_right = content_padding.x
	margins.content_margin_top = content_padding.y
	margins.content_margin_bottom = content_padding.y
	add_theme_stylebox_override(&"panel", margins)
	resized.connect(queue_redraw)

func _draw() -> void:
	draw_frame(self, size, PAPER_COLOR, INK_COLOR)

static func draw_frame(canvas: CanvasItem, frame_size: Vector2, paper: Color, ink: Color) -> void:
	draw_panel(canvas, Rect2(Vector2.ZERO, frame_size), paper, ink)

static func draw_panel(canvas: CanvasItem, rect: Rect2, paper: Color = PAPER_COLOR, ink: Color = INK_COLOR, seed_value: int = 8182) -> void:
	canvas.draw_rect(rect, paper)
	if rect.size.x < 18.0 or rect.size.y < 18.0:
		return
	var inner_ink := Color(ink, ink.a * 0.35)
	canvas.draw_polyline(wobbly_rect(rect.grow(-3.0), seed_value, 1.4), ink, 1.8, true)
	canvas.draw_polyline(wobbly_rect(rect.grow(-7.0), seed_value - 2035, 0.65), inner_ink, 1.0, true)

static func style_panel(panel: PanelContainer, padding: Vector2 = Vector2(24.0, 18.0)) -> void:
	var margins := StyleBoxEmpty.new()
	margins.content_margin_left = padding.x
	margins.content_margin_right = padding.x
	margins.content_margin_top = padding.y
	margins.content_margin_bottom = padding.y
	panel.add_theme_stylebox_override(&"panel", margins)
	if panel.has_meta(&"map_paper_style"):
		return
	panel.set_meta(&"map_paper_style", true)
	panel.draw.connect(func(): draw_frame(panel, panel.size, PAPER_COLOR, INK_COLOR))
	panel.resized.connect(panel.queue_redraw)

static func style_label(label: Label, role: StringName = &"body", color: Color = INK_COLOR) -> void:
	var font_size := BODY_SIZE
	if role == &"title":
		font_size = TITLE_SIZE
	elif role == &"support":
		font_size = SUPPORT_SIZE
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)

static func wobbly_rect(rect: Rect2, seed_value: int, amount: float) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var points := PackedVector2Array()
	var top_left := rect.position
	var top_right := Vector2(rect.end.x, rect.position.y)
	var bottom_right := rect.end
	var bottom_left := Vector2(rect.position.x, rect.end.y)
	var corners := [top_left, top_right, bottom_right, bottom_left]
	for side_index in range(4):
		var start: Vector2 = corners[side_index]
		var finish: Vector2 = corners[(side_index + 1) % 4]
		var edge := finish - start
		var normal := Vector2(-edge.y, edge.x).normalized()
		for step in range(4):
			var fraction := float(step) / 4.0
			var jitter := rng.randf_range(-amount, amount) if step > 0 else 0.0
			points.append(start.lerp(finish, fraction) + normal * jitter)
	points.append(top_left)
	return points
