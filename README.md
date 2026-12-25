# Elemental Angler

Top-down 2D pixel-art open-world game: travel the globe, catch elemental sea
creatures, sell them at auctions in shops you set up yourself, and absorb
elemental powers. Built with **Godot 4.8** (GDScript). See the Game Design
Document for the full vision; this repo follows its roadmap milestone by
milestone.

## Run

Open the folder in Godot 4.8 and press **F5**. (Project targets 4.8; tested headless on 4.8.)

| Keyboard / mouse | Gamepad | Action |
| --- | --- | --- |
| WASD / arrows | Left stick / D-pad | Walk |
| Space / E / left click | A | Hold to charge a cast, release to throw. Press inside the hook window on a bite. Hold to raise line tension while reeling |
| F | X | Interact (build / open the shop, board the boat) |
| Tab / I | Y | Open the tank (catch list + essence) |
| B | Left-stick click | Cycle the equipped bait |
| C | RB | Fish collection book (variants, aquarium pages) |
| T | LB | Attunement menu: spend essence on powers, pick active elements and the rod element |
| K | Start | Skills (level up, five trees, respec) |
| J | Right-stick click | Journal: story, Captain Marlow's contests, side quests, New Game Plus |
| M | Back | World map: discovered regions, shops, events and what each region needs |
| 4 / 5 | - | Quick Gavel (Lightning power) / Phantom Bid (Void power) during an auction |
| 1 / 2 / 3 | - | Hype during an auction: Describe, Show off, Dramatize |
| Esc | B | Pause menu (save, tips, Options, Help, new game, quit); closes any open menu |
| H | - | Hide the tutorial tips |
| F9 | - | Debug builds only: +20000 gold and +100 essence of each tree element |
| F10 | - | Debug builds only: switch between sprites and the old placeholder art |

