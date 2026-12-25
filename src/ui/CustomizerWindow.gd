extends Window

const UiTheme = preload("res://src/ui/PixelUiTheme.gd")
const ColorSwatchButtonScript = preload("res://src/ui/ColorSwatchButton.gd")
const CatPreviewStageScript = preload("res://src/ui/CatPreviewStage.gd")
const ColorPickerWindowScript = preload("res://src/ui/ColorPickerWindow.gd")

var _preview_stage: VBoxContainer = null
var _pattern_option: OptionButton = null
var _fur_picker: Button = null
var _secondary_row: HBoxContainer = null
var _secondary_picker: Button = null
var _tertiary_row: HBoxContainer = null
var _tertiary_picker: Button = null
var _eye_picker: Button = null
var _nose_picker: Button = null
var _color_picker_window: Window = null
var _active_color_btn: Button = null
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

	close_requested.connect(_close_all)
	Game.appearance_changed.connect(_on_appearance_changed)

	_color_picker_window = Window.new()
	_color_picker_window.set_script(ColorPickerWindowScript)
	_color_picker_window.color_changed.connect(_on_picker_color_changed)
	add_child(_color_picker_window)

	_build_ui()
	_sync_ui_from_game()

func _build_ui() -> void:
	_preset_style_normal = UiTheme.make_pixel_box(UiTheme.COL_BTN_NORMAL, UiTheme.COL_COCOA, UiTheme.COL_BEVEL, UiTheme.COL_CREAM_BRIGHT)
	_preset_style_hover = UiTheme.make_pixel_box(UiTheme.COL_BTN_HOVER, UiTheme.COL_COCOA_DARK, UiTheme.COL_BEVEL, Color.WHITE)
	_preset_style_active = UiTheme.make_pixel_box(UiTheme.COL_BTN_ACTIVE, UiTheme.COL_ACTIVE_BORDER, UiTheme.COL_BLUSH_SOFT, Color.WHITE)
	_preset_style_active_hover = UiTheme.make_pixel_box(Color.WHITE, UiTheme.COL_ACTIVE_BORDER, UiTheme.COL_BLUSH_SOFT, Color.WHITE)

	var frame_bundle := UiTheme.make_window_frame(UiTheme.build_theme(true), "RootFrame")
	_root_frame = frame_bundle["frame"]
	add_child(_root_frame)
	var shell: VBoxContainer = frame_bundle["shell"]

	# --- Custom Draggable Title Bar (matching assets/window.aseprite) ---
	var cat_tab := _build_cat_tab()
	var tb := UiTheme.make_title_bar("Cat Customizer", cat_tab, _close_all, _on_title_bar_gui_input, 0.0)
	shell.add_child(tb["bar"])
	shell.add_child(tb["trim"])

	var root := UiTheme.make_body_root(shell)

	# --- Dual Cat-Tree Shelf Preview ---
	_preview_stage = CatPreviewStageScript.new()
	root.add_child(_preview_stage)

	# --- Scrollable Form Container ---
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", UiTheme.GAP_SECTION)
	scroll.add_child(form)

	form.add_child(_build_presets_card())
	form.add_child(_build_colors_card())
	form.add_child(_build_size_card())

	# --- Tip & Footer ---
	var tip := Label.new()
	tip.text = "Right-click or double-click cat to open, drag to move!"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_color_override("font_color", UiTheme.COL_COCOA_MUTED)
	root.add_child(tip)

	root.add_child(_build_footer())

func _build_cat_tab() -> PanelContainer:
	var px := UiTheme.PX
	var cat_tab := PanelContainer.new()
	var tab_style := UiTheme.make_pixel_box(
		UiTheme.COL_CREAM, UiTheme.COL_TAN, Color(0, 0, 0, 0), UiTheme.COL_CREAM_BRIGHT,
		float(UiTheme.GAP_INNER), float(UiTheme.GAP_INNER), true
	)
	cat_tab.add_theme_stylebox_override("panel", tab_style)
	cat_tab.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var cat_tab_icon := TextureRect.new()
	cat_tab_icon.texture = UiTheme.make_pixel_icon([
		".#.....#.",
		"###...###",
		"#C#####C#",
		"#CCCCCCC#",
		"#C#CCC#C#",
		"##CC#CC##",
		".#CCCCC#.",
		"..#####..",
	], {
		"#": UiTheme.COL_COCOA,
		"C": UiTheme.COL_CREAM_BRIGHT,
	})
	cat_tab_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cat_tab_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	cat_tab_icon.custom_minimum_size = Vector2(9 * px, 8 * px)
	cat_tab_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cat_tab.add_child(cat_tab_icon)
	return cat_tab

