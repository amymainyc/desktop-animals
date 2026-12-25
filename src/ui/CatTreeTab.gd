extends VBoxContainer

signal customize_requested()

const UiTheme = preload("res://src/ui/PixelUiTheme.gd")
const WINDOW_BG_TEX: Texture2D = preload("res://assets/window_bg.png")
const CAT_SHADER: Shader = preload("res://src/cat_recolor.gdshader")
const CAT_WHITE_TEX: Texture2D = preload("res://assets/cat_white.png")
const PATTERN_MASK: Texture2D = preload("res://assets/cat_black_and_white.png")
const STRIPED_MASK: Texture2D = preload("res://assets/cat_striped_mask.png")

# Exact coordinates verified from assets/window.aseprite (cropped y=13..139 -> 200x127)
const BG_W_PX: int = 200
const BG_H_PX: int = 127
const SLOT_XS: Array[int] = [11, 57, 103, 149]
const SLOT_YS: Array[int] = [7, 46, 85]
const CUBBY_W: int = 34
const CUBBY_H: int = 31

const WALK_FRAME_COUNT: int = 6
const WALK_FPS: float = 6.0
const IDLE_BLINK_FPS: float = 5.0

var _slots: Array[Dictionary] = []
var _arch_active_tex: ImageTexture = null
var _arch_hover_tex: ImageTexture = null
var _plus_tex: ImageTexture = null
var _plus_hover_tex: ImageTexture = null

var _hovered_slot: int = -1
var _active_slot: int = -1

var _status_label: Label = null
var _save_btn: Button = null
var _remove_btn: Button = null

func _init() -> void:
	add_theme_constant_override("separation", 0)
	_build_ui()

