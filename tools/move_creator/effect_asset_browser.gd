extends AcceptDialog

signal asset_chosen(reference: String)

const PAGE_SIZE := 48
const THUMBNAIL_SIZE := Vector2i(96, 72)

var _search := LineEdit.new()
var _family := OptionButton.new()
var _tag := OptionButton.new()
var _results := ItemList.new()
var _count := Label.new()
var _previous := Button.new()
var _next := Button.new()
var _entries: Array[Dictionary] = []
var _thumbnails := {}
var _current := ""
var _page := 0


func _ready() -> void:
	title = "Browse Effect Assets"
	ok_button_text = "Use Asset"
	add_cancel_button("Cancel")
	var layout := VBoxContainer.new()
	add_child(layout)
	_search.placeholder_text = "Search asset filenames"
	_search.clear_button_enabled = true
	layout.add_child(_search)
	var filters := HBoxContainer.new()
	layout.add_child(filters)
	filters.add_child(_family)
	filters.add_child(_tag)

	_results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_results.icon_mode = ItemList.ICON_MODE_TOP
	_results.max_columns = 0
	_results.same_column_width = true
	_results.fixed_column_width = 164
	_results.fixed_icon_size = THUMBNAIL_SIZE
	_results.max_text_lines = 2
	layout.add_child(_results)

	var navigation := HBoxContainer.new()
	layout.add_child(navigation)
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation.add_child(_count)
	_previous.text = "Previous"
	_next.text = "Next"
	navigation.add_child(_previous)
	navigation.add_child(_next)
	_previous.pressed.connect(_change_page.bind(-1))
	_next.pressed.connect(_change_page.bind(1))

	_search.text_changed.connect(func(_value: String): _reset_page())
	_family.item_selected.connect(func(_index: int):
		_refresh_tags()
		_reset_page()
	)
	_tag.item_selected.connect(func(_index: int): _reset_page())
	_results.item_selected.connect(func(_index: int): get_ok_button().disabled = false)
	_results.item_activated.connect(func(_index: int):
		_choose_selected()
		hide()
	)
	confirmed.connect(_choose_selected)
	register_text_enter(_search)


func open_assets(paths: PackedStringArray, current: String, preview_species: Dictionary, previews := {}, browser_title := "Browse Effect Assets") -> void:
	_entries.clear()
	_current = current
	title = browser_title
	var families := {}
	for reference in paths:
		var filename := reference.get_file()
		var words := filename.get_basename().to_lower().split("_", false)
		var family := words[0].capitalize() if not words.is_empty() else "Other"
		var first_tag := 1
		if ContextualMoveEffectResolver.is_contextual_asset(reference):
			family = "Contextual"
			first_tag = 0
		elif words.size() > 1 and words[0] == "attack":
			family = words[1].capitalize()
			first_tag = 2
		elif words.size() <= 1:
			family = "Other"
		var tags := PackedStringArray()
		for word in words.slice(first_tag):
			if not word.is_valid_int():
				tags.append(word.capitalize())
		families[family] = true
		var preview_path := String(previews[reference]) if previews.has(reference) else ContextualMoveEffectResolver.resolve_asset(reference, preview_species)
		_entries.append({"reference": reference, "name": filename, "family": family, "tags": tags, "preview": preview_path})

	_search.clear()
	_fill_filter(_family, "All families", families)
	_refresh_tags()
	var current_index := paths.find(current)
	_page = floori(float(maxi(0, current_index)) / PAGE_SIZE)
	_refresh_results()
	popup_centered_clamped(Vector2i(860, 610), 0.92)
	_results.ensure_current_is_visible.call_deferred()
	_search.grab_focus()


func clear_thumbnails() -> void:
	_thumbnails.clear()


func _fill_filter(filter: OptionButton, all_label: String, values: Dictionary) -> void:
	filter.clear()
	filter.add_item(all_label)
	var sorted := values.keys()
	sorted.sort()
	for value: String in sorted:
		filter.add_item(value)
	filter.select(0)


func _refresh_tags() -> void:
	var tags := {}
	for entry in _entries:
		if _family.selected == 0 or entry.family == _family.text:
			for tag: String in entry.tags:
				tags[tag] = true
	_fill_filter(_tag, "All tags", tags)


func _reset_page() -> void:
	_page = 0
	_refresh_results()


func _change_page(direction: int) -> void:
	_page += direction
	_refresh_results()


func _refresh_results() -> void:
	var matches: Array[Dictionary] = []
	var query := _search.text.to_lower().replace("_", " ").split(" ", false)
	for entry in _entries:
		if _family.selected > 0 and entry.family != _family.text:
			continue
		if _tag.selected > 0 and not entry.tags.has(_tag.text):
			continue
		var searchable: String = (entry.name + " " + String(entry.preview).get_file()).to_lower().replace("_", " ")
		if Array(query).all(func(word: String) -> bool: return searchable.contains(word)):
			matches.append(entry)

	_results.clear()
	_results.get_v_scroll_bar().value = 0
	var first := _page * PAGE_SIZE
	var end := mini(first + PAGE_SIZE, matches.size())
	for index in range(first, end):
		var entry := matches[index]
		var reference: String = entry.reference
		var preview_path: String = entry.preview
		var item := _results.add_item(entry.name, _thumbnail(preview_path))
		_results.set_item_metadata(item, reference)
		var tooltip := reference
		if preview_path != reference:
			tooltip += "\nPreview: " + preview_path.get_file()
		_results.set_item_tooltip(item, tooltip)
		if reference == _current:
			_results.select(item)
	get_ok_button().disabled = not _results.is_anything_selected()
	_previous.disabled = _page == 0
	_next.disabled = end >= matches.size()
	_count.text = "No matching assets" if matches.is_empty() else "%d–%d of %d assets" % [first + 1, end, matches.size()]


func _thumbnail(path: String) -> Texture2D:
	if not _thumbnails.has(path):
		var thumbnail: Texture2D
		if FileAccess.file_exists(path):
			var image := Image.load_from_file(path)
			if image != null and not image.is_empty():
				var factor := minf(1.0, minf(float(THUMBNAIL_SIZE.x) / image.get_width(), float(THUMBNAIL_SIZE.y) / image.get_height()))
				if factor < 1.0:
					image.resize(maxi(1, roundi(image.get_width() * factor)), maxi(1, roundi(image.get_height() * factor)), Image.INTERPOLATE_LANCZOS)
				image.convert(Image.FORMAT_RGBA8)
				thumbnail = ImageTexture.create_from_image(image)
		_thumbnails[path] = thumbnail
	return _thumbnails[path]


func _choose_selected() -> void:
	var selection := _results.get_selected_items()
	if not selection.is_empty():
		asset_chosen.emit(String(_results.get_item_metadata(selection[0])))
