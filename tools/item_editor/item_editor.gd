extends MarginContainer

const ItemCatalog := preload("res://item_catalog.gd")
const WARNING_COLOR := Color("#ffc181")

var _catalog := ItemCatalog.new(ProjectSettings.globalize_path("res://../..").simplify_path())
var _saved_items: Dictionary
var _current_id := ""
var _shown_values: Array
var _loaded := false

var _search: LineEdit
var _list: ItemList
var _status: Label
var _save: Button
var _add: Button
var _delete: Button
var _form: VBoxContainer
var _id: LineEdit
var _item_name: LineEdit
var _price: LineEdit
var _sprite: LineEdit
var _variants: TextEdit
var _giftable: CheckButton
var _gift_tags: LineEdit
var _pickup: CheckButton
var _disappears: CheckButton
var _extra: TextEdit
var _preview: TextureRect
var _warnings: Label
var _sprite_picker: FileDialog


func _ready() -> void:
	_build_ui()
	_loaded = _catalog.read()
	_add.disabled = not _loaded
	_save.disabled = not _loaded
	if not _loaded:
		_status.text = _catalog.error
		return
	_saved_items = _catalog.items.duplicate(true)
	if not _catalog.items.is_empty():
		_show_item(_catalog.items.keys()[0])
	_refresh_list()
	_status.text = "Loaded %d items from data/items.json." % _catalog.items.size()


func _build_ui() -> void:
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	add_child(layout)

	var toolbar := HBoxContainer.new()
	layout.add_child(toolbar)
	var title := Label.new()
	title.text = "Item Editor"
	title.add_theme_font_size_override("font_size", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(title)
	_add = _button(toolbar, "New Item", _new_item)
	_delete = _button(toolbar, "Delete Item", _confirm_delete)
	_delete.disabled = true
	_save = _button(toolbar, "Save Catalog", _save_catalog)

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(split)
	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size.x = 285
	split.add_child(sidebar)
	_search = LineEdit.new()
	_search.placeholder_text = "Filter by name or item ID"
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_value: String) -> void: _refresh_list())
	sidebar.add_child(_search)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(_select_item)
	sidebar.add_child(_list)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	split.add_child(scroll)
	_form = VBoxContainer.new()
	_form.add_theme_constant_override("separation", 8)
	_form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_form)
	_form.hide()

	_id = _line("Item ID", "example_fruit")
	_id.tooltip_text = "Maps, shops, scripts and saved inventories may reference this ID."
	_item_name = _line("Name")
	_price = _line("Shop Price (tations)", "Game default: %d" % ItemCatalog.DEFAULT_PRICE)
	_price.tooltip_text = "Empty uses the default. Zero disables purchases."
	_label(_form, "Main Sprite")
	var sprite_row := HBoxContainer.new()
	_form.add_child(sprite_row)
	_sprite = LineEdit.new()
	_sprite.placeholder_text = "Path relative to assets/overworld, e.g. fruit/banana.png"
	_sprite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sprite.text_changed.connect(func(_value: String) -> void: _update_preview())
	sprite_row.add_child(_sprite)
	_button(sprite_row, "Browse…", _browse_sprite)
	_preview = TextureRect.new()
	_preview.custom_minimum_size = Vector2(72, 72)
	_preview.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_form.add_child(_preview)
	_variants = _text("Sprite Variants (one path per line)", 70)
	_variants.text_changed.connect(_update_sprite_warnings)
	_warnings = _label(_form, "")
	_warnings.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warnings.add_theme_color_override("font_color", WARNING_COLOR)

	_pickup = _check("Allow pickup from matching map sprites")
	_disappears = _check("Hide map sprite after pickup")
	_giftable = _check("Allow as a gift")
	_gift_tags = _line("Gift Tags (comma separated)", "Red, Green, Blue, Yellow")
	_giftable.toggled.connect(func(enabled: bool) -> void: _gift_tags.editable = enabled)
	_extra = _text("Additional Properties (JSON object)", 70)

	_status = _label(layout, "")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sprite_picker = FileDialog.new()
	_sprite_picker.title = "Choose Main Sprite"
	_sprite_picker.access = FileDialog.ACCESS_FILESYSTEM
	_sprite_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_sprite_picker.filters = PackedStringArray(["*.png, *.webp, *.jpg, *.jpeg, *.svg; Images"])
	_sprite_picker.file_selected.connect(_assign_sprite)
	add_child(_sprite_picker)


