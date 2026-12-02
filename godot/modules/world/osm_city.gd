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
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var collision_faces := PackedVector3Array()
	var rendered_count := 0

	for building_value in buildings:
		if typeof(building_value) != TYPE_DICTIONARY:
			continue
		var building: Dictionary = building_value
		var polygon := PackedVector2Array()
		for item in building.get("points", []):
			if item is Array and item.size() >= 2:
				polygon.append(Vector2(float(item[0]), float(item[1])))
		if polygon.size() < 3:
			continue

		var triangulation := Geometry2D.triangulate_polygon(polygon)
		if triangulation.size() < 3:
			continue

		var building_type: String = building.get("type", "yes")
		var color := _building_color(
			str(building.get("color", "")),
			str(building.get("material", ""))
		)
		var height: float = clampf(float(building.get("height", 7.5)), 3.0, 120.0)
		var tagged_min_height := float(building.get("min_height", 0.0))
		if tagged_min_height <= 0.0:
			tagged_min_height = float(building.get("min_level", 0.0)) * 3.0
		var bottom_height := clampf(tagged_min_height, 0.0, height - 0.1)
		var signed_area := _polygon_signed_area(polygon)
		if absf(signed_area) < 0.01:
			continue
		var roof_color := _building_color(
			str(building.get("roof_color", "")),
			str(building.get("roof_material", ""))
		).darkened(0.08)

		var roof_shape := _building_roof_shape(str(building.get("roof_shape", "")))
		var roof_height := float(building.get("roof_height", 0.0))
		if roof_shape != "flat":
			if roof_height <= 0.0:
				var bounds: Rect2 = _polygon_bounds(polygon)
				roof_height = clampf(minf(bounds.size.x, bounds.size.y) * 0.22, 0.9, 3.2)
			else:
				roof_height = clampf(roof_height, 0.0, minf(height * 0.45, 12.0))

		_append_building_walls(surface, polygon, bottom_height, height, color, signed_area, building_type, collision_faces)
		if bool(building.get("part", false)):
			building_part_count += 1

		var roof_triangulation := Geometry2D.triangulate_polygon(polygon)
		if roof_triangulation.size() >= 3:
			_append_roof(
				surface,
				polygon,
				roof_triangulation,
				height,
				roof_height,
				roof_shape,
				roof_color,
				signed_area,
				str(building.get("roof_direction", "")),
				str(building.get("roof_orientation", ""))
			)
			if roof_shape != "flat":
				pitched_roof_count += 1
		rendered_count += 1
		rendered_building_count = rendered_count

	if rendered_count == 0:
		push_error("Tidak ada footprint bangunan OSM yang dapat dibangun.")
		return

	var building_material := StandardMaterial3D.new()
	building_material.vertex_color_use_as_albedo = true
	building_material.roughness = 0.9
	building_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_surface(surface, building_material)

	var collision_body := StaticBody3D.new()
	var collision_shape := ConcavePolygonShape3D.new()
	collision_shape.set_faces(collision_faces)
	var building_collision := CollisionShape3D.new()
	building_collision.shape = collision_shape
	collision_body.add_child(building_collision)
	add_child(collision_body)


func _building_color(tagged_color := "", material_tag := "") -> Color:
	var fallback := Color("#a5a49d")
	if not tagged_color.is_empty():
		return Color.from_string(tagged_color, fallback)
	match material_tag.to_lower().split(";")[0].strip_edges():
		"brick":
			return Color("#a87967")
		"concrete":
			return Color("#9e9a8f")
		"glass":
			return Color("#82989b")
		"stone":
			return Color("#aaa493")
		"wood":
			return Color("#96795a")
		"metal":
			return Color("#737f82")
	return fallback


func _building_roof_shape(tagged_shape: String) -> String:
	var normalized_shape := tagged_shape.to_lower()
	if normalized_shape in ["flat", "gabled", "hipped", "pyramidal", "skillion", "mansard", "round", "dome"]:
		return normalized_shape
	return "flat"


func _inset_building_polygon(polygon: PackedVector2Array, scale: float) -> PackedVector2Array:
	var center := Vector2.ZERO
	for point in polygon:
		center += point
	center /= float(polygon.size())
	if not Geometry2D.is_point_in_polygon(center, polygon):
		return polygon

	var inset := PackedVector2Array()
	for point in polygon:
		inset.append(center + (point - center) * scale)
	return inset


