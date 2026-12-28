extends RefCounted

const Profile := preload("res://world/shoreline_wave_profile.gd")
const Field := preload("res://world/shoreline_wave_field.gd")
const Cages := preload("res://world/coastline_cages.gd")
const ShaderCode := preload("res://world/shoreline_wave.gdshader")
const TerrainTextures := preload("res://world/terrain_transition_texture_cache.gd")
const Caustics := preload("res://world/shoreline_caustic_sequence.gd")
# Above painted transitions and below sorted sprite art.
const HEIGHT := 0.44

static func build(segments: Array[PackedVector2Array], side_at: Callable, profile: Profile, cages: Cages = null,
		origin := Vector2.ZERO, clearance_at := Callable()) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var reach := profile.coverage() if cages == null else cages.reach
	if reach == Vector2.ZERO:
		return result
	var sand := TerrainTextures.base_texture("sand")
	var water := TerrainTextures.base_texture("water", profile.legacy_water_glisten_enabled, profile.offshore_glisten_intensity)
	var still_water := TerrainTextures.base_texture("water", false)
	var caustic_frames := Caustics.load_sequence(profile.caustic_texture) if profile.caustics_enabled and profile.caustics_use_texture else null
	var bed := sand
	if not profile.submerged_sand_texture.is_empty() and ResourceLoader.exists(profile.submerged_sand_texture, "Texture2D"):
		var custom := load(profile.submerged_sand_texture) as Texture2D
		if custom != null:
			bed = custom
	for batch in Field.build(segments, side_at, reach, clearance_at):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var padded: Rect2i = batch.used.grow(1)
		for patch: Rect2i in batch.patches:
			_append_patch(surface, patch, padded)
		var chunk: Vector2i = batch.chunk
		var node := MeshInstance3D.new()
		node.name = "ShorelineWave_%d_%d" % [chunk.x, chunk.y]
		node.mesh = surface.commit()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = ShaderCode
		material.render_priority = 1
		material.set_shader_parameter("shore_distance", ImageTexture.create_from_image(batch.image))
		material.set_shader_parameter("shore_sand", sand)
		material.set_shader_parameter("shore_submerged_sand", bed)
		material.set_shader_parameter("shore_water", water)
		material.set_shader_parameter("shore_still_water", still_water)
		material.set_shader_parameter("shore_has_barriers", clearance_at.is_valid())
		material.set_shader_parameter("shoreline_origin", origin)
		profile.apply_to(material)
		Caustics.apply_to(material, caustic_frames)
		if cages != null:
			cages.apply_to(material, origin)
		node.material_override = material
		node.set_meta("affects_collision", false)
		node.set_meta("affects_elevation", false)
		result.append(node)
	return result

static func _append_patch(surface: SurfaceTool, rect: Rect2i, padded: Rect2i) -> void:
	var first := rect.position
	var last := rect.end
	var top_right := Vector2i(last.x, first.y)
	var bottom_left := Vector2i(first.x, last.y)
	for pixel: Vector2i in [first, top_right, last, first, last, bottom_left]:
		var point := Field.map_point(pixel)
		surface.set_uv(Vector2(pixel - padded.position) / Vector2(padded.size))
		surface.add_vertex(Vector3(point.x, HEIGHT, point.y))
