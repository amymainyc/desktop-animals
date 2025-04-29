extends Node2D

var active_sprites = []
var last_mouse_position = Vector2()

func _ready():
	# Set up initial mouse passthrough for the entire window
	call_deferred("_setup_initial_passthrough")
	
	# Set up process to check mouse position
	set_process(true)
	
	# Connect to window resize signal to update when window changes
	get_tree().root.size_changed.connect(_update_passthrough)

func _setup_initial_passthrough():
	# Wait until we're sure the scene is ready
	await get_tree().process_frame
	
	# Find all visible sprites
	active_sprites = []
	find_game_elements(self, active_sprites)
	
	# Make the whole window pass through initially
	_update_passthrough()

func _update_passthrough():
	# Get window size
	var window_size = DisplayServer.window_get_size()
	var window_polygon = PackedVector2Array([
		Vector2(0, 0),
		Vector2(window_size.x, 0),
		Vector2(window_size.x, window_size.y),
		Vector2(0, window_size.y)
	])
	DisplayServer.window_set_mouse_passthrough(window_polygon)

func _process(delta):
	# Get current mouse position
	var mouse_position = get_viewport().get_mouse_position()
	
	# Only update if mouse has moved
	if mouse_position != last_mouse_position:
		last_mouse_position = mouse_position
		
		# Check if mouse is over any sprite
		var is_over_sprite = false
		for sprite in active_sprites:
			if is_point_over_sprite(sprite, mouse_position):
				is_over_sprite = true
				break
		
		# Update mouse passthrough based on whether mouse is over a sprite
		if is_over_sprite:
			# Disable passthrough (empty array means no passthrough)
			DisplayServer.window_set_mouse_passthrough(PackedVector2Array())
		else:
			# Enable passthrough for the entire window
			var window_size = DisplayServer.window_get_size()
			var window_polygon = PackedVector2Array([
				Vector2(0, 0),
				Vector2(window_size.x, 0),
				Vector2(window_size.x, window_size.y),
				Vector2(0, window_size.y)
			])
			DisplayServer.window_set_mouse_passthrough(window_polygon)

func is_point_over_sprite(sprite, point):
	# Get the current texture based on sprite type
	var texture = null
	var offset = Vector2.ZERO
	
	if sprite is Sprite2D:
		texture = sprite.texture
		offset = sprite.offset
	elif sprite is AnimatedSprite2D:
		# Get the current animation and frame
		if sprite.sprite_frames:
			var anim = sprite.animation
			var frame = sprite.frame
			texture = sprite.sprite_frames.get_frame_texture(anim, frame)
			offset = sprite.offset
	
	if not texture or not sprite.visible:
		return false
	
	# Convert global point to local sprite coordinates
	var global_transform = sprite.get_global_transform()
	var local_point = global_transform.affine_inverse() * point
	
	# Get texture size
	var texture_size = texture.get_size()
	var sprite_origin = texture_size * 0.5
	
	# Account for centered sprites (default in Godot)
	local_point += sprite_origin
	
	# Account for sprite's offset if any
	if offset != Vector2.ZERO:
		local_point -= offset
	
	# Scale the local point based on sprite's scale
	local_point = Vector2(local_point.x / sprite.scale.x, local_point.y / sprite.scale.y)
	
	# Check if point is outside the sprite's image bounds
	if local_point.x < 0 or local_point.x >= texture.get_width() or \
	   local_point.y < 0 or local_point.y >= texture.get_height():
		return false
	
	# Try to get the image data to check transparency
	var image = null
	if texture.get_class() == "ImageTexture":
		image = texture.get_image()
	else:
		# For other texture types, create a temporary image
		image = Image.create(texture.get_width(), texture.get_height(), false, Image.FORMAT_RGBA8)
		image.copy_from(texture.get_image())
	
	# Get the pixel at this point
	if image:
		var pixel_color = image.get_pixel(int(local_point.x), int(local_point.y))
		# Return true if pixel is not transparent (alpha > 0.1)
		return pixel_color.a > 0.1
	
	# Fall back to simple rectangle check if we can't check pixel transparency
	return true

func find_game_elements(node, elements):
	# Find all visible Sprite2D nodes or AnimatedSprite2D
	if (node is Sprite2D or node is AnimatedSprite2D) and node.visible:
		elements.append(node)
	
	# Recursively check all children
	for child in node.get_children():
		find_game_elements(child, elements)

# Call this when sprites change or new sprites are added
func update_sprites():
	active_sprites = []
	find_game_elements(self, active_sprites)
	# Also update the current mouse processing
	var mouse_position = get_viewport().get_mouse_position()
	last_mouse_position = Vector2() # Force update
	_process(0)
