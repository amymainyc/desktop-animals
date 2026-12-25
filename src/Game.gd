extends Node

signal appearance_changed()

const SPRITE_SIZE: float = 32.0
const CAT_HEIGHT: float = 16.5 # height above center
const CAT_WIDTH: float = 16.5 # width from center
const SETTINGS_PATH: String = "user://cat_settings.cfg"

const CAT_WHITE_TEX: Texture2D = preload("res://assets/cat_white.png")
const PATTERN_MASK_TEX: Texture2D = preload("res://assets/cat_black_and_white.png")
const STRIPED_MASK_TEX: Texture2D = preload("res://assets/cat_striped_mask.png")

var _white_img_cache: Image = null
var _pattern_img_cache: Image = null
var _striped_img_cache: Image = null

const DEFAULT_SIZE_PERCENT: float = 0.06
const MIN_SIZE_PERCENT: float = 0.03
const MAX_SIZE_PERCENT: float = 0.12

const DEFAULT_FUR_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)
const DEFAULT_SECONDARY_COLOR: Color = Color(0.22, 0.22, 0.22, 1.0)
const DEFAULT_TERTIARY_COLOR: Color = Color(0.90, 0.52, 0.20, 1.0)
const DEFAULT_EYE_COLOR: Color = Color(0.537255, 0.858824, 1.0, 1.0) # #89dbff
const DEFAULT_NOSE_COLOR: Color = Color(1.0, 0.65098, 0.92549, 1.0) # #ffa6ec
const DEFAULT_PATTERN_MODE: int = 0

const PATTERN_NAMES: Array[String] = ["Solid", "Tuxedo", "Tabby", "Calico", "Siamese"]

const PRESETS: Array[Dictionary] = [
	{
		"name": "White",
		"fur_color": Color("#ffffff"),
		"secondary_color": Color("#383838"),
		"tertiary_color": Color("#e68533"),
		"eye_color": Color("#89dbff"),
		"nose_color": Color("#ffa6ec"),
		"pattern_mode": 0,
	},
	{
		"name": "Black",
		"fur_color": Color("#34343c"),
		"secondary_color": Color("#1f1f24"),
		"tertiary_color": Color("#4a4a55"),
		"eye_color": Color("#f5d742"),
		"nose_color": Color("#c27b8d"),
		"pattern_mode": 0,
	},
	{
		"name": "Ginger",
		"fur_color": Color("#f4a259"),
		"secondary_color": Color("#c8662a"),
		"tertiary_color": Color("#ffd39b"),
		"eye_color": Color("#7ed957"),
		"nose_color": Color("#ff9bb8"),
		"pattern_mode": 2,
	},
	{
		"name": "Gray",
		"fur_color": Color("#9ca3af"),
		"secondary_color": Color("#5b6270"),
		"tertiary_color": Color("#d1d5db"),
		"eye_color": Color("#a8e6cf"),
		"nose_color": Color("#f4a8be"),
		"pattern_mode": 2,
	},
	{
		"name": "Tuxedo",
		"fur_color": Color("#ffffff"),
		"secondary_color": Color("#383838"),
		"tertiary_color": Color("#e68533"),
		"eye_color": Color("#89dbff"),
		"nose_color": Color("#ffa6ec"),
		"pattern_mode": 1,
	},
	{
		"name": "Calico",
		"fur_color": Color("#fff8f0"),
		"secondary_color": Color("#3b3532"),
		"tertiary_color": Color("#e8833a"),
		"eye_color": Color("#82c86b"),
		"nose_color": Color("#ffa6ec"),
		"pattern_mode": 3,
	},
	{
		"name": "Siamese",
		"fur_color": Color("#f5ead6"),
		"secondary_color": Color("#8d644b"),
		"tertiary_color": Color("#735542"),
		"eye_color": Color("#5ec4ff"),
		"nose_color": Color("#6e503d"),
		"pattern_mode": 4,
	},
	{
		"name": "Pink",
		"fur_color": Color("#ffd6e7"),
		"secondary_color": Color("#f29cb8"),
		"tertiary_color": Color("#fff0f6"),
		"eye_color": Color("#a6c8ff"),
		"nose_color": Color("#ff7aa8"),
		"pattern_mode": 0,
	},
]

