# Elemental Angler: Sprite Generation Prompt

Dec 17, 2026 · @Automation Engineer

## How to use this document

This document is for Claude Code once SpriteCook is connected. It has a master prompt to paste, then the details the prompt points to: style rules, a full asset list, file naming and a testing checklist.

1. Export this document as Markdown and save it in your Godot project as `docs/SPRITES.md`.
2. Make sure the main design document and both addenda are in `docs/` too.
3. Paste the master prompt below into Claude Code, run from the project folder.
4. Claude Code works in phases and stops after each one for your review, so credits are not wasted if the style is wrong.

The game already runs on code-drawn placeholders. Each phase replaces placeholders with real sprites and tests that the game still runs.

## Master prompt

Paste this into Claude Code:

```text
You are the art pipeline and integrator for my Godot 4 game, Elemental Angler (2D pixel art, top-down, open world, fishing and auctions).

READ FIRST: docs/GDD.md, docs/GDD_addendum_1.md, docs/GDD_addendum_2.md and docs/SPRITES.md. SPRITES.md is the source of truth for style, asset list, sizes, naming and phases. If documents conflict, the addenda win over the main GDD.

TASK: Replace every code-drawn placeholder in the game with real pixel-art sprites generated through SpriteCook, wire them into the scenes, and test that the game still runs.

STEPS
1. Confirm the SpriteCook tools are available and list them. If they are not, stop and tell me how to connect them. Check my credit balance if a tool exists for it and report it.
2. Load the SpriteCook skills for workflow essentials, sprite generation, tilesets, animation and UI kits before generating anything.
3. Work through the phases in SPRITES.md in order. In each phase:
   a. Generate ONE sample asset first (the first row of that phase), save it, show me its file path, and describe it. Do not continue until it matches the style bible. Reuse that asset as the style reference for everything else in the phase.
   b. Generate the rest of the phase's assets, following the naming and folder rules.
   c. Save SpriteCook asset IDs in assets/art/manifest.json (name, id, size, frames, phase) so assets can be regenerated or edited later.
   d. Replace the matching placeholders in the scenes. Keep placeholders only for assets not yet generated.
   e. Apply the Godot import rules in SPRITES.md (nearest filter, no mipmaps, correct frame sizes).
   f. Run the testing checklist for the phase. Run the game (headless or a scripted smoke test where possible) and fix errors or warnings you caused.
4. STOP at the end of every phase. Report what was generated, what was replaced, credits used, test results and anything that looks off. Wait for my OK before the next phase.

RULES
- Keep every sprite consistent with the style bible: tile size 16x16, 32-color palette, one shared outline color, element colors as listed.
- Do not invent new asset names or sizes; add questions to the report instead.
- Do not change game logic except where a sprite requires it (frame counts, collision sizes, offsets).
- Never delete the placeholder code; it sits behind the `Settings.placeholder_art` flag (F10 in debug builds) so I can compare old and new art.
- Do not spend credits on re-generating assets that already pass. Prefer editing or recoloring existing SpriteCook assets for variants.
- Ask me before any single phase would use more than 40 generations.

START NOW with Phase 1.
```

## Style bible

Every prompt sent to SpriteCook starts from these rules so all assets look like one game.

| Rule | Value |
| --- | --- |
| Look | Clean modern pixel art, slightly chunky, readable at small size, soft top-left light |
| Tile size | 16x16 |
| Palette | 32 colors total; each region shifts the palette but keeps the structure |
| Outline | One shared dark outline color (deep navy) on characters, fish, items and buildings; no outline on terrain tiles |
| Perspective | Top-down with a slight 3/4 tilt for characters and buildings; fish shown in side view in portraits and top-down when swimming |
| Shading | 2 to 3 shades per color, no gradients, no anti-aliasing, no dithering except on water |
| Background | Transparent for all sprites and icons |
| Mood | Warm, adventurous and playful; creatures should look cool and slightly stylized, never cute-only |

**Element colors** (use as the dominant accent on creatures, icons and effects):

| Element | Main color | Motif |
| --- | --- | --- |
| Fire | #E8573A | Flames, embers, glowing cracks |
| Ice | #8FE3F0 | Crystals, frost, translucent scales |
| Earth | #8B6B3E | Stone plates, moss, geodes |
| Lightning | #F5D93A | Sparks, jagged marks, glowing fins |
| Water | #3A78E8 | Bubbles, flowing fins, pearls |
| Toxic | #7CCB3B | Spines, drips, spotted patterns |
| Void | #5B2BA0 | Stars, rifts, glowing eyes |

