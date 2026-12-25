extends RefCounted

const CAT_WHITE_TEX: Texture2D = preload("res://assets/cat_white.png")
const PATTERN_MASK_TEX: Texture2D = preload("res://assets/cat_black_and_white.png")
const STRIPED_MASK_TEX: Texture2D = preload("res://assets/cat_striped_mask.png")

var _white_img_cache: Image = null
var _pattern_img_cache: Image = null
var _striped_img_cache: Image = null

func _ensure_caches() -> void:
	if _white_img_cache == null:
		_white_img_cache = CAT_WHITE_TEX.get_image()
	if _pattern_img_cache == null:
		_pattern_img_cache = PATTERN_MASK_TEX.get_image()
	if _striped_img_cache == null:
		_striped_img_cache = STRIPED_MASK_TEX.get_image()

func _is_siamese_idle_face_point(x: int, y: int) -> bool:
	var idle_left_ear := (y <= 8 and x >= 10 and x <= 12) or (y == 9 and x >= 10 and x <= 11)
	var idle_right_ear := (y <= 8 and x >= 19 and x <= 21) or (y == 9 and x >= 20 and x <= 21)
	var idle_muzzle := (y == 12 and x >= 14 and x <= 16) \
		or (y == 13 and x >= 12 and x <= 18) \
		or (y == 14 and x >= 11 and x <= 19) \
		or (y == 15 and x >= 12 and x <= 18) \
		or (y == 16 and x >= 13 and x <= 17)
	return idle_left_ear or idle_right_ear or idle_muzzle

func _recolor_idle_pixel(
	x: int,
	y: int,
	base_col: Color,
	fur_color: Color,
	secondary_color: Color,
	tertiary_color: Color,
	eye_color: Color,
	nose_color: Color,
	pattern_mode: int
) -> Color:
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

func render(
	fur_color: Color,
	secondary_color: Color,
	tertiary_color: Color,
	eye_color: Color,
	nose_color: Color,
	pattern_mode: int,
	target_size: int = 128
) -> Image:
	_ensure_caches()

	var face14 := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	face14.fill(Color(0, 0, 0, 0))
	var outline_src := Color(151.0 / 255.0, 151.0 / 255.0, 151.0 / 255.0, 1.0)
	var x_off := 0
	var y_off := 1

	for y in range(7, 17):
		for x in range(9, 23):
			var src_p := _white_img_cache.get_pixel(x, y)
			if src_p.a > 0.01:
				var col := _recolor_idle_pixel(x, y, src_p, fur_color, secondary_color, tertiary_color, eye_color, nose_color, pattern_mode)
				face14.set_pixel(x - 9 + x_off, y - 7 + y_off, col)

	# Rounded chin row y=17 (symmetric, clean of neck/shoulder shadow pixels)
	face14.set_pixel(11 - 9 + x_off, 17 - 7 + y_off, _recolor_idle_pixel(11, 17, outline_src, fur_color, secondary_color, tertiary_color, eye_color, nose_color, pattern_mode))
	face14.set_pixel(20 - 9 + x_off, 17 - 7 + y_off, _recolor_idle_pixel(20, 17, outline_src, fur_color, secondary_color, tertiary_color, eye_color, nose_color, pattern_mode))
	var chin_fur_col := _recolor_idle_pixel(15, 12, Color.WHITE, fur_color, secondary_color, tertiary_color, eye_color, nose_color, pattern_mode)
	if pattern_mode == 2:
		chin_fur_col = _recolor_idle_pixel(15, 16, Color.WHITE, fur_color, secondary_color, tertiary_color, eye_color, nose_color, pattern_mode)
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
