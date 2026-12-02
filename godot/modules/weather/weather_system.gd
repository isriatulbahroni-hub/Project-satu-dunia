extends Node
class_name WeatherSystem
## Modul cuaca, waktu, matahari/bulan, hujan, dan langit (G1-A6).
## Pemindahan murni dari scripts/main.gd: isi fungsi tidak diubah.
## Penghubung ke host (main.gd): sinyal toast_requested, serta label status/jam
## yang diisi host setelah HUD dibuat.

signal toast_requested(text: String)

const WEATHER_CACHE_PATH := "user://jakarta_weather_cache.json"
const WEATHER_API_URL := "https://api.open-meteo.com/v1/forecast?latitude=-6.186&longitude=106.823&current=temperature_2m,precipitation,weather_code&timezone=Asia%2FJakarta"
const WEATHER_REFRESH_SECONDS := 900.0
const WEATHER_REQUEST_TIMEOUT := 8.0
const JAKARTA_UTC_OFFSET_SECONDS := 7 * 60 * 60
const JAKARTA_LATITUDE := -6.186
const JAKARTA_LONGITUDE := 106.823
const SOLAR_REFRESH_SECONDS := 60.0
const SKY_SHADER := preload("res://modules/weather/shaders/jakarta_sky.gdshader")

var rain: CPUParticles3D
var world_environment: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_material: ShaderMaterial
var status_label: Label
var clock_label: Label
var clock_elapsed := 0.0
var weather_elapsed := 0.0
var solar_elapsed := 0.0
var weather_index := 0
var weather_status := "CUACA TIDAK TERSEDIA"
var weather_condition := ""
var weather_temperature := 0.0
var weather_source := "OFFLINE"
var weather_request_in_progress := false


func _ready() -> void:
	set_process(false)


func _show_toast(text: String) -> void:
	toast_requested.emit(text)


func _process(delta: float) -> void:
	clock_elapsed += delta
	weather_elapsed += delta
	solar_elapsed += delta

	if clock_elapsed >= 1.0:
		clock_elapsed = 0.0
		_update_clock_label()

	if solar_elapsed >= SOLAR_REFRESH_SECONDS:
		solar_elapsed = 0.0
		_update_solar_lighting(Time.get_unix_time_from_system())

	if weather_elapsed >= WEATHER_REFRESH_SECONDS:
		weather_elapsed = 0.0
		_refresh_live_weather()


func _create_environment() -> void:
	world_environment = Environment.new()
	world_environment.background_mode = Environment.BG_SKY
	world_environment.background_color = Color("#778286")
	var sky := Sky.new()
	sky_material = ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	sky.sky_material = sky_material
	world_environment.sky = sky
	world_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world_environment.ambient_light_color = Color("#9aa4a2")
	world_environment.ambient_light_energy = 0.7
	world_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_environment.fog_enabled = true
	world_environment.fog_light_color = Color("#778286")
	world_environment.fog_density = 0.009

	var world := WorldEnvironment.new()
	world.environment = world_environment
	add_child(world)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -28, 0)
	sun.light_color = Color("#f0bd86")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0 if OS.has_feature("web") else 100.0
	add_child(sun)

	moon = DirectionalLight3D.new()
	moon.light_color = Color("#b7c9e8")
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 55.0 if OS.has_feature("web") else 75.0
	moon.visible = false
	add_child(moon)


func _build_rain() -> void:
	rain = CPUParticles3D.new()
	rain.amount = 55 if OS.has_feature("web") else 350
	rain.lifetime = 1.7
	rain.emitting = false
	rain.direction = Vector3(0.12, -1, 0.08)
	rain.spread = 5
	rain.gravity = Vector3(0, -9.8, 0)
	rain.initial_velocity_min = 10
	rain.initial_velocity_max = 14
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(17, 8, 23)
	var drop := QuadMesh.new()
	drop.size = Vector2(0.035, 0.3) if OS.has_feature("web") else Vector2(0.025, 0.22)
	rain.mesh = drop
	var drop_material := StandardMaterial3D.new()
	drop_material.albedo_color = Color(0.75, 0.84, 0.88, 0.55)
	drop_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain.material_override = drop_material
	add_child(rain)