Touch screens show an on-screen stick and a CAST button automatically. Every
action except the menus' number keys can be rebound in **Esc > Options**.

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
and Collector-heavy crowd) and JSON save/load with autosave. Gear is bought on
the **market boat**. Each region has its own "FOR SALE" shop plot (Shop 2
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

### Addendum 1 and Addendum 2 (done)

Both design addenda are implemented, in order. Highlights:

- **Addendum 1:** two currencies (Fish Coins and Gems), a real-time clock with
  dawn/day/dusk/night periods, six rod ranks with families and attunement slots,
  eight fish variants and collection pages, 54 fishing spots with eight debuffs
  and counter-gear, shops with tank levels, slots and building upgrades (up to
  four per region), hired auctioneers that work while you are away, and a
  character creator with origins.
- **Bait and lures:** 14 baits (worm to Titan lure, element baits, rare and
  golden), cargo slots, `B` to cycle.
- **Boats:** rowboat, skiff, sloop and galleon with fuel, cargo and fish slots,
  four upgrade tracks, six sea events with choices, tow fee when you run dry.
- **Markets:** per-region, per-species demand and price history with a flood
  penalty, shipping fish, four auction formats (open, sealed, falling price,
  reserve only).
- **Fish care:** four tank types, stress, feeding, aquarium book rewards.
- **Progression:** level 50, 15 skills in five trees, regional reputation (five
  ranks per region).
- **Crafting:** seven materials, 25 recipes, experiment mode, timed jobs.
- **Seasons and weather:** a 28-day year, hourly deterministic weather and a
  six-hour forecast, one event per season.
- **Story and quests:** six chapters (one per region), five Captain Marlow
  contests, nine generated side quests per region (fetch, delivery, tournament),
  New Game Plus with tougher fish.
- **First hour, controls, accessibility:** an 11-step tutorial that follows the
  first-hour table, first-use tips (reviewable in Help), gamepad and touch,
  key remapping, colorblind shapes, mini-game zone slider, large tension bar,
  no-flash mode, text size, and Relaxed / Standard / Hard difficulty.
- **Audio:** per-region day and night music, a distinct bite sound per element,
  a rising tension tone while reeling, a boss stinger per region, an auction
  crowd murmur and snoring for a sleeping auctioneer, and separate Music,
  Effects and Ambience sliders. All of it is synthesized placeholder audio.

## Layout

```
data/fish/*.tres        one FishData resource per fish; drop in a file to add a fish
data/regions/*.tres     RegionData resources
scripts/core/           Element, Rarity, FishData, RegionData, CatchRecord
scripts/autoload/       GameState, FishDatabase, SpotDatabase, Inventory, Market, Progress, Crafting, Seasons, Quests,
                        Settings, BidderDatabase, TimeManager, Auctioneers, WorldState, Audio, SaveSystem (autoloads)
scripts/fishing/        FishingController (the mini-game state machine)
scripts/player/         Player (CharacterBody2D)
scripts/world/          IslandMap (generated placeholder tileset + layout)
scripts/ui/             HUD, reel/power meters, fish icon
scripts/auction/        AuctionManager (pure logic), AuctionBidder, AuctionSale
data/bidders/*.tres     BidderData resources (add a bidder type by adding a file)
scripts/world/          shop.gd (plot/building), boat.gd, island_map.gd
scripts/autoload/save_system.gd   JSON save/load (user://save.json)
data/rods, data/boats   RodData / BoatData; add a tier by adding a file
tests/                  smoke, auction, progression, elements, world, polish, addendum1, addendum2, ui, balance_sim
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
godot --headless res://tests/addendum1_test.tscn               # Addendum 1: currencies, rods, variants, spots, shops, auctioneers
godot --headless res://tests/addendum2_test.tscn               # Addendum 2: bait, boats, markets, care, skills, crafting, seasons, quests, options
godot --headless res://tests/art_test.tscn                     # sprite loader and manifest rules
godot --headless --fixed-fps 60 res://tests/boat_test.tscn    # boarding, rowing, fishing from the boat
godot --headless res://tests/balance_sim.tscn                 # economy report (gold per hour), not pass/fail
godot --headless --fixed-fps 60 res://tests/ui_test.tscn      # shop menu, auction UI, sailing
```
`polish_test` also covers the new audio cues. `ui_test` saves screenshots when `UI_TEST_SHOTS=<dir>` is set and a display is available
(e.g. `xvfb-run -a godot --rendering-driver opengl3 ...`).

## Player sprite

The player is a SpriteCook character (idle and walk; asset ids are in the
manifest). It has one look for now: the character creator's skin, hair, outfit
and hat choices show again with F10 (old art) until the layered sprites are made
in Phase 5. Casting and reeling are animated facing down, left and
right (facing up keeps the standing pose); the rod follows the hands
(`FishingController.pose()`).

## Island art

All six regions use SpriteCook ground and props: `scripts/world/ground_art.gd`
draws the animated water, the sand shoreline and grass (15-piece dual-grid
tilesets) and the dock over the map, and `scripts/world/prop.gd` places palms,
a hut, rocks and other decorations. Coral Isles and Ember Coast have hand-placed
lists in `IslandMap`; the other four share `SHARED_DECOR` with their own sprites
(`ROLES`). Walking and water depth still come from the map's own tiles. The
other docks are the Coral planks recoloured.

## Shops, people and icons

Built shops use SpriteCook buildings that grow with their upgrades (levels 0-1,
2-3 and 4-5). Hired auctioneers stand beside their shop and show in the hire
menu, the five bidder types appear in auctions under an auction stage, Captain
Marlow has a portrait in his challenges, and the element and currency icons are
in the HUD. These are still images; idle, bid and win animations are not made
yet. Tanks, furniture and auction buttons are still placeholders.

## Fish, rods and bait

Every species has a portrait (`fish_<id>_portrait`), shown in the catch popup,
catch list, collection and auction fish list; variants recolour it. The equipped
rod, the bobber and the bite hook are drawn while fishing, and rods and baits
have icons in the shop. The swimming wave is drawn in code (`FxAnim`).

## Boating

Walk to your boat at the end of the dock and press **F** to board. Row with the
movement keys and cast with Space as on land; the boat holds still while you
fish. **F** beside land or the dock steps you off and leaves the boat there;
**F** on open water opens the travel menu to sail to another region. A faster
boat rows faster. Saving while aboard brings you back to the dock.

## Walking into buildings

Press **F** at your shop or at the storehouse to walk in. Each section has its
own station in the room; walk up and press **F**. Leave by walking out of the
door. The camera zooms in 1.5x inside. Rooms are lamp-lit: no night tint or weather inside, and no casting.

- **Your shop:** auction stage, fish tank, market board, workbench,
  auctioneer's desk and builder's table (tank and building upgrades).
- **Storehouse:** rods and tackle rack, fish board, vault chest, fish tank.
- **Market boat:** moored beside every dock. Step aboard from the dock, or row
  up to it. Its stalls sell rods, bait, spot gear and materials, and boats and
  boat upgrades. You no longer need a shop of your own to buy these.

The code is in `scripts/world/interior.gd` and `market_boat.gd`.

## Your angler

New games start on the character screen. There is one drawn character;
`SpriteLook` recolours its skin, hair, outfit and hat, paints the other hat
shapes and the ten hair styles over the head, and narrows or widens it for the
slim and sturdy builds. Long hair, braids and buns are small at this size. All menus use the pixel theme in `PixelSkin`; all text uses
Pixelify Sans (SIL Open Font License, `assets/fonts/OFL.txt`) with its "2" and
"5" redrawn for small sizes (`tools/art/fix_font_digits.py`).

## Storehouse

Press **F** at the chest beside each island's central landmark. All islands open
the same store: a board of every species (with how many you have landed), a
12-slot fish tank that ages fish like a basic shop tank, your rods and bait,
and a tally of coins, gems, essence and materials.

## Wildlife and water effects

Each island has fish (that region's species) and sea animals in the water, small
and medium animals on land, and birds, bats and insects overhead; some only come
out at night. Fish swim just under the surface and now and then leap out with a
splash. All of these are decoration: you can't catch or collide with them. The
rosters are in `scripts/world/wildlife.gd`.

## Sea and storms

The sea rolls with the weather: gentle in clear weather, choppy with rain rings
in rain, and in a thunderstorm high swells, whitecaps, spray on the shore, driving
rain, forked lightning and thunder. Boats, the market, the bobber and sea animals
ride the waves. "No full-screen flashes" in Options also turns lightning off.
A storm also matters: boats row slower and drift with the wind (small boats most),
and while reeling the safe zone is 4% smaller and waves
tug the line after a "WAVE!" warning.

In debug builds F8 steps through storm, clear and rain so you don't have to wait.

## Townsfolk, island auctions and theft

- Every island has strollers, people fishing from the shore and from rowboats,
  and an open-air **auction**. Walk up and press F: bid on the day's four fish, or
  sell one of yours (the house keeps 15%).
- **Stealing:** press F beside an islander (or row up to a boat fisher). Odds are
  55%, or 85% while they are busy with a fish. Once per person per day. If you are
  caught you pay a fine, lose reputation and are barred from that island's
  auction until tomorrow.
- **Thieves:** every few minutes one may creep up on you. Press F near them to
  chase them off, or run them down after they grab a fish or coins. They leave
  tanks and the storehouse alone, and never come while you fish, row or are indoors.

## Weights, travel powers and migrations

Every catch has a weight, shown when you land it. The weight tournament counts
kilograms.

- **Ice Path** (Ice power): press R to freeze the water under you and walk on it
  for 10 seconds, then rest 30. If it melts under you, you return to the shore.
- **Lava Step** (Fire power): crosses the lava ring on the Ember Coast to a cache
  of coins and Fire essence that refills daily.
- **Migrations:** while there are islands left to find, a school of fish
  sometimes passes offshore. Row or walk the ice into it to discover one.

## Pacing

`tests/balance_sim.tscn` estimates coins per hour for each rod and island. It
targets about 500 in the first hour and the Elemental Rod after roughly ten
hours. Common and Uncommon auction rounds last 6 seconds, Rare and up 10.
These are simulated, so treat them as a starting point for playtesting.

## Camps, food, sleep and islanders

Each island has two camps (`camp.gd`): sleep till 07:00, rest two hours, or eat a
carried fish raw, fried (wider reel zone) or roasted (faster walking and rowing).
Energy falls 3 a game hour; under 20 you are tired (not on Relaxed). Walk up to an
islander and press **F** to chat, ask for tips, give a fish (friends give coins
back) or pick their pocket. They sleep at night and stop to snack by day. Hold
**Shift** to run. The numbers live in `needs.gd` and `chatter.gd`.

## Exploring, building and lodging

Inland there are footpaths, two ponds to fish, groves, herds, three ruins with a
one-time chest each, and things to gather that grow back daily (driftwood,
shells, berries, bottles). Each island has an inn (25 coins a night, the best
rest), three plots where islanders build over the first week, and two plots of
yours. A house (600 coins, 4 driftwood, 2 days) gives a free bed; a lodge (1,500,
8 driftwood, 3 days) takes up to four paying guests a night. Set the price, stock
the pantry with fish to draw more guests, and collect the till. The numbers are
in `housing.gd`.

## One sea

Row past the edge of an island's waters and keep going: the next island loads
when you pass halfway, with no menu or fade (`sea_chart.gd`). Locked islands turn
you back with the reason, so a rowboat stays around Coral Isles until you buy the
Skiff. Wrecks and crates drift offshore each day. The boat menu is still there as
quick travel, which costs fuel.

Houses, lodges and the inn are rooms you walk into (`interior.gd`). Guests walk
the footpath up from the dock from 17:00 and leave from 06:30 (`guest.gd`).

## Radar and world map

The radar (a round glass, top right; **N** for large or off) shows what is around you and every swimming
fish as a dot in its rarity colour; hollow dots are beyond your rod. Casting next
to a fish makes that species three times likelier to bite. The world map (**M**)
is a pixel sea chart (`world_map_menu.gd`), and grass and sand carry small
details drawn in `ground_art.gd`.

## Title screen and Windows build

The game opens on a title screen (Continue, New game, Options, Credits, Quit). The pause
menu has **Main menu** to return to it.

To build for Windows: in Godot, open **Project → Export**, install the export
templates if asked, pick **Windows Desktop** and **Export Project** (turn off
"Export With Debug"). Or from a terminal, with the templates installed:

```bash
godot --headless --export-release "Windows Desktop" export/ElementalAngler.exe
```

The credits screen (`credits_menu.gd`) holds the engine and font licences; set
`AUTHOR` there to change the name. The icon is `icon.png`, built from the game's art
by `tools/art/make_icon.py`.

The result is one exe with everything inside; `export/` is not committed. It is
unsigned, so Windows may warn before running it.

## Sprite pipeline

Real sprites arrive one asset at a time (see `docs/SPRITES.md`). Until a sprite
exists the game keeps drawing its code-drawn placeholder.

- `assets/art/<characters|tilesets|fish|boats|buildings|items|ui|effects|frames>/` holds the PNGs.
  Names are lowercase snake_case with the category first (`fish_magma_pike_portrait.png`,
  `icon_element_fire.png`). Animations are one horizontal strip, frames left to right.
- `assets/art/manifest.json` lists every sprite: `name`, `path` (relative to `assets/art/`),
  `id` (the SpriteCook asset id, so it can be edited later), `size` (one frame, in pixels),
  `frames` and `phase`.
- The `Art` autoload reads the manifest. Drawing code asks `Art.texture("icon_element_fire")`
  or `Art.frame("player_default_walk", i)` and draws its old placeholder when that returns `null`.
- **F10** (debug builds) flips `Settings.placeholder_art` so you can compare old and new art.
  It defaults to *sprites*.
- Import defaults (project settings): lossless, no mipmaps, nearest filter, fixed alpha border.
- `Art.validate()` checks names, categories, folders, the 8 px grid and that each image is
  exactly `frames x size` wide; `tests/art_test.tscn` runs it on the real manifest.

### Blender sprites

Hard-surface art (boats first) is modelled and rendered by scripts in `tools/art/`,
which cost no SpriteCook credits. They need a Python with the `bpy` and `pillow`
packages (`pip install bpy pillow`; `bpy` requires a matching Python version):

```bash
python tools/art/boats.py
```

`tools/art/pixelize.py` holds the shared 32-colour palette and navy outline. The
palette is a first proposal. In the manifest these sprites use `blender:<script>`
as their `id`. All four boats are wired in where the boat is moored.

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
- Not done: a second dual-element fish below Mythic, in-game rumors about the Prism Tide, real-sprite art.

### Addendum assumptions and deviations
- **Skipped on purpose:** the multiplayer guilds, Titan and wars that Addendum 1 marks as a later phase. A Titan lure exists as an item only.
- **Wins over the main GDD:** where an addendum contradicts the main document, the addendum is followed (Addendum 2 over Addendum 1). Examples: Fish Coins replace "gold" in the UI, the starting boat is a rowboat, and rods are ranked Driftwood to Prism.
- **Earth tree:** the Earth element has a skill/attunement tree here so all seven elements are playable; the addenda only list some of them.
- **Weight contests:** fish have no weights, so tournament "haul" contests count fish landed instead.
- **Recipes** and quest definitions live in code (`crafting.gd`, `quests.gd`) rather than one `.tres` per item. Content that designers will tune a lot (fish, baits, boats, rods, sea events, bidders, spots) is `.tres`.
- **Weather** is a deterministic hourly Markov chain re-anchored every 6 hours, so the forecast is always right for the next six hours and a save reproduces the same weather.
- **Captain Marlow** only appears after the first chapter, one contest per region. Losing costs a day, never progress.
- **Difficulty:** Relaxed = zones x1.3 and slower progress decay; Hard = zones x0.8, +2% daily freshness loss, +15% prices, and it can never be lowered. The mini-game zone slider (0.7 to 1.4) stacks on top.
- **Text size** scales the prompts, notices and catch popup. The compact status lines at the top and the menus keep their size so they fit the 480x270 screen.
- **Touch:** with Godot's default mouse emulation, a tap also counts as a left click, so a tap away from the buttons can cast. The stick and CAST button are the intended way.
- **Audio** is all synthesized in code; every cue has a visual twin (bite flash, tension bar, auction log, "Zzz" at the auctioneer's desk).
- **Balance:** `balance_sim` was written for the first economy and has not been re-tuned for the addenda's prices, baits and markets. Treat the gold-per-hour numbers above as the original pass.

## Phones

The stick moves (push it all the way to run or row hard), **CAST** casts, hooks
and reels, **F** uses, **MAP** and **BAG** open the chart and your catches, **||**
pauses, **MORE** holds the rest, and the red **X** (or Android's back button)
closes a menu. Phones draw at 480x270 and scale up, to run smoothly.

## The Coral Isles chapter

Old Bram and Nerissa keep their own hours on Coral Isles; a **!** means they have
something new to say, and they show as white dots (gold when waiting) on the
radar. Chat once a day and give one fish a day to earn hearts. The Bell of Tides
needs offerings, a 600-coin charity auction and Bram's eight hearts. Nerissa can
be courted from six hearts and proposed to once the bell rings and you have a
house. The full plan for the other islands is in `docs/STORY_BIBLE.md`.
