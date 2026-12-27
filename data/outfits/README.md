# Complete outfits

Add OutfitData `.tres` resources here with unique, stable `outfit_id` values.
The catalog resolves these IDs for saves. An empty or unavailable ID uses the
existing appearance art. No placeholder clothing is drawn over that art.

The default explorer outfits are registered as `default_female` and
`default_male` in their corresponding `.tres` files. Each references separate
cardinal and diagonal PNGs directly in `assets/trainers/player/data/outfits/`;
the art is not repacked or modified. The male diagonal sheet is named
`Clothing_Default_Male_Diagonal.png`.
Both use the same five-pose grid and padded canvas as PlayerSpriteFrames.

New adventures and selection previews use the default outfit for the selected
body template. Map-editor test launches use the male default. For existing saves,
open Bag > Outfits > Wear Explorer Outfit. The same button removes it for base
comparison. The saved equipped ID (including an empty ID for no outfit) is
respected when loading. Swim/dive clothing stays hidden until matching art is
available.

The male Medium Brown cardinal and diagonal base atlases are the authoritative
registration references for the male clothing. Appearance-specific footing
corrections belong to the other bases; do not shift this clothing to compensate.

`frame_regions` maps animation names (`idle_down`, `walk_down_right`, etc.) to
arrays of Rect2 atlas regions. Idle has one pose; walk has five, in the same order
as PlayerSpriteFrames. All eight directions need their own entries. Use one
atlas for all poses, or set optional `diagonal_atlas` to a separate diagonal
sheet; diagonal frame regions then address that sheet. Regions are centered and aligned
at the feet within `frame_size` (208 x 336 by default); transparent padding must
register the clothing to the matching base pose. Missing frames hide the outfit,
never substitute another pose. Swim/dive clothing is deferred.

Call `equip_player_outfit(resource)` or `equip_player_outfit(null)` to equip or
clear an outfit. Incompatible body templates are rejected. Equipped IDs persist
in saves. The Bag lists all catalog resources matching the current body template; purchasing
and ownership systems remain deferred.
Icon is optional, category and price are metadata, and visibility_masks optionally maps animation names to arrays of full-canvas
Texture2D masks, indexed by the same pose index. Mask alpha removes base pixels
only (opaque hides, transparent preserves); clothing itself is unaffected.
Missing masks use ordinary compositing. Foreground hair layering is deferred
until matching outfit art can be tested against the female long-hair presets. Resources are treated as immutable during
play; call clear_frame_cache() after editing atlas regions or replacing either atlas at
runtime. prepare_frames() warms the frame cache on equip, so walking and changing
direction reuse the same AtlasTexture resources.

Traditional Clothing is registered as `traditional_male` and `traditional_female`.
Each uses its supplied `Clothing_Traditional_*` cardinal and diagonal sheets,
with `category = "traditional"` and the same canonical frame layout. Choose
Bag > Outfits > Wear Traditional Clothing to equip it; the same choice removes
it, and Explorer remains available alongside it. New games keep the Explorer
default and existing saves retain their equipped ID. Traditional selection is
saved and restored exactly like Explorer. No separate animation clock is used.