func _cycle_weather() -> void:
	if weather_request_in_progress:
		_show_toast("Cuaca sedang diperbarui.")
		return
	_show_toast("Memperbarui cuaca Jakarta…")
	_refresh_live_weather(true)


func _apply_weather() -> void:
	if weather_source not in ["LIVE", "CACHE"]:
		rain.emitting = false
		weather_status = "CUACA TIDAK TERSEDIA"
	else:
		match weather_index:
			0:
				rain.emitting = false
			1:
				rain.amount = 55 if OS.has_feature("web") else 350
				rain.emitting = true
			2:
				rain.amount = 95 if OS.has_feature("web") else 700
				rain.emitting = true
		weather_status = "%s · %.1f°C" % [weather_condition, weather_temperature]

	weather_elapsed = 0.0
	_update_solar_lighting(Time.get_unix_time_from_system())
	_update_status_label()


func _solar_position(unix_time: float) -> Dictionary:
	var local_time := Time.get_datetime_dict_from_unix_time(unix_time + JAKARTA_UTC_OFFSET_SECONDS)
	var month_days := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	var year := int(local_time.year)
	if year % 4 == 0 and (year % 100 != 0 or year % 400 == 0):
		month_days[1] = 29
	var day_of_year := int(local_time.day)
	for month in range(1, int(local_time.month)):
		day_of_year += month_days[month - 1]

	var days_in_year := 366.0 if month_days[1] == 29 else 365.0
	var local_hour := float(local_time.hour) + float(local_time.minute) / 60.0 + float(local_time.second) / 3600.0
	var gamma := TAU / days_in_year * (float(day_of_year - 1) + (local_hour - 12.0) / 24.0)
	var equation_of_time := 229.18 * (
		0.000075
		+ 0.001868 * cos(gamma)
		- 0.032077 * sin(gamma)
		- 0.014615 * cos(2.0 * gamma)
		- 0.040849 * sin(2.0 * gamma)
	)
	var declination := (
		0.006918
		- 0.399912 * cos(gamma)
		+ 0.070257 * sin(gamma)
		- 0.006758 * cos(2.0 * gamma)
		+ 0.000907 * sin(2.0 * gamma)
		- 0.002697 * cos(3.0 * gamma)
		+ 0.00148 * sin(3.0 * gamma)
	)
	var local_minutes := float(local_time.hour * 60 + local_time.minute)
	var solar_minutes := fposmod(local_minutes + equation_of_time + 4.0 * JAKARTA_LONGITUDE - 60.0 * 7.0, 1440.0)
	var hour_angle := deg_to_rad(solar_minutes / 4.0 - 180.0)
	var latitude := deg_to_rad(JAKARTA_LATITUDE)
	var cosine_zenith := clampf(
		sin(latitude) * sin(declination) + cos(latitude) * cos(declination) * cos(hour_angle),
		-1.0,
		1.0
	)
	var zenith := acos(cosine_zenith)
	var azimuth := 180.0
	var sine_zenith := sin(zenith)
	if absf(sine_zenith) > 0.000001:
		var cosine_azimuth := clampf(
			(sin(latitude) * cos(zenith) - sin(declination)) / (cos(latitude) * sine_zenith),
			-1.0,
			1.0
		)
		azimuth = rad_to_deg(acos(cosine_azimuth))
		if hour_angle > 0.0:
			azimuth = 360.0 - azimuth
	return {
		"elevation": rad_to_deg(PI * 0.5 - zenith),
		"azimuth": azimuth
	}


