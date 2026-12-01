extends SceneTree

var minimap_activation_count := 0


func _initialize() -> void:
	call_deferred("_run")


func _count_minimap_activation() -> void:
	minimap_activation_count += 1


func _run() -> void:
	var city := OSMCity.new()
	root.add_child(city)
	await process_frame

	if city.road_graph.get_point_count() < 2:
		push_error("The OSM walking network does not contain enough connected road points.")
		quit(1)
		return

	var place := city.find_nearest_place(city.player_spawn_position, 1000.0)
	if place.is_empty():
		push_error("The OSM map did not provide a real place to navigate to.")
		quit(1)
		return

	var destination := city.get_place_world_position(place)
	var route := city.find_route(city.player_spawn_position, destination)
	if route.size() < 2:
		push_error("No OSM walking route connects the player spawn to a real mapped place.")
		quit(1)
		return

	var route_length := 0.0
	for index in range(route.size() - 1):
		route_length += route[index].distance_to(route[index + 1])
	if route_length < city.player_spawn_position.distance_to(destination):
		push_error("The generated road route is shorter than its straight-line distance.")
		quit(1)
		return

	var minimap := OSMMinimap.new()
	minimap.size = Vector2(248, 188)
	minimap.configure(city.map_bounds, city.roads, city.buildings, city.places)
	minimap.update_state(city.player_spawn_position)
	root.add_child(minimap)
	minimap.activated.connect(_count_minimap_activation)

	var click_event := InputEventMouseButton.new()
	click_event.button_index = MOUSE_BUTTON_LEFT
	click_event.pressed = true
	minimap.call("_gui_input", click_event)
	var touch_event := InputEventScreenTouch.new()
	touch_event.pressed = true
	minimap.call("_gui_input", touch_event)
	await process_frame

	if minimap.player_position != city.player_spawn_position:
		push_error("The minimap did not retain the player's real position.")
		quit(1)
		return
	if minimap_activation_count != 2:
		push_error("The minimap did not respond to both mouse and touchscreen taps.")
		quit(1)
		return

	print("OSM navigation test passed: {0} real place, {1} route points, {2} m.".format([
		place.get("name", "OSM place"),
		route.size(),
		roundi(route_length)
	]))
	quit()
