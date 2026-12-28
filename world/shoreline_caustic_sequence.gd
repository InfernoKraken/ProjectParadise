extends RefCounted

const FRAME_COUNT := 32
const FRAME_SIZE := Vector2i(128, 128)
static var _sets: Dictionary = {}

static func load_sequence(path: String) -> Texture2DArray:
	if _sets.has(path):
		return _sets[path]
	if path.is_empty():
		return null
	var stem := path.get_file().get_basename()
	var sequenced := stem.begins_with("caust") and stem.length() == 7 and stem.substr(5).is_valid_int()
	var frames: Array[Image] = []
	for index in (FRAME_COUNT if sequenced else 1):
		var frame_path := path.get_base_dir().path_join("caust%02d.png" % index) if sequenced else path
		var frame: Image
		if frame_path.begins_with("res://"):
			if ResourceLoader.exists(frame_path, "Texture2D"):
				var source := load(frame_path) as Texture2D
				if source != null:
					frame = source.get_image()
		elif FileAccess.file_exists(frame_path):
			frame = Image.load_from_file(frame_path)
		if frame == null or frame.is_empty():
			push_warning("Could not load caustic frame %s. Using procedural caustics." % frame_path)
			_sets[path] = null
			return null
		if frame.is_compressed() and frame.decompress() != OK:
			_sets[path] = null
			return null
		frame.clear_mipmaps()
		frame.resize(FRAME_SIZE.x, FRAME_SIZE.y, Image.INTERPOLATE_BILINEAR)
		frame.convert(Image.FORMAT_R8)
		frame.generate_mipmaps()
		frames.append(frame)
	var sequence := Texture2DArray.new()
	if sequence.create_from_images(frames) != OK:
		_sets[path] = null
		return null
	_sets[path] = sequence
	return sequence

static func soften_still_water(image: Image) -> void:
	# Retain painted grain but compress the bright glints in the still source.
	var midtone := Color("#168e99")
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			var highlight := smoothstep(0.52, 0.92, color.get_luminance())
			var calm := color.lerp(midtone, 0.28 + 0.67 * highlight)
			calm.a = color.a
			image.set_pixel(x, y, calm)

static func blend_water_glisten(frame: Image, still: Image, strength: float) -> void:
	if still == null or still.is_empty():
		return
	if still.get_size() != frame.get_size():
		still = still.duplicate()
		still.resize(frame.get_width(), frame.get_height(), Image.INTERPOLATE_NEAREST)
	for y in frame.get_height():
		for x in frame.get_width():
			frame.set_pixel(x, y, still.get_pixel(x, y).lerp(frame.get_pixel(x, y), strength))

static func apply_to(material: ShaderMaterial, sequence: Texture2DArray) -> void:
	material.set_shader_parameter("caustic_frame_count", sequence.get_layers() if sequence != null else 0)
	if sequence != null:
		material.set_shader_parameter("caustic_frames", sequence)
