class_name OSMCity
extends Node3D

signal map_data_ready

const MAP_DATA_PATH := "res://data/central_jakarta_map.json"
const MAP_CACHE_PATH := "user://central_jakarta_map_cache.json"
const MAP_CACHE_MAX_AGE := 21600.0
const MAP_CACHE_SCHEMA_VERSION := 2
const MAP_REQUEST_TIMEOUT := 12.0
const MAP_API_URL := "https://overpass.openstreetmap.fr/api/interpreter"
const MAP_BOUNDS := Vector4(106.8175, -6.1925, 106.8285, -6.1815)
const MAP_ORIGIN := Vector2(-6.1875, 106.823)
const BUSINESS_BUILDING_TYPES := [
	"bank",
	"commercial",
	"government_office",
	"hotel",
	"office",
	"retail"
]
var roads: Array = []
var buildings: Array = []
var places: Array = []
var place_world_positions: Array[Vector3] = []
var map_bounds := Rect2()
var player_spawn_position := Vector3.ZERO
var road_graph := AStar3D.new()
var road_node_ids: Dictionary = {}
var road_point_ids: Array[int] = []
var facade_window_count := 0
var rooftop_unit_count := 0
var pitched_roof_count := 0
var stepped_building_count := 0
var mosque_dome_count := 0
var map_data_source := "SNAPSHOT"
var map_initialized := false
var rendered_building_count := 0
var building_part_count := 0
var building_layer: BuildingLayer

func _ready() -> void:
	var cache_info := _read_cached_map_data()
	var cache_is_fresh := false
	var has_usable_map := false
	if not cache_info.is_empty():
		var cached_data: Variant = cache_info.get("data", {})
		if _set_map_data(cached_data):
			has_usable_map = true
			map_data_source = "CACHE"
			var cached_at := float(cache_info.get("cached_at", 0.0))
			var now := Time.get_unix_time_from_system()
			cache_is_fresh = cached_at > 0.0 and cached_at <= now and now - cached_at < MAP_CACHE_MAX_AGE

	if not has_usable_map and not _load_map_data():
		map_initialized = true
		map_data_ready.emit()
		return

	if not cache_is_fresh and DisplayServer.get_name() != "headless":
		var live_data := await _fetch_live_map_data()
		if not live_data.is_empty() and _set_map_data(live_data):
			map_data_source = "LIVE"
			_save_cached_map_data(live_data)

	_build_ground()
	_build_roads()
	_build_buildings()
	_calculate_map_bounds()
	_build_navigation_graph()
	_choose_game_positions()
	if building_layer != null:
		building_layer.focus_override = Vector3(INF, INF, INF)
		building_layer.update_focus(player_spawn_position)
	_build_place_markers()
	map_initialized = true
	map_data_ready.emit()


func _load_map_data() -> bool:
	if not FileAccess.file_exists(MAP_DATA_PATH):
		push_error("Data peta OSM tidak ditemukan: " + MAP_DATA_PATH)
		return false

	var file := FileAccess.open(MAP_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Data peta OSM tidak dapat dibuka: " + MAP_DATA_PATH)
		return false

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not _set_map_data(parsed):
		push_error("Format data peta OSM tidak valid.")
		return false
	map_data_source = "SNAPSHOT"
	return true


func _set_map_data(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false

	var loaded_roads: Variant = data.get("roads", [])
	var loaded_buildings: Variant = data.get("buildings", [])
	var loaded_places: Variant = data.get("places", [])
	if typeof(loaded_roads) != TYPE_ARRAY or typeof(loaded_buildings) != TYPE_ARRAY or typeof(loaded_places) != TYPE_ARRAY:
		return false
	if loaded_roads.is_empty() or loaded_buildings.is_empty():
		return false

	roads = loaded_roads
	buildings = loaded_buildings
	places = loaded_places
	return true


func _read_cached_map_data() -> Dictionary:
	if not FileAccess.file_exists(MAP_CACHE_PATH):
		return {}
	var file := FileAccess.open(MAP_CACHE_PATH, FileAccess.READ)
	if file == null:
		push_warning("Cache peta tidak dapat dibuka; memakai snapshot bawaan.")
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or typeof(parsed.get("data", null)) != TYPE_DICTIONARY:
		push_warning("Cache peta rusak; memakai snapshot bawaan.")
		return {}
	if int(parsed.get("schema_version", 0)) != MAP_CACHE_SCHEMA_VERSION:
		return {}
	return parsed


func _save_cached_map_data(data: Dictionary) -> void:
	var file := FileAccess.open(MAP_CACHE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Cache peta tidak dapat disimpan: " + error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify({
		"schema_version": MAP_CACHE_SCHEMA_VERSION,
		"cached_at": Time.get_unix_time_from_system(),
		"data": data
	}))


