extends Node3D

const STARTING_MONEY := 125000
const DELIVERY_PAY := 25000
const FOOD_PRICE := 8000
const FOOD_HUNGER_RESTORE := 45.0
const HUNGER_DECAY_PER_SECOND := 0.08
const SAVE_PATH := "user://nusantara_save.cfg"
const MAP_VERSION := 1

var player: CharacterBody3D
var player_legs: Array[MeshInstance3D] = []
var camera: Camera3D
var rain: CPUParticles3D
var world_environment: Environment
var sun: DirectionalLight3D
var city_map: OSMCity
var delivery_bike: Node3D
var food_shop_position := Vector3.ZERO
var food_shop_name := "Toko"
var delivery_goal_position := Vector3.ZERO
var minimap: OSMMinimap
var delivery_route := PackedVector3Array()
var mission_label: Label
var mission_note: Label
var interaction_label: Label
var toast_label: Label
var money_label: Label
var clock_label: Label
var pedestrians: Array[Dictionary] = []
var traffic_vehicles: Array[Dictionary] = []
var agent_rng := RandomNumberGenerator.new()
var money := STARTING_MONEY
var hunger := 72.0
var elapsed := 0.0
var weather_elapsed := 0.0
var save_elapsed := 0.0
var status_elapsed := 0.0
var route_elapsed := 0.0
var minimap_elapsed := 0.0
var weather_index := 1
var weather_status := "HUJAN RINGAN · 28°C"
var toast_until := 0
var job_active := false
var job_completed := false

var materials: Dictionary = {}


func _ready() -> void:
	_create_materials()
	_create_environment()
	city_map = OSMCity.new()
	add_child(city_map)
	food_shop_position = city_map.food_shop_position
	food_shop_name = city_map.food_shop_name
	delivery_goal_position = city_map.delivery_goal_position
	_build_delivery_bike()
	_build_player()
	_load_game()
	_spawn_world_agents()
	if job_active:
		delivery_route = city_map.find_route(player.global_position, delivery_goal_position)
	_build_rain()
	_build_hud()
	_apply_weather()
	_update_mission_ui()
	_update_minimap()


func _create_materials() -> void:
	materials = {
		"dark": _material(Color("#303638"), 0.82),
		"white": _material(Color("#d8d1bd"), 0.84),
		"player_shirt": _material(Color("#647768"), 0.86),
		"player_pants": _material(Color("#363d3d"), 0.9),
		"skin": _material(Color("#99725c"), 0.9),
		"bike": _material(Color("#9e4735"), 0.44, 0.05)
	}


func _material(color: Color, roughness := 0.85, metallic := 0.0) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	result.metallic = metallic
	return result


func _create_environment() -> void:
	world_environment = Environment.new()
	world_environment.background_mode = Environment.BG_COLOR
	world_environment.background_color = Color("#778286")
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
	add_child(sun)