var fur_color: Color = DEFAULT_FUR_COLOR
var secondary_color: Color = DEFAULT_SECONDARY_COLOR
var tertiary_color: Color = DEFAULT_TERTIARY_COLOR
var eye_color: Color = DEFAULT_EYE_COLOR
var nose_color: Color = DEFAULT_NOSE_COLOR
var pattern_mode: int = DEFAULT_PATTERN_MODE
var size_percentage: float = DEFAULT_SIZE_PERCENT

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

func _is_siamese_idle_face_point(x: int, y: int) -> bool:
	var idle_left_ear := (y <= 8 and x >= 10 and x <= 12) or (y == 9 and x >= 10 and x <= 11)
	var idle_right_ear := (y <= 8 and x >= 19 and x <= 21) or (y == 9 and x >= 20 and x <= 21)
	var idle_muzzle := (y == 12 and x >= 14 and x <= 16) \
		or (y == 13 and x >= 12 and x <= 18) \
		or (y == 14 and x >= 11 and x <= 19) \
		or (y == 15 and x >= 12 and x <= 18) \
		or (y == 16 and x >= 13 and x <= 17)
	return idle_left_ear or idle_right_ear or idle_muzzle

func _recolor_idle_pixel(x: int, y: int, base_col: Color) -> Color:
	if base_col.a < 0.01:
		return Color(0, 0, 0, 0)

	var max_c := maxf(base_col.r, maxf(base_col.g, base_col.b))
	var min_c := minf(base_col.r, minf(base_col.g, base_col.b))
	var sat := max_c - min_c
	var out_rgb := Color(base_col.r, base_col.g, base_col.b, 1.0)

	if sat > 0.15:
		out_rgb = eye_color if base_col.b > base_col.r else nose_color
	else:
		var lum := base_col.r
		if lum >= 0.50:
			var active_fur := fur_color
			var outline_fur := fur_color

			if pattern_mode == 1:
				var pm := _pattern_img_cache.get_pixel(x, y)
				if pm.a > 0.5 and pm.r < 0.40:
					active_fur = secondary_color
					outline_fur = secondary_color
			elif pattern_mode == 2:
				var sm := _striped_img_cache.get_pixel(x, y)
				if sm.r > 0.5:
					active_fur = secondary_color
				elif sm.g > 0.5:
					active_fur = tertiary_color
			elif pattern_mode == 3:
				var pm3 := _pattern_img_cache.get_pixel(x, y)
				if pm3.a > 0.5 and pm3.r < 0.40:
					if float(x) + float(y) * 0.6 < 24.0:
						active_fur = secondary_color
						outline_fur = secondary_color
					else:
						active_fur = tertiary_color
						outline_fur = tertiary_color
			elif pattern_mode == 4:
				if _is_siamese_idle_face_point(x, y):
					active_fur = secondary_color
					outline_fur = secondary_color
				else:
					var near_pt := _is_siamese_idle_face_point(x - 1, y) \
						or _is_siamese_idle_face_point(x + 1, y) \
						or _is_siamese_idle_face_point(x, y - 1) \
						or _is_siamese_idle_face_point(x, y + 1)
					if near_pt:
						var grad_col := fur_color.lerp(secondary_color, 0.5)
						active_fur = grad_col
						outline_fur = grad_col

			if lum < 0.68:
				var fur_luma := outline_fur.r * 0.299 + outline_fur.g * 0.587 + outline_fur.b * 0.114
				var factor := lerpf(0.36, 0.59215686, fur_luma)
				out_rgb = Color(outline_fur.r * factor, outline_fur.g * factor, outline_fur.b * factor, 1.0)
			else:
				out_rgb = Color(active_fur.r * lum, active_fur.g * lum, active_fur.b * lum, 1.0)

	return Color(clampf(out_rgb.r, 0.0, 1.0), clampf(out_rgb.g, 0.0, 1.0), clampf(out_rgb.b, 0.0, 1.0), 1.0)

