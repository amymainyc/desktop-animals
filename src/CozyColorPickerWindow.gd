extends Window

signal color_changed(color: Color)

const PIXEL_FONT_BASE: FontFile = preload("res://assets/fonts/PixelifySans.ttf")
const PIXEL_FONT_SIZE: int = 22

# Exact same unified 3x pixel scale & spacing constants as CustomizerWindow
const PX: int = 3
const PAD_OUTER: int = 12
const PAD_CARD: int = 9
const GAP_SECTION: int = 9
const GAP_INNER: int = 6
const PAD_BTN_LR: float = 9.0
const PAD_BTN_TB: float = 6.0

# Exact same warm wood & cream cat-cafe palette
const COL_CREAM := Color("#fadfbf")
const COL_CREAM_BRIGHT := Color("#fff2de")
const COL_CARD := Color("#f2d0a7")
const COL_TAN := Color("#d6a975")
const COL_TAN_DARK := Color("#c0905e")
const COL_COCOA := Color("#755c40")
const COL_COCOA_DARK := Color("#5a422b")
const COL_COCOA_TEXT := Color("#5c432c")
const COL_BLUSH := Color("#f29cb8")
const COL_BLUSH_SOFT := Color("#fccbfb")
const COL_BTN_NORMAL := Color("#f7dfc2")
const COL_BTN_HOVER := Color("#fff0db")
const COL_BTN_PRESS := Color("#e4bc8e")
const COL_BEVEL := Color("#cfa170")
const _ACTIVE_BORDER := Color("#d6688f")

const QUICK_SWATCHES: Array[String] = [
	"#ffffff", "#f5ead6", "#ffd39b", "#f4a259",
	"#c8662a", "#8d644b", "#4a3428", "#34343c",
	"#d1d5db", "#9ca3af", "#5b6270", "#5ec4ff",
	"#7ed957", "#f5d742", "#ffa6ec", "#ffd6e7",
]

const SV_SHADER_CODE := """
shader_type canvas_item;
uniform float hue : hint_range(0.0, 1.0) = 0.0;
vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}
void fragment() {
	COLOR = vec4(hsv2rgb(vec3(hue, UV.x, 1.0 - UV.y)), 1.0);
}
"""

const HUE_SHADER_CODE := """
shader_type canvas_item;
vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}
void fragment() {
	COLOR = vec4(hsv2rgb(vec3(UV.x, 1.0, 1.0)), 1.0);
}
"""

var _h: float = 0.0
var _s: float = 0.0
var _v: float = 1.0

var _root_frame: PanelContainer = null
var _title_label: Label = null
var _preview_rect: ColorRect = null
var _hex_edit: LineEdit = null
var _sv_rect: ColorRect = null
var _sv_mat: ShaderMaterial = null
var _sv_cursor: Control = null
var _hue_rect: ColorRect = null
var _hue_cursor: Control = null

var _dragging_sv: bool = false
var _dragging_hue: bool = false
var _title_dragging: bool = false
var _drag_mouse_start: Vector2i = Vector2i.ZERO
var _drag_win_start: Vector2i = Vector2i.ZERO
var _updating_hex: bool = false

func _ready() -> void:
	title = "Pick Color"
	borderless = true
	always_on_top = true
	transient = false
	unfocusable = false
	size = Vector2i(384, 504)
	min_size = Vector2i(360, 480)
	visible = false

	close_requested.connect(hide)
	_build_ui()
	_refresh_visuals()

func _make_pixel_box(
	fill: Color,
	border: Color,
	bevel: Color = Color(0, 0, 0, 0),
	highlight: Color = Color(0, 0, 0, 0),
	margin_lr: float = PAD_BTN_LR,
	margin_tb: float = PAD_BTN_TB
) -> StyleBoxTexture:
	var sz := 9
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(sz):
		for x in range(sz):
			var is_outer_corner := (x == 0 or x == sz - 1) and (y == 0 or y == sz - 1)
			if is_outer_corner:
				continue
			var is_border := (x == 0 or x == sz - 1 or y == 0 or y == sz - 1)
			if (x == 1 or x == sz - 2) and (y == 1 or y == sz - 2):
				is_border = true
			if is_border:
				img.set_pixel(x, y, border)
			elif highlight.a > 0.0 and y == 1 and x >= 2 and x <= sz - 3:
				img.set_pixel(x, y, highlight)
			elif bevel.a > 0.0 and y == sz - 2 and x >= 2 and x <= sz - 3:
				img.set_pixel(x, y, bevel)
			else:
				img.set_pixel(x, y, fill)
	img.resize(sz * PX, sz * PX, Image.INTERPOLATE_NEAREST)
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(img)
	var slice := float(3 * PX)
	sb.texture_margin_left = slice
	sb.texture_margin_right = slice
	sb.texture_margin_top = slice
	sb.texture_margin_bottom = slice
	sb.content_margin_left = margin_lr
	sb.content_margin_right = margin_lr
	sb.content_margin_top = margin_tb
	sb.content_margin_bottom = margin_tb
	return sb

