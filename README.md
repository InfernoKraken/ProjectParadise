# Project Paradise

**A 2.5D tropical monster-collecting RPG built in Godot 4.**

Project Paradise takes place in Jalvoea, a region inspired by Panama's coastal cities, humid rainforests, and tropical biodiversity. The project combines creature collecting and turn-based battles with exploration, character customization, and a living overworld where small interactions with the people and environment can have lasting effects.

## Demo in development: Jalvoea City

The current development milestone is the capital city, a large coastal hub designed to introduce the region's ecology, culture, and gameplay systems. The repository contains a playable development prototype, not a finished or packaged demo.

### Explore the city

- **Tropical Research Institute** — choose a starter Fakemon through an interactive introduction.
- **City districts** — four enterable homes, a medical ward, the first Challenger stadium interior, and outdoor market areas.
- **Orchid Botanical Garden** — explore a dedicated tropical plant and habitat exhibit.
- **Canal and waterfront** — animated boat traffic, coastal scenery, beach furnishings, and shallow-water areas.

### Experience a living coastline

- Animated shoreline waves, water glistening, underwater caustics, depth-sensitive water effects, and temporary beach footprints.
- Beachgoers with time-of-day schedules, wandering and scripted movement, wading and swimming behaviors, and dialogue reflecting their surroundings.
- Collect shells deposited by the ocean and discover tropical fruits and other items.
- Help residents with small quests, such as collecting shells for a family, building a sandcastle, or bringing a thirsty beachgoer a coconut. Persistent quest flags can change dialogue, NPC behavior, and visible world objects.
- An initial **NPC reputation system** gives individual residents a score from 0 to 100 based on quest outcomes. Dialogue can respond to reputation, and repeating an interaction does not stack the same outcome.

### Customize the player

- Male and female player templates with multiple skin and hair presets.
- Eight-direction walking animations with aligned cardinal and diagonal sprite sheets.
- Layered Explorer and traditional Jalvoean outfits, changeable through **Bag > Outfits**.
- Player appearance and equipped outfits persist in saved adventures. Clothing purchasing and ownership are still planned.

## Core gameplay systems

- Starter selection, wild encounters, creature followers, a party system, and a species encyclopedia.
- Turn-based battles with moves, types, gender and species stats, special conditions, and foundational trainer encounters.
- [Special conditions reference](SPECIAL_CONDITIONS.md)
- Habitat and encounter data for grass and water, evolution data, and medical wards.
- Inventory, persistent quest flags, scripted NPC interactions, and save/load support.
- A day/night world clock and shared overworld lighting, including light-emitting creatures.

## Technical highlights

Project Paradise is also a content-authoring and systems-engineering project. The game uses data-driven maps, species, items, outfits, and event scripts to make expanding the region practical.

| System | Implementation |
| --- | --- |
| Overworld | 2.5D world coordinates, depth-sorted sprite art, terrain, collision, map transitions, and shared interior layouts |
| Map authoring | Standalone [Map Editor](tools/map_editor/README.md) with object placement, terrain painting, NPC editing, warps, scripting, validation, and shoreline controls |
| Creature authoring | Standalone [Fakemon Editor](tools/fakemon_editor/README.md) for species data, evolution relationships, moves, encounters, art packages, and battle anchors |
| Item authoring | Standalone [Item Editor](tools/item_editor/README.md) for catalog entries, shop prices, gift tags, pickup settings, and sprite checks |
| Event scripting | A purpose-built [scripting language](docs/scripting_reference.md) for dialogue, conditions, movement, item exchanges, persistent flags, reputation, and world events |
| Appearance | Resource-based [outfit catalog](data/outfits/README.md), synchronized sprite layers, and cached animation frames |
| Rendering | Custom shoreline and caustic shaders, world lighting, terrain batching, and cached art projection |

### Developer notes

- Map data lives in [`data/maps/`](data/maps/). [`map_index.json`](data/maps/map_index.json) declares how maps are assembled into the world. Positions use `[x, y, z]`, sizes generally use `[width, height, depth]`, and map origins separate simultaneously loaded regions in 3D space. [Shared layouts](docs/shared_layouts.md) let multiple interiors reuse geometry while retaining independent NPCs, scripts, and destinations.
- Move animation fields are resolved centrally by `MoveAnimationResolver`. An optional `animation_id` selects a custom animation from `data/move_animations/`; otherwise `fallback_animation` selects a generic engine animation. `animation_kind` is a deprecated compatibility alias. A valid custom animation takes precedence over the fallback, and `fallback_animation` takes precedence over `animation_kind`.
- Battle animation anchors resolve in order: requested semantic anchor → `origin` → processed sprite center. Missing optional anatomy silently uses `origin`; missing `origin` warns and safely uses the processed center.

## Run the prototype

1. Clone this repository.
2. Open the root `project.godot` in a compatible Godot 4 editor (the current project configuration targets Godot 4.7 with the Mobile renderer).
3. Allow Godot to import the assets, then run the project with **F5**. Alternatively, use `godot --path .` from the repository root.
4. Move with **WASD** or the **arrow keys**; open the party menu with **P**.

The Map Editor also provides a **Test Map** workflow for exploring authored maps with a test party. A standard new adventure begins with appearance selection and no party until a starter is chosen.

## Roadmap to the city demo

- [ ] Finish Jalvoea City's remaining park, beach and public spaces.
- [ ] Complete the clothing mall and market interactions.
- [ ] Populate remaining city locations with NPCs, dialogue, and activities.
- [ ] Rebuild the trainer system and complete the Challenger experience.
- [ ] Continue testing quests, reputation, traversal, save compatibility, and performance.
- [ ] Polish and package a playable demo.

## Asset credits

See [asset licensing and attribution](assets/Licensing.txt) for the project's art workflow and water caustic texture credits.
