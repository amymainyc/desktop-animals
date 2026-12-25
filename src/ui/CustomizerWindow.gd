extends Window

const UiTheme = preload("res://src/ui/PixelUiTheme.gd")
const ColorSwatchButtonScript = preload("res://src/ui/ColorSwatchButton.gd")
const CatPreviewStageScript = preload("res://src/ui/CatPreviewStage.gd")
const CatTreeTabScript = preload("res://src/ui/CatTreeTab.gd")
const ColorPickerWindowScript = preload("res://src/ui/ColorPickerWindow.gd")

const WINDOW_WIDTH: int = 606
const CAT_TREE_HEIGHT: int = 487
const CUSTOMIZE_HEIGHT: int = 758

var _active_tab: int = 0
var _cats_tab_btn: Button = null
var _customize_tab_btn: Button = null
var _cat_icon_active: ImageTexture = null
var _cat_icon_inactive: ImageTexture = null
var _tab_active_style: StyleBoxTexture = null
var _tab_inactive_style: StyleBoxTexture = null
var _tab_hover_style: StyleBoxTexture = null

var _cat_tree_tab: VBoxContainer = null
var _customize_tab: MarginContainer = null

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
var _save_slot_btn: Button = null
var _replace_slot_menu: PopupMenu = null

var _title_dragging: bool = false
var _drag_mouse_start: Vector2i = Vector2i.ZERO
var _drag_win_start: Vector2i = Vector2i.ZERO

var _root_frame: PanelContainer = null
var _updating_ui: bool = false

func _ready() -> void:
	title = "Cat Customizer"
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	transient = false
	unfocusable = false
	size = Vector2i(WINDOW_WIDTH, CAT_TREE_HEIGHT)
	min_size = Vector2i(WINDOW_WIDTH, CAT_TREE_HEIGHT)
	visible = false

	close_requested.connect(_close_all)
	Game.appearance_changed.connect(_on_appearance_changed)
	Game.custom_slots_changed.connect(_on_appearance_changed)

	_color_picker_window = Window.new()
	_color_picker_window.set_script(ColorPickerWindowScript)
	_color_picker_window.color_changed.connect(_on_picker_color_changed)
	add_child(_color_picker_window)

	_build_ui()
	_sync_ui_from_game()
	switch_tab(0)

func _build_ui() -> void:
	_tab_active_style = UiTheme.make_tab_style(true, false)
	_tab_inactive_style = UiTheme.make_tab_style(false, false)
	_tab_hover_style = UiTheme.make_tab_style(false, true)
	_cat_icon_active = UiTheme.make_cat_tab_icon(UiTheme.COL_COCOA)
	_cat_icon_inactive = UiTheme.make_cat_tab_icon(UiTheme.COL_CREAM_BRIGHT)

	var frame_bundle := UiTheme.make_window_frame(UiTheme.build_theme(true), "RootFrame")
	_root_frame = frame_bundle["frame"]
	add_child(_root_frame)
	var shell: VBoxContainer = frame_bundle["shell"]

	_replace_slot_menu = PopupMenu.new()
	_replace_slot_menu.name = "ReplaceSlotMenu"
	_replace_slot_menu.theme = _root_frame.theme
	_replace_slot_menu.id_pressed.connect(func(slot_id: int) -> void:
		Game.save_current_to_custom_slot(slot_id)
		switch_tab(0)
	)
	add_child(_replace_slot_menu)

	# --- Custom Draggable Cocoa Tab Bar (matching assets/window.aseprite) ---
	shell.add_child(_build_tab_bar())

	# --- Tab 0: 12-Slot Cat Tree (window.aseprite) ---
	_cat_tree_tab = CatTreeTabScript.new()
	_cat_tree_tab.name = "CatTreeTab"
	_cat_tree_tab.customize_requested.connect(func() -> void: switch_tab(1))
	shell.add_child(_cat_tree_tab)

	# --- Tab 1: Cat Customizer ---
	_customize_tab = MarginContainer.new()
	_customize_tab.name = "CustomizeTab"
	_customize_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_customize_tab.add_theme_constant_override("margin_left", UiTheme.PAD_OUTER)
	_customize_tab.add_theme_constant_override("margin_right", UiTheme.PAD_OUTER)
	_customize_tab.add_theme_constant_override("margin_top", UiTheme.PAD_OUTER)
	_customize_tab.add_theme_constant_override("margin_bottom", UiTheme.PAD_OUTER)
	shell.add_child(_customize_tab)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", UiTheme.GAP_SECTION)
	_customize_tab.add_child(root)

	_preview_stage = CatPreviewStageScript.new()
	root.add_child(_preview_stage)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", UiTheme.GAP_SECTION)
	scroll.add_child(form)

	form.add_child(_build_colors_card())
	form.add_child(_build_size_card())

	var tip := Label.new()
	tip.text = "Click a cat on Cats tab, or save up to 4 custom cats!"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_color_override("font_color", UiTheme.COL_COCOA_MUTED)
	root.add_child(tip)

	root.add_child(_build_footer())

