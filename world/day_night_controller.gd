class_name DayNightController
extends Node

const INDOOR_MAP_TYPE := "Indoor"
const INITIAL_LIGHT_CAPACITY := 16

const CANVAS_LIGHT_SHADER := preload("res://world/overworld_light_canvas.gdshader")
const TERRAIN_LIGHT_SHADER := preload("res://world/overworld_light_terrain.gdshader")
const WaterDecoration := preload("res://world/water_decoration.gd")

var canvas_light_material := ShaderMaterial.new()
var wading_material := ShaderMaterial.new()
var emissive_material := ShaderMaterial.new()
var submerged_material := ShaderMaterial.new()
var submerged_emissive_material := ShaderMaterial.new()
var light_texture: ImageTexture
var light_data_image: Image
var light_count := 0
var terrain_material_cache: Dictionary = {}
var material_update_generation := 0
var clock: Node
var world_environment: Environment
var canvas_modulate: CanvasModulate
var color_curve := Gradient.new()
var current_map_type := "Rainforest"
var pending_world_lighting: Array[Node3D] = []
var canvas_lighting_root: Node
var pending_canvas_lighting: Array[CanvasItem] = []
var last_lighting_state: Array = []
var last_tint_state: Array = []
var shared_light_values: Dictionary = {}

func _on_lighting_node_added(node: Node) -> void:
	if node is MeshInstance3D or node is Sprite3D:
		pending_world_lighting.append(node)
	if node is CanvasItem and is_instance_valid(canvas_lighting_root) and canvas_lighting_root.is_ancestor_of(node):
		pending_canvas_lighting.append(node)


func _ready() -> void:
	get_tree().node_added.connect(_on_lighting_node_added)
	canvas_light_material.shader = CANVAS_LIGHT_SHADER
	wading_material.shader = CANVAS_LIGHT_SHADER
	wading_material.set_shader_parameter("wading_enabled", true)
	emissive_material.shader = CANVAS_LIGHT_SHADER
	emissive_material.set_shader_parameter("light_source", true)
	# Shared materials avoid allocating an instance-uniform slot for every
	# sorted sprite, including sprites that never receive a water tint.
	submerged_material.shader = CANVAS_LIGHT_SHADER
	submerged_material.set_shader_parameter("water_tint", WaterDecoration.SURFACE_TINT)
	submerged_emissive_material.shader = CANVAS_LIGHT_SHADER
	submerged_emissive_material.set_shader_parameter("water_tint", WaterDecoration.SURFACE_TINT)
	submerged_emissive_material.set_shader_parameter("light_source", true)
	color_curve.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	color_curve.offsets = PackedFloat32Array([0.0, 5.0/24.0, 6.0/24.0, 8.0/24.0, 12.0/24.0, 17.0/24.0, 19.0/24.0, 20.0/24.0, 1.0])
	color_curve.colors = PackedColorArray([
		Color("#58618f"), Color("#778bb1"), Color("#e6a594"),
		Color("#fffdf4"), Color("#fff4df"), Color("#ffd49b"),
		Color("#b47f9f"), Color("#7382a5"), Color("#58618f")
	])
	canvas_modulate = CanvasModulate.new()
	canvas_modulate.name = "DayNightCanvasModulate"
	add_child(canvas_modulate)
	# Reserve the small light texture at setup so the first camera pan can add lights in place.
	light_data_image = Image.create(INITIAL_LIGHT_CAPACITY, 1, false, Image.FORMAT_RGBAF)
	light_texture = ImageTexture.create_from_image(light_data_image)
	for group in ["day_night_terrain", "day_night_world_sprites"]:
		for node in get_tree().get_nodes_in_group(group):
			if node is Node3D:
				pending_world_lighting.append(node)
	_apply_visuals()

func setup(world_clock: Node, environment: Environment) -> void:
	clock = world_clock
	world_environment = environment
	_apply_visuals()


func set_map_type(map_type: String) -> void:
	current_map_type = map_type
	_apply_visuals()

func is_day_night_enabled() -> bool:
	return current_map_type != INDOOR_MAP_TYPE

func sampled_color(day_progress: float) -> Color:
	return color_curve.sample(fposmod(day_progress, 1.0))

func _apply_visuals() -> void:
	if canvas_modulate == null:
		return
	for node in pending_world_lighting:
		if is_instance_valid(node) and node.is_inside_tree():
			_install_world_lighting(node)
	pending_world_lighting.clear()
	var enabled := is_day_night_enabled()
	var tint := sampled_color(float(clock.get_day_progress())) if enabled and clock != null else Color.WHITE
	var quantized := Color(snappedf(tint.r,1.0/255.0),snappedf(tint.g,1.0/255.0),snappedf(tint.b,1.0/255.0),tint.a)
	var tint_state := [quantized, enabled, world_environment]
	if tint_state != last_tint_state:
		last_tint_state = tint_state
		canvas_modulate.color = quantized
		if world_environment != null:
			world_environment.ambient_light_color = tint
			world_environment.background_color = tint * Color("#17321f") if enabled else Color("#17321f")
	var state := [quantized,enabled,light_count,light_texture,get_viewport().get_visible_rect().size]
	if state == last_lighting_state:
		return
	last_lighting_state = state
	material_update_generation += 1
	_publish_shared_lighting(tint)


