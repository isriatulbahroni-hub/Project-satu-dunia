class_name OSMMinimap
extends Control

const STATIC_LAYER_SCRIPT := preload("res://scripts/osm_minimap_static_layer.gd")

signal activated

var map_bounds := Rect2()
var roads: Array = []
var buildings: Array = []
var places: Array = []
var player_position := Vector3.ZERO
var destination_position := Vector3.ZERO
var route := PackedVector3Array()
var show_destination := false
var vehicle_positions := PackedVector3Array()
var pedestrian_positions := PackedVector3Array()
var _map_scale := 1.0
var _map_offset := Vector2.ZERO
var _static_layer: Control
var _background: ColorRect


func configure(bounds: Rect2, map_roads: Array, map_buildings: Array, map_places: Array) -> void:
	map_bounds = bounds
	roads = map_roads
	buildings = map_buildings
	places = map_places
	mouse_filter = Control.MOUSE_FILTER_STOP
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


func update_state(player: Vector3, destination: Vector3, active_route: PackedVector3Array, active: bool, vehicles := PackedVector3Array(), pedestrians := PackedVector3Array()) -> void:
	player_position = player
	destination_position = destination
	route = active_route
	show_destination = active
	vehicle_positions = vehicles
	pedestrian_positions = pedestrians
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		activated.emit()
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		activated.emit()
		accept_event()


func _draw() -> void:
	if map_bounds.size.x <= 0.0 or map_bounds.size.y <= 0.0:
		return

	var padding := 7.0
	_map_scale = minf((size.x - padding * 2.0) / map_bounds.size.x, (size.y - padding * 2.0) / map_bounds.size.y)
	var drawn_size := map_bounds.size * _map_scale
	_map_offset = (size - drawn_size) * 0.5

	if show_destination and route.size() >= 2:
		var route_points := PackedVector2Array()
		for point in route:
			route_points.append(_map_to_screen(point))
		draw_polyline(route_points, Color("#c4de94"), 2.6, true)
		draw_circle(_map_to_screen(destination_position), 4.0, Color("#f0a35f"))

	for position in vehicle_positions:
		var point := _map_to_screen(position)
		draw_rect(Rect2(point - Vector2(2.2, 1.6), Vector2(4.4, 3.2)), Color("#e08c61"))
	for position in pedestrian_positions:
		draw_circle(_map_to_screen(position), 1.7, Color("#eadbb0"))

	draw_circle(_map_to_screen(player_position), 4.2, Color("#82d7e8"))
	draw_arc(_map_to_screen(player_position), 6.0, 0.0, TAU, 20, Color("#edf5eb"), 1.1, true)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#aebbb2"), false, 1.2)


func _map_to_screen(position: Vector3) -> Vector2:
	return Vector2(
		(position.x - map_bounds.position.x) * _map_scale + _map_offset.x,
		(position.z - map_bounds.position.y) * _map_scale + _map_offset.y
	)
