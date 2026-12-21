extends SceneTree

class CountingResolver extends "res://world/npc_visual_resolver.gd":
	var resolutions := 0
	func source_path(type: String, sprite: String, facing: String) -> String:
		resolutions += 1
		return super.source_path(type, sprite, facing)

func _initialize() -> void:
	var resolver := CountingResolver.new(ProjectSettings.globalize_path("res://"))
	for type in ["human", "vehicle", "fakemon"]:
		var sprite := "Young Woman" if type == "human" else ("Tug" if type == "vehicle" else String(resolver.species.keys()[0]))
		for facing in resolver.FACINGS:
			for pose in [-1, 0, 1, 2, 3]:
				var texture := resolver.texture_for(type, sprite, facing, pose)
				assert(texture != null)
				var count := resolver.resolutions
				for repeat in 30:
					assert(resolver.texture_for(type, sprite, facing, pose) == texture)
				assert(resolver.resolutions == count, "Cached pose revalidated source files")
	# All walking-frame numbers use the same vehicle moving texture.
	assert(resolver.texture_for("vehicle", "Tug", "left", 0) == resolver.texture_for("vehicle", "Tug", "left", 12))
	print("NPC_POSE_CACHE_PASSED: cached poses skip source validation for humans, vehicles and Fakemon")
	quit()
