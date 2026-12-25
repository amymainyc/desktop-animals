extends Window

const CAT_SHADER: Shader = preload("res://src/cat_recolor.gdshader")
const CAT_WHITE_TEX: Texture2D = preload("res://assets/cat_white.png")
const PATTERN_MASK: Texture2D = preload("res://assets/cat_black_and_white.png")
const STRIPED_MASK: Texture2D = preload("res://assets/cat_striped_mask.png")
const PIXEL_FONT_BASE: FontFile = preload("res://assets/fonts/PixelifySans.ttf")
const COZY_PICKER_SCRIPT = preload("res://src/CozyColorPickerWindow.gd")
const PIXEL_FONT_SIZE: int = 22 # ~3px stems matching the unified 3x pixel grid

class CozyColorButton extends Button:
	signal color_changed(color: Color)
	var _swatch: ColorRect = null
	var _color: Color = Color.WHITE
	var color: Color:
		get:
			return _color
		set(value):
			_color = Color(value.r, value.g, value.b, 1.0)
			if _swatch != null:
				_swatch.color = _color

	func _init() -> void:
		var m := MarginContainer.new()
		m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_theme_constant_override("margin_left", 6)
		m.add_theme_constant_override("margin_right", 6)
		m.add_theme_constant_override("margin_top", 6)
		m.add_theme_constant_override("margin_bottom", 6)
		add_child(m)
		_swatch = ColorRect.new()
		_swatch.color = _color
		_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(_swatch)

# Unified pixel scale & consistent padding/spacing constants
const PX: int = 3
const PAD_OUTER: int = 12
const PAD_CARD: int = 9
const GAP_SECTION: int = 9
const GAP_INNER: int = 6
const PAD_BTN_LR: float = 9.0
const PAD_BTN_TB: float = 6.0
const CONTROL_ROW_H: int = 40

const WALK_FRAME_COUNT: int = 6
const WALK_FPS: float = 6.0
const IDLE_BLINK_FPS: float = 5.0
const IDLE_BLINK_INTERVAL: float = 2.8

# Warm wood & cream cat-cafe palette (matching assets/window.aseprite)
const COL_CREAM := Color("#fadfbf")
const COL_CREAM_BRIGHT := Color("#fff2de")
const COL_CREAM_SOFT := Color("#f4d6b2")
const COL_CARD := Color("#f2d0a7")
const COL_TAN := Color("#d6a975")
const COL_TAN_DARK := Color("#c0905e")
const COL_WOOD := Color("#947859")
const COL_COCOA := Color("#755c40")
const COL_COCOA_DARK := Color("#5a422b")
const COL_COCOA_TEXT := Color("#5c432c")
const COL_COCOA_MUTED := Color("#876a4d")
const COL_BLUSH := Color("#f29cb8")
const COL_BLUSH_SOFT := Color("#fccbfb")
const COL_ROSE := Color("#f0b2b6")
const COL_ROSE_HOVER := Color("#f7c8cb")
const COL_ROSE_PRESS := Color("#d9989d")
const COL_BTN_NORMAL := Color("#f7dfc2")
const COL_BTN_HOVER := Color("#fff0db")
const COL_BTN_PRESS := Color("#e4bc8e")
const COL_BTN_ACTIVE := Color("#fff6e8")
const COL_BEVEL := Color("#cfa170")
const _ACTIVE_BORDER := Color("#d6688f")

var _preview_material: ShaderMaterial = null
var _idle_preview: TextureRect = null
var _idle_atlas: AtlasTexture = null
var _walk_preview: TextureRect = null
var _walk_atlas: AtlasTexture = null
var _walk_anim_accum: float = 0.0
var _walk_frame_idx: int = 0
var _idle_blink_wait: float = IDLE_BLINK_INTERVAL
var _idle_blinking: bool = false
var _idle_anim_accum: float = 0.0
var _idle_frame_idx: int = 0

var _pattern_option: OptionButton = null
var _fur_picker: CozyColorButton = null
var _secondary_row: HBoxContainer = null
var _secondary_picker: CozyColorButton = null
var _tertiary_row: HBoxContainer = null
var _tertiary_picker: CozyColorButton = null
var _eye_picker: CozyColorButton = null
var _nose_picker: CozyColorButton = null
var _color_picker_window: Window = null
var _active_color_btn: CozyColorButton = null
var _size_slider: HSlider = null
var _size_value_label: Label = null

var _preset_buttons: Array[Dictionary] = []
var _preset_style_normal: StyleBoxTexture = null
var _preset_style_hover: StyleBoxTexture = null
var _preset_style_active: StyleBoxTexture = null
var _preset_style_active_hover: StyleBoxTexture = null

var _title_dragging: bool = false
var _drag_mouse_start: Vector2i = Vector2i.ZERO
var _drag_win_start: Vector2i = Vector2i.ZERO

var _root_frame: PanelContainer = null
var _pixel_font: FontVariation = null
var _updating_ui: bool = false

