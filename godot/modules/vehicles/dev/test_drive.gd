extends Node3D
## Scene uji berkendara (alat pengembang, bukan bagian game).
## Dibangun lewat kode agar tidak perlu menyunting berkas .tscn dengan tangan.
##
## Jalankan scene ini dengan F6 di Godot (Run Current Scene).
## Kendali: panah = gas/belok, Spasi = rem, 1-6 = ganti kelas kendaraan,
##         B = jalan basah/kering, R = kembalikan ke titik awal.
## Catatan: sepeda motor (kelas 6) sementara memakai empat titik roda rapat agar tidak
## terguling; keseimbangan dua roda belum dibuat.

const CLASS_IDS: Array[String] = ["mobil_penumpang", "pikap", "angkot", "bus", "truk", "motor"]

var vehicle: RaycastVehicle
var manual_control: bool = true  # uji otomatis mematikan ini lalu mengisi throttle sendiri
var catalog := VehicleCatalog.new()

var _camera: Camera3D
var _hud: Label
var _class_id: String = CLASS_IDS[0]
var _wet: bool = false


func _ready() -> void:
	catalog.load_from_file()
	_build_world()
	_spawn_vehicle(_class_id)


func _build_world() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(400.0, 1.0, 400.0)
	floor_shape.shape = floor_box
	floor_body.add_child(floor_shape)
	floor_body.add_child(_make_box_mesh(floor_box.size, Color(0.35, 0.37, 0.35)))
	add_child(floor_body)

	# Dinding uji tabrakan, 60 m di depan titik awal.
	var wall := StaticBody3D.new()
	wall.position = Vector3(0.0, 1.5, -60.0)
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(20.0, 3.0, 1.0)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	wall.add_child(_make_box_mesh(wall_box.size, Color(0.7, 0.3, 0.25)))
	add_child(wall)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	add_child(sun)

	_camera = Camera3D.new()
	_camera.position = Vector3(0.0, 4.0, 9.0)
	add_child(_camera)

	var layer := CanvasLayer.new()
	_hud = Label.new()
	_hud.position = Vector2(16.0, 16.0)
	layer.add_child(_hud)
	add_child(layer)


func _make_box_mesh(size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	return instance


func _layout_for(wheels: int) -> Dictionary:
	match wheels:
		6:
			return {"size": Vector3(2.4, 0.9, 7.0), "track": 1.0, "axles": [-2.4, 1.6, 2.6]}
		2:
			return {"size": Vector3(0.5, 0.6, 2.0), "track": 0.15, "axles": [-0.8, 0.8]}
		_:
			return {"size": Vector3(1.8, 0.6, 4.0), "track": 0.9, "axles": [-1.4, 1.4]}


func _spawn_vehicle(id: String) -> void:
	var spec := catalog.get_spec(id)
	var tank := catalog.make_tank(id)
	if spec.is_empty() or tank == null:
		push_warning("test_drive: kelas tidak ditemukan: " + id)
		return
	if vehicle != null:
		vehicle.queue_free()
		vehicle = null
	_class_id = id

	var layout := _layout_for(int(spec["wheels"]))
	var size: Vector3 = layout["size"]
	var axles: Array = layout["axles"]
	var track: float = layout["track"]

	var car := RaycastVehicle.new()
	car.name = "Vehicle"
	car.spec_id = id
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0.0, 0.2, 0.0)
	car.add_child(shape)
	var body_mesh := _make_box_mesh(size, Color(0.2, 0.4, 0.8))
	body_mesh.position = Vector3(0.0, 0.2, 0.0)
	car.add_child(body_mesh)

	for i in axles.size():
		for side in [-1.0, 1.0]:
			var ray := RayCast3D.new()
			ray.position = Vector3(side * track, 0.0, float(axles[i]))
			ray.add_to_group("vehicle_wheels")
			if i == 0:
				ray.set_meta("steer", true)
			if i == axles.size() - 1:
				ray.set_meta("drive", true)
			car.add_child(ray)
			var wheel_mesh := _make_box_mesh(Vector3(0.2, 0.6, 0.6), Color(0.05, 0.05, 0.05))
			wheel_mesh.position = ray.position + Vector3(0.0, -0.35, 0.0)
			car.add_child(wheel_mesh)

	car.setup(spec, tank)
	car.surface_condition = "wet" if _wet else "dry"
	car.position = Vector3(0.0, 1.0, 0.0)
	add_child(car)
	vehicle = car


func _physics_process(_delta: float) -> void:
	if vehicle == null or not manual_control:
		return
	vehicle.throttle = Input.get_axis("ui_down", "ui_up")
	vehicle.steer = Input.get_axis("ui_left", "ui_right")
	vehicle.brake = 1.0 if Input.is_key_pressed(KEY_SPACE) else 0.0


func _process(_delta: float) -> void:
	if vehicle == null:
		return
	var target := vehicle.global_position
	var desired := target + vehicle.global_transform.basis.z * 9.0 + Vector3(0.0, 4.0, 0.0)
	_camera.global_position = _camera.global_position.lerp(desired, 0.1)
	_camera.look_at(target + Vector3(0.0, 1.0, 0.0))
	var tank := vehicle.tank
	_hud.text = "%s | %.0f km/j | BBM %.1f/%.1f L (jangkauan %.0f km) | jalan %s\n1-6 kelas | B basah/kering | R ulang | panah + Spasi kendali" % [
		_class_id, vehicle.linear_velocity.length() * 3.6, tank.level_l, tank.capacity_l,
		tank.range_km(), "basah" if _wet else "kering",
	]


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).keycode
	if key >= KEY_1 and key <= KEY_6:
		_spawn_vehicle(CLASS_IDS[key - KEY_1])
	elif key == KEY_R:
		_spawn_vehicle(_class_id)
	elif key == KEY_B:
		_wet = not _wet
		if vehicle != null:
			vehicle.surface_condition = "wet" if _wet else "dry"
