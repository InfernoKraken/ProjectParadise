extends Control

const PROGRESSION := preload("res://data/fakemon_progression.gd")

signal battle_finished(player_won: bool, escaped: bool, captured_mon: Dictionary, experience_earned: int, experience_recipients: Array[int], final_active_index: int, final_party_hp: Array[int], final_party_conditions: Array[Dictionary])
signal fakemon_selected(index: int)
signal scheduled_effect_animation_requested(animation_id: String, effect_id: String)

const BATTLE_SPEED := preload("res://battle/battle_speed.gd")
const DATA_PATH := "res://data/battle_data.json"
const EVOLVED_DATA_PATH := "res://data/evolved_fakemon.json"
const EGG_GROUP_DATA_PATH := "res://data/egg_groups.json"
const BATTLE_BACKGROUND := preload("res://assets/battle/battle_background.png")
const DEFAULT_BATTLE_BACKGROUND_PATH := "res://assets/battle/battle_background.png"
const SWIMMING_BATTLE_BACKGROUND_PATH := "res://assets/battle/battle_background_swimming.png"
const SALTWATER_BATTLE_BACKGROUND_PATH := "res://assets/battle/battle_background_swimming_saltwater.png"
const BATTLE_BACKGROUND_PATHS := {
	"Rainforest": DEFAULT_BATTLE_BACKGROUND_PATH,
	"Indoor": "res://assets/battle/battle_background_indoor.png",
	"Lush_Cave": "res://assets/battle/battle_background_cave.png",
	"City": "res://assets/battle/battle_background_city.png",
}
const BATTLE_ANIMATOR_SCENE := preload("res://battle/vfx/battle_animator.tscn")
const FAKEMON_ANIMATOR_SCRIPT := preload("res://battle/vfx/fakemon_animator.gd")
const BATTLE_SPRITE_GEOMETRY := preload("res://battle/battle_sprite_geometry.gd")
const SCENE_ANCHORS := preload("res://battle/battle_scene_anchor_repository.gd")
const BATTLE_EFFECT_INSTANCE := preload("res://battle/battle_effect_instance.gd")
const WEATHER_VISUAL_RENDERER := preload("res://battle/weather_visual_renderer.gd")
const BATTLE_LAYOUT_SIZE := Vector2(960, 540)
const BATTLEFIELD_RECT := Rect2(14, 14, 668, 376)
const SIDEBAR_RECT := Rect2(694, 14, 252, 512)
const SIDEBAR_COLOR := Color("#121c1a")
const CARD_COLOR := Color("#223029")
const CARD_BORDER := Color("#56624d")
const CARD_HIGHLIGHT := Color("#eecb7a")
const DEFAULT_BATTLE_ART_SIZE := Vector2(125, 125)
const MAX_POSITIVE_STAT_MODIFIER := 1.9
const NEUTRAL_STAT_MODIFIER := 1.0
const MAX_BATTLE_LOG_CHARACTERS := 300
const COMBAT_STATS := ["attack", "defense", "special_attack", "special_defense", "speed"]
const TYPE_EFFECTIVENESS := {
	"Fire": {"Ancient": 2.0, "Plant": 2.0, "Fire": 0.5, "Water": 0.5, "Air": 2.0, "Bug": 2.0, "Steel": 2.0, "Ice": 2.0, "Rock": 0.5},
	"Water": {"Fire": 2.0, "Water": 0.5, "Plant": 0.5, "Light": 0.5, "Ancient": 2.0, "Rock": 2.0, "Steel": 2.0, "Poison": 0.5, "Normal": 0.5},
	"Plant": {"Water": 2.0, "Plant": 0.5, "Fire": 0.5, "Light": 2.0, "Air": 2.0, "Bug": 0.5, "Rock": 2.0, "Ancient": 2.0, "Poison": 0.5},
	"Light": {"Dark": 2.0, "Water": 2.0, "Plant": 0.5, "Bug": 0.5, "Ghost": 2.0, "Psychic": 2.0, "Ancient": 2.0, "Rock": 0.5, "Light": 0.5},
	"Dark": {"Light": 0.5, "Bug": 0.5, "Ghost": 2.0, "Psychic": 2.0, "Mystic": 2.0, "Ancient": 2.0, "Dark": 0.5, "Fighting": 2.0},
	"Normal": {"Bug": 2.0, "Ghost": 0.5, "Mystic": 2.0, "Steel": 0.5, "Ancient": 0.5, "Rock": 0.5, "Plant":2.0, "Dragon":0.5},
	"Air": {"Fire": 2.0, "Plant": 0.5, "Bug": 2.0, "Fighting": 2.0, "Electric": 0.5, "Ice": 0.5, "Rock": 2.0, "Air": 0.5},
	"Bug": {"Fire": 0.5, "Plant": 2.0, "Normal": 0.5, "Light": 2.0, "Dark": 2.0, "Air": 0.5, "Steel": 0.5, "Mystic": 2.0, "Dragon": 0.5, "Ice": 0.5, "Bug": 0.5, "Psychic": 2.0, "Fighting": 0.5},
	"Mystic": {"Normal": 0.5, "Dark": 0.5, "Mystic": 0.5, "Fighting": 0.5, "Ghost": 2.0, "Ancient": 2.0, "Dragon": 2.0, "Bug": 0.5},
	"Ghost": {"Ancient": 0.5, "Light": 0.5, "Psychic": 2.0, "Mystic": 0.5, "Fighting": 2.0, "Ghost": 0.5, "Steel": 2.0},
	"Psychic": {"Normal": 2.0, "Light": 0.5, "Dark": 0.5, "Ghost": 0.5, "Fighting": 2.0, "Poison": 2.0, "Steel": 2.0, "Ancient": 0.5, "Bug": 0.5},
	"Fighting": {"Normal": 2.0, "Bug": 2.0, "Ghost": 0.5, "Air": 0.5, "Psychic": 0.5, "Mystic": 2.0, "Steel": 0.5, "Rock": 2.0, "Dark": 2.0},
	"Poison": {"Normal": 2.0, "Water": 2.0, "Plant": 2.0, "Psychic": 0.5, "Steel": 2.0, "Rock": 0.5, "Air": 0.5, "Ice": 0.5},
	"Steel": {"Fire": 0.5, "Water": 0.5, "Psychic": 0.5, "Electric": 0.5, "Fighting": 2.0, "Bug": 2.0, "Rock": 2.0, "Ice":2.0, "Steel": 0.5},
	"Ancient": {"Water": 0.5, "Plant": 0.5, "Light": 0.5, "Ghost": 2.0, "Electric": 2.0, "Normal": 2.0, "Psychic": 2.0, "Ice": 2.0},
	"Electric": {"Ancient": 0.5, "Steel": 2.0, "Water": 2.0, "Plant": 0.5, "Rock": 0.5, "Air": 2.0, "Fighting": 2.0},
	"Rock": {"Fire": 2.0, "Plant": 0.5, "Steel": 0.5, "Bug": 2.0, "Ice": 2.0, "Fighting": 0.5, "Light": 2.0, "Ancient": 0.5, "Rock": 0.5, "Electric": 2.0},
	"Ice": {"Fire": 0.5, "Steel": 0.5, "Rock": 0.5, "Plant": 2.0, "Bug": 2.0, "Dragon": 2.0, "Air": 2.0, "Ancient": 0.5, "Ice": 0.5},
	"Dragon": {"Steel": 0.5, "Mystic": 0.5, "Fighting": 2.0, "Normal": 2.0}
}

var battle_data: Dictionary
var player: Dictionary
var opponent: Dictionary
var opponent_party: Array[Dictionary] = []
var opponent_party_hp: Array[int] = []
var active_opponent_index := 0
var opponent_was_replaced_this_action := false
var player_hp: int
var opponent_hp: int
var battle_over := false
var player_won := false
var selecting_for_adventure := false
var is_wild_battle := false
var captured_mon: Dictionary = {}
var experience_earned := 0
var battle_party: Array[Dictionary] = []
var companion_party_index := -1
var party_hp: Array[int] = []
var active_party_index := 0
var participating_party_indices: Array[int] = []
var forced_switch := false
var escaped := false
var run_attempts := 0
const MOVE_SHORTCUT_COUNT := 6
var move_shortcuts: Array[Button] = []
var weather := ""
var weather_turns_remaining := 0
var battle_effects: Array = []
var is_double_battle := false
var player_slots: Array[int] = []
var opponent_slots: Array[int] = []
var double_commands: Array[Dictionary] = []
var double_input_slot := -1
var double_replacement_slot := -1
var double_resolving := false
var double_log := ""
var target_moves: Dictionary = {}
var single_panels: Array[Dictionary] = []
var double_panels: Array[Dictionary] = []
var command_prompt: Label
var target_back_button: Button

var selection_screen: Control
var battle_screen: Control
var battle_layout: Control
var battlefield: Control
var battle_background: TextureRect
var battle_scene_anchors := SCENE_ANCHORS.new()
var battle_sidebar: Panel
var player_square: TextureRect
var opponent_square: TextureRect
var message_panel: Panel
var message_label: Label
var move_menu: GridContainer
var action_panel: Panel
var action_button: Button
var capture_button: Button
var switch_button: Button
var run_button: Button
var switch_panel: PanelContainer
var switch_list: VBoxContainer
var restart_button: Button
var battle_animator: BattleAnimator
var weather_visuals: Control


func _ready() -> void:
	battle_data = _load_battle_data()
	if battle_data.is_empty():
		return
	_build_background()
	_build_battle_screen()
	# The map-test entry point supplies a starter directly. Selection is built
	# on demand if a normal adventure or the standalone battle scene needs it.
	var testing_map := false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--test-map=") and not argument.trim_prefix("--test-map=").is_empty():
			testing_map = true
			break
	if testing_map:
		battle_screen.hide()
	else:
		_show_selection()


func begin_battle_with_enemy_party(party_members: Array[Dictionary], starting_index: int, enemy_members: Array[Dictionary], wild_battle: bool, doubles: bool = false, companion_member: Dictionary = {}, companion_reserves: Array[Dictionary] = []) -> void:
	if party_members.is_empty():
		return
	if enemy_members.is_empty() or enemy_members.size() > 7:
		push_error("Enemy parties must contain between 1 and 7 Fakemon.")
		return
	if wild_battle and enemy_members.size() != 1:
		push_error("Wild battles currently support exactly one opposing Fakemon.")
		return
	var has_companion := doubles and not companion_member.is_empty() and int(companion_member.get("current_hp", companion_member.get("max_hp", 0))) > 0
	var conscious_players := conscious_count(party_members)
	if doubles and (conscious_players < (1 if has_companion else 2) or conscious_count(enemy_members) < (1 if wild_battle else 2) or (wild_battle and not has_companion)):
		push_error("Double battles require two conscious allies and enough conscious opponents for the battle format.")
		return
	var lineup := party_members.duplicate()
	companion_party_index = lineup.size() if has_companion else -1
	if has_companion:
		lineup.append(companion_member)
		lineup.append_array(companion_reserves)
	selecting_for_adventure = false
	battle_party.clear()
	party_hp.clear()
	for mon: Dictionary in lineup:
		var battle_mon := mon.duplicate(true)
		_ensure_gender(battle_mon)
		_ensure_condition_fields(battle_mon)
		battle_party.append(battle_mon)
		party_hp.append(int(mon.get("current_hp", mon["max_hp"])))
	active_party_index = clampi(starting_index, 0, battle_party.size() - 1)
	participating_party_indices = [active_party_index]
	player = battle_party[active_party_index]
	opponent_party.clear()
	opponent_party_hp.clear()
	for enemy: Dictionary in enemy_members:
		var battle_enemy := enemy.duplicate(true)
		_ensure_gender(battle_enemy)
		_ensure_condition_fields(battle_enemy)
		opponent_party.append(battle_enemy)
		opponent_party_hp.append(int(enemy.get("current_hp", enemy["max_hp"])))
	active_opponent_index = 0
	opponent = opponent_party[active_opponent_index]
	is_wild_battle = wild_battle
	weather = ""
	weather_turns_remaining = 0
	is_double_battle = doubles
	if doubles:
		var leads := _conscious_indices(party_hp)
		leads = leads.filter(func(index: int): return not _is_companion_index(index))
		if not leads.has(active_party_index):
			active_party_index = leads[0]
		leads.erase(active_party_index)
		player_slots = [active_party_index, companion_party_index if has_companion else leads[0]]
		var enemies := _conscious_indices(opponent_party_hp)
		opponent_slots = [enemies[0], -1 if wild_battle else enemies[1]]
		participating_party_indices = player_slots.duplicate()
		_build_double_panels()
		_bind_double_combatants(0, 0)
	else:
		player_square = single_panels[0]["square"]
		opponent_square = single_panels[1]["square"]
	if selection_screen != null: selection_screen.hide()
	battle_screen.show()
	show()
	_start_battle()


func conscious_count(members: Array[Dictionary]) -> int:
	var count := 0
	for mon: Dictionary in members:
		if int(mon.get("current_hp", mon["max_hp"])) > 0:
			count += 1
	return count


func begin_adventure_selection() -> void:
	if selection_screen == null: _build_selection_screen()
	selecting_for_adventure = true
	battle_over = true
	selection_screen.show()
	battle_screen.hide()
	show()


func _load_battle_data() -> Dictionary:
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Could not open battle data at %s" % DATA_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Battle data is not valid JSON.")
		return {}
	var data := parsed as Dictionary
	if not _append_evolved_fakemon(data):
		return {}
	for species: Dictionary in data["fakemon"]:
		species["moves"] = _moves_at_level(species.get("learnset", []), int(species.get("level", 5)))
	if not _append_egg_groups(data):
		return {}
	if not _validate_fakemon_moves(data):
		return {}
	_validate_move_animations(data)
	return data


func _validate_move_animations(data: Dictionary) -> void:
	for move_id: String in data.get("moves", {}):
		var move: Dictionary = data["moves"][move_id]
		var selection := MoveAnimationResolver.resolve(move_id, move, "")
		for warning: String in selection["warnings"]:
			push_warning(warning)


func _append_evolved_fakemon(data: Dictionary) -> bool:
	var file := FileAccess.open(EVOLVED_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Could not open evolved Fakemon data at %s" % EVOLVED_DATA_PATH)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Array:
		push_error("Evolved Fakemon data is not valid JSON.")
		return false
	var species_by_name := {}
	for species: Dictionary in data["fakemon"]:
		species_by_name[String(species["name"])] = species
	for evolved: Dictionary in parsed:
		var previous_name := String(evolved.get("evolves_from", ""))
		if not species_by_name.has(previous_name):
			push_error("%s references missing prior evolution '%s'." % [evolved.get("name", "Unnamed Fakemon"), previous_name])
			return false
		if int(evolved.get("evolution_level", 0)) < 1:
			push_error("%s must define a positive evolution level." % evolved.get("name", "Unnamed Fakemon"))
			return false
		var source_name := String(evolved.get("moveset_source", ""))
		if not species_by_name.has(source_name):
			push_error("%s references missing moveset source '%s'." % [evolved.get("name", "Unnamed Fakemon"), source_name])
			return false
		var source: Dictionary = species_by_name[source_name]
		evolved["learnset"] = source.get("learnset", []).duplicate(true)
		data["fakemon"].append(evolved)
		species_by_name[String(evolved["name"])] = evolved
	return true


func _append_egg_groups(data: Dictionary) -> bool:
	var file := FileAccess.open(EGG_GROUP_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Could not open egg group data at %s" % EGG_GROUP_DATA_PATH)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Egg group data is not valid JSON.")
		return false
	var egg_group_data := parsed as Dictionary
	var catalog: Array = egg_group_data.get("groups", [])
	var default_groups: Array = egg_group_data.get("default_groups", [])
	var assignments: Dictionary = egg_group_data.get("assignments", {})
	if catalog.is_empty() or default_groups.size() != 2:
		push_error("Egg group data must define a catalog and two default groups.")
		return false
	data["egg_group_catalog"] = catalog.duplicate(true)
	for species: Dictionary in data["fakemon"]:
		species["egg_groups"] = assignments.get(String(species["name"]), default_groups).duplicate(true)
	return true


func create_fakemon(species: Dictionary, level_override: int = -1) -> Dictionary:
	var mon := species.duplicate(true)
	if level_override > 0:
		mon["level"] = level_override
	mon["moves"] = _moves_at_level(mon.get("learnset", []), int(mon.get("level", 5)))
	_ensure_gender(mon)
	return mon


func _moves_at_level(learnset: Array, level: int) -> Array:
	var known: Array = []
	for entry: Dictionary in learnset:
		var move_id := String(entry.get("move", ""))
		if int(entry.get("level", 0)) <= level and not known.has(move_id):
			known.append(move_id)
			if known.size() > 6:
				known.pop_front()
	return known


func _ensure_gender(mon: Dictionary) -> void:
	if mon.has("gender"):
		return
	var ratio: Variant = mon.get("male_ratio")
	mon["gender"] = "Genderless" if ratio == null else ("Male" if randf() < clampf(float(ratio), 0.0, 1.0) else "Female")


func _gender_ratio_display(species: Dictionary) -> String:
	var ratio: Variant = species.get("male_ratio")
	if ratio == null:
		return "Genderless"
	return "%d%% male" % roundi(clampf(float(ratio), 0.0, 1.0) * 100.0)


func _validate_fakemon_moves(data: Dictionary) -> bool:
	var egg_group_catalog: Array = data.get("egg_group_catalog", [])
	if egg_group_catalog.is_empty():
		push_error("Battle data must define an egg group catalog.")
		return false
	for move_id: String in data.get("moves", {}):
		var recipe: Variant = data["moves"][move_id].get("scheduled_effect")
		if recipe is Dictionary:
			var recipe_error: String = BATTLE_EFFECT_INSTANCE.validation_error(recipe)
			if not recipe_error.is_empty():
				push_error("Move '%s' has an invalid scheduled effect: %s." % [move_id, recipe_error])
				return false
	for mon: Dictionary in data["fakemon"]:
		var egg_groups: Array = mon.get("egg_groups", [])
		if egg_groups.size() != 2:
			push_error("%s must define exactly two egg groups." % mon.get("name", "Unnamed Fakemon"))
			return false
		for egg_group: Variant in egg_groups:
			if not egg_group_catalog.has(String(egg_group)):
				push_error("%s references unknown egg group '%s'." % [mon.get("name", "Unnamed Fakemon"), egg_group])
				return false
		if not mon.has("male_ratio"):
			push_error("%s must define a male gender ratio or null for Genderless." % mon.get("name", "Unnamed Fakemon"))
			return false
		var ratio: Variant = mon["male_ratio"]
		if ratio != null and (float(ratio) < 0.0 or float(ratio) > 1.0):
			push_error("%s's male gender ratio must be between 0 and 1." % mon.get("name", "Unnamed Fakemon"))
			return false
		var mon_types := _fakemon_types(mon)
		if mon_types.is_empty() or mon_types.size() > 2:
			push_error("%s must have one or two types." % mon.get("name", "Unnamed Fakemon"))
			return false
		var move_ids: Array = mon.get("moves", [])
		if move_ids.size() < 1 or move_ids.size() > 6:
			push_error("%s must know between 1 and 6 moves." % mon.get("name", "Unnamed Fakemon"))
			return false
		for move_id: String in move_ids:
			if not data["moves"].has(move_id):
				push_error("%s references missing move '%s'." % [mon["name"], move_id])
				return false
			var damage_class := String(data["moves"][move_id].get("damage_class", ""))
			if damage_class != "Physical" and damage_class != "Special" and damage_class != "Status":
				push_error("Move '%s' must be Physical, Special, or Status." % move_id)
				return false
		for learn_entry: Dictionary in mon.get("learnset", []):
			var learned_move_id := String(learn_entry.get("move", ""))
			if not data["moves"].has(learned_move_id) or int(learn_entry.get("level", 0)) < 1:
				push_error("%s has an invalid learnset entry for '%s'." % [mon["name"], learned_move_id])
				return false
	return true


func _build_background() -> void:
	var background := Panel.new()
	background.theme_type_variation = &"ScreenPanel"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)


