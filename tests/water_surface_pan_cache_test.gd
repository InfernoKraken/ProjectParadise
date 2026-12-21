extends SceneTree

const View := preload("res://world/terrain_camera_view.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# The integer range must exactly match the previous inclusive intersections,
	# including fractional origins and views whose edges touch a tile boundary.
	for origin in [Vector3.ZERO, Vector3(3.25,0,-2.75)]:
		for view in [Rect2(-2.5,-1.5,5,3), Rect2(-2.499,-1.501,5.12,3.18)]:
			var cells := View.intersecting_cells(view, origin)
			for x in range(-12,12):
				for y in range(-12,12):
					var rectangle := Rect2(Vector2(origin.x+x-0.5,origin.z+y-0.5),Vector2.ONE)
					assert(cells.has_point(Vector2i(x,y)) == view.intersects(rectangle,true))
	var game = preload("res://world/main.gd").new()
	var stage := Node3D.new()
	root.add_child(stage)
	game.camera = Camera3D.new()
	stage.add_child(game.camera)
	game.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	game.camera.size = 8
	game.camera.position = Vector3(0,18,18)
	game.camera.look_at(Vector3.ZERO)
	game.sort_root = Node2D.new()
	root.add_child(game.sort_root)
	var grid := {}
	for x in range(-15,15):
		for y in range(-15,15): grid[Vector2i(x,y)] = "water"
	var surface := {"grid":grid,"origin":Vector3.ZERO,"node":null,"walls":[],"floor_clip":PackedVector2Array(),"visual_layer":1}
	game.npc_water_surfaces["test"] = surface
	game._update_npc_water_surfaces(1)
	var container: Node2D = surface.node
	var first_patch := container.get_child(0) as Polygon2D
	var geometry := first_patch.polygon
	var initial_bounds: Rect2i = surface.cull_bounds
	game.camera.position.x += 0.0001
	game._update_npc_water_surfaces(1)
	assert(surface.cull_bounds == initial_bounds)
	assert(first_patch.polygon == geometry)
	game.camera.position.x += 2
	game._update_npc_water_surfaces(1)
	assert(surface.cull_bounds != initial_bounds)
	for patch: Polygon2D in container.get_children():
		var cell: Vector2i = patch.get_meta("cell")
		assert(patch.visible == View.ground_rect(game.camera).intersects(Rect2(Vector2(cell)-Vector2.ONE*0.5,Vector2.ONE),true))
	game.camera.size = 10
	game._update_npc_water_surfaces(1)
	assert(first_patch.polygon != geometry)
	game._update_npc_water_surfaces(2)
	assert(not container.visible)
	game._update_npc_water_surfaces(1)
	assert(container.visible)
	game.sort_root.free()
	stage.free()
	game.free()
	print("WATER_SURFACE_PAN_CACHE_PASSED: exact bounds, fractional origins, pan, zoom and layer reentry")
	quit()
