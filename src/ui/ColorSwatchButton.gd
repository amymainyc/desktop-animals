extends Button

signal color_changed(color: Color)

var _swatch: ColorRect = null
var _color: Color = Color.WHITE

var color: Color:
	get:
		return _color
	set(value):
		_color = Color(value.r, value.g, value.b, 1.0)
		if _swatch != null:
			_swatch.color = _color

func _init() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	add_child(margin)

	_swatch = ColorRect.new()
	_swatch.color = _color
	_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_swatch)