func _ready() -> void:
	title = "Cat Customizer"
	borderless = true
	always_on_top = true
	transient = false
	unfocusable = false
	size = Vector2i(636, 888)
	min_size = Vector2i(600, 720)
	visible = false

	_pixel_font = FontVariation.new()
	_pixel_font.base_font = PIXEL_FONT_BASE
	_pixel_font.variation_opentype = { "wght": 400 }

	close_requested.connect(_close_all)
	Game.appearance_changed.connect(_on_appearance_changed)

	_color_picker_window = Window.new()
	_color_picker_window.set_script(COZY_PICKER_SCRIPT)
	_color_picker_window.color_changed.connect(_on_picker_color_changed)
	add_child(_color_picker_window)

	_preview_material = ShaderMaterial.new()
	_preview_material.shader = CAT_SHADER
	_preview_material.set_shader_parameter("pattern_mask", PATTERN_MASK)
	_preview_material.set_shader_parameter("striped_mask", STRIPED_MASK)
	_preview_material.set_shader_parameter("flip_calico", true)

	_build_ui()
	_sync_ui_from_game()

func _make_pixel_box(
	fill: Color,
	border: Color,
	bevel: Color = Color(0, 0, 0, 0),
	highlight: Color = Color(0, 0, 0, 0),
	margin_lr: float = PAD_BTN_LR,
	margin_tb: float = PAD_BTN_TB,
	top_only_round: bool = false,
	scale_px: int = PX
) -> StyleBoxTexture:
	var sz := 9
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	for y in range(sz):
		for x in range(sz):
			var top_corner := (x == 0 and y == 0) or (x == sz - 1 and y == 0)
			var bot_corner := (x == 0 and y == sz - 1) or (x == sz - 1 and y == sz - 1)
			if top_corner or (not top_only_round and bot_corner):
				continue

			var is_border := (x == 0 or x == sz - 1 or y == 0 or y == sz - 1)
			# Stepped inner pixel corner
			if (x == 1 and y == 1) or (x == sz - 2 and y == 1):
				is_border = true
			if not top_only_round and ((x == 1 and y == sz - 2) or (x == sz - 2 and y == sz - 2)):
				is_border = true
			if top_only_round and y == sz - 1:
				is_border = false

			if is_border:
				img.set_pixel(x, y, border)
			elif highlight.a > 0.0 and y == 1 and x >= 2 and x <= sz - 3:
				img.set_pixel(x, y, highlight)
			elif bevel.a > 0.0 and y == sz - 2 and x >= 2 and x <= sz - 3:
				img.set_pixel(x, y, bevel)
			else:
				img.set_pixel(x, y, fill)

	var up_sz := sz * scale_px
	img.resize(up_sz, up_sz, Image.INTERPOLATE_NEAREST)
	var tex := ImageTexture.create_from_image(img)

	var sb := StyleBoxTexture.new()
	sb.texture = tex
	var slice := float(3 * scale_px)
	sb.texture_margin_left = slice
	sb.texture_margin_right = slice
	sb.texture_margin_top = slice
	sb.texture_margin_bottom = slice if not top_only_round else float(scale_px)
	sb.content_margin_left = margin_lr
	sb.content_margin_right = margin_lr
	sb.content_margin_top = margin_tb
	sb.content_margin_bottom = margin_tb
	return sb