func render_cat_face_icon(target_size: int = 128) -> Image:
	if _white_img_cache == null:
		_white_img_cache = CAT_WHITE_TEX.get_image()
	if _pattern_img_cache == null:
		_pattern_img_cache = PATTERN_MASK_TEX.get_image()
	if _striped_img_cache == null:
		_striped_img_cache = STRIPED_MASK_TEX.get_image()

	var face14 := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	face14.fill(Color(0, 0, 0, 0))
	var outline_src := Color(151.0 / 255.0, 151.0 / 255.0, 151.0 / 255.0, 1.0)
	var x_off := 0
	var y_off := 1

	for y in range(7, 17):
		for x in range(9, 23):
			var src_p := _white_img_cache.get_pixel(x, y)
			if src_p.a > 0.01:
				face14.set_pixel(x - 9 + x_off, y - 7 + y_off, _recolor_idle_pixel(x, y, src_p))

	# Rounded chin row y=17 (symmetric, clean of neck/shoulder shadow pixels)
	face14.set_pixel(11 - 9 + x_off, 17 - 7 + y_off, _recolor_idle_pixel(11, 17, outline_src))
	face14.set_pixel(20 - 9 + x_off, 17 - 7 + y_off, _recolor_idle_pixel(20, 17, outline_src))
	var chin_fur_col := _recolor_idle_pixel(15, 12, Color.WHITE) # clean base fur (or muzzle on Siamese)
	if pattern_mode == 2:
		chin_fur_col = _recolor_idle_pixel(15, 16, Color.WHITE)
	elif pattern_mode == 4:
		chin_fur_col = _recolor_idle_pixel(15, 12, Color.WHITE) # base cream fur
	for x in range(12, 20):
		var col17 := chin_fur_col if (pattern_mode != 4) else Color(fur_color.r, fur_color.g, fur_color.b, 1.0)
		face14.set_pixel(x - 9 + x_off, 17 - 7 + y_off, col17)

	# Bottom chin outline row y=18 (clean base outline color, free of shoulder mask pixels)
	var base_luma := fur_color.r * 0.299 + fur_color.g * 0.587 + fur_color.b * 0.114
	var base_factor := lerpf(0.36, 0.59215686, base_luma)
	var chin_outline_col := Color(
		clampf(fur_color.r * base_factor, 0.0, 1.0),
		clampf(fur_color.g * base_factor, 0.0, 1.0),
		clampf(fur_color.b * base_factor, 0.0, 1.0),
		1.0
	)
	for x in range(12, 20):
		face14.set_pixel(x - 9 + x_off, 18 - 7 + y_off, chin_outline_col)

	var mult: int = maxi(1, int(floor(float(target_size) / 14.0)))
	if target_size >= 14 and float(mult * 14) >= float(target_size) * 0.85:
		var scaled := face14.duplicate() as Image
		scaled.resize(14 * mult, 14 * mult, Image.INTERPOLATE_NEAREST)
		var out := Image.create(target_size, target_size, false, Image.FORMAT_RGBA8)
		out.fill(Color(0, 0, 0, 0))
		var px_off := int(floor(float(target_size - scaled.get_width()) * 0.5))
		var py_off := int(floor(float(target_size - scaled.get_height()) * 0.5))
		out.blit_rect(scaled, Rect2i(0, 0, scaled.get_width(), scaled.get_height()), Vector2i(px_off, py_off))
		return out

	face14.resize(target_size, target_size, Image.INTERPOLATE_NEAREST)
	return face14
