extends AnimatedSprite2D

# Movement properties
var move_speed = 100
var direction = Vector2.ZERO
var move_timer = 0
var move_duration = 0
var screen_width = 0
var screen_height = 0
var is_moving = false

# animation properties
var idle_animation_timer = null
var is_animation_playing = false

# Size properties - adjust these values to your preference
var size_percentage = 0.08

func _ready():
	# Set initial size based on screen
	resize_sprite()
	
	# Put the sprite at the bottom middle
	place_at_starting_position()

	# Calculate passthrough for animal
	Game._calculate_passthrough_area(self)
	
	# Connect the animation_finished signal
	animation_finished.connect(_on_animation_finished)
	
	# Set initial random direction and duration
	start_random_movement()

func resize_sprite():
	# Get current viewport size
	var viewport_size = get_viewport_rect().size
	screen_width = viewport_size.x
	
	# Calculate the scale factor based on viewport height
	var target_height = viewport_size.y * size_percentage
	var scale_factor = target_height / Game.SPRITE_SIZE
	
	# Apply the new scale
	scale = Vector2(scale_factor, scale_factor)

func place_at_starting_position():
	# Get usable screen area (excludes taskbar)
	var usable_rect = DisplayServer.screen_get_usable_rect()
	screen_width = usable_rect.size.x
	screen_height = usable_rect.size.y
	
	# Position the cat above the taskbar
	position = Vector2(screen_width / 2, screen_height - (scale.y * Game.SPRITE_SIZE / 2))

func _process(delta):
	if is_moving:
		# Update timer
		move_timer += delta
		
		# Check if current movement is complete
		if move_timer >= move_duration:
			start_random_movement()
		
		# Move the sprite
		position.x += direction.x * move_speed * delta
		
		# Keep within screen bounds
		if position.x < 0:
			position.x = 0
			direction.x *= -1 # Reverse direction
		elif position.x > screen_width:
			position.x = screen_width
			direction.x *= -1 # Reverse direction
		
		Game._calculate_passthrough_area(self)

func clear_idle_animation_timer():
	# Properly clear any existing idle animation timer
	if idle_animation_timer != null:
		if idle_animation_timer.timeout.is_connected(Callable(self, "_play_random_idle_animation")):
			idle_animation_timer.timeout.disconnect(Callable(self, "_play_random_idle_animation"))
		idle_animation_timer = null

func start_random_movement():
	# Reset timer
	move_timer = 0
	
	# Random movement duration between 1 and 5 seconds
	move_duration = randf_range(1.0, 3.0)
	
	# Equal chance (1/3) to move left, stay still, or move right
	var random_choice = randi() % 3 # Generates 0, 1, or 2
	
	# Always clear any pending idle animations
	clear_idle_animation_timer()
	
	# Reset animation state
	is_animation_playing = false
	
	if random_choice == 0 or is_moving: # Stay still
		direction.x = 0
		is_moving = false
		stop() # Stop animation initially when idle
		
		# Start the random idle animation system
		_start_random_idle_animations()
	elif random_choice == 1: # Move left
		direction.x = -1
		is_moving = true
		is_animation_playing = true  # Mark that we're in a moving animation
		#play("cat_walk")  # Uncomment this to play the walk animation
		flip_h = false
	else: # Move right
		direction.x = 1
		is_moving = true
		is_animation_playing = true  # Mark that we're in a moving animation
		#play("cat_walk")  # Uncomment this to play the walk animation
		flip_h = true
	
	# If we're in idle state, create a timer to restart movement after a pause
	if !is_moving:
		var pause_timer = get_tree().create_timer(randf_range(2.0, 4.0))
		pause_timer.timeout.connect(func(): start_random_movement())

# Function to start the idle animation system
func _start_random_idle_animations():
	if is_moving:
		return  # Don't start idle animations if we're moving
		
	# Create first random idle animation timer
	idle_animation_timer = get_tree().create_timer(randf_range(0.5, 1.5))
	idle_animation_timer.timeout.connect(Callable(self, "_play_random_idle_animation"))

func _on_animation_finished():
	if animation == "cat_idle" and !is_moving:
		is_animation_playing = false
		
		# Schedule next random idle animation if we're still in idle state
		if idle_animation_timer == null:
			idle_animation_timer = get_tree().create_timer(randf_range(1.0, 3.0))
			idle_animation_timer.timeout.connect(Callable(self, "_play_random_idle_animation"))
		
# Function to play a random idle animation
func _play_random_idle_animation():
	# Double-check that we're not moving before playing an idle animation
	if is_moving:
		return
		
	if !is_animation_playing:
		# Play idle animation
		sprite_frames.set_animation_loop("cat_idle", false)
		play("cat_idle")
		is_animation_playing = true
		
		# Clear the timer reference since it's completed
		idle_animation_timer = null
