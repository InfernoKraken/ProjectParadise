extends SceneTree

const Game := preload("res://world/main.gd")
const Cache := preload("res://world/static_art_projection_cache.gd")
const View := preload("res://world/terrain_camera_view.gd")
const MAP_PATH := "res://data/maps/jalovea_city_house_standard.json"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
	var game := Game.new()
	game.world = Node3D.new()
	root.add_child(game.world)
	var origin: Vector3 = game._array_to_vector3(data.origin)
	game._add_map_blocks(origin, data.wall_blocks, "HouseWall", game.TEX_WALL_GENERIC, Color.WHITE, true)
	var npc := Area3D.new()
	game.world.add_child(npc)
	npc.position = origin + Vector3(0, 0, -3)
	npc.set_meta("visual_layer", 1)
	var foot: StaticBody3D = game._npc_foot_body()
	foot.position.y = game.NPC_FOOT_COLLISION_SIZE.y * 0.5
	npc.add_child(foot)
	await physics_frame
	await physics_frame
	var wall: StaticBody3D = game.world.get_node("HouseWallCollision")
	var span: Vector2 = wall.get_meta("elevation_span")
	assert(absf(span.x) < 0.00001 and is_equal_approx(span.y, 1.35), "House wall must reach the ground and retain its original top")
	var fraction: float = game._npc_motion_fraction(npc, Vector3(0, 0, -3))
	assert(fraction > 0 and fraction < 1, "Wall must stop an NPC independently of the room bounds")
	assert(is_equal_approx(game._npc_motion_fraction(npc, Vector3(0, 0, 0.5)), 1.0), "Wall must leave the room floor walkable")
	print("HOUSE_WALL_COLLISION_PASSED: span=", span, " north_sweep=", fraction)

	game.camera = Camera3D.new()
	game.world.add_child(game.camera)
	game.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	game.camera.size = 10
	game.camera.rotation_degrees = Vector3(-45, 0, 0)
	game.camera.current = true
	var stage := Node2D.new()
	stage.y_sort_enabled = true
	root.add_child(stage)
	game.sort_root = stage
	var couch_data: Dictionary = data.objects.filter(func(object): return object.type == "asset.indoor_couch_double")[0]
	var man_data: Dictionary = data.npcs.filter(func(record): return int(record.id) == 6)[0]
	var couch_anchor: Vector3 = origin + game._array_to_vector3(couch_data.position)
	var man_anchor: Vector3 = origin + game._array_to_vector3(man_data.position)
	assert(man_anchor.z == couch_anchor.z, "Regression must exercise the authored equal-depth placement")
	var texture: Texture2D = load(couch_data.asset_path)
	var couch: Node2D = game._create_sorted_sprite("Couch", texture)
	var man: Node2D = game._create_sorted_sprite("Man", texture)
	var entry := {"sort_root": couch, "placement": couch_anchor, "height": couch_data.height}
	var visual: Sprite2D = couch.get_node("Visual")
	game.camera.position = origin + Vector3(0, 7, 7)
	_update_couch(game, entry, couch_anchor)
	var pan_bounds := root.get_visible_rect().grow(View.PRELOAD_MARGIN_PIXELS)
	for index in 2000:
		game.camera.position = origin + Vector3(sin(index * 0.017) * 2, 7, 7 + sin(index * 0.023) * 4)
		Cache.pan(entry, game.camera, pan_bounds, game.camera.unproject_position(Vector3.ZERO))
		var ppu: float = root.get_visible_rect().size.y / game.camera.size
		game._update_sorted_art(man, man_anchor, man_anchor, 1.4, ppu)
		assert(man.position.y == couch.position.y, "Equal-depth actors and cached furniture must remain exactly tied while panning")
		for depth in [-0.01, 0.01]:
			var nearby := man_anchor + Vector3(0, 0, depth)
			game._update_sorted_art(man, nearby, nearby, 1.4, ppu)
			assert(signf(man.position.y - couch.position.y) == signf(depth), "Real depth differences must preserve normal occlusion")
	assert(int(entry.projection_rebuilds) == 1, "Camera pans must continue reusing cached artwork geometry")
	var geometry := visual.transform
	game.camera.position.x += 100
	Cache.pan(entry, game.camera, pan_bounds, game.camera.unproject_position(Vector3.ZERO))
	assert(not couch.visible, "Offscreen art must still be culled")
	game.camera.position.x -= 100
	Cache.pan(entry, game.camera, pan_bounds, game.camera.unproject_position(Vector3.ZERO))
	assert(couch.visible and int(entry.projection_rebuilds) == 1 and visual.transform == geometry, "Visibility re-entry must reuse artwork geometry")
	game.camera.size = 8
	_update_couch(game, entry, couch_anchor)
	assert(int(entry.projection_rebuilds) == 2, "Zoom must invalidate artwork geometry")
	game._update_sorted_art(man, man_anchor, man_anchor, 1.4, root.get_visible_rect().size.y / game.camera.size)
	assert(man.position.y == couch.position.y, "Depth ties must remain stable after zoom")
	print("HOUSE_EQUAL_DEPTH_SORT_PASSED: 2000 pans, front/back occlusion, culling, re-entry, zoom; pan rebuilds=1")
	stage.free()
	game.world.free()
	game.free()
	print("HOUSE_NPC_COLLISION_SORT_PASSED")
	quit()

func _update_couch(game: Node, entry: Dictionary, anchor: Vector3) -> void:
	var geometry_key: Array = View.signature(game.camera)
	geometry_key[1] = game.camera.global_basis
	var ppu: float = root.get_visible_rect().size.y / game.camera.size
	Cache.update(entry, game.camera, true, geometry_key, game.camera.unproject_position(Vector3.ZERO), ppu, func():
		game._update_sorted_art(entry.sort_root, anchor, anchor, float(entry.height), ppu)
		return anchor)