func _append_roof(surface: SurfaceTool, polygon: PackedVector2Array, triangles: PackedInt32Array, wall_height: float, roof_height: float, roof_shape: String, color: Color, signed_area: float, roof_direction: String, roof_orientation: String) -> void:
	if roof_shape == "flat" or roof_height <= 0.0:
		for index in range(0, triangles.size(), 3):
			var a := polygon[triangles[index]]
			var b := polygon[triangles[index + 1]]
			var c := polygon[triangles[index + 2]]
			if signed_area > 0.0:
				var swap := b
				b = c
				c = swap
			_add_colored_vertex(surface, Vector3(a.x, wall_height, a.y), color, Vector3.UP)
			_add_colored_vertex(surface, Vector3(b.x, wall_height, b.y), color, Vector3.UP)
			_add_colored_vertex(surface, Vector3(c.x, wall_height, c.y), color, Vector3.UP)
		return

	var center := Vector2.ZERO
	for point in polygon:
		center += point
	center /= float(polygon.size())
	var axis := _longest_building_axis(polygon)
	if roof_orientation.to_lower() == "across":
		axis = Vector2(-axis.y, axis.x)
	var direction_degrees := _roof_direction_degrees(roof_direction)
	if direction_degrees >= 0.0:
		var direction_radians := deg_to_rad(direction_degrees)
		axis = Vector2(sin(direction_radians), -cos(direction_radians))
	var minimum_projection := INF
	var maximum_projection := -INF
	for point in polygon:
		var projection := point.dot(axis)
		minimum_projection = minf(minimum_projection, projection)
		maximum_projection = maxf(maximum_projection, projection)
	var ridge_start := center + axis * (minimum_projection - center.dot(axis))
	var ridge_end := center + axis * (maximum_projection - center.dot(axis))

	if roof_shape in ["pyramidal", "round", "dome"]:
		ridge_start = center
		ridge_end = center
	elif roof_shape == "hipped":
		var ridge_length := maximum_projection - minimum_projection
		var ridge_inset := ridge_length * 0.16
		ridge_start += axis * ridge_inset
		ridge_end -= axis * ridge_inset

	for index in range(polygon.size()):
		var a := polygon[index]
		var b := polygon[(index + 1) % polygon.size()]
		var ridge_a := _roof_ridge_point(a, axis, ridge_start, ridge_end)
		var ridge_b := _roof_ridge_point(b, axis, ridge_start, ridge_end)
		var a_bottom := Vector3(a.x, wall_height, a.y)
		var b_bottom := Vector3(b.x, wall_height, b.y)
		var ridge_a_top := Vector3(ridge_a.x, wall_height + roof_height, ridge_a.y)
		var ridge_b_top := Vector3(ridge_b.x, wall_height + roof_height, ridge_b.y)
		_append_roof_triangle(surface, a_bottom, b_bottom, ridge_b_top, color)
		_append_roof_triangle(surface, a_bottom, ridge_b_top, ridge_a_top, color)


func _roof_ridge_point(point: Vector2, axis: Vector2, ridge_start: Vector2, ridge_end: Vector2) -> Vector2:
	var start_projection := ridge_start.dot(axis)
	var end_projection := ridge_end.dot(axis)
	if is_equal_approx(start_projection, end_projection):
		return ridge_start
	var weight := clampf((point.dot(axis) - start_projection) / (end_projection - start_projection), 0.0, 1.0)
	return ridge_start.lerp(ridge_end, weight)


func _longest_building_axis(polygon: PackedVector2Array) -> Vector2:
	var center := Vector2.ZERO
	for point in polygon:
		center += point
	center /= float(polygon.size())
	var covariance_xx := 0.0
	var covariance_yy := 0.0
	var covariance_xy := 0.0
	for point in polygon:
		var offset := point - center
		covariance_xx += offset.x * offset.x
		covariance_yy += offset.y * offset.y
		covariance_xy += offset.x * offset.y
	var angle := 0.5 * atan2(2.0 * covariance_xy, covariance_xx - covariance_yy)
	return Vector2(cos(angle), sin(angle)).normalized()


