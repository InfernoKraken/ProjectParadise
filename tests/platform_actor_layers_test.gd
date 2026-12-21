extends SceneTree

const Layers := preload("res://world/platform_art_layers.gd")
const Game := preload("res://world/main.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var stage := Node2D.new()
	root.add_child(stage)
	var platform := Node2D.new()
	stage.add_child(platform)
	var floor_art := Sprite2D.new()
	floor_art.name = "Visual"
	platform.add_child(floor_art)
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var floor_texture := ImageTexture.create_from_image(image)
	floor_art.texture = floor_texture
	var entry := {"sort_root":platform, "texture":floor_texture, "foreground_masks":[]}
	entry.platform_layers = Layers.build(platform, floor_texture, [])
	var proxy: Sprite2D = entry.platform_layers.actor
	var game := Game.new()
	game.player = CharacterBody3D.new()
	game.player_sprite = Sprite3D.new()
	game.player.add_child(game.player_sprite)
	game.player_sort_root = Node2D.new()
	stage.add_child(game.player_sort_root)
	game.player_sort_root.position = Vector2(300, 300)
	var body := Sprite2D.new()
	body.name = "Visual"
	body.scale = Vector2(0.6, 0.6)
	game.player_sort_root.add_child(body)
	game.player_outfit_visual = Sprite2D.new()
	game.player_outfit_visual.name = "Outfit"
	body.add_child(game.player_outfit_visual)
	for gender in ["Male", "Female"]:
		game.player_gender = gender
		game.player_atlas = PlayerSpriteFrames.create_texture(gender, "medium")
		game._apply_player_appearance()
		assert(game.equip_player_outfit(game._default_outfit_for_body_type(gender)))
		for rows in [PlayerSpriteFrames.CARDINAL_ROWS, PlayerSpriteFrames.DIAGONAL_ROWS]:
			for direction in rows:
				game.player_animation = "walk_" + direction
				for pose in 5:
					game.player_frame_index = pose
					body.visible = true
					body.texture = game._player_animation_frames(game.player_animation)[pose]
					game.player_sprite.texture = body.texture
					game._sync_player_outfit()
					Layers.update(entry, body, true)
					var outfit := proxy.get_node("Outfit") as Sprite2D
					assert(outfit.texture == game.player_outfit_visual.texture)
					assert(outfit.visible and outfit.transform == game.player_outfit_visual.transform)
					assert(proxy.material == body.material)
					assert(proxy.global_transform.is_equal_approx(body.global_transform))
		# Compare actual rendering before and after handing the complete actor to
		# the platform pass. This checks masks/attachment transforms, not just loads.
		if DisplayServer.get_name() != "headless":
			proxy.hide()
			await RenderingServer.frame_post_draw
			var original := root.get_texture().get_image()
			Layers.update(entry, body, true)
			body.hide()
			await RenderingServer.frame_post_draw
			var projected := root.get_texture().get_image()
			assert(original.get_data() == projected.get_data(), "Platform changed actor pixels")
			projected.save_png("res://.godot/platform_actor_%s.png" % gender.to_lower())
		body.show()
	# New nested attachments, visibility changes, removal, and actor replacement
	# all propagate without platform-specific knowledge of outfits.
	var accessory := Node2D.new()
	accessory.name = "Accessory"
	body.add_child(accessory)
	var detail := Sprite2D.new()
	detail.texture = floor_texture
	detail.position = Vector2(4, -6)
	accessory.add_child(detail)
	Layers.update(entry, body, true)
	var identity := proxy.get_node("Outfit").get_instance_id()
	Layers.update(entry, body, true)
	assert(proxy.get_node("Outfit").get_instance_id() == identity)
	accessory.hide()
	detail.position.x = 17
	Layers.update(entry, body, true)
	assert(not proxy.get_node("Accessory").visible)
	assert(proxy.get_node("Accessory").get_child(0).position == detail.position)
	accessory.free()
	game.equip_player_outfit(null)
	Layers.update(entry, body, true)
	assert(not proxy.has_node("Accessory") and not proxy.get_node("Outfit").visible)
	var other_actor := Sprite2D.new()
	stage.add_child(other_actor)
	other_actor.texture = floor_texture
	Layers.update(entry, other_actor, true)
	assert(proxy.get_child_count() == 0 and proxy.texture == floor_texture)
	Layers.update(entry, body, false)
	assert(not proxy.visible)
	game.player.free()
	game.free()
	stage.queue_free()
	await process_frame
	print("PLATFORM_ACTOR_LAYERS_PASSED: 80 poses, complete rendered actor, dynamic attachments, reuse, replacement and exit")
	quit()