func _build_delivery_bike() -> void:
	delivery_bike = Node3D.new()
	delivery_bike.position = city_map.delivery_bike_position
	add_child(delivery_bike)
	var wheel := SphereMesh.new()
	wheel.radius = 0.29
	wheel.height = 0.58
	wheel.radial_segments = 10
	wheel.rings = 5
	_add_mesh(delivery_bike, wheel, materials["dark"], Vector3(0, 0.32, -0.72))
	_add_mesh(delivery_bike, wheel, materials["dark"], Vector3(0, 0.32, 0.62))
	_make_box(delivery_bike, Vector3(0.3, 0.38, 0.82), Vector3(0, 0.73, -0.06), materials["bike"])
	_make_box(delivery_bike, Vector3(0.48, 0.16, 0.42), Vector3(0, 1.0, -0.22), materials["dark"])
	_add_sphere(delivery_bike, 0.2, materials["skin"], Vector3(0, 1.58, -0.13))
	_add_sphere(delivery_bike, 0.22, materials["white"], Vector3(0, 1.83, -0.16))


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = city_map.player_spawn_position
	player.floor_snap_length = 0.2
	add_child(player)

	var collision := CollisionShape3D.new()
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.34
	capsule_shape.height = 1.9
	collision.shape = capsule_shape
	collision.position.y = 0.95
	player.add_child(collision)

	var torso := CapsuleMesh.new()
	torso.radius = 0.34
	torso.height = 1.0
	_add_mesh(player, torso, materials["player_shirt"], Vector3(0, 1.36, 0))
	_add_sphere(player, 0.24, materials["skin"], Vector3(0, 2.08, 0))

	var leg_mesh := CapsuleMesh.new()
	leg_mesh.radius = 0.12
	leg_mesh.height = 0.82
	for x in [-0.16, 0.16]:
		var leg := _add_mesh(player, leg_mesh, materials["player_pants"], Vector3(x, 0.53, 0))
		player_legs.append(leg)
		var arm := CapsuleMesh.new()
		arm.radius = 0.09
		arm.height = 0.72
		_add_mesh(player, arm, materials["player_shirt"], Vector3(x * 2.4, 1.38, 0))

	camera = Camera3D.new()
	camera.fov = 58
	camera.current = true
	camera.position = Vector3(0, 4.8, 9.0)
	add_child(camera)
	camera.look_at(player.position + Vector3(0, 1.2, -1.5), Vector3.UP)


func _build_rain() -> void:
	rain = CPUParticles3D.new()
	rain.amount = 350
	rain.lifetime = 1.7
	rain.emitting = true
	rain.direction = Vector3(0.12, -1, 0.08)
	rain.spread = 5
	rain.gravity = Vector3(0, -9.8, 0)
	rain.initial_velocity_min = 10
	rain.initial_velocity_max = 14
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(17, 8, 23)
	var drop := QuadMesh.new()
	drop.size = Vector2(0.025, 0.22)
	rain.mesh = drop
	var drop_material := StandardMaterial3D.new()
	drop_material.albedo_color = Color(0.75, 0.84, 0.88, 0.55)
	drop_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain.material_override = drop_material
	add_child(rain)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var title_panel := ColorRect.new()
	title_panel.color = Color(0.035, 0.065, 0.07, 0.76)
	title_panel.position = Vector2(28, 155)
	title_panel.size = Vector2(360, 326)
	title_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(title_panel)

	_add_label(layer, "NUSANTARA  /  SIMULASI DUNIA HIDUP", Vector2(30, 22), Vector2(450, 28), 14, Color("#e8eee1"))
	_add_label(layer, "SIMULASI AKTIF     JAKARTA / INDONESIA", Vector2(855, 22), Vector2(395, 28), 12, Color("#dce4d9"), HORIZONTAL_ALIGNMENT_RIGHT)
	_add_label(layer, "01 — KOTA PERTAMA", Vector2(48, 174), Vector2(290, 22), 11, Color("#c4de94"))
	_add_label(layer, "Jakarta,\nkota yang hidup.", Vector2(46, 201), Vector2(318, 105), 34, Color("#f3f5ef"))
	_add_label(layer, "Satu kota. Banyak kehidupan yang berjalan bersamaan.\nJelajahi jalanan Jakarta dan mulai pekerjaan pertamamu.", Vector2(48, 316), Vector2(320, 52), 13, Color("#d2d8d0"))
	_add_label(layer, "AKTIVITAS TERSEDIA", Vector2(48, 388), Vector2(280, 20), 11, Color("#95a296"))
	mission_label = _add_label(layer, "•  Pekerjaan kurir", Vector2(48, 415), Vector2(310, 24), 14, Color("#eff1e9"))
	mission_note = _add_label(layer, "Temui kurir, lalu antarkan pesanannya.", Vector2(64, 442), Vector2(290, 42), 12, Color("#b5c0b4"))

	clock_label = _add_label(layer, "17:42", Vector2(1120, 64), Vector2(120, 26), 15, Color("#f1f3eb"), HORIZONTAL_ALIGNMENT_RIGHT)
	money_label = _add_label(layer, "", Vector2(930, 93), Vector2(310, 64), 12, Color("#e4eadf"), HORIZONTAL_ALIGNMENT_RIGHT)
	interaction_label = _add_label(layer, "E   AMBIL PESANAN KURIR", Vector2(430, 620), Vector2(420, 32), 14, Color("#f3f5ef"), HORIZONTAL_ALIGNMENT_CENTER)
	interaction_label.visible = false
	toast_label = _add_label(layer, "", Vector2(370, 152), Vector2(540, 30), 15, Color("#e3efcf"), HORIZONTAL_ALIGNMENT_CENTER)
	toast_label.visible = false
	_add_label(layer, "WASD / ↑↓←→  JALAN   SHIFT  LARI   E  INTERAKSI   T  CUACA", Vector2(30, 676), Vector2(780, 24), 11, Color("#d5dbd2"))
	_add_label(layer, "© OpenStreetMap contributors · ODbL", Vector2(905, 676), Vector2(345, 24), 9, Color("#aab5aa"), HORIZONTAL_ALIGNMENT_RIGHT)
	_add_label(layer, "PETA / RUTE OSM", Vector2(1002, 448), Vector2(248, 20), 10, Color("#d5dbd2"))
	minimap = OSMMinimap.new()
	minimap.position = Vector2(1002, 470)
	minimap.size = Vector2(248, 188)
	minimap.configure(city_map.map_bounds, city_map.roads, city_map.buildings, city_map.places)
	layer.add_child(minimap)


