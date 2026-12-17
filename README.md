# Elemental Angler

Top-down 2D pixel-art open-world game: travel the globe, catch elemental sea
creatures, sell them at auctions in shops you set up yourself, and absorb
elemental powers. Built with **Godot 4.x** (GDScript). See the Game Design
Document for the full vision; this repo follows its roadmap milestone by
milestone.

## Run

Open the folder in Godot 4.4+ (4.8 works; it may offer to upgrade the project
file) and press **F5**.

| Key | Action |
| --- | --- |
| WASD / arrows | Walk |
| Space / E / left click | Hold to charge a cast, release to throw. Press inside the hook window on a bite. Hold to raise line tension while reeling |
| Tab / I | Open the tank (catch list + essence) |

Walk down the dock, face the sea, hold Space, release, wait for the bobber to
flash in the fish's element color, press Space, then hold/release Space to keep
the marker inside the moving safe zone until the progress bar fills.

## Status

**Milestone 1: Walk and fish** (done): player movement, Coral Isles island with
dock, cast/bite/hook/reel/land mini-game, 3 fish, catch list, essence banking.

Next: Milestone 2 (tanks, shop, auction, gold).

## Layout

```
data/fish/*.tres        one FishData resource per fish; drop in a file to add a fish
data/regions/*.tres     RegionData resources
scripts/core/           Element, Rarity, FishData, RegionData, CatchRecord
scripts/autoload/       GameState, FishDatabase, Inventory (autoloads)
scripts/fishing/        FishingController (the mini-game state machine)
scripts/player/         Player (CharacterBody2D)
scripts/world/          IslandMap (generated placeholder tileset + layout)
scripts/ui/             HUD, reel/power meters, fish icon
tests/smoke_test.gd     headless playthrough test
```

## Tests

```bash
godot --headless --import
godot --headless --fixed-fps 60 res://tests/smoke_test.tscn
```

## Placeholder art

All visuals are drawn in code (generated tileset, drawn player and fish
icons) so the game runs with zero imported assets. The art spec (16x16 tiles,
32 colors, one shared outline color, element colors) is in the GDD; replace the
placeholders with SpriteCook sprites as each scene needs them.

## Design deviations / assumptions

- The GDD roster has no Coral Isles Common, so **Ripple Guppy** (Water, Common,
  15 gold) was added to make 3 catchable fish for milestone 1.
- Rod rarity caps are not enforced yet (`GameState.rod_max_rarity` is Epic) so
  all three fish can be caught; milestone 3 turns on the Wooden/Bamboo/... tiers.
- Only the Water `smooth_run` pull pattern is tuned; other elements' behaviors
  arrive in milestone 4. Mythic essence (80) is a guess; the GDD stops at Legendary (40).
- All mini-game numbers are starting values, as in the GDD.