func _make_pixel_icon(rows: Array, palette: Dictionary) -> ImageTexture:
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
	img.resize(w * PX, h * PX, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

func _build_theme() -> Theme:
	var fv := FontVariation.new()
	fv.base_font = PIXEL_FONT_BASE
	fv.variation_opentype = { "wght": 400 }

	var th := Theme.new()
	th.default_font = fv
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

	var le_norm := _make_pixel_box(COL_CREAM_BRIGHT, COL_COCOA, Color(0, 0, 0, 0), Color(0, 0, 0, 0), PAD_BTN_LR, 4.0)
	var le_focus := _make_pixel_box(Color.WHITE, _ACTIVE_BORDER, Color(0, 0, 0, 0), Color(0, 0, 0, 0), PAD_BTN_LR, 4.0)
	th.set_stylebox("normal", "LineEdit", le_norm)
	th.set_stylebox("focus", "LineEdit", le_focus)
	th.set_color("font_color", "LineEdit", COL_COCOA_TEXT)
	th.set_color("caret_color", "LineEdit", COL_COCOA_DARK)
	th.set_color("selection_color", "LineEdit", COL_BLUSH_SOFT)
	th.set_color("font_selected_color", "LineEdit", COL_COCOA_DARK)
	return th

func _make_section_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_pixel_box(COL_CARD, COL_TAN_DARK, Color(0, 0, 0, 0), COL_CREAM_BRIGHT, float(PAD_CARD), float(PAD_CARD)))
	return card

func _make_border_frame(fill: Color) -> PanelContainer:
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

