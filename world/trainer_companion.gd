extends RefCounted

# The home NPC stays registered with its map and scripts. A single actor represents
# them while travelling, so the home pose and script visibility can resume on return.
var game: Node
var home: Area3D
var actor: Area3D
var sort_entry: Dictionary


func _init(world: Node) -> void:
	game = world


func snapshot() -> Dictionary:
	if not is_instance_valid(home):
		return {}
	return {"map": home.get_meta("script_map"), "npc_id": home.get_meta("npc_id")}


func restore(saved: Variant) -> void:
	dismiss()
	if not saved is Dictionary or not saved.has("npc_id"):
		return
	var npc: Area3D = game.runtime_npcs.get(str(saved.get("map", "")), {}).get(int(saved.npc_id))
	if is_instance_valid(npc) and game._trainer_for_npc(npc) is Dictionary:
		join(npc)


func join(npc: Area3D) -> void:
	if npc == home:
		return
	dismiss()
	home = npc
	home.set_meta("companion_away", true)
	game.script_host.refresh_sprite_collision(home)
	var name: String = game._trainer_name(home)
	actor = game._add_talking_npc("TrainerCompanion", game.player.position, Color("#67c46a"), name, [])
	var definition: Dictionary = home.get_meta("npc_definition")
	actor.set_meta("npc_definition", definition)
	actor.set_meta("sprite_id", definition.sprite)
	actor.set_meta("movement_mode", "ground")
	actor.set_meta("visual_height", float(home.get_meta("visual_height", 1.25)))
	# Keep the body shape for movement sweeps without blocking the player or warps.
	var foot := actor.get_node("FootCollision") as StaticBody3D
	foot.collision_layer = 0
	foot.collision_mask = 0
	foot.position.y = game.NPC_FOOT_COLLISION_SIZE.y * 0.5
	actor.monitoring = false
	actor.monitorable = false
	sort_entry = game.npc_sort_entries[-1]
	sort_entry["height"] = actor.get_meta("visual_height")
	actor.get_child(0).texture = home.get_child(0).texture
	place_near_player()
	game._attach_sorted_world_entries()


func dismiss() -> void:
	if is_instance_valid(actor):
		game.npc_script_movement.stop_companion(actor)
		game.npc_dialogues.erase(actor.get_instance_id())
		game.npc_sort_entries.erase(sort_entry)
		var sorted: Node2D = sort_entry.get("sort_root")
		if is_instance_valid(sorted):
			sorted.hide()
			sorted.queue_free()
		actor.input_ray_pickable = false
		actor.queue_free()
	actor = null
	sort_entry = {}
	if is_instance_valid(home):
		home.remove_meta("companion_away")
		game.script_host.refresh_sprite_collision(home)
	home = null


func place_near_player() -> void:
	if not is_instance_valid(actor):
		return
	var location: String = game._current_location()
	var map_file := ""
	for filename: String in game.map_data.get("_map_files", {}):
		if game._location_for_map_file(filename) == location:
			map_file = filename
			break
	if map_file.is_empty():
		return
	var map: Dictionary = game.map_data._map_files[map_file]
	sort_entry["visual_layer"] = game._active_visual_layer(location)
	actor.set_meta("map_origin", game._array_to_vector3(map.get("origin", [0, 0, 0])))
	actor.set_meta("water_grid", map.get("_terrain_grid", {}))
	var feet: Vector3 = game.player.position - Vector3(0, game.PLAYER_GROUND_HEIGHT, 0)
	var forward: Vector3 = game._direction_vector(game._player_facing_direction())
	var side := Vector3(-forward.z, 0, forward.x)
	var spacing: float = game.npc_script_movement.COMPANION_FOLLOW_DISTANCE
	actor.position = feet - forward * spacing
	for direction in [side, -side, -forward, forward]:
		var candidate: Vector3 = feet + direction * spacing
		if game._npc_motion_fraction(actor, Vector3.ZERO, candidate) >= 0.999:
			actor.position = candidate
			break
	game._face_npc_toward_player(actor)
	game.npc_script_movement.follow_companion(actor, map_file)


func refresh_follow() -> void:
	if not is_instance_valid(actor) or game.swimming:
		return
	if not game.npc_script_movement.controls(actor) or actor.position.distance_squared_to(game.player.position) > 64.0:
		place_near_player()
