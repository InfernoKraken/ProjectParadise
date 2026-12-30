extends SceneTree

const Wash := preload("res://world/ocean_shell_wash.gd")
const MAP_KEY := "AuthoredMap_JaloveaCity"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	seed(813)
	var game = load("res://world/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var clock: ParadiseWorldClock = root.get_node("WorldClock")
	assert(game.ocean_coasts.has(MAP_KEY))
	var coast: Wash = game.ocean_coasts[MAP_KEY]
	assert(coast.wait_remaining >= Wash.MIN_WAIT and coast.wait_remaining <= Wash.MAX_WAIT)
	coast.wait_remaining = 0.0
	game._update_ocean_shells(1.0)
	assert(coast.wait_remaining == 0.0, "Waves only deposit shells on the active ocean map.")

	game._start_map_test("jalovea_city.json")
	game._update_ocean_shells(1.0)
	assert(coast.wait_remaining == 0.0, "Uncollected authored shells must block spawning.")
	var authored_count := 0
	for pickup: Dictionary in game.item_pickups.duplicate():
		if pickup.visual_layer == coast.visual_layer and pickup.item_id in Wash.ITEMS:
			var overlay: Dictionary = game.overlay_sort_entries.filter(func(entry: Dictionary) -> bool:
				return entry.sort_root == pickup.draw_root)[0]
			_view_beach(game, overlay.placement)
			assert(_click_shell(game, pickup.art))
			assert(game.item_inventory.collected.has(pickup.id))
			authored_count += 1
	assert(authored_count > 0)
	# Wait away from the beach first. A deposit there would be easy to miss and
	# would block the next wave after returning to the shore.
	_view_beach(game, coast.origin)
	coast.wait_remaining = Wash.MIN_WAIT
	game._update_ocean_shells(Wash.MIN_WAIT - 1.0)
	assert(game.ocean_shells.is_empty() and coast.wait_remaining == 1.0)
	for step in 400:
		clock.coastal_effect_time = step * 0.05
		game._update_ocean_shells(0.05)
	assert(game.ocean_shells.is_empty())

	# Return to the beach without restarting the original cooldown.
	_view_beach(game, coast.origin + Vector3(-29.0, 0.0, 25.0))
	for step in 400:
		clock.coastal_effect_time = 20.0 + step * 0.05
		game._update_ocean_shells(0.05)
		if game.ocean_shells.has(MAP_KEY):
			break
	assert(game.ocean_shells.size() == 1)
	var saved: Dictionary = game._saved_ocean_shells()
	var record: Dictionary = saved[MAP_KEY]
	var point := Vector2(record.point[0], record.point[1])
	assert(coast.coast.shoreline.side_at(point) == 1)
	assert(game._ocean_shell_point_in_view(point, coast.origin))
	var contact := coast.contact_at(point)
	assert(contact.is_valid() and not contact.call(clock.coastal_effect_time))
	assert(contact.call(clock.coastal_effect_time - 0.05), "The shell should appear as the wave recedes.")
	var remaining := coast.wait_remaining
	game._update_ocean_shells(Wash.MAX_WAIT)
	assert(coast.wait_remaining == remaining and game._saved_ocean_shells() == saved)

	game._restore_ocean_shells({})
	assert(game.ocean_shells.is_empty())
	game._restore_ocean_shells(saved)
	assert(game._saved_ocean_shells() == saved)
	var shell: Dictionary = game.ocean_shells[MAP_KEY]
	var pickup: Dictionary = shell.pickup
	_view_beach(game, shell.overlay.placement)
	var count: int = game.item_inventory.quantities.get(record.item_id, 0)
	assert(_click_shell(game, pickup.art))
	assert(game.ocean_shells.is_empty())
	assert(game.item_inventory.quantities.get(record.item_id, 0) == count + 1)
	print("OCEAN_SHELL_WASH_TEST_PASSED")
	quit()


func _view_beach(game: Node, point: Vector3) -> void:
	game.player.position = point + Vector3.UP * 0.65
	game.camera.position = point + Vector3(0.0, 18.0, 18.0)
	game.camera.look_at(point)
	game._update_sort_canvas()


func _click_shell(game: Node, art: Sprite2D) -> bool:
	assert(art.is_visible_in_tree())
	for y in int(art.texture.get_height()):
		for x in int(art.texture.get_width()):
			var local := art.get_rect().position + Vector2(x + 0.5, y + 0.5)
			if art.is_pixel_opaque(local):
				return game._try_item_pickup_click(art.to_global(local))
	return false
