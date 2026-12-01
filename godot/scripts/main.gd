extends Node3D

const SAVE_PATH := "user://nusantara_save.cfg"
const MAP_VERSION := 1
const WEATHER_CACHE_PATH := "user://jakarta_weather_cache.json"
const WEATHER_API_URL := "https://api.open-meteo.com/v1/forecast?latitude=-6.186&longitude=106.823&current=temperature_2m,precipitation,weather_code&timezone=Asia%2FJakarta"
const WEATHER_REFRESH_SECONDS := 900.0
const WEATHER_REQUEST_TIMEOUT := 8.0
const JAKARTA_UTC_OFFSET_SECONDS := 7 * 60 * 60
const JAKARTA_LATITUDE := -6.186
const JAKARTA_LONGITUDE := 106.823
const SOLAR_REFRESH_SECONDS := 60.0
const SKY_SHADER := preload("res://shaders/jakarta_sky.gdshader")

var player: CharacterBody3D
var player_legs: Array[MeshInstance3D] = []
var camera: Camera3D
var rain: CPUParticles3D
var world_environment: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_material: ShaderMaterial
var city_map: OSMCity
var minimap: OSMMinimap
var minimap_expanded := false
var interaction_label: Label
var toast_label: Label
var status_label: Label
var clock_label: Label
var title_label: Label
var location_label: Label
var controls_hint_label: Label
var osm_credit_label: Label
var minimap_label: Label
var animation_elapsed := 0.0
var clock_elapsed := 0.0
var weather_elapsed := 0.0
var minimap_elapsed := 0.0
var interaction_elapsed := 0.0
var solar_elapsed := 0.0
var weather_index := 0
var weather_status := "CUACA TIDAK TERSEDIA"
var weather_condition := ""
var weather_temperature := 0.0
var weather_source := "OFFLINE"
var weather_request_in_progress := false
var toast_until := 0
var touch_controls_enabled := false
var mobile_run_pressed := false
var touch_move_direction := Vector2.ZERO
var joystick_touch_index := -1
var joystick_base: Panel
var joystick_knob: Panel
var touch_run_button: Button
var touch_action_button: Button
var joystick_center := Vector2.ZERO
var hud_viewport_size := Vector2.ZERO

var materials: Dictionary = {}


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	_create_materials()
	_create_environment()
	city_map = OSMCity.new()
	add_child(city_map)
	var map_loading_layer: CanvasLayer
	if not city_map.map_initialized:
		map_loading_layer = CanvasLayer.new()
		add_child(map_loading_layer)
		var loading_label := Label.new()
		loading_label.text = "MEMUAT PETA…"
		loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		loading_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		loading_label.add_theme_font_size_override("font_size", 20)
		map_loading_layer.add_child(loading_label)
		await city_map.map_data_ready
		map_loading_layer.queue_free()

	_build_player()
	_load_game()
	_build_rain()
	_build_hud()
	_load_weather_cache()
	_apply_weather()
	_update_minimap()
	_update_clock_label()
	set_process(true)
	set_physics_process(true)
	set_process_input(true)
	_refresh_live_weather()


func _create_materials() -> void:
	materials = {
		"dark": _material(Color("#303638"), 0.82),
		"white": _material(Color("#d8d1bd"), 0.84),
		"player_shirt": _material(Color("#647768"), 0.86),
		"player_pants": _material(Color("#363d3d"), 0.9),
		"skin": _material(Color("#99725c"), 0.9)
	}


