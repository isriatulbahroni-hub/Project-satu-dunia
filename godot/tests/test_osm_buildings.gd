extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var city := OSMCity.new()
	root.add_child(city)
	await process_frame

	if city.rendered_building_count < 1000:
		push_error("OSM building footprints were not rendered.")
		quit(1)
		return
	if city.facade_window_count != 0 or city.rooftop_unit_count != 0 or city.stepped_building_count != 0 or city.mosque_dome_count != 0:
		push_error("Buildings contain architectural details that were not present in the OSM data.")
		quit(1)
		return
	if city.call("_building_roof_shape", "") != "flat":
		push_error("An untagged building was given an invented roof shape.")
		quit(1)
		return
	if city.call("_building_roof_shape", "gabled") != "gabled":
		push_error("A roof shape tagged in OSM was not used.")
		quit(1)
		return
	if not is_equal_approx(float(city.call("_roof_direction_degrees", "NE")), 45.0):
		push_error("OSM roof orientation was not interpreted.")
		quit(1)
		return

	var data: Dictionary = city.call("_normalize_overpass_data", {
		"elements": [
			{
				"type": "way",
				"id": 9000,
				"geometry": [
					{"lat": -6.1878, "lon": 106.8232},
					{"lat": -6.1877, "lon": 106.8232}
				],
				"tags": {"highway": "residential"}
			},
			{
				"type": "way",
				"id": 9001,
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
			}
		]
	})
	var part: Dictionary = data["buildings"][0]
	if not part.get("part", false) \
		or not is_equal_approx(float(part.get("height", 0.0)), 22.0) \
		or not is_equal_approx(float(part.get("min_height", 0.0)), 6.0) \
		or part.get("roof_shape", "") != "gabled" \
		or part.get("roof_direction", "") != "NE":
		push_error("OSM building-part dimensions and roof tags were not preserved.")
		quit(1)
		return

	print("OSM building data test passed: {0} footprints, {1} tagged parts and no invented roof/facade features.".format([
		city.rendered_building_count,
		city.building_part_count
	]))
	quit()
