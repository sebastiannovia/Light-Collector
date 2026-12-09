extends PanelContainer

const PAPER_COLOR := Color("99703f")
const INK_COLOR := Color("0f0f0f")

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
	var rect := Rect2(Vector2.ZERO, frame_size)
	canvas.draw_rect(rect, paper)
	canvas.draw_polyline(wobbly_rect(rect.grow(-3.0), 8182, 1.4), ink, 1.8, true)
	canvas.draw_polyline(wobbly_rect(rect.grow(-7.0), 6147, 0.65), Color(ink, 0.35), 1.0, true)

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
