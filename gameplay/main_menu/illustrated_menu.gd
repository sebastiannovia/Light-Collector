extends Control

const ART_SIZE := Vector2(1920, 1080)
const SHARPEN_SHADER := preload("res://gameplay/main_menu/menu_sharpen.gdshader")

@export_range(0.0, 2.0, 0.05) var artwork_sharpness := 1.45

@onready var artwork: TextureRect = $Artwork
@onready var background_animation: AnimatedSprite2D = get_node_or_null("Artwork/BackgroundAnimation") as AnimatedSprite2D


func _ready() -> void:
	var sharpening := ShaderMaterial.new()
	sharpening.shader = SHARPEN_SHADER
	sharpening.set_shader_parameter(&"sharpness", artwork_sharpness)
	artwork.material = sharpening
	resized.connect(_fit_artwork)
	_fit_artwork()


func _fit_artwork() -> void:
	var art_size := artwork.size
	var fit := size / art_size
	var art_scale := minf(fit.x, fit.y)
	var cover_scale := maxf(fit.x, fit.y)
	# Fill both the project viewport and standard 16:9 windows using the padded edges.
	if cover_scale <= art_scale * 1.02:
		art_scale = cover_scale
	artwork.scale = Vector2.ONE * art_scale
	artwork.position = (size - art_size * art_scale) * 0.5

	# The main menu's background is 1920x1080; cover its canvas without moving UI.
	if not is_instance_valid(background_animation):
		return
	var frame_texture := background_animation.sprite_frames.get_frame_texture(
		background_animation.animation,
		background_animation.frame
	)
	if frame_texture != null:
		var frame_size := frame_texture.get_size()
		var background_cover := maxf(art_size.x / frame_size.x, art_size.y / frame_size.y)
		background_animation.scale = Vector2.ONE * background_cover
	background_animation.position = art_size * 0.5


func _setup_button(button: TextureButton, highlight_art: Texture2D, action: Callable) -> void:
	var highlight := AtlasTexture.new()
	highlight.atlas = highlight_art
	var pixels_per_unit := highlight_art.get_size() / artwork.size
	var button_rect := button.get_rect()
	highlight.region = Rect2(button_rect.position * pixels_per_unit, button_rect.size * pixels_per_unit)
	highlight.filter_clip = true
	button.texture_focused = highlight
	button.use_parent_material = true
	button.mouse_entered.connect(button.grab_focus)
	button.focus_entered.connect(_play_menu_focus_sound)
	button.pressed.connect(action)


func _play_menu_focus_sound() -> void:
	GameAudio.play_sfx(&"ui_menu", -12.0, randf_range(0.96, 1.04))
