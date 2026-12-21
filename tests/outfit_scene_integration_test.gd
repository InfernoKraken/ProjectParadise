extends SceneTree

# Exercise the real world/UI without touching the player's autosave.
class OutfitTestGame extends "res://world/main.gd":
	func _auto_save() -> bool:
		return true

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://artifacts/outfit_wiring")
	call_deferred("_run")

func _run() -> void:
	var game := OutfitTestGame.new()
	var world := Node3D.new()
	world.name = "World"
	game.add_child(world)
	var battle := preload("res://battle/battle.tscn").instantiate()
	battle.name = "Battle"
	game.add_child(battle)
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	if game.startup_panel != null:
		game.startup_panel.hide()
	# Every appearance preview uses the default for its own body template.
	for index in game.PLAYER_CHOICES.size():
		var choice: Dictionary = game.PLAYER_CHOICES[index]
		var button = game.player_selection_panel.find_child("PlayerChoice%d" % index, true, false)
		var expected: OutfitData = game._default_outfit_for_body_type(String(choice.gender))
		assert(button.get_node("Preview/OutfitPreview").texture == expected.frame("idle_down", 0))
	if DisplayServer.get_name() != "headless":
		game.player_selection_panel.show()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/outfit_wiring/selection.png")
	await _check_body(game, 0, "Male")
	await _check_platforms(game, "Male")
	await _check_body(game, 4, "Female")
	await _check_platforms(game, "Female")
	game.queue_free()
	await process_frame
	print("OUTFIT_SCENE_INTEGRATION_PASSED")
	quit()

func _check_platforms(game, body_type: String) -> void:
	# Discover platform passes from map data: every new elevation object using
	# this renderer automatically participates in the regression check.
	for entry: Dictionary in game.object_sort_entries:
		if not entry.has("platform_layers"): continue
		var polygon: PackedVector2Array = entry.get("actor_render_polygon", entry.get("navigation_polygon", PackedVector2Array()))
		assert(polygon.size() >= 3)
		var triangles := Geometry2D.triangulate_polygon(polygon)
		assert(triangles.size() >= 3)
		var feet := (polygon[triangles[0]] + polygon[triangles[1]] + polygon[triangles[2]]) / 3.0
		var layer: int = game._sort_entry_layer(entry, entry.placement)
		var location := "city" if layer == 8 else "rainforest"
		for region: Dictionary in game.authored_visual_regions:
			if int(region.layer) == layer: location = "authored:" + String(region.id)
		game._set_route_location(location, Vector3(feet.x, game.PLAYER_GROUND_HEIGHT, feet.y), "PLATFORM TEST", "")
		game.camera.position = game.player.position + Vector3(0,18,18)
		game.camera.size = 8
		game._update_player_animation(Vector2.LEFT, 0.17)
		game._update_sort_canvas()
		await process_frame
		game._update_sort_canvas()
		var source: Sprite2D = game.player_sort_root.get_node("Visual")
		var proxy: Sprite2D = entry.platform_layers.actor
		assert(not source.visible and proxy.visible, "Player must use the platform pass")
		var outfit := proxy.get_node("Outfit") as Sprite2D
		assert(outfit.is_visible_in_tree() and outfit.texture == game.player_outfit_visual.texture)
		assert(proxy.material == source.material)
		assert(outfit.transform == game.player_outfit_visual.transform)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://artifacts/outfit_wiring/platform_%s_%s.png" % [body_type.to_lower(), String(entry.name).validate_filename()])
		game.player.position.x += 20
		game.camera.position.x = game.player.position.x
		game._update_sort_canvas()
		assert(source.visible and not proxy.is_visible_in_tree())

func _check_body(game, choice: int, body_type: String) -> void:
	game._on_player_choice_selected(choice)
	var expected: OutfitData = game._default_outfit_for_body_type(body_type)
	var other_choice := 4 if body_type == "Male" else 0
	var other_type := "Female" if body_type == "Male" else "Male"
	assert(game.equipped_outfit == expected)
	assert(game.player_outfit_visual.visible and not game.outfit_button.disabled)
	assert(not game.equip_player_outfit(game._default_outfit_for_body_type(other_type)))
	assert(game.equipped_outfit == expected)
	# Drive the controller's timer through every walking pose in all 8 directions.
	for direction in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.ONE, Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		for index in 5:
			var delta: float = 0.0 if index == 0 else PlayerSpriteFrames.WALK_FRAME_DURATIONS[index - 1] + 0.00001
			game._update_player_animation(direction, delta)
			assert(game.player_frame_index == index)
			assert(game.player_outfit_visual.texture == expected.frame(game.player_animation, index))
			var frame := game.player_outfit_visual.texture as AtlasTexture
			assert(frame.atlas == (expected.diagonal_atlas if PlayerSpriteFrames.is_diagonal(game.player_animation) else expected.atlas))
	var save_path := "res://artifacts/outfit_wiring/test_save_%s.json" % body_type
	assert(game._write_save(save_path, false, ""))
	# Restore across a body-template change, including the catalog's equipped ID.
	game._on_player_choice_selected(other_choice)
	assert(game._restore_save(save_path))
	assert(game.player_gender == body_type and game.equipped_outfit == expected)
	game.outfit_button.pressed.emit()
	assert(not game.player_outfit_visual.visible and game.equipped_outfit == null)
	assert(game._write_save(save_path, false, ""))
	game.outfit_button.pressed.emit()
	assert(game.equipped_outfit == expected)
	assert(game._restore_save(save_path))
	assert(game.equipped_outfit == null)
	DirAccess.remove_absolute(save_path)
	game.outfit_button.pressed.emit()
	game._update_player_animation(Vector2(1, -1), 0.0)
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/outfit_wiring/runtime_%s.png" % body_type.to_lower())
		game._toggle_bag_menu()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/outfit_wiring/bag_%s.png" % body_type.to_lower())
		game._toggle_bag_menu()
