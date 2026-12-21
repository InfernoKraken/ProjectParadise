extends SceneTree

class ValidationGame extends "res://world/main.gd":
	func _auto_save() -> bool:
		return true

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = load("res://world/main.tscn").instantiate()
	game.set_script(ValidationGame)
	root.add_child(game)
	await process_frame
	var files := OS.get_cmdline_user_args()
	if files.is_empty(): files = PackedStringArray(["jalovea_city_house_standard.json", "jalovea_city_house_standard.json#house_3", "jalovea_city.json", "challenger_1_interior_jalovea_city.json"])
	for filename in files:
		game._start_map_test(filename)
		game.set_physics_process(false)
		game.camera.position = game.player.position + Vector3(0, 7, 7)
		await physics_frame
		await physics_frame
		var start: Vector3 = game.camera.position
		var roots_checked := 0
		for index in 60:
			game.camera.position = start + Vector3(sin(index * 0.23), 0, sin(index * 0.17) * 2)
			game._update_sort_canvas()
			for entries in [game.tree_sort_entries, game.object_sort_entries, game.overlay_sort_entries, game.background_object_sort_entries, game.bridge_sort_entries]:
				for entry in entries:
					var sort_root: Node2D = entry.sort_root
					if not sort_root.visible: continue
					assert(entry.get("projection_sort_world") is Vector3, "Visible cached art is missing its world sort anchor")
					assert(sort_root.position == game.camera.unproject_position(entry.projection_sort_world), "Cached root drifted from current camera projection")
					roots_checked += 1
			if filename.begins_with("jalovea_city_house_standard.json"):
				var npc = game.runtime_npcs[filename][6]
				var npc_entry: Dictionary = game.npc_sort_entries.filter(func(entry): return entry.node == npc)[0]
				var couch: Dictionary = game.object_sort_entries.filter(func(entry): return entry.texture.resource_path == "res://assets/overworld/indoor_couch_double.png" and int(entry.get("visual_layer", -1)) == game._active_visual_layer())[0]
				if npc_entry.sort_root.position.y != couch.sort_root.position.y:
					print("LIVE_TIE_FAILURE npc=", npc.global_position, " couch=", couch.placement, " npc_screen=", npc_entry.sort_root.position, " couch_screen=", couch.sort_root.position)
					quit(1)
					return
		print("SORT_SCENE_PASSED ", filename, " visible_root_checks=", roots_checked)
	game.queue_free()
	await process_frame
	print("HOUSE_SORT_RUNTIME_VALIDATION_PASSED")
	quit()



