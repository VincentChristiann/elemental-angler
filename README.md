# Elemental Angler

Top-down 2D pixel-art open-world game: travel the globe, catch elemental sea
creatures, sell them at auctions in shops you set up yourself, and absorb
elemental powers. Built with **Godot 4.8** (GDScript). See the Game Design
Document for the full vision; this repo follows its roadmap milestone by
milestone.

## Run

Open the folder in Godot 4.8 and press **F5**. (Project targets 4.8; tested headless on 4.8.)

| Key | Action |
| --- | --- |
| WASD / arrows | Walk |
| Space / E / left click | Hold to charge a cast, release to throw. Press inside the hook window on a bite. Hold to raise line tension while reeling |
| F | Interact (build / open the shop) |
| Tab / I | Open the tank (catch list + essence) |
| 1 / 2 / 3 | Hype during an auction: Describe, Show off, Dramatize |

Walk down the dock, face the sea, hold Space, release, wait for the bobber to
flash in the fish's element color, press Space, then hold/release Space to keep
the marker inside the moving safe zone until the progress bar fills.

## Status

**Milestone 1: Walk and fish** (done): player movement, Coral Isles island with
dock, cast/bite/hook/reel/land mini-game, 3 fish, catch list, essence banking.

**Milestone 2: Sell** (done): tanks with freshness decay, a shop plot you build
for 300 gold, and real-time auctions with Collector, Chef and Aquarium Owner
bidders, hype actions, reserve prices, a 5% listing fee and gold. A day/night
clock drives freshness decay, regional demand and bidder turnout.

How to play the loop: fish, walk to the "FOR SALE" plot and press **F** to build
the shop (you start with exactly 300 gold), press **F** again to open it, pick a
fish, set opening price and reserve, and run the auction. Fish you carry go
stale 5% per in-game day; fish in the shop tank do not.

Next: Milestone 3 (rods, boat, second region, save and load).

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
scripts/auction/        AuctionManager (pure logic), AuctionBidder, AuctionSale
data/bidders/*.tres     BidderData resources (add a bidder type by adding a file)
scripts/world/shop.gd   the shop plot / building
tests/                  smoke (fishing loop), auction (economy logic), ui (menu flow)
```

## Tests

```bash
godot --headless --import
godot --headless --fixed-fps 60 res://tests/smoke_test.tscn   # fishing loop, ~1 min
godot --headless res://tests/auction_test.tscn                # auction/economy logic
godot --headless --fixed-fps 60 res://tests/ui_test.tscn      # shop menu + auction UI
```
`ui_test` saves screenshots when `UI_TEST_SHOTS=<dir>` is set and a display is available
(e.g. `xvfb-run -a godot --rendering-driver opengl3 ...`).

## Placeholder art

All visuals are drawn in code (generated tileset, drawn player and fish
icons) so the game runs with zero imported assets. The art spec (16x16 tiles,
32 colors, one shared outline color, element colors) is in the GDD; replace the
placeholders with SpriteCook sprites as each scene needs them.

## Design deviations / assumptions

- **Starting gold is 300.** The GDD prices Shop 1 at 300 but you earn gold at
  shops, so the player starts with exactly one shop's worth.
- **The shop goes on a fixed plot** near the dock. Choosing your own tile makes
  more sense once there are several regions (milestone 5).
- **Tanks:** you carry up to 6 fish (casting is blocked when full) and the shop
  tank holds 4 more at full freshness. Real tank upgrades come with boats and
  shop upgrades.
- **Live specimen** listing: Aquarium Owners pay +15%, Chefs -15%.
- **Hype:** Describe +5%, Show off +8% (Collectors and Aquarium Owners only),
  Dramatize +12% with a 30% chance to flop -4%. Each once per auction, never in
  the final round.
- **Bidder budgets** are tuned so reserve price is a real risk/reward choice:
  on a Pearl Octopus a 50% reserve sells ~80% of the time, a 70% reserve ~35%.
- Auctions end early if nobody can outbid the leader, so they run 13 to 93 seconds.

- The GDD roster has no Coral Isles Common, so **Ripple Guppy** (Water, Common,
  15 gold) was added to make 3 catchable fish for milestone 1.
- Rod rarity caps are not enforced yet (`GameState.rod_max_rarity` is Epic) so
  all three fish can be caught; milestone 3 turns on the Wooden/Bamboo/... tiers.
- Only the Water `smooth_run` pull pattern is tuned; other elements' behaviors
  arrive in milestone 4. Mythic essence (80) is a guess; the GDD stops at Legendary (40).
- All mini-game numbers are starting values, as in the GDD.
