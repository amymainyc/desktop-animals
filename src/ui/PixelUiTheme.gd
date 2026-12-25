extends RefCounted

const PIXEL_FONT_BASE: FontFile = preload("res://assets/fonts/PixelifySans.ttf")
const PIXEL_FONT_SIZE: int = 22 # ~3px stems matching the unified 3x pixel grid

# Unified pixel scale & consistent padding/spacing constants
const PX: int = 3
const PAD_OUTER: int = 12
const PAD_CARD: int = 9
const GAP_SECTION: int = 9
const GAP_INNER: int = 6
const PAD_BTN_LR: float = 9.0
const PAD_BTN_TB: float = 6.0
const CONTROL_ROW_H: int = 40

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
const COL_ACTIVE_BORDER := Color("#d6688f")

static func make_pixel_font() -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = PIXEL_FONT_BASE
	fv.variation_opentype = { "wght": 400 }
	return fv

static func make_pixel_box(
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

static func make_pixel_icon(rows: Array, palette: Dictionary, scale_px: int = PX) -> ImageTexture:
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

static func make_close_button(on_pressed: Callable) -> TextureButton:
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
	close_btn.texture_normal = make_pixel_icon(x_rows, {"#": COL_CREAM})
	close_btn.texture_hover = make_pixel_icon(x_rows, {"#": COL_BLUSH_SOFT})
	close_btn.texture_pressed = make_pixel_icon(x_rows, {"#": COL_BLUSH})
	close_btn.pressed.connect(on_pressed)
	return close_btn

static func make_rounded_window_style(fill: Color, border: Color) -> StyleBoxTexture:
	var sz := 13
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(sz):
		var dist_y := mini(y, sz - 1 - y)
		for x in range(sz):
			var dist_x := mini(x, sz - 1 - x)
			if dist_y == 0:
				if dist_x < 3:
					continue
				img.set_pixel(x, y, border)
			elif dist_y == 1:
				if dist_x == 0:
					continue
				img.set_pixel(x, y, border if dist_x <= 2 else fill)
			else:
				img.set_pixel(x, y, border if dist_x == 0 else fill)
	img.resize(sz * PX, sz * PX, Image.INTERPOLATE_NEAREST)
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(img)
	var slice := float(4 * PX)
	sb.texture_margin_left = slice
	sb.texture_margin_right = slice
	sb.texture_margin_top = slice
	sb.texture_margin_bottom = slice
	sb.content_margin_left = float(PX)
	sb.content_margin_right = float(PX)
	sb.content_margin_top = float(PX)
	sb.content_margin_bottom = float(PX)
	return sb

static func make_bottom_bar_style(fill: Color, top_border: Color) -> StyleBoxTexture:
	var sz := 13
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(sz):
		for x in range(sz):
			if y == 0:
				img.set_pixel(x, y, top_border)
			elif y == sz - 1:
				var dist_x := mini(x, sz - 1 - x)
				if dist_x < 2:
					continue
				img.set_pixel(x, y, fill)
			else:
				img.set_pixel(x, y, fill)
	img.resize(sz * PX, sz * PX, Image.INTERPOLATE_NEAREST)
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(img)
	var slice := float(3 * PX)
	sb.texture_margin_left = slice
	sb.texture_margin_right = slice
	sb.texture_margin_top = float(PX)
	sb.texture_margin_bottom = slice
	sb.content_margin_left = float(PAD_OUTER)
	sb.content_margin_right = float(PAD_OUTER)
	sb.content_margin_top = float(PAD_CARD)
	sb.content_margin_bottom = float(PAD_CARD)
	return sb

static func make_window_frame(ui_theme: Theme, frame_name: String) -> Dictionary:
	var frame := PanelContainer.new()
	frame.name = frame_name
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.theme = ui_theme
	frame.add_theme_stylebox_override("panel", make_rounded_window_style(COL_CREAM, COL_COCOA))

	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 0)
	frame.add_child(shell)

	return {"frame": frame, "shell": shell}