func _build_selection_screen() -> void:
	selection_screen = Control.new()
	selection_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(selection_screen)

	var title := Label.new()
	title.text = "CHOOSE YOUR FAKEMON"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.position = Vector2(0, 18)
	title.size = Vector2(960, 45)
	selection_screen.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Each Fakemon can know between 1 and 6 moves."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.position = Vector2(0, 62)
	subtitle.size = Vector2(960, 30)
	selection_screen.add_child(subtitle)

	var roster: Array = battle_data["fakemon"]
	# Because the starters are the first three entries in the dex, this works:
	for index in 3:
		var mon: Dictionary = roster[index]
		var card := Button.new()
		card.position = Vector2(65 + (index % 3) * 295, 105 + floori(float(index) / 3.0) * 205)
		card.size = Vector2(240, 180)
		card.pressed.connect(_on_fakemon_selected.bind(index))
		selection_screen.add_child(card)

		var square := _create_fakemon_art(mon, "Player", Vector2(90, 110))
		square.position = Vector2(14, 25)
		square.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(square)

		var description := Label.new()
		description.text = "%s\nType: %s\nGender: %s\nMoves: %d" % [mon["name"], _type_display(mon), _gender_ratio_display(mon), mon["moves"].size()]
		description.position = Vector2(112, 23)
		description.size = Vector2(114, 135)
		description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.clip_text = true
		description.add_theme_font_size_override("font_size", 13)
		description.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(description)

func _build_battle_screen() -> void:
	battle_screen = Control.new()
	battle_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(battle_screen)

	var backdrop := ColorRect.new()
	backdrop.color = Color("#0d1514")
	battle_screen.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	battle_layout = Control.new()
	battle_layout.size = BATTLE_LAYOUT_SIZE
	battle_screen.add_child(battle_layout)
	battle_screen.resized.connect(_fit_battle_layout)
	_fit_battle_layout()

	battlefield = Control.new()
	battlefield.name = "Battlefield"
	battlefield.clip_contents = true
	battle_layout.add_child(battlefield)
	battle_background = TextureRect.new()
	battle_background.name = "BattleBackgroundArt"
	battle_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	battle_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	battle_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battlefield.add_child(battle_background)
	battle_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_scene_anchors.select_background(DEFAULT_BATTLE_BACKGROUND_PATH)
	_fit_battle_background(BATTLE_BACKGROUND)

	weather_visuals = WEATHER_VISUAL_RENDERER.new()
	weather_visuals.name = "WeatherVisualRenderer"
	weather_visuals.set_scene_anchors(battle_scene_anchors)
	battlefield.add_child(weather_visuals)
	battle_animator = BATTLE_ANIMATOR_SCENE.instantiate() as BattleAnimator
	battlefield.add_child(battle_animator)

	battle_sidebar = Panel.new()
	battle_sidebar.name = "BattleSidebar"
	battle_sidebar.position = SIDEBAR_RECT.position
	battle_sidebar.size = SIDEBAR_RECT.size
	battle_sidebar.add_theme_stylebox_override("panel", _battle_panel_style(SIDEBAR_COLOR, Color("#364237")))
	battle_layout.add_child(battle_sidebar)

	var opponent_parts := _create_combatant_panel(66, "FOE_1")
	opponent_square = opponent_parts["square"]

	var player_parts := _create_combatant_panel(177, "ALLY_1")
	player_square = player_parts["square"]
	single_panels = [player_parts, opponent_parts]

	message_panel = Panel.new()
	message_panel.position = Vector2(14, 402)
	message_panel.size = Vector2(668, 124)
	message_panel.add_theme_stylebox_override("panel", _battle_panel_style(SIDEBAR_COLOR, Color("#364237")))
	battle_layout.add_child(message_panel)

	message_label = Label.new()
	message_label.position = Vector2(16, 10)
	message_label.size = Vector2(636, 104)
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	message_label.clip_text = true
	message_label.add_theme_font_size_override("font_size", 17)
	message_panel.add_child(message_label)

	var move_scroll := ScrollContainer.new()
	move_scroll.position = Vector2(12, 7)
	move_scroll.size = Vector2(644, 110)
	move_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	move_scroll.follow_focus = true
	move_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	message_panel.add_child(move_scroll)
	move_menu = GridContainer.new()
	move_menu.columns = 2
	move_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	move_menu.add_theme_constant_override("h_separation", 8)
	move_menu.add_theme_constant_override("v_separation", 3)
	move_menu.hide()
	move_scroll.add_child(move_menu)

	action_panel = Panel.new()
	action_panel.position = Vector2(10, 340)
	action_panel.size = Vector2(232, 162)
	action_panel.add_theme_stylebox_override("panel", _battle_panel_style(CARD_COLOR, CARD_BORDER))
	battle_sidebar.add_child(action_panel)

	command_prompt = Label.new()
	command_prompt.position = Vector2(12, 9)
	command_prompt.size = Vector2(208, 48)
	command_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	command_prompt.add_theme_font_size_override("font_size", 15)
	action_panel.add_child(command_prompt)

	action_button = _add_sidebar_action("Attack", Vector2(12, 59), _on_attack_pressed, "A")
	switch_button = _add_sidebar_action("Switch", Vector2(120, 59), _on_switch_pressed, "S")
	capture_button = _add_sidebar_action("Capture", Vector2(12, 106), _on_capture_pressed, "C")
	run_button = _add_sidebar_action("Run", Vector2(120, 106), _on_run_pressed, "R")
	target_back_button = _add_sidebar_action("Back", Vector2(12, 59), _cancel_action_selection, "Esc")
	target_back_button.size.x = 208
	target_back_button.hide()

	switch_panel = PanelContainer.new()
	switch_panel.position = Vector2(10, 10)
	switch_panel.size = Vector2(232, 318)
	switch_panel.z_index = 1
	var switch_style := _battle_panel_style(SIDEBAR_COLOR, CARD_BORDER)
	switch_style.set_content_margin_all(10)
	switch_panel.add_theme_stylebox_override("panel", switch_style)
	switch_list = VBoxContainer.new()
	switch_panel.add_child(switch_list)
	switch_panel.hide()
	battle_sidebar.add_child(switch_panel)

	restart_button = _add_sidebar_action("Return to Map", Vector2(12, 59), _on_return_pressed, "Enter")
	restart_button.size.x = 208
	restart_button.hide()
	restart_button.disabled = true


func _battle_panel_style(fill: Color, border: Color, border_width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(8)
	return style


func _add_sidebar_action(title: String, origin: Vector2, pressed: Callable, shortcut_hint: String) -> Button:
	var button := Button.new()
	button.text = title
	button.position = origin
	button.size = Vector2(100, 39)
	button.tooltip_text = shortcut_hint
	button.pressed.connect(pressed)
	action_panel.add_child(button)
	return button


func _fit_battle_layout() -> void:
	var fit := minf(battle_screen.size.x / BATTLE_LAYOUT_SIZE.x, battle_screen.size.y / BATTLE_LAYOUT_SIZE.y)
	if fit <= 0.0:
		return
	battle_layout.scale = Vector2.ONE * fit
	battle_layout.position = (battle_screen.size - BATTLE_LAYOUT_SIZE * fit) * 0.5


func _fit_battle_background(texture: Texture2D) -> void:
	battle_background.texture = texture
	var source_size := texture.get_size()
	battlefield.size = source_size * (BATTLE_LAYOUT_SIZE.y / source_size.y)
	var fit := minf(BATTLEFIELD_RECT.size.x / battlefield.size.x, BATTLEFIELD_RECT.size.y / battlefield.size.y)
	battlefield.scale = Vector2.ONE * fit
	battlefield.position = BATTLEFIELD_RECT.position + (BATTLEFIELD_RECT.size - battlefield.size * fit) * 0.5
	for parts: Dictionary in single_panels + double_panels:
		var art: TextureRect = parts["square"]
		_place_battle_art(art)


func set_battle_background(map_type: String, is_water_encounter: bool = false, is_ocean_map: bool = false) -> String:
	var requested_path := String(BATTLE_BACKGROUND_PATHS.get(map_type, DEFAULT_BATTLE_BACKGROUND_PATH))
	if is_water_encounter:
		requested_path = SALTWATER_BATTLE_BACKGROUND_PATH if is_ocean_map else SWIMMING_BATTLE_BACKGROUND_PATH
	var resolved_path := requested_path
	var texture := load(requested_path) as Texture2D if ResourceLoader.exists(requested_path) else null
	if texture == null:
		resolved_path = DEFAULT_BATTLE_BACKGROUND_PATH
		texture = BATTLE_BACKGROUND
		push_warning("Battle background '%s' is unavailable; using '%s'." % [requested_path, DEFAULT_BATTLE_BACKGROUND_PATH])
	if battle_background != null:
		battle_scene_anchors = SCENE_ANCHORS.new()
		battle_scene_anchors.select_background(resolved_path)
		weather_visuals.set_scene_anchors(battle_scene_anchors)
		_fit_battle_background(texture)
	return resolved_path


func _create_combatant_panel(sidebar_y: float, field_slot: String, hotkey := 0) -> Dictionary:
	var panel := Button.new()
	panel.name = "Combatant%d" % hotkey if hotkey > 0 else "SingleCombatant"
	panel.position = Vector2(10, sidebar_y)
	panel.size = Vector2(232, 72 if hotkey > 0 else 94)
	panel.focus_mode = Control.FOCUS_NONE
	panel.disabled = true
	var idle := _battle_panel_style(CARD_COLOR, CARD_BORDER)
	panel.add_theme_stylebox_override("disabled", idle)
	panel.add_theme_stylebox_override("normal", _battle_panel_style(Color("#2d3c31"), CARD_HIGHLIGHT))
	panel.add_theme_stylebox_override("hover", _battle_panel_style(Color("#405143"), CARD_HIGHLIGHT, 2))
	panel.add_theme_stylebox_override("pressed", _battle_panel_style(Color("#38463a"), CARD_HIGHLIGHT, 2))
	battle_sidebar.add_child(panel)

	if hotkey > 0:
		var badge := Label.new()
		badge.name = "CombatantHotkey"
		badge.text = str(hotkey)
		badge.position = Vector2(10, 9)
		badge.size = Vector2(23, 23)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_font_size_override("font_size", 13)
		var badge_color := Color("#416454") if hotkey <= 2 else Color("#805447")
		badge.add_theme_stylebox_override("normal", _battle_panel_style(badge_color, badge_color, 0))
		panel.add_child(badge)
		if hotkey <= 2:
			panel.pressed.connect(_command_double_ally.bind(hotkey - 1))
		else:
			panel.pressed.connect(_choose_double_target.bind(hotkey - 3))

	var name_label := Label.new()
	name_label.position = Vector2(41 if hotkey > 0 else 10, 7)
	name_label.size = Vector2(170 - name_label.position.x, 25)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.add_theme_font_size_override("font_size", 18)
	panel.add_child(name_label)

	var level_label := Label.new()
	level_label.position = Vector2(170, 9)
	level_label.size = Vector2(50, 22)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	level_label.add_theme_font_size_override("font_size", 13)
	panel.add_child(level_label)

	var hp_bar := ProgressBar.new()
	hp_bar.position = Vector2(10, 37)
	hp_bar.show_percentage = false
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_track := _battle_panel_style(Color("#3b483d"), Color.TRANSPARENT, 0)
	var hp_fill := _battle_panel_style(Color("#7eac54"), Color.TRANSPARENT, 0)
	hp_track.set_corner_radius_all(4)
	hp_fill.set_corner_radius_all(4)
	hp_bar.add_theme_stylebox_override("background", hp_track)
	hp_bar.add_theme_stylebox_override("fill", hp_fill)
	panel.add_child(hp_bar)
	hp_bar.size = Vector2(212, 9)

	var hp_label := Label.new()
	hp_label.position = Vector2(10, 47)
	hp_label.size = Vector2(212, 20)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hp_label.add_theme_font_size_override("font_size", 13)
	panel.add_child(hp_label)

	var details: Label
	if hotkey == 0:
		details = Label.new()
		details.position = Vector2(10, 67)
		details.size = Vector2(212, 20)
		details.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		details.add_theme_font_size_override("font_size", 12)
		panel.add_child(details)

	var square := _create_fakemon_art({}, "Wild", DEFAULT_BATTLE_ART_SIZE)
	square.set_meta("combatant_slot", field_slot)
	square.set_meta("combatant_layout", SCENE_ANCHORS.DOUBLES if hotkey > 0 else SCENE_ANCHORS.SINGLES)
	battlefield.add_child(square)
	_place_battle_art(square)

	var exp_bar: ProgressBar
	if field_slot.begins_with("ALLY"):
		exp_bar = ProgressBar.new()
		exp_bar.name = "ExperienceBar"
		exp_bar.show_percentage = false
		exp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		exp_bar.add_theme_stylebox_override("background", _battle_panel_style(Color("#3b483d"), Color.TRANSPARENT, 0))
		exp_bar.add_theme_stylebox_override("fill", _battle_panel_style(Color("#93cdd9"), Color.TRANSPARENT, 0))
		exp_bar.position = Vector2(10, 88 if hotkey == 0 else 65)
		panel.add_child(exp_bar)
		exp_bar.size = Vector2(92, 3)
	return {"panel": panel, "name": name_label, "level": level_label, "bar": hp_bar, "hp": hp_label, "details": details, "square": square, "exp": exp_bar}


func _on_fakemon_selected(index: int) -> void:
	if selecting_for_adventure:
		selecting_for_adventure = false
		hide()
		fakemon_selected.emit(index)
		return
	player = create_fakemon(battle_data["fakemon"][index])
	battle_party = [player]
	companion_party_index = -1
	party_hp = [int(player["max_hp"])]
	active_party_index = 0
	participating_party_indices = [0]
	opponent = create_fakemon(battle_data["fakemon"].pick_random())
	_ensure_condition_fields(opponent)
	opponent_party.clear()
	opponent_party.append(opponent)
	opponent_party_hp.clear()
	opponent_party_hp.append(int(opponent["max_hp"]))
	active_opponent_index = 0
	selection_screen.hide()
	battle_screen.show()
	_start_battle()


func _show_selection() -> void:
	if selection_screen == null: _build_selection_screen()
	battle_over = true
	selection_screen.show()
	battle_screen.hide()


func _start_battle() -> void:
	battle_effects.clear()
	opponent_was_replaced_this_action = false
	weather_visuals.clear_weather(true)
	player_hp = party_hp[active_party_index]
	opponent_hp = opponent_party_hp[active_opponent_index] if not opponent_party_hp.is_empty() else int(opponent["max_hp"])
	battle_over = false
	player_won = false
	captured_mon = {}
	experience_earned = 0
	forced_switch = false
	escaped = false
	run_attempts = 0
	for parts: Dictionary in single_panels:
		parts["panel"].visible = not is_double_battle
		parts["square"].visible = not is_double_battle
	for parts: Dictionary in double_panels:
		parts["panel"].visible = is_double_battle
		parts["square"].visible = is_double_battle
	target_back_button.hide()
	target_moves.clear()
	command_prompt.show()
	switch_button.text = "Switch"
	switch_panel.hide()
	if is_double_battle:
		_start_double_battle()
		return
	_update_active_player_ui()
	_update_active_opponent_ui()
	action_button.size.x = 100
	action_button.show()
	capture_button.show()
	switch_button.show()
	run_button.show()
	action_button.disabled = false
	capture_button.disabled = false
	run_button.disabled = not is_wild_battle
	switch_button.disabled = _next_available_party_index() == -1
	_set_action_buttons_disabled(false)
	restart_button.hide()
	move_menu.hide()
	message_label.show()
	message_label.text = "A wild %s appeared!" % opponent["name"] if is_wild_battle else "The trainer sent out %s!" % opponent["name"]
	_update_hp_ui()


func _build_double_panels() -> void:
	if not double_panels.is_empty():
		return
	# Two player positions followed by two opponent positions.
	double_panels = [
		_create_combatant_panel(172, "ALLY_1", 1),
		_create_combatant_panel(253, "ALLY_2", 2),
		_create_combatant_panel(10, "FOE_1", 3),
		_create_combatant_panel(91, "FOE_2", 4),
	]


func _bind_double_combatants(player_slot: int, opponent_slot: int) -> void:
	# The shared move resolver works on one attacker and one defender at a time.
	if player_slot >= 0:
		active_party_index = player_slots[player_slot]
		player_hp = party_hp[active_party_index]
		player = battle_party[active_party_index]
		player_square = double_panels[player_slot]["square"]
	if opponent_slot >= 0:
		active_opponent_index = opponent_slots[opponent_slot]
		opponent_hp = opponent_party_hp[active_opponent_index]
		opponent = opponent_party[active_opponent_index]
		opponent_square = double_panels[opponent_slot + 2]["square"]


func _start_double_battle() -> void:
	double_commands.clear()
	double_replacement_slot = -1
	double_resolving = false
	if is_wild_battle:
		double_log = "A wild %s appeared!" % opponent["name"]
	else:
		double_log = "The trainer sent out %s and %s!" % [opponent_party[opponent_slots[0]]["name"], opponent_party[opponent_slots[1]]["name"]]
	if companion_party_index >= 0:
		var companion: Dictionary = battle_party[companion_party_index]
		double_log += "\n%s sent out %s!" % [companion.get("companion_name", "Your companion"), companion["name"]]
	for panel_index in double_panels.size():
		_refresh_double_slot(panel_index < 2, panel_index % 2)
	restart_button.hide()
	action_button.show()
	capture_button.visible = is_wild_battle
	run_button.visible = is_wild_battle
	_begin_double_commands()


func _conscious_indices(hp: Array[int]) -> Array[int]:
	var indices: Array[int] = []
	for index in hp.size():
		if hp[index] > 0:
			indices.append(index)
	return indices


func _living_slots(slots: Array[int], hp: Array[int]) -> Array[int]:
	var living: Array[int] = []
	for slot in slots.size():
		if slots[slot] >= 0 and hp[slots[slot]] > 0:
			living.append(slot)
	return living


func _begin_double_commands() -> void:
	double_commands.clear()
	double_resolving = false
	var command_slots := _player_command_slots()
	if command_slots.is_empty():
		double_input_slot = -1
		_set_action_buttons_disabled(true)
		_resolve_double_turn.call_deferred()
		return
	double_input_slot = command_slots[0]
	_show_double_command_prompt()


func _player_command_slots() -> Array[int]:
	return _living_slots(player_slots, party_hp).filter(func(slot: int): return not _is_companion_index(player_slots[slot]))


func _is_companion_index(index: int) -> bool:
	return companion_party_index >= 0 and index >= companion_party_index


func _show_double_command_prompt() -> void:
	_bind_double_combatants(double_input_slot, _living_slots(opponent_slots, opponent_party_hp)[0])
	switch_panel.hide()
	move_menu.hide()
	target_moves.clear()
	target_back_button.hide()
	message_label.show()
	message_label.text = double_log
	command_prompt.text = "Command %s" % player["name"]
	if not double_commands.is_empty():
		command_prompt.text += "\n[Esc] Previous Fakemon"
	action_button.show()
	action_button.size.x = 100 if is_wild_battle else 208
	switch_button.visible = is_wild_battle
	_set_action_buttons_disabled(false)
	_update_double_card_focus()


func _clear_move_menu() -> void:
	move_shortcuts.clear()
	for child: Node in move_menu.get_children():
		move_menu.remove_child(child)
		child.queue_free()


func _move_targets_foe(move: Dictionary) -> bool:
	if String(move.get("damage_class", "")) != "Status":
		return true
	for key: String in ["condition", "target_stat_changes", "target_egg_group_condition", "weather_target_condition", "disable_last_move_turns", "torment_target", "force_random_opponent_switch", "counter_last_physical_damage", "copies_opponent_last_move"]:
		if move.has(key):
			return true
	return move.get("scheduled_effect", {}).get("owner", "") == "target_battler"


func _select_double_target(move: Dictionary, spent_move_id: String) -> void:
	var targets := _living_slots(opponent_slots, opponent_party_hp)
	if not _move_targets_foe(move) or targets.size() == 1:
		_queue_double_move(move, spent_move_id, targets[0])
		return
	target_moves.clear()
	for slot: int in targets:
		target_moves[slot] = {"move": move, "spent": spent_move_id}
	move_menu.hide()
	message_label.show()
	action_button.hide()
	target_back_button.show()
	command_prompt.text = "%s · %s\nChoose a target." % [player["name"], move["name"]]
	_update_double_card_focus()


func _choose_double_target(slot: int) -> void:
	if target_moves.has(slot):
		var command: Dictionary = target_moves[slot]
		_queue_double_move(command.move, command.spent, slot)


func _command_double_ally(slot: int) -> void:
	if battle_over or double_resolving or forced_switch or not target_moves.is_empty():
		return
	if not _player_command_slots().has(slot):
		return
	double_input_slot = slot
	_show_double_command_prompt()
	_on_attack_pressed()


func _update_double_card_focus() -> void:
	var choosing_action := not double_resolving and not battle_over and not forced_switch and target_moves.is_empty()
	var available_allies := _player_command_slots()
	for card_index in double_panels.size():
		var card: Button = double_panels[card_index]["panel"]
		var can_target := card_index >= 2 and target_moves.has(card_index - 2)
		var can_command := choosing_action and available_allies.has(card_index)
		var current_actor := card_index == double_input_slot and not double_resolving and not battle_over
		card.disabled = not (can_target or can_command)
		card.focus_mode = Control.FOCUS_ALL if not card.disabled else Control.FOCUS_NONE
		var border := CARD_HIGHLIGHT if current_actor else CARD_BORDER
		card.add_theme_stylebox_override("disabled", _battle_panel_style(CARD_COLOR, border, 2 if current_actor else 1))
		if card_index < 2:
			card.add_theme_stylebox_override("normal", _battle_panel_style(CARD_COLOR, border, 2 if current_actor else 1))


func _queue_double_move(move: Dictionary, spent_move_id: String, target: int) -> void:
	var command_slots := _player_command_slots()
	if double_resolving or forced_switch or battle_over or not command_slots.has(double_input_slot):
		return
	var slot := double_input_slot
	double_commands = double_commands.filter(func(command: Dictionary) -> bool: return command.slot != slot)
	double_commands.append(_double_command(true, slot, target, move, spent_move_id))
	for next_slot: int in command_slots:
		if not double_commands.any(func(command: Dictionary) -> bool: return command.slot == next_slot):
			double_input_slot = next_slot
			_show_double_command_prompt()
			return
	_resolve_double_turn()


func _double_command(player_side: bool, slot: int, target: int, move: Dictionary, spent: String) -> Dictionary:
	var index := player_slots[slot] if player_side else opponent_slots[slot]
	var mon: Dictionary = battle_party[index] if player_side else opponent_party[index]
	return {
		"player_side": player_side, "slot": slot, "index": index, "target": target,
		"move": move, "spent": spent, "speed": _effective_stat(mon, "speed"),
		"priority": int(move.get("priority", 0)) + int(mon.get("next_move_priority", 0)), "tie": randf(),
	}


func _resolve_double_turn(action_log := "") -> void:
	if battle_over or double_resolving:
		return
	double_resolving = true
	target_moves.clear()
	target_back_button.hide()
	_update_double_card_focus()
	move_menu.hide()
	message_label.show()
	message_label.text = action_log
	action_button.show()
	_set_action_buttons_disabled(true)
	command_prompt.text = "Resolving turn…"
	_process_scheduled_effects("start_of_turn")
	var commands := double_commands.duplicate()
	if _is_companion_index(player_slots[1]) and party_hp[player_slots[1]] > 0:
		commands.append(_double_ai_command(true, 1, _living_slots(opponent_slots, opponent_party_hp)))
	var player_targets := _living_slots(player_slots, party_hp)
	if not player_targets.is_empty():
		for slot: int in _living_slots(opponent_slots, opponent_party_hp):
			commands.append(_double_ai_command(false, slot, player_targets))
	commands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.priority != b.priority:
			return a.priority > b.priority
		if a.speed != b.speed:
			return a.speed > b.speed
		return a.tie > b.tie
	)
	double_log = message_label.text
	for command: Dictionary in commands:
		await _execute_double_command(command)
	message_label.text = double_log
	_finish_double_turn()