func _build_ui() -> void:
	_root_frame = PanelContainer.new()
	_root_frame.name = "PickerRootFrame"
	_root_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root_frame.theme = _build_theme()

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

	# --- Draggable Cocoa Title Bar ---
	var title_bar := PanelContainer.new()
	title_bar.custom_minimum_size = Vector2(0, 45)
	title_bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	var tb_style := StyleBoxFlat.new()
	tb_style.bg_color = COL_COCOA
	tb_style.content_margin_left = float(PAD_OUTER)
	tb_style.content_margin_right = float(PAD_OUTER)
	tb_style.content_margin_top = float(GAP_INNER)
	tb_style.content_margin_bottom = float(GAP_INNER)
	title_bar.add_theme_stylebox_override("panel", tb_style)
	title_bar.gui_input.connect(_on_title_bar_gui_input)
	shell.add_child(title_bar)

	var tb_row := HBoxContainer.new()
	tb_row.add_theme_constant_override("separation", PAD_CARD)
	tb_row.mouse_filter = Control.MOUSE_FILTER_PASS
	title_bar.add_child(tb_row)

	# Cute 7x7 * 3 pixel paint-droplet icon
	var drop_icon := TextureRect.new()
	drop_icon.texture = _make_pixel_icon([
		"...#...",
		"..#P#..",
		".#PPP#.",
		"#PWWPP#",
		"#PPPPB#",
		".#BBB#.",
		"..###..",
	], {
		"#": COL_CREAM,
		"P": COL_BLUSH,
		"W": COL_CREAM_BRIGHT,
		"B": Color("#89dbff"),
	})
	drop_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drop_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	drop_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	drop_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb_row.add_child(drop_icon)

	_title_label = Label.new()
	_title_label.text = "Pick Color"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title_label.add_theme_color_override("font_color", COL_CREAM)
	_title_label.add_theme_color_override("font_shadow_color", COL_COCOA_DARK)
	_title_label.add_theme_constant_override("shadow_offset_x", PX)
	_title_label.add_theme_constant_override("shadow_offset_y", PX)
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb_row.add_child(_title_label)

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
	close_btn.pressed.connect(hide)
	tb_row.add_child(close_btn)

	var tb_trim := ColorRect.new()
	tb_trim.custom_minimum_size = Vector2(0, PX)
	tb_trim.color = COL_TAN
	shell.add_child(tb_trim)

	# --- Body ---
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

	# --- Card 1: Live Preview + Hex Input ---
	var top_card := _make_section_card()
	root.add_child(top_card)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", GAP_INNER)
	top_card.add_child(top_row)

	var prev_frame := _make_border_frame(COL_COCOA)
	prev_frame.custom_minimum_size = Vector2(54, 38)
	top_row.add_child(prev_frame)
	_preview_rect = ColorRect.new()
	_preview_rect.color = Color.WHITE
	prev_frame.add_child(_preview_rect)

	_hex_edit = LineEdit.new()
	_hex_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hex_edit.max_length = 7
	_hex_edit.placeholder_text = "#FFFFFF"
	_hex_edit.text_submitted.connect(_on_hex_submitted)
	_hex_edit.focus_exited.connect(func() -> void: _on_hex_submitted(_hex_edit.text))
	top_row.add_child(_hex_edit)

	# --- Card 2: SV Gradient Square + Hue Bar ---
	var pick_card := _make_section_card()
	pick_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(pick_card)
	var pick_vbox := VBoxContainer.new()
	pick_vbox.add_theme_constant_override("separation", GAP_SECTION)
	pick_card.add_child(pick_vbox)

	var sv_frame := _make_border_frame(COL_COCOA)
	sv_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv_frame.custom_minimum_size = Vector2(0, 168)
	pick_vbox.add_child(sv_frame)

	var sv_shader := Shader.new()
	sv_shader.code = SV_SHADER_CODE
	_sv_mat = ShaderMaterial.new()
	_sv_mat.shader = sv_shader

	_sv_rect = ColorRect.new()
	_sv_rect.material = _sv_mat
	_sv_rect.color = Color.WHITE
	_sv_rect.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_sv_rect.gui_input.connect(_on_sv_gui_input)
	sv_frame.add_child(_sv_rect)

	_sv_cursor = Control.new()
	_sv_cursor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sv_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sv_cursor.draw.connect(_draw_sv_cursor)
	_sv_rect.add_child(_sv_cursor)

	var hue_frame := _make_border_frame(COL_COCOA)
	hue_frame.custom_minimum_size = Vector2(0, 26)
	pick_vbox.add_child(hue_frame)

	var hue_shader := Shader.new()
	hue_shader.code = HUE_SHADER_CODE
	var hue_mat := ShaderMaterial.new()
	hue_mat.shader = hue_shader

	_hue_rect = ColorRect.new()
	_hue_rect.material = hue_mat
	_hue_rect.color = Color.WHITE
	_hue_rect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_hue_rect.gui_input.connect(_on_hue_gui_input)
	hue_frame.add_child(_hue_rect)

	_hue_cursor = Control.new()
	_hue_cursor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hue_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hue_cursor.draw.connect(_draw_hue_cursor)
	_hue_rect.add_child(_hue_cursor)

	# --- Card 3: Quick Swatches (8x2) ---
	var swatch_card := _make_section_card()
	root.add_child(swatch_card)
	var swatch_grid := GridContainer.new()
	swatch_grid.columns = 8
	swatch_grid.add_theme_constant_override("h_separation", GAP_INNER)
	swatch_grid.add_theme_constant_override("v_separation", GAP_INNER)
	swatch_card.add_child(swatch_grid)

	for hex_str in QUICK_SWATCHES:
		var sw_col := Color(hex_str)
		var sw_btn := Button.new()
		sw_btn.custom_minimum_size = Vector2(30, 24)
		sw_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sw_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sn := StyleBoxFlat.new()
		sn.bg_color = sw_col
		sn.border_color = COL_COCOA
		sn.border_width_left = PX
		sn.border_width_right = PX
		sn.border_width_top = PX
		sn.border_width_bottom = PX
		var sh := sn.duplicate() as StyleBoxFlat
		sh.border_color = _ACTIVE_BORDER
		sw_btn.add_theme_stylebox_override("normal", sn)
		sw_btn.add_theme_stylebox_override("hover", sh)
		sw_btn.add_theme_stylebox_override("pressed", sh)
		var cap_col := sw_col
		sw_btn.pressed.connect(func() -> void:
			set_color(cap_col, true)
		)
		swatch_grid.add_child(sw_btn)

	# --- Footer ---
	var done_btn := Button.new()
	done_btn.text = "Done"
	done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	done_btn.pressed.connect(hide)
	root.add_child(done_btn)

