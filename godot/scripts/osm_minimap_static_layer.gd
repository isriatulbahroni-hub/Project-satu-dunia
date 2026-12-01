extends Control

var map_bounds := Rect2()
var roads: Array = []
var buildings: Array = []
var places: Array = []
var _map_scale := 1.0
var _map_offset := Vector2.ZERO


func configure(bounds: Rect2, map_roads: Array, map_buildings: Array, map_places: Array) -> void:
	map_bounds = bounds
	roads = map_roads
	buildings = map_buildings
	places = map_places
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if map_bounds.size.x <= 0.0 or map_bounds.size.y <= 0.0:
		return

	var padding := 7.0
	_map_scale = minf((size.x - padding * 2.0) / map_bounds.size.x, (size.y - padding * 2.0) / map_bounds.size.y)
	var drawn_size := map_bounds.size * _map_scale
	_map_offset = (size - drawn_size) * 0.5

	for building in buildings:
		var points := _feature_points(building)
		if points.size() >= 3:
			draw_colored_polygon(points, Color("#555f5d"))

	for road in roads:
		var points := _feature_points(road)
		if points.size() >= 2:
			var color := Color("#a7aaa0") if road.get("type") in ["primary", "secondary", "tertiary", "trunk"] else Color("#858d88")
			var line_width := 1.4 if road.get("type") in ["primary", "trunk"] else 0.8
			draw_polyline(points, color, line_width, true)

	for place in places:
		var point := _map_to_screen(_place_world_position(place))
		var color := Color("#f0a35f") if place.get("kind") == "fuel" else Color("#d3c77a")
		draw_circle(point, 2.4, color)


func _feature_points(feature: Dictionary) -> PackedVector2Array:
	var points := PackedVector2Array()
	for item in feature.get("points", []):
		if item is Array and item.size() >= 2:
			points.append(_map_to_screen(Vector3(float(item[0]), 0.0, float(item[1]))))
	return points


func _place_world_position(place: Dictionary) -> Vector3:
	var position: Array = place.get("position", [0.0, 0.0])
	return Vector3(float(position[0]), 0.0, float(position[1]))


func _map_to_screen(position: Vector3) -> Vector2:
	return Vector2(
		(position.x - map_bounds.position.x) * _map_scale + _map_offset.x,
		(position.z - map_bounds.position.y) * _map_scale + _map_offset.y
	)
