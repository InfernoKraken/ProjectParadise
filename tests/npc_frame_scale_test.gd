extends SceneTree

const Library := preload("res://world/npc_sprite_library.gd")
const Resolver := preload("res://world/npc_visual_resolver.gd")

func _initialize() -> void:
	# Different cell sizes/padding must produce the same visible height and feet.
	var reference := Image.create(80, 120, false, Image.FORMAT_RGBA8)
	reference.fill_rect(Rect2i(20, 10, 40, 100), Color.WHITE)
	var pose := Image.create(100, 160, false, Image.FORMAT_RGBA8)
	pose.fill_rect(Rect2i(10, 20, 80, 80), Color.WHITE)
	var normalized := Library._normalize_frame(pose, reference)
	assert(normalized.get_size() == Vector2i(100, 120), "Wide pose must not be clipped")
	assert(normalized.get_used_rect() == Rect2i(0, 10, 100, 100), "Preserve aspect ratio, visible height and foot padding")
	var resolver := Resolver.new(ProjectSettings.globalize_path("res://"))
	var preview := Image.create(4 * 220, 2 * 350, false, Image.FORMAT_RGBA8)
	preview.fill(Color("333333"))
	for sprite: String in resolver.sprites("human"):
		var idle := resolver.texture_for("human", sprite, "down")
		assert(idle != null)
		var expected := idle.get_image().get_used_rect()
		for facing: String in resolver.FACINGS:
			for frame in range(-1, Library.walk_frame_count(sprite)):
				var texture := resolver.texture_for("human", sprite, facing, frame)
				assert(texture != null)
				var bounds := texture.get_image().get_used_rect()
				assert(texture.get_height() == idle.get_height(), "%s: canvas height changed" % sprite)
				assert(absi(bounds.size.y - expected.size.y) <= 1, "%s/%s/%d: visible height changed" % [sprite, facing, frame])
				assert(absi(bounds.end.y - expected.end.y) <= 1, "%s/%s/%d: foot anchor changed" % [sprite, facing, frame])
				assert(resolver.texture_for("human", sprite, facing, frame) == texture, "Pose must stay cached")
				var editor := Library.texture_for(sprite, facing, frame, ProjectSettings.globalize_path("res://"))
				assert(editor != null and editor.get_height() == texture.get_height())
				assert(absi(editor.get_image().get_used_rect().size.y - bounds.size.y) <= 1, "Editor/runtime normalization differs")
				if sprite == "Young Man" and frame in [-1, 1]:
					var column := resolver.FACINGS.find(facing)
					var row := 0 if frame == -1 else 1
					preview.blit_rect(texture.get_image(), Rect2i(Vector2i.ZERO, texture.get_size()), Vector2i(column * 220, row * 350))
	preview.save_png("res://.godot/npc_scale_preview.png")
	print("NPC_FRAME_SCALE_PASSED: all human idle/walk poses keep visible height and foot anchor; editor/runtime and cache verified")
	quit()