func _fetch_live_map_data() -> Dictionary:
	var bounds := "(%f,%f,%f,%f)" % [MAP_BOUNDS.y, MAP_BOUNDS.x, MAP_BOUNDS.w, MAP_BOUNDS.z]
	var query := "[out:json][timeout:15];(way[\"highway\"]%s;way[\"building\"]%s;way[\"building:part\"]%s;node[\"shop\"~\"convenience|supermarket|kiosk\"]%s;way[\"shop\"~\"convenience|supermarket|kiosk\"]%s;node[\"brand\"~\"Indomaret|Alfamart\"]%s;way[\"brand\"~\"Indomaret|Alfamart\"]%s;node[\"amenity\"=\"fuel\"]%s;way[\"amenity\"=\"fuel\"]%s;);out tags geom;" % [
		bounds, bounds, bounds, bounds, bounds, bounds, bounds, bounds, bounds
	]
	var request := HTTPRequest.new()
	request.timeout = MAP_REQUEST_TIMEOUT
	add_child(request)
	var error := request.request(
		MAP_API_URL,
		PackedStringArray(["Content-Type: application/x-www-form-urlencoded"]),
		HTTPClient.METHOD_POST,
		"data=" + query.uri_encode()
	)
	if error != OK:
		request.queue_free()
		push_warning("Permintaan peta live gagal dimulai: " + error_string(error))
		return {}

	var response: Array = await request.request_completed
	request.queue_free()
	if int(response[0]) != HTTPRequest.RESULT_SUCCESS or int(response[1]) != 200:
		push_warning("Peta live tidak tersedia (HTTP %d); memakai cache atau snapshot." % int(response[1]))
		return {}

	var parsed: Variant = JSON.parse_string((response[3] as PackedByteArray).get_string_from_utf8())
	var normalized := _normalize_overpass_data(parsed)
	if normalized.is_empty():
		push_warning("Data peta live tidak valid; memakai cache atau snapshot.")
	return normalized


