extends VBoxContainer

const UiTheme = preload("res://src/ui/PixelUiTheme.gd")
const CAT_SHADER: Shader = preload("res://src/cat_recolor.gdshader")
const CAT_WHITE_TEX: Texture2D = preload("res://assets/cat_white.png")
const PATTERN_MASK: Texture2D = preload("res://assets/cat_black_and_white.png")
const STRIPED_MASK: Texture2D = preload("res://assets/cat_striped_mask.png")

const WALK_FRAME_COUNT: int = 6
const WALK_FPS: float = 6.0
const IDLE_BLINK_FPS: float = 5.0
const IDLE_BLINK_INTERVAL: float = 2.8

var _preview_material: ShaderMaterial = null
var _idle_atlas: AtlasTexture = null
var _walk_atlas: AtlasTexture = null
var _walk_anim_accum: float = 0.0
var _walk_frame_idx: int = 0
var _idle_blink_wait: float = IDLE_BLINK_INTERVAL
var _idle_blinking: bool = false
var _idle_anim_accum: float = 0.0
var _idle_frame_idx: int = 0

func _init() -> void:
	add_theme_constant_override("separation", 0)

	_preview_material = ShaderMaterial.new()
	_preview_material.shader = CAT_SHADER
	_preview_material.set_shader_parameter("pattern_mask", PATTERN_MASK)
	_preview_material.set_shader_parameter("striped_mask", STRIPED_MASK)
	_preview_material.set_shader_parameter("flip_calico", true)

	var px := UiTheme.PX
	var cubby_w := 38 * px # 114
	var cubby_h := 34 * px # 102
	var cubby_gap := 36
	var arch_tex := UiTheme.make_arch_cubby_tex(38, 34)

	var cubbies_row := HBoxContainer.new()
	cubbies_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cubbies_row.add_theme_constant_override("separation", cubby_gap)
	add_child(cubbies_row)

	# Left cubby: sitting idle cat
	var idle_cubby := TextureRect.new()
	idle_cubby.texture = arch_tex
	idle_cubby.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	idle_cubby.custom_minimum_size = Vector2(cubby_w, cubby_h)
	idle_cubby.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	cubbies_row.add_child(idle_cubby)

	_idle_atlas = AtlasTexture.new()
	_idle_atlas.atlas = CAT_WHITE_TEX
	_idle_atlas.region = Rect2(0, 0, 32, 32)
	var idle_preview := _create_preview_rect(_idle_atlas)
	idle_preview.position = Vector2(9, 6)
	idle_cubby.add_child(idle_preview)

	# Right cubby: walking cat
	var walk_cubby := TextureRect.new()
	walk_cubby.texture = arch_tex
	walk_cubby.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	walk_cubby.custom_minimum_size = Vector2(cubby_w, cubby_h)
	walk_cubby.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	cubbies_row.add_child(walk_cubby)

	_walk_atlas = AtlasTexture.new()
	_walk_atlas.atlas = CAT_WHITE_TEX
	_walk_atlas.region = Rect2(0, 32, 32, 32)
	var walk_preview := _create_preview_rect(_walk_atlas)
	walk_preview.position = Vector2(9, 6)
	walk_cubby.add_child(walk_preview)

	# Wooden cat-tree shelf plank + stepped brackets (150x9 * 3 = 450x27)
	var shelf_wrap := CenterContainer.new()
	add_child(shelf_wrap)
	var shelf_img := TextureRect.new()
	shelf_img.texture = UiTheme.make_shelf_tex(150, 9)
	shelf_img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shelf_img.custom_minimum_size = Vector2(150 * px, 9 * px)
	shelf_img.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	shelf_wrap.add_child(shelf_img)

	# Idle / Walk captions dead-center under their respective cubbies
	var cap_row := HBoxContainer.new()
	cap_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cap_row.add_theme_constant_override("separation", cubby_gap)
	add_child(cap_row)
	for cap_txt in ["Idle", "Walk"]:
		var cl := Label.new()
		cl.text = cap_txt
		cl.custom_minimum_size = Vector2(cubby_w, 0)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.add_theme_color_override("font_color", UiTheme.COL_COCOA_MUTED)
		cap_row.add_child(cl)

func _create_preview_rect(tex: Texture2D) -> TextureRect:
	var px := UiTheme.PX
	var rect := TextureRect.new()
	rect.texture = tex
	rect.size = Vector2(32 * px, 32 * px)
	rect.custom_minimum_size = Vector2(32 * px, 32 * px)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.material = _preview_material
	return rect

func sync_appearance() -> void:
	Game.apply_shader_params(_preview_material)

func step_animation(delta: float) -> void:
	if _walk_atlas != null:
		_walk_anim_accum += delta
		var walk_frame_time := 1.0 / WALK_FPS
		if _walk_anim_accum >= walk_frame_time:
			_walk_anim_accum -= walk_frame_time
			_walk_frame_idx = (_walk_frame_idx + 1) % WALK_FRAME_COUNT
			_walk_atlas.region = Rect2(_walk_frame_idx * 32, 32, 32, 32)

	if _idle_atlas != null:
		if not _idle_blinking:
			_idle_blink_wait -= delta
			if _idle_blink_wait <= 0.0:
				_idle_blinking = true
				_idle_anim_accum = 0.0
				_idle_frame_idx = 0
		else:
			_idle_anim_accum += delta
			var idle_frame_time := 1.0 / IDLE_BLINK_FPS
			if _idle_anim_accum >= idle_frame_time:
				_idle_anim_accum -= idle_frame_time
				_idle_frame_idx += 1
				if _idle_frame_idx >= 8:
					_idle_atlas.region = Rect2(0, 0, 32, 32)
					_idle_blinking = false
					_idle_blink_wait = IDLE_BLINK_INTERVAL
				else:
					_idle_atlas.region = Rect2(_idle_frame_idx * 32, 0, 32, 32)
