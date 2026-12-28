extends Node2D

const WallClip := preload("res://core/wall_water_clip.gd")

var defaults: Resource
var _field: Script
var _canonical: Script
var _terrain: Script
var cage_schema: Script
var _cages: RefCounted
var _cage_records: Array = []
var _shader: Shader
var _sand: Texture2D
var _water: Texture2D
var _still_water: Texture2D
var _reduced_water: AnimatedTexture
var _offshore_strength := -1.0
var _submerged: Texture2D
var _caustics: Script
var _project_root: String
var _caustic_frames: Texture2DArray
var _texture_for: Callable
var _timer: Timer
var _topology: Dictionary
var _shore: RefCounted
var _profile: Resource
var _coverage := Vector2.ZERO
var _map_origin := Vector2.ZERO
var _built := false

func configure(project_root: String, sand: Texture2D, water: Texture2D, texture_for: Callable) -> void:
	_sand = sand
	_water = water
	_texture_for = texture_for
	_caustics = load(project_root.path_join("world/shoreline_caustic_sequence.gd"))
	_project_root = project_root
	defaults = load(project_root.path_join("world/shoreline_wave_profile.gd")).new()
	_field = load(project_root.path_join("world/shoreline_wave_field.gd"))
	_canonical = load(project_root.path_join("world/canonical_shoreline.gd"))
	_terrain = load(project_root.path_join("world/terrain_transition_resolver.gd"))
	cage_schema = load(project_root.path_join("world/coastline_cages.gd"))
	# The standalone editor cannot resolve the gameplay project's res:// includes.
	_shader = Shader.new()
	_shader.code = "shader_type canvas_item;\n" + FileAccess.get_file_as_string(
		project_root.path_join("world/shoreline_wave_common.gdshaderinc")) + """
uniform vec2 map_origin;
varying vec2 world_xz;
void vertex() {
	world_xz = VERTEX + map_origin;
}
void fragment() {
	COLOR = shoreline_color(UV, world_xz, TIME, 1.0);
}
"""
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = 0.12
	_timer.timeout.connect(_rebuild)
	add_child(_timer)

func set_map(data: Dictionary) -> void:
	var topology := {}
	for key in ["size", "map_size", "bounds_center", "base_terrain_type", "terrain_tiles", "_habitat_floor_clip"]:
		if data.has(key):
			topology[key] = data[key]
	var objects: Array = data.get("objects", []) if data.get("objects", []) is Array else []
	var walls: Array = []
	for object: Variant in objects:
		if object is Dictionary and object.get("type", "") == "wall.fence":
			walls.append({"type": "wall.fence", "points": object.get("points", []),
				"disabled_segments": object.get("disabled_segments", [])})
		elif object is Dictionary and object.get("type", "") == "structure.canal_lock":
			walls.append({"type": "structure.canal_lock", "position": object.get("position", []),
				"size": object.get("size", []), "rotation_degrees": object.get("rotation_degrees", 0.0)})
	topology["objects"] = walls
	if _topology != topology:
		_topology = topology.duplicate(true)
		_shore = null
		_built = false
		_coverage = Vector2.ZERO
		_clear_chunks()
	var origin: Variant = data.get("origin", [])
	var map_origin := Vector2(float(origin[0]), float(origin[2])) if origin is Array and origin.size() >= 3 else Vector2.ZERO
	_map_origin = map_origin
	var cages: Variant = data.get(cage_schema.MAP_KEY, [])
	_cage_records = cages if cages is Array else []
	set_settings(data.get(defaults.MAP_KEY, {}))

func set_cages(records: Array, settings: Variant) -> void:
	_cage_records = records
	set_settings(settings)

