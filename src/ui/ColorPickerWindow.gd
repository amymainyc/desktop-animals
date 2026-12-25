extends Window

signal color_changed(color: Color)

const UiTheme = preload("res://src/ui/PixelUiTheme.gd")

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
	transparent = true
	transparent_bg = true
	always_on_top = true
	transient = false
	unfocusable = false
	size = Vector2i(384, 504)
	min_size = Vector2i(360, 480)
	visible = false

	close_requested.connect(hide)
	_build_ui()
	_refresh_visuals()

func _build_ui() -> void:
	var frame_bundle := UiTheme.make_window_frame(UiTheme.build_theme(false), "PickerRootFrame")
	_root_frame = frame_bundle["frame"]
	add_child(_root_frame)
	var shell: VBoxContainer = frame_bundle["shell"]

	# Cute 7x7 * 3 pixel paint-droplet icon
	var drop_icon := TextureRect.new()
	drop_icon.texture = UiTheme.make_pixel_icon([
		"...#...",
		"..#P#..",
		".#PPP#.",
		"#PWWPP#",
		"#PPPPB#",
		".#BBB#.",
		"..###..",
	], {
		"#": UiTheme.COL_CREAM,
		"P": UiTheme.COL_BLUSH,
		"W": UiTheme.COL_CREAM_BRIGHT,
		"B": Color("#89dbff"),
	})
	drop_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drop_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	drop_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	drop_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var tb := UiTheme.make_title_bar("Pick Color", drop_icon, hide, _on_title_bar_gui_input)
	_title_label = tb["title_label"]
	shell.add_child(tb["bar"])
	shell.add_child(tb["trim"])

	var root := UiTheme.make_body_root(shell)

	# --- Card 1: Live Preview + Hex Input ---
	var top_card := UiTheme.make_section_card()
	root.add_child(top_card)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", UiTheme.GAP_INNER)
	top_card.add_child(top_row)

	var prev_frame := UiTheme.make_border_frame(UiTheme.COL_COCOA)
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
	var pick_card := UiTheme.make_section_card()
	pick_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(pick_card)
	var pick_vbox := VBoxContainer.new()
	pick_vbox.add_theme_constant_override("separation", UiTheme.GAP_SECTION)
	pick_card.add_child(pick_vbox)

	var sv_frame := UiTheme.make_border_frame(UiTheme.COL_COCOA)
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

	var hue_frame := UiTheme.make_border_frame(UiTheme.COL_COCOA)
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
	var swatch_card := UiTheme.make_section_card()
	root.add_child(swatch_card)
	var swatch_grid := GridContainer.new()
	swatch_grid.columns = 8
	swatch_grid.add_theme_constant_override("h_separation", UiTheme.GAP_INNER)
	swatch_grid.add_theme_constant_override("v_separation", UiTheme.GAP_INNER)
	swatch_card.add_child(swatch_grid)

	var px := UiTheme.PX
	for hex_str in QUICK_SWATCHES:
		var sw_col := Color(hex_str)
		var sw_btn := Button.new()
		sw_btn.custom_minimum_size = Vector2(30, 24)
		sw_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sw_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sn := StyleBoxFlat.new()
		sn.bg_color = sw_col
		sn.border_color = UiTheme.COL_COCOA
		sn.border_width_left = px
		sn.border_width_right = px
		sn.border_width_top = px
		sn.border_width_bottom = px
		var sh := sn.duplicate() as StyleBoxFlat
		sh.border_color = UiTheme.COL_ACTIVE_BORDER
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
	var px := float(UiTheme.PX)
	var sz := _sv_cursor.size
	var cx := roundf(_s * sz.x)
	var cy := roundf((1.0 - _v) * sz.y)
	var r := px * 2.0
	_sv_cursor.draw_rect(Rect2(cx - r, cy - r, r * 2.0, r * 2.0), UiTheme.COL_COCOA_DARK, false, px)
	_sv_cursor.draw_rect(Rect2(cx - r + px * 0.5, cy - r + px * 0.5, r * 2.0 - px, r * 2.0 - px), Color.WHITE, false, 2.0)

func _draw_hue_cursor() -> void:
	if _hue_cursor == null:
		return
	var px := float(UiTheme.PX)
	var sz := _hue_cursor.size
	var cx := clampf(roundf(_h * sz.x), px, maxf(px, sz.x - px))
	_hue_cursor.draw_rect(Rect2(cx - px, 0.0, px * 2.0, sz.y), Color.WHITE, false, px)
	_hue_cursor.draw_rect(Rect2(cx - px - 1.5, 0.0, px * 2.0 + 3.0, sz.y), UiTheme.COL_COCOA_DARK, false, 1.5)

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