func _add_label(parent: Node, text: String, position: Vector2, size: Vector2, font_size: int, color: Color, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.position = position
	label.size = size
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _make_box(parent: Node3D, box_size: Vector3, position: Vector3, material: Material, with_collision := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)

	if with_collision:
		var body := StaticBody3D.new()
		body.position = position
		var shape := BoxShape3D.new()
		shape.size = box_size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		parent.add_child(body)
	return instance


func _add_mesh(parent: Node3D, mesh: Mesh, material: Material, position: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance


func _add_sphere(parent: Node3D, radius: float, material: Material, position: Vector3) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 12
	sphere.rings = 8
	return _add_mesh(parent, sphere, material, position)


func _spawn_world_agents() -> void:
	agent_rng.randomize()
	for index in range(4):
		var route := city_map.random_loop_route(true, agent_rng, 50.0, 1600.0, player.global_position, 35.0)
		if route.is_empty():
			route = city_map.random_loop_route(true, agent_rng, 50.0, 1600.0, player.global_position, 120.0)
		if route.is_empty():
			route = city_map.random_loop_route(true, agent_rng, 50.0, 1600.0, player.global_position, 260.0)
		if route.size() >= 3:
			traffic_vehicles.append(_create_moving_agent(route, 6.0 + agent_rng.randf() * 2.5, true, index))
	for index in range(7):
		var route := city_map.random_loop_route(false, agent_rng, 20.0, 1800.0, player.global_position, 35.0)
		if route.is_empty():
			route = city_map.random_loop_route(false, agent_rng, 20.0, 1800.0, player.global_position, 120.0)
		if route.is_empty():
			route = city_map.random_loop_route(false, agent_rng, 20.0, 1800.0, player.global_position, 260.0)
		if route.size() >= 3:
			pedestrians.append(_create_moving_agent(route, 0.9 + agent_rng.randf() * 0.7, false, index))
	if traffic_vehicles.is_empty():
		push_warning("Tidak ada rute lalu lintas OSM yang dapat digunakan.")
	if pedestrians.is_empty():
		push_warning("Tidak ada rute pejalan kaki OSM yang dapat digunakan.")


func _create_moving_agent(route: PackedVector3Array, speed: float, is_vehicle: bool, index: int) -> Dictionary:
	var node := _create_traffic_vehicle(index) if is_vehicle else _create_pedestrian(index)
	node.position = route[0]
	add_child(node)
	var legs: Array[MeshInstance3D] = []
	if not is_vehicle:
		for child in node.get_children():
			if child is MeshInstance3D and child.name.begins_with("Leg"):
				legs.append(child)
	return {
		"node": node,
		"route": route,
		"route_index": 1,
		"speed": speed,
		"legs": legs,
		"phase": agent_rng.randf() * TAU
	}


func _create_pedestrian(index: int) -> Node3D:
	var person := Node3D.new()
	person.name = "OSM_Pedestrian_%02d" % index
	var shirts := [Color("#8b614e"), Color("#657b68"), Color("#8a788d"), Color("#ba8d4e"), Color("#54758a")]
	var shirt := _material(shirts[index % shirts.size()])
	var torso := CapsuleMesh.new()
	torso.radius = 0.25
	torso.height = 0.9
	_add_mesh(person, torso, shirt, Vector3(0, 1.15, 0))
	_add_sphere(person, 0.19, materials["skin"], Vector3(0, 1.86, 0))

	var leg_mesh := CapsuleMesh.new()
	leg_mesh.radius = 0.09
	leg_mesh.height = 0.66
	for leg_index in range(2):
		var leg := _add_mesh(person, leg_mesh, materials["player_pants"], Vector3(-0.11 if leg_index == 0 else 0.11, 0.48, 0))
		leg.name = "Leg%d" % leg_index
	return person


func _create_traffic_vehicle(index: int) -> Node3D:
	var vehicle := Node3D.new()
	vehicle.name = "OSM_Traffic_%02d" % index
	var paints := [Color("#a84c3d"), Color("#697f78"), Color("#c1bba8"), Color("#52677b")]
	var paint := _material(paints[index % paints.size()], 0.62)
	var wheel := SphereMesh.new()
	wheel.radius = 0.28
	wheel.height = 0.56
	wheel.radial_segments = 10
	wheel.rings = 5
	for x in [-0.78, 0.78]:
		for z in [-1.12, 1.12]:
			_add_mesh(vehicle, wheel, materials["dark"], Vector3(x, 0.3, z))
	_make_box(vehicle, Vector3(1.7, 0.62, 3.65), Vector3(0, 0.65, 0), paint)
	_make_box(vehicle, Vector3(1.36, 0.52, 1.75), Vector3(0, 1.17, 0.05), materials["white"])
	for x in [-0.58, 0.58]:
		_make_box(vehicle, Vector3(0.18, 0.12, 0.08), Vector3(x, 0.65, -1.86), materials["white"])
		_make_box(vehicle, Vector3(0.18, 0.12, 0.08), Vector3(x, 0.65, 1.86), materials["bike"])
	return vehicle


func _update_moving_agents(delta: float) -> void:
	for agent in traffic_vehicles:
		_advance_moving_agent(agent, delta)
	for agent in pedestrians:
		_advance_moving_agent(agent, delta)


func _advance_moving_agent(agent: Dictionary, delta: float) -> void:
	var route: PackedVector3Array = agent["route"]
	if route.size() < 2:
		return
	var node: Node3D = agent["node"]
	var route_index: int = agent["route_index"]
	var target := route[route_index]
	var direction := target - node.position
	direction.y = 0.0
	var distance := direction.length()
	if distance < 0.15:
		route_index = (route_index + 1) % route.size()
		target = route[route_index]
		direction = target - node.position
		direction.y = 0.0
		distance = direction.length()
	if distance > 0.001:
		direction /= distance
		node.position += direction * minf(float(agent["speed"]) * delta, distance)
		node.look_at(node.global_position + direction, Vector3.UP)

	agent["route_index"] = route_index
	if not agent["legs"].is_empty():
		agent["phase"] = float(agent["phase"]) + delta * 8.0
		var legs: Array = agent["legs"]
		for index in range(legs.size()):
			legs[index].rotation.x = sin(float(agent["phase"]) + index * PI) * 0.28


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return

	if event.keycode == KEY_T:
		weather_index = (weather_index + 1) % 3
		_apply_weather()
		_show_toast("Cuaca berubah · " + weather_status.split(" · ")[0])
		_save_game()
	elif event.keycode == KEY_E:
		if player.global_position.distance_to(food_shop_position) < 2.5:
			_buy_food()
		elif not job_active and not job_completed and player.global_position.distance_to(delivery_bike.global_position) < 3.4:
			delivery_route = city_map.find_route(player.global_position, delivery_goal_position)
			if delivery_route.size() < 2:
				push_warning("Rute kurir tidak dapat dihitung dari jaringan jalan OSM.")
				_show_toast("Rute jalan tidak tersedia.")
				return
			job_active = true
			_update_mission_ui()
			_show_toast("Pesanan diambil · tujuan ditandai")
			_update_minimap()
			_save_game()


func _physics_process(delta: float) -> void:
	var direction := Vector3.ZERO
	direction.x = float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	direction.z = float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	direction = direction.normalized()

	var speed := 8.2 if Input.is_key_pressed(KEY_SHIFT) else 5.0
	if hunger <= 0.0:
		speed *= 0.65
	player.velocity.x = move_toward(player.velocity.x, direction.x * speed, 24.0 * delta)
	player.velocity.z = move_toward(player.velocity.z, direction.z * speed, 24.0 * delta)
	if not player.is_on_floor():
		player.velocity.y -= 24.0 * delta
	else:
		player.velocity.y = 0.0
	player.move_and_slide()

	if direction.length_squared() > 0.01:
		player.look_at(player.global_position + direction, Vector3.UP)
		for i in range(player_legs.size()):
			player_legs[i].rotation.x = sin(elapsed * 11.0 + i * PI) * 0.45
	else:
		for leg in player_legs:
			leg.rotation.x = move_toward(leg.rotation.x, 0.0, delta * 4.0)

	if job_active and player.global_position.distance_to(delivery_goal_position) < 5.0:
		job_active = false
		job_completed = true
		delivery_route = PackedVector3Array()
		money += DELIVERY_PAY
		_update_mission_ui()
		_update_status_label()
		_show_toast("Pesanan terkirim · +Rp 25.000")
		_save_game()


func _process(delta: float) -> void:
	elapsed += delta
	_update_moving_agents(delta)
	weather_elapsed += delta
	save_elapsed += delta
	status_elapsed += delta
	route_elapsed += delta
	minimap_elapsed += delta
	hunger = maxf(0.0, hunger - HUNGER_DECAY_PER_SECOND * delta)

	if status_elapsed >= 1.0:
		status_elapsed = 0.0
		_update_status_label()

	if save_elapsed >= 30.0:
		save_elapsed = 0.0
		_save_game()

	if weather_elapsed >= 60.0:
		weather_index = (weather_index + 1) % 3
		_apply_weather()
		_show_toast("Perubahan cuaca · " + weather_status.split(" · ")[0])
		_save_game()

	if job_active and route_elapsed >= 1.5:
		route_elapsed = 0.0
		var updated_route := city_map.find_route(player.global_position, delivery_goal_position)
		if updated_route.size() >= 2:
			delivery_route = updated_route
	if minimap_elapsed >= 0.5:
		minimap_elapsed = 0.0
		_update_minimap()

	var target := player.global_position + Vector3(0, 4.8, 9.0)
	camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-delta * 5.0))
	camera.look_at(player.global_position + Vector3(0, 1.2, -1.5), Vector3.UP)
	rain.global_position = player.global_position + Vector3(0, 7.0, 0)

	var near_food_stall := player.global_position.distance_to(food_shop_position) < 2.5
	var near_bike := player.global_position.distance_to(delivery_bike.global_position) < 3.4
	if near_food_stall:
		interaction_label.visible = true
		interaction_label.text = "E   BELI MAKANAN DI " + food_shop_name.to_upper() + "  ·  " + _format_rupiah(FOOD_PRICE)
	elif job_active:
		interaction_label.visible = true
		interaction_label.text = "RUTE OSM   ·   %d M   ·   LIHAT PETA" % roundi(_route_length(delivery_route))
	elif not job_completed and near_bike:
		interaction_label.visible = true
		interaction_label.text = "E   AMBIL PESANAN KURIR"
	else:
		interaction_label.visible = false

	var total_minutes := 17 * 60 + 42 + floori(elapsed / 6.0)
	clock_label.text = "%02d:%02d" % [int(total_minutes / 60) % 24, total_minutes % 60]
	toast_label.visible = Time.get_ticks_msec() < toast_until