func _double_ai_command(player_side: bool, slot: int, targets: Array[int]) -> Dictionary:
	var mon := battle_party[player_slots[slot]] if player_side else opponent_party[opponent_slots[slot]]
	var target := -1 if targets.is_empty() else int(targets.pick_random())
	var move_id := _choose_ai_move_id(mon, false)
	var move: Dictionary = battle_data["moves"].get(move_id, {})
	return _double_command(player_side, slot, target, move, move_id)


func _execute_double_command(command: Dictionary) -> void:
	var player_side: bool = command.player_side
	var slots := player_slots if player_side else opponent_slots
	var living := _living_slots(slots, party_hp if player_side else opponent_party_hp)
	if not living.has(command.slot) or slots[command.slot] != command.index:
		return
	var targets := _living_slots(opponent_slots, opponent_party_hp) if player_side else _living_slots(player_slots, party_hp)
	if targets.is_empty():
		return
	var target := int(command.target) if targets.has(command.target) else int(targets.pick_random())
	_bind_double_combatants(command.slot if player_side else target, target if player_side else command.slot)
	message_label.text = ""
	var mon := player if player_side else opponent
	if command.move.is_empty():
		if _can_use_move(mon):
			message_label.text = "%s had no move to use." % mon["name"]
		_record_successful_move(mon, command.spent)
	elif not _is_move_selectable(mon, command.spent):
		message_label.text = "%s couldn't use %s." % [mon["name"], command.move["name"]]
	elif player_side:
		var move: Dictionary = command.move
		if _is_companion_index(command.index) and bool(move.get("calls_random_move", false)):
			move = _choose_random_called_move()
		await _perform_player_attack(move, command.spent)
	else:
		await _perform_enemy_attack(false, command.spent)
	if not message_label.text.strip_edges().is_empty():
		double_log += ("\n" if not double_log.is_empty() else "") + message_label.text.strip_edges()
		message_label.text = double_log
		_cap_battle_log()
		double_log = message_label.text
		await get_tree().create_timer(BATTLE_SPEED.seconds(0.6)).timeout


func _finish_double_turn() -> void:
	_discard_fainted_effects()
	_apply_end_turn_effects()
	for player_side: bool in [true, false]:
		var slots := player_slots if player_side else opponent_slots
		var hp := party_hp if player_side else opponent_party_hp
		var members := battle_party if player_side else opponent_party
		for slot in slots.size():
			var index := slots[slot]
			if index < 0 or hp[index] > 0:
				continue
			var mon: Dictionary = members[index]
			_remove_effects_owned_by(mon)
			_clear_double_infatuation(player_side, index)
			message_label.text += "\n%s fainted." % mon["name"]
			if not player_side:
				experience_earned += _experience_for(mon)
			slots[slot] = -1
			_refresh_double_slot(player_side, slot)
	if _conscious_indices(party_hp).is_empty():
		_end_battle("Every party member has fainted. You lose!")
	elif _conscious_indices(opponent_party_hp).is_empty():
		player_won = true
		_end_battle("You win! The participants share %d EXP." % experience_earned)
	else:
		if companion_party_index >= 0 and player_slots[1] == -1:
			for index in range(companion_party_index, party_hp.size()):
				if party_hp[index] > 0:
					_replace_double_slot(true, 1, index)
					break
		for slot in opponent_slots.size():
			var reserves := _double_reserves(false)
			if opponent_slots[slot] == -1 and not reserves.is_empty():
				_replace_double_slot(false, slot, reserves[0])
		_continue_double_replacements()


func _double_reserves(player_side: bool) -> Array[int]:
	var slots := player_slots if player_side else opponent_slots
	var hp := party_hp if player_side else opponent_party_hp
	return _conscious_indices(hp).filter(func(index: int) -> bool: return not slots.has(index) and (not player_side or not _is_companion_index(index)))


func _double_switch_options(player_side: bool) -> Array[int]:
	if player_side and _is_companion_index(active_party_index):
		return []
	return _double_reserves(player_side)


func _switch_double_battler(player_side: bool, pass_modifiers: bool) -> void:
	var reserves := _double_switch_options(player_side)
	if reserves.is_empty():
		return
	var slots := player_slots if player_side else opponent_slots
	var slot := slots.find(active_party_index if player_side else active_opponent_index)
	var outgoing := player if player_side else opponent
	var modifiers: Dictionary = outgoing["stat_modifiers"].duplicate()
	_replace_double_slot(player_side, slot, int(reserves.pick_random()))
	if pass_modifiers:
		var incoming := player if player_side else opponent
		incoming["stat_modifiers"] = modifiers
		message_label.text += " It inherited %s's stat changes." % outgoing["name"]


func _clear_double_infatuation(source_is_player: bool, source_index: int) -> void:
	var side := "player" if source_is_player else "opponent"
	var members := opponent_party if source_is_player else battle_party
	for mon: Dictionary in members:
		if mon["infatuation_source_side"] == side and mon["infatuation_source_index"] == source_index:
			_clear_infatuation(mon)


func _discard_fainted_effects() -> void:
	for effect: Variant in battle_effects.duplicate():
		if not effect.owner_battler.is_empty() and _double_art_of(effect.owner_battler) == null:
			battle_effects.erase(effect)


func _replace_double_slot(player_side: bool, slot: int, index: int) -> void:
	var slots := player_slots if player_side else opponent_slots
	var members := battle_party if player_side else opponent_party
	if slots[slot] >= 0:
		var outgoing: Dictionary = members[slots[slot]]
		_remove_effects_owned_by(outgoing)
		_clear_double_infatuation(player_side, slots[slot])
		_clear_confusion(outgoing)
		outgoing["light_exposed"] = false
		outgoing["dark_exposed"] = false
		outgoing["seeded_by_side"] = ""
		for stat: String in COMBAT_STATS:
			outgoing["stat_modifiers"][stat] = NEUTRAL_STAT_MODIFIER
		_reset_switch_scoped_effects(outgoing)
	slots[slot] = index
	if player_side and not participating_party_indices.has(index):
		participating_party_indices.append(index)
	_bind_double_combatants(slot if player_side else -1, -1 if player_side else slot)
	var incoming: Dictionary = members[index]
	var trainer := "You" if player_side else "The trainer"
	if player_side and _is_companion_index(index):
		trainer = str(incoming.get("companion_name", "Your companion"))
	message_label.text += "\n%s sent out %s!" % [trainer, incoming["name"]]
	_apply_weather_presence_condition(incoming, player_side)
	_refresh_double_slot(player_side, slot)


func _continue_double_replacements() -> void:
	double_replacement_slot = player_slots.find(-1)
	if companion_party_index >= 0 and double_replacement_slot == 1:
		double_replacement_slot = -1
	if double_replacement_slot >= 0 and not _double_reserves(true).is_empty():
		forced_switch = true
		command_prompt.text = "Choose a replacement."
		_show_switch_choices()
		return
	forced_switch = false
	switch_panel.hide()
	_cap_battle_log()
	double_log = message_label.text
	_begin_double_commands()


func _refresh_double_slot(player_side: bool, slot: int) -> void:
	var parts := double_panels[slot + (0 if player_side else 2)]
	var index := player_slots[slot] if player_side else opponent_slots[slot]
	parts["panel"].visible = index >= 0
	parts["square"].visible = index >= 0
	if index < 0:
		return
	var mon := battle_party[index] if player_side else opponent_party[index]
	if player_side:
		var badge := parts["panel"].get_node("CombatantHotkey") as Label
		badge.text = "AI" if _is_companion_index(index) else str(slot + 1)
	_set_fakemon_art(parts["square"], mon, "Player" if player_side else "Wild")
	_update_double_hp()


func _update_double_hp() -> void:
	for player_side: bool in [true, false]:
		var slots := player_slots if player_side else opponent_slots
		var hp := party_hp if player_side else opponent_party_hp
		var members := battle_party if player_side else opponent_party
		for slot in slots.size():
			var index := slots[slot]
			if index < 0:
				continue
			var mon: Dictionary = members[index]
			var parts := double_panels[slot + (0 if player_side else 2)]
			_update_combatant_card(parts, mon, hp[index])
			parts["square"].visible = hp[index] > 0


func _on_attack_pressed() -> void:
	if battle_over or (is_double_battle and not _player_command_slots().has(double_input_slot)):
		return
	if String(player.get("condition", "")) == "Confusion":
		var random_move_id := _choose_confused_move_id(player)
		if random_move_id.is_empty():
			message_label.text = "%s is confused, but has no usable move! " % player["name"]
			if is_double_battle:
				_queue_double_move({}, "", -1)
			return
		message_label.text = "%s is confused and chose a move at random! " % player["name"]
		_resolve_player_move(random_move_id)
		return
	command_prompt.text = "Choose a move for %s." % player["name"]
	_show_move_menu()


func _show_move_menu() -> void:
	_clear_move_menu()
	(move_menu.get_parent() as ScrollContainer).scroll_vertical = 0
	var has_usable_move := false
	for move_id: String in player["moves"]:
		var move: Dictionary = battle_data["moves"][move_id]
		var choice := Button.new()
		var class_label: String = String({"Physical": "Phys", "Special": "Spec", "Status": "Status"}.get(String(move["damage_class"]), String(move["damage_class"])))
		choice.text = "%s  ·  %s  ·  %s%s" % [move["name"], move["type"], class_label, "" if int(move["power"]) == 0 else "  ·  P%d" % move["power"]]
		choice.custom_minimum_size = Vector2(304, 25)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.add_theme_font_size_override("font_size", 13)
		choice.pressed.connect(_on_move_selected.bind(move_id))
		choice.disabled = not _is_move_selectable(player, move_id)
		has_usable_move = has_usable_move or not choice.disabled
		if choice.disabled:
			choice.tooltip_text = _move_unavailable_reason(player, move_id)
		if not is_double_battle:
			_add_move_effectiveness_indicator(choice, move)
		_add_move_choice(choice)
	_add_move_menu_cancel_button()
	if is_double_battle and not has_usable_move:
		var pass_button := Button.new()
		pass_button.text = "Pass turn"
		pass_button.pressed.connect(_queue_double_move.bind({}, "", -1))
		move_menu.add_child(pass_button)
	message_label.hide()
	move_menu.show()
	_focus_first_battle_choice(move_menu)
	_set_action_buttons_disabled(true)


func _on_move_selected(move_id: String) -> void:
	if battle_over or not battle_data["moves"].has(move_id) or not _is_move_selectable(player, move_id):
		return
	if not _move_condition_is_met(player, battle_data["moves"][move_id]):
		message_label.text = _move_unavailable_reason(player, move_id)
		return
	if bool(battle_data["moves"][move_id].get("calls_random_move", false)):
		_resolve_player_move_definition(_choose_random_called_move(), move_id)
		return
	if bool(battle_data["moves"][move_id].get("calls_another_move", false)) and not bool(battle_data["moves"][move_id].get("copies_opponent_last_move", false)):
		_show_called_move_menu(move_id)
		return
	_resolve_player_move(move_id)


func _show_called_move_menu(caller_id: String) -> void:
	_clear_move_menu()
	var available: Array[String] = []
	for learn_entry: Dictionary in player.get("learnset", []):
		if int(learn_entry.get("level", 1)) > int(player["level"]):
			continue
		var candidate_id := String(learn_entry.get("move", ""))
		if candidate_id == caller_id or player["moves"].has(candidate_id) or not battle_data["moves"].has(candidate_id):
			continue
		if bool(battle_data["moves"][candidate_id].get("calls_another_move", false)):
			continue
		available.append(candidate_id)
	if available.is_empty():
		if is_double_battle:
			_queue_double_move({}, caller_id, -1)
			return
		move_menu.hide()
		message_label.show()
		message_label.text = "%s used %s, but it could not recall an eligible move! " % [player["name"], battle_data["moves"][caller_id]["name"]]
		_record_successful_move(player, caller_id)
		await get_tree().create_timer(BATTLE_SPEED.seconds(0.6)).timeout
		_enemy_turn()
		return
	for candidate_id: String in available:
		var candidate: Dictionary = battle_data["moves"][candidate_id]
		var choice := Button.new()
		choice.text = "%s | %s | %s" % [candidate["name"], candidate["type"], candidate["damage_class"]]
		choice.pressed.connect(_on_called_move_selected.bind(caller_id, candidate_id))
		_add_move_choice(choice)
	_add_move_menu_cancel_button()
	_focus_first_battle_choice(move_menu)


func _add_move_choice(choice: Button) -> void:
	if move_shortcuts.size() < MOVE_SHORTCUT_COUNT:
		move_shortcuts.append(choice)
		choice.text = "[%d] %s" % [move_shortcuts.size(), choice.text]
	move_menu.add_child(choice)


func _focus_first_battle_choice(menu: Control) -> void:
	for child: Node in menu.get_children():
		if child is Button and not child.disabled:
			child.grab_focus()
			return


func _add_move_menu_cancel_button() -> void:
	var cancel := Button.new()
	cancel.text = "[Esc] Back"
	cancel.custom_minimum_size = Vector2(304, 25)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(_cancel_action_selection)
	move_menu.add_child(cancel)


func _cancel_action_selection() -> void:
	if battle_over or forced_switch:
		return
	if is_double_battle:
		_show_double_command_prompt()
		return
	move_menu.hide()
	switch_panel.hide()
	message_label.show()
	message_label.text = "Choose an action."
	command_prompt.text = "Command %s" % player["name"]
	_set_action_buttons_disabled(false)


func _on_called_move_selected(caller_id: String, called_move_id: String) -> void:
	_resolve_player_move(called_move_id, caller_id)


func _resolve_player_move(move_id: String, spent_move_id: String = "") -> void:
	_resolve_player_move_definition(battle_data["moves"][move_id], move_id if spent_move_id.is_empty() else spent_move_id)


