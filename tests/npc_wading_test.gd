extends SceneTree

const WaterDepth := preload("res://world/water_depth.gd")
const Shoreline := preload("res://world/canonical_shoreline.gd")
const WallClip := preload("res://tools/map_editor/core/wall_water_clip.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var grid := {}
	for x in range(-2, 3):
		grid[Vector2i(x, 0)] = "sand"
		for z in range(1, 8):
			grid[Vector2i(x, z)] = "water"
	var shore := Shoreline.new({"_terrain_grid": grid}, WallClip)
	var depth := WaterDepth.new(shore, 4.0, null)
	assert(depth.depth_at(Vector2.ZERO) == WaterDepth.DRY)
	assert(is_equal_approx(depth.depth_at(Vector2(0, 1)), 0.125))
	assert(is_equal_approx(depth.depth_at(Vector2(0, 3)), 0.625))
	assert(depth.depth_at(Vector2(0, 6)) == WaterDepth.DEEP)
	assert(WaterDepth.new(shore, 0.0, null).depth_at(Vector2(0, 1)) == WaterDepth.DEEP)
	var cages := [
		{"bounds": [-1, 0, 2, 7], "water_depth": "shallow"},
		{"bounds": [-1, 2, 2, 1], "water_depth": "deep"},
	]
	var overridden := WaterDepth.new(shore, 4.0, null, cages)
	assert(overridden.depth_at(Vector2.ZERO) == WaterDepth.DRY)
	assert(overridden.depth_at(Vector2(0, 2)) == WaterDepth.DEEP)
	assert(WaterDepth.is_shallow(overridden.depth_at(Vector2(0, 6))))
	assert(WaterDepth.is_shallow(overridden.depth_at(Vector2(0, 3))))
	var boundary := {"points": [[-2, 0], [0, 0], [0, 4], [2, 4], [2, 7], [-2, 7]], "water_depth": "shallow"}
	var concave := WaterDepth.new(shore, 4.0, null, [boundary])
	assert(concave.depth_at(Vector2(-1, 0)) == WaterDepth.DRY)
	assert(WaterDepth.is_shallow(concave.depth_at(Vector2(-1, 2))))
	assert(WaterDepth.is_shallow(concave.depth_at(Vector2(1, 6))))
	assert(concave.depth_at(Vector2(1, 2)) == WaterDepth.DEEP)
	var deep_only := boundary.duplicate()
	deep_only.water_depth = "deep"
	var with_deep_override := WaterDepth.new(shore, 4.0, null, [deep_only])
	assert(WaterDepth.is_shallow(with_deep_override.depth_at(Vector2(1, 2))))
	var with_both := WaterDepth.new(shore, 4.0, null, [boundary, {"bounds": [-2, 1, 2, 2], "water_depth": "deep"}])
	assert(with_both.depth_at(Vector2(-1, 2)) == WaterDepth.DEEP)
	_check_movement(grid, cages)
	_check_jalovea_swimmers()

	if DisplayServer.get_name() != "headless":
		await _check_rendered_sprites()
	print("NPC_WADING_PASSED")
	quit()

func _check_movement(grid: Dictionary, cages: Array) -> void:
	var game = load("res://world/main.gd").new()
	var origin := Vector3(20, 0, 20)
	var map := {"_terrain_grid": grid, "origin": [20, 0, 20], "coastline_cages": cages}
	game.map_data = {"authored_maps": {"test": map}}
	game.active_authored_map_id = "test"
	game.world = Node3D.new()
	root.add_child(game.world)
	game.player = CharacterBody3D.new()
	game.world.add_child(game.player)
	game.hint_label = Label.new()
	var depth: WaterDepth = game._water_depth_for_map(map, origin)
	var npc := Area3D.new()
	game.world.add_child(npc)
	npc.add_child(game._npc_foot_body())
	npc.set_meta("water_depth_map", depth)
	npc.set_meta("map_origin", origin)
	npc.position = origin + Vector3(0.9, 0, 1.8)
	game.player.position = origin + Vector3(0, 0.65, 1.8)
	assert(game.water_depth_at(origin + Vector3(0, 10, 2)) == WaterDepth.DEEP)
	assert(game._terrain_constrained_velocity(Vector3.BACK, 0.5) == Vector3.ZERO)
	assert(game._terrain_constrained_velocity(Vector3.FORWARD, 0.25) == Vector3.FORWARD * 0.5)
	game.player.position = origin + Vector3(0, 0.65, 0)
	assert(game._terrain_constrained_velocity(Vector3.RIGHT, 0.25) == Vector3.RIGHT)
	game.player.position = origin + Vector3(0, 0.65, 1.8)
	assert(game._npc_motion_fraction(npc, Vector3.BACK * 0.3) < 1.0)
	assert(game._npc_motion_fraction(npc, Vector3.FORWARD * 0.3) == 1.0)
	var movement := preload("res://world/npc_movement.gd")
	var state := movement.new(npc.position, {"preset": "left_right", "range": [2.0, 0.0]}, 0)
	state.target = npc.position + Vector3.LEFT
	npc.set_meta("visual_layer", game._active_visual_layer())
	game.runtime_npcs["test"] = {1: npc}
	game.npc_movement_states[npc.get_instance_id()] = state
	game.adventure_started = true
	var previous := npc.position
	game._update_placed_npcs(0.1)
	assert(npc.position.is_equal_approx(previous + Vector3.LEFT * movement.SPEED * 0.05))
	game.adventure_started = false
	var outfit := preload("res://data/outfits/default_female.tres")
	var art := Sprite2D.new()
	art.name = "Visual"
	art.texture = PlayerSpriteFrames.frames("Female", "walk_left", PlayerSpriteFrames.create_texture("Female", "medium"))[1]
	game.player_sort_root = Node2D.new()
	game.player_sort_root.add_child(art)
	game.player_outfit_visual = Sprite2D.new()
	game.player_outfit_visual.texture = outfit.frame("walk_left", 1)
	art.add_child(game.player_outfit_visual)
	game._update_player_wading()
	assert(art.get_meta("wading") == Vector2(WaterDepth.OVERRIDE_SHALLOW_DEPTH, 336))
	assert(game.player_outfit_visual.get_meta("wading") == art.get_meta("wading"))
	var target: Variant = game._swimgear_destination("down")
	assert(target is Vector3 and game.water_depth_at(target) == WaterDepth.DEEP)
	assert(game._swimgear_destination("up") == null)
	game.player.position = origin + Vector3(0, 0.65, 2.8)
	game.swimming = true
	assert(game._swim_constrained_velocity(Vector3.BACK, 0.25) == Vector3.ZERO)
	assert(not game.swimming and WaterDepth.is_shallow(game.water_depth_at(game.player.position)))
	game.player_sort_root.free()
	game.hint_label.free()
	game.world.free()
	game.free()

func _check_jalovea_swimmers() -> void:
	var loader := preload("res://world/map_data_loader.gd")
	var terrain := preload("res://world/terrain_transition_resolver.gd")
	var region: Dictionary = loader._load_json_object("res://data/maps/jalovea_city.json")
	region["_terrain_grid"] = terrain.terrain_grid(region)
	var profile := preload("res://world/shoreline_wave_profile.gd").new().with_settings(region.shoreline_waves)
	var wading := WaterDepth.new(Shoreline.new(region, WallClip), profile.shallow_extent(), null)
	var swimmers := 0
	for placement: Dictionary in region.npcs:
		if int(placement.id) not in [21, 24]:
			continue
		var point := Vector2(placement.position[0], placement.position[2])
		var depth := wading.depth_at(point)
		assert(depth >= 0.0 and depth < 1.0)
		swimmers += 1
	assert(swimmers == 2)

func _check_rendered_sprites() -> void:
	var controller := preload("res://world/day_night_controller.gd").new()
	root.add_child(controller)
	controller.set_map_type("Indoor")
	var game = load("res://world/main.gd").new()
	game.day_night_controller = controller
	var stage := Node2D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	root.add_child(camera)
	var image := Image.create(48, 80, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var texture := ImageTexture.create_from_image(image)
	for index in 3:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.position = Vector2(40 + 64 * index, 60)
		stage.add_child(sprite)
		# Production can set the first depth before lighting installs its material.
		if index > 0:
			game._set_wading_art(sprite, float(index - 1))
	controller.update_overworld_lights(camera, stage, [])
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	var dry := rendered.get_pixel(40, 92)
	var shallow := rendered.get_pixel(104, 92)
	var deep := rendered.get_pixel(168, 92)
	assert(rendered.get_pixel(40, 54).is_equal_approx(dry))
	assert(rendered.get_pixel(104, 54).is_equal_approx(dry))
	assert(rendered.get_pixel(168, 54).is_equal_approx(dry))
	assert(rendered.get_pixel(104, 75).is_equal_approx(dry))
	assert(rendered.get_pixel(168, 75).r < dry.r)
	assert(shallow.b > shallow.r and deep.b > deep.r)
	assert(deep.r < shallow.r and deep.get_luminance() > 0.2)
	var leaving := stage.get_child(2) as Sprite2D
	game._set_wading_art(leaving, WaterDepth.DRY)
	assert(leaving.material == controller.canvas_light_material)
	# Simulate a stale wet shader value after walking onto sand.
	leaving.set_instance_shader_parameter("wading", Vector2(1.0, 80.0))
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().get_pixel(168, 92).is_equal_approx(dry))
	game.free()
	stage.free()
	camera.free()
	controller.free()
