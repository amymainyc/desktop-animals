extends Sprite2D  # Or AnimatedSprite2D if you're using animations

# Movement properties
var move_speed = 100
var direction = Vector2.ZERO
var move_timer = 0
var move_duration = 0
var screen_width = 0
var screen_height = 0
var is_moving = false

# Size properties - adjust these values to your preference
var size_percentage = 0.1  # Cat will be 10% of screen height

func _ready():	
	# Set initial size based on screen
	resize_sprite()
	
	# Put the sprite at the bottom middle
	place_at_starting_position()
	
	# Set initial random direction and duration
	start_random_movement()
	
	# Connect to window resize signal to adjust size when window changes
	get_tree().root.size_changed.connect(resize_sprite)

func resize_sprite():
	# Get current viewport size
	var viewport_size = get_viewport_rect().size
	screen_width = viewport_size.x
	
	# Calculate the scale factor based on viewport height
	var target_height = viewport_size.y * size_percentage
	var scale_factor = target_height / texture.get_height()
	
	# Apply the new scale
	scale = Vector2(scale_factor, scale_factor)

func place_at_starting_position():
	var viewport_size = get_viewport_rect().size
	screen_width = viewport_size.x
	screen_height = viewport_size.y
	position = Vector2(screen_width/2, screen_height-(scale.y * texture.get_height()/2))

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
			direction.x *= -1  # Reverse direction
		elif position.x > screen_width:
			position.x = screen_width
			direction.x *= -1  # Reverse direction

func start_random_movement():
	# Reset timer
	move_timer = 0
	
	# Random movement duration between 1 and 5 seconds
	move_duration = randf_range(1.0, 5.0)
	
	# 50% chance to move left or right
	direction.x = 1 if randf() > 0.5 else -1
	
	# 20% chance to pause
	if randf() < 0.2:
		is_moving = false
		direction.x = 0
		
		# Create a timer to restart movement after a pause
		var pause_timer = get_tree().create_timer(randf_range(0.5, 2.0))
		pause_timer.timeout.connect(func(): is_moving = true)
	else:
		is_moving = true