func _material(color: Color, roughness := 0.85, metallic := 0.0) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	result.metallic = metallic
	return result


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


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	title_label = _add_label(layer, "NUSANTARA  /  DATA LANGSUNG", Vector2(30, 22), Vector2(450, 28), 14, Color("#e8eee1"))
	location_label = _add_label(layer, "JAKARTA / INDONESIA", Vector2(855, 22), Vector2(395, 28), 12, Color("#dce4d9"), HORIZONTAL_ALIGNMENT_RIGHT)

	clock_label = _add_label(layer, "--:-- WIB", Vector2(1120, 64), Vector2(120, 26), 15, Color("#f1f3eb"), HORIZONTAL_ALIGNMENT_RIGHT)
	status_label = _add_label(layer, "CUACA TIDAK TERSEDIA · OFFLINE", Vector2(930, 93), Vector2(310, 24), 11, Color("#e4eadf"), HORIZONTAL_ALIGNMENT_RIGHT)
	interaction_label = _add_label(layer, "E   LIHAT INFO TEMPAT OSM", Vector2(430, 620), Vector2(420, 32), 14, Color("#f3f5ef"), HORIZONTAL_ALIGNMENT_CENTER)
	interaction_label.visible = false
	toast_label = _add_label(layer, "", Vector2(370, 152), Vector2(540, 30), 15, Color("#e3efcf"), HORIZONTAL_ALIGNMENT_CENTER)
	toast_label.visible = false
	controls_hint_label = _add_label(layer, "WASD / ↑↓←→  JALAN   SHIFT  LARI   E  INFO TEMPAT   T  CUACA", Vector2(30, 676), Vector2(780, 24), 11, Color("#d5dbd2"))
	osm_credit_label = _add_label(layer, "PETA %s · © OpenStreetMap contributors · Open-Meteo" % city_map.map_data_source, Vector2(905, 676), Vector2(345, 24), 10, Color("#303839"), HORIZONTAL_ALIGNMENT_RIGHT)
	minimap_label = _add_label(layer, "PETA %s · SCROLL / PINCH ZOOM" % city_map.map_data_source, Vector2(1002, 448), Vector2(248, 20), 10, Color("#d5dbd2"))
	minimap = OSMMinimap.new()
	minimap.configure(city_map.map_bounds, city_map.roads, city_map.buildings, city_map.places)
	minimap.activated.connect(_toggle_minimap)
	layer.add_child(minimap)

	var viewport_size := get_viewport().get_visible_rect().size
	var window_size := DisplayServer.window_get_size()
	touch_controls_enabled = DisplayServer.is_touchscreen_available() \
		or OS.has_feature("mobile") \
		or (OS.has_feature("web") and window_size.x < 800)
	if touch_controls_enabled:
		_build_mobile_controls(layer)
	_layout_hud(viewport_size)


func _toggle_minimap() -> void:
	minimap_expanded = not minimap_expanded
	minimap.set_map_expanded(minimap_expanded)
	minimap_label.text = "PETA %s · SCROLL/PINCH ZOOM · GESER" % city_map.map_data_source if minimap_expanded else "PETA %s · SCROLL/PINCH ZOOM" % city_map.map_data_source
	_layout_hud(get_viewport().get_visible_rect().size)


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


func _build_mobile_controls(layer: CanvasLayer) -> void:
	joystick_base = Panel.new()
	joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_base.add_theme_stylebox_override("panel", _touch_style(Color(0.08, 0.1, 0.11, 0.38), Color(1.0, 1.0, 1.0, 0.3), 80))
	layer.add_child(joystick_base)

	joystick_knob = Panel.new()
	joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_knob.add_theme_stylebox_override("panel", _touch_style(Color(0.86, 0.9, 0.82, 0.62), Color(1.0, 1.0, 1.0, 0.55), 40))
	layer.add_child(joystick_knob)

	touch_run_button = _create_mobile_button(layer, "LARI")
	touch_run_button.toggle_mode = true
	touch_run_button.toggled.connect(_set_mobile_run_pressed)

	touch_action_button = _create_mobile_button(layer, "INFO")
	touch_action_button.pressed.connect(_interact)


func _create_mobile_button(parent: CanvasLayer, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color("#f4f5ef"))
	button.add_theme_color_override("font_pressed_color", Color("#ffffff"))
	button.add_theme_stylebox_override("normal", _touch_style(Color(0.08, 0.1, 0.11, 0.54), Color(1.0, 1.0, 1.0, 0.48), 64))
	button.add_theme_stylebox_override("hover", _touch_style(Color(0.15, 0.2, 0.19, 0.7), Color(1.0, 1.0, 1.0, 0.65), 64))
	button.add_theme_stylebox_override("pressed", _touch_style(Color(0.42, 0.52, 0.38, 0.82), Color(1.0, 1.0, 1.0, 0.8), 64))
	parent.add_child(button)
	return button


