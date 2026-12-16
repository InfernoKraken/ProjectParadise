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
	var female_choice := game.player_selection_panel.find_child("PlayerChoice4", true, false)
	assert(female_choice.get_node("Preview/OutfitPreview").texture != null)
	var male_choice := game.player_selection_panel.find_child("PlayerChoice0", true, false)
	assert(not male_choice.get_node("Preview").has_node("OutfitPreview"))
	if DisplayServer.get_name() != "headless":
		game.player_selection_panel.show()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/outfit_wiring/selection.png")
	game._on_player_choice_selected(4)
	assert(game.equipped_outfit == game.DEFAULT_FEMALE_OUTFIT)
	assert(game.player_outfit_visual.visible)
	assert(not game.outfit_button.disabled)
	game._update_player_animation(Vector2(1, -1), 0.17)
	assert(game.player_animation == "walk_up_right" and game.player_frame_index == 1)
	assert(game.player_outfit_visual.texture == game.equipped_outfit.frame("walk_up_right", 1))
	var save_path := "res://artifacts/outfit_wiring/test_save.json"
	assert(game._write_save(save_path, false, ""))
	game._toggle_default_outfit()
	assert(not game.player_outfit_visual.visible)
	assert(game._restore_save(save_path))
	assert(game.equipped_outfit == game.DEFAULT_FEMALE_OUTFIT)
	game._toggle_default_outfit()
	assert(game._write_save(save_path, false, ""))
	game._toggle_default_outfit()
	assert(game._restore_save(save_path))
	assert(game.equipped_outfit == null)
	DirAccess.remove_absolute(save_path)
	game._toggle_default_outfit()
	game._update_player_animation(Vector2(1, -1), 0.0)
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/outfit_wiring/runtime.png")
		game._toggle_bag_menu()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/outfit_wiring/bag.png")
	game.queue_free()
	await process_frame
	print("OUTFIT_SCENE_INTEGRATION_PASSED")
	quit()
