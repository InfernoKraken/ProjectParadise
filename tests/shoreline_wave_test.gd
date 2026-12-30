extends SceneTree

const Canonical := preload("res://world/canonical_shoreline.gd")
const WaveMesh := preload("res://world/shoreline_wave_mesh.gd")
const Field := preload("res://world/shoreline_wave_field.gd")
const WallClip := preload("res://tools/map_editor/core/wall_water_clip.gd")
const Profile := preload("res://world/shoreline_wave_profile.gd")
const Terrain := preload("res://world/terrain_transition_resolver.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var profile := Profile.new()
	assert(not profile.shallow_water_enabled)
	var shallows: Resource = profile.with_settings({"shallow_water_enabled": true, "shallow_water_extent": 2.5})
	assert(is_equal_approx(shallows.coverage().y, 2.5) and is_equal_approx(shallows.coverage().x, profile.coverage().x))
	var plane_arrays := PlaneMesh.new().get_mesh_arrays()
	var plane_vertices: PackedVector3Array = plane_arrays[Mesh.ARRAY_VERTEX]
	var plane_uvs: PackedVector2Array = plane_arrays[Mesh.ARRAY_TEX_UV]
	for index in plane_vertices.size():
		var vertex := plane_vertices[index]
		assert(plane_uvs[index].is_equal_approx(Vector2(vertex.x, vertex.z) * 0.5 + Vector2.ONE * 0.5))
	var segments: Array[PackedVector2Array] = [PackedVector2Array([Vector2(14.5, 4), Vector2(17.5, 4)])]
	# An independently authored segment crosses the common x=15.5 chunk boundary.
	var side_at := func(point: Vector2) -> int: return 1 if point.y > 4 else -1
	var meshes := WaveMesh.build(segments, side_at, profile)
	assert(meshes.size() == 2)
	meshes.sort_custom(func(a: MeshInstance3D, b: MeshInstance3D) -> bool:
		return a.get_aabb().position.x < b.get_aabb().position.x)
	assert(is_equal_approx(meshes[0].get_aabb().end.x, meshes[1].get_aabb().position.x))
	for mesh in meshes:
		assert(mesh.get_aabb().position.z < 3.5 and mesh.get_aabb().end.z > 4.25)
		mesh.free()
	var batches := Field.build(segments, side_at, profile.coverage())
	batches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.chunk.x < b.chunk.x)
	var left: Dictionary = batches[0]
	var right: Dictionary = batches[1]
	assert(left.used.end.x == right.used.position.x)
	var shared: Rect2i = left.used.grow(1).intersection(right.used.grow(1))
	assert(shared.size.x == 2)
	var signed_samples := {}
	for y in range(shared.position.y, shared.end.y):
		for x in range(shared.position.x, shared.end.x):
			var pixel := Vector2i(x, y)
			var a: Color = left.image.get_pixelv(pixel - left.used.grow(1).position)
			var b: Color = right.image.get_pixelv(pixel - right.used.grow(1).position)
			assert(a == b, "Both chunks must interpolate the same samples at the join.")
			if a.g > 0.0:
				signed_samples[signf(a.r)] = true
	assert(signed_samples.has(-1.0) and signed_samples.has(1.0))

	var quiet := Profile.new()
	quiet.waves_enabled = false
	var cage_records := [{"bounds": [14, 3, 4, 2], "overrides": {"waves_enabled": true, "wave_amplitude": 0.68}}]
	var cages := WaveMesh.Cages.new(cage_records, quiet)
	assert(quiet.coverage() == Vector2.ZERO and cages.reach.is_equal_approx(Vector2(0.68, quiet.wave_seaward_extent)))
	assert(cages.entries[0].profile.wave_body_tint == quiet.wave_body_tint)
	var local_meshes := WaveMesh.build(segments, side_at, quiet, cages)
	assert(not local_meshes.is_empty())
	for mesh in local_meshes:
		assert(mesh.material_override.get_shader_parameter("cage_count") == 1)
		mesh.free()

	var corner := {Vector2i(0, 0): "water", Vector2i(1, 0): "sand", Vector2i(0, 1): "sand"}
	var shore := Canonical.new({"_terrain_grid": corner}, WallClip)
	assert(shore.segments.size() == 2)
	assert(shore.side_at(Vector2(0.48, 0.48)) == -1)
	assert(shore.side_at(Vector2(0.52, 0.48)) == 1)
	assert(shore.side_at(Vector2(0.52, 0.52)) == 0)
	var resolution := Field.PIXELS_PER_UNIT
	var corner_field := Image.create_empty(resolution, resolution, false, Image.FORMAT_RGH)
	var wet := Field.bake_cell(corner_field, Vector2i.ZERO, Vector2i.ZERO, shore.segments, shore.side_at, Vector2(0.32, 0.70))
	assert(wet.has_point(Vector2i(resolution - 1, resolution - 1)))
	var excluded := Field.bake_cell(corner_field, Vector2i.ONE, Vector2i.ZERO, shore.segments, shore.side_at, Vector2(0.32, 0.70))
	assert(not excluded.has_area())
	var fence := {"type": "wall.fence", "points": [[0.5, -1.0], [0.5, 1.0]]}
	var walled := Canonical.new({"_terrain_grid": corner, "objects": [fence]}, WallClip)
	assert(walled.segments.size() == 1, "A parallel wall must suppress its beach source, leaving the perpendicular beach.")
	assert(is_zero_approx(walled.clearance_at(Vector2(0.49, 0.45))))
	assert(walled.clearance_at(Vector2(0.25, 0.45)) > 0.0)
	assert(walled.clearance_at(Vector2(-0.25, 0.45)) > walled.clearance_at(Vector2(0.25, 0.45)))
	var walled_field := Image.create_empty(resolution, resolution, false, Image.FORMAT_RGBAH)
	Field.bake_cell(walled_field, Vector2i.ZERO, Vector2i.ZERO, walled.segments, walled.side_at, Vector2(0.4, 2.5), walled.barrier_sampler())
	var near_wall := walled_field.get_pixel(resolution - 1, resolution - 1)
	var near_beach := walled_field.get_pixel(2, resolution - 1)
	assert(near_wall.g == 1.0 and near_wall.b < 0.001 and near_beach.b > 0.6)
	var diagonal := {"type": "wall.fence", "points": [[0.1, 0.9], [0.9, 0.1]]}
	assert(Canonical.new({"_terrain_grid": corner, "objects": [diagonal]}, WallClip).segments.is_empty())
	fence["disabled_segments"] = [0]
	assert(Canonical.new({"_terrain_grid": corner, "objects": [fence]}, WallClip).segments.size() == 2)
	_check_corner_fields(resolution)

	var region: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/jalovea_city.json"))
	region["_terrain_grid"] = Terrain.terrain_grid(region)
	var start := Time.get_ticks_usec()
	var city := Canonical.new(region, WallClip)
	_check_canal_mouth(city)
	var city_meshes := WaveMesh.build(city.segments, city.side_at, profile, null, Vector2.ZERO, city.barrier_sampler())
	print("JALVOEA_WAVE_BUILD edges=%d chunks=%d ms=%.2f" % [
		city.segments.size(), city_meshes.size(), (Time.get_ticks_usec() - start) / 1000.0])
	assert(not city_meshes.is_empty())
	for mesh in city_meshes:
		mesh.free()
	if DisplayServer.get_name() != "headless" and "--benchmark-city" in OS.get_cmdline_user_args():
		await _benchmark_city(city)
	print("SHORELINE_WAVE_TEST_PASSED")
	quit()