func _touch_style(background: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	return style


func _layout_hud(viewport_size: Vector2) -> void:
	hud_viewport_size = viewport_size
	var window_width := float(DisplayServer.window_get_size().x)
	var compact := touch_controls_enabled or viewport_size.x < 800.0 or (OS.has_feature("web") and window_width < 800.0)
	var ui_scale := 1.0
	if compact and OS.has_feature("web"):
		ui_scale = clampf(viewport_size.x / maxf(window_width, 1.0), 1.0, 4.0)

	title_label.text = "NUSANTARA" if compact else "NUSANTARA  /  DATA LANGSUNG"
	title_label.position = Vector2(24, 16) * ui_scale
	title_label.size = Vector2(190 if compact else 450, 28) * ui_scale
	location_label.visible = not compact
	location_label.position = Vector2(viewport_size.x - 425, 16) * ui_scale
	location_label.size = Vector2(395, 28) * ui_scale

	if compact:
		clock_label.position = Vector2(viewport_size.x - 130 * ui_scale, 14 * ui_scale)
		clock_label.size = Vector2(112, 24) * ui_scale
		status_label.position = Vector2(viewport_size.x - 252 * ui_scale, 42 * ui_scale)
		status_label.size = Vector2(236, 24) * ui_scale
	else:
		clock_label.position = Vector2(viewport_size.x - 160, 64) * ui_scale
		clock_label.size = Vector2(120, 26) * ui_scale
		status_label.position = Vector2(viewport_size.x - 350, 93) * ui_scale
		status_label.size = Vector2(310, 24) * ui_scale

	var minimap_size := Vector2(248, 188) * ui_scale
	var minimap_position := Vector2(viewport_size.x - 278, viewport_size.y - 250) * ui_scale
	if minimap_expanded:
		var map_aspect := maxf(minimap.map_bounds.size.x, 0.01) / maxf(minimap.map_bounds.size.y, 0.01)
		var max_map_width := viewport_size.x * 0.9
		var max_map_height := viewport_size.y * 0.78
		minimap_size = Vector2(max_map_width, max_map_width / map_aspect)
		if minimap_size.y > max_map_height:
			minimap_size = Vector2(max_map_height * map_aspect, max_map_height)
		minimap_position = (viewport_size - minimap_size) * 0.5
		minimap.z_index = 5
		minimap_label.z_index = 6
	elif compact:
		minimap_size = Vector2(minf(190.0, viewport_size.x * 0.42), minf(145.0, viewport_size.x * 0.32)) * ui_scale
		minimap_position = Vector2(viewport_size.x - minimap_size.x - 16 * ui_scale, 136 * ui_scale)
		minimap.z_index = 0
		minimap_label.z_index = 0
	else:
		minimap.z_index = 0
		minimap_label.z_index = 0
	minimap.position = minimap_position
	minimap.size = minimap_size
	minimap_label.position = Vector2(minimap_position.x, minimap_position.y - 22 * ui_scale)
	minimap_label.size = Vector2(minimap_size.x, 20 * ui_scale)
	controls_hint_label.visible = not touch_controls_enabled
	controls_hint_label.position = Vector2(30, viewport_size.y - 44) * ui_scale
	controls_hint_label.size = Vector2(780, 24) * ui_scale
	osm_credit_label.visible = true
	if compact:
		osm_credit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		osm_credit_label.position = Vector2(24, 80) * ui_scale
		osm_credit_label.size = Vector2(maxf(0.0, viewport_size.x - 48.0), 20) * ui_scale
	else:
		osm_credit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		osm_credit_label.position = Vector2(viewport_size.x - 375, viewport_size.y - 44) * ui_scale
		osm_credit_label.size = Vector2(345, 24) * ui_scale
	var interaction_width := minf(420.0 * ui_scale, viewport_size.x - 32.0 * ui_scale)
	interaction_label.size = Vector2(interaction_width, 32 * ui_scale)
	interaction_label.position = Vector2((viewport_size.x - interaction_width) * 0.5, viewport_size.y - (160 if compact else 100) * ui_scale)
	toast_label.size = Vector2(540, 30) * ui_scale
	toast_label.position = Vector2((viewport_size.x - toast_label.size.x) * 0.5, 152 * ui_scale)
	_set_label_font_scale(title_label, 14, ui_scale)
	_set_label_font_scale(location_label, 12, ui_scale)
	_set_label_font_scale(clock_label, 15, ui_scale)
	_set_label_font_scale(status_label, 11, ui_scale)
	_set_label_font_scale(interaction_label, 14, ui_scale)
	_set_label_font_scale(toast_label, 15, ui_scale)
	_set_label_font_scale(controls_hint_label, 11, ui_scale)
	_set_label_font_scale(osm_credit_label, 9, ui_scale)
	_set_label_font_scale(minimap_label, 10, ui_scale)

	if touch_controls_enabled:
		_layout_mobile_controls(viewport_size, ui_scale)


func _set_label_font_scale(label: Label, base_size: int, scale: float) -> void:
	label.add_theme_font_size_override("font_size", maxi(1, roundi(float(base_size) * scale)))


func _layout_mobile_controls(viewport_size: Vector2, ui_scale: float) -> void:
	var scale := clampf(viewport_size.x / 900.0, 0.78, 1.0)
	var joystick_size := 168.0 * scale * ui_scale
	var action_size := 112.0 * scale * ui_scale
	var run_size := 96.0 * scale * ui_scale
	var margin := 20.0 * scale * ui_scale

	joystick_base.size = Vector2.ONE * joystick_size
	joystick_base.position = Vector2(margin, viewport_size.y - joystick_size - margin)
	joystick_center = joystick_base.position + joystick_base.size * 0.5
	joystick_knob.size = Vector2.ONE * joystick_size * 0.43
	joystick_knob.position = joystick_center - joystick_knob.size * 0.5
	joystick_base.add_theme_stylebox_override("panel", _touch_style(Color(0.08, 0.1, 0.11, 0.38), Color(1.0, 1.0, 1.0, 0.3), roundi(joystick_size * 0.5)))
	joystick_knob.add_theme_stylebox_override("panel", _touch_style(Color(0.86, 0.9, 0.82, 0.62), Color(1.0, 1.0, 1.0, 0.55), roundi(joystick_knob.size.x * 0.5)))
	touch_action_button.add_theme_font_size_override("font_size", roundi(16 * ui_scale))
	touch_run_button.add_theme_font_size_override("font_size", roundi(16 * ui_scale))
	touch_action_button.add_theme_stylebox_override("normal", _touch_style(Color(0.08, 0.1, 0.11, 0.54), Color(1.0, 1.0, 1.0, 0.48), roundi(action_size * 0.5)))
	touch_action_button.add_theme_stylebox_override("hover", _touch_style(Color(0.15, 0.2, 0.19, 0.7), Color(1.0, 1.0, 1.0, 0.65), roundi(action_size * 0.5)))
	touch_action_button.add_theme_stylebox_override("pressed", _touch_style(Color(0.42, 0.52, 0.38, 0.82), Color(1.0, 1.0, 1.0, 0.8), roundi(action_size * 0.5)))
	touch_run_button.add_theme_stylebox_override("normal", _touch_style(Color(0.08, 0.1, 0.11, 0.54), Color(1.0, 1.0, 1.0, 0.48), roundi(run_size * 0.5)))
	touch_run_button.add_theme_stylebox_override("hover", _touch_style(Color(0.15, 0.2, 0.19, 0.7), Color(1.0, 1.0, 1.0, 0.65), roundi(run_size * 0.5)))
	touch_run_button.add_theme_stylebox_override("pressed", _touch_style(Color(0.42, 0.52, 0.38, 0.82), Color(1.0, 1.0, 1.0, 0.8), roundi(run_size * 0.5)))

	_set_bottom_right_button(touch_action_button, action_size, margin, margin)
	_set_bottom_right_button(touch_run_button, run_size, action_size + margin * 1.8, margin)


func _set_bottom_right_button(button: Button, diameter: float, right_margin: float, bottom_margin: float) -> void:
	button.anchor_left = 1.0
	button.anchor_top = 1.0
	button.anchor_right = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = -right_margin - diameter
	button.offset_top = -bottom_margin - diameter
	button.offset_right = -right_margin
	button.offset_bottom = -bottom_margin


func _handle_mobile_touch(event: InputEvent) -> void:
	if not touch_controls_enabled:
		return

	if event is InputEventScreenTouch:
		if event.pressed and joystick_touch_index == -1:
			var touch_zone := Rect2(joystick_base.position, joystick_base.size).grow(18.0)
			if touch_zone.has_point(event.position):
				joystick_touch_index = event.index
				_update_joystick(event.position)
				get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == joystick_touch_index:
			joystick_touch_index = -1
			touch_move_direction = Vector2.ZERO
			joystick_knob.position = joystick_center - joystick_knob.size * 0.5
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == joystick_touch_index:
		_update_joystick(event.position)
		get_viewport().set_input_as_handled()


func _update_joystick(touch_position: Vector2) -> void:
	var max_offset := (joystick_base.size.x - joystick_knob.size.x) * 0.5
	var offset := (touch_position - joystick_center).limit_length(max_offset)
	touch_move_direction = offset / max_offset
	if touch_move_direction.length() < 0.12:
		touch_move_direction = Vector2.ZERO
	joystick_knob.position = joystick_center + offset - joystick_knob.size * 0.5


func _set_mobile_run_pressed(pressed: bool) -> void:
	mobile_run_pressed = pressed
	touch_run_button.text = "LARI ON" if pressed else "LARI"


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


func _input(event: InputEvent) -> void:
	_handle_mobile_touch(event)
	if not event is InputEventKey or not event.pressed or event.echo:
		return

	if event.keycode == KEY_T:
		_cycle_weather()
	elif event.keycode == KEY_E:
		_interact()


func _cycle_weather() -> void:
	if weather_request_in_progress:
		_show_toast("Cuaca sedang diperbarui.")
		return
	_show_toast("Memperbarui cuaca Jakarta…")
	_refresh_live_weather(true)


func _interact() -> void:
	var place := city_map.find_nearest_place(player.global_position, 10.0)
	if place.is_empty():
		_show_toast("Tidak ada lokasi OSM di dekatmu.")
		return
	_show_toast("%s · DATA OPENSTREETMAP" % str(place.get("name", "Lokasi")))


func _physics_process(delta: float) -> void:
	animation_elapsed += delta
	var direction_input := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	) + touch_move_direction
	direction_input = direction_input.limit_length()
	var direction := Vector3(direction_input.x, 0.0, direction_input.y)

	var running := Input.is_key_pressed(KEY_SHIFT) or mobile_run_pressed
	var speed := 10.0 if running else 5.0
	var acceleration := 36.0 if running else 24.0
	player.velocity.x = move_toward(player.velocity.x, direction.x * speed, acceleration * delta)
	player.velocity.z = move_toward(player.velocity.z, direction.z * speed, acceleration * delta)
	if not player.is_on_floor():
		player.velocity.y -= 24.0 * delta
	else:
		player.velocity.y = 0.0
	player.move_and_slide()

	if direction.length_squared() > 0.01:
		player.look_at(player.global_position + direction, Vector3.UP)
		for i in range(player_legs.size()):
			player_legs[i].rotation.x = sin(animation_elapsed * 11.0 + i * PI) * 0.45
	else:
		for leg in player_legs:
			leg.rotation.x = move_toward(leg.rotation.x, 0.0, delta * 4.0)


