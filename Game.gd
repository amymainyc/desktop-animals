extends Node2D

var SPRITE_SIZE = 32
var CAT_HEIGHT = 18

func _ready():
	print("Game is ready")
	# Call the function to update mouse passthrough
	call_deferred("_update_mouse_passthrough")

func _update_mouse_passthrough():
	# Wait until we're sure the scene is ready
	await get_tree().process_frame
	
	# Initial setup
	var elements = []
	find_game_elements(self, elements)
	for element in elements:
		element = element as AnimatedSprite2D
		var sprite_pos = element.global_position
		_calculate_passthrough_areas(sprite_pos.x, sprite_pos.y)

func _calculate_passthrough_areas(x, y):
	# Create an empty array of Vector2 points
	var points = PackedVector2Array()
	points.append(Vector2(x - SPRITE_SIZE, y - CAT_HEIGHT))
	points.append(Vector2(x - SPRITE_SIZE, y + SPRITE_SIZE))
	points.append(Vector2(x + SPRITE_SIZE, y + SPRITE_SIZE))
	points.append(Vector2(x + SPRITE_SIZE, y - CAT_HEIGHT))
	
	# Set the points for mouse passthrough
	if points.size() > 0:
		DisplayServer.window_set_mouse_passthrough(points)
	
	

func find_game_elements(node, elements):
	# Find all ColorRect nodes (or whatever your game elements are)
	if node is AnimatedSprite2D:
		elements.append(node)
	
	# Recursively check all children
	for child in node.get_children():
		find_game_elements(child, elements)