func _check_canal_mouth(city: Canonical) -> void:
	var artificial_bank := Vector2(-36.5, 23.0)
	var beach := Vector2(-36.5, 25.0)
	var has_beach := false
	for edge in city.segments:
		var center := (edge[0] + edge[1]) * 0.5
		assert(not center.is_equal_approx(artificial_bank))
		has_beach = has_beach or center.is_equal_approx(beach)
	assert(has_beach)
	assert(city.side_at(Vector2(-36.8, 23.75)) == 0)
	assert(city.side_at(Vector2(-37.25, 23.75)) == -1)
	assert(city.clearance_at(Vector2(-37.25, 23.75)) < 0.12)
	assert(city.clearance_at(Vector2(-37.25, 24.65)) > 0.45)

func _check_corner_fields(resolution: int) -> void:
	# Exchange the land and water quadrants to exercise both types of turn.
	for corner_type: String in ["sand", "water"]:
		var other := "water" if corner_type == "sand" else "sand"
		var grid := {Vector2i.ZERO: corner_type, Vector2i.RIGHT: other, Vector2i.DOWN: other, Vector2i.ONE: other}
		var corner := Canonical.new({"_terrain_grid": grid}, WallClip)
		var field := Image.create_empty(resolution, resolution, false, Image.FORMAT_RGH)
		Field.bake_cell(field, Vector2i.ONE, Vector2i.ZERO, corner.segments, corner.side_at, Vector2(1.0, 1.0))
		var first := field.get_pixel(0, 0)
		var diagonal := field.get_pixel(3, 3)
		var east := field.get_pixel(3, 0)
		var south := field.get_pixel(0, 3)
		assert(first.g == 1.0 and diagonal.g == 1.0)
		assert(absf(diagonal.r) > absf(east.r) and east.is_equal_approx(south))