func _build_tab_bar() -> PanelContainer:
	var px := UiTheme.PX
	var bar := PanelContainer.new()
	bar.custom_minimum_size = Vector2(0, 13 * px)
	bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	var tb_style := StyleBoxFlat.new()
	tb_style.bg_color = UiTheme.COL_COCOA
	tb_style.content_margin_left = float(3 * px)
	tb_style.content_margin_right = float(4 * px)
	tb_style.content_margin_top = float(2 * px)
	tb_style.content_margin_bottom = 0.0
	bar.add_theme_stylebox_override("panel", tb_style)
	bar.gui_input.connect(_on_title_bar_gui_input)

	var tb_row := HBoxContainer.new()
	tb_row.add_theme_constant_override("separation", UiTheme.GAP_INNER)
	tb_row.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.add_child(tb_row)

	_cats_tab_btn = Button.new()
	_cats_tab_btn.text = "Cats"
	_cats_tab_btn.icon = _cat_icon_active
	_cats_tab_btn.focus_mode = Control.FOCUS_NONE
	_cats_tab_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_cats_tab_btn.pressed.connect(func() -> void: switch_tab(0))
	tb_row.add_child(_cats_tab_btn)

	_customize_tab_btn = Button.new()
	_customize_tab_btn.text = "Customize"
	_customize_tab_btn.icon = UiTheme.make_customize_tab_icon()
	_customize_tab_btn.focus_mode = Control.FOCUS_NONE
	_customize_tab_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_customize_tab_btn.pressed.connect(func() -> void: switch_tab(1))
	tb_row.add_child(_customize_tab_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb_row.add_child(spacer)

	var close_wrap := MarginContainer.new()
	close_wrap.add_theme_constant_override("margin_bottom", 2 * px)
	close_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close_wrap.add_child(UiTheme.make_close_button(_close_all))
	tb_row.add_child(close_wrap)
	return bar

func switch_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, 1)
	if _cat_tree_tab != null:
		_cat_tree_tab.visible = (_active_tab == 0)
	if _customize_tab != null:
		_customize_tab.visible = (_active_tab == 1)

	if _active_tab == 0 and _color_picker_window != null and _color_picker_window.visible:
		_color_picker_window.hide()

	if _cats_tab_btn != null:
		var is_cats := (_active_tab == 0)
		_cats_tab_btn.icon = _cat_icon_active if is_cats else _cat_icon_inactive
		_cats_tab_btn.add_theme_stylebox_override("normal", _tab_active_style if is_cats else _tab_inactive_style)
		_cats_tab_btn.add_theme_stylebox_override("hover", _tab_active_style if is_cats else _tab_hover_style)
		_cats_tab_btn.add_theme_stylebox_override("pressed", _tab_active_style if is_cats else _tab_hover_style)
		_cats_tab_btn.add_theme_color_override("font_color", UiTheme.COL_COCOA_DARK if is_cats else UiTheme.COL_CREAM_BRIGHT)
		_cats_tab_btn.add_theme_color_override("font_hover_color", UiTheme.COL_COCOA_DARK)
		_cats_tab_btn.add_theme_color_override("font_pressed_color", UiTheme.COL_COCOA_DARK)

	if _customize_tab_btn != null:
		var is_cust := (_active_tab == 1)
		_customize_tab_btn.add_theme_stylebox_override("normal", _tab_active_style if is_cust else _tab_inactive_style)
		_customize_tab_btn.add_theme_stylebox_override("hover", _tab_active_style if is_cust else _tab_hover_style)
		_customize_tab_btn.add_theme_stylebox_override("pressed", _tab_active_style if is_cust else _tab_hover_style)
		_customize_tab_btn.add_theme_color_override("font_color", UiTheme.COL_COCOA_DARK if is_cust else UiTheme.COL_CREAM_BRIGHT)
		_customize_tab_btn.add_theme_color_override("font_hover_color", UiTheme.COL_COCOA_DARK)
		_customize_tab_btn.add_theme_color_override("font_pressed_color", UiTheme.COL_COCOA_DARK)

	var target_h := CAT_TREE_HEIGHT if _active_tab == 0 else CUSTOMIZE_HEIGHT
	min_size = Vector2i(WINDOW_WIDTH, target_h)
	size = Vector2i(WINDOW_WIDTH, target_h)

	if DisplayServer.get_name() != "headless":
		var screen_idx := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(screen_idx)
		position = Vector2i(
			clampi(position.x, usable.position.x, maxi(usable.position.x, usable.end.x - size.x)),
			clampi(position.y, usable.position.y, maxi(usable.position.y, usable.end.y - size.y))
		)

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

	_save_slot_btn = Button.new()
	_save_slot_btn.text = "Save to Slot"
	_save_slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_slot_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_save_slot_btn.pressed.connect(_on_save_to_slot_pressed)
	footer.add_child(_save_slot_btn)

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

