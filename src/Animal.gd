extends AnimatedSprite2D

signal customize_requested()

const CAT_SHADER: Shader = preload("res://src/cat_recolor.gdshader")
const PATTERN_MASK: Texture2D = preload("res://assets/cat_black_and_white.png")
const STRIPED_MASK: Texture2D = preload("res://assets/cat_striped_mask.png")

const WALK_SPEED_PER_SCALE: float = 16.0
const DRAG_THRESHOLD: float = 6.0
const USABLE_RECT_CHECK_INTERVAL: float = 1.0

# Movement state
var direction := Vector2.ZERO
var move_timer: float = 0.0
var move_duration: float = 0.0
var is_moving: bool = false

# Screen bounds in viewport coordinates
var usable_bounds: Rect2 = Rect2(0, 0, 1280, 720)
var _usable_rect_check_accum: float = 0.0

# Interaction / drag state
var is_dragging: bool = false
var _pointer_down: bool = false
var _drag_press_pos: Vector2 = Vector2.ZERO
var _drag_offset_x: float = 0.0

# Rendering & timers
var _shader_material: ShaderMaterial = null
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
	Game.appearance_changed.connect(_on_appearance_changed)
	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_viewport_size_changed)

	# Size & place cat on the taskbar
	resize_sprite()
	place_at_starting_position()
	Game.update_passthrough(self)

	# Kick off initial behavior
	start_random_movement()

func _sync_facing_shader() -> void:
	if _shader_material != null:
		_shader_material.set_shader_parameter("flip_calico", not flip_h)

func _on_appearance_changed() -> void:
	Game.apply_shader_params(_shader_material)
	_sync_facing_shader()
	resize_sprite()
	_sync_to_screen_bounds(true)
	Game.update_passthrough(self)

func _on_viewport_size_changed() -> void:
	resize_sprite()
	_sync_to_screen_bounds(true)
	Game.update_passthrough(self)

func resize_sprite() -> void:
	var vp := get_viewport()
	var vp_height: float = vp.get_visible_rect().size.y if vp != null else 720.0
	if vp_height <= 0.0:
		vp_height = 720.0
	var target_height: float = vp_height * Game.size_percentage
	var scale_factor: float = maxf(target_height / Game.SPRITE_SIZE, 0.5)
	scale = Vector2(scale_factor, scale_factor)

func get_horizontal_bounds() -> Vector2:
	var half_w := Game.CAT_WIDTH * scale.x
	var min_x := usable_bounds.position.x + half_w
	var max_x := usable_bounds.end.x - half_w
	if max_x < min_x:
		var mid := usable_bounds.position.x + usable_bounds.size.x * 0.5
		return Vector2(mid, mid)
	return Vector2(min_x, max_x)

func _sync_to_screen_bounds(clamp_x: bool = true) -> void:
	usable_bounds = Game.get_local_usable_rect(get_viewport())
	var half_h := (Game.SPRITE_SIZE * 0.5) * scale.y
	position.y = usable_bounds.end.y - half_h
	if clamp_x:
		var bounds := get_horizontal_bounds()
		position.x = clampf(position.x, bounds.x, bounds.y)

func place_at_starting_position() -> void:
	usable_bounds = Game.get_local_usable_rect(get_viewport())
	var half_h := (Game.SPRITE_SIZE * 0.5) * scale.y
	var bounds := get_horizontal_bounds()
	var center_x := usable_bounds.position.x + usable_bounds.size.x * 0.5
	position = Vector2(clampf(center_x, bounds.x, bounds.y), usable_bounds.end.y - half_h)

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
			_sync_to_screen_bounds(true)
			Game.update_passthrough(self)

	if is_dragging or not is_moving:
		return

	move_timer += delta
	if move_timer >= move_duration:
		start_random_movement()
		return

	var walk_speed := WALK_SPEED_PER_SCALE * scale.x
	position.x += direction.x * walk_speed * delta

	var bounds := get_horizontal_bounds()
	if position.x <= bounds.x:
		position.x = bounds.x
		direction.x = 1.0
		flip_h = true
		_sync_facing_shader()
	elif position.x >= bounds.y:
		position.x = bounds.y
		direction.x = -1.0
		flip_h = false
		_sync_facing_shader()

	Game.update_passthrough(self)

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
	var half_w := Game.CAT_WIDTH * scale.x
	var top := position.y - Game.CAT_HEIGHT * scale.y
	var bottom := position.y + (Game.SPRITE_SIZE * 0.5) * scale.y
	return pt.x >= position.x - half_w and pt.x <= position.x + half_w and pt.y >= top and pt.y <= bottom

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
				_drag_press_pos = mb.position
				_drag_offset_x = position.x - mb.position.x
			elif not mb.pressed:
				if is_dragging:
					is_dragging = false
					_pointer_down = false
					_enter_idle_state()
					Game.update_passthrough(self)
					get_viewport().set_input_as_handled()
				elif _pointer_down:
					_pointer_down = false
					# Quick click = pet the cat (sit & play blink/tail wag)
					_enter_idle_state()
					_play_idle_animation()
					get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _pointer_down:
		var mm := event as InputEventMouseMotion
		if not is_dragging and absf(mm.position.x - _drag_press_pos.x) >= DRAG_THRESHOLD:
			is_dragging = true
			_stop_timers()
			is_moving = false
			animation = "cat_idle"
			stop()
			frame = 0
		if is_dragging:
			var bounds := get_horizontal_bounds()
			position.x = clampf(mm.position.x + _drag_offset_x, bounds.x, bounds.y)
			Game.update_passthrough(self)
			get_viewport().set_input_as_handled()