**Prompt template** for every sprite:

`pixel art, [subject], [size], top-down game sprite, [element motif and color], shared dark navy outline, 32-color palette, 2 to 3 shades per color, no gradients, no anti-aliasing, transparent background, matches the reference style`

For animations, add the number of frames and the motion (for example: “4-frame swim loop, tail moves side to side”).

## Asset list: characters and NPCs

The Phase column says when each asset is generated (phases are defined at the end of this document). Directions are down, up, left and right; left can be a flipped copy of right to save credits if the design is symmetric.

| Asset | Size (pixels) | Frames | Phase |
| --- | --- | --- | --- |
| Player, default look | about 32 px tall in a 40x40 frame | 4 directions: walk 8 frames, idle 8 (down only), cast 3, reel 2. *Approved Dec 23, 2026; was 16x24 with 4 walk frames.* | 1 |
| Rod overlay (one base rod, recolored per rank 1 to 6) | 16x24 | Same frames as the player’s cast and reel | 1 |
| Bidder: Collector | 16x24 | Idle 2, bid 2, win 2, lose 2 | 3 |
| Bidder: Chef | 16x24 | Same | 3 |
| Bidder: Aquarium owner | 16x24 | Same | 3 |
| Bidder: Alchemist | 16x24 | Same | 3 |
| Bidder: Noble | 16x24 | Same | 3 |
| Rival auctioneer (Captain Marlow) | 16x24 | Same | 3 |
| Hired auctioneer, Apprentice | 16x24 | Idle 2, working 4, sleeping 2 | 3 |
| Hired auctioneer, Journeyman | 16x24 | Same | 3 |
| Hired auctioneer, Master | 16x24 | Same | 3 |
| Hired auctioneer, Legend | 16x24 | Same | 3 |
| Character creation layers: bodies (3), hair styles (10), outfits (6), hats (6) | 16x24 | Same frames as the player, drawn as separate layers; skin and hair colors via palette swap | 5 |
| Story NPCs: old auctioneer, healer, ship captain, tournament host | 16x24 | Idle 2 | 5 |
| Pirates and pirate captain | 16x24 | Idle 2, attack 3 | 6 |

All human characters share the same proportions so layers line up. Skin tones, hair colors and bidder accent colors are palette swaps done in Godot, not new generations.

## Asset list: terrain tilesets by region

Every terrain is a 15-piece dual-grid autotile at 16x16 (as SpriteCook’s tileset workflow produces), with water animated in 4 frames. Props are single sprites or small multi-tile objects placed on the map. Coral Isles is generated first because it is the starter region.

| Region | Terrains | Props | Phase |
| --- | --- | --- | --- |
| Coral Isles | Shallow water, deep water, sand, grass, dock planks | Palm trees, shells, rocks, coral, beach hut, lantern post | 1 |
| Ember Coast | Lava rock, ash sand, lava (animated), obsidian shore | Lava vents, charred trees, geysers, ember rocks | 4 |
| Mangrove Delta | Mud, swamp water, shallow marsh, mangrove roots | Mangrove trees, reeds, toxic bubbles, wooden walkways | 4 |
| Storm Archipelago | Wet stone, dark water, wind-swept grass | Lightning rods, shipwrecks, sea stacks, storm clouds | 4 |
| Glacier Shelf | Ice sheet, snow, frozen water, crevasse | Ice spikes, igloos, frozen ship, aurora lights | 4 |
| Midnight Trench | Abyss rock, glowing void water, crystal ground | Void crystals, rifts, giant bones, glowing coral | 4 |
| World map | Ocean, region island icons, fog tile, route lines | Boat marker, region icons (6), shop markers | 4 |

Terrain tiles have no outline. Each region uses its own palette shift (warm for Ember Coast, cool for Glacier Shelf) but keeps the same 32-color structure so the regions still feel like one world.

## Asset list: fish and sea creatures

Each creature needs a portrait (side view, 32x32, shown on catch popups and auction cards) and a swim loop (top-down, 32x32, 4 frames, used in the water). Variants such as Albino, Golden and Shadow are palette swaps and size changes done in Godot; do not generate them.

