class_name RaycastVehicle
extends RigidBody3D
## Fisika kendaraan berbasis raycast. BELUM DIJALANKAN (sesi penulis tidak bisa menjalankan Godot).
## Ditulis dari awal; tidak ada kode pihak ketiga yang disalin (lihat THIRD_PARTY.md).
##
## Pemasangan: tambahkan anak RayCast3D untuk tiap roda ke grup "vehicle_wheels".
## Roda depan diberi meta "steer" = true, roda penggerak diberi meta "drive" = true.

@export var spec_id: String = "mobil_penumpang"
@export var suspension_rest_m: float = 0.5
@export var spring_n_per_m: float = 30000.0
@export var damper_n_s_per_m: float = 3000.0
@export var max_steer_rad: float = 0.5

var spec: Dictionary = {}
var tank: FuelTank
var surface_condition: String = "dry"  # diisi modul cuaca (sementara stub)
var throttle: float = 0.0   # -1..1
var steer: float = 0.0      # -1..1
var brake: float = 0.0      # 0..1


func setup(p_spec: Dictionary, p_tank: FuelTank) -> void:
	spec = p_spec
	tank = p_tank
	mass = float(spec.get("mass_kg", 1000.0))


func _physics_process(delta: float) -> void:
	if spec.is_empty() or tank == null:
		return
	var grip := VehicleCatalog.grip_for(spec, surface_condition)
	var wheels := get_tree().get_nodes_in_group("vehicle_wheels")
	var drive_force := 0.0
	if not tank.is_empty():
		var top_ms := float(spec["max_speed_kmh"]) / 3.6
		var speed_ratio := clampf(linear_velocity.length() / top_ms, 0.0, 1.0)
		drive_force = throttle * float(spec["engine_power_kw"]) * 1000.0 / maxf(top_ms * 0.3, 1.0) * (1.0 - speed_ratio)
	for wheel in wheels:
		if not (wheel is RayCast3D) or not is_ancestor_of(wheel):
			continue
		var ray := wheel as RayCast3D
		if not ray.is_colliding():
			continue
		_apply_wheel(ray, grip, drive_force, delta)
	var before := global_position
	await get_tree().physics_frame
	tank.consume_distance(before.distance_to(global_position))


func _apply_wheel(ray: RayCast3D, grip: float, drive_force: float, _delta: float) -> void:
	var origin := ray.global_position
	var contact := ray.get_collision_point()
	var compression := suspension_rest_m - origin.distance_to(contact)
	if compression <= 0.0:
		return
	var up := ray.global_transform.basis.y
	var point_velocity := linear_velocity + angular_velocity.cross(contact - global_position)
	var spring := compression * spring_n_per_m - point_velocity.dot(up) * damper_n_s_per_m
	apply_force(up * maxf(spring, 0.0), contact - global_position)
	var forward := -ray.global_transform.basis.z
	if ray.get_meta("steer", false):
		forward = forward.rotated(up, -steer * max_steer_rad)
	var side := forward.cross(up)
	if ray.get_meta("drive", false):
		apply_force(forward * drive_force, contact - global_position)
	if brake > 0.0:
		apply_force(-point_velocity.project(forward).normalized() * brake * mass * 8.0 * grip, contact - global_position)
	apply_force(-point_velocity.project(side) * mass * 2.0 * grip, contact - global_position)