func _roof_direction_degrees(value: String) -> float:
	var normalized := value.strip_edges().to_upper()
	if normalized.is_valid_float():
		return fposmod(normalized.to_float(), 360.0)
	var compass_directions := {
		"N": 0.0,
		"NE": 45.0,
		"E": 90.0,
		"SE": 135.0,
		"S": 180.0,
		"SW": 225.0,
		"W": 270.0,
		"NW": 315.0
	}
	return float(compass_directions.get(normalized, -1.0))


func _polygon_bounds(polygon: PackedVector2Array) -> Rect2:
	var minimum := Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	for point in polygon:
		minimum.x = minf(minimum.x, point.x)
		minimum.y = minf(minimum.y, point.y)
		maximum.x = maxf(maximum.x, point.x)
		maximum.y = maxf(maximum.y, point.y)
	return Rect2(minimum, maximum - minimum)


func _append_roof_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal.y < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	_add_colored_vertex(surface, a, color, normal)
	_add_colored_vertex(surface, b, color, normal)
	_add_colored_vertex(surface, c, color, normal)


func _append_roof_parapet(surface: SurfaceTool, polygon: PackedVector2Array, height: float, color: Color, signed_area: float) -> void:
	var parapet_height := 0.28 if height < 20.0 else 0.45
	var parapet_depth := 0.16
	var parapet_color := color.lightened(0.1)
	for index in range(polygon.size()):
		var a := polygon[index]
		var b := polygon[(index + 1) % polygon.size()]
		var direction := b - a
		if direction.length_squared() < 0.01:
			continue
		var normal := Vector3(direction.y, 0.0, -direction.x).normalized()
		if signed_area < 0.0:
			normal = -normal

		var lower_a := Vector3(a.x, height, a.y)
		var lower_b := Vector3(b.x, height, b.y)
		var upper_a := lower_a + Vector3.UP * parapet_height
		var upper_b := lower_b + Vector3.UP * parapet_height
		_append_facade_quad(surface, lower_a, upper_a, upper_b, lower_b, parapet_color, normal, signed_area)

		var inner_a := upper_a - normal * parapet_depth
		var inner_b := upper_b - normal * parapet_depth
		if signed_area > 0.0:
			_add_colored_vertex(surface, upper_a, parapet_color, Vector3.UP)
			_add_colored_vertex(surface, inner_b, parapet_color, Vector3.UP)
			_add_colored_vertex(surface, upper_b, parapet_color, Vector3.UP)
			_add_colored_vertex(surface, upper_a, parapet_color, Vector3.UP)
			_add_colored_vertex(surface, inner_a, parapet_color, Vector3.UP)
			_add_colored_vertex(surface, inner_b, parapet_color, Vector3.UP)
		else:
			_add_colored_vertex(surface, upper_a, parapet_color, Vector3.UP)
			_add_colored_vertex(surface, upper_b, parapet_color, Vector3.UP)
			_add_colored_vertex(surface, inner_b, parapet_color, Vector3.UP)
			_add_colored_vertex(surface, upper_a, parapet_color, Vector3.UP)
			_add_colored_vertex(surface, inner_b, parapet_color, Vector3.UP)
			_add_colored_vertex(surface, inner_a, parapet_color, Vector3.UP)


func _append_building_walls(surface: SurfaceTool, polygon: PackedVector2Array, bottom_height: float, top_height: float, color: Color, signed_area: float, building_type: String, collision_faces: PackedVector3Array) -> void:
	for index in range(polygon.size()):
		var a := polygon[index]
		var b := polygon[(index + 1) % polygon.size()]
		var direction := b - a
		var normal := Vector3(direction.y, 0.0, -direction.x).normalized()
		if signed_area < 0.0:
			normal = -normal

		var a_bottom := Vector3(a.x, bottom_height, a.y)
		var b_bottom := Vector3(b.x, bottom_height, b.y)
		var a_top := Vector3(a.x, top_height, a.y)
		var b_top := Vector3(b.x, top_height, b.y)
		if signed_area > 0.0:
			_add_building_face(surface, a_bottom, a_top, b_top, color, normal, collision_faces)
			_add_building_face(surface, a_bottom, b_top, b_bottom, color, normal, collision_faces)
		else:
			_add_building_face(surface, a_bottom, b_top, a_top, color, normal, collision_faces)
			_add_building_face(surface, a_bottom, b_bottom, b_top, color, normal, collision_faces)