func _moon_position(unix_time: float) -> Dictionary:
	var julian_day := 2440587.5 + unix_time / 86400.0
	var days_since_2000 := julian_day - 2451543.5
	var ascending_node := deg_to_rad(125.1228 - 0.0529538083 * days_since_2000)
	var inclination := deg_to_rad(5.1454)
	var periapsis := deg_to_rad(318.0634 + 0.1643573223 * days_since_2000)
	var eccentricity := 0.0549
	var mean_anomaly := deg_to_rad(fposmod(115.3654 + 13.0649929509 * days_since_2000, 360.0))
	var eccentric_anomaly := mean_anomaly + eccentricity * sin(mean_anomaly) * (1.0 + eccentricity * cos(mean_anomaly))
	var orbital_x := cos(eccentric_anomaly) - eccentricity
	var orbital_y := sqrt(1.0 - eccentricity * eccentricity) * sin(eccentric_anomaly)
	var true_anomaly := atan2(orbital_y, orbital_x)
	var orbital_radius := sqrt(orbital_x * orbital_x + orbital_y * orbital_y)
	var longitude_from_node := true_anomaly + periapsis
	var ecliptic_x := orbital_radius * (
		cos(ascending_node) * cos(longitude_from_node)
		- sin(ascending_node) * sin(longitude_from_node) * cos(inclination)
	)
	var ecliptic_y := orbital_radius * (
		sin(ascending_node) * cos(longitude_from_node)
		+ cos(ascending_node) * sin(longitude_from_node) * cos(inclination)
	)
	var ecliptic_z := orbital_radius * sin(longitude_from_node) * sin(inclination)
	var moon_longitude := atan2(ecliptic_y, ecliptic_x)
	var obliquity := deg_to_rad(23.4393 - 3.563e-7 * days_since_2000)
	var equatorial_y := ecliptic_y * cos(obliquity) - ecliptic_z * sin(obliquity)
	var equatorial_z := ecliptic_y * sin(obliquity) + ecliptic_z * cos(obliquity)
	var right_ascension := atan2(equatorial_y, ecliptic_x)
	var declination := atan2(equatorial_z, sqrt(ecliptic_x * ecliptic_x + equatorial_y * equatorial_y))

	var solar_days := julian_day - 2451543.5
	var solar_periapsis := deg_to_rad(282.9404 + 4.70935e-5 * solar_days)
	var solar_anomaly := deg_to_rad(fposmod(356.0470 + 0.9856002585 * solar_days, 360.0))
	var solar_eccentricity := 0.016709 - 1.151e-9 * solar_days
	var solar_eccentric_anomaly := solar_anomaly + solar_eccentricity * sin(solar_anomaly) * (1.0 + solar_eccentricity * cos(solar_anomaly))
	var solar_x := cos(solar_eccentric_anomaly) - solar_eccentricity
	var solar_y := sqrt(1.0 - solar_eccentricity * solar_eccentricity) * sin(solar_eccentric_anomaly)
	var solar_longitude := atan2(solar_y, solar_x) + solar_periapsis
	var elongation := wrapf(moon_longitude - solar_longitude, -PI, PI)
	var illumination := (1.0 - cos(elongation)) * 0.5

	var sidereal_degrees := fposmod(
		280.46061837 + 360.98564736629 * (julian_day - 2451545.0) + JAKARTA_LONGITUDE,
		360.0
	)
	var hour_angle := wrapf(deg_to_rad(sidereal_degrees) - right_ascension, -PI, PI)
	var latitude := deg_to_rad(JAKARTA_LATITUDE)
	var cosine_zenith := clampf(
		sin(latitude) * sin(declination) + cos(latitude) * cos(declination) * cos(hour_angle),
		-1.0,
		1.0
	)
	var elevation := PI * 0.5 - acos(cosine_zenith)
	var east := -cos(declination) * sin(hour_angle)
	var north := sin(declination) * cos(latitude) - cos(declination) * sin(latitude) * cos(hour_angle)
	var azimuth := fposmod(rad_to_deg(atan2(east, north)), 360.0)
	return {
		"elevation": rad_to_deg(elevation),
		"azimuth": azimuth,
		"illumination": clampf(illumination, 0.0, 1.0)
	}


