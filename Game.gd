extends Node2D

var SPRITE_SIZE = 32
var CAT_HEIGHT = 9 # height above center
var CAT_WIDTH = 14 # width from center

func _ready():
	print("Game is ready")

func _calculate_passthrough_area(sprite: AnimatedSprite2D):
	# Create an empty array of Vector2 points
	var points = PackedVector2Array()
	var x = sprite.position.x
	var y = sprite.position.y
	var sx = sprite.scale.x
	var sy = sprite.scale.y
	points.append(Vector2(x - CAT_WIDTH * sx, y - CAT_HEIGHT * sy))
	points.append(Vector2(x - CAT_WIDTH * sx, y + SPRITE_SIZE/2. * sy))
	points.append(Vector2(x + CAT_WIDTH * sx, y + SPRITE_SIZE/2. * sy))
	points.append(Vector2(x + CAT_WIDTH * sx, y - CAT_HEIGHT * sy))
	
	# Set the points for mouse passthrough
	if points.size() > 0:
		DisplayServer.window_set_mouse_passthrough(points)

