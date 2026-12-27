extends SceneTree

func _initialize() -> void:
	var outfit = preload("res://world/outfit_data.gd").new()
	outfit.outfit_id = "test_outfit"
	var image := Image.create(416, 336, false, Image.FORMAT_RGBA8)
	outfit.atlas = ImageTexture.create_from_image(image)
	outfit.frame_regions = {"walk_down_right": [Rect2(0, 0, 208, 336), Rect2(208, 0, 208, 336)]}
	var mask := ImageTexture.create_from_image(Image.create(208, 336, false, Image.FORMAT_RGBA8))
	outfit.visibility_masks = {"walk_down_right": [null, mask]}
	var game = preload("res://world/main.gd").new()
	game.player_sprite = Sprite3D.new()
	game.player_sprite.texture = outfit.frame("walk_down_right", 0)
	game.player_sort_root = Node2D.new()
	var base := Sprite2D.new()
	base.name = "Visual"
	game.player_sort_root.add_child(base)
	game.player_outfit_visual = Sprite2D.new()
	base.add_child(game.player_outfit_visual)
	game.player_animation = "walk_down_right"
	game.player_frame_index = 1
	assert(game.equip_player_outfit(outfit))
	var frame: Texture2D = game.player_outfit_visual.texture
	assert(frame.region == Rect2(208, 0, 208, 336))
	assert(base.material.get_shader_parameter("occlusion_mask") == mask)
	game._sync_player_outfit()
	assert(game.player_outfit_visual.texture == frame)
	game.player_frame_index = 0
	game._sync_player_outfit()
	assert(base.material == null)
	game.player_animation = "walk_up_left"
	game._sync_player_outfit()
	assert(not game.player_outfit_visual.visible)
	assert(game.player_outfit_visual.texture == null)
	outfit.body_type = "Female"
	assert(not game.equip_player_outfit(outfit))
	assert(game.equip_player_outfit(null))
	# The supplied sheets must share the base's exact crop, padding and pose index.
	for supplied in [preload("res://data/outfits/default_female.tres"), preload("res://data/outfits/default_male.tres"), preload("res://data/outfits/traditional_female.tres"), preload("res://data/outfits/traditional_male.tres")]:
		assert(preload("res://world/outfit_catalog.gd").find(supplied.outfit_id) == supplied)
		supplied.prepare_frames()
		for rows in [PlayerSpriteFrames.CARDINAL_ROWS, PlayerSpriteFrames.DIAGONAL_ROWS]:
			for direction in rows:
				for action in ["idle_", "walk_"]:
					var animation: String = action + direction
					var source: Texture2D = supplied.diagonal_atlas if PlayerSpriteFrames.is_diagonal(animation) else supplied.atlas
					var base_frames := PlayerSpriteFrames.frames(supplied.body_type, animation, source)
					for index in base_frames.size():
						var clothing := supplied.frame(animation, index) as AtlasTexture
						assert(clothing != null and clothing.atlas == source)
						assert(clothing.region == base_frames[index].region)
						assert(clothing.margin == base_frames[index].margin)
						assert(clothing.get_size() == Vector2(208, 336))
						assert(clothing == supplied.frame(animation, index))
		game.player_gender = "Male" if supplied.body_type == "Female" else "Female"
		assert(not game.equip_player_outfit(supplied))
		game.player_gender = supplied.body_type
		game.player_atlas = PlayerSpriteFrames.create_texture(supplied.body_type, "medium")
		game.player_animation = "walk_down_right"
		game.player_frame_index = 1
		game.player_animation_time = 0.03
		assert(game.equip_player_outfit(supplied))
		assert(game.player_frame_index == 1 and game.player_animation_time == 0.03)
		game._update_player_animation(Vector2.ONE, 0.0)
		assert(game.player_outfit_visual.texture == supplied.frame("walk_down_right", 1))
		game._update_player_animation(Vector2.UP, 0.0)
		assert(game.player_outfit_visual.texture == supplied.frame("walk_up", 0))
		game.swimming = true
		game._sync_player_outfit()
		assert(not game.player_outfit_visual.visible)
		game.swimming = false
		game._sync_player_outfit()
		assert(game.player_outfit_visual.visible)
		game._toggle_player_outfit(supplied)
		assert(game.equipped_outfit == null)
		game._toggle_player_outfit(supplied)
		assert(game.equipped_outfit == supplied)
	game.player_sprite.free()
	game.player_sort_root.free()
	game.free()
	print("OUTFIT_PLUMBING_PASSED")
	quit()