| Creature | Element | Rarity | Design notes |
| --- | --- | --- | --- |
| Cinder Minnow | Fire | Common | Tiny orange and black minnow, glowing ember tail |
| Magma Pike | Fire | Rare | Long dark pike with glowing orange cracks along the body |
| Emberjaw Eel | Fire | Epic | Serpentine eel, red-black scales, jaws wreathed in flame |
| Frostfin Cod | Ice | Common | Pale blue cod with frosted fins |
| Rime Ray | Ice | Rare | Flat ray, white frost patterns, icicle tail |
| Glass Narwhal | Ice | Epic | Translucent crystal body, glass horn |
| Voltfin Sardine | Lightning | Common | Silver and yellow sardine, spark-edged fins |
| Stormray | Lightning | Rare | Dark blue-grey ray with yellow lightning stripes |
| Skyfork Serpent | Lightning | Legendary | Long sea serpent, forked yellow crest, small storm cloud aura |
| Clay Mudskipper | Earth | Common | Brown mudskipper with clay-like plates |
| Geode Crab | Earth | Rare | Crab with a crystal geode shell |
| Gloomscale Lionfish | Toxic | Uncommon | Green and purple lionfish, spines dripping toxin |
| Tidecaller Turtle | Water | Rare | Sea turtle, coral shell, glowing water swirls |
| Pearl Octopus | Water | Epic | Blue octopus holding glowing pearls |
| Rift Jelly | Void | Epic | Purple jellyfish with a star-filled bell |
| Abyssal Anglerwitch | Void | Legendary | Black anglerfish, violet glowing lure shaped like a witch’s hat |
| Prism Kraken (Mythic, 64x64) | Fire and Ice | Mythic | Giant kraken, fire tentacles on one side, ice on the other, prism core |

The first 16 creatures are generated in Phase 2 and the Prism Kraken in Phase 6. Remaining species (about 60 more at full release) are added region by region after launch of the first slice, using the same prompt template.

## Asset list: boats, buildings, items, UI and effects

| Asset | Size (pixels) | Frames | Phase |
| --- | --- | --- | --- |
| Rowboat, Skiff | 48x48 | 4 directions, 2 frames each. *Enlarged Dec 23, 2026; were 32x32.* | 4 |
| Sloop | 56x56 | Same. *Was 32x32.* | 4 |
| Galleon | 80x80 | Same. *Was 48x48.* | 4 |
| Shop building, 3 tiers | 48x48 | 1 each, plus open and closed door | 3 |
| Auction stage | 48x32 | 1, plus 2-frame crowd animation | 3 |
| Tanks: basic, aerated, temperature-controlled, element (tinted per element) | 16x16 | 1 each, plus 2-frame bubble loop | 3 |
| Market board, workbench, rod rack, bait shelf | 16x16 or 32x16 | 1 each | 3 |
| Element icons (7) | 16x16 | 1 each | 1 |
| Currency icons: Fish Coin, Gem | 16x16 | 1 each | 1 |
| Rarity frames (6) for fish cards | 40x40 | 1 each | 2 |
| HUD frame, panels, buttons, tension bar, progress bar | 9-slice or 16x16 | States: normal, hover, pressed, disabled | 1 |
| Auction UI: bid button, gavel, round timer, bidder cards | 16x16 and 9-slice | Gavel 3 frames | 3 |
| Bait icons: worm, shrimp, glow bug, element bait (7), rare, golden, Titan lure | 16x16 | 1 each | 5 |
| Rod icons, ranks 1 to 6 | 16x16 | 1 each | 5 |
| Crafting materials: essence (7), scales, shells, driftwood, rope, pearl, void shard | 16x16 | 1 each | 5 |
| Crafted items: essence crystals (7), lures, charms, rod parts, tank modules | 16x16 | 1 each | 5 |
| Fishing effects: bobber, splash, ripple, bite alert, cast line | 16x16 | 3 to 4 frames | 1 |
| Element bite effects (7) | 32x32 | 4 frames | 2 |
| Essence absorb and level-up effects | 32x32 | 6 frames | 5 |
| Weather overlays: rain, snow, fog, storm flash | Full screen, tileable | 4 frames | 5 |
| Sea event sprites: storm cloud, drifting crate, pirate ship, rival ship, fish school | 16x16 to 48x48 | 2 to 4 frames | 6 |
| Titan fish and guild event props (later) | 64x64 and up | 4 frames | After launch |