func _resolve_player_move_definition(selected_move: Dictionary, spent_move_id: String) -> void:
	if is_double_battle:
		_select_double_target(selected_move, spent_move_id)
		return
	_process_scheduled_effects("start_of_turn")
	move_menu.hide()
	message_label.show()
	opponent_was_replaced_this_action = false
	_set_action_buttons_disabled(true)
	var enemy_move_id := _choose_enemy_move_id()
	var player_priority := int(selected_move.get("priority", 0)) + int(player.get("next_move_priority", 0))
	var enemy_priority := int(battle_data["moves"][enemy_move_id].get("priority", 0)) + int(opponent.get("next_move_priority", 0))
	var player_goes_first := player_priority > enemy_priority or (player_priority == enemy_priority and _effective_stat(player, "speed") >= _effective_stat(opponent, "speed"))
	if player_goes_first:
		if await _perform_player_attack(selected_move, spent_move_id):
			return
		await get_tree().create_timer(BATTLE_SPEED.seconds(0.6)).timeout
		await _perform_enemy_attack(true, enemy_move_id)
	else:
		if await _perform_enemy_attack(false, enemy_move_id):
			return
		_set_action_buttons_disabled(true)
		await get_tree().create_timer(BATTLE_SPEED.seconds(0.6)).timeout
		if not await _perform_player_attack(selected_move, spent_move_id) and not _finish_turn_conditions():
			_set_action_buttons_disabled(false)


func _perform_player_attack(move: Dictionary, move_id: String = "") -> bool:
	if not _can_use_move(player, move):
		return false
	if move_id.is_empty():
		move_id = _move_id_for(move)
	_record_successful_move(player, move_id)
	if bool(move.get("copies_opponent_last_move", false)):
		var copied_move := _copy_last_move(opponent)
		if copied_move.is_empty():
			message_label.text = "%s used %s, but it failed because the foe had no valid last move! " % [player["name"], move["name"]]
			return false
		message_label.text = "%s used Mimic and copied %s! " % [player["name"], copied_move["name"]]
		move = copied_move
	if bool(move.get("random_party_switch", false)) and _available_random_switch_indices().is_empty():
		message_label.text = "%s used %s, but it failed because no other conscious party member could switch in! " % [player["name"], move["name"]]
		_apply_burn_after_move(true)
		_update_hp_ui()
		return _finish_turn_conditions() if not is_double_battle and player_hp == 0 else false
	if String(move["damage_class"]) == "Status":
		message_label.text += " %s used %s! " % [player["name"], move["name"]]
		await _animate_status_move(move, true)
		if bool(move.get("force_random_opponent_switch", false)):
			if _apply_whirlwind(true):
				return true
			_apply_burn_after_move(true)
			return false
		_apply_status_move(player, opponent, move, true)
		_create_scheduled_effect_from_move(move, player, opponent, true)
		_apply_burn_after_move(true)
		_update_hp_ui()
		if is_double_battle and bool(move.get("random_party_switch", false)) and player_hp > 0:
			_random_switch_player(bool(move.get("passes_stat_modifiers", false)))
		return _finish_turn_conditions() if not is_double_battle and player_hp == 0 else false
	var result: Dictionary
	if bool(opponent.get("protected", false)):
		await _animate_move_to_impact(move, player_square, opponent_square, "hit_1")
		result = {"damage": 0, "hits": 0}
		result["damage"] = 0
		message_label.text = "%s used %s! %s protected itself! " % [player["name"], move["name"], opponent["name"]]
	else:
		result = await _resolve_damage_hits(player, opponent, move, false, player_square, opponent_square)
		_record_received_move(opponent, player, move, int(result["damage"]))
		message_label.text = _attack_message(player, move, result)
	if int(result["damage"]) > 0:
		_try_inflict_condition(opponent, move, player, true)
		if randf() < float(move.get("target_stat_change_chance", 1.0)):
			_apply_target_stat_changes(opponent, move.get("target_stat_changes", []))
	_apply_after_damage_effects(player, opponent, move, true, int(result["damage"]))
	_create_scheduled_effect_from_move(move, player, opponent, true, int(result["damage"]))
	if bool(move.get("cleanse_user_party", false)):
		_cleanse_party(battle_party)
	_apply_condemned_backlash(player, true, move)
	_apply_burn_after_move(true)
	_update_hp_ui()
	if bool(move.get("random_party_switch", false)) and player_hp > 0:
		_random_switch_player(bool(move.get("passes_stat_modifiers", false)))
	if is_double_battle:
		return false
	if opponent_hp == 0:
		return _finish_turn_conditions()
	if player_hp == 0:
		return _finish_turn_conditions()
	return false


func _choose_enemy_move_id(allow_unavailable := true) -> String:
	return _choose_ai_move_id(opponent, allow_unavailable)


func _choose_ai_move_id(mon: Dictionary, allow_unavailable: bool) -> String:
	var move_ids: Array = mon["moves"]
	var available_move_ids := move_ids.filter(func(id: String) -> bool: return _is_move_selectable(mon, id))
	if available_move_ids.is_empty():
		if not allow_unavailable:
			return ""
		available_move_ids = move_ids
	return String(available_move_ids.pick_random())


func _choose_confused_move_id(mon: Dictionary) -> String:
	var available: Array[String] = []
	for move_id: String in mon.get("moves", []):
		if battle_data["moves"].has(move_id) and _is_move_selectable(mon, move_id):
			available.append(move_id)
	return "" if available.is_empty() else String(available.pick_random())


func _choose_random_called_move() -> Dictionary:
	var eligible: Array[String] = []
	for candidate_id: String in battle_data["moves"]:
		var candidate: Dictionary = battle_data["moves"][candidate_id]
		if not bool(candidate.get("calls_another_move", false)) and not bool(candidate.get("copies_opponent_last_move", false)):
			eligible.append(candidate_id)
	var called: Dictionary = battle_data["moves"][String(eligible.pick_random())].duplicate(true)
	called["ignore_sleep_lock"] = true
	return called


func _perform_enemy_attack(end_turn: bool = true, selected_move_id: String = "") -> bool:
	if battle_over:
		return true
	var move_id := selected_move_id if not selected_move_id.is_empty() else _choose_enemy_move_id()
	var move: Dictionary = battle_data["moves"][move_id]
	if not _can_use_move(opponent, move):
		if end_turn:
			if _finish_turn_conditions():
				return true
			_set_action_buttons_disabled(false)
		return false
	if opponent_was_replaced_this_action or not opponent["moves"].has(move_id):
		move_id = _choose_enemy_move_id()
	opponent_was_replaced_this_action = false
	move = battle_data["moves"][move_id]
	if bool(move.get("calls_random_move", false)):
		move = _choose_random_called_move()
	_record_successful_move(opponent, move_id)
	if bool(move.get("copies_opponent_last_move", false)):
		var copied_move := _copy_last_move(player)
		if copied_move.is_empty():
			message_label.text = "%s used %s, but it failed because the foe had no valid last move! " % [opponent["name"], move["name"]]
			return false
		message_label.text = "%s used Mimic and copied %s! " % [opponent["name"], copied_move["name"]]
		move = copied_move
	if bool(move.get("random_party_switch", false)) and (not is_double_battle or _double_reserves(false).is_empty()):
		message_label.text = "%s used %s, but it failed because no other conscious party member could switch in! " % [opponent["name"], move["name"]]
		_apply_burn_after_move(false)
		_update_hp_ui()
		if end_turn:
			if _finish_turn_conditions():
				return true
			_set_action_buttons_disabled(false)
		return false
	if String(move["damage_class"]) == "Status":
		message_label.text += " %s used %s! " % [opponent["name"], move["name"]]
		await _animate_status_move(move, false)
		if bool(move.get("force_random_opponent_switch", false)):
			if _apply_whirlwind(false):
				return true
			if end_turn:
				_finish_turn_conditions()
			return false
		_apply_status_move(opponent, player, move, false)
		_create_scheduled_effect_from_move(move, opponent, player, false)
		_apply_burn_after_move(false)
		_update_hp_ui()
		if not is_double_battle and opponent_hp == 0:
			return _finish_turn_conditions()
		if is_double_battle and bool(move.get("random_party_switch", false)) and opponent_hp > 0:
			_switch_double_battler(false, bool(move.get("passes_stat_modifiers", false)))
		if end_turn:
			if _finish_turn_conditions():
				return true
			_set_action_buttons_disabled(false)
		return false
	var result: Dictionary
	if bool(player.get("protected", false)):
		await _animate_move_to_impact(move, opponent_square, player_square, "hit_1")
		result = {"damage": 0, "hits": 0}
		result["damage"] = 0
		message_label.text = "%s used %s! %s protected itself! " % [opponent["name"], move["name"], player["name"]]
	else:
		result = await _resolve_damage_hits(opponent, player, move, true, opponent_square, player_square)
		_record_received_move(player, opponent, move, int(result["damage"]))
		message_label.text = _attack_message(opponent, move, result)
	if int(result["damage"]) > 0:
		_try_inflict_condition(player, move, opponent, false)
		if randf() < float(move.get("target_stat_change_chance", 1.0)):
			_apply_target_stat_changes(player, move.get("target_stat_changes", []))
	_apply_after_damage_effects(opponent, player, move, false, int(result["damage"]))
	_create_scheduled_effect_from_move(move, opponent, player, false, int(result["damage"]))
	if bool(move.get("cleanse_user_party", false)):
		_cleanse_party(opponent_party if is_double_battle else [opponent])
	_apply_condemned_backlash(opponent, false, move)
	_apply_burn_after_move(false)
	_update_hp_ui()
	if is_double_battle:
		if bool(move.get("random_party_switch", false)) and opponent_hp > 0:
			_switch_double_battler(false, bool(move.get("passes_stat_modifiers", false)))
		return false
	if player_hp == 0:
		return _finish_turn_conditions()
	if opponent_hp == 0:
		return _finish_turn_conditions()
	if end_turn:
		if _finish_turn_conditions():
			return true
		_set_action_buttons_disabled(false)
	return false


func _animate_status_move(move: Dictionary, player_side: bool) -> void:
	var caster := player_square if player_side else opponent_square
	var target := opponent_square if player_side else player_square
	if is_double_battle and not _move_targets_foe(move):
		await _animate_move_to_impact(move, caster, caster)
		return
	await _animate_move_to_impact(move, caster, target)
	_record_received_move(opponent if player_side else player, player if player_side else opponent, move, 0)


func _ensure_condition_fields(mon: Dictionary) -> void:
	mon["condition"] = String(mon.get("condition", ""))
	mon["condition_turns"] = int(mon.get("condition_turns", 0))
	mon["flinched"] = false
	mon["infatuation_stacks"] = 0
	mon["infatuation_source_gender"] = ""
	mon["infatuation_source_side"] = ""
	mon["infatuation_source_index"] = -1
	mon["light_exposed"] = false
	mon["dark_exposed"] = false
	mon["stat_modifiers"] = {}
	for stat: String in COMBAT_STATS:
		mon["stat_modifiers"][stat] = NEUTRAL_STAT_MODIFIER
	mon["move_cooldowns"] = {}
	mon["last_successful_move"] = ""
	mon["disabled_move"] = ""
	mon["disabled_turns"] = 0
	mon["protected"] = false
	mon["protect_chain"] = 0
	mon["battle_types_override"] = []
	mon["nest_turns"] = 0
	mon["cannot_faint_turns"] = 0
	mon["must_recharge"] = false
	mon["ignore_next_move_self_damage"] = false
	mon["voluntary_switch_block_turns"] = 0
	mon["seeded_by_side"] = ""
	mon["weakness_suppressions"] = {}
	mon["last_received_damage"] = 0
	mon["last_received_damage_class"] = ""
	mon.erase("damage_sources_this_turn")
	mon["tormented"] = false
	mon["charged_type"] = ""
	mon["charge_multiplier"] = 1.0
	mon["charge_turns"] = 0
	mon["condition_immunities"] = []
	mon["condition_immunity_turns"] = 0
	mon["next_move_priority"] = 0
	mon["reactive_poison_damage_class"] = ""
	mon["reactive_poison_turns"] = 0
	mon["fey_infatuation_bonus_used"] = false
	mon["turns_on_field"] = 0
	mon["materialized_special_moves"] = false
	mon["dormancy_pending"] = false
	mon["dormancy_animation_id"] = ""


func _apply_status_move(user: Dictionary, target: Dictionary, move: Dictionary, user_is_player: bool) -> void:
	if bool(move.get("counter_last_physical_damage", false)):
		_apply_counter(user, target, user_is_player)
		return
	var had_condition := _has_any_special_condition(user)
	var fixed_heal_fraction := _move_effect_float(move, "fixed_max_hp_heal_fraction", 0.0)
	if fixed_heal_fraction > 0.0:
		_heal_fixed_max_hp(user, fixed_heal_fraction, user_is_player)
	if bool(move.get("cures_conditions", false)):
		_cure_conditions(user)
	if bool(move.get("dormancy", false)):
		_remove_all_removable_conditions(user)
		user["dormancy_pending"] = true
		user["dormancy_animation_id"] = String(move.get("wake_animation_id", ""))
	if bool(move.get("cures_one_condition", false)):
		_remove_one_condition(user)
	if not String(move.get("self_condition", "")).is_empty():
		_inflict_self_condition(user, String(move["self_condition"]), user_is_player)
	if move.has("stat_changes"):
		_apply_stat_changes(user, move["stat_changes"])
	var recoil_fraction := float(move.get("recoil_max_hp_fraction", 0.0))
	if recoil_fraction > 0.0:
		_apply_max_hp_recoil(user, user_is_player, recoil_fraction)
		user["ignore_next_move_self_damage"] = false
	if move.has("target_stat_changes"):
		var conditional_egg: Dictionary = move.get("target_egg_group_condition", {})
		if conditional_egg.is_empty() or not target.get("egg_groups", []).has(String(conditional_egg.get("egg_group", ""))) or not bool(conditional_egg.get("replaces_target_stat_changes", false)):
			_apply_target_stat_changes(target, move["target_stat_changes"])
	var conditional_egg: Dictionary = move.get("target_egg_group_condition", {})
	if not conditional_egg.is_empty() and target.get("egg_groups", []).has(String(conditional_egg.get("egg_group", ""))):
		_try_inflict_condition(target, {"condition": String(conditional_egg.get("condition", "")), "condition_chance": float(conditional_egg.get("condition_chance", 1.0))}, user, user_is_player)
	var conditional_weather: Dictionary = move.get("weather_target_condition", {})
	if not conditional_weather.is_empty() and weather == String(conditional_weather.get("weather", "")):
		_try_inflict_condition(target, {"condition": String(conditional_weather.get("condition", "")), "condition_chance": float(conditional_weather.get("condition_chance", 1.0))}, user, user_is_player)
	if not String(move.get("condition", "")).is_empty():
		var condition_move := move
		var conditional: Dictionary = move.get("condition_chance_if_target_type", {})
		if not conditional.is_empty() and _fakemon_types(target).has(String(conditional.get("type", ""))):
			condition_move = move.duplicate(true)
			condition_move["condition_chance"] = float(conditional.get("chance", move.get("condition_chance", 0.0)))
		_try_inflict_condition(target, condition_move, user, user_is_player)
	if bool(move.get("protect", false)):
		_apply_protection(user, move)
	if bool(move.get("torment_target", false)):
		target["tormented"] = true
		message_label.text += " %s was tormented and cannot repeat its last move! " % target["name"]
	if not String(move.get("charge_type", "")).is_empty():
		user["charged_type"] = String(move["charge_type"])
		user["charge_multiplier"] = float(move.get("charge_multiplier", 1.0))
		user["charge_turns"] = 2
		message_label.text += " %s charged its %s attacks! " % [user["name"], user["charged_type"]]
	if not move.get("next_turn_condition_immunities", []).is_empty():
		user["condition_immunities"] = move["next_turn_condition_immunities"].duplicate(true)
		user["condition_immunity_turns"] = 2
		message_label.text += " %s prepared itself against disruption! " % user["name"]
	if not String(move.get("reactive_poison_damage_class", "")).is_empty():
		user["reactive_poison_damage_class"] = String(move["reactive_poison_damage_class"])
		user["reactive_poison_turns"] = int(move.get("reactive_poison_turns", 2))
	if int(move.get("disable_last_move_turns", 0)) > 0:
		_disable_last_move(target, int(move["disable_last_move_turns"]))
	if not String(move.get("sets_weather", "")).is_empty():
		_set_weather(String(move["sets_weather"]))
	if bool(move.get("materialize_special_moves", false)):
		user["materialized_special_moves"] = true
		message_label.text += " %s's special moves became physical until it switches out! " % user["name"]
	if bool(move.get("nest", false)):
		_apply_nest(user, user_is_player)
	if int(move.get("cannot_faint_turns", 0)) > 0:
		_apply_cannot_faint(user, int(move["cannot_faint_turns"]))
	if bool(move.get("reset_all_stat_changes", false)):
		_reset_all_stat_changes()
	if bool(move.get("ignore_next_move_self_damage", false)):
		user["ignore_next_move_self_damage"] = true
		message_label.text += " %s focused inward. " % user["name"]
	if bool(move.get("bloom_healing", false)):
		var heal_percent := 10 + int(floor(float(user["level"]) / 5.0)) + int(_move_effect_float(move, "bloom_heal_percent_bonus", 0.0))
		_heal_mon(user, int(floor(float(user["max_hp"]) * float(heal_percent) / 100.0)), user_is_player)
	if bool(move.get("regrow", false)):
		_apply_regrow(user, user_is_player, _move_effect_float(move, "regrow_heal_fraction", 0.1))
	if bool(move.get("paradise_bloom", false)):
		_apply_paradise_bloom(user, user_is_player)
	if move.has("cure_or_stat_change"):
		if had_condition:
			_remove_all_removable_conditions(user)
			message_label.text += " %s's conditions were cured. " % user["name"]
		else:
			_apply_stat_changes(user, move["cure_or_stat_change"])
	if move.has("weather_stat_effects"):
		_apply_weather_stat_effect(user, move, user_is_player)
	if move.has("random_stat_or_hp_boosts"):
		_apply_random_stat_or_hp_boosts(user, move["random_stat_or_hp_boosts"], user_is_player)
	_apply_fey_gardens_healing_bonus(user, move, user_is_player)


func _apply_weather_stat_effect(user: Dictionary, move: Dictionary, user_is_player: bool) -> void:
	var effects: Dictionary = move.get("weather_stat_effects", {})
	var effect_key := "no_weather" if weather.is_empty() else weather
	var effect: Dictionary = effects.get(effect_key, effects.get("other_weather", {}))
	_apply_stat_changes(user, effect.get("stat_changes", []))
	_heal_fixed_max_hp(user, float(effect.get("heal_max_hp_fraction", 0.0)), user_is_player)


func _apply_random_stat_or_hp_boosts(user: Dictionary, config: Dictionary, user_is_player: bool) -> Array[String]:
	var choices: Array[String] = ["hp"]
	for stat: String in COMBAT_STATS:
		choices.append(stat)
	choices.shuffle()
	var selected: Array[String] = []
	var count := mini(int(config.get("count", 3)), choices.size())
	for index in count:
		var choice := choices[index]
		selected.append(choice)
		if choice == "hp":
			_heal_fixed_max_hp(user, float(config.get("hp_heal_fraction", 0.1)), user_is_player)
		else:
			_apply_stat_changes(user, [{"stat": choice, "amount": float(config.get("stat_amount", 0.1))}])
	return selected


func _inflict_self_condition(user: Dictionary, condition: String, user_is_player: bool) -> void:
	user["condition"] = condition
	var condition_data: Dictionary = battle_data["conditions"].get(condition, {})
	user["condition_turns"] = randi_range(int(condition_data.get("minimum_turns", 1)), int(condition_data.get("maximum_turns", 1)))
	message_label.text += " %s became %s! " % [user["name"], condition.to_lower()]
	_update_hp_ui()


func _apply_counter(user: Dictionary, target: Dictionary, user_is_player: bool) -> void:
	if String(user.get("last_received_damage_class", "")) != "Physical" or int(user.get("last_received_damage", 0)) <= 0:
		message_label.text += " But it failed because the last move was not a damaging physical move. "
		return
	var damage := int(user["last_received_damage"]) * 2
	var actual_damage := _apply_hp_damage(target, damage, not user_is_player)
	message_label.text += " %s countered for %d damage! " % [user["name"], actual_damage]


