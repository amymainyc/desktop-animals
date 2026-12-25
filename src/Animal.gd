extends AnimatedSprite2D

signal customize_requested()

const CAT_SHADER: Shader = preload("res://src/cat_recolor.gdshader")
const PATTERN_MASK: Texture2D = preload("res://assets/cat_black_and_white.png")
const STRIPED_MASK: Texture2D = preload("res://assets/cat_striped_mask.png")
const CatSilhouetteCache = preload("res://src/cat/CatSilhouetteCache.gd")

const WALK_SPEED_PER_SCALE: float = 16.0
const VERTICAL_GLIDE_SPEED: float = 320.0
const DRAG_THRESHOLD: float = 6.0
const USABLE_RECT_CHECK_INTERVAL: float = 0.5

# Movement state
var direction := Vector2.ZERO
var move_timer: float = 0.0
var move_duration: float = 0.0
var is_moving: bool = false
var desktop_position: Vector2 = Vector2.ZERO
var _window_dim: int = 96
var _target_y: float = 0.0

# Screen bounds in desktop coordinates
var usable_bounds: Rect2 = Rect2(0, 0, 1280, 720)
var _usable_rect_check_accum: float = 0.0

# Interaction / drag state
var is_dragging: bool = false
var _pointer_down: bool = false
var _drag_press_screen_x: float = 0.0
var _drag_offset_x: float = 0.0

# Rendering & timers
var _shader_material: ShaderMaterial = null
var _silhouette: RefCounted = CatSilhouetteCache.new()
var _last_mask_key: String = ""
var _pause_timer: Timer = null
var _idle_anim_timer: Timer = null

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# Create palette-recolor shader material
	_shader_material = ShaderMaterial.new()
	_shader_material.shader = CAT_SHADER
	_shader_material.set_shader_parameter("pattern_mask", PATTERN_MASK)
	_shader_material.set_shader_parameter("striped_mask", STRIPED_MASK)
	material = _shader_material
	Game.apply_shader_params(_shader_material)
	_sync_facing_shader()

	# Ensure idle animation plays once and ends on eyes-open frame 0
	if sprite_frames != null and sprite_frames.has_animation("cat_idle"):
		sprite_frames.set_animation_loop("cat_idle", false)

	# Create tracked one-shot timers
	_pause_timer = Timer.new()
	_pause_timer.one_shot = true
	_pause_timer.name = "PauseTimer"
	add_child(_pause_timer)
	_pause_timer.timeout.connect(_on_pause_timer_timeout)

	_idle_anim_timer = Timer.new()
	_idle_anim_timer.one_shot = true
	_idle_anim_timer.name = "IdleAnimTimer"
	add_child(_idle_anim_timer)
	_idle_anim_timer.timeout.connect(_play_idle_animation)

	# Connect signals
	animation_finished.connect(_on_animation_finished)
	frame_changed.connect(func() -> void: _update_silhouette_passthrough())
	Game.appearance_changed.connect(_on_appearance_changed)
	Game.taskbar_state_changed.connect(_on_taskbar_state_changed)
	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_viewport_size_changed)

	# Size & place cat on the taskbar
	resize_sprite()
	_update_silhouette_passthrough(true)
	place_at_starting_position()
	Game.update_passthrough(self)

	# Kick off initial behavior
	start_random_movement()

func _sync_facing_shader() -> void:
	if _shader_material != null:
		_shader_material.set_shader_parameter("flip_calico", not flip_h)
	_update_silhouette_passthrough()

func _update_silhouette_passthrough(force: bool = false) -> void:
	var key := "%s:%d:%d:%d" % [String(animation), frame, 1 if flip_h else 0, _window_dim]
	if not force and key == _last_mask_key:
		return
	_last_mask_key = key
	if DisplayServer.get_name() == "headless":
		return
	var poly: PackedVector2Array = _silhouette.get_window_polygon(
		String(animation), frame, flip_h, position, scale, _window_dim
	)
	if poly.size() >= 3:
		DisplayServer.window_set_mouse_passthrough(poly)

func _on_appearance_changed() -> void:
	Game.apply_shader_params(_shader_material)
	_sync_facing_shader()
	resize_sprite()
	_sync_to_screen_bounds(true)
	Game.update_passthrough(self)

func _on_taskbar_state_changed(_is_hidden: bool) -> void:
	_sync_to_screen_bounds(true, false)
	Game.update_passthrough(self)