func _button(parent: Node, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _label(parent: Node, caption: String) -> Label:
	var label := Label.new()
	label.text = caption
	parent.add_child(label)
	return label


func _line(caption: String, placeholder := "") -> LineEdit:
	_label(_form, caption)
	var line := LineEdit.new()
	line.placeholder_text = placeholder
	_form.add_child(line)
	return line


func _text(caption: String, height: float) -> TextEdit:
	_label(_form, caption)
	var field := TextEdit.new()
	field.custom_minimum_size.y = height
	_form.add_child(field)
	return field


func _check(caption: String) -> CheckButton:
	var field := CheckButton.new()
	field.text = caption
	field.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_form.add_child(field)
	return field


func _refresh_list() -> void:
	_list.clear()
	var query := _search.text.strip_edges().to_lower()
	for id: String in _catalog.items:
		var item: Dictionary = _catalog.items[id]
		var display_name := str(item.get("name", id))
		if not query.is_empty() and query not in display_name.to_lower() and query not in id.to_lower():
			continue
		var index := _list.add_item("%s  ·  %d" % [display_name, int(item.get("shop_price", ItemCatalog.DEFAULT_PRICE))])
		var warnings := _catalog.sprite_warnings(str(item.get("sprite", "")), item.get("variants", []))
		_list.set_item_metadata(index, id)
		_list.set_item_tooltip(index, "\n".join(PackedStringArray([id]) + warnings))
		if not warnings.is_empty():
			_list.set_item_custom_fg_color(index, WARNING_COLOR)
		if id == _current_id:
			_list.select(index)


func _select_item(index: int) -> void:
	var id: String = _list.get_item_metadata(index)
	if id != _current_id and _commit_form():
		_show_item(id)
	_refresh_list()


func _show_item(id: String) -> void:
	_current_id = id
	_form.visible = not id.is_empty()
	_delete.disabled = id.is_empty()
	if id.is_empty():
		return
	var item: Dictionary = _catalog.items[id]
	_id.text = id
	_item_name.text = str(item.get("name", ""))
	_price.text = str(int(item.shop_price)) if item.has("shop_price") else ""
	_sprite.text = str(item.get("sprite", ""))
	_variants.text = "\n".join(PackedStringArray(item.get("variants", [])))
	_giftable.set_pressed_no_signal(item.has("gift_tags"))
	_gift_tags.editable = _giftable.button_pressed
	_gift_tags.text = ", ".join(PackedStringArray(item.get("gift_tags", [])))
	_pickup.set_pressed_no_signal(item.get("pickup_from_sprite", true))
	_disappears.set_pressed_no_signal(item.get("disappears_on_pickup", false))
	var extra := item.duplicate()
	for field: String in ItemCatalog.KNOWN_FIELDS:
		extra.erase(field)
	_extra.text = JSON.stringify(extra, "\t", false, true) if not extra.is_empty() else ""
	_shown_values = _form_values()
	_update_preview()


func _form_values() -> Array:
	return [_id.text, _item_name.text, _price.text, _sprite.text, _variants.text,
		_giftable.button_pressed, _gift_tags.text, _pickup.button_pressed,
		_disappears.button_pressed, _extra.text]


func _commit_form() -> bool:
	if _current_id.is_empty() or _form_values() == _shown_values:
		return true
	var id := _id.text.strip_edges()
	if id.is_empty() or (id != _current_id and _catalog.items.has(id)):
		_status.text = "Enter a unique item ID."
		return false
	var item_name := _item_name.text.strip_edges()
	if item_name.is_empty():
		_status.text = "Enter an item name."
		return false
	var price := _price.text.strip_edges()
	if not price.is_empty() and (not price.is_valid_int()
			or price.to_float() < 0 or price.to_float() > 9007199254740991.0):
		_status.text = "Enter a nonnegative whole shop price, or leave it blank for the default."
		return false
	var extra: Variant = {} if _extra.text.strip_edges().is_empty() else JSON.parse_string(_extra.text)
	if not extra is Dictionary:
		_status.text = "Additional Properties must be a JSON object."
		return false
	for field: String in ItemCatalog.KNOWN_FIELDS:
		if extra.has(field):
			_status.text = "Edit %s in its dedicated field." % field
			return false

	var item: Dictionary = _catalog.items[_current_id].duplicate()
	item.name = item_name
	_set_optional(item, "shop_price", price.to_int(), not price.is_empty())
	var sprite := _sprite.text.strip_edges().replace("\\", "/")
	_set_optional(item, "sprite", sprite, not sprite.is_empty())
	var variants := _entries(_variants.text.replace("\\", "/"), "\n")
	_set_optional(item, "variants", variants, not variants.is_empty() or item.has("variants"))
	_set_optional(item, "gift_tags", _entries(_gift_tags.text, ","), _giftable.button_pressed)
	_set_optional(item, "pickup_from_sprite", _pickup.button_pressed,
		item.has("pickup_from_sprite") or not _pickup.button_pressed)
	_set_optional(item, "disappears_on_pickup", _disappears.button_pressed,
		item.has("disappears_on_pickup") or _disappears.button_pressed)
	for field: String in item.keys():
		if field not in ItemCatalog.KNOWN_FIELDS and not extra.has(field):
			item.erase(field)
	item.merge(extra, true)
	_catalog.items[_current_id] = item
	if id != _current_id:
		var renamed := {}
		for key: String in _catalog.items:
			renamed[id if key == _current_id else key] = _catalog.items[key]
		_catalog.items = renamed
	_show_item(id)
	_status.text = "Unsaved changes."
	return true


func _set_optional(item: Dictionary, key: String, value: Variant, present: bool) -> void:
	if present:
		item[key] = value
	else:
		item.erase(key)


func _entries(value: String, delimiter: String) -> Array[String]:
	var entries: Array[String] = []
	for part: String in value.split(delimiter, false):
		var entry := part.strip_edges()
		if not entry.is_empty():
			entries.append(entry)
	return entries


func _update_preview() -> void:
	_preview.texture = null
	var path := _catalog.sprite_path(_sprite.text.strip_edges())
	if _catalog.has_sprite(_sprite.text.strip_edges()):
		var image := Image.load_from_file(path)
		if image != null and not image.is_empty():
			_preview.texture = ImageTexture.create_from_image(image)
	_update_sprite_warnings()


func _update_sprite_warnings() -> void:
	var sprite := _sprite.text.strip_edges()
	var warnings := _catalog.sprite_warnings(sprite, _entries(_variants.text, "\n"))
	if _preview.texture == null and _catalog.has_sprite(sprite):
		warnings.append("Could not preview main sprite: " + sprite)
	_warnings.text = "\n".join(warnings)
	_warnings.visible = not warnings.is_empty()


func _browse_sprite() -> void:
	_sprite_picker.current_dir = _catalog.art_directory
	_sprite_picker.popup_centered_ratio(0.8)


func _assign_sprite(path: String) -> void:
	var prefix := _catalog.art_directory.replace("\\", "/") + "/"
	path = path.replace("\\", "/")
	if not path.begins_with(prefix):
		_status.text = "Choose a sprite inside assets/overworld."
		return
	_sprite.text = path.trim_prefix(prefix)
	_update_preview()


func _new_item() -> void:
	if not _commit_form():
		return
	var id := "new_item"
	var suffix := 2
	while _catalog.items.has(id):
		id = "new_item_%d" % suffix
		suffix += 1
	_catalog.items[id] = {"name": "New Item"}
	_search.clear()
	_show_item(id)
	_refresh_list()
	_id.grab_focus()
	_id.select_all()
	_status.text = "New item added to the draft."


func _confirm_delete() -> void:
	var id := _current_id
	_confirm("Delete %s from the draft? Maps, shops, scripts and saved inventories may still reference it." % id,
		"Delete Item", func() -> void:
			_catalog.items.erase(id)
			var ids := _catalog.items.keys()
			_show_item(ids[0] if not ids.is_empty() else "")
			_refresh_list()
			_status.text = "Item deleted from the draft. Save Catalog to write the change.")


func _save_catalog() -> void:
	if not _loaded or not _commit_form():
		return
	_refresh_list()
	if _catalog.items == _saved_items:
		_status.text = "No changes to save."
	elif _catalog.save():
		_saved_items = _catalog.items.duplicate(true)
		_status.text = "Saved %d items to data/items.json." % _catalog.items.size()
	else:
		_status.text = _catalog.error


func _confirm(message: String, action: String, callback: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = message
	dialog.ok_button_text = action
	dialog.confirmed.connect(callback)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST:
		return
	if _catalog.items != _saved_items or (not _current_id.is_empty() and _form_values() != _shown_values):
		_confirm("Close the Item Editor and discard your unsaved changes?", "Discard Changes", get_tree().quit)
	else:
		get_tree().quit()