func _benchmark_city(shore: Canonical) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var game = load("res://world/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game._start_map_test("jalovea_city.json")
	await process_frame
	var overlays: Array[Node] = game.world.find_children("AuthoredMap_JaloveaCityShorelineWave_*", "MeshInstance3D", false, false)
	assert(not overlays.is_empty())
	var location: String = game._location_for_map_file("jalovea_city.json")
	var region: Dictionary = game.map_data._map_files["jalovea_city.json"]
	for transition in game.world.find_children("AuthoredMap_JaloveaCityTerrainOverlayBatch_*", "MeshInstance3D", false, false):
		for cell: Dictionary in transition.get_meta("transition_cells", []):
			if region._terrain_grid.get(cell.tile) in ["water", "sand"]:
				for patch: Dictionary in cell.patches:
					assert(Terrain.pair_key(patch.terrain_a, patch.terrain_b) != "water|sand")
	var origin: Vector3 = game._array_to_vector3(region.origin)
	var edge := shore.segments[shore.segments.size() / 2]
	var point := (edge[0] + edge[1]) * 0.5
	game.adventure_started = false
	game._set_route_location(location, origin + Vector3(point.x, 0.65, point.y), "Jalvoea shoreline", "")
	game.adventure_started = true
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	root.get_node("WorldClock").set_process(false)
	var original_camera: Vector3 = game.camera.position
	for offset: float in [0.0, 2.0]:
		game.camera.position = original_camera + Vector3(offset, 0, 0)
		game._update_sort_canvas()
		for enabled: bool in [false, true, false]:
			for overlay: MeshInstance3D in overlays:
				overlay.visible = enabled
			for frame in 20:
				await RenderingServer.frame_post_draw
			var draws := 0
			var start := Time.get_ticks_usec()
			for frame in 90:
				await RenderingServer.frame_post_draw
				draws += root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			print("JALVOEA_WAVE_RENDER pan=%.1f enabled=%s ms/frame=%.2f draws/frame=%.1f" % [
				offset, enabled, (Time.get_ticks_usec() - start) / 90000.0, draws / 90.0])
		var baseline := root.get_texture().get_image().get_data()
		for overlay: MeshInstance3D in overlays:
			overlay.show()
		var changed := false
		for sample in 16:
			for frame in 12:
				await RenderingServer.frame_post_draw
			if root.get_texture().get_image().get_data() != baseline:
				changed = true
				break
		assert(changed, "Visible shoreline waves should affect rendered pixels after panning.")
	await _check_wet_sand_lighting(game, overlays, origin + Vector3(point.x, 0.44, point.y), Vector2(origin.x, origin.z))
	await _check_city_shallows(game, overlays, region, origin, shore, edge, original_camera)
	game.queue_free()
	await process_frame

func _check_wet_sand_lighting(game: Node, overlays: Array[Node], point: Vector3, origin: Vector2) -> void:
	var profile := Profile.new()
	profile.waves_enabled = false
	profile.wet_sand_enabled = true
	profile.wet_sand_opacity = 0.85
	for overlay: MeshInstance3D in overlays:
		profile.apply_to(overlay.material_override)
		overlay.hide()
	var camera: Camera3D = game.camera
	var center := Vector2i(camera.unproject_position(point))
	var crop := Rect2i(center - Vector2i(60, 12), Vector2i(120, 24))
	var clock := root.get_node("WorldClock")
	clock.set_time(12)
	game.day_night_controller.update_overworld_lights(camera, game.sort_root, [])
	var dry := await _capture(crop)
	for overlay: MeshInstance3D in overlays:
		overlay.show()
	var wet := await _capture(crop)
	var greatest_drop := 0.0
	var sample := Vector2i.ZERO
	for y in crop.size.y:
		for x in crop.size.x:
			var drop := dry.get_pixel(x, y).get_luminance() - wet.get_pixel(x, y).get_luminance()
			if drop > greatest_drop:
				greatest_drop = drop
				sample = Vector2i(x, y)
	assert(greatest_drop > 0.06, "Wet sand should visibly darken Jalvoea City sand.")
	clock.set_time(23)
	game.day_night_controller.update_overworld_lights(camera, game.sort_root, [])
	var night := await _capture(crop)
	var light_pixel := Vector2(crop.position + sample)
	var light_position: Vector3 = Plane(Vector3.UP, point.y).intersects_ray(
		camera.project_ray_origin(light_pixel), camera.project_ray_normal(light_pixel))
	game.day_night_controller.update_overworld_lights(camera, game.sort_root, [{"position": light_position, "radius": 2.0}])
	var lit := await _capture(crop)
	var dark := night.get_pixelv(sample).get_luminance()
	assert(wet.get_pixelv(sample).get_luminance() > dark + 0.04)
	assert(lit.get_pixelv(sample).get_luminance() > dark + 0.04)
	print("JALVOEA_WET_SAND_LIGHTING_PASSED")
	clock.set_time(12)
	game.day_night_controller.update_overworld_lights(camera, game.sort_root, [])
	var local := Vector2(light_position.x, light_position.z) - origin
	var cages := WaveMesh.Cages.new([{"bounds": [local.x - 1.0, local.y - 1.0, 2.0, 2.0],
		"overrides": {"wet_sand_enabled": false}}], profile)
	for overlay: MeshInstance3D in overlays:
		cages.apply_to(overlay.material_override, origin)
	var caged := await _capture(crop)
	assert(caged.get_pixelv(sample).get_luminance() > wet.get_pixelv(sample).get_luminance() + 0.04)
	print("JALVOEA_COASTLINE_CAGE_PASSED")

func _check_city_shallows(game: Node, old: Array[Node], region: Dictionary, origin: Vector3,
		shore: Canonical, edge: PackedVector2Array, camera_position: Vector3) -> void:
	var strength: float = game._offshore_glisten(region)
	var settings := {"shallow_water_enabled": true, "shallow_water_extent": 2.5, "offshore_glisten_intensity": strength}
	var water := WaveMesh.TerrainTextures.base_texture("water", true, strength)
	var test_region := region.duplicate(false)
	test_region["shoreline_waves"] = settings
	test_region.erase("coastline_cages")
	game._build_shoreline_waves(test_region, origin, "CoastalTest")
	var overlays: Array[Node] = game.world.find_children("CoastalTestShorelineWave_*", "MeshInstance3D", false, false)
	assert(not overlays.is_empty())
	var profile := Profile.new()
	var no_cages := WaveMesh.Cages.new([], profile)
	for overlay: MeshInstance3D in old:
		profile.apply_to(overlay.material_override)
		no_cages.apply_to(overlay.material_override, Vector2(origin.x, origin.z))
	for overlay: MeshInstance3D in overlays:
		game._assign_visual_region(overlay, game._active_visual_layer())
		assert(overlay.material_override.get_shader_parameter("shore_water") == water)
		assert(overlay.material_override.get_shader_parameter("shore_has_barriers"))
	var camera: Camera3D = game.camera
	camera.position = camera_position
	game._update_sort_canvas()
	for mode: bool in [false, true, false, true]:
		for overlay: MeshInstance3D in old:
			overlay.visible = not mode
		for overlay: MeshInstance3D in overlays:
			overlay.visible = mode
			overlay.material_override.set_shader_parameter("caustics_enabled", mode)
		for frame in 20:
			await RenderingServer.frame_post_draw
		var draws := 0
		var start := Time.get_ticks_usec()
		for frame in 100:
			await RenderingServer.frame_post_draw
			draws += root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		print("JALVOEA_SHALLOW_BENCHMARK shallows_and_caustics=%s ms/frame=%.2f draws/frame=%.1f" % [
			mode, (Time.get_ticks_usec() - start) / 100000.0, draws / 100.0])

	var middle := (edge[0] + edge[1]) * 0.5
	var tangent := (edge[1] - edge[0]).normalized()
	var offshore := tangent.orthogonal()
	if shore.side_at(middle + offshore * 0.25) != -1:
		offshore = -offshore
	# Observe the shallows away from the player sprite.
	var point := middle + tangent * 2.0
	for overlay: MeshInstance3D in overlays:
		overlay.hide()
	var crop := Rect2i(Vector2i.ZERO, Vector2i(root.get_visible_rect().size))
	assert(water is AnimatedTexture)
	var original_elapsed := OverworldTextureAnimation.elapsed
	_set_water_animation_time(0.01)
	var ocean := await _capture(crop)
	_set_water_animation_time(0.41)
	var ocean_next := await _capture(crop)
	for overlay: MeshInstance3D in overlays:
		overlay.show()
		overlay.material_override.set_shader_parameter("waves_enabled", false)
		overlay.material_override.set_shader_parameter("caustics_enabled", false)
	var shallow_next := await _capture(crop)
	_set_water_animation_time(0.01)
	var shallow := await _capture(crop)
	var differences: Array[float] = []
	for distance: float in [0.65, 1.85, 2.8]:
		var location := point + offshore * distance
		var screen := Vector2i(camera.unproject_position(origin + Vector3(location.x, 0.44, location.y)))
		var change := 0.0
		for x in range(-5, 6):
			var pixel := screen + Vector2i(x, 0)
			change += absf(ocean.get_pixelv(pixel).get_luminance() - shallow.get_pixelv(pixel).get_luminance())
		differences.append(change / 11.0)
	assert(differences[0] > differences[1] and differences[1] > differences[2] and differences[2] < 0.01)
	var glisten_point := point + offshore * 0.45
	var glisten_pixel := Vector2i(camera.unproject_position(origin + Vector3(glisten_point.x, 0.44, glisten_point.y)))
	var ocean_glisten := _color_change(ocean, ocean_next, glisten_pixel)
	var shallow_glisten := _color_change(shallow, shallow_next, glisten_pixel)
	print("JALVOEA_SHALLOW_GLISTEN base=%.3f shallow=%.3f" % [ocean_glisten, shallow_glisten])
	assert(ocean_glisten > 0.003 and shallow_glisten < ocean_glisten * 0.75)
	for overlay: MeshInstance3D in overlays:
		overlay.material_override.set_shader_parameter("caustics_enabled", true)
		overlay.material_override.set_shader_parameter("caustic_intensity", 0.65)
	var caustics := await _capture(crop)
	assert(_color_change(shallow, caustics, glisten_pixel) > 0.003)
	var clock := root.get_node("WorldClock")
	clock.set_time(23)
	game.day_night_controller.update_overworld_lights(camera, game.sort_root, [])
	var night := await _capture(crop)
	for overlay: MeshInstance3D in overlays:
		overlay.material_override.set_shader_parameter("caustics_enabled", false)
	var night_without_caustics := await _capture(crop)
	assert(_color_change(night, night_without_caustics, glisten_pixel) < 0.005)
	var light := origin + Vector3(glisten_point.x, 0.44, glisten_point.y)
	game.day_night_controller.update_overworld_lights(camera, game.sort_root, [{"position": light, "radius": 2.0}])
	var lit := await _capture(crop)
	var night_level := night.get_pixelv(glisten_pixel).get_luminance()
	assert(shallow.get_pixelv(glisten_pixel).get_luminance() > night_level + 0.04)
	assert(lit.get_pixelv(glisten_pixel).get_luminance() > night_level + 0.04)
	clock.set_time(12)
	game.day_night_controller.update_overworld_lights(camera, game.sort_root, [])
	_set_water_animation_time(original_elapsed)
	print("JALVOEA_SHALLOW_LIGHTING_PASSED")
	print("JALVOEA_CAUSTICS_LIGHTING_PASSED")
	await _check_shallow_corner(game, overlays, shore, origin, middle, crop)
	var dry := middle - offshore * 0.5
	var wet := middle + offshore * 0.5
	var entry := origin + Vector3(wet.x, 0.65, wet.y)
	game.player.position = origin + Vector3(dry.x, 0.65, dry.y)
	assert(game._terrain_at(game.player.position) == "sand" and game._terrain_at(entry) == "water")
	var direction := "down" if offshore.y > 0.0 else "up"
	if offshore.x != 0.0:
		direction = "right" if offshore.x > 0.0 else "left"
	await game._start_swimming(entry, direction)
	assert(not game.swimming)
	var deep_entry := Vector3.ZERO
	for step in range(1, 161):
		var candidate: Vector3 = entry + Vector3(offshore.x, 0, offshore.y) * (step * 0.05)
		if game.water_depth_at(candidate) >= 1.0:
			deep_entry = candidate
			break
	assert(deep_entry != Vector3.ZERO)
	game.player.position = deep_entry - Vector3(offshore.x, 0, offshore.y) * 0.25
	var target: Variant = game._swimgear_destination(direction)
	assert(target is Vector3)
	await game._start_swimming(target, direction)
	assert(game.swimming and game.player_sort_root.visible)
	print("JALVOEA_SHALLOW_DEPTH_AND_SWIMMING_PASSED")

func _set_water_animation_time(seconds: float) -> void:
	OverworldTextureAnimation.elapsed = seconds
	OverworldTextureAnimation.advance(0.0)

func _check_shallow_corner(game: Node, overlays: Array[Node], shore: Canonical, origin: Vector3,
		middle: Vector2, crop: Rect2i) -> void:
	var edges_by_end: Dictionary = {}
	for edge in shore.segments:
		var direction := (edge[1] - edge[0]).normalized()
		for endpoint: Vector2 in edge:
			var previous: PackedVector2Array = edges_by_end.get(endpoint, PackedVector2Array())
			if not previous.is_empty() and absf(direction.dot((previous[1] - previous[0]).normalized())) < 0.1:
				var camera: Camera3D = game.camera
				var original := camera.position
				var offset := endpoint - middle
				camera.position += Vector3(offset.x, 0.0, offset.y)
				game._update_sort_canvas()
				for overlay: MeshInstance3D in overlays:
					overlay.hide()
				var bare := await _capture(crop)
				for overlay: MeshInstance3D in overlays:
					overlay.show()
				var rendered := await _capture(crop)
				for leg: PackedVector2Array in [edge, previous]:
					var center := (leg[0] + leg[1]) * 0.5
					var offshore := (leg[1] - leg[0]).normalized().orthogonal()
					if shore.side_at(center + offshore * 0.25) != -1:
						offshore = -offshore
					var point := center + offshore * 0.34
					var pixel := Vector2i(camera.unproject_position(origin + Vector3(point.x, 0.44, point.y)))
					assert(_color_change(bare, rendered, pixel) > 0.03)
				camera.position = original
				game._update_sort_canvas()
				print("JALVOEA_SHALLOW_CORNER_PASSED")
				return
			edges_by_end[endpoint] = edge
	assert(false, "Jalvoea City must have a shoreline corner for this check.")

func _color_change(a: Image, b: Image, anchor: Vector2i) -> float:
	var total := 0.0
	for y in range(-2, 3):
		for x in range(-5, 6):
			var pixel := anchor + Vector2i(x, y)
			total += absf(a.get_pixelv(pixel).get_luminance() - b.get_pixelv(pixel).get_luminance())
	return total / 55.0

func _capture(crop: Rect2i) -> Image:
	for frame in 3:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_region(crop)