func _append_facade_details(surface: SurfaceTool, a: Vector2, b: Vector2, bottom_height: float, top_height: float, color: Color, normal: Vector3, signed_area: float, building_type: String) -> int:
	var edge := b - a
	var edge_length := edge.length()
	if edge_length < 2.8 or top_height - bottom_height < 1.2:
		return 0

	var wall_height := top_height - bottom_height
	var floor_count := clampi(floori(wall_height / 3.2), 1, 32)
	var floor_height := wall_height / float(floor_count)
	var bay_count := clampi(floori(edge_length / 5.5), 1, 12)
	var bay_spacing := edge_length / float(bay_count + 1)
	var window_width := minf(2.0, bay_spacing * 0.72)
	var window_height := minf(1.9, floor_height * 0.68)
	var frame_color := color.darkened(0.5)
	var glass_color := Color("#263f4c") if building_type in BUSINESS_BUILDING_TYPES else Color("#344b52")
	var reflection_color := Color("#a5bdc0")
	var window_count := 0
	var web_optimized := OS.has_feature("web")
	var detail_stride := 2 if web_optimized else 1

	var base_a := Vector3(a.x, bottom_height + 0.28, a.y) + normal * 0.025
	var base_b := Vector3(b.x, bottom_height + 0.28, b.y) + normal * 0.025
	var base_top_a := base_a + Vector3.UP * 0.16
	var base_top_b := base_b + Vector3.UP * 0.16
	_append_facade_quad(surface, base_a, base_top_a, base_top_b, base_b, color.darkened(0.18), normal, signed_area)

	for floor_index in range(1, floor_count):
		var band_y := bottom_height + floor_height * float(floor_index)
		var band_a := Vector3(a.x, band_y - 0.035, a.y) + normal * 0.018
		var band_b := Vector3(b.x, band_y - 0.035, b.y) + normal * 0.018
		_append_facade_quad(
			surface,
			band_a,
			band_a + Vector3.UP * 0.07,
			band_b + Vector3.UP * 0.07,
			band_b,
			color.lightened(0.12),
			normal,
			signed_area
		)

	for floor_index in range(0, floor_count, detail_stride):
		var center_y := bottom_height + floor_height * (float(floor_index) + 0.5)
		var floor_window_height := window_height
		if floor_index == 0 and bottom_height <= 0.01 and building_type in BUSINESS_BUILDING_TYPES:
			floor_window_height = minf(1.9, floor_height * 0.76)
			center_y = maxf(center_y, floor_window_height * 0.5 + 0.32)
		if center_y + floor_window_height * 0.5 > top_height - 0.18:
			continue

		for bay_index in range(0, bay_count, detail_stride):
			var center_along := bay_spacing * float(bay_index + 1)
			var half_window := window_width * 0.5
			var left_point := a + edge * ((center_along - half_window) / edge_length)
			var right_point := a + edge * ((center_along + half_window) / edge_length)
			var frame_offset := normal * 0.035
			var glass_offset := normal * 0.052
			var bottom_y := center_y - floor_window_height * 0.5
			var top_y := center_y + floor_window_height * 0.5
			var frame_left_bottom := Vector3(left_point.x, bottom_y, left_point.y) + frame_offset
			var frame_left_top := Vector3(left_point.x, top_y, left_point.y) + frame_offset
			var frame_right_top := Vector3(right_point.x, top_y, right_point.y) + frame_offset
			var frame_right_bottom := Vector3(right_point.x, bottom_y, right_point.y) + frame_offset
			_append_facade_quad(
				surface,
				frame_left_bottom,
				frame_left_top,
				frame_right_top,
				frame_right_bottom,
				frame_color,
				normal,
				signed_area
			)

			var glass_inset := 0.1
			var glass_left := a + edge * ((center_along - half_window + glass_inset) / edge_length)
			var glass_right := a + edge * ((center_along + half_window - glass_inset) / edge_length)
			var glass_bottom := bottom_y + 0.1
			var glass_top := top_y - 0.1
			var glass_left_bottom := Vector3(glass_left.x, glass_bottom, glass_left.y) + glass_offset
			var glass_left_top := Vector3(glass_left.x, glass_top, glass_left.y) + glass_offset
			var glass_right_top := Vector3(glass_right.x, glass_top, glass_right.y) + glass_offset
			var glass_right_bottom := Vector3(glass_right.x, glass_bottom, glass_right.y) + glass_offset
			_append_facade_quad(
				surface,
				glass_left_bottom,
				glass_left_top,
				glass_right_top,
				glass_right_bottom,
				glass_color,
				normal,
				signed_area
			)

			if not web_optimized:
				var reflection_right := glass_left + edge.normalized() * minf(0.1, window_width * 0.12)
				var reflection_bottom := glass_bottom + 0.08
				var reflection_top := glass_top - 0.08
				_append_facade_quad(
					surface,
					Vector3(glass_left.x, reflection_bottom, glass_left.y) + normal * 0.002,
					Vector3(glass_left.x, reflection_top, glass_left.y) + normal * 0.002,
					Vector3(reflection_right.x, reflection_top, reflection_right.y) + normal * 0.002,
					Vector3(reflection_right.x, reflection_bottom, reflection_right.y) + normal * 0.002,
					reflection_color,
					normal,
					signed_area
				)
			window_count += 1

	return window_count


