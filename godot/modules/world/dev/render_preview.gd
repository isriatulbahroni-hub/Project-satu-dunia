extends SceneTree
## Alat pengembangan: merender bangunan dari data peta ke berkas PNG (butuh tampilan,
## mis. xvfb + llvmpipe). Bukan bagian game.
##
## xvfb-run -a godot --path godot --rendering-driver opengl3 \
##   --script res://modules/world/dev/render_preview.gd -- \
##   --x 0 --z 0 --h 30 --dist 60 --yaw 30 --pitch -25 --night 0 --out /tmp/a.png
##
## --x --z: titik yang dilihat; --dist: jarak kamera; --h: tinggi titik pandang;
## --yaw/--pitch: derajat; --night: 0..1; --sun: tinggi matahari (derajat); --data: berkas JSON.

func _initialize() -> void:
	call_deferred("_run")


func _arg(name: String, fallback: String) -> String:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--" + name:
			return args[i + 1]
	return fallback


func _run() -> void:
	var x := float(_arg("x", "0"))
	var z := float(_arg("z", "0"))
	var h := float(_arg("h", "8"))
	var dist := float(_arg("dist", "60"))
	var yaw := deg_to_rad(float(_arg("yaw", "30")))
	var pitch := deg_to_rad(float(_arg("pitch", "-25")))
	var night := float(_arg("night", "0"))
	var sun_elev := float(_arg("sun", "45"))
	var out := _arg("out", "/tmp/preview.png")
	var data_path := _arg("data", "res://data/central_jakarta_map.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(data_path))

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#6f9bc7").lerp(Color("#0a1020"), night)
	sky_mat.sky_horizon_color = Color("#c9d6dd").lerp(Color("#1c2438"), night)
	sky_mat.ground_horizon_color = Color("#c9d6dd").lerp(Color("#1c2438"), night)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = lerpf(0.55, 0.3, night)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-sun_elev), deg_to_rad(40.0), 0.0)
	sun.light_energy = lerpf(0.85, 0.08, night)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 300.0
	root.add_child(sun)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000, 3000)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#4a4a45")
	ground.material_override = gm
	root.add_child(ground)

	var layer := BuildingLayer.new()
	root.add_child(layer)
	var target := Vector3(x, h, z)
	var offset := Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch)) * dist
	var cam_pos := target + offset
	layer.focus_override = cam_pos
	var started := Time.get_ticks_msec()
	layer.build(data["buildings"], true)
	var build_ms := Time.get_ticks_msec() - started
	layer.set_night_amount(night)
	print("bangunan=%d sel=%d tri_detail=%d tri_jauh=%d jendela=%d atap_miring=%d unit_atap=%d bertingkat=%d kubah=%d bangun_ms=%d" % [
		layer.building_count, layer.cell_count(), layer.detail_triangles, layer.simple_triangles,
		layer.window_cells, layer.pitched_roofs, layer.rooftop_units, layer.stepped, layer.domes, build_ms])

	var cam := Camera3D.new()
	cam.fov = 65.0
	cam.far = 3000.0
	root.add_child(cam)
	cam.global_position = cam_pos
	cam.look_at(target, Vector3.UP)
	cam.current = true
	for i in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	image.save_png(out)
	print("tersimpan: ", out, " ", image.get_size())
	quit()
