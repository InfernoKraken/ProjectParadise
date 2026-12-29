extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var clock := root.get_node("WorldClock")
	clock.paused = true
	clock.set_time(20)
	var controller := preload("res://world/day_night_controller.gd").new()
	root.add_child(controller)
	controller.setup(clock,null)
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10
	camera.position = Vector3(0,18,18)
	camera.look_at(Vector3.ZERO)
	var art := Node2D.new()
	root.add_child(art)
	var image := Image.create(48,48,false,Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var texture := ImageTexture.create_from_image(image)
	var center := camera.unproject_position(Vector3.ZERO)
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = center
	art.add_child(sprite)
	controller.update_overworld_lights(camera,art,[])
	assert(controller.shared_light_values.size() == 4)
	_check_world_registration(controller, camera, art, world, texture)
	var local_light := {"position": Vector3.ZERO, "radius": 2.0}
	var light_texture := controller.light_texture
	var light_rid := light_texture.get_rid()
	var capacity := light_texture.get_width()
	controller.update_overworld_lights(camera, art, [local_light, local_light])
	assert(controller.light_texture == light_texture and light_texture.get_width() == capacity)
	controller.update_overworld_lights(camera, art, [local_light])
	assert(controller.light_texture == light_texture and controller.light_count == 1)
	var many_lights: Array = []
	many_lights.resize(capacity + 1)
	many_lights.fill(local_light)
	controller.update_overworld_lights(camera, art, many_lights)
	assert(controller.light_count == many_lights.size() and light_texture.get_width() >= many_lights.size())
	assert(controller.light_texture == light_texture and light_texture.get_rid() == light_rid)
	controller.update_overworld_lights(camera, art, [])
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var dark := root.get_texture().get_image().get_pixelv(Vector2i(center))
		assert(dark.get_luminance() < 0.8)
		# A material created after publication inherits current lighting without
		# receiving individual light/tint uniform assignments.
		var late := Sprite2D.new()
		late.texture = texture
		late.position = center + Vector2(80,0)
		var late_material := ShaderMaterial.new()
		late_material.shader = controller.CANVAS_LIGHT_SHADER
		late.material = late_material
		art.add_child(late)
		await RenderingServer.frame_post_draw
		var late_color := root.get_texture().get_image().get_pixelv(Vector2i(late.position))
		assert(absf(late_color.get_luminance()-dark.get_luminance()) < 0.03)
		controller.update_overworld_lights(camera,art,[{"position":Vector3.ZERO,"radius":2.0}])
		await RenderingServer.frame_post_draw
		var lit := root.get_texture().get_image().get_pixelv(Vector2i(center))
		assert(lit.get_luminance() > dark.get_luminance()+0.1)
		controller.set_map_type("Indoor")
		controller.update_overworld_lights(camera,art,[])
		await RenderingServer.frame_post_draw
		var indoor := root.get_texture().get_image().get_pixelv(Vector2i(center))
		assert(indoor.get_luminance() > 0.95)
		assert(controller.shared_light_values.overworld_light_count == 0)
		var submerged := Sprite2D.new()
		submerged.texture = texture
		submerged.position = center - Vector2(80, 0)
		submerged.set_meta("overworld_submerged", true)
		art.add_child(submerged)
		controller.update_overworld_lights(camera, art, [])
		await RenderingServer.frame_post_draw
		var rendered := root.get_texture().get_image()
		var tinted := rendered.get_pixelv(Vector2i(submerged.position))
		assert(tinted.b > tinted.r + 0.08 and tinted.get_luminance() < indoor.get_luminance())
		assert(rendered.get_pixelv(Vector2i(center)) == indoor)
		assert(submerged.material == controller.submerged_material)
		controller.set_canvas_light_source(submerged, true)
		assert(submerged.material == controller.submerged_emissive_material)
		controller.set_canvas_light_source(submerged, false)
		assert(submerged.material == controller.submerged_material)
	controller.free()
	art.free()
	world.free()
	print("SHARED_OVERWORLD_LIGHTING_PASSED: shared state, late materials, rendered night, local light and indoor reset")
	quit()


func _check_world_registration(controller: DayNightController, camera: Camera3D, art: Node2D, world: Node3D, texture: Texture2D) -> void:
	var sprite := Sprite3D.new()
	sprite.position.x = 100.0
	sprite.texture = texture
	world.add_child(sprite)
	sprite.add_to_group("day_night_world_sprites")
	var terrain := MeshInstance3D.new()
	terrain.material_override = StandardMaterial3D.new()
	terrain.add_to_group("day_night_terrain")
	world.add_child(terrain)
	controller.update_overworld_lights(camera, art, [])
	var material := sprite.material_override as ShaderMaterial
	assert(material != null and material.get_shader_parameter("albedo_texture") == texture)
	assert(terrain.material_override is ShaderMaterial)

	var next_texture := ImageTexture.create_from_image(texture.get_image())
	sprite.texture = next_texture
	assert(material.get_shader_parameter("albedo_texture") == next_texture)
	sprite.hide()
	sprite.texture = texture
	assert(material.get_shader_parameter("albedo_texture") == next_texture)
	sprite.show()
	assert(material.get_shader_parameter("albedo_texture") == texture)

	var generation := controller.material_update_generation
	var unrelated := MeshInstance3D.new()
	world.add_child(unrelated)
	controller.update_overworld_lights(camera, art, [])
	assert(controller.material_update_generation == generation and sprite.material_override == material)
	unrelated.free()
	terrain.free()
	sprite.free()