func _apply_weather() -> void:
	match weather_index:
		0:
			weather_status = "CERAH · 31°C"
			rain.emitting = false
			world_environment.background_color = Color("#91a3a2")
			world_environment.ambient_light_color = Color("#c1bba4")
			world_environment.ambient_light_energy = 0.9
			world_environment.fog_light_color = Color("#91a3a2")
			world_environment.fog_density = 0.003
			sun.light_color = Color("#ffe0ad")
			sun.light_energy = 1.35
		1:
			weather_status = "HUJAN RINGAN · 28°C"
			rain.amount = 350
			rain.emitting = true
			world_environment.background_color = Color("#778286")
			world_environment.ambient_light_color = Color("#9aa4a2")
			world_environment.ambient_light_energy = 0.7
			world_environment.fog_light_color = Color("#778286")
			world_environment.fog_density = 0.004
			sun.light_color = Color("#f0bd86")
			sun.light_energy = 1.15
		2:
			weather_status = "HUJAN LEBAT · 25°C"
			rain.amount = 700
			rain.emitting = true
			world_environment.background_color = Color("#4c5a60")
			world_environment.ambient_light_color = Color("#77858b")
			world_environment.ambient_light_energy = 0.45
			world_environment.fog_light_color = Color("#4c5a60")
			world_environment.fog_density = 0.012
			sun.light_color = Color("#b0bdc0")
			sun.light_energy = 0.7

	weather_elapsed = 0.0
	_update_status_label()