func _record_received_move(target: Dictionary, source: Dictionary, move: Dictionary, damage: int) -> void:
	if damage > 0:
		var sources: Array = target.get("damage_sources_this_turn", [])
		sources.append(_battler_effect_key(source, is_same(source, player)))
		target["damage_sources_this_turn"] = sources
	target["last_received_damage_class"] = _resolved_damage_class(source, move)
	target["last_received_damage"] = damage


func _apply_stat_changes(mon: Dictionary, changes: Array) -> void:
	var modifiers: Dictionary = mon["stat_modifiers"]
	for change: Dictionary in changes:
		var stat := String(change["stat"])
		if not COMBAT_STATS.has(stat):
			continue
		var amount := float(change["amount"])
		var current := float(modifiers.get(stat, NEUTRAL_STAT_MODIFIER))
		if amount > 0.0 and current >= MAX_POSITIVE_STAT_MODIFIER:
			message_label.text += " %s's %s cannot go up any further! " % [mon["name"], _stat_display_name(stat)]
			continue
		var updated := minf(MAX_POSITIVE_STAT_MODIFIER, current + amount) if amount > 0.0 else current + amount
		modifiers[stat] = updated
		message_label.text += " %s's %s %s!" % [mon["name"], _stat_display_name(stat), "rose" if amount > 0.0 else "fell"]


func _apply_target_stat_changes(mon: Dictionary, changes: Array) -> void:
	if weather != "Fey Gardens" or not (_fakemon_types(mon).has("Plant") or _fakemon_types(mon).has("Mystic")):
		_apply_stat_changes(mon, changes)
		return
	var allowed: Array = []
	var protected_stats: Array = battle_data["weather"]["Fey Gardens"].get("protected_stats", [])
	for change: Dictionary in changes:
		if float(change.get("amount", 0.0)) < 0.0 and protected_stats.has(String(change.get("stat", ""))):
			message_label.text += " Fey Gardens protected %s's %s! " % [mon["name"], _stat_display_name(String(change["stat"]))]
		else:
			allowed.append(change)
	_apply_stat_changes(mon, allowed)


func _stat_display_name(stat: String) -> String:
	return {"attack": "Attack", "defense": "Defense", "special_attack": "Special Attack", "special_defense": "Special Defense", "speed": "Speed"}.get(stat, stat.capitalize())


func _effective_stat(mon: Dictionary, stat: String) -> float:
	var modifier := float(mon.get("stat_modifiers", {}).get(stat, NEUTRAL_STAT_MODIFIER))
	var value := float(mon[stat]) * modifier
	if stat == "speed" and String(mon.get("condition", "")) == "Slowed":
		value *= float(battle_data["conditions"]["Slowed"]["speed_multiplier"])
	return value


func _has_any_stat_change(mon: Dictionary) -> bool:
	for stat: String in COMBAT_STATS:
		if not is_equal_approx(float(mon.get("stat_modifiers", {}).get(stat, NEUTRAL_STAT_MODIFIER)), NEUTRAL_STAT_MODIFIER):
			return true
	return false


func _has_raised_stat(mon: Dictionary) -> bool:
	for stat: String in COMBAT_STATS:
		if float(mon.get("stat_modifiers", {}).get(stat, NEUTRAL_STAT_MODIFIER)) > NEUTRAL_STAT_MODIFIER:
			return true
	return false


func _resolved_damage_class(attacker: Dictionary, move: Dictionary) -> String:
	var damage_class := String(move.get("damage_class", "Status"))
	if damage_class == "Special" and bool(attacker.get("materialized_special_moves", false)):
		return "Physical"
	return damage_class


func _reset_switch_scoped_effects(mon: Dictionary) -> void:
	mon["turns_on_field"] = 0
	mon["materialized_special_moves"] = false


func _has_any_special_condition(mon: Dictionary) -> bool:
	return not String(mon.get("condition", "")).is_empty() or int(mon.get("infatuation_stacks", 0)) > 0 or not String(mon.get("seeded_by_side", "")).is_empty()


func _remove_all_removable_conditions(mon: Dictionary) -> int:
	var removed := 0
	if not String(mon.get("condition", "")).is_empty():
		removed += 1
	if int(mon.get("infatuation_stacks", 0)) > 0:
		removed += 1
	if not String(mon.get("seeded_by_side", "")).is_empty():
		removed += 1
	mon["condition"] = ""
	mon["condition_turns"] = 0
	mon["flinched"] = false
	mon["seeded_by_side"] = ""
	_clear_infatuation(mon)
	return removed


func _remove_one_condition(mon: Dictionary) -> int:
	if not String(mon.get("condition", "")).is_empty():
		mon["condition"] = ""
		mon["condition_turns"] = 0
		return 1
	if int(mon.get("infatuation_stacks", 0)) > 0:
		_clear_infatuation(mon)
		return 1
	if not String(mon.get("seeded_by_side", "")).is_empty():
		mon["seeded_by_side"] = ""
		return 1
	return 0


func _apply_paradise_bloom(mon: Dictionary, player_side: bool) -> int:
	var stage_count := 0
	for stat: String in COMBAT_STATS:
		var modifier := float(mon["stat_modifiers"].get(stat, NEUTRAL_STAT_MODIFIER))
		stage_count += int(round(absf(modifier - NEUTRAL_STAT_MODIFIER) * 10.0))
		mon["stat_modifiers"][stat] = NEUTRAL_STAT_MODIFIER
	var condition_count := _remove_all_removable_conditions(mon)
	var fraction := 0.15 + 0.1 * float(stage_count) + 0.2 * float(condition_count)
	_heal_fixed_max_hp(mon, fraction, player_side)
	message_label.text += " Paradise Bloom consumed %d stat stages and %d conditions. " % [stage_count, condition_count]
	return stage_count + condition_count


func _apply_fey_gardens_healing_bonus(mon: Dictionary, move: Dictionary, player_side: bool) -> void:
	if weather != "Fey Gardens" or not (_fakemon_types(mon).has("Plant") or _fakemon_types(mon).has("Mystic")):
		return
	var is_healing_move: bool = float(move.get("fixed_max_hp_heal_fraction", 0.0)) > 0.0 or bool(move.get("bloom_healing", false)) or bool(move.get("regrow", false)) or bool(move.get("paradise_bloom", false)) or float(move.get("drain_damage_fraction", 0.0)) > 0.0 or not move.get("heal_fraction_during_weather", {}).is_empty()
	if is_healing_move:
		_heal_fixed_max_hp(mon, float(battle_data["weather"]["Fey Gardens"].get("typed_healing_bonus_fraction", 0.1)), player_side)


func _apply_regrow(mon: Dictionary, player_side: bool, heal_fraction: float = 0.1) -> int:
	var removed := _remove_all_removable_conditions(mon)
	for stat: String in COMBAT_STATS:
		if not is_equal_approx(float(mon["stat_modifiers"].get(stat, NEUTRAL_STAT_MODIFIER)), NEUTRAL_STAT_MODIFIER):
			removed += 1
			mon["stat_modifiers"][stat] = NEUTRAL_STAT_MODIFIER
	if removed > 0:
		_heal_mon(mon, int(floor(float(mon["max_hp"]) * heal_fraction * float(removed))), player_side)
		message_label.text += " Regrow removed %d effects. " % removed
	else:
		message_label.text += " But there was nothing to regrow from. "
	return removed


func _heal_fixed_max_hp(mon: Dictionary, fraction: float, player_side: bool) -> void:
	_heal_mon(mon, maxi(1, int(floor(float(mon["max_hp"]) * fraction))), player_side)


func _apply_protection(mon: Dictionary, move: Dictionary = {}) -> void:
	var chain := int(mon.get("protect_chain", 0))
	var success_chance := float(move.get("protect_success_base", 1.0))
	if move.has("protect_success_decrement"):
		success_chance = maxf(0.0, success_chance - float(move["protect_success_decrement"]) * chain)
	else:
		success_chance *= pow(1.0 / 3.0, chain)
	if randf() <= success_chance:
		mon["protected"] = true
		mon["protect_chain"] = chain + 1
		message_label.text += " %s is protected. " % mon["name"]
	else:
		mon["protected"] = false
		message_label.text += " But it failed."


func _disable_last_move(target: Dictionary, turns: int) -> void:
	var last_move := String(target.get("last_successful_move", ""))
	if last_move.is_empty():
		message_label.text += " But there was no move to disable. "
		return
	target["disabled_move"] = last_move
	target["disabled_turns"] = turns
	message_label.text += " %s's %s was disabled! " % [target["name"], battle_data["moves"][last_move]["name"]]


func _set_weather(weather_name: String) -> void:
	weather = weather_name
	var weather_data: Dictionary = battle_data.get("weather", {}).get(weather_name, {})
	weather_turns_remaining = int(weather_data.get("duration", 3))
	if weather_name == "Fey Gardens":
		for mon: Dictionary in _field_members(true) + _field_members(false):
			mon["fey_infatuation_bonus_used"] = false
	message_label.text += " The weather became %s! " % weather_name
	if bool(weather_data.get("reset_stats_and_conditions_on_activation", false)):
		_reset_all_stat_changes()
		for mon: Dictionary in _field_members(true) + _field_members(false):
			_remove_all_removable_conditions(mon)
		message_label.text += " The winds swept away every condition. "
	for player_side: bool in [true, false]:
		for mon: Dictionary in _field_members(player_side):
			if not is_double_battle or _mon_hp(mon, player_side) > 0:
				_apply_weather_presence_condition(mon, player_side)
	weather_visuals.show_weather(weather, weather_turns_remaining)


func _apply_weather_presence_condition(mon: Dictionary, mon_is_player: bool) -> void:
	if weather.is_empty():
		return
	var effect: Dictionary = battle_data.get("weather", {}).get(weather, {}).get("presence_type_condition", {})
	if effect.is_empty() or not _fakemon_types(mon).has(String(effect.get("type", ""))):
		return
	_try_inflict_condition(mon, {
		"condition": String(effect.get("condition", "")),
		"condition_chance": float(effect.get("chance", 1.0))
	}, mon, mon_is_player)


func _move_effect_value(move: Dictionary, key: String, default_value: Variant) -> Variant:
	var overrides: Dictionary = move.get("weather_overrides", {})
	if not weather.is_empty() and overrides.has(weather):
		var weather_values: Dictionary = overrides[weather]
		if weather_values.has(key):
			return weather_values[key]
	return move.get(key, default_value)


func _move_effect_float(move: Dictionary, key: String, default_value: float) -> float:
	return float(_move_effect_value(move, key, default_value))


func _clear_weather() -> void:
	if weather.is_empty():
		return
	message_label.text += " The %s weather cleared. " % weather
	weather = ""
	weather_turns_remaining = 0
	weather_visuals.clear_weather()


func _apply_nest(mon: Dictionary, player_side: bool) -> void:
	var types := _fakemon_types(mon)
	var healing_fraction := 0.15
	if types.has("Air"):
		healing_fraction = 0.33
		types.erase("Air")
		if types.is_empty():
			types.append("Normal")
		mon["battle_types_override"] = types
		mon["nest_turns"] = 2
		message_label.text += " %s temporarily lost its Air typing. " % mon["name"]
	_heal_mon(mon, maxi(1, int(floor(float(mon["max_hp"]) * healing_fraction))), player_side)


func _heal_mon(mon: Dictionary, amount: int, player_side: bool) -> void:
	if is_double_battle:
		var old_hp := _mon_hp(mon, player_side)
		if old_hp > 0:
			var next_hp := mini(int(mon["max_hp"]), old_hp + amount)
			_write_double_hp(mon, next_hp, player_side)
			message_label.text += " %s restored %d HP. " % [mon["name"], next_hp - old_hp]
		return
	if player_side:
		var old_hp := player_hp
		player_hp = mini(int(mon["max_hp"]), player_hp + amount)
		party_hp[active_party_index] = player_hp
		message_label.text += " %s restored %d HP. " % [mon["name"], player_hp - old_hp]
	else:
		var old_hp := opponent_hp
		opponent_hp = mini(int(mon["max_hp"]), opponent_hp + amount)
		if active_opponent_index < opponent_party_hp.size():
			opponent_party_hp[active_opponent_index] = opponent_hp
		message_label.text += " %s restored %d HP. " % [mon["name"], opponent_hp - old_hp]


func _apply_cannot_faint(mon: Dictionary, turns: int) -> void:
	mon["cannot_faint_turns"] = maxi(int(mon.get("cannot_faint_turns", 0)), turns)
	message_label.text += " %s cannot be reduced below 1 HP! " % mon["name"]


func _reset_all_stat_changes() -> void:
	for mon: Dictionary in _field_members(true) + _field_members(false):
		for stat: String in COMBAT_STATS:
			mon["stat_modifiers"][stat] = NEUTRAL_STAT_MODIFIER
	message_label.text += " All stat changes were reset. "


func _tick_temporary_state(mon: Dictionary) -> void:
	mon["turns_on_field"] = int(mon.get("turns_on_field", 0)) + 1
	if int(mon.get("nest_turns", 0)) > 0:
		mon["nest_turns"] = int(mon["nest_turns"]) - 1
		if int(mon["nest_turns"]) == 0:
			mon["battle_types_override"] = []
			message_label.text += " %s regained its Air typing. " % mon["name"]
	if int(mon.get("cannot_faint_turns", 0)) > 0:
		mon["cannot_faint_turns"] = int(mon["cannot_faint_turns"]) - 1
	if int(mon.get("voluntary_switch_block_turns", 0)) > 0:
		mon["voluntary_switch_block_turns"] = int(mon["voluntary_switch_block_turns"]) - 1
	if int(mon.get("charge_turns", 0)) > 0:
		mon["charge_turns"] = int(mon["charge_turns"]) - 1
		if int(mon["charge_turns"]) == 0:
			mon["charged_type"] = ""
			mon["charge_multiplier"] = 1.0
	if int(mon.get("condition_immunity_turns", 0)) > 0:
		mon["condition_immunity_turns"] = int(mon["condition_immunity_turns"]) - 1
		if int(mon["condition_immunity_turns"]) == 0:
			mon["condition_immunities"] = []
	if int(mon.get("reactive_poison_turns", 0)) > 0:
		mon["reactive_poison_turns"] = int(mon["reactive_poison_turns"]) - 1
		if int(mon["reactive_poison_turns"]) == 0:
			mon["reactive_poison_damage_class"] = ""
	var suppressions: Dictionary = mon.get("weakness_suppressions", {})
	for suppressed_type: String in suppressions.keys():
		suppressions[suppressed_type] = int(suppressions[suppressed_type]) - 1
		if int(suppressions[suppressed_type]) <= 0:
			suppressions.erase(suppressed_type)


func _is_move_selectable(mon: Dictionary, move_id: String) -> bool:
	if String(mon.get("disabled_move", "")) == move_id and int(mon.get("disabled_turns", 0)) > 0:
		return false
	if bool(mon.get("tormented", false)) and String(mon.get("last_successful_move", "")) == move_id:
		return false
	return int(mon.get("move_cooldowns", {}).get(move_id, 0)) <= 0 and _move_condition_is_met(mon, battle_data["moves"][move_id])


func _move_condition_is_met(mon: Dictionary, move: Dictionary) -> bool:
	var required := String(move.get("requires_user_condition", ""))
	return required.is_empty() or String(mon.get("condition", "")) == required


func _move_unavailable_reason(mon: Dictionary, move_id: String) -> String:
	var required := String(battle_data["moves"][move_id].get("requires_user_condition", ""))
	if not required.is_empty() and String(mon.get("condition", "")) != required:
		return "This move can only be used while %s. " % required.to_lower()
	if String(mon.get("disabled_move", "")) == move_id:
		return "This move is disabled. "
	if bool(mon.get("tormented", false)) and String(mon.get("last_successful_move", "")) == move_id:
		return "Torment prevents using the same move twice in a row. "
	return "This move cannot be used on consecutive turns. "


func _record_successful_move(mon: Dictionary, move_id: String) -> void:
	mon["next_move_priority"] = 0
	var cooldowns: Dictionary = mon["move_cooldowns"]
	for cooling_move: String in cooldowns.keys():
		if cooling_move != move_id:
			cooldowns[cooling_move] = maxi(0, int(cooldowns[cooling_move]) - 1)
	if int(mon.get("disabled_turns", 0)) > 0:
		mon["disabled_turns"] = int(mon["disabled_turns"]) - 1
		if int(mon["disabled_turns"]) <= 0:
			mon["disabled_move"] = ""
	if not move_id.is_empty():
		var move: Dictionary = battle_data["moves"][move_id]
		if int(move.get("reuse_delay", 0)) > 0:
			cooldowns[move_id] = int(move["reuse_delay"])
		if not bool(move.get("protect", false)):
			mon["protect_chain"] = 0
		mon["last_successful_move"] = move_id


func _move_id_for(move: Dictionary) -> String:
	for move_id: String in battle_data["moves"]:
		if battle_data["moves"][move_id] == move:
			return move_id
	return ""


func _copy_last_move(target: Dictionary) -> Dictionary:
	var last_move_id := String(target.get("last_successful_move", ""))
	if last_move_id.is_empty() or not battle_data["moves"].has(last_move_id):
		return {}
	var copied: Dictionary = battle_data["moves"][last_move_id]
	if bool(copied.get("calls_another_move", false)) or bool(copied.get("copies_opponent_last_move", false)):
		return {}
	return copied


func _apply_whirlwind(user_is_player: bool = true) -> bool:
	if is_wild_battle:
		escaped = true
		_end_battle("The wild battle ended in a whirlwind! ")
		return true
	if is_double_battle:
		if _double_switch_options(not user_is_player).is_empty():
			message_label.text += " But it failed because there was no conscious reserve. "
		else:
			_switch_double_battler(not user_is_player, false)
		return false
	if user_is_player:
		var available := _available_opponent_switch_indices()
		if available.is_empty():
			message_label.text += " But it failed because the trainer has no other conscious Fakemon. "
			return false
		_switch_opponent(int(available.pick_random()), true)
	else:
		var available := _available_random_switch_indices()
		if available.is_empty():
			message_label.text += " But it failed because there is no other conscious party member. "
			return false
		_random_switch_player(false)
	return false


func _cleanse_party(members: Array) -> void:
	for member: Dictionary in members:
		member["condition"] = ""
		member["condition_turns"] = 0
		member["flinched"] = false
		_clear_infatuation(member)
	message_label.text += " The user's party was cleansed. "