func _on_viewport_size_changed() -> void:
	resize_sprite()
	_sync_to_screen_bounds(true)
	Game.update_passthrough(self)

func resize_sprite() -> void:
	var screen_h: float = 720.0
	if DisplayServer.get_name() != "headless":
		var screen_idx := DisplayServer.window_get_current_screen()
		var s_size := DisplayServer.screen_get_size(screen_idx)
		if s_size.y > 0:
			screen_h = float(s_size.y)
	var target_height: float = screen_h * Game.size_percentage
	var scale_factor: float = maxf(target_height / Game.SPRITE_SIZE, 0.5)
	scale = Vector2(scale_factor, scale_factor)
	_window_dim = maxi(16, int(ceil(Game.SPRITE_SIZE * scale_factor)))
	if DisplayServer.get_name() != "headless":
		var main_win := get_window()
		if main_win != null:
			main_win.min_size = Vector2i(16, 16)
		DisplayServer.window_set_size(Vector2i(_window_dim, _window_dim))
		var half := float(_window_dim) * 0.5
		position = Vector2(half, half)
	_update_silhouette_passthrough()

func _sync_window_position() -> void:
	if DisplayServer.get_name() == "headless":
		position = desktop_position
		return
	var half := float(_window_dim) * 0.5
	var win_x := int(round(desktop_position.x - half))
	var win_y := int(round(desktop_position.y - half))
	DisplayServer.window_set_position(Vector2i(win_x, win_y))

func get_horizontal_bounds() -> Vector2:
	var half_w := Game.CAT_WIDTH * scale.x
	var min_x := usable_bounds.position.x + half_w
	var max_x := usable_bounds.end.x - half_w
	if max_x < min_x:
		var mid := usable_bounds.position.x + usable_bounds.size.x * 0.5
		return Vector2(mid, mid)
	return Vector2(min_x, max_x)

func _sync_to_screen_bounds(clamp_x: bool = true, instant_y: bool = true) -> void:
	usable_bounds = Game.get_local_usable_rect(get_viewport())
	var half_h := float(_window_dim) * 0.5
	_target_y = usable_bounds.end.y - half_h
	if instant_y:
		desktop_position.y = _target_y
	if clamp_x:
		var bounds := get_horizontal_bounds()
		desktop_position.x = clampf(desktop_position.x, bounds.x, bounds.y)
	_sync_window_position()

func place_at_starting_position() -> void:
	usable_bounds = Game.get_local_usable_rect(get_viewport())
	var half_h := float(_window_dim) * 0.5
	var bounds := get_horizontal_bounds()
	var center_x := usable_bounds.position.x + usable_bounds.size.x * 0.5
	desktop_position = Vector2(clampf(center_x, bounds.x, bounds.y), usable_bounds.end.y - half_h)
	_target_y = desktop_position.y
	_sync_window_position()

func reset_position() -> void:
	place_at_starting_position()
	_enter_idle_state()
	Game.update_passthrough(self)

func _process(delta: float) -> void:
	# Periodically detect taskbar resize/move
	_usable_rect_check_accum += delta
	if _usable_rect_check_accum >= USABLE_RECT_CHECK_INTERVAL:
		_usable_rect_check_accum = 0.0
		var new_usable := Game.get_local_usable_rect(get_viewport())
		if not new_usable.is_equal_approx(usable_bounds):
			_sync_to_screen_bounds(true, false)
			Game.update_passthrough(self)

	# Smoothly glide vertically when the taskbar appears or disappears
	if not is_equal_approx(desktop_position.y, _target_y):
		desktop_position.y = move_toward(desktop_position.y, _target_y, VERTICAL_GLIDE_SPEED * delta)
		_sync_window_position()

	if is_dragging or not is_moving:
		return

	move_timer += delta
	if move_timer >= move_duration:
		start_random_movement()
		return

	var walk_speed := WALK_SPEED_PER_SCALE * scale.x
	desktop_position.x += direction.x * walk_speed * delta

	var bounds := get_horizontal_bounds()
	if desktop_position.x <= bounds.x:
		desktop_position.x = bounds.x
		direction.x = 1.0
		flip_h = true
		_sync_facing_shader()
	elif desktop_position.x >= bounds.y:
		desktop_position.x = bounds.y
		direction.x = -1.0
		flip_h = false
		_sync_facing_shader()

	_sync_window_position()

func _stop_timers() -> void:
	if _pause_timer != null:
		_pause_timer.stop()
	if _idle_anim_timer != null:
		_idle_anim_timer.stop()