func _build_ui() -> void:
	var px := UiTheme.PX
	_arch_active_tex = UiTheme.make_cubby_arch_outline_tex(UiTheme.COL_ACTIVE_BORDER, CUBBY_W, CUBBY_H)
	_arch_hover_tex = UiTheme.make_cubby_arch_outline_tex(UiTheme.COL_CREAM_BRIGHT, CUBBY_W, CUBBY_H)
	_plus_tex = UiTheme.make_plus_icon(UiTheme.COL_TAN_DARK)
	_plus_hover_tex = UiTheme.make_plus_icon(UiTheme.COL_CREAM_BRIGHT)

	# --- 12-Slot Hand-Drawn Cat-Tree Stage (200x127 * 3 = 600x381) ---
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(BG_W_PX * px, BG_H_PX * px)
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(stage)

	var bg := TextureRect.new()
	bg.texture = WINDOW_BG_TEX
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.position = Vector2.ZERO
	bg.size = Vector2(BG_W_PX * px, BG_H_PX * px)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(bg)

	_slots.clear()
	var slot_idx := 0
	for row_y in SLOT_YS:
		for col_x in SLOT_XS:
			var slot_root := Control.new()
			slot_root.position = Vector2(col_x * px, row_y * px)
			slot_root.size = Vector2(CUBBY_W * px, CUBBY_H * px)
			slot_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stage.add_child(slot_root)

			var highlight_rect := TextureRect.new()
			highlight_rect.texture = _arch_active_tex
			highlight_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			highlight_rect.position = Vector2.ZERO
			highlight_rect.size = Vector2(CUBBY_W * px, CUBBY_H * px)
			highlight_rect.stretch_mode = TextureRect.STRETCH_SCALE
			highlight_rect.visible = false
			highlight_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_root.add_child(highlight_rect)

			var mat := ShaderMaterial.new()
			mat.shader = CAT_SHADER
			mat.set_shader_parameter("pattern_mask", PATTERN_MASK)
			mat.set_shader_parameter("striped_mask", STRIPED_MASK)
			mat.set_shader_parameter("flip_calico", true)

			var atlas := AtlasTexture.new()
			atlas.atlas = CAT_WHITE_TEX
			atlas.region = Rect2(0, 0, 32, 32)

			var cat_rect := TextureRect.new()
			cat_rect.texture = atlas
			cat_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			# Bottom paw row (y=31) rests directly on the shelf line at row_y + CUBBY_H
			cat_rect.position = Vector2(1 * px, -1 * px)
			cat_rect.size = Vector2(32 * px, 32 * px)
			cat_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			cat_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			cat_rect.material = mat
			cat_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_root.add_child(cat_rect)

			var plus_rect := TextureRect.new()
			plus_rect.texture = _plus_tex
			plus_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			plus_rect.position = Vector2.ZERO
			plus_rect.size = Vector2(CUBBY_W * px, CUBBY_H * px)
			plus_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			plus_rect.visible = false
			plus_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_root.add_child(plus_rect)

			var hit := Control.new()
			hit.position = Vector2.ZERO
			hit.size = Vector2(CUBBY_W * px, CUBBY_H * px)
			hit.mouse_filter = Control.MOUSE_FILTER_STOP
			hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			var cap_idx := slot_idx
			hit.mouse_entered.connect(func() -> void: _on_slot_hover(cap_idx))
			hit.mouse_exited.connect(func() -> void: _on_slot_unhover(cap_idx))
			hit.gui_input.connect(func(ev: InputEvent) -> void: _on_slot_gui_input(cap_idx, ev))
			slot_root.add_child(hit)

			_slots.append({
				"index": slot_idx,
				"highlight": highlight_rect,
				"cat_rect": cat_rect,
				"atlas": atlas,
				"mat": mat,
				"plus": plus_rect,
				"occupied": false,
				"walk_accum": 0.0,
				"walk_frame": 0,
				"blink_wait": 1.2 + float(slot_idx) * 0.55,
				"blinking": false,
				"blink_accum": 0.0,
				"blink_frame": 0,
				"is_walking": false,
			})
			slot_idx += 1

	# --- Bottom Action Bar ---
	var bar_bg := PanelContainer.new()
	bar_bg.add_theme_stylebox_override("panel", UiTheme.make_bottom_bar_style(UiTheme.COL_CARD, UiTheme.COL_TAN_DARK))
	add_child(bar_bg)

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", UiTheme.GAP_INNER)
	bar_bg.add_child(bar_row)

	_status_label = Label.new()
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status_label.clip_text = true
	_status_label.add_theme_color_override("font_color", UiTheme.COL_COCOA_TEXT)
	bar_row.add_child(_status_label)

	_save_btn = Button.new()
	_save_btn.text = "Save Cat"
	_save_btn.custom_minimum_size = Vector2(0, UiTheme.CONTROL_ROW_H)
	_save_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_save_btn.pressed.connect(func() -> void:
		var is_mod_custom := (
			_active_slot >= Game.PRESETS.size()
			and Game.is_slot_occupied(_active_slot)
			and not Game.matches_cat(Game.get_slot_cat(_active_slot))
		)
		if is_mod_custom:
			Game.save_current_to_custom_slot(_active_slot - Game.PRESETS.size())
		else:
			var empty_idx := Game.find_first_empty_custom_slot()
			if empty_idx >= 0:
				Game.save_current_to_custom_slot(empty_idx)
	)
	bar_row.add_child(_save_btn)

	_remove_btn = Button.new()
	_remove_btn.text = "Remove"
	_remove_btn.custom_minimum_size = Vector2(0, UiTheme.CONTROL_ROW_H)
	_remove_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_remove_btn.add_theme_stylebox_override("normal", UiTheme.make_pixel_box(UiTheme.COL_ROSE, UiTheme.COL_COCOA, Color("#cc8a90"), Color("#fae0e2")))
	_remove_btn.add_theme_stylebox_override("hover", UiTheme.make_pixel_box(UiTheme.COL_ROSE_HOVER, UiTheme.COL_COCOA_DARK, Color("#cc8a90"), Color.WHITE))
	_remove_btn.add_theme_stylebox_override("pressed", UiTheme.make_pixel_box(UiTheme.COL_ROSE_PRESS, UiTheme.COL_COCOA_DARK))
	_remove_btn.add_theme_color_override("font_color", Color("#5c3333"))
	_remove_btn.add_theme_color_override("font_hover_color", Color("#472222"))
	_remove_btn.pressed.connect(func() -> void:
		if _active_slot >= Game.PRESETS.size():
			Game.clear_custom_slot(_active_slot - Game.PRESETS.size())
			refresh_slots()
	)
	bar_row.add_child(_remove_btn)

	var cust_btn := Button.new()
	cust_btn.text = "Customize"
	cust_btn.custom_minimum_size = Vector2(0, UiTheme.CONTROL_ROW_H)
	cust_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cust_btn.pressed.connect(func() -> void:
		customize_requested.emit()
	)
	bar_row.add_child(cust_btn)

func _on_slot_hover(idx: int) -> void:
	_hovered_slot = idx
	_update_visual_states()

func _on_slot_unhover(idx: int) -> void:
	if _hovered_slot == idx:
		_hovered_slot = -1
		_update_visual_states()

