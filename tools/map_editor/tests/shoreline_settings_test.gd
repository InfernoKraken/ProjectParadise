extends SceneTree

const Document := preload("res://core/map_document.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var editor = load("res://map_editor.tscn").instantiate()
	root.add_child(editor)
	editor._load_path(editor.map_directory.path_join("jalovea_city.json"))
	# Exercise defaults without relying on the map author's saved profile.
	editor.document.data.erase("shoreline_waves")
	editor.document.data.erase("coastline_cages")
	editor._refresh_all()
	editor._set_activity(2)
	var ocean: CheckBox = editor.metadata_box.find_child("IsWaterOcean", true, false)
	assert(ocean.button_pressed)
	ocean.button_pressed = false
	assert(editor.document.data.is_water_ocean == false)
	editor.metadata_box.find_child("ShorelineSettings", true, false).button_pressed = true
	var canvas = editor.canvas
	var preview = canvas.shoreline_preview
	# Keep the base glisten still during paired image comparisons.
	if preview._water is AnimatedTexture:
		preview._water.pause = true
	await create_timer(0.25).timeout
	assert(preview._built and preview.get_child_count() > 1, "Jalvoea City should preview shoreline chunks.")
	if DisplayServer.get_name() != "headless":
		await _check_noise_continuity(canvas, preview)
	var chunk: MeshInstance2D = preview.get_children().filter(func(node: Node) -> bool: return node is MeshInstance2D)[0]
	var source_mesh := chunk.mesh
	var source_texture: Texture2D = chunk.material.get_shader_parameter("shore_distance")
	var opacity: SpinBox = editor.metadata_box.find_child("foam_opacity", true, false)
	opacity.value = 0.23
	var amplitude: SpinBox = editor.metadata_box.find_child("wave_amplitude", true, false)
	amplitude.value = 0.21
	await create_timer(0.2).timeout
	assert(chunk.mesh == source_mesh and chunk.material.get_shader_parameter("shore_distance") == source_texture)
	assert(is_equal_approx(chunk.material.get_shader_parameter("foam_opacity"), 0.23))
	assert(is_equal_approx(chunk.material.get_shader_parameter("wave_amplitude"), 0.21))
	amplitude.value = 0.84
	await create_timer(0.25).timeout
	assert(not is_instance_valid(chunk) and is_equal_approx(preview._coverage.x, 0.84))

	var wet: CheckBox = editor.metadata_box.find_child("wet_sand_enabled", true, false)
	var waves: CheckBox = editor.metadata_box.find_child("waves_enabled", true, false)
	var tint: ColorPickerButton = editor.metadata_box.find_child("wet_sand_tint", true, false)
	tint.color = Color("#654427")
	tint.color_changed.emit(tint.color)
	waves.button_pressed = false
	assert(not preview.visible)
	if DisplayServer.get_name() != "headless":
		await _check_rendered_wet_sand(canvas, preview, wet)
	else:
		wet.button_pressed = true
	assert(preview.visible and not preview._profile.waves_enabled and preview._profile.wet_sand_enabled)
	assert(is_equal_approx(preview._profile.wet_extent(), 0.32))
	await _check_coastline_cage(editor, canvas, preview)
	_check_cage_drag_handles(editor, canvas, preview)
	await _check_shallow_controls(editor, canvas, preview)
	_check_seabed_controls(editor, preview)
	await _check_shoreline_blend_controls(editor, preview)
	editor._select_coastline_cage(0)
	var depth: OptionButton = editor.metadata_box.find_child("CageWaterDepth", true, false)
	depth.item_selected.emit(1)
	assert(editor.document.data.coastline_cages[0].water_depth == "shallow")
	depth = editor.metadata_box.find_child("CageWaterDepth", true, false)
	depth.item_selected.emit(2)
	assert(editor.document.data.coastline_cages[0].water_depth == "deep")
	depth = editor.metadata_box.find_child("CageWaterDepth", true, false)
	depth.item_selected.emit(0)
	assert(not editor.document.data.coastline_cages[0].has("water_depth"))
	depth = editor.metadata_box.find_child("CageWaterDepth", true, false)
	depth.item_selected.emit(1)

	_check_depth_polygon(editor, canvas)
	var copy_path := ProjectSettings.globalize_path("user://jalovea_shoreline_roundtrip_%d.json" % OS.get_process_id())
	assert(editor.document.dirty)
	assert(editor.document.save_atomic(copy_path, editor.issues) == OK)
	var reloaded := Document.load_file(copy_path)
	assert(editor.document.semantic_equivalent(reloaded))
	assert(reloaded.data.is_water_ocean == false)
	var profile: Resource = preview.defaults.with_settings(reloaded.data.shoreline_waves)
	assert(not profile.waves_enabled and profile.wet_sand_enabled and profile.wet_sand_tint == Color("#654427"))
	assert(is_equal_approx(profile.wave_amplitude, 0.84) and is_equal_approx(profile.foam_opacity, 0.23))
	assert(reloaded.data.coastline_cages[0].overrides == {"wet_sand_enabled": false})
	assert(reloaded.data.coastline_cages[0].water_depth == "shallow")
	assert(reloaded.data.coastline_cages[1].water_depth == "shallow")
	assert(preview.cage_schema.polygon(reloaded.data.coastline_cages[1]).size() == 6)
	assert(profile.shallow_water_enabled and is_equal_approx(profile.shallow_water_extent, 2.5))
	assert(is_equal_approx(profile.water_clarity, 0.82) and is_equal_approx(profile.wet_sand_falloff, 0.65))
	assert(profile.submerged_sand_texture == "res://assets/overworld/tile_sand_generic.png")
	assert(profile.caustics_enabled and is_equal_approx(profile.caustic_intensity, 0.35))
	assert(profile.caustics_use_texture and not profile.legacy_water_glisten_enabled)
	assert(is_equal_approx(profile.offshore_glisten_intensity, 0.28))
	assert(is_equal_approx(profile.shoreline_blend_width, 0.35))
	assert(is_equal_approx(profile.shoreline_transition_falloff, 1.25))
	assert(profile.caustic_texture.ends_with("caust04.png") and not profile.caustic_secondary_enabled)
	DirAccess.remove_absolute(copy_path)
	print("JALVOEA_SHORELINE_EDITOR_PASSED")
	quit()

func _check_shoreline_blend_controls(editor: Control, preview: Node2D) -> void:
	var width: SpinBox = editor.metadata_box.find_child("shoreline_blend_width", true, false)
	var falloff: SpinBox = editor.metadata_box.find_child("shoreline_transition_falloff", true, false)
	var old: MeshInstance2D = preview.get_children().filter(func(node): return node is MeshInstance2D)[0]
	width.value = 0.35
	await create_timer(0.25).timeout
	assert(not is_instance_valid(old) and preview._coverage.x >= 1.01)
	var chunk: MeshInstance2D = preview.get_children().filter(func(node): return node is MeshInstance2D)[0]
	var mesh := chunk.mesh
	falloff.value = 1.25
	await create_timer(0.2).timeout
	assert(chunk.mesh == mesh)
	assert(is_equal_approx(chunk.material.get_shader_parameter("shoreline_transition_falloff"), 1.25))

func _check_seabed_controls(editor: Control, preview: Node2D) -> void:
	var chunk: MeshInstance2D = preview.get_children().filter(func(node): return node is MeshInstance2D)[0]
	var mesh := chunk.mesh
	assert(chunk.material.get_shader_parameter("shore_submerged_sand") == preview._sand)
	editor._set_shoreline_setting("res://assets/overworld/tile_sand_generic.png", "submerged_sand_texture")
	var scale: SpinBox = editor.metadata_box.find_child("submerged_sand_texture_scale", true, false)
	scale.value = 1.6
	var enabled: CheckBox = editor.metadata_box.find_child("caustics_enabled", true, false)
	enabled.button_pressed = true
	var intensity: SpinBox = editor.metadata_box.find_child("caustic_intensity", true, false)
	intensity.value = 0.35
	assert(chunk.mesh == mesh and chunk.material.get_shader_parameter("caustics_enabled"))
	assert(is_equal_approx(chunk.material.get_shader_parameter("submerged_sand_texture_scale"), 1.6))
	assert(is_equal_approx(chunk.material.get_shader_parameter("caustic_intensity"), 0.35))
	editor._set_shoreline_setting("res://assets/caustics/caust04.png", "caustic_texture")
	var textured: CheckBox = editor.metadata_box.find_child("caustics_use_texture", true, false)
	textured.button_pressed = true
	var secondary: CheckBox = editor.metadata_box.find_child("caustic_secondary_enabled", true, false)
	secondary.button_pressed = false
	var legacy: CheckBox = editor.metadata_box.find_child("legacy_water_glisten_enabled", true, false)
	var offshore: SpinBox = editor.metadata_box.find_child("offshore_glisten_intensity", true, false)
	offshore.value = 0.28
	assert(preview.water_texture() is AnimatedTexture and preview.water_texture() != preview._water)
	legacy.button_pressed = false
	assert(chunk.mesh == mesh and chunk.material.get_shader_parameter("caustic_frame_count") == 32)
	assert(chunk.material.get_shader_parameter("shore_water") == preview.water_texture())
	assert(not preview.water_texture() is AnimatedTexture)

func _check_shallow_controls(editor: Control, canvas: Control, preview: Node2D) -> void:
	_focus_shore(canvas, preview)
	var enabled: CheckBox = editor.metadata_box.find_child("shallow_water_enabled", true, false)
	var extent: SpinBox = editor.metadata_box.find_child("shallow_water_extent", true, false)
	var clarity: SpinBox = editor.metadata_box.find_child("water_clarity", true, false)
	var falloff: SpinBox = editor.metadata_box.find_child("wet_sand_falloff", true, false)
	var before: Image
	if DisplayServer.get_name() != "headless":
		for frame in 4:
			await RenderingServer.frame_post_draw
		before = root.get_texture().get_image()
	var old_chunk: MeshInstance2D = preview.get_children().filter(func(node): return node is MeshInstance2D)[0]
	extent.value = 2.5
	enabled.button_pressed = true
	await create_timer(0.25).timeout
	assert(not is_instance_valid(old_chunk) and is_equal_approx(preview._coverage.y, 2.5))
	var chunk: MeshInstance2D = preview.get_children().filter(func(node): return node is MeshInstance2D)[0]
	var mesh := chunk.mesh
	clarity.value = 0.82
	falloff.value = 0.65
	await create_timer(0.2).timeout
	assert(chunk.mesh == mesh and is_equal_approx(chunk.material.get_shader_parameter("water_clarity"), 0.82))
	if before != null:
		await RenderingServer.frame_post_draw
		var after := root.get_texture().get_image()
		var edge: PackedVector2Array = preview._shore.segments[preview._shore.segments.size() / 2]
		var point := (edge[0] + edge[1]) * 0.5
		var normal := (edge[1] - edge[0]).normalized().orthogonal()
		if preview._shore.side_at(point + normal * 0.25) != -1:
			normal = -normal
		var near := Vector2i(canvas.global_position + canvas.world_to_screen(point + normal * 0.65))
		var far := Vector2i(canvas.global_position + canvas.world_to_screen(point + normal * 3.0))
		assert(before.get_pixelv(near) != after.get_pixelv(near))
		assert(before.get_pixelv(far) == after.get_pixelv(far))

func _check_coastline_cage(editor: Control, canvas: Control, preview: Node2D) -> void:
	_focus_shore(canvas, preview)
	var point: Vector2 = canvas.screen_to_world(canvas.size * 0.5)
	var draw_button: Button = editor.metadata_box.find_child("DrawCoastlineCage", true, false)
	draw_button.pressed.emit()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = canvas.world_to_screen(point + Vector2(-1, -1) if pressed else point + Vector2.ONE)
		canvas._gui_input(event)
	assert(editor.document.data.coastline_cages.size() == 1 and preview._cages.entries.is_empty())
	var override_toggle: CheckBox = editor.metadata_box.find_child("Override_wet_sand_enabled", true, false)
	override_toggle.button_pressed = true
	var enabled: CheckBox = editor.metadata_box.find_child("Cage_wet_sand_enabled", true, false)
	assert(enabled.button_pressed)
	var original_mesh: Mesh = preview.get_children().filter(func(child): return child is MeshInstance2D)[0].mesh
	var before: Image
	if DisplayServer.get_name() != "headless":
		for frame in 4:
			await RenderingServer.frame_post_draw
		before = root.get_texture().get_image()
	enabled.button_pressed = false
	assert(preview._profile.wet_sand_enabled and not preview._cages.entries[0].profile.wet_sand_enabled)
	assert(preview.get_children().filter(func(child): return child is MeshInstance2D)[0].mesh == original_mesh)
	if before != null:
		for frame in 4:
			await RenderingServer.frame_post_draw
		var after := root.get_texture().get_image()
		var center := Vector2i(canvas.global_position + canvas.size * 0.5)
		var inside_change := 0.0
		var feather_change := 0.0
		var outside_change := 0.0
		for dy in range(-20, 12):
			var y := center.y + dy
			inside_change = maxf(inside_change, after.get_pixel(center.x, y).get_luminance() - before.get_pixel(center.x, y).get_luminance())
			feather_change = maxf(feather_change, after.get_pixel(center.x + 46, y).get_luminance() - before.get_pixel(center.x + 46, y).get_luminance())
			outside_change = maxf(outside_change, after.get_pixel(center.x + 85, y).get_luminance() - before.get_pixel(center.x + 85, y).get_luminance())
		assert(inside_change > 0.04 and feather_change > 0.01 and feather_change < inside_change and outside_change < 0.01)

func _check_cage_drag_handles(editor: Control, canvas: Control, preview: Node2D) -> void:
	var original: Rect2 = preview._cages.entries[0].bounds
	editor._select_coastline_cage(-1)
	var anchor: Vector2 = canvas.world_to_screen(original.get_center())
	var moved := Rect2(original.position + Vector2(1.0, 0.5), original.size)
	var destination: Vector2 = canvas.world_to_screen(moved.get_center())
	var checkpoints: int = editor.undo_stack.size()
	_cage_mouse_button(canvas, anchor, true)
	assert(editor.coastline_cage_index == 0)
	_cage_mouse_motion(canvas, destination)
	assert(preview._cages.entries[0].bounds.is_equal_approx(moved))
	assert(preview.cage_schema.bounds(editor.document.data.coastline_cages[0]).is_equal_approx(original))
	_cage_mouse_button(canvas, destination, false)
	assert(editor.undo_stack.size() == checkpoints + 1)
	assert(preview.cage_schema.bounds(editor.document.data.coastline_cages[0]).is_equal_approx(moved))
	editor._undo()
	assert(preview._cages.entries[0].bounds.is_equal_approx(original))
	editor._redo()
	assert(preview._cages.entries[0].bounds.is_equal_approx(moved))

	var resized := Rect2(moved.position - Vector2(0.5, 0.25), moved.size + Vector2(0.5, 0.25))
	var corner: Vector2 = canvas.world_to_screen(moved.position)
	var new_corner: Vector2 = canvas.world_to_screen(resized.position)
	_cage_mouse_button(canvas, corner, true)
	_cage_mouse_motion(canvas, new_corner)
	assert(preview._cages.entries[0].bounds.is_equal_approx(resized))
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	canvas._gui_input(escape)
	assert(preview._cages.entries[0].bounds.is_equal_approx(moved))
	assert(editor.undo_stack.size() == checkpoints + 1)
	_cage_mouse_button(canvas, corner, true)
	_cage_mouse_motion(canvas, new_corner)
	_cage_mouse_button(canvas, new_corner, false)
	assert(editor.undo_stack.size() == checkpoints + 2)
	assert(preview.cage_schema.bounds(editor.document.data.coastline_cages[0]).is_equal_approx(resized))
	assert(editor.document.data.coastline_cages[0].overrides == {"wet_sand_enabled": false})

func _check_depth_polygon(editor: Control, canvas: Control) -> void:
	editor.metadata_box.find_child("DrawDepthBoundary", true, false).pressed.emit()
	var points := PackedVector2Array([Vector2(-36, 24), Vector2(-32, 24), Vector2(-32, 29),
		Vector2(-25, 29), Vector2(-25, 34), Vector2(-36, 34)])
	for point in points:
		var screen: Vector2 = canvas.world_to_screen(point)
		_cage_mouse_button(canvas, screen, true)
		_cage_mouse_button(canvas, screen, false)
	var first: Vector2 = canvas.world_to_screen(points[0])
	_cage_mouse_button(canvas, first, true)
	_cage_mouse_button(canvas, first, false)
	var schema: Script = canvas.shoreline_preview.cage_schema
	assert(editor.coastline_cage_index == 1)
	assert(schema.polygon(editor.document.data.coastline_cages[1])[0].is_equal_approx(points[0]))
	var destination: Vector2 = canvas.world_to_screen(points[0] + Vector2(-1, 0))
	_cage_mouse_button(canvas, first, true)
	_cage_mouse_motion(canvas, destination)
	_cage_mouse_button(canvas, destination, false)
	assert(schema.polygon(editor.document.data.coastline_cages[1])[0].is_equal_approx(points[0] + Vector2(-1, 0)))
	editor._undo()
	assert(schema.polygon(editor.document.data.coastline_cages[1])[0].is_equal_approx(points[0]))
	editor._redo()
	assert(schema.polygon(editor.document.data.coastline_cages[1])[0].is_equal_approx(points[0] + Vector2(-1, 0)))

func _cage_mouse_button(canvas: Control, point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = point
	canvas._gui_input(event)

func _cage_mouse_motion(canvas: Control, point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	canvas._gui_input(event)

func _focus_shore(canvas: Control, preview: Node2D) -> void:
	var edge: PackedVector2Array = preview._shore.segments[preview._shore.segments.size() / 2]
	var point := (edge[0] + edge[1]) * 0.5
	canvas.zoom = 2.0
	canvas.pan = -point * canvas.pixels_per_unit * canvas.zoom * canvas._ground_projection()
	canvas.placement_preview = true
	canvas.queue_redraw()

func _check_noise_continuity(canvas: Control, preview: Node2D) -> void:
	_focus_shore(canvas, preview)
	# Inspect the shader's shape noise directly to separate its seams from sand
	# and water artwork or changes in wave opacity.
	var probe := Shader.new()
	probe.code = preview._shader.code.replace("shoreline_color(UV, world_xz, TIME, 1.0)",
		"vec4(vec3(shore_noise(world_xz * 1.35 + vec2(-0.165, 0.209))), 1.0)")
	var original: Dictionary = {}
	for chunk in preview.get_children():
		if chunk is MeshInstance2D:
			original[chunk] = chunk.material
			var material := ShaderMaterial.new()
			material.shader = probe
			material.set_shader_parameter("map_origin", preview._map_origin)
			chunk.material = material
	for frame in 4:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var center := Vector2i(canvas.global_position + canvas.size * 0.5)
	var max_step := 0.0
	for x in range(center.x - 370, center.x + 370):
		max_step = maxf(max_step, absf(image.get_pixel(x + 1, center.y).r - image.get_pixel(x, center.y).r))
	for chunk: MeshInstance2D in original:
		chunk.material = original[chunk]
	var expected_limit: float = 1.5 * 1.35 / (canvas.zoom * canvas.pixels_per_unit) + 2.0 / 255.0
	assert(max_step > 0.0 and max_step < expected_limit, "Shoreline noise must be continuous across lattice cells.")

func _check_rendered_wet_sand(canvas: Control, preview: Node2D, wet: CheckBox) -> void:
	_focus_shore(canvas, preview)
	for frame in 4:
		await RenderingServer.frame_post_draw
	var center := Vector2i(canvas.global_position + canvas.size * 0.5)
	var crop := Rect2i(center - Vector2i(50, 24), Vector2i(100, 48))
	var dry := root.get_texture().get_image().get_region(crop)
	wet.button_pressed = true
	for frame in 4:
		await RenderingServer.frame_post_draw
	var darkened := root.get_texture().get_image().get_region(crop)
	var dark_pixels := 0
	for y in crop.size.y:
		for x in crop.size.x:
			if dry.get_pixel(x, y).get_luminance() - darkened.get_pixel(x, y).get_luminance() > 0.04:
				dark_pixels += 1
	assert(dark_pixels > 0, "Wet sand should darken the underlying preview terrain.")
