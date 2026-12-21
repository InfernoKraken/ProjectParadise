extends SceneTree

const Game = preload("res://world/main.gd")
const Cache = preload("res://world/static_art_projection_cache.gd")
const Bounds = preload("res://tools/map_editor/core/map_bounds.gd")
var game

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/jalovea_city_house_standard.json"))
	game = Game.new()
	game.world = Node3D.new()
	root.add_child(game.world)
	game.camera = Camera3D.new()
	game.world.add_child(game.camera)
	game.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	game.camera.size = 10.0
	game.camera.rotation_degrees = Vector3(-45, 0, 0)
	game.camera.position = Vector3(380, 7, 7)
	game.camera.current = true
	var origin: Vector3 = game._array_to_vector3(data.origin)
	game._add_map_blocks(origin, data.wall_blocks, "HouseWall", game.TEX_WALL_GENERIC, Color.WHITE, true)
	var npc := Area3D.new()
	game.world.add_child(npc)
	npc.position = origin + Vector3(0, 0, -3.0)
	npc.set_meta("visual_layer", 1)
	var foot: StaticBody3D = game._npc_foot_body()
	foot.position.y = game.NPC_FOOT_COLLISION_SIZE.y * 0.5
	npc.add_child(foot)
	await physics_frame
	await physics_frame
	var wall: StaticBody3D = game.world.get_node("HouseWallCollision")
	print("WALL_VERTICAL_SPAN=", wall.get_meta("elevation_span"), " NPC_FOOT_SPAN=(0, 0.3)")
	var fraction: float = game._npc_motion_fraction(npc, Vector3(0, 0, -3))
	print("WALL_NORTH_SWEEP_WITHOUT_MAP_CLAMP=", fraction)
	var map_bounds: Rect2 = Bounds.rect(data)
	var north_limit: float = map_bounds.position.y + game.NPC_FOOT_COLLISION_SIZE.z * 0.5
	var wall_front: float = data.wall_blocks[0][2] + data.wall_blocks[0][5] * 0.5
	print("AUTONOMOUS_NORTH_LIMIT=", north_limit, " WALL_FRONT=", wall_front, " GAP=", north_limit-wall_front)
	# Test a ground-reaching collider without changing the saved map.
	wall.position.y = 0.675
	(wall.get_child(0) as CollisionShape3D).shape.size.y = 1.35
	await physics_frame
	await physics_frame
	print("WALL_NORTH_SWEEP_WITH_GROUND_REACHING_COLLIDER=", game._npc_motion_fraction(npc, Vector3(0, 0, -3)))

	var stage := Node2D.new()
	root.add_child(stage)
	game.sort_root = stage
	var couch_texture: Texture2D = load("res://assets/overworld/indoor_couch_double.png")
	var couch: Node2D = game._create_sorted_sprite("Couch", couch_texture)
	var man: Node2D = game._create_sorted_sprite("Man", couch_texture)
	var couch_anchor := origin + Vector3(-2.25, 0, 1.5)
	var man_anchor := origin + Vector3(-2.75, 0, 1.5)
	var entry := {"sort_root": couch, "placement": couch_anchor, "height": 1.0}
	var signs := {"behind":0, "in_front":0, "equal":0}
	var extremes := Vector2(INF, -INF)
	var direct_projection_mismatches := 0
	var moved_man_behind := 0
	for index in 2000:
		game.camera.position = Vector3(380 + sin(index * 0.017) * 2.0, 7, 7 + sin(index * 0.023) * 4.0)
		var ppu: float = root.get_visible_rect().size.y / game.camera.size
		Cache.update(entry, game.camera, true, [game.camera.global_basis, game.camera.size], game.camera.unproject_position(Vector3.ZERO), ppu, func():
			game._update_sorted_art(couch, couch_anchor, couch_anchor, 1.0, ppu)
			return couch_anchor)
		game._update_sorted_art(man, man_anchor, man_anchor, 1.4, ppu)
		var difference := man.position.y - couch.position.y
		if game.camera.unproject_position(man_anchor).y != game.camera.unproject_position(couch_anchor).y: direct_projection_mismatches += 1
		if game.camera.unproject_position(man_anchor + Vector3(0,0,0.01)).y <= couch.position.y: moved_man_behind += 1
		extremes.x = minf(extremes.x, difference)
		extremes.y = maxf(extremes.y, difference)
		signs["behind" if difference < 0 else ("in_front" if difference > 0 else "equal")] += 1
	print("COUCH_TIED_ANCHOR_CAMERA_PAN=", signs, " SORT_Y_DELTA_RANGE=", extremes, " STATIC_REBUILDS=", entry.projection_rebuilds)
	print("CONTROL_DIRECT_PROJECTION_MISMATCHES=", direct_projection_mismatches, " CONTROL_MAN_MOVED_SOUTH_0_01_BEHIND=", moved_man_behind)
	stage.free()
	game.world.free()
	game.free()
	print("HOUSE_NPC_INVESTIGATION_COMPLETE")
	quit()


