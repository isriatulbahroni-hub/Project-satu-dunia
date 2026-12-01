class_name OSMMinimap
extends Control

const STATIC_LAYER_SCRIPT := preload("res://scripts/osm_minimap_static_layer.gd")

signal activated

var map_bounds := Rect2()
var roads: Array = []
var buildings: Array = []
var places: Array = []
var player_position := Vector3.ZERO
var _zoom_scale := 1.0
var _pan_offset := Vector2.ZERO
var _map_scale := 1.0
var _map_offset := Vector2.ZERO
var _static_layer: Control
var _background: ColorRect
var _expanded := false
var _mouse_down := false
var _mouse_moved := false
var _active_touches: Dictionary = {}
var _touch_started_expanded: Dictionary = {}
var _touch_moved: Dictionary = {}


func configure(bounds: Rect2, map_roads: Array, map_buildings: Array, map_places: Array) -> void:
	map_bounds = bounds
	roads = map_roads
	buildings = map_buildings
	places = map_places
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_background = ColorRect.new()
	_background.color = Color("#17201f")
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.z_index = -2
	add_child(_background)
	_static_layer = STATIC_LAYER_SCRIPT.new() as Control
	_static_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_static_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_static_layer.z_index = -1
	_static_layer.call("configure", map_bounds, roads, buildings, places)
	add_child(_static_layer)
	queue_redraw()


func update_state(player: Vector3) -> void:
	player_position = player
	queue_redraw()


func set_map_expanded(expanded: bool) -> void:
	_expanded = expanded


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if _expanded:
					_mouse_down = true
					_mouse_moved = false
				else:
					activated.emit()
				accept_event()
			elif _mouse_down:
				_mouse_down = false
				if not _mouse_moved:
					activated.emit()
				accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom_at(event.position, 1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2)
			accept_event()
	elif event is InputEventMouseMotion and _mouse_down:
		if event.relative.length_squared() > 0.0:
			_mouse_moved = true
			_pan_offset += event.relative
			queue_redraw()
			accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touch_started_expanded[event.index] = _expanded
			_touch_moved[event.index] = false
			_active_touches[event.index] = event.position
			if not _expanded:
				activated.emit()
			accept_event()
		else:
			var should_close := _expanded \
				and bool(_touch_started_expanded.get(event.index, false)) \
				and not bool(_touch_moved.get(event.index, false))
			_active_touches.erase(event.index)
			_touch_started_expanded.erase(event.index)
			_touch_moved.erase(event.index)
			if should_close and _active_touches.is_empty():
				activated.emit()
			accept_event()
	elif event is InputEventScreenDrag and _active_touches.has(event.index):
		var old_positions: Array[Vector2] = []
		for touch_index in _active_touches:
			old_positions.append(_active_touches[touch_index])
		var previous_position: Vector2 = _active_touches[event.index]
		_active_touches[event.index] = event.position
		if previous_position.distance_squared_to(event.position) > 9.0:
			for touch_index in _active_touches:
				_touch_moved[touch_index] = true
		if old_positions.size() >= 2:
			var other_position := previous_position
			for touch_index in _active_touches:
				if touch_index != event.index:
					other_position = _active_touches[touch_index]
					break
			var old_midpoint: Vector2 = (previous_position + other_position) * 0.5
			var new_midpoint: Vector2 = (event.position + other_position) * 0.5
			var old_distance: float = previous_position.distance_to(other_position)
			var new_distance: float = event.position.distance_to(other_position)
			if old_distance > 0.0 and new_distance > 0.0:
				_zoom_at(old_midpoint, new_distance / old_distance)
			_pan_offset += new_midpoint - old_midpoint
		else:
			_pan_offset += event.position - previous_position
		queue_redraw()
		accept_event()


func _draw() -> void:
	if map_bounds.size.x <= 0.0 or map_bounds.size.y <= 0.0:
		return

	_update_map_transform()
	draw_circle(_map_to_screen(player_position), 4.2, Color("#82d7e8"))
	draw_arc(_map_to_screen(player_position), 6.0, 0.0, TAU, 20, Color("#edf5eb"), 1.1, true)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#aebbb2"), false, 1.2)


func _update_map_transform() -> void:
	if map_bounds.size.x <= 0.0 or map_bounds.size.y <= 0.0:
		return
	var padding := 7.0
	_map_scale = minf(
		(size.x - padding * 2.0) / map_bounds.size.x,
		(size.y - padding * 2.0) / map_bounds.size.y
	) * _zoom_scale
	var drawn_size := map_bounds.size * _map_scale
	_map_offset = (size - drawn_size) * 0.5 + _pan_offset
	if is_instance_valid(_static_layer):
		_static_layer.call("set_view_transform", _map_scale, _map_offset)


func _zoom_at(position: Vector2, factor: float) -> void:
	if map_bounds.size.x <= 0.0 or map_bounds.size.y <= 0.0:
		return
	_update_map_transform()
	var map_position := Vector2(
		(position.x - _map_offset.x) / _map_scale + map_bounds.position.x,
		(position.y - _map_offset.y) / _map_scale + map_bounds.position.y
	)
	_zoom_scale = maxf(_zoom_scale * factor, 0.000000001)
	_update_map_transform()
	_pan_offset += position - _map_to_screen(Vector3(map_position.x, 0.0, map_position.y))
	queue_redraw()


func _map_to_screen(position: Vector3) -> Vector2:
	return Vector2(
		(position.x - map_bounds.position.x) * _map_scale + _map_offset.x,
		(position.z - map_bounds.position.y) * _map_scale + _map_offset.y
	)