func _draw_sv_cursor() -> void:
	if _sv_cursor == null:
		return
	var sz := _sv_cursor.size
	var cx := roundf(_s * sz.x)
	var cy := roundf((1.0 - _v) * sz.y)
	var r := float(PX * 2)
	_sv_cursor.draw_rect(Rect2(cx - r, cy - r, r * 2.0, r * 2.0), COL_COCOA_DARK, false, float(PX))
	_sv_cursor.draw_rect(Rect2(cx - r + PX * 0.5, cy - r + PX * 0.5, r * 2.0 - PX, r * 2.0 - PX), Color.WHITE, false, 2.0)

func _draw_hue_cursor() -> void:
	if _hue_cursor == null:
		return
	var sz := _hue_cursor.size
	var cx := clampf(roundf(_h * sz.x), float(PX), maxf(float(PX), sz.x - float(PX)))
	_hue_cursor.draw_rect(Rect2(cx - PX, 0.0, float(PX * 2), sz.y), Color.WHITE, false, float(PX))
	_hue_cursor.draw_rect(Rect2(cx - PX - 1.5, 0.0, float(PX * 2) + 3.0, sz.y), COL_COCOA_DARK, false, 1.5)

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
		position = _drag_win_start + (DisplayServer.mouse_get_position() - _drag_mouse_start)

func _on_sv_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging_sv = mb.pressed
			if mb.pressed:
				_pick_sv_at(mb.position)
	elif event is InputEventMouseMotion and _dragging_sv:
		_pick_sv_at((event as InputEventMouseMotion).position)

func _pick_sv_at(pos: Vector2) -> void:
	var sz := _sv_rect.size
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	_s = clampf(pos.x / sz.x, 0.0, 1.0)
	_v = clampf(1.0 - pos.y / sz.y, 0.0, 1.0)
	_refresh_visuals()
	color_changed.emit(get_color())

func _on_hue_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging_hue = mb.pressed
			if mb.pressed:
				_pick_hue_at(mb.position)
	elif event is InputEventMouseMotion and _dragging_hue:
		_pick_hue_at((event as InputEventMouseMotion).position)

func _pick_hue_at(pos: Vector2) -> void:
	var sz := _hue_rect.size
	if sz.x <= 0.0:
		return
	_h = clampf(pos.x / sz.x, 0.0, 1.0)
	_refresh_visuals()
	color_changed.emit(get_color())

func _on_hex_submitted(text_val: String) -> void:
	if _updating_hex:
		return
	var cleaned := text_val.strip_edges()
	if not cleaned.begins_with("#"):
		cleaned = "#" + cleaned
	if Color.html_is_valid(cleaned):
		set_color(Color.html(cleaned), true)
	else:
		_refresh_visuals()

func get_color() -> Color:
	return Color.from_hsv(_h, _s, _v, 1.0)

func set_color(col: Color, notify: bool = false) -> void:
	if col.s > 0.001:
		_h = col.h
	_s = clampf(col.s, 0.0, 1.0)
	_v = clampf(col.v, 0.0, 1.0)
	_refresh_visuals()
	if notify:
		color_changed.emit(get_color())

func _refresh_visuals() -> void:
	var col := get_color()
	if _sv_mat != null:
		_sv_mat.set_shader_parameter("hue", _h)
	if _preview_rect != null:
		_preview_rect.color = col
	if _hex_edit != null and not _hex_edit.has_focus():
		_updating_hex = true
		_hex_edit.text = "#" + col.to_html(false).to_upper()
		_updating_hex = false
	if _sv_cursor != null:
		_sv_cursor.queue_redraw()
	if _hue_cursor != null:
		_hue_cursor.queue_redraw()

func open_for(picker_title: String, initial_color: Color, anchor_win: Window) -> void:
	title = picker_title
	if _title_label != null:
		_title_label.text = picker_title
	set_color(initial_color, false)

	if not visible and anchor_win != null and DisplayServer.get_name() != "headless":
		var screen_idx := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(screen_idx)
		var gap := 12
		var target_x := anchor_win.position.x + anchor_win.size.x + gap
		if target_x + size.x > usable.end.x:
			target_x = anchor_win.position.x - size.x - gap
		target_x = clampi(target_x, usable.position.x, maxi(usable.position.x, usable.end.x - size.x))
		var target_y := clampi(anchor_win.position.y + 48, usable.position.y, maxi(usable.position.y, usable.end.y - size.y))
		position = Vector2i(target_x, target_y)

	show()
	grab_focus()
