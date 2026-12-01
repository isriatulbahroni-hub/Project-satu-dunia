extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var city := OSMCity.new()
	root.add_child(city)
	await process_frame

	if city.facade_window_count < 10000:
		push_error("OSM buildings did not generate enough facade windows.")
		quit(1)
		return
	if city.rooftop_unit_count == 0:
		push_error("OSM tall buildings did not generate any rooftop equipment.")
		quit(1)
		return

	print("OSM building detail test passed: {0} facade windows, {1} rooftop units.".format([
		city.facade_window_count,
		city.rooftop_unit_count
	]))
	quit()