func _can_use_move(mon: Dictionary, move: Dictionary = {}) -> bool:
	if not _move_condition_is_met(mon, move):
		message_label.text = "%s cannot use %s right now! " % [mon["name"], move.get("name", "that move")]
		return false
	if bool(mon.get("must_recharge", false)):
		mon["must_recharge"] = false
		message_label.text = "%s must recover and cannot act! " % mon["name"]
		return false
	if bool(mon.get("flinched", false)):
		mon["flinched"] = false
		message_label.text = "%s flinched and couldn't move! " % mon["name"]
		return false
	var condition := String(mon.get("condition", ""))
	if condition == "Despairing" and randf() < float(battle_data["conditions"]["Despairing"]["move_failure_chance"]):
		message_label.text = "%s despaired and lost its turn! " % mon["name"]
		return false
	if condition == "Paralyzed" and randf() < float(battle_data["conditions"]["Paralyzed"]["move_failure_chance"]):
		message_label.text = "%s is paralyzed and couldn't move! " % mon["name"]
		return false
	if condition == "Frozen" or condition == "Asleep":
		mon["condition_turns"] = maxi(0, int(mon["condition_turns"]) - 1)
		var can_act_asleep := condition == "Asleep" and (String(move.get("requires_user_condition", "")) == "Asleep" or bool(move.get("ignore_sleep_lock", false)))
		var verb := "frozen solid" if condition == "Frozen" else "asleep"
		message_label.text = "%s is %s%s " % [mon["name"], verb, " and can still act!" if can_act_asleep else " and cannot move!"]
		if int(mon["condition_turns"]) == 0:
			mon["condition"] = ""
			if condition == "Asleep" and bool(mon.get("dormancy_pending", false)):
				mon["dormancy_pending"] = false
				_remove_all_removable_conditions(mon)
				_heal_mon(mon, int(mon.get("max_hp", 1)), is_same(mon, player))
				_play_dormancy_wake_animation(mon)
				message_label.text += " Dormancy fully restored it upon waking! "
			else:
				message_label.text += " It will recover next turn. "
		return can_act_asleep
	if condition == "Confusion":
		mon["condition_turns"] = maxi(0, int(mon.get("condition_turns", 1)) - 1)
		message_label.text = "%s is confused and acts unpredictably! " % mon["name"]
		if int(mon["condition_turns"]) == 0:
			mon["condition"] = ""
			message_label.text += " It snapped out of confusion after this move. "
	var stacks := int(mon.get("infatuation_stacks", 0))
	if stacks > 0 and _genders_are_opposite(String(mon.get("gender", "Genderless")), String(mon.get("infatuation_source_gender", ""))):
		var failure_chance := float(battle_data["conditions"]["Infatuated"]["failure_chance_per_stack"]) * stacks
		if randf() < failure_chance:
			message_label.text = "%s ignored the command due to infatuation! " % mon["name"]
			return false
	return true


func _try_inflict_condition(target: Dictionary, move: Dictionary, source: Dictionary, source_is_player: bool) -> void:
	var condition := String(move.get("condition", ""))
	if condition.is_empty() or randf() >= _move_effect_float(move, "condition_chance", 0.0):
		return
	if int(target.get("condition_immunity_turns", 0)) > 0 and target.get("condition_immunities", []).has(condition):
		message_label.text += " %s resisted %s! " % [target["name"], condition.to_lower()]
		return
	if condition == "Flinch":
		target["flinched"] = true
		message_label.text += " %s flinched! " % target["name"]
		return
	if condition == "Infatuated":
		var maximum := int(battle_data["conditions"]["Infatuated"]["maximum_stacks"])
		var added_stacks := 1
		if weather == "Fey Gardens" and not bool(source.get("fey_infatuation_bonus_used", false)):
			added_stacks += int(battle_data["weather"]["Fey Gardens"].get("first_infatuation_bonus_stacks", 1))
			source["fey_infatuation_bonus_used"] = true
		target["infatuation_stacks"] = mini(maximum, int(target.get("infatuation_stacks", 0)) + added_stacks)
		target["infatuation_source_gender"] = String(source.get("gender", "Genderless"))
		target["infatuation_source_side"] = "player" if source_is_player else "opponent"
		target["infatuation_source_index"] = _party_index_of(source, source_is_player) if is_double_battle else (active_party_index if source_is_player else -1)
		message_label.text += " %s gained Infatuation stack %d! " % [target["name"], target["infatuation_stacks"]]
		return
	if not String(target.get("condition", "")).is_empty():
		return
	target["condition"] = condition
	if condition == "Frozen" or condition == "Asleep" or condition == "Confusion":
		var condition_data: Dictionary = battle_data["conditions"][condition]
		target["condition_turns"] = randi_range(int(condition_data["minimum_turns"]), int(condition_data["maximum_turns"]))
	else:
		target["condition_turns"] = 0
	message_label.text += " %s became %s! " % [target["name"], condition.to_lower()]


func _genders_are_opposite(first: String, second: String) -> bool:
	return (first == "Male" and second == "Female") or (first == "Female" and second == "Male")


func _clear_infatuation(mon: Dictionary) -> void:
	mon["infatuation_stacks"] = 0
	mon["infatuation_source_gender"] = ""
	mon["infatuation_source_side"] = ""
	mon["infatuation_source_index"] = -1


func _clear_confusion(mon: Dictionary) -> void:
	if String(mon.get("condition", "")) == "Confusion":
		mon["condition"] = ""
		mon["condition_turns"] = 0


func _cure_conditions(mon: Dictionary) -> void:
	var old_condition := String(mon.get("condition", ""))
	var old_stacks := int(mon.get("infatuation_stacks", 0))
	var was_seeded := not String(mon.get("seeded_by_side", "")).is_empty()
	if old_condition == "Condemned":
		mon["light_exposed"] = true
	elif old_condition == "Despairing":
		mon["dark_exposed"] = true
	mon["condition"] = ""
	mon["condition_turns"] = 0
	mon["flinched"] = false
	mon["seeded_by_side"] = ""
	_clear_infatuation(mon)
	if old_condition.is_empty() and old_stacks == 0 and not was_seeded:
		message_label.text += " But there were no conditions to remove. "
	else:
		message_label.text += " Its special conditions were removed. "


func _apply_condemned_backlash(mon: Dictionary, player_side: bool, move: Dictionary) -> void:
	if String(mon.get("condition", "")) != "Condemned" or _resolved_damage_class(mon, move) != "Special":
		return
	var condition_data: Dictionary = battle_data["conditions"]["Condemned"]
	var level := float(mon["level"])
	var power := float(condition_data["backlash_power"])
	var special_attack := float(mon["special_attack"])
	var special_defense := maxf(1.0, float(mon["special_defense"]) * float(condition_data["special_defense_multiplier"]))
	var damage := maxi(1, int(floor(((((2.0 * level / 5.0 + 2.0) * power * special_attack / special_defense) / 50.0) + 2.0))))
	_apply_hp_damage(mon, damage, player_side)
	message_label.text += " Condemnation dealt %d damage to %s. " % [damage, mon["name"]]


func _apply_burn_after_move(player_side: bool) -> void:
	var mon := player if player_side else opponent
	if String(mon.get("condition", "")) != "Burned":
		return
	var damage_fraction := float(battle_data["conditions"]["Burned"]["post_move_hp_fraction"])
	var damage := maxi(1, int(floor(float(mon["max_hp"]) * damage_fraction)))
	_apply_hp_damage(mon, damage, player_side)
	message_label.text += " %s lost %d HP from its burn. " % [mon["name"], damage]


func _apply_hp_damage(mon: Dictionary, amount: int, player_side: bool) -> int:
	var current_hp := _mon_hp(mon, player_side)
	var minimum_hp := 1 if int(mon.get("cannot_faint_turns", 0)) > 0 and current_hp > 0 else 0
	var next_hp := maxi(minimum_hp, current_hp - maxi(0, amount))
	if is_double_battle:
		_write_double_hp(mon, next_hp, player_side)
	elif player_side:
		player_hp = next_hp
		party_hp[active_party_index] = player_hp
	else:
		opponent_hp = next_hp
		if active_opponent_index < opponent_party_hp.size():
			opponent_party_hp[active_opponent_index] = opponent_hp
	return current_hp - next_hp


func _party_index_of(mon: Dictionary, player_side: bool) -> int:
	var members := battle_party if player_side else opponent_party
	for index in members.size():
		if is_same(mon, members[index]):
			return index
	return -1


func _field_members(player_side: bool) -> Array[Dictionary]:
	if not is_double_battle:
		return [player if player_side else opponent]
	var members := battle_party if player_side else opponent_party
	var slots := player_slots if player_side else opponent_slots
	var field_members: Array[Dictionary] = []
	for index: int in slots:
		if index >= 0:
			field_members.append(members[index])
	return field_members


func _mon_hp(mon: Dictionary, player_side: bool) -> int:
	if not is_double_battle:
		return player_hp if player_side else opponent_hp
	var index := _party_index_of(mon, player_side)
	var hp := party_hp if player_side else opponent_party_hp
	return hp[index] if index >= 0 else 0


func _write_double_hp(mon: Dictionary, next_hp: int, player_side: bool) -> void:
	var index := _party_index_of(mon, player_side)
	if index < 0:
		return
	if player_side:
		party_hp[index] = next_hp
		if index == active_party_index:
			player_hp = next_hp
	else:
		opponent_party_hp[index] = next_hp
		if index == active_opponent_index:
			opponent_hp = next_hp


func _apply_recoil(mon: Dictionary, player_side: bool, fraction: float) -> void:
	if fraction <= 0.0:
		return
	if bool(mon.get("ignore_next_move_self_damage", false)):
		message_label.text += " %s ignored the move's recoil. " % mon["name"]
		return
	var current_hp := player_hp if player_side else opponent_hp
	var recoil := maxi(1, int(floor(float(current_hp) * fraction)))
	var dealt := _apply_hp_damage(mon, recoil, player_side)
	message_label.text += " %s took %d recoil damage. " % [mon["name"], dealt]


func _apply_max_hp_recoil(mon: Dictionary, player_side: bool, fraction: float) -> void:
	if fraction <= 0.0:
		return
	if bool(mon.get("ignore_next_move_self_damage", false)):
		message_label.text += " %s ignored the move's recoil. " % mon["name"]
		return
	var recoil := maxi(1, int(floor(float(mon["max_hp"]) * fraction)))
	var dealt := _apply_hp_damage(mon, recoil, player_side)
	message_label.text += " %s took %d recoil damage. " % [mon["name"], dealt]


func _apply_after_damage_effects(user: Dictionary, target: Dictionary, move: Dictionary, user_is_player: bool, actual_damage: int = 1) -> void:
	var dealt_damage := actual_damage > 0
	if dealt_damage and bool(move.get("clear_target_positive_stats", false)):
		var modifiers: Dictionary = target.get("stat_modifiers", {})
		for stat: String in COMBAT_STATS:
			if float(modifiers.get(stat, NEUTRAL_STAT_MODIFIER)) > NEUTRAL_STAT_MODIFIER:
				modifiers[stat] = NEUTRAL_STAT_MODIFIER
	if dealt_damage and int(target.get("reactive_poison_turns", 0)) > 0 and String(target.get("reactive_poison_damage_class", "")) == _resolved_damage_class(user, move):
		_try_inflict_condition(user, {"condition": "Poisoned", "condition_chance": 1.0}, target, not user_is_player)
	if move.has("stat_changes"):
		_apply_stat_changes(user, move["stat_changes"])
	if dealt_damage and int(move.get("cannot_faint_turns", 0)) > 0:
		_apply_cannot_faint(user, int(move["cannot_faint_turns"]))
	_apply_recoil(user, user_is_player, float(move.get("recoil_current_hp_fraction", 0.0)))
	_apply_max_hp_recoil(user, user_is_player, float(move.get("recoil_max_hp_fraction", 0.0)))
	if bool(move.get("must_recharge", false)):
		user["must_recharge"] = true
	if bool(move.get("burn_user_party", false)) and user_is_player:
		_burn_non_active_user_party()
	if dealt_damage and float(move.get("drain_damage_fraction", 0.0)) > 0.0:
		_heal_mon(user, maxi(1, int(floor(float(actual_damage) * float(move["drain_damage_fraction"])))), user_is_player)
	var typed_drain: Dictionary = move.get("drain_if_target_type", {})
	if dealt_damage and not typed_drain.is_empty() and _fakemon_types(target).has(String(typed_drain.get("type", ""))):
		_heal_mon(user, maxi(1, int(floor(float(actual_damage) * float(typed_drain.get("fraction", 0.0))))), user_is_player)
	var fixed_heal_fraction := _move_effect_float(move, "fixed_max_hp_heal_fraction", 0.0)
	if dealt_damage and fixed_heal_fraction > 0.0:
		_heal_fixed_max_hp(user, fixed_heal_fraction, user_is_player)
	if dealt_damage and not String(move.get("cure_target_condition_after_damage", "")).is_empty() and String(target.get("condition", "")) == String(move["cure_target_condition_after_damage"]):
		target["condition"] = ""
		target["condition_turns"] = 0
		message_label.text += " %s's poison was removed. " % target["name"]
	var weather_heal_move: Dictionary = move.get("heal_fraction_during_weather", {})
	if dealt_damage and weather_heal_move.get("weathers", []).has(weather):
		_heal_fixed_max_hp(user, float(weather_heal_move.get("fraction", 0.0)), user_is_player)
	_apply_fey_gardens_healing_bonus(user, move, user_is_player)
	if dealt_damage and int(move.get("grant_next_move_priority", 0)) != 0:
		user["next_move_priority"] = int(move["grant_next_move_priority"])
		message_label.text += " %s is poised to move first next turn! " % user["name"]
	var replacement: Dictionary = move.get("replace_target_condition_after_damage", {})
	if dealt_damage and not replacement.is_empty() and String(target.get("condition", "")) == String(replacement.get("from", "")):
		target["condition"] = String(replacement.get("to", ""))
		target["condition_turns"] = 0
		message_label.text += " %s's poison was transformed into a burn! " % target["name"]
	if dealt_damage and not weather.is_empty():
		var weather_data: Dictionary = battle_data["weather"].get(weather, {})
		var weather_heal: Dictionary = weather_data.get("damaging_type_user_heal", {})
		if String(move.get("type", "")) == String(weather_heal.get("type", "__none__")):
			_heal_fixed_max_hp(user, float(weather_heal.get("max_hp_fraction", 0.0)), user_is_player)
		var weather_condition: Dictionary = weather_data.get("damaging_type_condition", {})
		if String(move.get("type", "")) == String(weather_condition.get("type", "__none__")):
			_try_inflict_condition(target, {"condition": String(weather_condition.get("condition", "")), "condition_chance": float(weather_condition.get("chance", 0.0))}, user, user_is_player)
	if dealt_damage and int(move.get("prevent_voluntary_switch_turns", 0)) > 0:
		target["voluntary_switch_block_turns"] = maxi(int(target.get("voluntary_switch_block_turns", 0)), int(move["prevent_voluntary_switch_turns"]))
		message_label.text += " %s cannot switch voluntarily. " % target["name"]
	if dealt_damage and not move.get("random_secondary_conditions", []).is_empty():
		_apply_random_secondary_condition(target, user, move, user_is_player)
	if dealt_damage and not String(move.get("suppress_weakness_type", "")).is_empty():
		var suppressed_type := String(move["suppress_weakness_type"])
		user["weakness_suppressions"][suppressed_type] = int(_move_effect_value(move, "suppress_weakness_turns", 0))
		message_label.text += " %s's %s weakness was suppressed. " % [user["name"], suppressed_type]
	var preserved_weather := String(move.get("preserve_weather", ""))
	if move.has("preserve_weather") and weather != preserved_weather:
		_clear_weather()
	if dealt_damage and bool(move.get("clear_weather_after_damage", false)):
		_clear_weather()
	if dealt_damage and bool(move.get("cleanse_both_after_damage", false)):
		_remove_all_removable_conditions(user)
		_remove_all_removable_conditions(target)
		message_label.text += " Both combatants were cleansed. "
	if bool(user.get("ignore_next_move_self_damage", false)):
		user["ignore_next_move_self_damage"] = false


func _apply_random_secondary_condition(target: Dictionary, source: Dictionary, move: Dictionary, source_is_player: bool) -> String:
	if randf() >= _move_effect_float(move, "random_secondary_chance", 0.0):
		return ""
	var choices: Array = move.get("random_secondary_conditions", [])
	if choices.is_empty():
		return ""
	var chosen := String(choices.pick_random())
	var condition_move := {"condition": chosen, "condition_chance": 1.0}
	_try_inflict_condition(target, condition_move, source, source_is_player)
	return chosen


func _burn_non_active_user_party() -> void:
	var burn_move := {"condition": "Burned", "condition_chance": 1.0}
	for index in battle_party.size():
		if index == active_party_index or party_hp[index] <= 0 or (is_double_battle and player_slots.has(index)):
			continue
		_try_inflict_condition(battle_party[index], burn_move, player, true)


func _finish_turn_conditions() -> bool:
	_apply_end_turn_effects()
	if opponent_hp == 0:
		_remove_effects_owned_by(opponent)
		var fainted_name := String(opponent["name"])
		experience_earned += _calculate_experience_reward()
		var next_opponent := _next_available_opponent_index()
		if next_opponent != -1:
			_switch_opponent(next_opponent, false)
			message_label.text += " %s fainted. The trainer sent out %s! " % [fainted_name, opponent["name"]]
			return false
		player_won = true
		_end_battle("%s fainted. You win! The participants share %d EXP. " % [fainted_name, experience_earned])
		return true
	if player_hp == 0:
		_remove_effects_owned_by(player)
		return _handle_player_faint()
	return false


func _apply_end_turn_effects() -> void:
	_process_scheduled_effects("end_of_turn")
	_apply_progressive_weather_healing()
	_apply_rootmind_healing()
	if not is_double_battle:
		_apply_seeded_drain()
	for player_side: bool in [true, false]:
		for mon: Dictionary in _field_members(player_side):
			var condition := String(mon.get("condition", ""))
			var condition_data: Dictionary = battle_data["conditions"].get(condition, {})
			if condition_data.has("end_turn_hp_fraction") and _mon_hp(mon, player_side) > 0:
				var damage := maxi(1, int(floor(float(mon["max_hp"]) * float(condition_data["end_turn_hp_fraction"]))))
				_apply_hp_damage(mon, damage, player_side)
				message_label.text += " %s lost %d HP from %s. " % [mon["name"], damage, condition.to_lower()]
	for mon: Dictionary in _field_members(true) + _field_members(false):
		mon["protected"] = false
		mon.erase("damage_sources_this_turn")
		mon["flinched"] = false
		_tick_temporary_state(mon)
	_advance_weather()
	_update_hp_ui()


func _create_scheduled_effect_from_move(move: Dictionary, source: Dictionary, target: Dictionary, source_is_player: bool, damage := 0) -> Variant:
	var recipe_value: Variant = move.get("scheduled_effect")
	if not recipe_value is Dictionary:
		return null
	if is_double_battle and not _move_targets_foe(move):
		target = source
	var recipe := recipe_value as Dictionary
	var repeat_damage := bool(recipe.get("payload", {}).get("repeat_hit_damage", false))
	if repeat_damage and damage <= 0:
		return null
	var owner_kind := String(recipe.get("owner", ""))
	var owner_key := "battle"
	if owner_kind == "user_battler":
		owner_key = _battler_effect_key(source, source_is_player)
	elif owner_kind == "target_battler":
		owner_key = _battler_effect_key(target, not source_is_player)
	var effect: Variant = BATTLE_EFFECT_INSTANCE.from_recipe(recipe, _move_id_for(move), source, target, owner_key)
	if effect == null:
		return null
	if repeat_damage:
		effect.payload["flat_damage"] = damage
	if effect.stacking == &"replace_group":
		for existing: Variant in battle_effects.duplicate():
			if existing.owner_key == effect.owner_key and existing.effect_group == effect.effect_group:
				battle_effects.erase(existing)
	battle_effects.append(effect)
	return effect


func _battler_effect_key(mon: Dictionary, player_side: bool) -> String:
	var party: Array = battle_party if player_side else opponent_party
	for index in party.size():
		if is_same(party[index], mon):
			return "%s:%d" % ["player" if player_side else "opponent", index]
	return "%s:active" % ("player" if player_side else "opponent")


