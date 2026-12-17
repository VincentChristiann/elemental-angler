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
| M | World map: discovered regions, shops, events and what each region needs |
| T | Attunement menu: spend essence on powers, pick active elements and the rod element |
| 4 / 5 | Quick Gavel (Lightning power) / Phantom Bid (Void power) during an auction |
| F9 | Debug builds only: +20000 gold and +100 essence of each tree element |
| Esc | Pause menu (save, new game, quit, tips on/off, music and sound volume); closes any open menu |
| H | Hide the tutorial tips |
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

**Milestone 3: Progress** (done): five rods that gate which rarities you can hook
(and add small handling perks), a Skiff and Sloop, a second region (**Ember
Coast**, reached by boat from the end of the dock, with its own fish, palette
and Collector-heavy crowd) and JSON save/load with autosave. Gear is bought in
the shop's **Upgrades** tab. Each region has its own "FOR SALE" shop plot (Shop 2
costs 800).

**Milestone 4: Elements** (done): the element chart now changes the reel. Rod vs fish
gives x1.5 / x0.6 progress, shown as STRONG/WEAK on the meter. Each element has its own
pull pattern: Water smooth runs, Earth stoic, Lightning erratic, Fire heat pulses, Ice
freezes your input, Toxic shrinks the safe zone, Void reverses controls. Void fish only
bite on a Void-element rod. Essence from landed fish buys powers in three attunement
trees (Fire, Water, Lightning; 3 tiers each, up to 2 elements active). Two active
elements unlock a fusion: Steam Cast (Fire+Water, flash-cook at the shop), Storm Surge
(Water+Lightning, shorter waits) and Plasma Line (Fire+Lightning, easier hooks, softer
heat pulses). The rod element needs the Elemental Rod.

**Milestone 5: World** (done): all six regions (Coral Isles, Ember Coast, Mangrove Delta,
Storm Archipelago, Glacier Shelf, Midnight Trench), each with its own palette, fish, bidder
pool and a shop plot. Regions start in fog: the Skiff charts Ember Coast, and the rest are
found through messages in bottles (10% per catch) and rumors from winning bidders (30% per
sale). Access rules follow the GDD: Sloop for Storm Archipelago, Sloop + Frost Line for
Glacier Shelf, Relic Rod + 3 regions found for Midnight Trench. Each region rolls weather
(rain, thunderstorm, fog, snow, heat wave; shown as a tint, particles and a HUD line) that
shifts fish odds (storms double Lightning fish) and has 2-3 events (fish run, festival,
rival auction) that start at midnight and change fish odds or demand. The Ice and Void
attunement trees arrive (Frost Line, Ice Path, Cold Read; Rift Cast, Rift Step, Phantom
Bidder) along with Alchemist and Noble bidders and the remaining 11 roster fish.

**Milestone 6: Polish** (done):
- **Audio:** every sound effect and each region's looping ambient music is synthesized in
  code (no asset files): cast, splash, bite, hook, tension warning, snap, landing fanfares
  (bigger for Epic+, a long one for Mythic), bids, hype, gavel, sold/unsold, coins, power
  unlocks, event bells, boat horn, thunder and a rain/snow bed. Music and Sound volumes are
  sliders in the pause menu and are saved to `user://settings.cfg`.
- **Juice:** screen shake on snapped lines and big catches, a water ring and splash at the
  bobber, a bouncing catch popup, a colour flash for Epic+ catches and floating "+gold" on sales.
- **Tutorial:** nine short tips that advance as you walk, cast, hook, reel, open the tank,
  build the shop, run an auction and buy a rod. [H] hides them; the pause menu brings them back.
  Saves from before the tutorial show no tips.
- **Mythic Prism Kraken:** the first dual-element fish (Fire and Ice, 25,000g). It uses both
  behaviors (heat pulses and freezes), drops essence of both elements and averages both
  matchups. It bites (about 1 cast in 12) only with the Relic Rod during a rare **Prism
  Tide**, which can begin at midnight (4% a day) once all six regions are discovered.
- **Balance pass:** `tests/balance_sim.tscn` prints expected gold per hour for every rod and
  region (see below). Ripple Guppy went from 15g to 20g so the first hour with the Wooden rod
  earns about 430 gold, matching the GDD's ~500 gold target.