func _normalize_overpass_data(data: Variant) -> Dictionary:
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("elements", null)) != TYPE_ARRAY:
		return {}

	var roads_data: Array = []
	var buildings_data: Array = []
	var places_data: Array = []
	var elements: Array = data["elements"]
	for element in elements:
		if typeof(element) != TYPE_DICTIONARY:
			continue
		var tags: Variant = element.get("tags", {})
		if typeof(tags) != TYPE_DICTIONARY:
			continue
		var element_type: String = element.get("type", "")
		var points: Array = []
		if element_type == "node":
			if element.has("lat") and element.has("lon"):
				points.append(_osm_local_point(float(element["lat"]), float(element["lon"])))
		else:
			var geometry: Variant = element.get("geometry", [])
			if typeof(geometry) == TYPE_ARRAY:
				for coordinate in geometry:
					if typeof(coordinate) == TYPE_DICTIONARY and coordinate.has("lat") and coordinate.has("lon"):
						points.append(_osm_local_point(float(coordinate["lat"]), float(coordinate["lon"])))

		var osm_id := element_type + "/" + str(element.get("id", ""))
		if tags.has("highway") and points.size() >= 2:
			roads_data.append({
				"id": osm_id,
				"type": str(tags["highway"]),
				"access": str(tags.get("access", "")),
				"foot": str(tags.get("foot", "")),
				"vehicle": str(tags.get("vehicle", "")),
				"motor_vehicle": str(tags.get("motor_vehicle", "")),
				"oneway": str(tags.get("oneway", "")),
				"name": str(tags.get("name", "")),
				"points": points.duplicate()
			})

		var building_type := str(tags.get("building", tags.get("building:part", "")))
		if (tags.has("building") or tags.has("building:part")) and building_type != "no" and points.size() >= 3:
			if points[0] == points[points.size() - 1]:
				points.remove_at(points.size() - 1)
			if points.size() >= 3:
				buildings_data.append({
					"id": osm_id,
					"type": building_type,
					"height": _osm_building_height(tags),
					"height_source": _osm_building_height_source(tags),
					"levels": _osm_optional_number(tags.get("building:levels", "")),
					"min_height": _osm_optional_number(tags.get("min_height", "")),
					"min_level": _osm_optional_number(tags.get("building:min_level", "")),
					"part": str(tags.get("building:part", "")) == "yes",
					"roof_shape": str(tags.get("roof:shape", "")),
					"roof_height": _osm_optional_number(tags.get("roof:height", "")),
					"roof_direction": str(tags.get("roof:direction", "")),
					"roof_orientation": str(tags.get("roof:orientation", "")),
					"roof_color": str(tags.get("roof:colour", tags.get("roof:color", ""))),
					"color": str(tags.get("building:colour", tags.get("building:color", tags.get("colour", tags.get("color", ""))))),
					"roof_material": str(tags.get("roof:material", "")),
					"material": str(tags.get("building:material", tags.get("material", ""))),
					"facade_material": str(tags.get("building:facade:material", "")),
					"name": str(tags.get("name", "")),
					"points": points.duplicate()
				})

		var place_point := _osm_polygon_center(points)
		var place := _osm_place_record(tags, place_point, osm_id)
		if not place.is_empty():
			places_data.append(place)

	if roads_data.is_empty() or buildings_data.is_empty():
		return {}
	return {
		"source": "OpenStreetMap",
		"license": "Open Database License (ODbL) 1.0",
		"attribution": "© OpenStreetMap contributors",
		"origin": [MAP_ORIGIN.x, MAP_ORIGIN.y],
		"bounds": [MAP_BOUNDS.x, MAP_BOUNDS.y, MAP_BOUNDS.z, MAP_BOUNDS.w],
		"roads": roads_data,
		"buildings": buildings_data,
		"places": places_data
	}


func _osm_local_point(latitude: float, longitude: float) -> Array:
	var x := (longitude - MAP_ORIGIN.y) * 111320.0 * cos(deg_to_rad(MAP_ORIGIN.x))
	var z := -(latitude - MAP_ORIGIN.x) * 111132.0
	return [snappedf(x, 0.01), snappedf(z, 0.01)]


func _osm_building_height(tags: Dictionary) -> float:
	var raw_height := str(tags.get("height", "")).strip_edges().split(" ")[0]
	var height := raw_height.to_float()
	if height > 0.0:
		return clampf(height, 3.0, 120.0)
	var levels := str(tags.get("building:levels", "")).strip_edges().to_float()
	if levels > 0.0:
		return clampf(levels * 3.0, 3.0, 120.0)
	if str(tags.get("building", "")) in ["commercial", "office", "retail", "hotel"]:
		return 12.0
	return 7.5


func _osm_building_height_source(tags: Dictionary) -> String:
	if _osm_optional_number(tags.get("height", "")) > 0.0:
		return "height"
	if _osm_optional_number(tags.get("building:levels", "")) > 0.0:
		return "levels"
	return "estimated"