func _update_solar_lighting(unix_time: float) -> void:
	var solar := _solar_position(unix_time)
	var lunar := _moon_position(unix_time)
	var elevation: float = solar["elevation"]
	var azimuth: float = solar["azimuth"]
	var daylight := clampf((elevation + 6.0) / 18.0, 0.0, 1.0)
	daylight = daylight * daylight * (3.0 - 2.0 * daylight)
	var moon_elevation: float = lunar["elevation"]
	var moon_illumination: float = lunar["illumination"]
	var weather_factor := 1.0
	var moon_weather_factor := 1.0
	if weather_source in ["LIVE", "CACHE"]:
		if weather_index == 2:
			weather_factor = 0.48
			moon_weather_factor = 0.35
		elif weather_index == 1:
			weather_factor = 0.7
			moon_weather_factor = 0.6
		elif weather_condition == "BERAWAN":
			weather_factor = 0.84
			moon_weather_factor = 0.72

	sun.rotation_degrees = Vector3(-elevation, 180.0 - azimuth, 0.0)
	sun.visible = daylight > 0.01
	sun.light_energy = 1.35 * daylight * weather_factor
	sun.light_color = Color("#f6c99b").lerp(Color("#fff0d3"), daylight)
	moon.rotation_degrees = Vector3(-moon_elevation, 180.0 - float(lunar["azimuth"]), 0.0)
	moon.visible = daylight < 0.01 and moon_elevation > 0.0 and moon_illumination > 0.01
	moon.light_energy = 0.24 * moon_illumination * clampf(moon_elevation / 24.0, 0.0, 1.0) * moon_weather_factor
	var moon_azimuth_radians := deg_to_rad(float(lunar["azimuth"]))
	var moon_elevation_radians := deg_to_rad(moon_elevation)
	var sun_azimuth_radians := deg_to_rad(azimuth)
	var sun_elevation_radians := deg_to_rad(elevation)
	var moon_direction := Vector3(
		sin(moon_azimuth_radians) * cos(moon_elevation_radians),
		sin(moon_elevation_radians),
		-cos(moon_azimuth_radians) * cos(moon_elevation_radians)
	)
	var sun_direction := Vector3(
		sin(sun_azimuth_radians) * cos(sun_elevation_radians),
		sin(sun_elevation_radians),
		-cos(sun_azimuth_radians) * cos(sun_elevation_radians)
	)
	var moon_horizon_factor := clampf((moon_elevation + 6.0) / 24.0, 0.0, 1.0)
	var moon_ambient := moon_illumination * moon_horizon_factor * moon_weather_factor
	sky_material.set_shader_parameter("daylight", daylight)
	sky_material.set_shader_parameter("sun_strength", daylight)
	sky_material.set_shader_parameter("sun_direction", sun_direction)
	sky_material.set_shader_parameter("moon_strength", moon_ambient * (1.0 - daylight))
	sky_material.set_shader_parameter("moon_direction", moon_direction)
	world_environment.background_color = Color("#23324a").lerp(Color("#91a3a2"), daylight)
	world_environment.ambient_light_color = Color("#9baac0").lerp(Color("#c1bba4"), daylight)
	world_environment.ambient_light_energy = lerpf(0.75 + 0.2 * moon_ambient, 0.9, daylight)
	world_environment.fog_light_color = world_environment.background_color
	world_environment.fog_density = lerpf(0.009, 0.003, daylight)


func _load_weather_cache() -> void:
	if not FileAccess.file_exists(WEATHER_CACHE_PATH):
		return
	var file := FileAccess.open(WEATHER_CACHE_PATH, FileAccess.READ)
	if file == null:
		push_warning("Cache cuaca tidak dapat dibuka; memakai kondisi cadangan.")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or typeof(parsed.get("current", null)) != TYPE_DICTIONARY:
		push_warning("Cache cuaca rusak; memakai kondisi cadangan.")
		return
	if not _apply_weather_data(parsed["current"], "CACHE"):
		push_warning("Isi cache cuaca tidak valid; memakai kondisi cadangan.")