func _process_scheduled_effects(phase: String) -> void:
	for effect: Variant in battle_effects.duplicate():
		if is_double_battle and (not battle_effects.has(effect) or (not effect.owner_battler.is_empty() and _double_art_of(effect.owner_battler) == null)):
			continue
		if effect.trigger != StringName(phase):
			continue
		if effect.remaining_delay > 0:
			effect.remaining_delay -= 1
			continue
		_play_scheduled_effect_animation(effect)
		_execute_scheduled_payload(effect)
		effect.remaining_triggers -= 1
		if effect.remaining_triggers <= 0:
			battle_effects.erase(effect)
		if not effect.owner_battler.is_empty() and ((is_same(effect.owner_battler, player) and player_hp <= 0) or (is_same(effect.owner_battler, opponent) and opponent_hp <= 0)):
			_remove_effects_owned_by(effect.owner_battler)
	_update_hp_ui()


func _play_scheduled_effect_animation(effect: Variant) -> void:
	if effect.animation_id.is_empty():
		return
	scheduled_effect_animation_requested.emit(String(effect.animation_id), String(effect.effect_id))
	if battle_animator == null or not battle_animator.animations_enabled:
		return
	var animation_path := "res://data/move_animations/%s.json" % effect.animation_id
	if not FileAccess.file_exists(animation_path):
		push_warning("Scheduled effect animation '%s' could not be loaded; resolving payload anyway." % effect.animation_id)
		return
	var animation_recipient: Dictionary = effect.target_battler if effect.owner == &"battle" else effect.owner_battler
	var recipient_is_player: bool = is_same(animation_recipient, player)
	var caster := player_square if is_same(effect.source_battler, player) else opponent_square
	var target_art := player_square if recipient_is_player else opponent_square
	if is_double_battle:
		target_art = _double_art_of(animation_recipient)
		if target_art == null:
			return
		caster = _double_art_of(effect.source_battler)
		if caster == null:
			caster = target_art
	var context := battle_animator._create_context(caster, target_art)
	battle_animator.play_definition(String(effect.animation_id), context)


func _play_dormancy_wake_animation(mon: Dictionary) -> void:
	var animation_id := String(mon.get("dormancy_animation_id", ""))
	mon["dormancy_animation_id"] = ""
	if animation_id.is_empty(): return
	scheduled_effect_animation_requested.emit(animation_id, "dormancy")
	if battle_animator == null or not battle_animator.animations_enabled: return
	if not FileAccess.file_exists("res://data/move_animations/%s.json" % animation_id): return
	var art := player_square if is_same(mon, player) else opponent_square
	battle_animator.play_definition(animation_id, battle_animator._create_context(art, art))


func _execute_scheduled_payload(effect: Variant) -> void:
	var recipient: Dictionary = effect.target_battler if effect.owner == &"battle" else effect.owner_battler
	if recipient.is_empty():
		return
	var recipient_is_player: bool = is_same(recipient, player)
	if is_double_battle:
		if _double_art_of(recipient) == null:
			return
		recipient_is_player = _party_index_of(recipient, true) >= 0
	var source_is_player := not recipient_is_player
	if is_double_battle:
		source_is_player = _party_index_of(effect.source_battler, true) >= 0
	match String(effect.payload.get("kind", "")):
		"heal": _heal_mon(recipient, _scheduled_hp_amount(recipient, effect.payload), recipient_is_player)
		"damage":
			if effect.payload.has("flat_damage"):
				var dealt := _apply_hp_damage(recipient, int(effect.payload["flat_damage"]), recipient_is_player)
				message_label.text += " %s took %d damage from Echo. " % [recipient["name"], dealt]
			else:
				_apply_hp_damage(recipient, _scheduled_hp_amount(recipient, effect.payload), recipient_is_player)
		"condition": _try_inflict_condition(recipient, {"condition": String(effect.payload.get("condition", "")), "condition_chance": float(effect.payload.get("chance", 1.0))}, effect.source_battler, source_is_player)
		"stat_change":
			var changes: Array = effect.payload.get("changes", [])
			if changes.is_empty() and effect.payload.has("stat"):
				changes = [{"stat": effect.payload["stat"], "amount": effect.payload.get("amount", 0.0)}]
			_apply_stat_changes(recipient, changes)


func _double_art_of(mon: Dictionary) -> TextureRect:
	for player_side: bool in [true, false]:
		var index := _party_index_of(mon, player_side)
		if index < 0 or _mon_hp(mon, player_side) <= 0:
			continue
		var slots := player_slots if player_side else opponent_slots
		var slot := slots.find(index)
		if slot >= 0:
			return double_panels[slot + (0 if player_side else 2)]["square"]
	return null


func _scheduled_hp_amount(mon: Dictionary, payload_data: Dictionary) -> int:
	var amount := float(payload_data.get("amount", 0.0))
	return maxi(1, int(floor(float(mon.get("max_hp", 1)) * amount))) if amount <= 1.0 else maxi(0, int(floor(amount)))


func _remove_effects_owned_by(mon: Dictionary) -> void:
	for effect: Variant in battle_effects.duplicate():
		if not effect.owner_battler.is_empty() and is_same(effect.owner_battler, mon):
			battle_effects.erase(effect)


func _clear_battle_effects() -> void:
	battle_effects.clear()


func _apply_seeded_drain() -> void:
	var seed_multiplier := _move_effect_float(battle_data["moves"]["seed"], "seed_drain_multiplier", 1.0)
	if not String(player.get("seeded_by_side", "")).is_empty() and player_hp > 0:
		var requested := maxi(1, int(floor(float(player["max_hp"]) * 0.125 * seed_multiplier)))
		var drained := _apply_hp_damage(player, requested, true)
		if String(player["seeded_by_side"]) == "opponent" and opponent_hp > 0:
			_heal_mon(opponent, drained, false)
		message_label.text += " %s lost %d HP to Seed. " % [player["name"], drained]
	if not String(opponent.get("seeded_by_side", "")).is_empty() and opponent_hp > 0:
		var requested := maxi(1, int(floor(float(opponent["max_hp"]) * 0.125 * seed_multiplier)))
		var drained := _apply_hp_damage(opponent, requested, false)
		if String(opponent["seeded_by_side"]) == "player" and player_hp > 0:
			_heal_mon(player, drained, true)
		message_label.text += " %s lost %d HP to Seed. " % [opponent["name"], drained]


func _apply_rootmind_healing() -> void:
	if weather != "Rootmind":
		return
	var fraction := float(battle_data["weather"]["Rootmind"].get("plant_end_turn_heal_fraction", 0.0625))
	_heal_field_type("Plant", fraction)


func _apply_progressive_weather_healing() -> void:
	if weather.is_empty():
		return
	var weather_data: Dictionary = battle_data.get("weather", {}).get(weather, {})
	var fractions: Array = weather_data.get("progressive_type_healing", {}).get("fractions", [])
	var healing_type := String(weather_data.get("progressive_type_healing", {}).get("type", ""))
	if fractions.is_empty() or healing_type.is_empty():
		return
	var elapsed_turn := int(weather_data.get("duration", 3)) - weather_turns_remaining
	var fraction := float(fractions[clampi(elapsed_turn, 0, fractions.size() - 1)])
	_heal_field_type(healing_type, fraction)


func _heal_field_type(healing_type: String, fraction: float) -> void:
	for player_side: bool in [true, false]:
		for mon: Dictionary in _field_members(player_side):
			if _mon_hp(mon, player_side) > 0 and _fakemon_types(mon).has(healing_type):
				_heal_fixed_max_hp(mon, fraction, player_side)


func _advance_weather() -> void:
	if weather.is_empty():
		return
	weather_turns_remaining = maxi(0, weather_turns_remaining - 1)
	if weather_turns_remaining == 0:
		message_label.text += " The %s weather faded. " % weather
		weather = ""
		weather_visuals.clear_weather()
	else:
		weather_visuals.update_turns(weather_turns_remaining)
		weather_visuals.pulse_turn()


func _enemy_turn() -> void:
	await _perform_enemy_attack()


func _animate_move_to_impact(move: Dictionary, caster: Control, target: Control, marker_name := "") -> void:
	if battle_animator == null:
		return
	await battle_animator.play_move(move, caster, target, _move_id_for(move), marker_name)
	# Mechanics resolve as the preset reaches its completed impact beat.


func _handle_player_faint() -> bool:
	_remove_effects_owned_by(player)
	if String(opponent.get("infatuation_source_side", "")) == "player" and int(opponent.get("infatuation_source_index", -1)) == active_party_index:
		_clear_infatuation(opponent)
	var next_index := _next_available_party_index()
	if next_index == -1:
		_end_battle("Every party member has fainted. You lose!")
		return true
	forced_switch = true
	action_button.disabled = true
	capture_button.disabled = true
	run_button.disabled = true
	switch_button.disabled = false
	switch_button.text = "Switch!"
	command_prompt.text = "Choose a replacement."
	message_label.text += "\n%s fainted. Switch to a conscious party member. " % player["name"]
	return true


func _on_switch_pressed() -> void:
	if battle_over or (String(player.get("condition", "")) == "Paralyzed" and not forced_switch):
		return
	if int(player.get("voluntary_switch_block_turns", 0)) > 0 and not forced_switch:
		message_label.text = "%s cannot switch voluntarily! " % player["name"]
		return
	_show_switch_choices()
	if is_double_battle and is_wild_battle:
		_set_action_buttons_disabled(true)


func _show_switch_choices() -> void:
	for child: Node in switch_list.get_children():
		switch_list.remove_child(child)
		child.queue_free()
	var title := Label.new()
	title.text = "Choose a conscious Fakemon"
	switch_list.add_child(title)
	var reserves := _double_reserves(true) if is_double_battle else []
	var owned_count := companion_party_index if companion_party_index >= 0 else battle_party.size()
	for index in owned_count:
		var mon: Dictionary = battle_party[index]
		var choice := Button.new()
		var status := _condition_display(mon)
		choice.text = "%s  ·  %d/%d HP" % [mon["name"], party_hp[index], mon["max_hp"]]
		choice.tooltip_text = "Lv. %d · %s" % [mon["level"], status]
		choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		choice.add_theme_font_size_override("font_size", 14)
		choice.disabled = not reserves.has(index) if is_double_battle else index == active_party_index or party_hp[index] <= 0
		choice.pressed.connect(_select_battle_party_mon.bind(index))
		switch_list.add_child(choice)
	if not forced_switch:
		var cancel := Button.new()
		cancel.text = "[Esc] Back"
		cancel.pressed.connect(_cancel_action_selection)
		switch_list.add_child(cancel)
	switch_panel.show()
	_focus_first_battle_choice(switch_list)
	action_button.disabled = true
	capture_button.disabled = true


func _select_battle_party_mon(next_index: int) -> void:
	if is_double_battle:
		if forced_switch and double_replacement_slot >= 0 and _double_reserves(true).has(next_index):
			_replace_double_slot(true, double_replacement_slot, next_index)
			_continue_double_replacements()
		elif is_wild_battle and switch_panel.visible and _double_reserves(true).has(next_index):
			message_label.text = ""
			_replace_double_slot(true, double_input_slot, next_index)
			switch_panel.hide()
			_resolve_double_turn(message_label.text.strip_edges())
		return
	if next_index < 0 or next_index >= battle_party.size() or party_hp[next_index] <= 0 or next_index == active_party_index:
		return
	var was_forced := forced_switch
	_remove_effects_owned_by(player)
	_clear_confusion(player)
	player["light_exposed"] = false
	player["dark_exposed"] = false
	player["seeded_by_side"] = ""
	_reset_switch_scoped_effects(player)
	active_party_index = next_index
	if not participating_party_indices.has(active_party_index):
		participating_party_indices.append(active_party_index)
	player = battle_party[active_party_index]
	player_hp = party_hp[active_party_index]
	forced_switch = false
	switch_button.text = "Switch"
	switch_panel.hide()
	_update_active_player_ui()
	message_label.text = "Go, %s! " % player["name"]
	_apply_weather_presence_condition(player, true)
	_set_action_buttons_disabled(false)
	if not was_forced:
		_set_action_buttons_disabled(true)
		await get_tree().create_timer(BATTLE_SPEED.seconds(0.6)).timeout
		_enemy_turn()


func _next_available_party_index() -> int:
	for offset in range(1, battle_party.size()):
		var candidate := (active_party_index + offset) % battle_party.size()
		if party_hp[candidate] > 0:
			return candidate
	return -1


func _available_opponent_switch_indices() -> Array[int]:
	var available: Array[int] = []
	for index in opponent_party.size():
		if index != active_opponent_index and opponent_party_hp[index] > 0:
			available.append(index)
	return available


func _next_available_opponent_index() -> int:
	var available := _available_opponent_switch_indices()
	return -1 if available.is_empty() else int(available[0])


func _switch_opponent(next_index: int, forced_by_move: bool) -> void:
	if next_index < 0 or next_index >= opponent_party.size() or next_index == active_opponent_index or opponent_party_hp[next_index] <= 0:
		return
	_remove_effects_owned_by(opponent)
	_clear_confusion(opponent)
	opponent["light_exposed"] = false
	opponent["dark_exposed"] = false
	opponent["seeded_by_side"] = ""
	_reset_switch_scoped_effects(opponent)
	active_opponent_index = next_index
	opponent = opponent_party[active_opponent_index]
	opponent_hp = opponent_party_hp[active_opponent_index]
	_apply_weather_presence_condition(opponent, false)
	opponent_was_replaced_this_action = true
	_update_active_opponent_ui()
	if forced_by_move:
		message_label.text += " The trainer was forced to send out %s! " % opponent["name"]


func _available_random_switch_indices() -> Array[int]:
	if is_double_battle:
		return _double_switch_options(true)
	var available: Array[int] = []
	for index in battle_party.size():
		if index != active_party_index and party_hp[index] > 0:
			available.append(index)
	return available


func _random_switch_player(pass_stat_modifiers: bool) -> void:
	if is_double_battle:
		_switch_double_battler(true, pass_stat_modifiers)
		return
	var available := _available_random_switch_indices()
	if available.is_empty():
		return
	var outgoing := player
	_remove_effects_owned_by(outgoing)
	_clear_confusion(outgoing)
	var outgoing_name := String(outgoing["name"])
	var passed_modifiers: Dictionary = outgoing.get("stat_modifiers", {}).duplicate(true)
	for stat: String in COMBAT_STATS:
		outgoing["stat_modifiers"][stat] = NEUTRAL_STAT_MODIFIER
	outgoing["light_exposed"] = false
	outgoing["dark_exposed"] = false
	outgoing["seeded_by_side"] = ""
	_reset_switch_scoped_effects(outgoing)
	active_party_index = int(available.pick_random())
	if not participating_party_indices.has(active_party_index):
		participating_party_indices.append(active_party_index)
	player = battle_party[active_party_index]
	player_hp = party_hp[active_party_index]
	if pass_stat_modifiers:
		player["stat_modifiers"] = passed_modifiers
	_update_active_player_ui()
	message_label.text += " %s switched with %s" % [outgoing_name, player["name"]]
	if pass_stat_modifiers:
		message_label.text += " and passed along its stat changes"
	message_label.text += "! "


func _set_action_buttons_disabled(disabled: bool) -> void:
	var paralyzed := String(player.get("condition", "")) == "Paralyzed"
	var switch_blocked := int(player.get("voluntary_switch_block_turns", 0)) > 0
	action_button.disabled = disabled
	capture_button.disabled = disabled
	switch_button.disabled = disabled or _next_available_party_index() == -1 or ((paralyzed or switch_blocked) and not forced_switch)
	if is_double_battle:
		switch_button.disabled = disabled or _double_reserves(true).is_empty() or ((paralyzed or switch_blocked) and not forced_switch)
	run_button.disabled = disabled or not is_wild_battle or paralyzed
	if is_double_battle and not is_wild_battle:
		capture_button.disabled = true
		if not forced_switch:
			switch_button.disabled = true
	if not disabled and not is_double_battle:
		command_prompt.text = "Command %s" % player["name"]


func _on_capture_pressed() -> void:
	if battle_over or (is_double_battle and (not is_wild_battle or capture_button.disabled)):
		return
	_set_action_buttons_disabled(true)
	if not is_wild_battle:
		message_label.text = "You cannot capture another trainer's Fakemon! Your action was used. "
		await get_tree().create_timer(BATTLE_SPEED.seconds(0.8)).timeout
		_enemy_turn()
		return
	var hp_factor := 1.0 - (float(opponent_hp) / float(opponent["max_hp"])) * 0.66
	var capture_chance := clampf((float(opponent["catch_rate"]) / 255.0) * hp_factor, 0.02, 0.95)
	if randf() <= capture_chance:
		captured_mon = opponent.duplicate(true)
		captured_mon["experience"] = int(pow(float(captured_mon["level"]), 3.0))
		captured_mon["current_hp"] = opponent_hp
		player_won = true
		_end_battle("Captured %s!" % opponent["name"])
		return
	message_label.text = "%s broke free! Your action was used. " % opponent["name"]
	if is_double_battle:
		_resolve_double_turn(message_label.text)
		return
	await get_tree().create_timer(BATTLE_SPEED.seconds(0.8)).timeout
	_enemy_turn()


func _on_run_pressed() -> void:
	if battle_over or not is_wild_battle or (is_double_battle and run_button.disabled) or String(player.get("condition", "")) == "Paralyzed":
		return
	_set_action_buttons_disabled(true)
	run_attempts += 1
	var escape_score := int(float(player["speed"]) * 128.0 / maxf(1.0, float(opponent["speed"]))) + 30 * run_attempts
	if escape_score > randi_range(0, 255):
		escaped = true
		_end_battle("Got away safely!")
		return
	message_label.text = "Couldn't escape! The wild Fakemon gets its turn. "
	if is_double_battle:
		_resolve_double_turn(message_label.text)
		return
	await get_tree().create_timer(BATTLE_SPEED.seconds(0.8)).timeout
	_enemy_turn()


func _calculate_experience_reward() -> int:
	return _experience_for(opponent)


func _experience_for(mon: Dictionary) -> int:
	return maxi(1, int(float(mon["base_exp"]) * float(mon["level"]) / 7.0))