static func make_title_bar(
	title_text: String,
	left_control: Control,
	on_close: Callable,
	on_gui_input: Callable,
	bottom_margin: float = float(GAP_INNER)
) -> Dictionary:
	var bar := PanelContainer.new()
	bar.custom_minimum_size = Vector2(0, 13 * PX)
	bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	var tb_style := StyleBoxFlat.new()
	tb_style.bg_color = COL_COCOA
	tb_style.content_margin_left = float(PAD_OUTER)
	tb_style.content_margin_right = float(4 * PX)
	tb_style.content_margin_top = float(GAP_INNER)
	tb_style.content_margin_bottom = bottom_margin
	bar.add_theme_stylebox_override("panel", tb_style)
	bar.gui_input.connect(on_gui_input)

	var tb_row := HBoxContainer.new()
	tb_row.add_theme_constant_override("separation", PAD_CARD)
	tb_row.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.add_child(tb_row)

	if left_control != null:
		tb_row.add_child(left_control)

	var title_lbl := Label.new()
	title_lbl.text = title_text
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_lbl.add_theme_color_override("font_color", COL_CREAM)
	title_lbl.add_theme_color_override("font_shadow_color", COL_COCOA_DARK)
	title_lbl.add_theme_constant_override("shadow_offset_x", PX)
	title_lbl.add_theme_constant_override("shadow_offset_y", PX)
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb_row.add_child(title_lbl)

	tb_row.add_child(make_close_button(on_close))

	var trim := ColorRect.new()
	trim.custom_minimum_size = Vector2(0, PX)
	trim.color = COL_TAN

	return {"bar": bar, "trim": trim, "title_label": title_lbl}

static func make_body_root(shell: VBoxContainer) -> VBoxContainer:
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
	return root

static func make_section_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override(
		"panel",
		make_pixel_box(COL_CARD, COL_TAN_DARK, Color(0, 0, 0, 0), COL_CREAM_BRIGHT, float(PAD_CARD), float(PAD_CARD))
	)
	return card

static func make_section_header(text_val: String, icon_tex: Texture2D) -> HBoxContainer:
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

static func make_border_frame(fill: Color) -> PanelContainer:
	var frame := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = fill
	st.border_color = COL_COCOA
	st.border_width_left = PX
	st.border_width_right = PX
	st.border_width_top = PX
	st.border_width_bottom = PX
	frame.add_theme_stylebox_override("panel", st)
	return frame