func _refresh_live_weather(show_result := false) -> void:
	if weather_request_in_progress or DisplayServer.get_name() == "headless":
		return
	weather_request_in_progress = true
	var request := HTTPRequest.new()
	request.timeout = WEATHER_REQUEST_TIMEOUT
	add_child(request)
	var error := request.request(WEATHER_API_URL)
	if error != OK:
		request.queue_free()
		weather_request_in_progress = false
		push_warning("Permintaan cuaca live gagal dimulai: " + error_string(error))
		if show_result:
			_show_toast("Cuaca live tidak tersedia · " + weather_source)
		return

	var response: Array = await request.request_completed
	request.queue_free()
	weather_request_in_progress = false
	if int(response[0]) != HTTPRequest.RESULT_SUCCESS or int(response[1]) != 200:
		push_warning("Cuaca live tidak tersedia (HTTP %d); mempertahankan %s." % [int(response[1]), weather_source])
		if show_result:
			_show_toast("Cuaca live tidak tersedia · " + weather_source)
		return

	var parsed: Variant = JSON.parse_string((response[3] as PackedByteArray).get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY or typeof(parsed.get("current", null)) != TYPE_DICTIONARY:
		push_warning("Respons cuaca live tidak valid; mempertahankan " + weather_source + ".")
		if show_result:
			_show_toast("Respons cuaca tidak valid · " + weather_source)
		return
	if not _apply_weather_data(parsed["current"], "LIVE"):
		push_warning("Data kondisi cuaca live tidak lengkap; mempertahankan " + weather_source + ".")
		if show_result:
			_show_toast("Data cuaca tidak lengkap · " + weather_source)
		return

	var cache := FileAccess.open(WEATHER_CACHE_PATH, FileAccess.WRITE)
	if cache == null:
		push_warning("Cache cuaca tidak dapat disimpan: " + error_string(FileAccess.get_open_error()))
	else:
		cache.store_string(JSON.stringify({
			"fetched_at": Time.get_unix_time_from_system(),
			"current": parsed["current"]
		}))
	if show_result:
		_show_toast("Cuaca terbaru · " + weather_status)


func _apply_weather_data(current: Dictionary, source: String) -> bool:
	var temperature: Variant = current.get("temperature_2m", null)
	var code: Variant = current.get("weather_code", null)
	var precipitation: Variant = current.get("precipitation", null)
	if typeof(temperature) not in [TYPE_FLOAT, TYPE_INT] \
		or typeof(code) not in [TYPE_FLOAT, TYPE_INT] \
		or typeof(precipitation) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var code_value := float(code)
	if not is_equal_approx(code_value, roundf(code_value)):
		return false

	weather_temperature = float(temperature)
	weather_condition = _weather_condition_name(roundi(code_value))
	weather_index = _weather_visual_index(roundi(code_value), float(precipitation))
	weather_source = source
	_apply_weather()
	return true


func _weather_visual_index(code: int, precipitation: float) -> int:
	if code in [65, 67, 82, 86, 95, 96, 99] or precipitation >= 7.0:
		return 2
	if code in [51, 53, 55, 56, 57, 61, 63, 66, 80, 81, 85] or precipitation > 0.0:
		return 1
	return 0


func _weather_condition_name(code: int) -> String:
	match code:
		0:
			return "CERAH"
		1, 2, 3:
			return "BERAWAN"
		45, 48:
			return "BERKABUT"
		51, 53, 55, 56, 57:
			return "GERIMIS"
		61, 80, 81:
			return "HUJAN RINGAN"
		63:
			return "HUJAN SEDANG"
		65, 66, 67, 82, 85, 86:
			return "HUJAN LEBAT"
		95, 96, 99:
			return "BADAI PETIR"
		_:
			return "CUACA BERUBAH"


func _update_status_label() -> void:
	if is_instance_valid(status_label):
		status_label.text = weather_status + " · " + weather_source


func _update_clock_label() -> void:
	if is_instance_valid(clock_label):
		clock_label.text = _format_jakarta_time(Time.get_unix_time_from_system())


func _format_jakarta_time(unix_time: float) -> String:
	var jakarta_time := Time.get_datetime_dict_from_unix_time(unix_time + JAKARTA_UTC_OFFSET_SECONDS)
	return "%02d:%02d WIB" % [jakarta_time.hour, jakarta_time.minute]