func _append_facade_quad(surface: SurfaceTool, left_bottom: Vector3, left_top: Vector3, right_top: Vector3, right_bottom: Vector3, color: Color, normal: Vector3, signed_area: float) -> void:
	if signed_area > 0.0:
		_add_colored_vertex(surface, left_bottom, color, normal)
		_add_colored_vertex(surface, left_top, color, normal)
		_add_colored_vertex(surface, right_top, color, normal)
		_add_colored_vertex(surface, left_bottom, color, normal)
		_add_colored_vertex(surface, right_top, color, normal)
		_add_colored_vertex(surface, right_bottom, color, normal)
	else:
		_add_colored_vertex(surface, left_bottom, color, normal)
		_add_colored_vertex(surface, right_top, color, normal)
		_add_colored_vertex(surface, left_top, color, normal)
		_add_colored_vertex(surface, left_bottom, color, normal)
		_add_colored_vertex(surface, right_bottom, color, normal)
		_add_colored_vertex(surface, right_top, color, normal)


func _append_rooftop_unit(surface: SurfaceTool, polygon: PackedVector2Array, height: float, building_color: Color) -> bool:
	if height < 12.0 or polygon.size() < 4:
		return false

	var minimum := Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	var center := Vector2.ZERO
	for point in polygon:
		minimum.x = minf(minimum.x, point.x)
		minimum.y = minf(minimum.y, point.y)
		maximum.x = maxf(maximum.x, point.x)
		maximum.y = maxf(maximum.y, point.y)
		center += point
	var footprint_size := maximum - minimum
	if footprint_size.x < 7.0 or footprint_size.y < 7.0:
		return false
	center /= float(polygon.size())

	var half_x := minf(1.6, footprint_size.x * 0.18)
	var half_z := minf(1.2, footprint_size.y * 0.18)
	var base_y := height + 0.02
	var top_y := base_y + 0.85
	var front_left_bottom := Vector3(center.x - half_x, base_y, center.y - half_z)
	var front_left_top := Vector3(center.x - half_x, top_y, center.y - half_z)
	var front_right_top := Vector3(center.x + half_x, top_y, center.y - half_z)
	var front_right_bottom := Vector3(center.x + half_x, base_y, center.y - half_z)
	var back_left_bottom := Vector3(center.x - half_x, base_y, center.y + half_z)
	var back_left_top := Vector3(center.x - half_x, top_y, center.y + half_z)
	var back_right_top := Vector3(center.x + half_x, top_y, center.y + half_z)
	var back_right_bottom := Vector3(center.x + half_x, base_y, center.y + half_z)
	var equipment_color := building_color.darkened(0.42)
	var equipment_top_color := Color("#707a78")

	_append_facade_quad(surface, front_left_bottom, front_left_top, front_right_top, front_right_bottom, equipment_color, Vector3.FORWARD, 1.0)
	_append_facade_quad(surface, back_right_bottom, back_right_top, back_left_top, back_left_bottom, equipment_color, Vector3.BACK, 1.0)
	_append_facade_quad(surface, front_right_bottom, front_right_top, back_right_top, back_right_bottom, equipment_color, Vector3.RIGHT, 1.0)
	_append_facade_quad(surface, back_left_bottom, back_left_top, front_left_top, front_left_bottom, equipment_color, Vector3.LEFT, -1.0)
	_add_colored_vertex(surface, front_left_top, equipment_top_color, Vector3.UP)
	_add_colored_vertex(surface, back_left_top, equipment_top_color, Vector3.UP)
	_add_colored_vertex(surface, back_right_top, equipment_top_color, Vector3.UP)
	_add_colored_vertex(surface, front_left_top, equipment_top_color, Vector3.UP)
	_add_colored_vertex(surface, back_right_top, equipment_top_color, Vector3.UP)
	_add_colored_vertex(surface, front_right_top, equipment_top_color, Vector3.UP)
	return true