static func build_theme(include_customizer_controls: bool = false) -> Theme:
	var th := Theme.new()
	th.default_font = make_pixel_font()
	th.default_font_size = PIXEL_FONT_SIZE

	var btn_norm := make_pixel_box(COL_BTN_NORMAL, COL_COCOA, COL_BEVEL, COL_CREAM_BRIGHT, PAD_BTN_LR, PAD_BTN_TB)
	var btn_hover := make_pixel_box(COL_BTN_HOVER, COL_COCOA_DARK, COL_BEVEL, Color.WHITE, PAD_BTN_LR, PAD_BTN_TB)
	var btn_press := make_pixel_box(COL_BTN_PRESS, COL_COCOA_DARK, Color(0, 0, 0, 0), Color(0, 0, 0, 0), PAD_BTN_LR, PAD_BTN_TB)
	var btn_focus := make_pixel_box(Color(0, 0, 0, 0), COL_ACTIVE_BORDER, Color(0, 0, 0, 0), Color(0, 0, 0, 0), PAD_BTN_LR, PAD_BTN_TB)

	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hover)
	th.set_stylebox("pressed", "Button", btn_press)
	th.set_stylebox("focus", "Button", btn_focus)
	th.set_color("font_color", "Button", COL_COCOA_TEXT)
	th.set_color("font_hover_color", "Button", COL_COCOA_DARK)
	th.set_color("font_pressed_color", "Button", COL_COCOA_DARK)
	th.set_color("font_focus_color", "Button", COL_COCOA_DARK)
	th.set_constant("h_separation", "Button", GAP_INNER)

	var le_norm := make_pixel_box(COL_CREAM_BRIGHT, COL_COCOA, Color(0, 0, 0, 0), Color(0, 0, 0, 0), PAD_BTN_LR, 4.0)
	var le_focus := make_pixel_box(Color.WHITE, COL_ACTIVE_BORDER, Color(0, 0, 0, 0), Color(0, 0, 0, 0), PAD_BTN_LR, 4.0)
	th.set_stylebox("normal", "LineEdit", le_norm)
	th.set_stylebox("focus", "LineEdit", le_focus)
	th.set_color("font_color", "LineEdit", COL_COCOA_TEXT)
	th.set_color("caret_color", "LineEdit", COL_COCOA_DARK)
	th.set_color("selection_color", "LineEdit", COL_BLUSH_SOFT)
	th.set_color("font_selected_color", "LineEdit", COL_COCOA_DARK)

	if include_customizer_controls:
		th.set_stylebox("normal", "OptionButton", btn_norm)
		th.set_stylebox("hover", "OptionButton", btn_hover)
		th.set_stylebox("pressed", "OptionButton", btn_press)
		th.set_stylebox("focus", "OptionButton", btn_focus)
		th.set_color("font_color", "OptionButton", COL_COCOA_TEXT)
		th.set_color("font_hover_color", "OptionButton", COL_COCOA_DARK)
		th.set_color("font_pressed_color", "OptionButton", COL_COCOA_DARK)

		var menu_panel := make_pixel_box(COL_CREAM, COL_COCOA, COL_TAN_DARK, COL_CREAM_BRIGHT, float(GAP_INNER), float(GAP_INNER))
		var menu_hover := StyleBoxFlat.new()
		menu_hover.bg_color = COL_TAN
		th.set_stylebox("panel", "PopupMenu", menu_panel)
		th.set_stylebox("hover", "PopupMenu", menu_hover)
		th.set_color("font_color", "PopupMenu", COL_COCOA_TEXT)
		th.set_color("font_hover_color", "PopupMenu", COL_COCOA_DARK)

		var cpb_norm := make_pixel_box(COL_CREAM_SOFT, COL_COCOA, COL_TAN_DARK, COL_CREAM_BRIGHT, float(GAP_INNER), float(PAD_BTN_TB))
		var cpb_hover := make_pixel_box(COL_BTN_HOVER, COL_COCOA_DARK, COL_TAN_DARK, Color.WHITE, float(GAP_INNER), float(PAD_BTN_TB))
		th.set_stylebox("normal", "ColorPickerButton", cpb_norm)
		th.set_stylebox("hover", "ColorPickerButton", cpb_hover)
		th.set_stylebox("pressed", "ColorPickerButton", cpb_hover)
		th.set_stylebox("focus", "ColorPickerButton", btn_focus)

		var slider_bg := make_pixel_box(COL_TAN, COL_COCOA, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 3.0, 6.0)
		var slider_fill := make_pixel_box(COL_BLUSH, COL_COCOA, Color(0, 0, 0, 0), COL_BLUSH_SOFT, 3.0, 6.0)
		var paw_rows := [
			".#.#.#.",
			"#W###W#",
			".#.#.#.",
			".#####.",
			"#WWWWW#",
			"#WPPPW#",
			".#####.",
		]
		var paw_grabber := make_pixel_icon(paw_rows, {
			"#": COL_COCOA_DARK,
			"W": COL_CREAM_BRIGHT,
			"P": COL_BLUSH,
		})
		var paw_grabber_hi := make_pixel_icon(paw_rows, {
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

		var sb_track := StyleBoxFlat.new()
		sb_track.bg_color = Color("#ebd0ad")
		sb_track.content_margin_left = float(PX * 2)
		sb_track.content_margin_right = float(PX * 2)
		var sb_grab := make_pixel_box(COL_WOOD, COL_COCOA_DARK, Color(0, 0, 0, 0), Color("#b09270"), 3.0, 3.0)
		var sb_grab_hi := make_pixel_box(Color("#a88b68"), COL_COCOA_DARK, Color(0, 0, 0, 0), Color("#c2a482"), 3.0, 3.0)
		th.set_stylebox("scroll", "VScrollBar", sb_track)
		th.set_stylebox("grabber", "VScrollBar", sb_grab)
		th.set_stylebox("grabber_highlight", "VScrollBar", sb_grab_hi)
		th.set_stylebox("grabber_pressed", "VScrollBar", sb_grab_hi)

	return th

static func make_preset_swatch(preset: Dictionary) -> ImageTexture:
	# 6x6 art-pixel swatch scaled by PX (3) = 18x18 with exact 3px cocoa border
	var img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
	img.fill(COL_COCOA)
	var base_col: Color = preset["fur_color"]
	var pat_col: Color = preset["secondary_color"]
	var acc_col: Color = preset["tertiary_color"]
	var pat_mode: int = int(preset["pattern_mode"])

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

static func make_arch_cubby_tex(w_px: int = 38, h_px: int = 34) -> ImageTexture:
	var img := Image.create(w_px, h_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h_px):
		for x in range(w_px):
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

static func make_shelf_tex(w_px: int = 150, h_px: int = 9) -> ImageTexture:
	var img := Image.create(w_px, h_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in range(1, w_px - 1):
		img.set_pixel(x, 0, COL_WOOD)
		img.set_pixel(x, 1, COL_COCOA)
		img.set_pixel(x, 2, COL_COCOA_DARK)
	img.set_pixel(0, 1, COL_COCOA)
	img.set_pixel(w_px - 1, 1, COL_COCOA)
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
	for px in [8, w_px - 11]:
		for y in range(2, h_px):
			for dx in range(3):
				var c := COL_WOOD if dx == 0 else (COL_COCOA_DARK if dx == 2 else COL_COCOA)
				img.set_pixel(px + dx, y, c)
	img.resize(w_px * PX, h_px * PX, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

static func make_tab_style(is_active: bool, is_hover: bool = false) -> StyleBoxTexture:
	var fill := COL_CREAM if is_active else (COL_TAN if is_hover else COL_TAN_DARK)
	var bevel_r := COL_TAN if is_active else COL_COCOA_DARK
	var sz := 13
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(sz):
		var cut := 0
		if y == 0:
			cut = 3
		elif y == 1:
			cut = 1
		for x in range(cut, sz - cut):
			if x == sz - cut - 1 and y >= 2:
				img.set_pixel(x, y, bevel_r)
			elif y == 0 and x >= sz - cut - 2:
				img.set_pixel(x, y, bevel_r)
			elif y == 1 and x >= sz - cut - 1:
				img.set_pixel(x, y, bevel_r)
			else:
				img.set_pixel(x, y, fill)
	img.resize(sz * PX, sz * PX, Image.INTERPOLATE_NEAREST)
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(img)
	var slice := float(4 * PX)
	sb.texture_margin_left = slice
	sb.texture_margin_right = slice
	sb.texture_margin_top = slice
	sb.texture_margin_bottom = float(PX)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb

static func make_cat_tab_icon(stroke_col: Color = COL_COCOA) -> ImageTexture:
	# Exact 11x7 cat face from assets/window.aseprite Layer 4 (x=4..14, y=5..11)
	return make_pixel_icon([
		".##.....##.",
		".#.#####.#.",
		".#.......#.",
		"##.#...#.##",
		".#...#...#.",
		"##.......##",
		"..#######..",
	], {
		"#": stroke_col,
	})

static func make_customize_tab_icon() -> ImageTexture:
	return make_pixel_icon([
		"..#####..",
		".#CCCCP#.",
		"#C#CC#PP#",
		"#CCCCCC#.",
		"#C#CCC#..",
		"#C#C#C#..",
		".#CCC#...",
		"..###....",
	], {
		"#": COL_COCOA,
		"C": COL_CREAM_BRIGHT,
		"P": COL_BLUSH,
	})

static func make_cubby_arch_outline_tex(border_col: Color, w_px: int = 34, h_px: int = 31) -> ImageTexture:
	var img := Image.create(w_px, h_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h_px):
		var cut := 0
		if y == 0:
			cut = 4
		elif y == 1:
			cut = 2
		elif y <= 3:
			cut = 1
		var prev_cut := 0
		if y - 1 == 0:
			prev_cut = 4
		elif y - 1 == 1:
			prev_cut = 2
		elif y - 1 <= 3 and y - 1 >= 0:
			prev_cut = 1
		for x in range(cut, w_px - cut):
			var on_edge := (
				y == 0
				or y == h_px - 1
				or x == cut
				or x == w_px - cut - 1
				or (y > 0 and (x < prev_cut or x >= w_px - prev_cut))
			)
			if on_edge:
				img.set_pixel(x, y, border_col)
	img.resize(w_px * PX, h_px * PX, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

static func make_plus_icon(col: Color) -> ImageTexture:
	return make_pixel_icon([
		"...###...",
		"...###...",
		"...###...",
		"#########",
		"#########",
		"#########",
		"...###...",
		"...###...",
		"...###...",
	], {
		"#": col,
	})