Day and night are handled by a color shader in Godot, so no separate night art is needed.

## Folder structure, naming and Godot import rules

**Folders**

```text
assets/art/
  characters/     player, bidders, auctioneers, NPC layers
  tilesets/       one folder per region (coral_isles, ember_coast, ...)
  fish/           portraits and swim loops
  boats/
  buildings/      shops, stage, tanks, furniture
  items/          bait, rods, materials, crafted items, currency
  ui/             icons, frames, bars, buttons
  effects/        splash, bites, weather, essence
  frames/         SpriteFrames .tres resources
  manifest.json   name, SpriteCook asset id, size, frames, phase
```

**Naming:** lowercase snake\_case, category first. Examples: `fish_magma_pike_portrait.png`, `fish_magma_pike_swim.png`, `player_default_walk.png`, `tileset_coral_isles_sand.png`, `icon_element_fire.png`. Animations are a single horizontal strip per animation, frames left to right, each frame the full sprite size. Never put spaces or capital letters in file names.

**Godot import rules**

| Setting | Value |
| --- | --- |
| Default texture filter (Project Settings) | Nearest |
| Texture import | Lossless compression, mipmaps off, filter off |
| 2D pixel snap | Snap 2D transforms and vertices to pixel on |
| Stretch mode | `canvas_items` (keeps text crisp). If pixel art looks uneven at some window sizes, try integer scaling for the world only. *Decided Dec 17, 2026; replaces "viewport with integer scaling".* |
| Base resolution | 480x270 (scales evenly to 1080p at 4x). The HUD and menus are built for it; 16x16 tiles and 16x24 characters are unaffected. *Decided Dec 17, 2026; replaces 320x180.* |
| TileSet tile size | 16x16, with the tileset’s terrain sets configured as dual-grid |
| Animations | AnimatedSprite2D with SpriteFrames; walk 8 fps, idle 3 fps, fish swim 6 fps, water 4 fps |
| Collision | Player collision about 10x6 at the feet; props have their own small shapes |

## Phases, credit control and testing

Claude Code stops after each phase so the style can be corrected before more credits are spent. Counts are rough estimates of SpriteCook generations; they depend on how many assets pass on the first try.

| Phase | Contents | About (generations) | Done when |
| --- | --- | --- | --- |
| 1. Core slice | Default player and rod overlay, Coral Isles tilesets and props, element and currency icons, HUD, fishing effects | 25 to 35 | You can walk the Coral Isles and fish with real art |
| 2. Starter fish | 16 creatures (portraits and swim loops), rarity frames, element bite effects | 35 to 40 | Every catch shows the right sprite |
| 3. Shop and auction | Bidders, hired auctioneers, shop tiers, stage, tanks, furniture, auction UI | 35 to 40 | A full catch-to-sale loop runs with real art |
| 4. World | Boats, five more region tilesets and props, world map | 40 (ask first) | You can sail to every region |
| 5. Characters and items | Character creation layers, story NPCs, bait, rods, materials, crafted items, weather and essence effects | 40 (ask first) | Character creation and crafting use real icons |
| 6. Events and Mythic | Sea events, pirates, Prism Kraken | 15 to 20 | Sea events and the Mythic fish have art |

**Credit control**

- Always generate one sample first and get approval before the rest of the phase.
- Reuse the approved sample as the style reference for the whole phase.
- Generate variants by recoloring or editing existing assets, never from scratch.
- Keep asset IDs in `manifest.json` so anything can be edited later without regenerating.
- Report credits used and credits left after every phase.

**Testing checklist** (run after every phase)

- The project opens in Godot with no errors or missing-resource warnings.
- Every scene that uses new art loads and runs without crashing; run a headless smoke test that loads each changed scene.
- All sprites are on the 16x16 grid, use nearest filtering and are not blurry at 3x and 4x zoom.
- Animations loop at the right speed and facing directions are correct.
- Player collision matches the new sprite at the feet; the player cannot walk through props.
- Tile edges line up with no seams, and water animates.
- Element colors match the style bible in icons, effects and fish.
- Placeholders are replaced only for assets that exist, and still work behind the debug flag.
- Where a display is not available, Claude Code says so and lists exactly what I should check visually when I run the game.
- A short report lists the assets added, the files changed, credits used and any problems.