func _osm_optional_number(value: Variant) -> float:
	var raw_value := str(value).strip_edges().split(" ")[0]
	var parsed_value := raw_value.to_float()
	return maxf(0.0, parsed_value)


func _osm_polygon_center(points: Array) -> Array:
	if points.is_empty():
		return [0.0, 0.0]
	var count := points.size()
	if count > 1 and points[0] == points[count - 1]:
		count -= 1
	var center := Vector2.ZERO
	for index in range(count):
		center += Vector2(float(points[index][0]), float(points[index][1]))
	center /= float(count)
	return [snappedf(center.x, 0.01), snappedf(center.y, 0.01)]


func _osm_place_record(tags: Dictionary, position: Array, osm_id: String) -> Dictionary:
	var shop := str(tags.get("shop", ""))
	var brand := str(tags.get("brand", ""))
	var kind := ""
	if str(tags.get("amenity", "")) == "fuel":
		kind = "fuel"
	elif shop in ["convenience", "supermarket", "kiosk"] or brand.to_lower() in ["indomaret", "alfamart"]:
		kind = "shop"
	if kind.is_empty():
		return {}
	var name := str(tags.get("name", brand if not brand.is_empty() else shop.capitalize()))
	return {
		"id": osm_id,
		"kind": kind,
		"name": name,
		"brand": brand,
		"position": position
	}


func _build_ground() -> void:
	var ground := StaticBody3D.new()
	ground.position.y = -0.15
	add_child(ground)

	var ground_mesh := BoxMesh.new()
	ground_mesh.size = Vector3(1500, 0.3, 1500)
	var ground_instance := MeshInstance3D.new()
	ground_instance.mesh = ground_mesh
	ground_instance.material_override = _make_material(Color("#77766d"))
	ground.add_child(ground_instance)

	var ground_shape := BoxShape3D.new()
	ground_shape.size = ground_mesh.size
	var ground_collision := CollisionShape3D.new()
	ground_collision.shape = ground_shape
	ground.add_child(ground_collision)


func _build_roads() -> void:
	var road_surface := SurfaceTool.new()
	road_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path_surface := SurfaceTool.new()
	path_surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	for road in roads:
		var points: Array = road.get("points", [])
		var kind: String = road.get("type", "residential")
		var width := _road_width(kind)
		var surface := path_surface if kind in ["footway", "path", "pedestrian", "steps", "cycleway"] else road_surface
		for index in range(points.size() - 1):
			var start := _point_to_vector(points[index], 0.025)
			var finish := _point_to_vector(points[index + 1], 0.025)
			_append_road_segment(surface, start, finish, width)

	_add_surface(road_surface, _make_material(Color("#303839")))
	_add_surface(path_surface, _make_material(Color("#99978c")))


func _build_navigation_graph() -> void:
	for road in roads:
		var kind: String = road.get("type", "residential")
		if _can_walk_road(road, kind):
			_add_road_to_graph(road_graph, road_node_ids, road_point_ids, road)


func _can_walk_road(road: Dictionary, kind: String) -> bool:
	return kind not in ["motorway", "motorway_link", "trunk", "trunk_link"] \
		and road.get("access", "") not in ["no", "private"] \
		and road.get("foot", "") != "no"


func _add_road_to_graph(graph: AStar3D, node_ids: Dictionary, point_ids: Array[int], road: Dictionary) -> void:
	var points: Array = road.get("points", [])
	var previous_id := -1
	for point in points:
		var position := _point_to_vector(point, 0.06)
		var point_id := _get_or_add_road_node(position, graph, node_ids, point_ids)
		if previous_id >= 0 and previous_id != point_id:
			if not graph.are_points_connected(previous_id, point_id):
				graph.connect_points(previous_id, point_id, true)
		previous_id = point_id


func _get_or_add_road_node(position: Vector3, graph: AStar3D, node_ids: Dictionary, point_ids: Array[int]) -> int:
	var key := "%d:%d" % [roundi(position.x * 100.0), roundi(position.z * 100.0)]
	if node_ids.has(key):
		return node_ids[key]

	var point_id := point_ids.size()
	node_ids[key] = point_id
	point_ids.append(point_id)
	graph.add_point(point_id, position)
	return point_id