Roadmap complete. Next up would be real SpriteCook sprites and a playtest-driven tuning pass.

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
scripts/world/          shop.gd (plot/building), boat.gd, island_map.gd
scripts/autoload/save_system.gd   JSON save/load (user://save.json)
data/rods, data/boats   RodData / BoatData; add a tier by adding a file
tests/                  smoke (fishing loop), auction, progression (rods/boats/travel/save), ui (menus + sailing)
```

## Tests

```bash
godot --headless --import
godot --headless --fixed-fps 60 res://tests/smoke_test.tscn   # fishing loop, ~1 min
godot --headless res://tests/auction_test.tscn                # auction/economy logic
godot --headless res://tests/progression_test.tscn            # rods, boats, travel, save/load
godot --headless res://tests/elements_test.tscn               # chart, attunement, fusions, behaviors
godot --headless res://tests/world_test.tscn                  # regions, fog, weather, events, new bidders
godot --headless --fixed-fps 60 res://tests/polish_test.tscn  # audio synthesis, tutorial, Mythic, saves
godot --headless res://tests/balance_sim.tscn                 # economy report (gold per hour), not pass/fail
godot --headless --fixed-fps 60 res://tests/ui_test.tscn      # shop menu, auction UI, sailing
```
`ui_test` saves screenshots when `UI_TEST_SHOTS=<dir>` is set and a display is available
(e.g. `xvfb-run -a godot --rendering-driver opengl3 ...`).

## Placeholder art

All visuals are drawn in code (generated tileset, drawn player and fish
icons) so the game runs with zero imported assets. The art spec (16x16 tiles,
32 colors, one shared outline color, element colors) is in the GDD; replace the
placeholders with SpriteCook sprites as each scene needs them.

## Design deviations / assumptions

- **Two extra fish** so every rod tier matters: Reef Wrasse (Water, Uncommon, 55g,
  Coral Isles) and Ashfin Mullet (Fire, Uncommon, 60g, Ember Coast). The GDD roster
  has no Uncommon fish in either region, which would make the Bamboo rod useless.
- **Rod perks beyond the rarity cap** (hook window, wider safe zone, cast range) are
  my addition. Rods are bought in order, not picked from a list.
- **Elemental rod** has an attunement slot flag but no element until milestone 4.
- **Fire fish** use the GDD's heat pulse (tension spikes every 4 seconds, with a
  flashing warning just before). Other element behaviors come in milestone 4.
- **Travel:** the fuel cost and days are set by the destination region (Ember Coast:
  12 gold, half a day). The Sloop adds 4 tank slots; it has nowhere new to sail to
  until the Storm Archipelago and Glacier Shelf exist (milestone 5).
- **Saving:** autosaves 0.5 s after catches, sales, purchases and travel, every
  30 s, and on quit. A corrupt save is kept as `save.json.corrupt` and a new game starts.
  Delete `user://save.json` (or use Esc > New game) to start over.
- **Camera:** uses its own follow instead of Godot's built-in smoothing, which goes
  unstable after a frame longer than about 0.25 s and can leave the camera off the
  map. Pixel snapping is on.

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
  20 gold, in line with the GDD's other Commons) was added to make 3 catchable fish for milestone 1.
- Rod rarity caps are not enforced yet (`GameState.rod_max_rarity` is Epic) so
  all three fish can be caught; milestone 3 turns on the Wooden/Bamboo/... tiers.
- Only the Water `smooth_run` pull pattern is tuned; other elements' behaviors
  arrive in milestone 4. Mythic essence (80) is a guess; the GDD stops at Legendary (40).
- All mini-game numbers are starting values, as in the GDD.

### Milestone 4 assumptions
- Trees are Fire, Water and Lightning. Lightning essence cannot be earned until Lightning fish exist (Milestone 5); F9 grants it in debug builds.
- Lava Step (Fire tier 2) is data-only and marked [later] until lava terrain exists.
- Heat of Bidding = +8 points on round-1 raises; Smooth Talker = +1 auction round; Quick Gavel = end early at 90% of the top bid (never below reserve); Surge Dash = free, 0.1-day trip to a region where you own a shop.
- Storm Surge and Plasma Line are my own fusion designs; Steam Cast is a flash-cook button at the shop (cooked fish do not age; Chefs pay x1.6, Aquarium Owners x0.4).
- All seven pull behaviors are implemented, but only Fire and Water fish exist so far, so the others are covered by synthetic fish in tests.

### Milestone 5 assumptions
- Frost Line (Ice) and Rift Cast (Void) are bought with 15 Water / 15 Toxic essence, because Ice and Void essence can't be earned before you can reach their waters. Other powers use their own element's essence.
- Void fish still need a Void rod element; Rift Cast doubles their bite odds. The trench shows a hint when you lack one.
- Ice Path is data-only ([later]). Earth and Toxic have no attunement trees yet. The attunement menu pages through the five trees.
- Cold Read shows each bidder's budget as a range of +/-20%. Phantom Bid lifts the price 10% (never past what the real leader would pay), once per auction. Rift Step is free and near-instant, once per in-game day, to a region with your shop.
- Alchemists skip fish below Epic. Nobles pay 2x for Legendary and 0.5x otherwise.
- Weather is rolled for the region you are in (every 4-10 in-game hours); events run in all discovered regions. A rival-auction event is modelled as lower demand rather than a separate bidder.
- Not done: fish migration trails as a discovery method, choosing the shop tile, dual-element fish and the Mythic Prism Kraken (Milestone 6), a second shop per region.

### Milestone 6 notes
- Balance report (Coral Isles, competent player, one auction per fish, default 40%/50% prices): Wooden ~430 gold/h, Bamboo ~810, Steel ~1,960, Elemental ~2,950. At those rates the Bamboo rod is affordable after about an hour, Steel after about three, and the Elemental rod after about five. The Relic Rod mainly buys access (Midnight Trench, Legendaries). Real playtests should adjust this; the auction timer (about 80 s per fish) is the main bottleneck.
- All audio is a placeholder synthesized at startup; it is silent in headless runs unless forced. Real recorded sound and SpriteCook art can replace it later.
- The Prism Kraken needs the Relic Rod because the GDD lists no rod that reaches Mythic; the 4% daily tide chance, 1-day length and about 1-in-12 bite weight are my numbers.
- Not done: a second dual-element fish below Mythic, in-game rumors about the Prism Tide, real-sprite art, controller support.
