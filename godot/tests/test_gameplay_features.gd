extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game: Node3D = load("res://tests/gameplay_test_driver.gd").new()
	root.add_child(game)
	await process_frame

	var minimap: OSMMinimap = game.get("minimap")
	if not _require(is_instance_valid(minimap), "The game did not create its minimap."):
		quit(1)
		return

	var initial_minimap_size: Vector2 = minimap.size
	game.call("_toggle_minimap")
	if not _require(bool(game.get("minimap_expanded")) and minimap.size.x > initial_minimap_size.x, "The minimap did not expand."):
		quit(1)
		return

	var mouse_click := InputEventMouseButton.new()
	mouse_click.button_index = MOUSE_BUTTON_LEFT
	mouse_click.pressed = true
	minimap.call("_gui_input", mouse_click)
	if not _require(not bool(game.get("minimap_expanded")), "A mouse click did not close the expanded minimap."):
		quit(1)
		return

	var touch_tap := InputEventScreenTouch.new()
	touch_tap.pressed = true
	minimap.call("_gui_input", touch_tap)
	if not _require(bool(game.get("minimap_expanded")), "A touchscreen tap did not open the minimap."):
		quit(1)
		return
	minimap.call("_gui_input", touch_tap)

	var mobile_layer := CanvasLayer.new()
	game.add_child(mobile_layer)
	game.call("_build_mobile_controls", mobile_layer)
	game.set("touch_controls_enabled", true)
	game.call("_layout_mobile_controls", Vector2(640, 1136), 1.0)

	var run_button: Button = game.get("touch_run_button")
	run_button.button_pressed = true
	if not _require(bool(game.get("mobile_run_pressed")) and run_button.text == "LARI ON", "The mobile run toggle did not activate or show its state."):
		quit(1)
		return
	run_button.button_pressed = false
	if not _require(not bool(game.get("mobile_run_pressed")), "The mobile run toggle did not turn off."):
		quit(1)
		return

	var joystick_center: Vector2 = game.get("joystick_center")
	var joystick_touch := InputEventScreenTouch.new()
	joystick_touch.index = 4
	joystick_touch.pressed = true
	joystick_touch.position = joystick_center + Vector2(35, 0)
	game.call("_handle_mobile_touch", joystick_touch)
	var move_direction: Vector2 = game.get("touch_move_direction")
	if not _require(move_direction.x > 0.5, "The mobile joystick did not register a touch."):
		quit(1)
		return

	var joystick_drag := InputEventScreenDrag.new()
	joystick_drag.index = 4
	joystick_drag.position = joystick_center + Vector2(0, -35)
	game.call("_handle_mobile_touch", joystick_drag)
	move_direction = game.get("touch_move_direction")
	if not _require(move_direction.y < -0.5, "The mobile joystick did not register a drag."):
		quit(1)
		return

	joystick_touch.pressed = false
	game.call("_handle_mobile_touch", joystick_touch)
	move_direction = game.get("touch_move_direction")
	if not _require(move_direction == Vector2.ZERO, "The mobile joystick did not reset after touch release."):
		quit(1)
		return

	game.set("weather_index", 2)
	var weather_key := InputEventKey.new()
	weather_key.keycode = KEY_T
	weather_key.pressed = true
	game.call("_input", weather_key)
	if not _require(game.get("weather_status") == "CERAH · 31°C" and not game.get("rain").emitting, "The clear-weather control failed."):
		quit(1)
		return
	game.call("_input", weather_key)
	if not _require(game.get("weather_status") == "HUJAN RINGAN · 28°C" and game.get("rain").emitting, "The light-rain control failed."):
		quit(1)
		return
	game.call("_input", weather_key)
	if not _require(game.get("weather_status") == "HUJAN LEBAT · 25°C" and game.get("rain").emitting, "The heavy-rain control failed."):
		quit(1)
		return

	game.set("money", 20000)
	game.set("hunger", 50.0)
	game.call("_buy_food")
	if not _require(int(game.get("money")) == 12000 and is_equal_approx(float(game.get("hunger")), 95.0), "Buying food did not update money and hunger."):
		quit(1)
		return

	var player: CharacterBody3D = game.get("player")
	var city: OSMCity = game.get("city_map")
	var walking_distance := await _measure_player_travel(game, player, city.player_spawn_position, false)
	var running_distance := await _measure_player_travel(game, player, city.player_spawn_position, true)
	if not _require(walking_distance > 0.5, "Player movement did not advance while walking."):
		quit(1)
		return
	if not _require(running_distance > walking_distance + 0.5, "Running did not move the player faster than walking."):
		quit(1)
		return

	var pedestrians: Array = game.get("pedestrians")
	var pedestrian: Dictionary = pedestrians[0]
	var pedestrian_node: Node3D = pedestrian["node"]
	var pedestrian_start := pedestrian_node.global_position
	for _frame in range(8):
		await physics_frame
	if not _require(pedestrian_node.global_position.distance_to(pedestrian_start) > 0.05, "Pedestrian movement did not advance on physics frames."):
		quit(1)
		return

	game.set("job_active", false)
	game.set("job_completed", false)
	var bike: Node3D = game.get("delivery_bike")
	player.global_position = bike.global_position
	player.velocity = Vector3.ZERO
	game.set("food_shop_position", bike.global_position + Vector3(1000, 0, 1000))
	var action_button: Button = game.get("touch_action_button")
	action_button.emit_signal("pressed")
	if not _require(bool(game.get("job_active")) and game.get("delivery_route").size() >= 2, "The action button did not start a courier job with a route."):
		quit(1)
		return

	game.call("_update_minimap")
	if not _require(minimap.show_destination and minimap.route.size() >= 2, "The active courier route was not displayed on the minimap."):
		quit(1)
		return

	var money_before_delivery: int = game.get("money")
	player.global_position = city.delivery_goal_position
	player.velocity = Vector3.ZERO
	game.set("touch_move_direction", Vector2.ZERO)
	for _frame in range(3):
		await physics_frame
	if not _require(bool(game.get("job_completed")) and int(game.get("money")) == money_before_delivery + 25000, "Delivering the order did not complete the job and award payment."):
		quit(1)
		return

	print("Gameplay feature test passed: map, mobile controls, movement, weather, food, courier route, delivery and payment.")
	quit()


func _measure_player_travel(game: Node3D, player: CharacterBody3D, start: Vector3, running: bool) -> float:
	player.global_position = start
	player.velocity = Vector3.ZERO
	game.set("mobile_run_pressed", running)
	game.set("touch_move_direction", Vector2(0, -1))
	for _frame in range(36):
		await physics_frame
	game.set("touch_move_direction", Vector2.ZERO)
	game.set("mobile_run_pressed", false)
	return player.global_position.distance_to(start)


func _require(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		return false
	return true