func find_route(start: Vector3, destination: Vector3) -> PackedVector3Array:
	return _find_graph_route(road_graph, start, destination)


func _find_graph_route(graph: AStar3D, start: Vector3, destination: Vector3) -> PackedVector3Array:
	if graph.get_point_count() == 0:
		return PackedVector3Array()

	var start_id := graph.get_closest_point(Vector3(start.x, 0.06, start.z))
	var destination_id := graph.get_closest_point(Vector3(destination.x, 0.06, destination.z))
	if start_id < 0 or destination_id < 0:
		return PackedVector3Array()

	var graph_path := graph.get_point_path(start_id, destination_id)
	if graph_path.is_empty():
		return PackedVector3Array()

	var route := PackedVector3Array()
	route.append(Vector3(start.x, 0.08, start.z))
	for point in graph_path:
		route.append(point)
	route.append(Vector3(destination.x, 0.08, destination.z))
	return route


func _calculate_map_bounds() -> void:
	var minimum := Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	for feature_set in [roads, buildings]:
		for feature in feature_set:
			for point in feature.get("points", []):
				var position := Vector2(float(point[0]), float(point[1]))
				minimum.x = minf(minimum.x, position.x)
				minimum.y = minf(minimum.y, position.y)
				maximum.x = maxf(maximum.x, position.x)
				maximum.y = maxf(maximum.y, position.y)
	if is_inf(minimum.x) or is_inf(minimum.y):
		map_bounds = Rect2(-600.0, -600.0, 1200.0, 1200.0)
	else:
		map_bounds = Rect2(minimum, maximum - minimum)


func _append_road_segment(surface: SurfaceTool, start: Vector3, finish: Vector3, width: float) -> void:
	var direction := finish - start
	direction.y = 0.0
	if direction.length_squared() < 0.01:
		return
	var side := Vector3(-direction.z, 0.0, direction.x).normalized() * width * 0.5
	var a := start + side
	var b := start - side
	var c := finish - side
	var d := finish + side
	surface.set_normal(Vector3.UP)
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)
	surface.add_vertex(a)
	surface.add_vertex(d)
	surface.add_vertex(c)


func _road_width(kind: String) -> float:
	if kind.contains("motorway"):
		return 12.0
	if kind in ["trunk", "primary"]:
		return 9.0
	if kind in ["secondary", "tertiary"]:
		return 7.0
	if kind in ["footway", "path", "pedestrian", "steps", "cycleway"]:
		return 1.8
	if kind == "service":
		return 3.2
	return 5.0


func _build_buildings() -> void:
	rendered_building_count = 0
	building_part_count = 0
	pitched_roof_count = 0
	for building_value in buildings:
		if typeof(building_value) == TYPE_DICTIONARY and bool(building_value.get("part", false)):
			building_part_count += 1
	building_layer = BuildingLayer.new()
	building_layer.name = "Bangunan"
	building_layer.focus_override = Vector3.ZERO
	add_child(building_layer)
	building_layer.progress_changed.connect(_on_building_progress)
	building_layer.finished.connect(_on_buildings_finished)
	# Headless (uji): bangun sekaligus. Dalam game: bertahap per frame, terdekat dulu.
	var sync := DisplayServer.get_name() == "headless"
	building_layer.build(buildings, sync)
	if sync:
		_on_building_progress(building_layer.built_cells, building_layer.total_cells)


func _on_building_progress(_built: int, _total: int) -> void:
	rendered_building_count = building_layer.building_count
	pitched_roof_count = building_layer.pitched_roofs
	facade_window_count = building_layer.window_cells
	rooftop_unit_count = building_layer.rooftop_units
	stepped_building_count = building_layer.stepped
	mosque_dome_count = building_layer.domes


