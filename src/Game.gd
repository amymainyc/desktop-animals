extends Node

signal appearance_changed()

const CatPresets = preload("res://src/cat/CatPresets.gd")
const CatFaceIconRenderer = preload("res://src/cat/CatFaceIconRenderer.gd")

const SPRITE_SIZE: float = 32.0
const CAT_HEIGHT: float = 16.5 # height above center
const CAT_WIDTH: float = 16.5 # width from center
const SETTINGS_PATH: String = "user://cat_settings.cfg"

# Re-export preset & range constants for convenient access via Game autoload
const DEFAULT_SIZE_PERCENT: float = CatPresets.DEFAULT_SIZE_PERCENT
const MIN_SIZE_PERCENT: float = CatPresets.MIN_SIZE_PERCENT
const MAX_SIZE_PERCENT: float = CatPresets.MAX_SIZE_PERCENT

const DEFAULT_FUR_COLOR: Color = CatPresets.DEFAULT_FUR_COLOR
const DEFAULT_SECONDARY_COLOR: Color = CatPresets.DEFAULT_SECONDARY_COLOR
const DEFAULT_TERTIARY_COLOR: Color = CatPresets.DEFAULT_TERTIARY_COLOR
const DEFAULT_EYE_COLOR: Color = CatPresets.DEFAULT_EYE_COLOR
const DEFAULT_NOSE_COLOR: Color = CatPresets.DEFAULT_NOSE_COLOR
const DEFAULT_PATTERN_MODE: int = CatPresets.DEFAULT_PATTERN_MODE

const PATTERN_NAMES: Array[String] = CatPresets.PATTERN_NAMES
const PRESETS: Array[Dictionary] = CatPresets.PRESETS

var fur_color: Color = DEFAULT_FUR_COLOR
var secondary_color: Color = DEFAULT_SECONDARY_COLOR
var tertiary_color: Color = DEFAULT_TERTIARY_COLOR
var eye_color: Color = DEFAULT_EYE_COLOR
var nose_color: Color = DEFAULT_NOSE_COLOR
var pattern_mode: int = DEFAULT_PATTERN_MODE
var size_percentage: float = DEFAULT_SIZE_PERCENT

var _icon_renderer: RefCounted = CatFaceIconRenderer.new()

func _ready() -> void:
	load_settings()
	print("Game is ready")

func load_settings() -> void:
	var config := ConfigFile.new()
	var err := config.load(SETTINGS_PATH)
	if err != OK:
		return

	fur_color = config.get_value("appearance", "fur_color", DEFAULT_FUR_COLOR)
	secondary_color = config.get_value("appearance", "secondary_color", DEFAULT_SECONDARY_COLOR)
	tertiary_color = config.get_value("appearance", "tertiary_color", DEFAULT_TERTIARY_COLOR)
	eye_color = config.get_value("appearance", "eye_color", DEFAULT_EYE_COLOR)
	nose_color = config.get_value("appearance", "nose_color", DEFAULT_NOSE_COLOR)
	pattern_mode = clampi(int(config.get_value("appearance", "pattern_mode", DEFAULT_PATTERN_MODE)), 0, PATTERN_NAMES.size() - 1)
	size_percentage = clampf(float(config.get_value("appearance", "size_percentage", DEFAULT_SIZE_PERCENT)), MIN_SIZE_PERCENT, MAX_SIZE_PERCENT)

func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("appearance", "fur_color", fur_color)
	config.set_value("appearance", "secondary_color", secondary_color)
	config.set_value("appearance", "tertiary_color", tertiary_color)
	config.set_value("appearance", "eye_color", eye_color)
	config.set_value("appearance", "nose_color", nose_color)
	config.set_value("appearance", "pattern_mode", pattern_mode)
	config.set_value("appearance", "size_percentage", size_percentage)
	var err := config.save(SETTINGS_PATH)
	if err != OK:
		push_warning("Failed to save cat settings: %s" % error_string(err))