func _update_status_label() -> void:
	if money_label:
		money_label.text = weather_status + "\nDOMPET  " + _format_rupiah(money) + "\nLAPAR  " + str(roundi(hunger)) + "%"


func _buy_food() -> void:
	if hunger >= 95.0:
		_show_toast("Kamu masih kenyang.")
		return
	if money < FOOD_PRICE:
		_show_toast("Uangmu belum cukup untuk membeli makanan.")
		return

	money -= FOOD_PRICE
	hunger = minf(100.0, hunger + FOOD_HUNGER_RESTORE)
	_update_status_label()
	_show_toast("Nasi bungkus dibeli · -" + _format_rupiah(FOOD_PRICE))
	_save_game()


func _update_mission_ui() -> void:
	if job_completed:
		mission_label.text = "•  Pesanan berhasil diantar"
		mission_note.text = "Upah Rp 25.000 masuk ke dompetmu."
	elif job_active:
		mission_label.text = "•  Antar pesanan ke tujuan"
		mission_note.text = "Antarkan pesanan ke penanda di jalan."
	else:
		mission_label.text = "•  Pekerjaan kurir"
		mission_note.text = "Temui kurir, lalu antarkan pesanannya."


func _update_minimap() -> void:
	if minimap:
		var vehicle_positions := PackedVector3Array()
		for agent in traffic_vehicles:
			var node: Node3D = agent["node"]
			vehicle_positions.append(node.global_position)
		var pedestrian_positions := PackedVector3Array()
		for agent in pedestrians:
			var node: Node3D = agent["node"]
			pedestrian_positions.append(node.global_position)
		minimap.update_state(player.global_position, delivery_goal_position, delivery_route, job_active, vehicle_positions, pedestrian_positions)