# 3D visuals bypass CanvasModulate and use the shared shader state instead.
func _install_world_lighting(node: Node3D) -> void:
	if node is MeshInstance3D and node.is_in_group("day_night_terrain") and node.material_override is StandardMaterial3D:
		var original: StandardMaterial3D = node.material_override
		var key := [original.albedo_texture, original.albedo_color, original.uv1_scale, original.uv1_offset]
		var material: ShaderMaterial = terrain_material_cache.get(key)
		if material == null:
			material = ShaderMaterial.new()
			material.shader = TERRAIN_LIGHT_SHADER
			material.set_shader_parameter("albedo_texture", original.albedo_texture)
			material.set_shader_parameter("base_color", original.albedo_color)
			material.set_shader_parameter("uv_scale", Vector2(original.uv1_scale.x, original.uv1_scale.y))
			material.set_shader_parameter("uv_offset", Vector2(original.uv1_offset.x, original.uv1_offset.y))
			terrain_material_cache[key] = material
		node.material_override = material
	elif node is Sprite3D and node.is_in_group("day_night_world_sprites"):
		var sync_texture := _sync_world_sprite_texture.bind(node)
		if not node.texture_changed.is_connected(sync_texture):
			node.texture_changed.connect(sync_texture)
			node.visibility_changed.connect(sync_texture)
		var material := node.material_override as ShaderMaterial
		if material == null or material.shader != TERRAIN_LIGHT_SHADER:
			material = ShaderMaterial.new()
			material.shader = TERRAIN_LIGHT_SHADER
			material.set_shader_parameter("base_color", node.modulate)
			material.set_shader_parameter("billboard_enabled", node.billboard == BaseMaterial3D.BILLBOARD_ENABLED)
			node.material_override = material
		material.set_shader_parameter("albedo_texture", node.texture)


func _sync_world_sprite_texture(sprite: Sprite3D) -> void:
	# Hidden 3D proxies get the current texture when they become visible.
	if sprite.visible and sprite.material_override is ShaderMaterial:
		sprite.material_override.set_shader_parameter("albedo_texture", sprite.texture)


# Called after the world projects its sorted art, so camera movement and NPC poses
# are reflected in this frame's light field. No persistent terrain state is changed.
func update_overworld_lights(camera: Camera3D, art_root: Node2D, sources: Array) -> void:
	var image := light_data_image
	var grew := image.get_width() < sources.size()
	var image_changed := grew
	if grew:
		# Grow with headroom for denser maps. Shaders only read light_count texels.
		var capacity := maxi(sources.size(), image.get_width() * 2)
		image = Image.create(capacity, 1, false, Image.FORMAT_RGBAF)
	var pixels_per_unit := get_viewport().get_visible_rect().size.y / camera.size
	light_count = sources.size() if is_day_night_enabled() else 0
	for index in sources.size():
		var source: Dictionary = sources[index]
		var center := camera.unproject_position(source.position)
		var radius := maxf(0.001, float(source.radius)) * pixels_per_unit
		var value := Color(center.x, center.y, radius, radius * 0.72)
		if image.get_pixel(index, 0) != value:
			image.set_pixel(index, 0, value)
			image_changed = true
	light_data_image = image
	if grew:
		light_texture.set_image(image)
	elif image_changed:
		light_texture.update(image)
	_apply_visuals()
	if canvas_lighting_root != art_root:
		canvas_lighting_root = art_root
		_install_canvas_lighting_tree(art_root)
	else:
		for item in pending_canvas_lighting:
			if is_instance_valid(item) and art_root.is_ancestor_of(item):
				_install_canvas_lighting(item)
	pending_canvas_lighting.clear()

func set_canvas_light_source(item: CanvasItem, emits: bool) -> void:
	if item.get_meta("overworld_light_source", false) != emits:
		item.set_meta("overworld_light_source", emits)
	var material := emissive_material if emits else canvas_light_material
	if item.get_meta("overworld_submerged", false):
		material = submerged_emissive_material if emits else submerged_material
	elif not emits and item.get_meta("overworld_wading", false):
		material = wading_material
	if item.material != material:
		item.material = material

func _install_canvas_lighting_tree(node: Node) -> void:
	if node is CanvasItem:
		_install_canvas_lighting(node)
	for child in node.get_children():
		_install_canvas_lighting_tree(child)


func _install_canvas_lighting(item: CanvasItem) -> void:
	if item.get_meta("overworld_light_source", false):
		set_canvas_light_source(item, true)
	elif item.material is ShaderMaterial and item.material.shader.resource_path == "res://world/platform_rail_occlusion.gdshader":
		return # Rail materials consume the same shared light field.
	elif item.material == null or item.material == emissive_material or item.get_meta("overworld_submerged", false):
		set_canvas_light_source(item, false)

func apply_world_material_lighting(_material: ShaderMaterial) -> void:
	var tint := sampled_color(float(clock.get_day_progress())) if is_day_night_enabled() and clock != null else Color.WHITE
	_publish_shared_lighting(tint)

func _publish_shared_lighting(tint: Color) -> void:
	# Daylight and the light field belong to the world, not individual materials.
	# A color change must not fan out across thousands of material updates.
	var quantized := Color(snappedf(tint.r, 1.0 / 255.0), snappedf(tint.g, 1.0 / 255.0), snappedf(tint.b, 1.0 / 255.0), tint.a)
	var values := {"overworld_night_tint": quantized, "overworld_light_count": light_count}
	if light_texture != null:
		values["overworld_light_data"] = light_texture
	if is_inside_tree():
		values["overworld_viewport_size"] = get_viewport().get_visible_rect().size
	for key: String in values:
		if not shared_light_values.has(key) or shared_light_values[key] != values[key]:
			RenderingServer.global_shader_parameter_set(key, values[key])
	shared_light_values = values
