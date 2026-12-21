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
	controller.free()
	art.free()
	world.free()
	print("SHARED_OVERWORLD_LIGHTING_PASSED: shared state, late materials, rendered night, local light and indoor reset")
	quit()