func _on_save_to_slot_pressed() -> void:
	if Game.editing_custom_slot >= 0 and Game.is_slot_occupied(Game.PRESETS.size() + Game.editing_custom_slot):
		Game.save_current_to_custom_slot(Game.editing_custom_slot)
		switch_tab(0)
		return
	var empty_idx := Game.find_first_empty_custom_slot()
	if empty_idx >= 0:
		Game.save_current_to_custom_slot(empty_idx)
		switch_tab(0)
		return
	# All 4 custom slots full: let the user choose which slot to replace
	if _replace_slot_menu != null:
		_replace_slot_menu.clear()
		for i in range(Game.CUSTOM_SLOT_COUNT):
			var cat_dict: Dictionary = Game.get_slot_cat(Game.PRESETS.size() + i)
			var cat_name: String = String(cat_dict.get("name", "Custom %d" % (i + 1)))
			var pat_name: String = Game.PATTERN_NAMES[clampi(int(cat_dict.get("pattern_mode", 0)), 0, Game.PATTERN_NAMES.size() - 1)]
			_replace_slot_menu.add_item("Replace %s (%s)" % [cat_name, pat_name], i)
		var btn_rect := _save_slot_btn.get_global_rect()
		var popup_pos := Vector2i(position.x + int(btn_rect.position.x), position.y + int(btn_rect.position.y))
		_replace_slot_menu.position = popup_pos
		_replace_slot_menu.reset_size()
		_replace_slot_menu.position.y -= _replace_slot_menu.size.y + 4
		_replace_slot_menu.popup()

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
	_update_save_button_state()
	if _preview_stage != null:
		_preview_stage.sync_appearance()
	if _cat_tree_tab != null:
		_cat_tree_tab.refresh_slots()
	_updating_ui = false

func _update_save_button_state() -> void:
	if _save_slot_btn == null:
		return
	_save_slot_btn.disabled = false
	if Game.editing_custom_slot >= 0 and Game.is_slot_occupied(Game.PRESETS.size() + Game.editing_custom_slot):
		var slot_num := Game.editing_custom_slot + 1
		_save_slot_btn.text = "Update Custom %d" % slot_num
		_save_slot_btn.tooltip_text = "Save changes into Custom %d" % slot_num
	elif Game.find_first_empty_custom_slot() >= 0:
		_save_slot_btn.text = "Save to Slot"
		_save_slot_btn.tooltip_text = "Save this cat to an empty Cat Tree slot"
	else:
		_save_slot_btn.text = "Replace Slot..."
		_save_slot_btn.tooltip_text = "Choose a custom slot to replace"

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
	if _active_tab == 0 and _cat_tree_tab != null:
		_cat_tree_tab.step_animation(delta)
	elif _active_tab == 1 and _preview_stage != null:
		_preview_stage.step_animation(delta)

func open_window() -> void:
	switch_tab(0)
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