func _route_length(route: PackedVector3Array) -> float:
	var distance := 0.0
	for index in range(route.size() - 1):
		distance += route[index].distance_to(route[index + 1])
	return distance


func _load_game() -> void:
	var save := ConfigFile.new()
	var error := save.load(SAVE_PATH)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_error("Gagal memuat simpanan game: " + error_string(error))
		return

	var saved_money: Variant = save.get_value("game", "money", STARTING_MONEY)
	if typeof(saved_money) == TYPE_INT and saved_money >= 0:
		money = saved_money
	else:
		push_warning("Nilai uang pada simpanan tidak valid; memakai saldo awal.")

	var saved_hunger: Variant = save.get_value("player", "hunger", hunger)
	if typeof(saved_hunger) == TYPE_FLOAT or typeof(saved_hunger) == TYPE_INT:
		hunger = clampf(float(saved_hunger), 0.0, 100.0)
	else:
		push_warning("Nilai lapar pada simpanan tidak valid; memakai nilai awal.")

	var saved_elapsed: Variant = save.get_value("game", "elapsed", elapsed)
	if typeof(saved_elapsed) == TYPE_FLOAT or typeof(saved_elapsed) == TYPE_INT:
		elapsed = maxf(0.0, float(saved_elapsed))

	var saved_weather: Variant = save.get_value("game", "weather_index", weather_index)
	if typeof(saved_weather) == TYPE_INT and saved_weather >= 0 and saved_weather < 3:
		weather_index = saved_weather

	var saved_map_version: Variant = save.get_value("game", "map_version", 0)
	var same_map: bool = typeof(saved_map_version) == TYPE_INT and saved_map_version == MAP_VERSION

	var saved_job_active: Variant = save.get_value("job", "active", job_active)
	if typeof(saved_job_active) == TYPE_BOOL:
		job_active = saved_job_active

	var saved_job_completed: Variant = save.get_value("job", "completed", job_completed)
	if typeof(saved_job_completed) == TYPE_BOOL:
		job_completed = saved_job_completed
	if job_completed:
		job_active = false

	if same_map and save.has_section_key("player", "position"):
		var saved_position: Variant = save.get_value("player", "position")
		if typeof(saved_position) == TYPE_VECTOR3 and absf(saved_position.x) < 750.0 and absf(saved_position.z) < 750.0:
			player.position = saved_position
		else:
			push_warning("Posisi pemain pada simpanan tidak valid; memakai posisi awal.")
	else:
		player.position = city_map.player_spawn_position
		job_active = false


func _save_game() -> void:
	var save := ConfigFile.new()
	save.set_value("game", "map_version", MAP_VERSION)
	save.set_value("game", "money", money)
	save.set_value("game", "elapsed", elapsed)
	save.set_value("game", "weather_index", weather_index)
	save.set_value("player", "hunger", hunger)
	save.set_value("player", "position", player.position)
	save.set_value("job", "active", job_active)
	save.set_value("job", "completed", job_completed)

	var error := save.save(SAVE_PATH)
	if error != OK:
		push_error("Gagal menyimpan progres game: " + error_string(error))


func _exit_tree() -> void:
	if is_instance_valid(player):
		_save_game()


func _show_toast(message: String) -> void:
	toast_label.text = message
	toast_until = Time.get_ticks_msec() + 2600
	toast_label.visible = true


func _format_rupiah(amount: int) -> String:
	var digits := str(amount)
	var formatted := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			formatted += "."
		formatted += digits[index]
	return "Rp " + formatted