func _build_presets_card() -> PanelContainer:
	var card := UiTheme.make_section_card()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", UiTheme.GAP_INNER)
	card.add_child(vbox)

	var sparkle_icon := UiTheme.make_pixel_icon([
		"...#...",
		"..#Y#..",
		".#YYY#.",
		"#YYYYY#",
		".#YYY#.",
		"..#Y#..",
		"...#...",
	], {
		"#": UiTheme.COL_COCOA,
		"Y": Color("#ffe082"),
	})
	vbox.add_child(UiTheme.make_section_header("Quick Presets", sparkle_icon))

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", UiTheme.GAP_INNER)
	grid.add_theme_constant_override("v_separation", UiTheme.GAP_INNER)
	vbox.add_child(grid)

	_preset_buttons.clear()
	for preset in Game.PRESETS:
		var btn := Button.new()
		btn.text = String(preset["name"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.icon = UiTheme.make_preset_swatch(preset)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var captured_preset := preset
		btn.pressed.connect(func() -> void:
			Game.apply_preset(captured_preset)
		)
		grid.add_child(btn)
		_preset_buttons.append({"button": btn, "preset": preset})

	return card

func _build_colors_card() -> PanelContainer:
	var card := UiTheme.make_section_card()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", UiTheme.GAP_INNER)
	card.add_child(vbox)

	var heart_icon := UiTheme.make_pixel_icon([
		".##.##.",
		"#PP#PP#",
		"#PPPPP#",
		"#PPPPP#",
		".#PPP#.",
		"..#P#..",
		"...#...",
	], {
		"#": UiTheme.COL_COCOA,
		"P": UiTheme.COL_BLUSH,
	})
	vbox.add_child(UiTheme.make_section_header("Coat & Colors", heart_icon))

	var pat_row := HBoxContainer.new()
	pat_row.add_theme_constant_override("separation", UiTheme.GAP_INNER)
	vbox.add_child(pat_row)
	pat_row.add_child(_make_field_label("Coat Pattern"))

	_pattern_option = OptionButton.new()
	_pattern_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pattern_option.custom_minimum_size = Vector2(0, UiTheme.CONTROL_ROW_H)
	_pattern_option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for pat_name in Game.PATTERN_NAMES:
		_pattern_option.add_item(pat_name)
	_pattern_option.item_selected.connect(_on_pattern_selected)
	pat_row.add_child(_pattern_option)

	var fur_bundle := _create_color_row("Fur Color")
	vbox.add_child(fur_bundle[0])
	_fur_picker = fur_bundle[1]
	_fur_picker.color_changed.connect(func(c: Color) -> void:
		if _updating_ui:
			return
		Game.fur_color = c
		_commit_change()
	)

	var sec_bundle := _create_color_row("Pattern Color")
	_secondary_row = sec_bundle[0]
	vbox.add_child(_secondary_row)
	_secondary_picker = sec_bundle[1]
	_secondary_picker.color_changed.connect(func(c: Color) -> void:
		if _updating_ui:
			return
		Game.secondary_color = c
		_commit_change()
	)

	var tert_bundle := _create_color_row("Accent Color")
	_tertiary_row = tert_bundle[0]
	vbox.add_child(_tertiary_row)
	_tertiary_picker = tert_bundle[1]
	_tertiary_picker.color_changed.connect(func(c: Color) -> void:
		if _updating_ui:
			return
		Game.tertiary_color = c
		_commit_change()
	)

	var eye_bundle := _create_color_row("Eye Color")
	vbox.add_child(eye_bundle[0])
	_eye_picker = eye_bundle[1]
	_eye_picker.color_changed.connect(func(c: Color) -> void:
		if _updating_ui:
			return
		Game.eye_color = c
		_commit_change()
	)

	var nose_bundle := _create_color_row("Nose Color")
	vbox.add_child(nose_bundle[0])
	_nose_picker = nose_bundle[1]
	_nose_picker.color_changed.connect(func(c: Color) -> void:
		if _updating_ui:
			return
		Game.nose_color = c
		_commit_change()
	)

	return card

func _build_size_card() -> PanelContainer:
	var card := UiTheme.make_section_card()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", UiTheme.GAP_INNER)
	card.add_child(vbox)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", UiTheme.GAP_INNER)
	vbox.add_child(header_row)

	var ruler_icon := UiTheme.make_pixel_icon([
		".......",
		"#######",
		"#B#B#B#",
		"#BBBBB#",
		"#BBBBB#",
		"#######",
		".......",
	], {
		"#": UiTheme.COL_COCOA,
		"B": Color("#b88656"),
	})
	var size_title := UiTheme.make_section_header("Cat Size", ruler_icon)
	size_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(size_title)

	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override(
		"panel",
		UiTheme.make_pixel_box(UiTheme.COL_CREAM_BRIGHT, UiTheme.COL_COCOA, Color(0, 0, 0, 0), Color(0, 0, 0, 0), UiTheme.PAD_BTN_LR, 3.0)
	)
	header_row.add_child(badge)

	_size_value_label = Label.new()
	_size_value_label.add_theme_color_override("font_color", UiTheme.COL_COCOA_TEXT)
	badge.add_child(_size_value_label)

	_size_slider = HSlider.new()
	_size_slider.min_value = Game.MIN_SIZE_PERCENT
	_size_slider.max_value = Game.MAX_SIZE_PERCENT
	_size_slider.step = 0.005
	_size_slider.custom_minimum_size = Vector2(0, 7 * UiTheme.PX)
	_size_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_size_slider.value_changed.connect(_on_size_changed)
	vbox.add_child(_size_slider)

	return card

func _build_footer() -> HBoxContainer:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", UiTheme.GAP_SECTION)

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
	quit_btn.add_theme_stylebox_override("normal", UiTheme.make_pixel_box(UiTheme.COL_ROSE, UiTheme.COL_COCOA, Color("#cc8a90"), Color("#fae0e2")))
	quit_btn.add_theme_stylebox_override("hover", UiTheme.make_pixel_box(UiTheme.COL_ROSE_HOVER, UiTheme.COL_COCOA_DARK, Color("#cc8a90"), Color.WHITE))
	quit_btn.add_theme_stylebox_override("pressed", UiTheme.make_pixel_box(UiTheme.COL_ROSE_PRESS, UiTheme.COL_COCOA_DARK))
	quit_btn.add_theme_color_override("font_color", Color("#5c3333"))
	quit_btn.add_theme_color_override("font_hover_color", Color("#472222"))
	quit_btn.pressed.connect(func() -> void:
		get_tree().quit()
	)
	footer.add_child(quit_btn)

	return footer

func _make_field_label(text_val: String) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.custom_minimum_size = Vector2(162, 0)
	lbl.add_theme_color_override("font_color", UiTheme.COL_COCOA_TEXT)
	return lbl

func _create_color_row(label_text: String) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.GAP_INNER)
	row.add_child(_make_field_label(label_text))

	var picker: Button = ColorSwatchButtonScript.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.custom_minimum_size = Vector2(0, UiTheme.CONTROL_ROW_H)
	picker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	picker.add_theme_stylebox_override("normal", UiTheme.make_pixel_box(UiTheme.COL_CREAM_SOFT, UiTheme.COL_COCOA, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0.0, 0.0))
	picker.add_theme_stylebox_override("hover", UiTheme.make_pixel_box(UiTheme.COL_BTN_HOVER, UiTheme.COL_ACTIVE_BORDER, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0.0, 0.0))
	picker.add_theme_stylebox_override("pressed", UiTheme.make_pixel_box(UiTheme.COL_BTN_HOVER, UiTheme.COL_ACTIVE_BORDER, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0.0, 0.0))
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
		position = _drag_win_start + (DisplayServer.mouse_get_position() - _drag_mouse_start)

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
	if _preview_stage != null:
		_preview_stage.sync_appearance()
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
	if visible and _preview_stage != null:
		_preview_stage.step_animation(delta)

func open_window() -> void:
	_sync_ui_from_game()
	if DisplayServer.get_name() != "headless":
		var screen_idx := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(screen_idx)
		var center_pos := usable.position + Vector2i(int(float(usable.size.x - size.x) * 0.5), int(float(usable.size.y - size.y) * 0.5))
		position = Vector2i(
			maxi(usable.position.x, center_pos.x),
			maxi(usable.position.y, center_pos.y)
		)
	show()
	grab_focus()