func _on_pause_timer_timeout() -> void:
	if not is_dragging:
		start_random_movement()

func start_random_movement() -> void:
	if is_dragging:
		return

	move_timer = 0.0
	_stop_timers()

	# If we were moving, prefer pausing next for natural rhythm
	if is_moving:
		_enter_idle_state()
		return

	var random_choice := randi() % 3 # 0 = stay idle, 1 = walk left, 2 = walk right
	if random_choice == 0:
		_enter_idle_state()
	elif random_choice == 1:
		_start_walk(-1)
	else:
		_start_walk(1)

func _enter_idle_state() -> void:
	_stop_timers()
	direction.x = 0.0
	is_moving = false
	animation = "cat_idle"
	stop()
	frame = 0
	_update_silhouette_passthrough()

	if _idle_anim_timer != null:
		_idle_anim_timer.start(randf_range(0.5, 1.5))
	if _pause_timer != null:
		_pause_timer.start(randf_range(2.0, 4.5))

func _start_walk(dir: int) -> void:
	_stop_timers()
	move_timer = 0.0
	move_duration = randf_range(4.0, 9.0)
	direction.x = -1.0 if dir < 0 else 1.0
	is_moving = true
	flip_h = direction.x > 0.0
	_sync_facing_shader()
	play("cat_walk")
	_update_silhouette_passthrough()

func _on_animation_finished() -> void:
	if is_moving or is_dragging:
		return
	if animation == "cat_idle":
		frame = 0
		if _idle_anim_timer != null and _idle_anim_timer.is_stopped():
			_idle_anim_timer.start(randf_range(1.2, 3.0))

func _play_idle_animation() -> void:
	if is_moving or is_dragging:
		return
	if sprite_frames != null and sprite_frames.has_animation("cat_idle"):
		sprite_frames.set_animation_loop("cat_idle", false)
		frame = 0
		play("cat_idle")

func _is_point_on_cat(pt: Vector2) -> bool:
	if DisplayServer.get_name() != "headless":
		if pt.x < 0.0 or pt.x > float(_window_dim) or pt.y < 0.0 or pt.y > float(_window_dim):
			return false
		var origin := position - Vector2(16.0 * scale.x, 16.0 * scale.y)
		var sx := int(floor((pt.x - origin.x) / maxf(scale.x, 0.001)))
		var sy := int(floor((pt.y - origin.y) / maxf(scale.y, 0.001)))
		return _silhouette.is_pixel_opaque(String(animation), frame, flip_h, Vector2i(sx, sy))
	var half_w := Game.CAT_WIDTH * scale.x
	var top := desktop_position.y - Game.CAT_HEIGHT * scale.y
	var bottom := desktop_position.y + (Game.SPRITE_SIZE * 0.5) * scale.y
	return pt.x >= desktop_position.x - half_w and pt.x <= desktop_position.x + half_w and pt.y >= top and pt.y <= bottom

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if _is_point_on_cat(mb.position):
				customize_requested.emit()
				get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _is_point_on_cat(mb.position):
				if mb.double_click:
					_pointer_down = false
					is_dragging = false
					customize_requested.emit()
					get_viewport().set_input_as_handled()
					return
				_pointer_down = true
				var screen_mouse_x := float(DisplayServer.mouse_get_position().x) if DisplayServer.get_name() != "headless" else mb.position.x
				_drag_press_screen_x = screen_mouse_x
				_drag_offset_x = desktop_position.x - screen_mouse_x
			elif not mb.pressed:
				if is_dragging:
					is_dragging = false
					_pointer_down = false
					_enter_idle_state()
					get_viewport().set_input_as_handled()
				elif _pointer_down:
					_pointer_down = false
					# Quick click = pet the cat (sit & play blink/tail wag)
					_enter_idle_state()
					_play_idle_animation()
					get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _pointer_down:
		var mm := event as InputEventMouseMotion
		var cur_mouse_x := float(DisplayServer.mouse_get_position().x) if DisplayServer.get_name() != "headless" else mm.position.x
		if not is_dragging and absf(cur_mouse_x - _drag_press_screen_x) >= DRAG_THRESHOLD:
			is_dragging = true
			_stop_timers()
			is_moving = false
			animation = "cat_idle"
			stop()
			frame = 0
		if is_dragging:
			var bounds := get_horizontal_bounds()
			desktop_position.x = clampf(cur_mouse_x + _drag_offset_x, bounds.x, bounds.y)
			_sync_window_position()
			get_viewport().set_input_as_handled()
