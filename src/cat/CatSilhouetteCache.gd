extends RefCounted

const CAT_WHITE_TEX: Texture2D = preload("res://assets/cat_white.png")

const FRAME_SIZE: int = 32
const IDLE_FRAMES: int = 8
const WALK_FRAMES: int = 6

var _idle_polys: Array[PackedVector2Array] = []
var _walk_polys: Array[PackedVector2Array] = []
var _idle_bitmaps: Array[BitMap] = []
var _walk_bitmaps: Array[BitMap] = []

func _init() -> void:
	var sheet: Image = CAT_WHITE_TEX.get_image()
	for f in range(IDLE_FRAMES):
		var bundle := _extract_frame(sheet, f, 0)
		_idle_polys.append(bundle["poly"])
		_idle_bitmaps.append(bundle["bitmap"])
	for f in range(WALK_FRAMES):
		var bundle := _extract_frame(sheet, f, 1)
		_walk_polys.append(bundle["poly"])
		_walk_bitmaps.append(bundle["bitmap"])

func _extract_frame(sheet: Image, frame_col: int, row: int) -> Dictionary:
	var frame_img := Image.create(FRAME_SIZE, FRAME_SIZE, false, Image.FORMAT_RGBA8)
	var src_rect := Rect2i(frame_col * FRAME_SIZE, row * FRAME_SIZE, FRAME_SIZE, FRAME_SIZE)
	frame_img.blit_rect(sheet, src_rect, Vector2i.ZERO)

	var bm := BitMap.new()
	bm.create_from_image_alpha(frame_img, 0.5)

	var polys := bm.opaque_to_polygons(Rect2i(0, 0, FRAME_SIZE, FRAME_SIZE), 0.0)
	var best_poly := PackedVector2Array()
	for p in polys:
		if p.size() > best_poly.size():
			best_poly = p

	return {"poly": best_poly, "bitmap": bm}

func get_raw_polygon(anim_name: String, frame_idx: int) -> PackedVector2Array:
	if anim_name == "cat_walk":
		return _walk_polys[clampi(frame_idx, 0, WALK_FRAMES - 1)]
	return _idle_polys[posmod(frame_idx, IDLE_FRAMES)]

func get_window_polygon(
	anim_name: String,
	frame_idx: int,
	flipped_h: bool,
	sprite_pos: Vector2,
	sprite_scale: Vector2,
	window_dim: int
) -> PackedVector2Array:
	var raw := get_raw_polygon(anim_name, frame_idx)
	if raw.size() < 3:
		return PackedVector2Array()

	var origin := sprite_pos - Vector2(float(FRAME_SIZE) * 0.5 * sprite_scale.x, float(FRAME_SIZE) * 0.5 * sprite_scale.y)
	var max_dim := float(window_dim)
	var out := PackedVector2Array()
	out.resize(raw.size())

	var count := raw.size()
	for i in range(count):
		var v := raw[i]
		var vx := (float(FRAME_SIZE) - v.x) if flipped_h else v.x
		var px := clampf(origin.x + vx * sprite_scale.x, 0.0, max_dim)
		var py := clampf(origin.y + v.y * sprite_scale.y, 0.0, max_dim)
		var dst_idx := (count - 1 - i) if flipped_h else i
		out[dst_idx] = Vector2(px, py)

	return out

func is_pixel_opaque(anim_name: String, frame_idx: int, flipped_h: bool, sprite_px: Vector2i) -> bool:
	var x := (FRAME_SIZE - 1 - sprite_px.x) if flipped_h else sprite_px.x
	var y := sprite_px.y
	if x < 0 or x >= FRAME_SIZE or y < 0 or y >= FRAME_SIZE:
		return false
	var bm: BitMap = _walk_bitmaps[clampi(frame_idx, 0, WALK_FRAMES - 1)] if anim_name == "cat_walk" else _idle_bitmaps[posmod(frame_idx, IDLE_FRAMES)]
	return bm.get_bit(x, y)