func _calculate_damage(attacker: Dictionary, defender: Dictionary, move: Dictionary) -> Dictionary:
	var level := float(attacker["level"])
	var burn_data: Dictionary = battle_data["conditions"]["Burned"]
	var is_physical := _resolved_damage_class(attacker, move) == "Physical"
	var attack_stat := "attack" if is_physical else "special_attack"
	var defense_stat := "defense" if is_physical else "special_defense"
	var attack := _effective_stat(attacker, attack_stat)
	var defense := _effective_stat(defender, defense_stat)
	var infatuation_stacks := int(attacker.get("infatuation_stacks", 0))
	if String(attacker.get("gender", "Genderless")) == "Genderless" and infatuation_stacks > 0:
		var penalty_per_stack := float(battle_data["conditions"]["Infatuated"]["genderless_attack_multiplier_per_stack"])
		attack *= maxf(0.0, 1.0 - penalty_per_stack * infatuation_stacks)
	if is_physical and String(attacker.get("condition", "")) == "Burned":
		attack *= float(burn_data["attack_multiplier"])
	if is_physical and String(defender.get("condition", "")) == "Burned":
		defense *= float(burn_data["defense_multiplier"])
	if not is_physical and String(defender.get("condition", "")) == "Condemned":
		defense *= float(battle_data["conditions"]["Condemned"]["special_defense_multiplier"])
	if bool(move.get("uses_target_defense_as_attack", false)):
		attack = defense
	defense = maxf(1.0, defense)
	var power := _move_effect_float(move, "power", float(move["power"]))
	if move.has("target_current_hp_damage_fraction"):
		var target_hp := _mon_hp(defender, is_same(defender, player))
		var damage := maxi(1, floori(target_hp * float(move["target_current_hp_damage_fraction"]))) if target_hp > 0 else 0
		return {"damage": damage, "effectiveness": 1.0, "power": power}
	if move.has("power_if_faster") and _effective_stat(attacker, "speed") > _effective_stat(defender, "speed"):
		power = float(move["power_if_faster"])
	if bool(move.get("double_power_after_target_hit", false)):
		if attacker.get("damage_sources_this_turn", []).has(_battler_effect_key(defender, is_same(defender, player))):
			power *= 2.0
	var size_power: Dictionary = move.get("power_from_user_size", {})
	if not size_power.is_empty():
		var size_text := String(attacker.get("size", "0"))
		var size_meters := size_text.split(" ")[0].to_float()
		power = minf(size_meters * float(size_power.get("power_per_meter", 0.0)), float(size_power.get("maximum_power", INF)))
	var raised_stat_power: Dictionary = move.get("raised_stat_power", {})
	if not raised_stat_power.is_empty():
		var checked_stat := String(raised_stat_power["stat"])
		if float(attacker.get("stat_modifiers", {}).get(checked_stat, NEUTRAL_STAT_MODIFIER)) > NEUTRAL_STAT_MODIFIER:
			power = float(raised_stat_power["power"])
	if move.has("power_if_target_has_condition") and _has_any_special_condition(defender):
		power = _move_effect_float(move, "power_if_target_has_condition", float(move["power_if_target_has_condition"]))
	var conditional_multiplier: Dictionary = move.get("power_multiplier_if_target_conditions", {})
	if not conditional_multiplier.is_empty() and conditional_multiplier.get("conditions", []).has(String(defender.get("condition", ""))):
		power *= float(conditional_multiplier.get("multiplier", 1.0))
	if move.has("power_if_user_has_stat_change") and _has_any_stat_change(attacker):
		power = _move_effect_float(move, "power_if_user_has_stat_change", float(move["power_if_user_has_stat_change"]))
	if bool(move.get("double_power_if_target_has_raised_stat", false)) and _has_raised_stat(defender):
		power *= 2.0
	if move.has("power_per_turn_on_field"):
		power = minf(float(move.get("maximum_power", power)), power + float(move["power_per_turn_on_field"]) * float(attacker.get("turns_on_field", 0)))
	var staged_power: Dictionary = move.get("power_per_positive_stage", {})
	if not staged_power.is_empty():
		var staged_stat := String(staged_power.get("stat", ""))
		var positive_stages := maxi(0, int(round((float(attacker.get("stat_modifiers", {}).get(staged_stat, 1.0)) - 1.0) * 10.0)))
		power *= 1.0 + float(staged_power.get("multiplier", 0.0)) * float(positive_stages)
	var base_damage := (((2.0 * level / 5.0 + 2.0) * power * attack / defense) / 50.0) + 2.0
	var stab := 1.5 if _fakemon_types(attacker).has(String(move["type"])) else 1.0
	var effectiveness := _get_combined_type_effectiveness(String(move["type"]), defender, bool(move.get("ignore_resistance", false)))
	if String(move["type"]) == "Light" and bool(defender.get("light_exposed", false)):
		effectiveness *= 2.0
	if String(move["type"]) == "Dark" and bool(defender.get("dark_exposed", false)):
		effectiveness *= 2.0
	var weather_multiplier := 1.0
	if not weather.is_empty():
		weather_multiplier = float(battle_data["weather"].get(weather, {}).get("damage_multipliers", {}).get(String(move["type"]), 1.0))
	var charge_multiplier := 1.0
	if int(attacker.get("charge_turns", 0)) > 0 and String(attacker.get("charged_type", "")) == String(move["type"]):
		charge_multiplier = float(attacker.get("charge_multiplier", 1.0))
	var random_modifier := randf_range(0.85, 1.0)
	var damage := 0 if effectiveness == 0.0 else maxi(1, int(floor(base_damage * stab * effectiveness * weather_multiplier * charge_multiplier * random_modifier)))
	return {"damage": damage, "effectiveness": effectiveness, "power": power}


func _calculate_move_damage(attacker: Dictionary, defender: Dictionary, move: Dictionary) -> Dictionary:
	var result := _calculate_damage(attacker, defender, move)
	result["hits"] = _roll_move_hit_count(move)
	return result


func _roll_move_hit_count(move: Dictionary) -> int:
	return randi_range(int(move.get("min_hits", 1)), int(move.get("max_hits", 1)))


func _does_move_hit_resolve(move: Dictionary) -> bool:
	return randf() <= clampf(float(move.get("hit_chance", 1.0)), 0.0, 1.0)


func _resolve_damage_hits(attacker: Dictionary, defender: Dictionary, move: Dictionary, defender_is_player: bool, caster_art: Control, target_art: Control) -> Dictionary:
	var requested_hits := _roll_move_hit_count(move)
	var total_damage := 0
	var resolved_hits := 0
	var final_effectiveness := 1.0
	var final_power := float(move.get("power", 0))
	for hit_number in range(1, requested_hits + 1):
		if not _does_move_hit_resolve(move):
			continue
		# Every hit recalculates attack, defense, effectiveness, and random damage
		# against the target's current battle state before applying that hit.
		var hit_result := _calculate_damage(attacker, defender, move)
		var dealt := _apply_move_damage(defender, int(hit_result["damage"]), defender_is_player, move)
		total_damage += dealt
		resolved_hits += 1
		final_effectiveness = float(hit_result["effectiveness"])
		final_power = float(hit_result["power"])
		# hit_1, hit_2, ... are semantic marker names exposed to the animator for
		# future authored multi-hit timelines, while the fallback plays per hit now.
		await _animate_move_to_impact(move, caster_art, target_art, "hit_%d" % hit_number)
		if (player_hp if defender_is_player else opponent_hp) <= 0:
			break
	return {"damage": total_damage, "hits": resolved_hits, "requested_hits": requested_hits, "effectiveness": final_effectiveness, "power": final_power}


func _apply_move_damage(target: Dictionary, amount: int, target_is_player: bool, move: Dictionary) -> int:
	if bool(move.get("cannot_faint_target", false)):
		var current_hp := player_hp if target_is_player else opponent_hp
		amount = mini(amount, maxi(0, current_hp - 1))
	return _apply_hp_damage(target, amount, target_is_player)


func _get_type_effectiveness(move_type: String, defender_type: String) -> float:
	var attack_chart: Dictionary = TYPE_EFFECTIVENESS.get(move_type, {})
	return float(attack_chart.get(defender_type, 1.0))


func _get_combined_type_effectiveness(move_type: String, defender: Dictionary, ignore_resistance: bool = false) -> float:
	var combined := 1.0
	for defender_type: String in _fakemon_types(defender):
		var matchup := _get_type_effectiveness(move_type, defender_type)
		if int(defender.get("weakness_suppressions", {}).get(move_type, 0)) > 0 and matchup > 1.0:
			matchup = 1.0
		if ignore_resistance and matchup > 0.0 and matchup < 1.0:
			matchup = 1.0
		combined *= matchup
	return combined


func _move_effectiveness_indicator(move: Dictionary, _attacker: Dictionary = player, defender: Dictionary = opponent) -> int:
	if String(move.get("damage_class", "")) == "Status":
		return 0
	var effectiveness := _get_combined_type_effectiveness(String(move.get("type", "")), defender, bool(move.get("ignore_resistance", false)))
	if String(move.get("type", "")) == "Light" and bool(defender.get("light_exposed", false)):
		effectiveness *= 2.0
	if String(move.get("type", "")) == "Dark" and bool(defender.get("dark_exposed", false)):
		effectiveness *= 2.0
	return 1 if effectiveness > 1.0 else -1 if effectiveness < 1.0 else 0


func _add_move_effectiveness_indicator(choice: Button, move: Dictionary) -> void:
	var indicator := _move_effectiveness_indicator(move)
	if indicator == 0:
		return
	var icon := Label.new()
	icon.name = "EffectivenessIndicator"
	icon.text = "▲" if indicator > 0 else "▼"
	icon.position = Vector2(7, 3)
	icon.size = Vector2(18, 22)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 18)
	icon.add_theme_color_override("font_color", Color("4ee44e") if indicator > 0 else Color("ef4a4a"))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	choice.add_child(icon)


func _fakemon_types(mon: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if not mon.get("battle_types_override", []).is_empty():
		for type_name: Variant in mon["battle_types_override"]:
			var normalized := String(type_name)
			if not normalized.is_empty() and not result.has(normalized):
				result.append(normalized)
	elif mon.has("types"):
		for type_name: Variant in mon["types"]:
			var normalized := String(type_name)
			if not normalized.is_empty() and not result.has(normalized):
				result.append(normalized)
	elif not String(mon.get("type", "")).is_empty():
		result.append(String(mon["type"]))
	return result


func _type_display(mon: Dictionary) -> String:
	var types := _fakemon_types(mon)
	if types.is_empty():
		return "Unknown"
	return types[0] if types.size() == 1 else "%s / %s" % [types[0], types[1]]


func _attack_message(attacker: Dictionary, move: Dictionary, result: Dictionary) -> String:
	var text := "%s used %s! It dealt %d damage." % [attacker["name"], move["name"], result["damage"]]
	if int(result.get("hits", 1)) > 1:
		text += " It hit %d times!" % int(result["hits"])
	if result["effectiveness"] > 1.0:
		text += " It's super effective!"
	elif result["effectiveness"] < 1.0:
		text += " It's not very effective."
	return text


func _update_hp_ui() -> void:
	_cap_battle_log()
	if is_double_battle:
		_update_double_hp()
		return
	_update_combatant_card(single_panels[0], player, player_hp)
	_update_combatant_card(single_panels[1], opponent, opponent_hp)
	var current_exp := int(player.get("experience", int(pow(float(player["level"]), 3.0))))
	var next_exp := int(pow(float(int(player["level"]) + 1), 3.0))
	single_panels[0]["details"].text = "%s  ·  %s  ·  EXP %d/%d" % [_type_display(player), player["gender"], current_exp, next_exp]
	var party_text := "" if is_wild_battle or opponent_party.size() <= 1 else "  ·  %d/%d" % [active_opponent_index + 1, opponent_party.size()]
	single_panels[1]["details"].text = "%s  ·  %s%s" % [_type_display(opponent), opponent["gender"], party_text]


func _update_combatant_card(parts: Dictionary, mon: Dictionary, hp: int) -> void:
	parts["name"].text = mon["name"]
	parts["level"].text = "Lv. %d" % mon["level"]
	parts["bar"].max_value = mon["max_hp"]
	parts["bar"].value = hp
	parts["hp"].text = "%d / %d  ·  %s" % [hp, mon["max_hp"], _condition_display(mon)]
	var exp_bar: ProgressBar = parts.exp
	if exp_bar != null:
		var level := int(mon["level"])
		var threshold := PROGRESSION.level_threshold(level)
		var progress := int(mon.get("experience", threshold)) - threshold
		if battle_over:
			var participants := participating_party_indices.filter(func(index: int): return not _is_companion_index(index))
			participants.append_array(participating_party_indices.filter(_is_companion_index))
			var participant := participants.find(_party_index_of(mon, true))
			if participant >= 0:
				progress += PROGRESSION.share(experience_earned, participants.size(), participant)
		exp_bar.max_value = PROGRESSION.level_threshold(level + 1) - threshold
		exp_bar.value = progress
		parts.panel.tooltip_text = "EXP %d / %d to next level" % [int(exp_bar.value), int(exp_bar.max_value)]


func _cap_battle_log() -> void:
	if message_label == null or message_label.text.length() <= MAX_BATTLE_LOG_CHARACTERS:
		return
	var retained := message_label.text.right(MAX_BATTLE_LOG_CHARACTERS)
	var first_space := retained.find(" ")
	if first_space >= 0:
		retained = retained.substr(first_space + 1)
	message_label.text = "… " + retained.strip_edges()


func _condition_display(mon: Dictionary) -> String:
	var parts: Array[String] = []
	var condition := String(mon.get("condition", ""))
	if not condition.is_empty():
		parts.append(condition)
	var stacks := int(mon.get("infatuation_stacks", 0))
	if stacks > 0:
		parts.append("Infatuated x%d" % stacks)
	if bool(mon.get("light_exposed", false)):
		parts.append("Light-weak")
	if bool(mon.get("dark_exposed", false)):
		parts.append("Dark-weak")
	if not String(mon.get("seeded_by_side", "")).is_empty():
		parts.append("Seeded")
	if int(mon.get("voluntary_switch_block_turns", 0)) > 0:
		parts.append("Switch-locked")
	return "Healthy" if parts.is_empty() else ", ".join(parts)


func _update_active_player_ui() -> void:
	_set_fakemon_art(player_square, player, "Player")
	command_prompt.text = "Command %s" % player["name"]
	_update_hp_ui()


func _update_active_opponent_ui() -> void:
	_set_fakemon_art(opponent_square, opponent, "Wild")
	_update_hp_ui()


func _create_fakemon_art(mon: Dictionary, role: String, art_size: Vector2) -> TextureRect:
	var art := TextureRect.new()
	art.size = art_size
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var placeholder := Label.new()
	placeholder.name = "Placeholder"
	placeholder.text = "FAKEMON\nPLACEHOLDER"
	placeholder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(placeholder)
	var animator := AnimationPlayer.new()
	animator.name = "AnimationPlayer"
	animator.set_script(FAKEMON_ANIMATOR_SCRIPT)
	art.add_child(animator)
	_set_fakemon_art(art, mon, role)
	return art


func _set_fakemon_art(art: TextureRect, mon: Dictionary, role: String) -> void:
	var art_id := String(mon.get("art_id", ""))
	art.set_meta("art_id", art_id)
	art.set_meta("battle_side", role)
	art.set_meta("move_effect_data", {"flowerType": mon.get("flowerType", "")})
	var path := "res://assets/fakemon/battle/%s_%s.png" % [art_id, role]
	var has_art := not art_id.is_empty() and ResourceLoader.exists(path)
	art.texture = load(path) if has_art else _color_texture(Color(mon.get("color", "777777")))
	if art.has_meta("combatant_slot"):
		_resize_battle_art(art, has_art)
	var placeholder := art.get_node_or_null("Placeholder") as Label
	if placeholder != null:
		placeholder.visible = not has_art


func _resize_battle_art(art: TextureRect, has_art: bool) -> void:
	var target_size := DEFAULT_BATTLE_ART_SIZE
	var anchor_scale := 1.0
	if has_art and art.texture != null:
		var source_size := art.texture.get_size()
		var max_dimension := BATTLE_SPRITE_GEOMETRY.MAX_DOUBLE_BATTLE_ART_DIMENSION if art.get_meta("combatant_layout") == SCENE_ANCHORS.DOUBLES else BATTLE_SPRITE_GEOMETRY.MAX_BATTLE_ART_DIMENSION
		target_size = BATTLE_SPRITE_GEOMETRY.processed_size(source_size, max_dimension)
		var reference_size := BATTLE_SPRITE_GEOMETRY.processed_size(source_size)
		anchor_scale = target_size.x / reference_size.x
	art.set_meta("battle_anchor_scale", anchor_scale)
	art.size = target_size
	_place_battle_art(art)


func _place_battle_art(art: TextureRect) -> void:
	var anchor := battle_scene_anchors.combatant_anchor(art.get_meta("combatant_layout"), art.get_meta("combatant_slot"), battlefield.size)
	art.position = anchor - Vector2(art.size.x * 0.5, art.size.y)


func _color_texture(color: Color) -> ImageTexture:
	var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


func _input(event: InputEvent) -> void:
	if not visible or battle_screen == null or not battle_screen.visible or not event is InputEventKey:
		return
	if not event.pressed or event.echo:
		return
	var key_event := event as InputEventKey
	var key: Key = key_event.keycode
	if battle_over:
		if key == KEY_ENTER or key == KEY_ESCAPE or key == KEY_5:
			_on_return_pressed()
		return
	var number := _number_from_key(key)
	if switch_panel.visible:
		if number >= 1 and number <= battle_party.size():
			_select_battle_party_mon(number - 1)
		elif key == KEY_ESCAPE and not forced_switch:
			_cancel_action_selection()
		return
	if not target_moves.is_empty():
		if number == 3 or number == 4:
			_choose_double_target(number - 3)
		elif key == KEY_ESCAPE:
			_cancel_action_selection()
		return
	if move_menu.visible:
		if key == KEY_ESCAPE:
			_cancel_action_selection()
		elif number >= 1 and number <= MOVE_SHORTCUT_COUNT:
			get_viewport().set_input_as_handled()
			if number <= move_shortcuts.size() and not move_shortcuts[number - 1].disabled:
				move_shortcuts[number - 1].pressed.emit()
		return
	if is_double_battle and (number == 1 or number == 2):
		_command_double_ally(number - 1)
		return
	if is_double_battle and key == KEY_ESCAPE and not double_resolving and not double_commands.is_empty():
		var previous: Dictionary = double_commands.pop_back()
		double_input_slot = previous.slot
		_show_double_command_prompt()
		return
	if (key == KEY_A or (not is_double_battle and number == 1)) and not action_button.disabled:
		_on_attack_pressed()
	elif (number == 2 or key == KEY_C) and not capture_button.disabled:
		_on_capture_pressed()
	elif (number == 3 or key == KEY_S) and not switch_button.disabled:
		_on_switch_pressed()
	elif (number == 4 or key == KEY_R) and not run_button.disabled:
		_on_run_pressed()


func _number_from_key(key: Key) -> int:
	if key >= KEY_1 and key <= KEY_7:
		return int(key - KEY_1) + 1
	if key >= KEY_KP_1 and key <= KEY_KP_7:
		return int(key - KEY_KP_1) + 1
	return 0


func _end_battle(result: String) -> void:
	weather_visuals.clear_weather(true)
	_clear_battle_effects()
	command_prompt.hide()
	target_back_button.hide()
	target_moves.clear()
	if is_double_battle:
		var remaining := _living_slots(player_slots, party_hp)
		if not remaining.is_empty():
			_bind_double_combatants(remaining[0], -1)
	for mon: Dictionary in battle_party:
		_clear_confusion(mon)
	for mon: Dictionary in opponent_party:
		_clear_confusion(mon)
	if not captured_mon.is_empty():
		_clear_confusion(captured_mon)
	battle_over = true
	if is_double_battle:
		_update_double_card_focus()
	_update_hp_ui()
	action_button.disabled = true
	capture_button.disabled = true
	switch_button.disabled = true
	run_button.disabled = true
	action_button.hide()
	capture_button.hide()
	switch_button.hide()
	run_button.hide()
	move_menu.hide()
	message_label.show()
	switch_panel.hide()
	restart_button.show()
	restart_button.disabled = false
	message_label.text += "\n" + result


func _on_return_pressed() -> void:
	if not battle_over or not restart_button.visible or restart_button.disabled:
		return
	hide()
	var final_conditions: Array[Dictionary] = []
	var owned_count := companion_party_index if companion_party_index >= 0 else battle_party.size()
	for index in owned_count:
		var mon := battle_party[index]
		var condition := String(mon.get("condition", ""))
		final_conditions.append({"condition": "" if condition == "Flinch" else condition, "condition_turns": int(mon.get("condition_turns", 0))})
	var owned_participants := participating_party_indices.filter(func(index: int): return index < owned_count)
	var final_player_index := active_party_index if active_party_index < owned_count else 0
	battle_finished.emit(player_won, escaped, captured_mon, experience_earned, owned_participants, final_player_index, party_hp.slice(0, owned_count), final_conditions)