func _process(delta: float) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size != hud_viewport_size:
		_layout_hud(viewport_size)

	clock_elapsed += delta
	weather_elapsed += delta
	minimap_elapsed += delta
	interaction_elapsed += delta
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

	if minimap_elapsed >= 1.0:
		minimap_elapsed = 0.0
		_update_minimap()
	if interaction_elapsed >= 0.25:
		interaction_elapsed = 0.0
		_update_interaction_prompt()

	var target := player.global_position + Vector3(0, 4.8, 9.0)
	camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-delta * 5.0))
	camera.look_at(player.global_position + Vector3(0, 1.2, -1.5), Vector3.UP)
	rain.global_position = player.global_position + Vector3(0, 7.0, 0)

	toast_label.visible = Time.get_ticks_msec() < toast_until


func _update_interaction_prompt() -> void:
	var nearby_place := city_map.find_nearest_place(player.global_position, 10.0)
	if not nearby_place.is_empty():
		interaction_label.visible = true
		interaction_label.text = ("INFO" if touch_controls_enabled else "E  INFO") + "   " + str(nearby_place.get("name", "LOKASI OSM")).to_upper()
	else:
		interaction_label.visible = false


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


func _update_minimap() -> void:
	if minimap:
		minimap.update_state(player.global_position)


