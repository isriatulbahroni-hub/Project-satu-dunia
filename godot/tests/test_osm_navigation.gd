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

	var route := city.find_route(city.player_spawn_position, city.delivery_goal_position)
	if route.size() < 2:
		push_error("No OSM walking route connects the player spawn to the delivery destination.")
		quit(1)
		return

	var route_length := 0.0
	for index in range(route.size() - 1):
		route_length += route[index].distance_to(route[index + 1])
	if route_length < city.player_spawn_position.distance_to(city.delivery_goal_position):
		push_error("The generated road route is shorter than its straight-line distance.")
		quit(1)
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 60421
	var walking_routes := 0
	for index in range(7):
		var walking_loop := city.random_loop_route(false, rng, 20.0, 1800.0, city.player_spawn_position, 260.0)
		if walking_loop.size() < 3 or walking_loop[0].distance_to(walking_loop[-1]) > 0.2:
			push_error("The OSM pedestrian network did not provide all nearby agent routes.")
			quit(1)
			return
		walking_routes += 1

	var vehicle_routes := 0
	for index in range(4):
		var vehicle_loop := city.random_loop_route(true, rng, 50.0, 1600.0, city.player_spawn_position, 260.0)
		if vehicle_loop.size() < 3 or vehicle_loop[0].distance_to(vehicle_loop[-1]) > 0.2:
			push_error("The OSM vehicle network did not provide all nearby agent routes.")
			quit(1)
			return
		vehicle_routes += 1

	var nearby_walking_route := city.random_loop_route(false, rng, 20.0, 1800.0, city.player_spawn_position, 35.0)
	if nearby_walking_route.size() < 3 or nearby_walking_route[0].distance_to(city.player_spawn_position) > 35.0:
		push_error("The pedestrian spawn route is not close enough to the player.")
		quit(1)
		return

	var nearby_vehicle_route := city.random_loop_route(true, rng, 50.0, 1600.0, city.player_spawn_position, 35.0)
	if nearby_vehicle_route.size() < 3 or nearby_vehicle_route[0].distance_to(city.player_spawn_position) > 35.0:
		push_error("The vehicle spawn route is not close enough to the player.")
		quit(1)
		return

	var driver = load("res://scripts/main.gd").new()
	var test_material := StandardMaterial3D.new()
	driver.set("agent_rng", rng)
	driver.set("materials", {
		"player_pants": test_material,
		"skin": test_material,
		"dark": test_material,
		"white": test_material,
		"bike": test_material
	})
	var visible_agent: Dictionary = driver.call("_create_moving_agent", nearby_walking_route, 1.0, false, 0)
	var visible_node: Node3D = visible_agent["node"]
	if visible_node.position.distance_to(nearby_walking_route[0]) > 0.01:
		push_error("Agents did not spawn at the nearby start of their routes.")
		quit(1)
		return
	var mover := Node3D.new()
	root.add_child(mover)
	var movement_state := {
		"node": mover,
		"route": PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.08, -10.0), Vector3.ZERO]),
		"route_index": 1,
		"speed": 2.0,
		"legs": [],
		"phase": 0.0
	}
	driver.call("_advance_moving_agent", movement_state, 0.5)
	if absf(mover.position.z + 1.0) > 0.01:
		push_error("OSM agents did not advance along their route.")
		quit(1)
		return
	driver.free()
	mover.queue_free()

	var minimap := OSMMinimap.new()
	minimap.size = Vector2(248, 188)
	minimap.configure(city.map_bounds, city.roads, city.buildings, city.places)
	var vehicle_positions := PackedVector3Array([city.player_spawn_position + Vector3(3.0, 0.0, 0.0)])
	var pedestrian_positions := PackedVector3Array([city.player_spawn_position + Vector3(-3.0, 0.0, 0.0)])
	minimap.update_state(city.player_spawn_position, city.delivery_goal_position, route, true, vehicle_positions, pedestrian_positions)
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
	if minimap.vehicle_positions.size() != 1 or minimap.pedestrian_positions.size() != 1:
		push_error("The minimap did not retain moving agent positions.")
		quit(1)
		return
	if minimap_activation_count != 2:
		push_error("The minimap did not respond to both mouse and touchscreen taps.")
		quit(1)
		return

	print("OSM routes and moving-agent test passed: {0} delivery points, {1} m, {2} pedestrian routes and {3} vehicle routes.".format([
		route.size(),
		roundi(route_length),
		walking_routes,
		vehicle_routes
	]))
	quit()