func set_settings(settings: Variant) -> void:
	_profile = defaults.with_settings(settings)
	var path: String = _profile.caustic_texture
	_caustic_frames = null
	if _profile.caustics_enabled and _profile.caustics_use_texture and not path.is_empty():
		_caustic_frames = _caustics.load_sequence(_project_root.path_join(path.trim_prefix("res://")))
	_submerged = _texture_for.call(_profile.submerged_sand_texture.trim_prefix("res://"))
	if _submerged == null:
		_submerged = _sand
	_cages = cage_schema.new(_cage_records, _profile)
	var reach: Vector2 = _cages.reach
	visible = reach != Vector2.ZERO
	_update_materials()
	if visible and (not _built or reach.x > _coverage.x or reach.y > _coverage.y):
		_timer.start()
	else:
		_timer.stop()

func water_texture() -> Texture2D:
	if _profile == null:
		return _water
	if not _profile.legacy_water_glisten_enabled or _profile.offshore_glisten_intensity == 0.0:
		return _still_water_texture()
	var animated := _water as AnimatedTexture
	var strength: float = _profile.offshore_glisten_intensity
	if animated == null or strength == 1.0:
		return _water
	if _offshore_strength != strength:
		var still := _still_water_texture()
		var pixels := still.get_image()
		_reduced_water = AnimatedTexture.new()
		_reduced_water.frames = animated.frames
		for index in animated.frames:
			var frame := animated.get_frame_texture(index).get_image()
			_caustics.blend_water_glisten(frame, pixels, strength)
			_reduced_water.set_frame_texture(index, ImageTexture.create_from_image(frame))
			_reduced_water.set_frame_duration(index, animated.get_frame_duration(index))
		_reduced_water.current_frame = animated.current_frame
		_offshore_strength = strength
	return _reduced_water

func _still_water_texture() -> Texture2D:
	if _still_water == null:
		var source: Texture2D = _texture_for.call("assets/overworld/tile_water_generic.png")
		if source == null:
			return _water
		var pixels := source.get_image()
		_caustics.soften_still_water(pixels)
		_still_water = ImageTexture.create_from_image(pixels)
	return _still_water

func _update_materials() -> void:
	for child in get_children():
		if child is MeshInstance2D:
			_profile.apply_to(child.material)
			_caustics.apply_to(child.material, _caustic_frames)
			child.material.set_shader_parameter("shore_water", water_texture())
			child.material.set_shader_parameter("shore_still_water", _still_water_texture())
			child.material.set_shader_parameter("shore_submerged_sand", _submerged)
			_cages.apply_to(child.material, _map_origin)
			child.material.set_shader_parameter("map_origin", _map_origin)

func _clear_chunks() -> void:
	for child in get_children():
		if child is MeshInstance2D:
			remove_child(child)
			child.queue_free()

func _rebuild() -> void:
	if not visible:
		return
	if _shore == null:
		var region := _topology.duplicate(false)
		region["_terrain_grid"] = _terrain.terrain_grid(region)
		_shore = _canonical.new(region, WallClip)
	_clear_chunks()
	var reach: Vector2 = _cages.reach
	# Keep already baked reach when reducing one side and expanding the other.
	_coverage = _coverage.max(reach)
	_built = true
	var clearance: Callable = _shore.barrier_sampler()
	for batch: Dictionary in _field.build(_shore.segments, _shore.side_at, _coverage, clearance):
		var used: Rect2i = batch.used
		var padded := used.grow(1)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for pixel: Vector2i in [used.position, Vector2i(used.end.x, used.position.y), used.end,
				used.position, used.end, Vector2i(used.position.x, used.end.y)]:
			var local: Vector2 = _field.map_point(pixel)
			surface.set_uv(Vector2(pixel - padded.position) / Vector2(padded.size))
			surface.add_vertex(Vector3(local.x, local.y, 0.0))
		var chunk := MeshInstance2D.new()
		chunk.mesh = surface.commit()
		var material := ShaderMaterial.new()
		material.shader = _shader
		material.set_shader_parameter("shore_distance", ImageTexture.create_from_image(batch.image))
		material.set_shader_parameter("shore_sand", _sand)
		material.set_shader_parameter("shore_has_barriers", clearance.is_valid())
		chunk.material = material
		add_child(chunk)
	_update_materials()