func _update_clock_label() -> void:
	if is_instance_valid(clock_label):
		clock_label.text = _format_jakarta_time(Time.get_unix_time_from_system())


func _format_jakarta_time(unix_time: float) -> String:
	var jakarta_time := Time.get_datetime_dict_from_unix_time(unix_time + JAKARTA_UTC_OFFSET_SECONDS)
	return "%02d:%02d WIB" % [jakarta_time.hour, jakarta_time.minute]


func _load_game() -> void:
	var save := ConfigFile.new()
	var error := save.load(SAVE_PATH)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_error("Gagal memuat simpanan game: " + error_string(error))
		return

	var saved_map_version: Variant = save.get_value("game", "map_version", 0)
	var same_map: bool = typeof(saved_map_version) == TYPE_INT and saved_map_version == MAP_VERSION

	if same_map and save.has_section_key("player", "position"):
		var saved_position: Variant = save.get_value("player", "position")
		if typeof(saved_position) == TYPE_VECTOR3 and absf(saved_position.x) < 750.0 and absf(saved_position.z) < 750.0:
			player.position = saved_position
		else:
			push_warning("Posisi pemain pada simpanan tidak valid; memakai posisi awal.")
	else:
		player.position = city_map.player_spawn_position


func _save_game() -> void:
	var save := ConfigFile.new()
	save.set_value("game", "map_version", MAP_VERSION)
	save.set_value("player", "position", player.position)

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
