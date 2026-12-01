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
	mouse_click.pressed = false
	minimap.call("_gui_input", mouse_click)
	if not _require(not bool(game.get("minimap_expanded")), "A mouse click did not close the expanded minimap."):
		quit(1)
		return

	var wheel_zoom := InputEventMouseButton.new()
	wheel_zoom.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_zoom.pressed = true
	wheel_zoom.position = minimap.size * 0.5
	var zoom_before := float(minimap.get("_zoom_scale"))
	minimap.call("_gui_input", wheel_zoom)
	if not _require(float(minimap.get("_zoom_scale")) > zoom_before, "Mouse-wheel input did not zoom the OSM map."):
		quit(1)
		return
	for _zoom_step in range(35):
		minimap.call("_zoom_at", minimap.size * 0.5, 1.2)
	if not _require(float(minimap.get("_zoom_scale")) > 100.0, "The OSM map imposed an artificial zoom-in ceiling."):
		quit(1)
		return

	var touch_tap := InputEventScreenTouch.new()
	touch_tap.pressed = true
	touch_tap.index = 3
	minimap.call("_gui_input", touch_tap)
	if not _require(bool(game.get("minimap_expanded")), "A touchscreen tap did not open the minimap."):
		quit(1)
		return
	touch_tap.pressed = false
	minimap.call("_gui_input", touch_tap)

	var pinch_first := InputEventScreenTouch.new()
	pinch_first.index = 4
	pinch_first.position = Vector2(100, 100)
	pinch_first.pressed = true
	minimap.call("_gui_input", pinch_first)
	var pinch_second := InputEventScreenTouch.new()
	pinch_second.index = 5
	pinch_second.position = Vector2(200, 100)
	pinch_second.pressed = true
	minimap.call("_gui_input", pinch_second)
	var pinch_zoom_before := float(minimap.get("_zoom_scale"))
	var pinch_drag := InputEventScreenDrag.new()
	pinch_drag.index = 4
	pinch_drag.position = Vector2(70, 100)
	minimap.call("_gui_input", pinch_drag)
	if not _require(float(minimap.get("_zoom_scale")) > pinch_zoom_before, "Two-finger pinch did not zoom the OSM map."):
		quit(1)
		return
	pinch_first.pressed = false
	minimap.call("_gui_input", pinch_first)
	pinch_second.pressed = false
	minimap.call("_gui_input", pinch_second)
	if not _require(bool(game.get("minimap_expanded")), "Ending a pinch unexpectedly closed the map."):
		quit(1)
		return

	touch_tap.pressed = true
	minimap.call("_gui_input", touch_tap)
	touch_tap.pressed = false
	minimap.call("_gui_input", touch_tap)
	if not _require(not bool(game.get("minimap_expanded")), "A touchscreen tap did not close the expanded minimap."):
		quit(1)
		return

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

	var city: OSMCity = game.get("city_map")
	var overpass_response := {
		"elements": [
			{
				"type": "way",
				"id": 101,
				"geometry": [
					{"lat": -6.1875, "lon": 106.8229},
					{"lat": -6.1875, "lon": 106.8231}
				],
				"tags": {"highway": "residential", "name": "Jalan Contoh"}
			},
			{
				"type": "way",
				"id": 202,
				"geometry": [
					{"lat": -6.1876, "lon": 106.8230},
					{"lat": -6.1876, "lon": 106.8231},
					{"lat": -6.1877, "lon": 106.8231},
					{"lat": -6.1877, "lon": 106.8230},
					{"lat": -6.1876, "lon": 106.8230}
				],
				"tags": {
					"building": "commercial",
					"building:levels": "5",
					"roof:shape": "gabled",
					"roof:height": "2.2",
					"roof:colour": "#675648",
					"building:colour": "#b9aa91",
					"building:material": "glass",
					"name": "Gedung Contoh"
				}
			},
			{
				"type": "way",
				"id": 204,
				"geometry": [
					{"lat": -6.1878, "lon": 106.8232},
					{"lat": -6.1878, "lon": 106.8234},
					{"lat": -6.1880, "lon": 106.8234},
					{"lat": -6.1880, "lon": 106.8232},
					{"lat": -6.1878, "lon": 106.8232}
				],
				"tags": {
					"building:part": "yes",
					"height": "22",
					"min_height": "6",
					"roof:shape": "gabled",
					"roof:height": "3",
					"roof:direction": "NE",
					"roof:orientation": "along"
				}
			},
			{
				"type": "node",
				"id": 303,
				"lat": -6.1875,
				"lon": 106.8230,
				"tags": {"shop": "convenience", "name": "Warung Contoh"}
			}
		]
	}
	var normalized_map: Dictionary = city.call("_normalize_overpass_data", overpass_response)
	if not _require(
		normalized_map.get("roads", []).size() == 1
		and normalized_map.get("buildings", []).size() == 2
		and normalized_map.get("places", []).size() == 1
		and is_equal_approx(float(normalized_map["buildings"][0]["height"]), 15.0)
		and normalized_map["buildings"][0]["roof_shape"] == "gabled"
		and is_equal_approx(float(normalized_map["buildings"][0]["roof_height"]), 2.2)
		and normalized_map["buildings"][0]["roof_color"] == "#675648"
		and normalized_map["buildings"][0]["color"] == "#b9aa91"
		and normalized_map["buildings"][0]["material"] == "glass"
		and normalized_map["buildings"][0]["name"] == "Gedung Contoh",
		"Live OSM building tags were not retained with roads, buildings and places."
	):
		quit(1)
		return
	var building_part: Dictionary = normalized_map["buildings"][1]
	if not _require(
		building_part["part"]
		and is_equal_approx(float(building_part["height"]), 22.0)
		and is_equal_approx(float(building_part["min_height"]), 6.0)
		and building_part["roof_shape"] == "gabled"
		and building_part["roof_direction"] == "NE",
		"OSM building-part geometry and vertical/roof metadata were not retained."
	):
		quit(1)
		return

	game.set("weather_source", "OFFLINE")
	game.call("_apply_weather")
	if not _require(game.get("weather_status") == "CUACA TIDAK TERSEDIA" and not game.get("rain").emitting, "Unavailable weather was presented as real weather."):
		quit(1)
		return
	if not _require(game.call("_format_jakarta_time", 0.0) == "07:00 WIB", "The clock did not convert UTC to Jakarta time."):
		quit(1)
		return
	var jakarta_noon_utc := Time.get_unix_time_from_datetime_dict({
		"year": 2026,
		"month": 6,
		"day": 21,
		"hour": 5,
		"minute": 0,
		"second": 0
	})
	var noon_sun: Dictionary = game.call("_solar_position", jakarta_noon_utc)
	if not _require(float(noon_sun["elevation"]) > 55.0, "Jakarta midday sun was not calculated above the horizon."):
		quit(1)
		return
	game.call("_update_solar_lighting", jakarta_noon_utc)
	if not _require(game.get("sun").visible and float(game.get("sun").light_energy) > 0.5, "Daylight did not illuminate the world."):
		quit(1)
		return
	if not _require(not game.get("moon").visible, "Moonlight remained active during daytime."):
		quit(1)
		return

	var known_new_moon_utc := Time.get_unix_time_from_datetime_dict({
		"year": 2000,
		"month": 1,
		"day": 6,
		"hour": 18,
		"minute": 14,
		"second": 0
	})
	var new_moon: Dictionary = game.call("_moon_position", known_new_moon_utc)
	var full_moon: Dictionary = game.call("_moon_position", known_new_moon_utc + 14.765 * 86400.0)
	if not _require(
		float(new_moon["illumination"]) < 0.02 and float(full_moon["illumination"]) > 0.98,
		"Lunar phase illumination did not distinguish new moon from full moon."
	):
		quit(1)
		return
	game.call("_update_solar_lighting", known_new_moon_utc)
	var new_moon_ambient := float(game.get("world_environment").ambient_light_energy)
	game.call("_update_solar_lighting", known_new_moon_utc + 14.765 * 86400.0)
	if not _require(
		not game.get("sun").visible
		and game.get("moon").visible
		and float(game.get("moon").light_energy) > 0.0
		and float(game.get("sky_material").get_shader_parameter("moon_strength")) > 0.0,
		"A visible full moon did not illuminate the world and render in the sky."
	):
		quit(1)
		return
	if not _require(
		float(game.get("world_environment").ambient_light_energy) > new_moon_ambient,
		"Nighttime ambient light did not respond to the lunar phase."
	):
		quit(1)
		return

	var jakarta_midnight_utc := Time.get_unix_time_from_datetime_dict({
		"year": 2026,
		"month": 6,
		"day": 21,
		"hour": 17,
		"minute": 0,
		"second": 0
	})
	var midnight_sun: Dictionary = game.call("_solar_position", jakarta_midnight_utc)
	if not _require(float(midnight_sun["elevation"]) < -30.0, "Jakarta midnight sun position was not below the horizon."):
		quit(1)
		return
	game.call("_update_solar_lighting", jakarta_midnight_utc)
	if not _require(
		not game.get("sun").visible
		and is_zero_approx(float(game.get("sun").light_energy))
		and game.get("moon") is DirectionalLight3D
		and float(game.get("world_environment").ambient_light_energy) >= 0.5,
		"Nighttime did not switch off the sun or retain moon/ambient lighting."
	):
		quit(1)
		return

	if not _require(
		bool(game.call("_apply_weather_data", {
			"temperature_2m": 26.9,
			"precipitation": 8.0,
			"weather_code": 95.0
		}, "LIVE"))
		and game.get("weather_status") == "BADAI PETIR · 26.9°C"
		and game.get("weather_source") == "LIVE"
		and int(game.get("weather_index")) == 2
		and game.get("rain").emitting,
		"Live Open-Meteo data did not apply temperature and storm conditions."
	):
		quit(1)
		return
	if not _require(
		bool(game.call("_apply_weather_data", {
			"temperature_2m": 24.5,
			"precipitation": 0.0,
			"weather_code": 2.0
		}, "CACHE"))
		and game.get("weather_status") == "BERAWAN · 24.5°C"
		and game.get("weather_source") == "CACHE"
		and int(game.get("weather_index")) == 0
		and not game.get("rain").emitting,
		"Cached Open-Meteo conditions did not replace the previous weather."
	):
		quit(1)
		return

	if not _require(not _has_fake_agents(game), "Generated traffic or pedestrian agents are still in the world."):
		quit(1)
		return

	var place := city.find_nearest_place(city.player_spawn_position, 1000.0)
	if not _require(not place.is_empty(), "The real OSM map did not expose a nearby place."):
		quit(1)
		return
	var player: CharacterBody3D = game.get("player")
	player.global_position = city.get_place_world_position(place)
	var action_button: Button = game.get("touch_action_button")
	action_button.emit_signal("pressed")
	var toast: Label = game.get("toast_label")
	if not _require(toast.text.contains(str(place.get("name", ""))) and toast.text.contains("OPENSTREETMAP"), "The mobile info button did not show real OSM place information."):
		quit(1)
		return

	var walking_distance := await _measure_player_travel(game, player, city.player_spawn_position, false)
	var running_distance := await _measure_player_travel(game, player, city.player_spawn_position, true)
	if not _require(walking_distance > 0.5, "Player movement did not advance while walking."):
		quit(1)
		return
	if not _require(running_distance > walking_distance + 0.5, "Running did not move the player faster than walking."):
		quit(1)
		return

	print("Gameplay feature test passed: real OSM place info, live weather, Jakarta day/night, minimap and mobile movement.")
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


func _has_fake_agents(node: Node) -> bool:
	for child in node.get_children():
		if child.name.begins_with("OSM_Traffic_") or child.name.begins_with("OSM_Pedestrian_"):
			return true
		if _has_fake_agents(child):
			return true
	return false


func _require(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		return false
	return true
