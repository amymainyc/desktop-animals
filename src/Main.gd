extends Node2D

const TaskbarMonitorScript = preload("res://src/platform/TaskbarMonitor.gd")

@onready var cat: AnimatedSprite2D = $AnimatedSprite2D
@onready var customizer: Window = $CustomizerWindow

var _tray_icon: StatusIndicator = null
var _tray_menu: PopupMenu = null
var _icon_update_timer: Timer = null
var _taskbar_monitor: Node = null

func _ready() -> void:
	# Prevent subwindows from embedding inside the tiny cat window
	get_viewport().gui_embed_subwindows = false

	if DisplayServer.get_name() != "headless":
		var main_win := get_window()
		if main_win != null:
			main_win.transparent_bg = true
			main_win.transparent = true
			main_win.borderless = true
			main_win.always_on_top = true
			main_win.unfocusable = true

	if cat != null and cat.has_signal("customize_requested"):
		cat.customize_requested.connect(_open_customizer)

	# Debounce live icon updates so dragging color pickers stays silky smooth
	_icon_update_timer = Timer.new()
	_icon_update_timer.one_shot = true
	_icon_update_timer.wait_time = 0.15
	_icon_update_timer.name = "IconUpdateTimer"
	add_child(_icon_update_timer)
	_icon_update_timer.timeout.connect(_refresh_app_icons)

	Game.appearance_changed.connect(_on_appearance_changed)

	_taskbar_monitor = TaskbarMonitorScript.new()
	_taskbar_monitor.name = "TaskbarMonitor"
	_taskbar_monitor.taskbar_visibility_changed.connect(Game.set_taskbar_hidden)
	add_child(_taskbar_monitor)

	_setup_status_indicator()
	_refresh_app_icons()

func _on_appearance_changed() -> void:
	if _icon_update_timer != null:
		_icon_update_timer.start()

func _refresh_app_icons() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var face_img := Game.render_cat_face_icon(128)
	if face_img == null:
		return
	DisplayServer.set_icon(face_img)
	if _tray_icon != null:
		_tray_icon.icon = ImageTexture.create_from_image(face_img)

func _setup_status_indicator() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR):
		return

	_tray_menu = PopupMenu.new()
	_tray_menu.name = "TrayMenu"
	_tray_menu.add_item("Customize Cat...", 0)
	_tray_menu.add_item("Reset Position", 1)
	_tray_menu.add_separator()
	_tray_menu.add_item("Quit", 2)
	_tray_menu.id_pressed.connect(_on_tray_menu_id_pressed)
	add_child(_tray_menu)

	_tray_icon = StatusIndicator.new()
	_tray_icon.name = "StatusIndicator"
	_tray_icon.tooltip = "Desktop Cat"
	_tray_icon.pressed.connect(_on_tray_icon_pressed)
	add_child(_tray_icon)
	_tray_icon.menu = _tray_menu.get_path()

func _on_tray_icon_pressed(mouse_button: int, _mouse_position: Vector2i) -> void:
	if mouse_button == MOUSE_BUTTON_LEFT:
		if customizer != null and customizer.visible:
			customizer.hide()
		else:
			_open_customizer()

func _on_tray_menu_id_pressed(id: int) -> void:
	match id:
		0:
			_open_customizer()
		1:
			if cat != null and cat.has_method("reset_position"):
				cat.reset_position()
		2:
			get_tree().quit()

func _open_customizer() -> void:
	if customizer != null and customizer.has_method("open_window"):
		customizer.open_window()