func _make_pixel_icon(rows: Array, palette: Dictionary, scale_px: int = PX) -> ImageTexture:
	var h := rows.size()
	var w := String(rows[0]).length()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h):
		var line := String(rows[y])
		for x in range(w):
			var ch := line[x]
			if palette.has(ch):
				img.set_pixel(x, y, palette[ch])
	if scale_px > 1:
		img.resize(w * scale_px, h * scale_px, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

func _make_arch_cubby_tex(w_px: int = 38, h_px: int = 34) -> ImageTexture:
	var img := Image.create(w_px, h_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h_px):
		for x in range(w_px):
			# Stepped pixel-art arch matching assets/window.aseprite cubbies
			var cut := 0
			if y == 0:
				cut = 4
			elif y == 1:
				cut = 2
			elif y <= 3:
				cut = 1
			if x < cut or x >= w_px - cut:
				continue
			var col := COL_TAN
			if y == 0 or x == cut or x == w_px - cut - 1 or y == h_px - 1:
				col = COL_TAN_DARK
			elif y == 1 and (x < cut + 2 or x >= w_px - cut - 2):
				col = COL_TAN_DARK
			img.set_pixel(x, y, col)
	img.resize(w_px * PX, h_px * PX, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

func _make_shelf_tex(w_px: int = 150, h_px: int = 9) -> ImageTexture:
	var img := Image.create(w_px, h_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Top horizontal shelf plank
	for x in range(1, w_px - 1):
		img.set_pixel(x, 0, COL_WOOD)
		img.set_pixel(x, 1, COL_COCOA)
		img.set_pixel(x, 2, COL_COCOA_DARK)
	# Rounded plank ends
	img.set_pixel(0, 1, COL_COCOA)
	img.set_pixel(w_px - 1, 1, COL_COCOA)
	# Center vertical cat-tree post + stepped diagonal brackets
	var cx: int = int(w_px * 0.5)
	for y in range(2, h_px):
		for dx in range(-2, 2):
			var c := COL_WOOD if dx == -1 else (COL_COCOA_DARK if dx == 1 else COL_COCOA)
			img.set_pixel(cx + dx, y, c)
	for i in range(1, 5):
		var y := 2 + i
		var span := 5 - i
		if y < h_px:
			for s in range(span):
				img.set_pixel(cx - 3 - s, y, COL_COCOA)
				img.set_pixel(cx + 2 + s, y, COL_COCOA)
	# Side support posts
	for px in [8, w_px - 11]:
		for y in range(2, h_px):
			for dx in range(3):
				var c := COL_WOOD if dx == 0 else (COL_COCOA_DARK if dx == 2 else COL_COCOA)
				img.set_pixel(px + dx, y, c)
	img.resize(w_px * PX, h_px * PX, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

func _build_theme() -> Theme:
	var th := Theme.new()
	th.default_font = _pixel_font
	th.default_font_size = PIXEL_FONT_SIZE

	var btn_norm := _make_pixel_box(COL_BTN_NORMAL, COL_COCOA, COL_BEVEL, COL_CREAM_BRIGHT, PAD_BTN_LR, PAD_BTN_TB)
	var btn_hover := _make_pixel_box(COL_BTN_HOVER, COL_COCOA_DARK, COL_BEVEL, Color.WHITE, PAD_BTN_LR, PAD_BTN_TB)
	var btn_press := _make_pixel_box(COL_BTN_PRESS, COL_COCOA_DARK, Color(0, 0, 0, 0), Color(0, 0, 0, 0), PAD_BTN_LR, PAD_BTN_TB)
	var btn_focus := _make_pixel_box(Color(0, 0, 0, 0), _ACTIVE_BORDER, Color(0, 0, 0, 0), Color(0, 0, 0, 0), PAD_BTN_LR, PAD_BTN_TB)

	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hover)
	th.set_stylebox("pressed", "Button", btn_press)
	th.set_stylebox("focus", "Button", btn_focus)
	th.set_color("font_color", "Button", COL_COCOA_TEXT)
	th.set_color("font_hover_color", "Button", COL_COCOA_DARK)
	th.set_color("font_pressed_color", "Button", COL_COCOA_DARK)
	th.set_color("font_focus_color", "Button", COL_COCOA_DARK)
	th.set_constant("h_separation", "Button", GAP_INNER)

	th.set_stylebox("normal", "OptionButton", btn_norm)
	th.set_stylebox("hover", "OptionButton", btn_hover)
	th.set_stylebox("pressed", "OptionButton", btn_press)
	th.set_stylebox("focus", "OptionButton", btn_focus)
	th.set_color("font_color", "OptionButton", COL_COCOA_TEXT)
	th.set_color("font_hover_color", "OptionButton", COL_COCOA_DARK)
	th.set_color("font_pressed_color", "OptionButton", COL_COCOA_DARK)

	# PopupMenu styling for OptionButton dropdown
	var menu_panel := _make_pixel_box(COL_CREAM, COL_COCOA, COL_TAN_DARK, COL_CREAM_BRIGHT, float(GAP_INNER), float(GAP_INNER))
	var menu_hover := StyleBoxFlat.new()
	menu_hover.bg_color = COL_TAN
	th.set_stylebox("panel", "PopupMenu", menu_panel)
	th.set_stylebox("hover", "PopupMenu", menu_hover)
	th.set_color("font_color", "PopupMenu", COL_COCOA_TEXT)
	th.set_color("font_hover_color", "PopupMenu", COL_COCOA_DARK)

	# ColorPickerButton crisp 3px pixel border
	var cpb_norm := _make_pixel_box(COL_CREAM_SOFT, COL_COCOA, COL_TAN_DARK, COL_CREAM_BRIGHT, float(GAP_INNER), float(PAD_BTN_TB))
	var cpb_hover := _make_pixel_box(COL_BTN_HOVER, COL_COCOA_DARK, COL_TAN_DARK, Color.WHITE, float(GAP_INNER), float(PAD_BTN_TB))
	th.set_stylebox("normal", "ColorPickerButton", cpb_norm)
	th.set_stylebox("hover", "ColorPickerButton", cpb_hover)
	th.set_stylebox("pressed", "ColorPickerButton", cpb_hover)
	th.set_stylebox("focus", "ColorPickerButton", btn_focus)

	# Custom HSlider wooden track + blush fill + unified 3x pixel paw grabber
	var slider_bg := _make_pixel_box(COL_TAN, COL_COCOA, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 3.0, 6.0)
	var slider_fill := _make_pixel_box(COL_BLUSH, COL_COCOA, Color(0, 0, 0, 0), COL_BLUSH_SOFT, 3.0, 6.0)
	var paw_grabber := _make_pixel_icon([
		".#.#.#.",
		"#W###W#",
		".#.#.#.",
		".#####.",
		"#WWWWW#",
		"#WPPPW#",
		".#####.",
	], {
		"#": COL_COCOA_DARK,
		"W": COL_CREAM_BRIGHT,
		"P": COL_BLUSH,
	})
	var paw_grabber_hi := _make_pixel_icon([
		".#.#.#.",
		"#W###W#",
		".#.#.#.",
		".#####.",
		"#WWWWW#",
		"#WPPPW#",
		".#####.",
	], {
		"#": COL_COCOA_DARK,
		"W": Color.WHITE,
		"P": Color("#f57aa8"),
	})
	th.set_stylebox("slider", "HSlider", slider_bg)
	th.set_stylebox("grabber_area", "HSlider", slider_fill)
	th.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
	th.set_icon("grabber", "HSlider", paw_grabber)
	th.set_icon("grabber_highlight", "HSlider", paw_grabber_hi)
	th.set_icon("grabber_disabled", "HSlider", paw_grabber)

	# Cozy wooden VScrollBar (aligned to PX = 3)
	var sb_track := StyleBoxFlat.new()
	sb_track.bg_color = Color("#ebd0ad")
	sb_track.content_margin_left = float(PX * 2)
	sb_track.content_margin_right = float(PX * 2)
	var sb_grab := _make_pixel_box(COL_WOOD, COL_COCOA_DARK, Color(0, 0, 0, 0), Color("#b09270"), 3.0, 3.0)
	var sb_grab_hi := _make_pixel_box(Color("#a88b68"), COL_COCOA_DARK, Color(0, 0, 0, 0), Color("#c2a482"), 3.0, 3.0)
	th.set_stylebox("scroll", "VScrollBar", sb_track)
	th.set_stylebox("grabber", "VScrollBar", sb_grab)
	th.set_stylebox("grabber_highlight", "VScrollBar", sb_grab_hi)
	th.set_stylebox("grabber_pressed", "VScrollBar", sb_grab_hi)

	return th

func _build_ui() -> void:
	_preset_style_normal = _make_pixel_box(COL_BTN_NORMAL, COL_COCOA, COL_BEVEL, COL_CREAM_BRIGHT, PAD_BTN_LR, PAD_BTN_TB)
	_preset_style_hover = _make_pixel_box(COL_BTN_HOVER, COL_COCOA_DARK, COL_BEVEL, Color.WHITE, PAD_BTN_LR, PAD_BTN_TB)
	_preset_style_active = _make_pixel_box(COL_BTN_ACTIVE, _ACTIVE_BORDER, COL_BLUSH_SOFT, Color.WHITE, PAD_BTN_LR, PAD_BTN_TB)
	_preset_style_active_hover = _make_pixel_box(Color.WHITE, _ACTIVE_BORDER, COL_BLUSH_SOFT, Color.WHITE, PAD_BTN_LR, PAD_BTN_TB)

	var window_theme := _build_theme()

	# Outer 3px (PX) cocoa pixel border wrapping the entire borderless window
	_root_frame = PanelContainer.new()
	_root_frame.name = "RootFrame"
	_root_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root_frame.theme = window_theme
	var outer_style := StyleBoxFlat.new()
	outer_style.bg_color = COL_CREAM
	outer_style.border_color = COL_COCOA
	outer_style.border_width_left = PX
	outer_style.border_width_right = PX
	outer_style.border_width_top = PX
	outer_style.border_width_bottom = PX
	_root_frame.add_theme_stylebox_override("panel", outer_style)
	add_child(_root_frame)

	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 0)
	_root_frame.add_child(shell)

	# --- Custom Draggable Title Bar (matching assets/window.aseprite) ---
	var title_bar := PanelContainer.new()
	title_bar.custom_minimum_size = Vector2(0, 45)
	title_bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	var tb_style := StyleBoxFlat.new()
	tb_style.bg_color = COL_COCOA
	tb_style.content_margin_left = float(PAD_OUTER)
	tb_style.content_margin_right = float(PAD_OUTER)
	tb_style.content_margin_top = float(GAP_INNER)
	tb_style.content_margin_bottom = 0.0
	title_bar.add_theme_stylebox_override("panel", tb_style)
	title_bar.gui_input.connect(_on_title_bar_gui_input)
	shell.add_child(title_bar)

	var tb_row := HBoxContainer.new()
	tb_row.add_theme_constant_override("separation", PAD_CARD)
	tb_row.mouse_filter = Control.MOUSE_FILTER_PASS
	title_bar.add_child(tb_row)

	# Cute cream cat-face tab (inspired by top-left tab in window.aseprite)
	var cat_tab := PanelContainer.new()
	var tab_style := _make_pixel_box(COL_CREAM, COL_TAN, Color(0, 0, 0, 0), COL_CREAM_BRIGHT, float(GAP_INNER), float(GAP_INNER), true)
	cat_tab.add_theme_stylebox_override("panel", tab_style)
	cat_tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb_row.add_child(cat_tab)

	var cat_tab_icon := TextureRect.new()
	cat_tab_icon.texture = _make_pixel_icon([
		".#.....#.",
		"###...###",
		"#C#####C#",
		"#CCCCCCC#",
		"#C#CCC#C#",
		"##CC#CC##",
		".#CCCCC#.",
		"..#####..",
	], {
		"#": COL_COCOA,
		"C": COL_CREAM_BRIGHT,
	})
	cat_tab_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cat_tab_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	cat_tab_icon.custom_minimum_size = Vector2(9 * PX, 8 * PX)
	cat_tab_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cat_tab.add_child(cat_tab_icon)

	var title_lbl := Label.new()
	title_lbl.text = "Cat Customizer"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_lbl.add_theme_color_override("font_color", COL_CREAM)
	title_lbl.add_theme_color_override("font_shadow_color", COL_COCOA_DARK)
	title_lbl.add_theme_constant_override("shadow_offset_x", PX)
	title_lbl.add_theme_constant_override("shadow_offset_y", PX)
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb_row.add_child(title_lbl)

	# Chunky 3x pixel X close button (7x7 * 3 = 21x21)
	var close_btn := TextureButton.new()
	close_btn.custom_minimum_size = Vector2(7 * PX, 7 * PX)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	close_btn.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var x_rows := [
		"##...##",
		"###.###",
		".#####.",
		"..###..",
		".#####.",
		"###.###",
		"##...##",
	]
	close_btn.texture_normal = _make_pixel_icon(x_rows, {"#": COL_CREAM})
	close_btn.texture_hover = _make_pixel_icon(x_rows, {"#": COL_BLUSH_SOFT})
	close_btn.texture_pressed = _make_pixel_icon(x_rows, {"#": COL_BLUSH})
	close_btn.pressed.connect(_close_all)
	tb_row.add_child(close_btn)

	# Subtle warm shadow strip under title bar (exact PX height)
	var tb_trim := ColorRect.new()
	tb_trim.custom_minimum_size = Vector2(0, PX)
	tb_trim.color = COL_TAN
	shell.add_child(tb_trim)

	# --- Body Content (uniform outer padding on all 4 sides) ---
	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", PAD_OUTER)
	margin.add_theme_constant_override("margin_right", PAD_OUTER)
	margin.add_theme_constant_override("margin_top", PAD_OUTER)
	margin.add_theme_constant_override("margin_bottom", PAD_OUTER)
	shell.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", GAP_SECTION)
	margin.add_child(root)

	# --- Cozy Cat-Tree Shelf Dual Preview (unified 3x pixel scale) ---
	var preview_stage := VBoxContainer.new()
	preview_stage.add_theme_constant_override("separation", 0)
	root.add_child(preview_stage)

	var cubby_w := 38 * PX # 114
	var cubby_h := 34 * PX # 102
	var cubby_gap := 36
	var arch_tex := _make_arch_cubby_tex(38, 34)

	var cubbies_row := HBoxContainer.new()
	cubbies_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cubbies_row.add_theme_constant_override("separation", cubby_gap)
	preview_stage.add_child(cubbies_row)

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
	_idle_preview = _create_preview_rect(_idle_atlas)
	_idle_preview.position = Vector2(9, 6)
	idle_cubby.add_child(_idle_preview)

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
	_walk_preview = _create_preview_rect(_walk_atlas)
	_walk_preview.position = Vector2(9, 6)
	walk_cubby.add_child(_walk_preview)

	# Wooden cat-tree shelf plank + stepped brackets (150x9 * 3 = 450x27)
	var shelf_wrap := CenterContainer.new()
	preview_stage.add_child(shelf_wrap)
	var shelf_img := TextureRect.new()
	shelf_img.texture = _make_shelf_tex(150, 9)
	shelf_img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shelf_img.custom_minimum_size = Vector2(150 * PX, 9 * PX)
	shelf_img.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	shelf_wrap.add_child(shelf_img)

	# Idle / Walk captions dead-center under their respective cubbies
	var cap_row := HBoxContainer.new()
	cap_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cap_row.add_theme_constant_override("separation", cubby_gap)
	preview_stage.add_child(cap_row)
	for cap_txt in ["Idle", "Walk"]:
		var cl := Label.new()
		cl.text = cap_txt
		cl.custom_minimum_size = Vector2(cubby_w, 0)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.add_theme_color_override("font_color", COL_COCOA_MUTED)
		cap_row.add_child(cl)

	# --- Scrollable Form Container ---
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", GAP_SECTION)
	scroll.add_child(form)

	# --- Presets Card ---
	var presets_card := _make_section_card()
	form.add_child(presets_card)
	var presets_vbox := VBoxContainer.new()
	presets_vbox.add_theme_constant_override("separation", GAP_INNER)
	presets_card.add_child(presets_vbox)

	# Unified 7x7 * 3 = 21x21 golden star/sparkle icon
	var sparkle_icon := _make_pixel_icon([
		"...#...",
		"..#Y#..",
		".#YYY#.",
		"#YYYYY#",
		".#YYY#.",
		"..#Y#..",
		"...#...",
	], {
		"#": COL_COCOA,
		"Y": Color("#ffe082"),
	})
	presets_vbox.add_child(_make_section_header("Quick Presets", sparkle_icon))

	var presets_grid := GridContainer.new()
	presets_grid.columns = 4
	presets_grid.add_theme_constant_override("h_separation", GAP_INNER)
	presets_grid.add_theme_constant_override("v_separation", GAP_INNER)
	presets_vbox.add_child(presets_grid)

	_preset_buttons.clear()
	for preset in Game.PRESETS:
		var btn := Button.new()
		btn.text = String(preset["name"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.icon = _make_preset_swatch(preset)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var captured_preset := preset
		btn.pressed.connect(func() -> void:
			Game.apply_preset(captured_preset)
		)
		presets_grid.add_child(btn)
		_preset_buttons.append({"button": btn, "preset": preset})

	# --- Coat & Colors Card ---
	var colors_card := _make_section_card()
	form.add_child(colors_card)
	var colors_vbox := VBoxContainer.new()
	colors_vbox.add_theme_constant_override("separation", GAP_INNER)
	colors_card.add_child(colors_vbox)

	# Unified 7x7 * 3 = 21x21 heart icon
	var heart_icon := _make_pixel_icon([
		".##.##.",
		"#PP#PP#",
		"#PPPPP#",
		"#PPPPP#",
		".#PPP#.",
		"..#P#..",
		"...#...",
	], {
		"#": COL_COCOA,
		"P": COL_BLUSH,
	})
	colors_vbox.add_child(_make_section_header("Coat & Colors", heart_icon))

	var pat_row := HBoxContainer.new()
	pat_row.add_theme_constant_override("separation", GAP_INNER)
	colors_vbox.add_child(pat_row)
	pat_row.add_child(_make_field_label("Coat Pattern"))
	_pattern_option = OptionButton.new()
	_pattern_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pattern_option.custom_minimum_size = Vector2(0, CONTROL_ROW_H)
	_pattern_option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for pat_name in Game.PATTERN_NAMES:
		_pattern_option.add_item(pat_name)
	_pattern_option.item_selected.connect(_on_pattern_selected)
	pat_row.add_child(_pattern_option)

	var fur_bundle := _create_color_row("Fur Color")
	colors_vbox.add_child(fur_bundle[0])
	_fur_picker = fur_bundle[1]
	_fur_picker.color_changed.connect(func(c: Color) -> void:
		if _updating_ui:
			return
		Game.fur_color = c
		_commit_change()
	)

	var sec_bundle := _create_color_row("Pattern Color")
	_secondary_row = sec_bundle[0]
	colors_vbox.add_child(_secondary_row)
	_secondary_picker = sec_bundle[1]
	_secondary_picker.color_changed.connect(func(c: Color) -> void:
		if _updating_ui:
			return
		Game.secondary_color = c
		_commit_change()
	)

	var tert_bundle := _create_color_row("Accent Color")
	_tertiary_row = tert_bundle[0]
	colors_vbox.add_child(_tertiary_row)
	_tertiary_picker = tert_bundle[1]
	_tertiary_picker.color_changed.connect(func(c: Color) -> void:
		if _updating_ui:
			return
		Game.tertiary_color = c
		_commit_change()
	)

	var eye_bundle := _create_color_row("Eye Color")
	colors_vbox.add_child(eye_bundle[0])
	_eye_picker = eye_bundle[1]
	_eye_picker.color_changed.connect(func(c: Color) -> void:
		if _updating_ui:
			return
		Game.eye_color = c
		_commit_change()
	)

	var nose_bundle := _create_color_row("Nose Color")
	colors_vbox.add_child(nose_bundle[0])
	_nose_picker = nose_bundle[1]
	_nose_picker.color_changed.connect(func(c: Color) -> void:
		if _updating_ui:
			return
		Game.nose_color = c
		_commit_change()
	)

	# --- Cat Size Card ---
	var size_card := _make_section_card()
	form.add_child(size_card)
	var size_vbox := VBoxContainer.new()
	size_vbox.add_theme_constant_override("separation", GAP_INNER)
	size_card.add_child(size_vbox)

	var size_header_row := HBoxContainer.new()
	size_header_row.add_theme_constant_override("separation", GAP_INNER)
	size_vbox.add_child(size_header_row)

	# Unified 7x7 * 3 = 21x21 warm wooden pixel ruler icon
	var ruler_icon := _make_pixel_icon([
		".......",
		"#######",
		"#B#B#B#",
		"#BBBBB#",
		"#BBBBB#",
		"#######",
		".......",
	], {
		"#": COL_COCOA,
		"B": Color("#b88656"),
	})
	var size_title := _make_section_header("Cat Size", ruler_icon)
	size_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_header_row.add_child(size_title)

	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", _make_pixel_box(COL_CREAM_BRIGHT, COL_COCOA, Color(0, 0, 0, 0), Color(0, 0, 0, 0), PAD_BTN_LR, 3.0))
	size_header_row.add_child(badge)

	_size_value_label = Label.new()
	_size_value_label.add_theme_color_override("font_color", COL_COCOA_TEXT)
	badge.add_child(_size_value_label)

	_size_slider = HSlider.new()
	_size_slider.min_value = Game.MIN_SIZE_PERCENT
	_size_slider.max_value = Game.MAX_SIZE_PERCENT
	_size_slider.step = 0.005
	_size_slider.custom_minimum_size = Vector2(0, 7 * PX)
	_size_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_size_slider.value_changed.connect(_on_size_changed)
	size_vbox.add_child(_size_slider)

	# --- Cozy Tip ---
	var tip := Label.new()
	tip.text = "Right-click or double-click cat to open, drag to move!"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_color_override("font_color", COL_COCOA_MUTED)
	root.add_child(tip)

	# --- Footer Buttons ---
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", GAP_SECTION)
	root.add_child(footer)

	var reset_btn := Button.new()
	reset_btn.text = "Reset Default"
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	reset_btn.pressed.connect(func() -> void:
		Game.reset_to_defaults()
	)
	footer.add_child(reset_btn)

	var quit_btn := Button.new()
	quit_btn.text = "Quit Cat"
	quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	quit_btn.add_theme_stylebox_override("normal", _make_pixel_box(COL_ROSE, COL_COCOA, Color("#cc8a90"), Color("#fae0e2"), PAD_BTN_LR, PAD_BTN_TB))
	quit_btn.add_theme_stylebox_override("hover", _make_pixel_box(COL_ROSE_HOVER, COL_COCOA_DARK, Color("#cc8a90"), Color.WHITE, PAD_BTN_LR, PAD_BTN_TB))
	quit_btn.add_theme_stylebox_override("pressed", _make_pixel_box(COL_ROSE_PRESS, COL_COCOA_DARK, Color(0, 0, 0, 0), Color(0, 0, 0, 0), PAD_BTN_LR, PAD_BTN_TB))
	quit_btn.add_theme_color_override("font_color", Color("#5c3333"))
	quit_btn.add_theme_color_override("font_hover_color", Color("#472222"))
	quit_btn.pressed.connect(func() -> void:
		get_tree().quit()
	)
	footer.add_child(quit_btn)

func _make_preset_swatch(preset: Dictionary) -> ImageTexture:
	# 6x6 art-pixel swatch scaled by PX (3) = 18x18 with exact 3px cocoa border
	var img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
	img.fill(COL_COCOA)
	var base_col: Color = preset["fur_color"]
	var pat_col: Color = preset["secondary_color"]
	var acc_col: Color = preset["tertiary_color"]
	var pat_mode: int = int(preset["pattern_mode"])

	# Fill inner 4x4 inside 1-art-px cocoa frame
	img.fill_rect(Rect2i(1, 1, 4, 4), base_col)
	if pat_mode == 1: # Tuxedo: 2-tone split
		img.fill_rect(Rect2i(3, 1, 2, 4), pat_col)
	elif pat_mode == 2: # Tabby: 2 vertical stripe bands
		img.fill_rect(Rect2i(1, 1, 1, 4), pat_col)
		img.fill_rect(Rect2i(3, 1, 1, 4), pat_col)
	elif pat_mode == 3: # Calico: 3-color patches
		img.fill_rect(Rect2i(1, 1, 2, 2), pat_col)
		img.fill_rect(Rect2i(3, 3, 2, 2), acc_col)
	elif pat_mode == 4: # Siamese: cream base with dark corner points
		img.set_pixel(1, 1, pat_col)
		img.set_pixel(4, 1, pat_col)
		img.set_pixel(1, 4, pat_col)
		img.set_pixel(4, 4, pat_col)
	img.resize(6 * PX, 6 * PX, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

func _make_section_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_pixel_box(COL_CARD, COL_TAN_DARK, Color(0, 0, 0, 0), COL_CREAM_BRIGHT, float(PAD_CARD), float(PAD_CARD)))
	return card

func _make_section_header(text_val: String, icon_tex: Texture2D) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP_INNER)
	var ic := TextureRect.new()
	ic.texture = icon_tex
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)

	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_color_override("font_color", COL_COCOA_DARK)
	row.add_child(lbl)
	return row

func _create_preview_rect(tex: Texture2D) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.size = Vector2(32 * PX, 32 * PX)
	rect.custom_minimum_size = Vector2(32 * PX, 32 * PX)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.material = _preview_material
	return rect

func _make_field_label(text_val: String) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.custom_minimum_size = Vector2(162, 0)
	lbl.add_theme_color_override("font_color", COL_COCOA_TEXT)
	return lbl

func _create_color_row(label_text: String) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP_INNER)
	row.add_child(_make_field_label(label_text))

	var picker := CozyColorButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.custom_minimum_size = Vector2(0, CONTROL_ROW_H)
	picker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	picker.add_theme_stylebox_override("normal", _make_pixel_box(COL_CREAM_SOFT, COL_COCOA, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0.0, 0.0))
	picker.add_theme_stylebox_override("hover", _make_pixel_box(COL_BTN_HOVER, _ACTIVE_BORDER, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0.0, 0.0))
	picker.add_theme_stylebox_override("pressed", _make_pixel_box(COL_BTN_HOVER, _ACTIVE_BORDER, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0.0, 0.0))
	var cap_label := label_text
	picker.pressed.connect(func() -> void:
		_active_color_btn = picker
		if _color_picker_window != null and _color_picker_window.has_method("open_for"):
			_color_picker_window.open_for(cap_label, picker.color, self)
	)
	row.add_child(picker)

	return [row, picker]

func _on_picker_color_changed(col: Color) -> void:
	if _active_color_btn != null:
		_active_color_btn.color = col
		_active_color_btn.color_changed.emit(col)

func _close_all() -> void:
	if _color_picker_window != null and _color_picker_window.visible:
		_color_picker_window.hide()
	hide()

func _on_title_bar_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_title_dragging = true
				_drag_mouse_start = DisplayServer.mouse_get_position()
				_drag_win_start = position
			else:
				_title_dragging = false
	elif event is InputEventMouseMotion and _title_dragging:
		var delta_pos := DisplayServer.mouse_get_position() - _drag_mouse_start
		position = _drag_win_start + delta_pos

func _on_pattern_selected(index: int) -> void:
	if _updating_ui:
		return
	Game.pattern_mode = index
	_update_pattern_row_visibility()
	_commit_change()

func _on_size_changed(value: float) -> void:
	if _updating_ui:
		return
	Game.size_percentage = value
	_update_size_label()
	_commit_change()

func _commit_change() -> void:
	Game.save_settings()
	Game.appearance_changed.emit()

func _on_appearance_changed() -> void:
	_sync_ui_from_game()

func _sync_ui_from_game() -> void:
	_updating_ui = true
	if _pattern_option != null:
		_pattern_option.select(Game.pattern_mode)
	if _fur_picker != null:
		_fur_picker.color = Game.fur_color
	if _secondary_picker != null:
		_secondary_picker.color = Game.secondary_color
	if _tertiary_picker != null:
		_tertiary_picker.color = Game.tertiary_color
	if _eye_picker != null:
		_eye_picker.color = Game.eye_color
	if _nose_picker != null:
		_nose_picker.color = Game.nose_color
	if _size_slider != null:
		_size_slider.value = Game.size_percentage
	_update_pattern_row_visibility()
	_update_size_label()
	_update_preset_highlights()
	Game.apply_shader_params(_preview_material)
	_updating_ui = false

func _update_preset_highlights() -> void:
	for entry in _preset_buttons:
		var btn: Button = entry["button"]
		var p: Dictionary = entry["preset"]
		var matches: bool = (
			Game.pattern_mode == int(p["pattern_mode"])
			and Game.fur_color.is_equal_approx(p["fur_color"])
			and Game.secondary_color.is_equal_approx(p["secondary_color"])
			and Game.tertiary_color.is_equal_approx(p["tertiary_color"])
			and Game.eye_color.is_equal_approx(p["eye_color"])
			and Game.nose_color.is_equal_approx(p["nose_color"])
		)
		if matches:
			btn.add_theme_stylebox_override("normal", _preset_style_active)
			btn.add_theme_stylebox_override("hover", _preset_style_active_hover)
		else:
			btn.add_theme_stylebox_override("normal", _preset_style_normal)
			btn.add_theme_stylebox_override("hover", _preset_style_hover)

func _update_pattern_row_visibility() -> void:
	if _secondary_row != null:
		_secondary_row.visible = (Game.pattern_mode != 0)
	if _tertiary_row != null:
		_tertiary_row.visible = (Game.pattern_mode == 2 or Game.pattern_mode == 3)

func _update_size_label() -> void:
	if _size_value_label != null:
		var pct := int(round((Game.size_percentage / Game.DEFAULT_SIZE_PERCENT) * 100.0))
		_size_value_label.text = "%d%%" % pct

func _process(delta: float) -> void:
	if not visible:
		return

	# Walking cat preview animation
	if _walk_atlas != null:
		_walk_anim_accum += delta
		var walk_frame_time := 1.0 / WALK_FPS
		if _walk_anim_accum >= walk_frame_time:
			_walk_anim_accum -= walk_frame_time
			_walk_frame_idx = (_walk_frame_idx + 1) % WALK_FRAME_COUNT
			_walk_atlas.region = Rect2(_walk_frame_idx * 32, 32, 32, 32)

	# Cozy occasional idle blink/tail-wag preview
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

func open_window() -> void:
	_sync_ui_from_game()
	if DisplayServer.get_name() != "headless":
		var screen_idx := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(screen_idx)
		var center_pos := usable.position + (usable.size - size) / 2
		position = Vector2i(
			maxi(usable.position.x, center_pos.x),
			maxi(usable.position.y, center_pos.y)
		)
	show()
	grab_focus()