func _on_slot_gui_input(idx: int, event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if Game.is_slot_occupied(idx):
			Game.apply_slot(idx)
			if mb.double_click:
				customize_requested.emit()
		elif idx >= Game.PRESETS.size():
			Game.save_current_to_custom_slot(idx - Game.PRESETS.size())
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		if Game.is_slot_occupied(idx):
			Game.apply_slot(idx)
			customize_requested.emit()

func refresh_slots() -> void:
	_active_slot = Game.get_active_slot_index()
	if _active_slot == -1 and Game.editing_custom_slot >= 0:
		var edited_slot := Game.PRESETS.size() + Game.editing_custom_slot
		if Game.is_slot_occupied(edited_slot):
			_active_slot = edited_slot
	for entry in _slots:
		var idx: int = int(entry["index"])
		var cat_dict: Dictionary = Game.get_slot_cat(idx)
		var occupied: bool = not cat_dict.is_empty()
		entry["occupied"] = occupied
		var cat_rect: TextureRect = entry["cat_rect"]
		var plus_rect: TextureRect = entry["plus"]
		cat_rect.visible = occupied
		plus_rect.visible = (not occupied)
		if occupied:
			Game.apply_cat_to_shader(entry["mat"], cat_dict)
	_update_visual_states()

func _update_visual_states() -> void:
	for entry in _slots:
		var idx: int = int(entry["index"])
		var occupied: bool = bool(entry["occupied"])
		var hl: TextureRect = entry["highlight"]
		var plus_rect: TextureRect = entry["plus"]
		var is_active := (idx == _active_slot and occupied)
		var is_hover := (idx == _hovered_slot)

		if is_active:
			hl.texture = _arch_active_tex
			hl.visible = true
		elif is_hover:
			hl.texture = _arch_hover_tex
			hl.visible = true
		else:
			hl.visible = false

		if not occupied:
			plus_rect.texture = _plus_hover_tex if is_hover else _plus_tex

		var should_walk := occupied and (is_active or is_hover)
		if not should_walk and bool(entry["is_walking"]):
			entry["is_walking"] = false
			entry["walk_accum"] = 0.0
			entry["walk_frame"] = 0
			var atlas: AtlasTexture = entry["atlas"]
			atlas.region = Rect2(0, 0, 32, 32)
		elif should_walk and not bool(entry["is_walking"]):
			entry["is_walking"] = true
			entry["blinking"] = false
			entry["walk_accum"] = 0.0
			entry["walk_frame"] = 0
			var atlas: AtlasTexture = entry["atlas"]
			atlas.region = Rect2(0, 32, 32, 32)

	# Status label & contextual buttons
	var is_modified_custom := (
		_active_slot >= Game.PRESETS.size()
		and Game.is_slot_occupied(_active_slot)
		and not Game.matches_cat(Game.get_slot_cat(_active_slot))
	)
	var display_idx := _hovered_slot if _hovered_slot >= 0 else _active_slot
	if display_idx >= 0:
		var cat_dict: Dictionary = Game.get_slot_cat(display_idx)
		if not cat_dict.is_empty():
			if _hovered_slot == -1 and is_modified_custom:
				_status_label.text = "%s (Unsaved)" % String(cat_dict.get("name", "Cat"))
			else:
				var pat_name: String = Game.PATTERN_NAMES[clampi(int(cat_dict.get("pattern_mode", 0)), 0, Game.PATTERN_NAMES.size() - 1)]
				_status_label.text = "%s - %s" % [String(cat_dict.get("name", "Cat")), pat_name]
		else:
			_status_label.text = "Empty Slot - Click + to save"
	else:
		_status_label.text = "Custom Cat (Unsaved)"

	var has_empty := Game.find_first_empty_custom_slot() >= 0
	if _save_btn != null:
		if is_modified_custom:
			_save_btn.text = "Save"
			_save_btn.visible = true
		elif _active_slot == -1 and has_empty:
			_save_btn.text = "Save Cat"
			_save_btn.visible = true
		else:
			_save_btn.visible = false
	if _remove_btn != null:
		_remove_btn.visible = (_active_slot >= Game.PRESETS.size() and Game.is_slot_occupied(_active_slot))

func step_animation(delta: float) -> void:
	for entry in _slots:
		if not bool(entry["occupied"]):
			continue
		var atlas: AtlasTexture = entry["atlas"]
		if bool(entry["is_walking"]):
			var w_acc: float = float(entry["walk_accum"]) + delta
			var wf_time := 1.0 / WALK_FPS
			if w_acc >= wf_time:
				w_acc -= wf_time
				var wf: int = (int(entry["walk_frame"]) + 1) % WALK_FRAME_COUNT
				entry["walk_frame"] = wf
				atlas.region = Rect2(wf * 32, 32, 32, 32)
			entry["walk_accum"] = w_acc
		else:
			if not bool(entry["blinking"]):
				var bw: float = float(entry["blink_wait"]) - delta
				if bw <= 0.0:
					entry["blinking"] = true
					entry["blink_accum"] = 0.0
					entry["blink_frame"] = 0
					bw = 0.0
				entry["blink_wait"] = bw
			else:
				var b_acc: float = float(entry["blink_accum"]) + delta
				var bf_time := 1.0 / IDLE_BLINK_FPS
				if b_acc >= bf_time:
					b_acc -= bf_time
					var bf: int = int(entry["blink_frame"]) + 1
					if bf >= 8:
						atlas.region = Rect2(0, 0, 32, 32)
						entry["blinking"] = false
						entry["blink_frame"] = 0
						entry["blink_wait"] = randf_range(3.0, 6.0)
					else:
						entry["blink_frame"] = bf
						atlas.region = Rect2(bf * 32, 0, 32, 32)
				entry["blink_accum"] = b_acc
