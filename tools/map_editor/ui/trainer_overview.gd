extends VBoxContainer

signal trainer_open_requested(id: String)
signal placement_open_requested(row: Dictionary)

const AXIS_TARGET_TICKS := 5

var maps: Dictionary
var groups: Dictionary
var encounters: Array[Dictionary]
var map_picker: OptionButton
var group_picker: OptionButton
var map_summary: Label
var group_summary: Label
var note: Label
var grid: GridContainer
var group_grid: GridContainer
var group_names: Array
var editor_map := ""


class LevelPlot extends Control:
	var axis_max: int
	var step: int
	var low: int
	var high: int
	var average: float
	var comparison_average: float
	var axis := false

	func _draw() -> void:
		var margin := 12.0
		var width := maxf(size.x - margin * 2.0, 1.0)
		var center := size.y * 0.5
		var font := get_theme_default_font()
		for level in range(0, axis_max + 1, step):
			var x := margin + width * float(level) / axis_max
			if axis:
				var text := str(level)
				var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				draw_string(font, Vector2(x - text_width * 0.5, center + 4.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#bfc9d4"))
			else:
				draw_line(Vector2(x, 2), Vector2(x, size.y - 2), Color("#3d4854"))
		if axis:
			return
		if comparison_average >= 0.0:
			var x := margin + width * comparison_average / axis_max
			draw_line(Vector2(x, 2), Vector2(x, size.y - 2), Color("#d5a45d"), 1.0)
		if average < 0.0:
			return
		var start := Vector2(margin + width * float(low) / axis_max, center)
		var end := Vector2(margin + width * float(high) / axis_max, center)
		var marker := Vector2(margin + width * average / axis_max, center)
		draw_line(start, end, Color("#8dd6c0"), 3.0, true)
		draw_circle(marker, 4.5, Color("#8dd6c0"), true, -1.0, true)


func setup() -> void:
	name = "TrainerOverview"
	add_theme_constant_override("separation", 9)
	var heading := Label.new()
	heading.text = "Trainer Overview"
	heading.add_theme_font_size_override("font_size", 22)
	add_child(heading)
	var filters := HBoxContainer.new()
	add_child(filters)
	map_picker = _picker(filters, "Map")
	group_picker = _picker(filters, "Compare with")
	map_picker.item_selected.connect(func(_index): _render())
	group_picker.item_selected.connect(func(_index): _render())
	map_summary = _label(self, "")
	group_summary = _label(self, "")
	group_summary.tooltip_text = "Each resolved Fakemon contributes one level to the mean."
	note = _label(self, "")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	scroll.add_child(content)
	grid = GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3)
	content.add_child(grid)
	content.add_child(HSeparator.new())
	_label(content, "Map group averages").add_theme_font_size_override("font_size", 18)
	group_grid = GridContainer.new()
	group_grid.columns = 4
	group_grid.add_theme_constant_override("h_separation", 24)
	content.add_child(group_grid)


func refresh(index: Dictionary, rows: Array[Dictionary], current_map: String) -> void:
	var previous_map := _selected(map_picker)
	var previous_group := _selected(group_picker)
	maps = index.maps
	groups = index.groups
	encounters = rows
	note.text = "First battles · Range bar and mean dot · Gold line marks the comparison mean"
	if index.unreadable:
		note.text += "\nSome map or NPC files could not be read."
	map_picker.clear()
	var paths := maps.keys()
	paths.sort_custom(func(a, b): return _map_name(a).nocasecmp_to(_map_name(b)) < 0)
	var preferred := current_map if current_map != editor_map or previous_map.is_empty() else previous_map
	editor_map = current_map
	for path: String in paths:
		_option(map_picker, _map_name(path), path, preferred)
		map_picker.set_item_tooltip(map_picker.item_count - 1, path.get_file())

	var available_groups := {}
	for paths_groups: Array in groups.values():
		for group: String in paths_groups:
			available_groups[group] = true
	group_names = available_groups.keys()
	group_names.sort()
	group_picker.clear()
	_option(group_picker, "All maps", "", previous_group)
	for group: String in group_names:
		_option(group_picker, group.replace("_", " ").capitalize(), group, previous_group)
	_render_group_table()
	_render()


func _render() -> void:
	_clear(grid)
	var path := _selected(map_picker)
	var comparison := _selected(group_picker)
	var local: Array[Dictionary] = []
	var baseline: Array[Dictionary] = []
	for entry: Dictionary in encounters:
		var file: String = entry.placement.file
		if file == path:
			var display := entry.duplicate()
			display["stats"] = _level_stats(entry.levels)
			local.append(display)
		if comparison.is_empty() or comparison in groups.get(file, []):
			baseline.append(entry)

	var map_stats := _summarize(local)
	var group_stats := _summarize(baseline)
	map_summary.text = _summary(_map_name(path), local.size(), map_stats)
	group_summary.text = _summary(group_picker.get_item_text(group_picker.selected), baseline.size(), group_stats)
	if local.is_empty():
		_label(grid, "No trainer encounters are assigned to this map.")
		return
	local.sort_custom(func(a, b):
		if a.stats.mean == b.stats.mean:
			return a.name.nocasecmp_to(b.name) < 0
		return a.stats.mean >= 0.0 and (b.stats.mean < 0.0 or a.stats.mean < b.stats.mean))

	var peak := maxf(map_stats.high, group_stats.mean)
	var step := maxi(1, ceili(peak / AXIS_TARGET_TICKS))
	var axis_max := step * AXIS_TARGET_TICKS
	_label(grid, "Trainer")
	_label(grid, "Team")
	_label(grid, "Level range · mean")
	_plot(grid, axis_max, step, {}, -1.0)
	for entry: Dictionary in local:
		var placement: Dictionary = entry.placement
		var title: String = entry.name
		if not str(placement.instance).is_empty():
			title += " · " + str(placement.instance)
		var flags := PackedStringArray()
		if not str(placement.get("block", "")).is_empty():
			flags.append("Scripted")
		if entry.unresolved:
			flags.append("Check trainer data")
		if not flags.is_empty():
			title += " · " + " · ".join(flags)
		var button := Button.new()
		button.text = title
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.custom_minimum_size.x = 235
		button.tooltip_text = title
		button.pressed.connect(func():
			if entry.catalog_link:
				trainer_open_requested.emit(placement.trainer_id)
			else:
				placement_open_requested.emit(placement))
		grid.add_child(button)
		var stats: Dictionary = entry.stats
		_label(grid, str(stats.count))
		_label(grid, "%d–%d · %.1f" % [stats.low, stats.high, stats.mean] if stats.count > 0 else "Unresolved")
		_plot(grid, axis_max, step, stats, group_stats.mean)


func _render_group_table() -> void:
	_clear(group_grid)
	for title in ["Map group", "Trainer encounters", "Fakemon", "Mean level"]:
		_label(group_grid, title)
	for group: String in group_names:
		var rows: Array[Dictionary] = []
		for entry: Dictionary in encounters:
			if group in groups.get(entry.placement.file, []):
				rows.append(entry)
		var stats := _summarize(rows)
		_label(group_grid, group.replace("_", " ").capitalize())
		_label(group_grid, str(rows.size()))
		_label(group_grid, str(stats.count))
		_label(group_grid, "%.1f" % stats.mean if stats.count > 0 else "—")


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _summarize(rows: Array[Dictionary]) -> Dictionary:
	var levels := PackedInt32Array()
	for row: Dictionary in rows:
		levels.append_array(row.levels)
	return _level_stats(levels)


func _level_stats(levels: PackedInt32Array) -> Dictionary:
	if levels.is_empty():
		return {"low": 0, "high": 0, "mean": -1.0, "count": 0}
	var low := levels[0]
	var high := levels[0]
	var sum := 0
	for level in levels:
		low = mini(low, level)
		high = maxi(high, level)
		sum += level
	return {"low": low, "high": high, "mean": float(sum) / levels.size(), "count": levels.size()}


func _summary(label: String, trainers: int, stats: Dictionary) -> String:
	if stats.count == 0:
		return "%s · %d trainer encounters · No resolved team levels" % [label, trainers]
	return "%s · %d trainer encounters · %d Fakemon · Mean level %.1f" % [label, trainers, stats.count, stats.mean]


func _map_name(path: String) -> String:
	var filename := path.get_file().get_basename()
	var label := str(maps.get(path, filename))
	return label.replace("_", " ").capitalize() if label == filename else label


func _selected(picker: OptionButton) -> String:
	return str(picker.get_selected_metadata()) if picker.selected >= 0 else ""


func _option(picker: OptionButton, label: String, key: String, selected: String) -> void:
	var index := picker.item_count
	picker.add_item(label)
	picker.set_item_metadata(index, key)
	if key == selected:
		picker.select(index)


func _picker(parent: Control, title: String) -> OptionButton:
	_label(parent, title)
	var picker := OptionButton.new()
	picker.fit_to_longest_item = false
	picker.custom_minimum_size.x = 190
	parent.add_child(picker)
	return picker


func _label(parent: Control, value: String) -> Label:
	var label := Label.new()
	label.text = value
	parent.add_child(label)
	return label


func _plot(parent: Control, axis_max: int, step: int, stats: Dictionary, comparison_mean: float) -> void:
	var plot := LevelPlot.new()
	plot.axis_max = axis_max
	plot.step = step
	plot.axis = stats.is_empty()
	plot.low = stats.get("low", 0)
	plot.high = stats.get("high", 0)
	plot.average = stats.get("mean", -1.0)
	plot.comparison_average = comparison_mean
	plot.custom_minimum_size = Vector2(230, 24)
	plot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(plot)