func reset_to_defaults() -> void:
	fur_color = DEFAULT_FUR_COLOR
	secondary_color = DEFAULT_SECONDARY_COLOR
	tertiary_color = DEFAULT_TERTIARY_COLOR
	eye_color = DEFAULT_EYE_COLOR
	nose_color = DEFAULT_NOSE_COLOR
	pattern_mode = DEFAULT_PATTERN_MODE
	size_percentage = DEFAULT_SIZE_PERCENT
	save_settings()
	appearance_changed.emit()

func apply_preset(preset: Dictionary) -> void:
	fur_color = preset.get("fur_color", DEFAULT_FUR_COLOR)
	secondary_color = preset.get("secondary_color", DEFAULT_SECONDARY_COLOR)
	tertiary_color = preset.get("tertiary_color", DEFAULT_TERTIARY_COLOR)
	eye_color = preset.get("eye_color", DEFAULT_EYE_COLOR)
	nose_color = preset.get("nose_color", DEFAULT_NOSE_COLOR)
	pattern_mode = clampi(int(preset.get("pattern_mode", DEFAULT_PATTERN_MODE)), 0, PATTERN_NAMES.size() - 1)
	save_settings()
	appearance_changed.emit()

func apply_shader_params(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("fur_color", fur_color)
	mat.set_shader_parameter("secondary_color", secondary_color)
	mat.set_shader_parameter("tertiary_color", tertiary_color)
	mat.set_shader_parameter("eye_color", eye_color)
	mat.set_shader_parameter("nose_color", nose_color)
	mat.set_shader_parameter("pattern_mode", pattern_mode)

func get_local_usable_rect(viewport: Viewport) -> Rect2:
	var vp_size: Vector2 = Vector2(1280.0, 720.0)
	if viewport != null:
		var visible := viewport.get_visible_rect()
		if visible.size.x > 0.0 and visible.size.y > 0.0:
			vp_size = visible.size

	if DisplayServer.get_name() == "headless":
		return Rect2(Vector2.ZERO, vp_size)

	var win_size := DisplayServer.window_get_size()
	if win_size.x <= 0 or win_size.y <= 0:
		return Rect2(Vector2.ZERO, vp_size)

	var screen_idx := DisplayServer.window_get_current_screen()
	var usable_rect := DisplayServer.screen_get_usable_rect(screen_idx)
	var win_pos := DisplayServer.window_get_position()

	var scale_to_vp := Vector2(vp_size.x / float(win_size.x), vp_size.y / float(win_size.y))
	var local_pos := Vector2(usable_rect.position - win_pos) * scale_to_vp
	var local_size := Vector2(usable_rect.size) * scale_to_vp
	return Rect2(local_pos, local_size)

func update_passthrough(sprite: AnimatedSprite2D) -> void:
	if sprite == null or DisplayServer.get_name() == "headless":
		return

	var x := sprite.position.x
	var y := sprite.position.y
	var sx := sprite.scale.x
	var sy := sprite.scale.y

	var raw_points := PackedVector2Array([
		Vector2(x - CAT_WIDTH * sx, y - CAT_HEIGHT * sy),
		Vector2(x - CAT_WIDTH * sx, y + (SPRITE_SIZE * 0.5) * sy),
		Vector2(x + CAT_WIDTH * sx, y + (SPRITE_SIZE * 0.5) * sy),
		Vector2(x + CAT_WIDTH * sx, y - CAT_HEIGHT * sy),
	])

	var vp := sprite.get_viewport()
	if vp == null:
		return

	var xform := vp.get_final_transform()
	var points := PackedVector2Array()
	for pt in raw_points:
		points.append(xform * pt)

	if points.size() > 0:
		DisplayServer.window_set_mouse_passthrough(points)

func _calculate_passthrough_area(sprite: AnimatedSprite2D) -> void:
	update_passthrough(sprite)

func render_cat_face_icon(target_size: int = 128) -> Image:
	return _icon_renderer.render(
		fur_color,
		secondary_color,
		tertiary_color,
		eye_color,
		nose_color,
		pattern_mode,
		target_size
	)
