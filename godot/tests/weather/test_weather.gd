extends SceneTree
## Uji cuaca, jam, matahari, dan bulan (dipindahkan dari test_gameplay_features.gd, G1-A6).
## Isi pemeriksaan tidak diubah; hanya objek yang diuji kini WeatherSystem, bukan main.gd.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game: Node3D = load("res://tests/gameplay_test_driver.gd").new()
	root.add_child(game)
	await process_frame
	var weather: WeatherSystem = game.get("weather")
	if not _require(is_instance_valid(weather), "The game did not create its weather system."):
		quit(1)
		return

	weather.set("weather_source", "OFFLINE")
	weather.call("_apply_weather")
	if not _require(weather.get("weather_status") == "CUACA TIDAK TERSEDIA" and not weather.get("rain").emitting, "Unavailable weather was presented as real weather."):
		quit(1)
		return
	if not _require(weather.call("_format_jakarta_time", 0.0) == "07:00 WIB", "The clock did not convert UTC to Jakarta time."):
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
	var noon_sun: Dictionary = weather.call("_solar_position", jakarta_noon_utc)
	if not _require(float(noon_sun["elevation"]) > 55.0, "Jakarta midday sun was not calculated above the horizon."):
		quit(1)
		return
	weather.call("_update_solar_lighting", jakarta_noon_utc)
	if not _require(weather.get("sun").visible and float(weather.get("sun").light_energy) > 0.5, "Daylight did not illuminate the world."):
		quit(1)
		return
	if not _require(not weather.get("moon").visible, "Moonlight remained active during daytime."):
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
	var new_moon: Dictionary = weather.call("_moon_position", known_new_moon_utc)
	var full_moon: Dictionary = weather.call("_moon_position", known_new_moon_utc + 14.765 * 86400.0)
	if not _require(
		float(new_moon["illumination"]) < 0.02 and float(full_moon["illumination"]) > 0.98,
		"Lunar phase illumination did not distinguish new moon from full moon."
	):
		quit(1)
		return
	weather.call("_update_solar_lighting", known_new_moon_utc)
	var new_moon_ambient := float(weather.get("world_environment").ambient_light_energy)
	weather.call("_update_solar_lighting", known_new_moon_utc + 14.765 * 86400.0)
	if not _require(
		not weather.get("sun").visible
		and weather.get("moon").visible
		and float(weather.get("moon").light_energy) > 0.0
		and float(weather.get("sky_material").get_shader_parameter("moon_strength")) > 0.0,
		"A visible full moon did not illuminate the world and render in the sky."
	):
		quit(1)
		return
	if not _require(
		float(weather.get("world_environment").ambient_light_energy) > new_moon_ambient,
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
	var midnight_sun: Dictionary = weather.call("_solar_position", jakarta_midnight_utc)
	if not _require(float(midnight_sun["elevation"]) < -30.0, "Jakarta midnight sun position was not below the horizon."):
		quit(1)
		return
	weather.call("_update_solar_lighting", jakarta_midnight_utc)
	if not _require(
		not weather.get("sun").visible
		and is_zero_approx(float(weather.get("sun").light_energy))
		and weather.get("moon") is DirectionalLight3D
		and float(weather.get("world_environment").ambient_light_energy) >= 0.5,
		"Nighttime did not switch off the sun or retain moon/ambient lighting."
	):
		quit(1)
		return

	if not _require(
		bool(weather.call("_apply_weather_data", {
			"temperature_2m": 26.9,
			"precipitation": 8.0,
			"weather_code": 95.0
		}, "LIVE"))
		and weather.get("weather_status") == "BADAI PETIR · 26.9°C"
		and weather.get("weather_source") == "LIVE"
		and int(weather.get("weather_index")) == 2
		and weather.get("rain").emitting,
		"Live Open-Meteo data did not apply temperature and storm conditions."
	):
		quit(1)
		return
	if not _require(
		bool(weather.call("_apply_weather_data", {
			"temperature_2m": 24.5,
			"precipitation": 0.0,
			"weather_code": 2.0
		}, "CACHE"))
		and weather.get("weather_status") == "BERAWAN · 24.5°C"
		and weather.get("weather_source") == "CACHE"
		and int(weather.get("weather_index")) == 0
		and not weather.get("rain").emitting,
		"Cached Open-Meteo conditions did not replace the previous weather."
	):
		quit(1)
		return

	print("Weather test passed: unavailable weather, Jakarta clock, solar/lunar lighting, live and cached conditions.")
	quit()


func _require(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		return false
	return true
