extends SceneTree

const MAP := "jalovea_city.json"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var clock: ParadiseWorldClock = root.get_node("WorldClock")
	clock.paused = true
	clock.set_time(8)
	var game = load("res://world/main.tscn").instantiate()
	root.add_child(game)
	game._start_map_test(MAP)
	var npcs: Dictionary = game.runtime_npcs[MAP]
	_check_shift(game, npcs, true, false)
	for id in range(25, 30):
		var npc: Area3D = npcs[id]
		assert(npc.get_meta("sprite_id") in ["Elderly Man", "Elderly Woman"])
		assert(game._terrain_at(npc.position) == "sand")
		assert(not game.npc_dialogues.has(npc.get_instance_id()))

	for state: Array in [[9, 59, true, false], [10, 0, false, false], [10, 59, false, false],
			[11, 0, false, true], [16, 59, false, true], [17, 0, false, false],
			[0, 0, false, false], [4, 59, false, false], [5, 0, true, false]]:
		clock.set_time(state[0], state[1])
		await physics_frame
		await process_frame
		_check_shift(game, npcs, state[2], state[3])

	clock.set_time(16, 59)
	await physics_frame
	await process_frame
	assert(game._try_script_npc(npcs[8]))
	clock.advance_minutes(1.0)
	await physics_frame
	await process_frame
	_check_shift(game, npcs, false, true)
	game.script_runner.stop()
	await physics_frame
	await process_frame
	_check_shift(game, npcs, false, false)
	print("JALOVEA_BEACH_SCHEDULE_PASSED")
	quit()


func _check_shift(game: Node, npcs: Dictionary, morning: bool, daytime: bool) -> void:
	for entry: Dictionary in game.npc_sort_entries:
		var npc: Area3D = entry.node
		var id := int(npc.get_meta("npc_id", 0))
		if id < 4 or id > 29 or npcs.get(id) != npc:
			continue
		var shown := morning if id >= 25 else daytime
		assert(game.script_host.sprite_hidden(npc) != shown, "Incorrect shift for NPC %d." % id)
		assert(entry.sort_root.visible == shown)
		assert((npc.get_node("FootCollision").collision_layer != 0) == shown)
	for id in range(4, 30):
		assert(npcs.has(id))
	for id in [2, 3]:
		assert(not game.script_host.sprite_hidden(npcs[id]), "Tugs are outside the beach schedule.")
