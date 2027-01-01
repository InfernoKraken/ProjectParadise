# Item Editor

From the Project Paradise repository root, run

```powershell
godot --rendering-driver opengl3 --path tools/item_editor
```

Filter the list by item name or ID. The number beside each item is its base price in tations. Leave **Shop Price** blank to use the game default of 100, or enter 0 to disable purchases of that item.

Use **New Item** to draft an item and **Save Catalog** to write edits, additions, and deletions to `data/items.json`. Item IDs are unique and may be referenced by maps, shops, scripts, and saved inventories. Update those references separately when renaming or deleting an item.

Sprite paths are relative to `assets/overworld`. For a new fruit, choose its image with **Browse**, or type a path such as `fruit/example.png`. The editor highlights items with missing art and lists the missing main sprite or variant paths on selection. You can save items before their art is ready.