func _add_mosque_rooftop_features(polygon: PackedVector2Array, roof_height: float, feature_color: Color) -> bool:
	var bounds: Rect2 = _polygon_bounds(polygon)
	var short_side := minf(bounds.size.x, bounds.size.y)
	if short_side < 4.0:
		return false

	var center := Vector2.ZERO
	for point in polygon:
		center += point
	center /= float(polygon.size())

	var dome_radius := clampf(short_side * 0.18, 1.3, 4.0)
	var dome_height := dome_radius * 0.9
	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = 1.0
	dome_mesh.height = 2.0
	dome_mesh.radial_segments = 16
	dome_mesh.rings = 8
	var dome := MeshInstance3D.new()
	dome.name = "OSM_Mosque_Dome"
	dome.mesh = dome_mesh
	dome.material_override = _make_material(feature_color.lightened(0.35))
	dome.scale = Vector3(dome_radius, dome_height * 0.5, dome_radius)
	dome.position = Vector3(center.x, roof_height + dome_height * 0.5, center.y)
	add_child(dome)

	var axis := _longest_building_axis(polygon)
	var minimum_projection := INF
	var maximum_projection := -INF
	for point in polygon:
		var projection := point.dot(axis)
		minimum_projection = minf(minimum_projection, projection)
		maximum_projection = maxf(maximum_projection, projection)
	var minaret_height := clampf(short_side * 0.38, 4.0, 10.0)
	var minaret_material := _make_material(feature_color.lightened(0.18))
	for projection in [
		lerpf(minimum_projection, maximum_projection, 0.12),
		lerpf(minimum_projection, maximum_projection, 0.88)
	]:
		var projected_distance := float(projection)
		var position: Vector2 = center + axis * (projected_distance - center.dot(axis))
		var shaft_mesh := CylinderMesh.new()
		shaft_mesh.top_radius = 0.2
		shaft_mesh.bottom_radius = 0.34
		shaft_mesh.height = minaret_height
		shaft_mesh.radial_segments = 8
		var shaft := MeshInstance3D.new()
		shaft.name = "OSM_Mosque_Minaret"
		shaft.mesh = shaft_mesh
		shaft.material_override = minaret_material
		shaft.position = Vector3(position.x, roof_height + minaret_height * 0.5, position.y)
		add_child(shaft)

		var tip_mesh := CylinderMesh.new()
		tip_mesh.top_radius = 0.0
		tip_mesh.bottom_radius = 0.38
		tip_mesh.height = 0.9
		tip_mesh.radial_segments = 8
		var tip := MeshInstance3D.new()
		tip.mesh = tip_mesh
		tip.material_override = minaret_material
		tip.position = Vector3(position.x, roof_height + minaret_height + 0.45, position.y)
		add_child(tip)
	return true


func _add_building_face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, normal: Vector3, collision_faces: PackedVector3Array) -> void:
	_add_colored_vertex(surface, a, color, normal)
	_add_colored_vertex(surface, b, color, normal)
	_add_colored_vertex(surface, c, color, normal)
	collision_faces.append(a)
	collision_faces.append(b)
	collision_faces.append(c)


func _add_colored_vertex(surface: SurfaceTool, position: Vector3, color: Color, normal: Vector3) -> void:
	surface.set_color(color)
	surface.set_normal(normal)
	surface.add_vertex(position)


func _polygon_signed_area(polygon: PackedVector2Array) -> float:
	var area := 0.0
	for index in range(polygon.size()):
		var current := polygon[index]
		var next := polygon[(index + 1) % polygon.size()]
		area += current.x * next.y - next.x * current.y
	return area * 0.5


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
