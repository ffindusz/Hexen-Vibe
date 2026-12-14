extends SceneTree
## Renders the pause menu to a PNG: godot --path . -s tools/shot_menu.gd -- <out.png>

func _initialize() -> void:
	Game.save_path = "user://shot_save.cfg"  # leave the real save alone
	root.add_child(load("res://scenes/main.tscn").instantiate())
	_run.call_deferred()


func _run() -> void:
	for i in 30:
		await process_frame
	Game.inst.pause_menu.open()
	for i in 10:
		await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
