class_name RaycastVehicle
extends RigidBody3D
## Fisika kendaraan berbasis raycast. Ditulis dari awal; tidak ada kode pihak ketiga yang disalin
## (lihat THIRD_PARTY.md). Penyetelan angka BELUM dinilai secara visual; gunakan scene
## modules/vehicles/dev/test_drive.tscn untuk mencobanya.
##
## Pemasangan: tambahkan anak RayCast3D untuk tiap roda ke grup "vehicle_wheels".
## Roda depan diberi meta "steer" = true, roda penggerak diberi meta "drive" = true.
## Depan kendaraan mengarah ke -Z (konvensi Godot).

@export var spec_id: String = "mobil_penumpang"
@export var suspension_rest_m: float = 0.5
@export var sag_m: float = 0.1  # penurunan pegas saat diam; menentukan kekakuan per kelas
@export var max_steer_rad: float = 0.5
@export var lateral_rate: float = 8.0  # seberapa cepat gelincir samping diredam (1/detik)

var spec: Dictionary = {}
var tank: FuelTank
var surface_condition: String = "dry"  # diisi modul cuaca (sementara stub)
var throttle: float = 0.0   # -1..1
var steer: float = 0.0      # -1..1 (positif = kanan)
var brake: float = 0.0      # 0..1
var spring_n_per_m: float = 30000.0
var damper_n_s_per_m: float = 3000.0

var _wheels: Array[RayCast3D] = []
var _last_position: Vector3 = Vector3.ZERO


func setup(p_spec: Dictionary, p_tank: FuelTank) -> void:
	spec = p_spec
	tank = p_tank
	mass = float(spec.get("mass_kg", 1000.0))
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.4, 0.0)
	linear_damp = 0.15
	angular_damp = 2.0
	_collect_wheels()
	_tune_suspension()


func _ready() -> void:
	_last_position = global_position
	_collect_wheels()
	_tune_suspension()


func _collect_wheels() -> void:
	_wheels.clear()
	for child in get_children():
		if child is RayCast3D and child.is_in_group("vehicle_wheels"):
			var ray := child as RayCast3D
			ray.target_position = Vector3(0.0, -(suspension_rest_m + 0.05), 0.0)
			ray.enabled = true
			_wheels.append(ray)


## Kekakuan dan redaman mengikuti massa agar bus dan motor sama-sama tidak amblas atau memantul.
func _tune_suspension() -> void:
	var n := maxi(_wheels.size(), 1)
	var wheel_mass := mass / float(n)
	spring_n_per_m = wheel_mass * 9.81 / maxf(sag_m, 0.01)
	damper_n_s_per_m = 2.0 * sqrt(spring_n_per_m * wheel_mass) * 0.4


func _physics_process(delta: float) -> void:
	if spec.is_empty() or tank == null or _wheels.is_empty():
		return
	var grip := VehicleCatalog.grip_for(spec, surface_condition)
	var top_ms := float(spec["max_speed_kmh"]) / 3.6
	var forward_speed := linear_velocity.dot(-global_transform.basis.z)
	var drive_wheels := 0
	for ray in _wheels:
		if ray.get_meta("drive", false):
			drive_wheels += 1
	var total_drive := 0.0
	if not tank.is_empty() and drive_wheels > 0:
		var ratio := clampf(absf(forward_speed) / top_ms, 0.0, 1.0)
		total_drive = throttle * float(spec["engine_power_kw"]) * 1000.0 / maxf(top_ms * 0.3, 1.0) * (1.0 - ratio)
	var per_wheel_drive := total_drive / maxf(float(drive_wheels), 1.0)
	var steer_angle := steer * max_steer_rad / (1.0 + absf(forward_speed) * 0.05)
	for ray in _wheels:
		ray.force_raycast_update()
		if ray.is_colliding():
			_apply_wheel(ray, grip, per_wheel_drive, steer_angle, delta)
	tank.consume_distance(_last_position.distance_to(global_position))
	_last_position = global_position


func _apply_wheel(ray: RayCast3D, grip: float, drive_force: float, steer_angle: float, delta: float) -> void:
	var contact := ray.get_collision_point()
	var compression := suspension_rest_m - ray.global_position.distance_to(contact)
	if compression <= 0.0:
		return
	var up := global_transform.basis.y
	var offset := contact - global_position
	var point_velocity := linear_velocity + angular_velocity.cross(offset)
	var spring := compression * spring_n_per_m - point_velocity.dot(up) * damper_n_s_per_m
	apply_force(up * maxf(spring, 0.0), offset)

	# Gaya mendatar diterapkan setinggi pusat massa agar kendaraan tidak mudah terguling.
	var com_global := global_transform.basis * center_of_mass
	var flat_point := Vector3(offset.x, com_global.y, offset.z)
	var forward := -global_transform.basis.z
	if ray.get_meta("steer", false):
		forward = forward.rotated(up, -steer_angle)
	var side := forward.cross(up)
	var wheel_mass := mass / float(maxi(_wheels.size(), 1))

	if ray.get_meta("drive", false):
		apply_force(forward * drive_force, flat_point)

	if brake > 0.0:
		var forward_vel := point_velocity.dot(forward)
		var wanted := brake * 8.0 * wheel_mass * grip
		var stop_limit := absf(forward_vel) * wheel_mass / maxf(delta, 0.0001)
		apply_force(-forward * signf(forward_vel) * minf(wanted, stop_limit), flat_point)

	apply_force(-side * point_velocity.dot(side) * wheel_mass * lateral_rate * grip, flat_point)
