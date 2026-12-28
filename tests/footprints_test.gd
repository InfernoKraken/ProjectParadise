extends SceneTree

const Pool := preload("res://world/footprint_pool.gd")
const Wash := preload("res://world/coastal_footprint_wash.gd")
const WallClip := preload("res://tools/map_editor/core/wall_water_clip.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = load("res://world/main.tscn").instantiate()
	root.add_child(game)
	game._start_map_test("jalovea_city.json")
	await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	var pool: Pool = game.footprints
	pool.mode = Pool.Mode.ON
	var clock := root.get_node("WorldClock") as ParadiseWorldClock
	var region: Dictionary = game.map_data._map_files["jalovea_city.json"]
	var origin: Vector3 = game._array_to_vector3(region.origin)
	var grid: Dictionary = region._terrain_grid
	var sand := Vector2i.ZERO
	for cell: Vector2i in grid:
		if grid[cell] == "sand" and grid.get(cell + 2 * Vector2i.UP) == "sand" and grid.get(cell + Vector2i.DOWN) == "sand":
			sand = cell
			break
	assert(grid.get(sand) == "sand")
	var feet := origin + Vector3(sand.x, 0.65, sand.y)
	game._set_route_location(game._location_for_map_file("jalovea_city.json"), feet, "Footprint test", "")
	game._face_script_player("up")
	var input := Vector2.UP
	var travel := Vector3.FORWARD * 0.08
	game._update_player_animation(input, 0.01, travel)
	assert(pool.multimesh.visible_instance_count == 1, "The first planted pose should leave a mark.")
	game._update_player_animation(input, 0.16, travel)
	assert(pool.multimesh.visible_instance_count == 1, "The passing pose should leave no mark.")
	game.player.position += Vector3.FORWARD * 0.3
	game._update_player_animation(input, 0.08, travel)
	assert(pool.multimesh.visible_instance_count == 2, "The second planted pose should leave a mark.")
	assert(pool.get_child_count() == 0, "Footprints are render instances without collisions.")

	if DisplayServer.get_name() != "headless":
		var first := pool.multimesh.get_instance_transform(0)
		var second := pool.multimesh.get_instance_transform(1)
		assert(first.origin.x < feet.x and second.origin.x > feet.x, "Footprints should alternate sides.")
		assert((-second.basis.z).is_equal_approx(Vector3.FORWARD))
		game.camera.position.x = game.player.position.x
		game.camera.position.z = game.player.position.z + 18.0
		game._update_sort_canvas()
		await RenderingServer.frame_post_draw
		var p: Vector2 = game.camera.unproject_position(first.origin)
		var visible := root.get_texture().get_image()
		var custom := pool.multimesh.get_instance_custom_data(0)
		custom.r = fposmod(clock.coastal_effect_time - 4.25, 64.0) / 64.0
		pool.multimesh.set_instance_custom_data(0, custom)
		await RenderingServer.frame_post_draw
		var fading := root.get_texture().get_image()
		pool.hide()
		await RenderingServer.frame_post_draw
		var hidden := root.get_texture().get_image()
		var difference := _pixel_difference(visible, hidden, p)
		var fading_difference := _pixel_difference(fading, hidden, p)
		assert(difference > 0.08, "The shader must render a visible footprint in Jalvoea.")
		assert(fading_difference > 0.02 and fading_difference < difference * 0.8, "The shader should fade the footprint.")
		print("JALVOEA_FOOTPRINT_PIXEL_DELTA full=%.3f fading=%.3f" % [difference, fading_difference])
		pool.show()

	pool.clear()
	game._face_script_player("up")
	game._update_player_animation(input, 0.01)
	assert(pool.multimesh.visible_instance_count == 0, "Walking against a blocker leaves no print.")
	game._face_script_player("up")
	game.swimming = true
	game._update_player_animation(input, 0.01, travel)
	game.swimming = false
	assert(pool.multimesh.visible_instance_count == 0, "Swimming leaves no print.")

	var npc := Area3D.new()
	game.world.add_child(npc)
	npc.global_position = feet
	npc.set_meta("npc_definition", {"type": "fakemon"})
	npc.set_meta("movement_mode", "ground")
	npc.set_meta("visual_layer", game._active_visual_layer())
	npc.set_meta("map_origin", origin)
	npc.set_meta("water_grid", {sand: "mud"})
	game._animate_placed_npc(npc, feet - travel, "up", 0.01)
	assert(pool.multimesh.visible_instance_count == 1, "A Normal Fakemon's planted pose marks mud.")
	game._animate_placed_npc(npc, feet - travel, "up", 0.12)
	assert(pool.multimesh.visible_instance_count == 1)
	npc.set_meta("movement_mode", "flying")
	game._animate_placed_npc(npc, feet - travel, "up", 0.24)
	assert(pool.multimesh.visible_instance_count == 1, "A flying Fakemon leaves no print.")
	npc.set_meta("movement_mode", "swimming")
	game._animate_placed_npc(npc, feet - travel, "up", 0.24)
	assert(pool.multimesh.visible_instance_count == 1, "A swimming Fakemon leaves no print.")
	npc.set_meta("npc_definition", {"type": "human", "sprite": "man"})
	npc.set_meta("movement_mode", "ground")
	game._animate_placed_npc(npc, feet - travel, "up", 0.16)
	assert(pool.multimesh.visible_instance_count == 2, "A human NPC's walk frame leaves a mark.")
	npc.free()

	pool.clear()
	for count in Pool.CAPACITY + 8:
		pool.stamp(feet, input, true, false, true, Callable())
	assert(pool.multimesh.visible_instance_count == Pool.CAPACITY)
	var born := clock.coastal_effect_time
	clock.coastal_effect_time = born + Pool.LIFETIME + 0.01
	pool._process(0.0)
	assert(pool.multimesh.visible_instance_count == 0, "Expired instances should leave the draw.")

	var shore := Wash.Shoreline.new({"_terrain_grid": {Vector2i.ZERO: "sand", Vector2i.UP: "water"}}, WallClip)
	var profile := Wash.Profile.new()
	profile.waves_enabled = true
	profile.wave_amplitude = 0.4
	profile.wave_period = 4.0
	profile.wave_irregularity = 0.0
	var coast := Wash.new(shore, profile, Wash.Cages.new([], profile))
	var point := Vector2(0.0, -0.35)
	var wash := coast.at(point, point)
	assert(wash.is_valid() and not wash.call(0.0) and wash.call(2.08) and not wash.call(3.9))
	assert(not coast.at(Vector2.ZERO, Vector2.ZERO).is_valid())
	var cage := {"bounds": [-1.0, -1.0, 2.0, 2.0], "overrides": {"waves_enabled": false}}
	var unwaved := Wash.new(shore, profile, Wash.Cages.new([cage], profile))
	assert(not unwaved.at(point, point).call(2.08), "A disabled coastline cage suppresses wash.")
	clock.coastal_effect_time = 0.0
	pool.stamp(feet, input, true, false, true, wash)
	pool._next_wash_check = 0.0
	clock.coastal_effect_time = 2.08
	pool._process(0.0)
	assert(pool.multimesh.visible_instance_count == 0, "Run-up must remove the instance permanently.")
	pool.mode = Pool.Mode.PLAYER_ONLY
	assert(pool.allows(true) and not pool.allows(false))
	pool.mode = Pool.Mode.OFF
	assert(not pool.allows(true) and not pool.allows(false))
	print("FOOTPRINT_TEST passed")
	quit()

func _pixel_difference(first: Image, second: Image, point: Vector2) -> float:
	var difference := 0.0
	for y in range(roundi(point.y) - 3, roundi(point.y) + 4):
		for x in range(roundi(point.x) - 3, roundi(point.x) + 4):
			var a := first.get_pixel(x, y)
			var b := second.get_pixel(x, y)
			difference = maxf(difference, absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b))
	return difference
