extends SceneTree
## Alat pengembangan: menjalankan scene utama beberapa detik lalu menyimpan tangkapan layar.
func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	call_deferred("_shot")

func _shot() -> void:
	var out := "/tmp/main.png"
	for i in OS.get_cmdline_user_args().size():
		out = OS.get_cmdline_user_args()[i]
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 9000:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out)
	print("tersimpan ", out)
	quit()