func _on_buildings_finished() -> void:
	_on_building_progress(building_layer.built_cells, building_layer.total_cells)
	if rendered_building_count == 0:
		push_error("Tidak ada footprint bangunan OSM yang dapat dibangun.")


## Intensitas malam 0..1 untuk lampu jendela bangunan (dipanggil modul cuaca/waktu).
func set_night_amount(amount: float) -> void:
	if building_layer != null:
		building_layer.set_night_amount(amount)


func _choose_game_positions() -> void:
	player_spawn_position = _nearest_road_access(Vector3.ZERO)
	place_world_positions.clear()
	for place in places:
		place_world_positions.append(_nearest_road_access(_place_position(place)))


func find_nearest_place(position: Vector3, max_distance: float) -> Dictionary:
	var nearest: Dictionary = {}
	var nearest_distance := max_distance
	for index in range(mini(places.size(), place_world_positions.size())):
		var distance := position.distance_to(place_world_positions[index])
		if distance <= nearest_distance:
			nearest = places[index]
			nearest_distance = distance
	return nearest


func get_place_world_position(place: Dictionary) -> Vector3:
	var place_index := places.find(place)
	if place_index >= 0 and place_index < place_world_positions.size():
		return place_world_positions[place_index]
	return _nearest_road_access(_place_position(place))


func _nearest_road_access(target: Vector3) -> Vector3:
	var best_distance := INF
	var best_point := target
	var best_direction := Vector3.RIGHT
	var best_width := 5.0

	for road in roads:
		var points: Array = road.get("points", [])
		if points.size() < 2:
			continue
		var kind: String = road.get("type", "residential")
		for index in range(points.size() - 1):
			var start := _point_to_vector(points[index])
			var finish := _point_to_vector(points[index + 1])
			var segment := finish - start
			var length_squared := segment.length_squared()
			if length_squared < 0.01:
				continue
			var weight := clampf((target - start).dot(segment) / length_squared, 0.0, 1.0)
			var projection := start + segment * weight
			var distance := target.distance_squared_to(projection)
			if distance < best_distance:
				best_distance = distance
				best_point = projection
				best_direction = segment.normalized()
				best_width = _road_width(kind)

	var side := Vector3(-best_direction.z, 0.0, best_direction.x)
	if (target - best_point).dot(side) < 0.0:
		side = -side
	return best_point + side * (best_width * 0.5 + 1.5)


func _build_place_markers() -> void:
	for index in range(mini(places.size(), place_world_positions.size())):
		var place: Dictionary = places[index]
		var position := place_world_positions[index]
		var marker := MeshInstance3D.new()
		var marker_mesh := CylinderMesh.new()
		marker_mesh.top_radius = 0.28
		marker_mesh.bottom_radius = 0.42
		marker_mesh.height = 0.8
		marker.mesh = marker_mesh
		marker.material_override = _make_material(Color("#b47c45") if place.get("kind") == "fuel" else Color("#76875f"))
		marker.position = position + Vector3(0.0, 0.4, 0.0)
		add_child(marker)

		var label := Label3D.new()
		label.text = _place_title(place)
		label.font_size = 18
		label.outline_size = 5
		label.modulate = Color("#f0eee3")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = position + Vector3(0.0, 2.1, 0.0)
		add_child(label)


func _place_position(place: Dictionary) -> Vector3:
	var raw_position: Array = place.get("position", [0.0, 0.0])
	return _point_to_vector(raw_position)


func _place_title(place: Dictionary) -> String:
	var name: String = place.get("name", "Toko")
	if place.get("kind") == "fuel":
		if name.to_upper().begins_with("SPBU"):
			return name
		return "SPBU · " + name
	return name


func _point_to_vector(point: Array, height := 0.0) -> Vector3:
	return Vector3(float(point[0]), height, float(point[1]))


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


func _add_surface(surface: SurfaceTool, material: Material) -> void:
	var mesh := surface.commit()
	if mesh == null:
		return
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)
