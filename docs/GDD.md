# Elemental Angler: Game Design Document

Dec 17, 2026 · @Automation Engineer

## Vision and pillars

Elemental Angler is a top-down 2D pixel-art open-world game where you travel the globe catching elemental sea creatures and sell them at auctions in shops you set up yourself, while absorbing elemental powers of your own.

Four pillars guide every design decision:

- **Catch:** every fish is a small fight with its own element-based behavior.
- **Roam:** there is no home base; you sail between regions and plant shops wherever demand is highest.
- **Sell:** auctions are a game, not a menu. Bidders have budgets, tastes and moods.
- **Grow:** essence from catches unlocks elemental powers that change how you fish, travel and auction.

## Core gameplay loop

One full loop takes 10 to 15 minutes and always ends with a bigger payoff than the last.

1. **Travel** to a region by boat, following a rumor, a map fragment or a fish migration.
2. **Fish** with the cast, bite, hook and reel mini-game. Rarer fish fight harder.
3. **Store** the catch in tanks. Fish lose value each in-game day they are not kept in good tanks.
4. **Set up or visit a shop** in the region and list catches with a reserve price.
5. **Run the auction.** Bidders arrive, bid in rounds and the highest bid wins.
6. **Reinvest** the gold in rods, tanks, boats, new shops and unexplored regions.
7. **Absorb essence** from each catch to unlock elemental powers, which make step 1 to 5 easier or more profitable.

The long loop: each new region has stronger fish and richer bidders, which require better gear, which requires more gold.

## Element system

Seven elements: five form a rock-paper-scissors ring (Fire, Ice, Earth, Lightning, Water), and two specials (Toxic, Void) sit outside it. Matching your rod element against a fish’s element changes reel progress by 1.5x when strong and 0.6x when weak.

| Element | Beats | Loses to | Fish behavior when hooked |
| --- | --- | --- | --- |
| Fire | Ice | Water | Heat pulses spike line tension every 4 seconds |
| Ice | Earth | Fire | Freezes your reel for 1 second at random |
| Earth | Lightning | Ice | Very high stamina, slow, short runs |
| Lightning | Water | Earth | Erratic jolts, direction changes every 1 to 2 seconds |
| Water | Fire | Lightning | Long smooth runs, wide tension swings |
| Toxic | Water, Earth | Fire | Poison shrinks the safe tension zone over time |
| Void | None (ignores the ring) | None | Briefly reverses your reel controls |

Dual-element fish exist from Epic rarity up. They use both behaviors and sell for the highest prices. Void fish can only be hooked with a Void-attuned rod.

## Fishing mechanics

A catch has five phases and takes 20 to 90 seconds depending on rarity.

1. **Cast:** hold the button to fill a power meter; release to set distance. Deeper water holds rarer fish.
2. **Wait:** the bobber twitches. Each element has a different bite cue (fire sparks, ice crackle, electric flash).
3. **Hook:** press within a 0.6 second window after the bite. Common fish allow 0.8 seconds; Legendary fish allow 0.3.
4. **Reel:** keep a moving marker inside the safe zone of a tension bar. The fish pulls according to its element behavior. Too much tension snaps the line; too little lets the fish escape.
5. **Land:** when the progress bar fills, the fish goes into your tank and you get essence.

| Rarity | Drop weight | Reel time (seconds) | Hook window (seconds) |
| --- | --- | --- | --- |
| Common | 60% | 20 | 0.8 |
| Uncommon | 25% | 30 | 0.7 |
| Rare | 10% | 40 | 0.6 |
| Epic | 4% | 55 | 0.5 |
| Legendary | 0.9% | 75 | 0.3 |
| Mythic | 0.1% | 90 | 0.3 |

Weather, time of day and bait shift the weights: for example, storms raise Lightning fish odds by 2x. All numbers are starting values to tune in playtests.

## Fish roster

The starter roster has 16 fish across six regions, plus one Mythic. Prices are base gold values before bidder and freshness modifiers.

| Fish | Element | Rarity | Region | Base price (gold) |
| --- | --- | --- | --- | --- |
| Cinder Minnow | Fire | Common | Ember Coast | 20 |
| Magma Pike | Fire | Rare | Ember Coast | 240 |
| Emberjaw Eel | Fire | Epic | Ember Coast | 900 |
| Frostfin Cod | Ice | Common | Glacier Shelf | 25 |
| Rime Ray | Ice | Rare | Glacier Shelf | 280 |
| Glass Narwhal | Ice | Epic | Glacier Shelf | 1,100 |
| Voltfin Sardine | Lightning | Common | Storm Archipelago | 22 |
| Stormray | Lightning | Rare | Storm Archipelago | 280 |
| Skyfork Serpent | Lightning | Legendary | Storm Archipelago | 4,500 |
| Clay Mudskipper | Earth | Common | Mangrove Delta | 18 |
| Geode Crab | Earth | Rare | Mangrove Delta | 300 |
| Gloomscale Lionfish | Toxic | Uncommon | Mangrove Delta | 70 |
| Tidecaller Turtle | Water | Rare | Coral Isles | 260 |
| Pearl Octopus | Water | Epic | Coral Isles | 950 |
| Rift Jelly | Void | Epic | Midnight Trench | 1,500 |
| Abyssal Anglerwitch | Void | Legendary | Midnight Trench | 6,000 |

Mythic: the Prism Kraken (Fire and Ice, 25,000 gold) appears only after all six regions are discovered and a rare event triggers.

## Player elemental powers

Every landed fish drops essence of its element: 1 for Common up to 40 for Legendary. Spend essence in an attunement tree per element, with three tiers each. You can have two elements active at once; combining two unlocks a fusion power (for example Fire plus Water gives Steam Cast, which flash-cooks a fish into a bonus sellable form).

| Element | Fishing power | Travel power | Auction power |
| --- | --- | --- | --- |
| Fire | Searing Hook: +50% reel progress on Ice fish | Lava Step: cross lava flows | Heat of Bidding: first round bids rise 8% faster |
| Ice | Frost Line: tension spikes are 30% weaker | Ice Path: freeze water to walk on it for 10 seconds | Cold Read: reveals each bidder’s budget range |
| Earth | Anchor: fish cannot run more than half the reel distance | Stone Bridge: raise a bridge over gaps | Solid Reserve: unsold fish lose no value for one day |
| Lightning | Static Snap: hook window +0.3 seconds | Surge Dash: short fast-travel hop between shops | Quick Gavel: end an auction early at 90% of the top bid |
| Water | Tidepull: line breaks 25% less often | Current Rider: boat speed +30% | Smooth Talker: bidders stay for one extra round |
| Toxic | Venom Lure: drains fish stamina over time | Toxin Ward: cross poisonous marshes | Rumor Mill: cuts a rival auctioneer’s bids by 15% |
| Void | Rift Cast: fish in void rifts | Rift Step: teleport to any of your shops once a day | Phantom Bidder: place one fake bid per auction |

## Auction system

Each auction is a 60 to 90 second real-time event run from your shop’s stage. You list a fish, set an opening price and a reserve (the lowest price you will accept), then watch bidders compete in 10-second rounds.

1. **List:** pick a fish, set opening price and reserve.
2. **Gather:** bidders arrive based on shop reputation, region and time of day.
3. **Bid:** each round, every bidder whose personal valuation is above the current price may raise it.
4. **Hype:** spend a limited action (describe, show off, dramatize) to nudge valuations up before the final round.
5. **Close:** the highest bid at the end wins. If it is below the reserve, the fish goes unsold.

Each bidder’s valuation is calculated as:

```latex
V = P_{base} \times F \times T \times D \times M
```

where P\_base is the fish’s base price, F is freshness (1.0 at catch, minus 5% per in-game day outside a good tank), T is the bidder’s taste multiplier, D is regional demand (0.7 to 1.5, changing with events) and M is the bidder’s mood (0.9 to 1.1, random per auction).

| Bidder | Taste (T) | Budget | Behavior |
| --- | --- | --- | --- |
| Collector | 1.6x for elements matching their collection, 0.8x otherwise | High | Bids late and aggressively |
| Chef | 1.0x for edible fish, 0.4x for Toxic and Void | Medium | Wants volume, bids early |
| Aquarium owner | 1.3x for Rare and above | Medium | Pays extra for fish listed as live specimens |
| Alchemist | 1.4x for Toxic and Void | High | Only attends Epic and higher |
| Noble | 2.0x for Legendary, 0.5x otherwise | Very high | Rare visitor, impulse bids |
| Rival auctioneer | 1.0x | Medium | Undercuts your reserve and steals bidders for a round |

Shop upgrades (bigger stage, glass tanks, a crier NPC) raise the number of bidder slots from 3 to 8 and improve how long fish stay fresh.

## Economy numbers

Target pacing: a new player earns about 500 gold in the first hour, and reaches the Epic rod in 8 to 10 hours. The auction takes a 5% listing fee on the final sale price. All values are starting points for tuning.

| Item | Cost (gold) | Effect |
| --- | --- | --- |
| Wooden rod | 0 | Catches up to Common |
| Bamboo rod | 400 | Up to Uncommon |
| Steel rod | 2,500 | Up to Rare |
| Elemental rod | 12,000 | Up to Epic, element attunement slot |
| Relic rod | 60,000 | Up to Legendary |
| Skiff | 1,500 | Travel between nearby regions |
| Sloop | 8,000 | Ocean travel, 4 tank slots |
| Shop 1 | 300 | 3 bidder slots |
| Shop 2 | 800 | Second region unlocked for auctions |
| Shop 3 | 2,000 | Reputation bonus +10% |
| Shop 4 and beyond | Previous cost x 2.5 | +10% reputation each |

Travel between shops costs 5 to 40 gold of fuel and 0.5 to 3 in-game days. Rod, boat and shop upgrades are the main gold sinks, so the player always has a next purchase to save for.

## World regions and travel

The world map starts mostly in fog. You see only your starting dock and reveal new regions through rumors from NPCs, message-in-bottle maps and fish migration trails. Regions are open-roam: sail, land on islands, walk the coast and fish from any shoreline.

| Region | Theme | Main element | Unlock | Bidder taste |
| --- | --- | --- | --- | --- |
| Coral Isles | Tropical starter area | Water | Start | Chefs and aquarium owners |
| Ember Coast | Volcanic shores | Fire | Skiff | Collectors |
| Mangrove Delta | Swamp rivers | Earth, Toxic | Skiff | Alchemists |
| Storm Archipelago | Permanent thunderstorms | Lightning | Sloop | Nobles |
| Glacier Shelf | Polar ice sheets | Ice | Sloop and Frost Line power | Collectors |
| Midnight Trench | Deep ocean | Void | Relic rod and 3 regions discovered | Alchemists and nobles |

Each region has day and night cycles, weather and 2 to 3 events (a fish run, a festival, a rival auction) that change fish odds and bidder demand. Shops are placed on a dock or beach tile you choose; you can own one per region at first, two later.

## Godot technical plan

Use Godot 4.x with GDScript. Game content (fish, regions, bidders, rods) is stored as Resource files so you can add content without touching code.

| System | Type | Responsibility |
| --- | --- | --- |
| GameState | Autoload | Gold, day counter, discovered regions, owned shops |
| SaveSystem | Autoload | Writes and loads JSON saves |
| FishData | Resource | One fish: id, element, rarity, price, region, pull pattern |
| RegionData | Resource | Tileset, weather table, fish weights, bidder pool |
| Player | Scene (CharacterBody2D) | Movement, interaction, equipped elements |
| FishingController | Scene | Cast, bite, hook and reel mini-game |
| Inventory | Node | Tanks, freshness decay, essence |
| AuctionManager | Node | Runs rounds, computes bidder valuations, returns the sale |
| WorldMap | Scene | Regions, fog of war, boat travel |

Starting data classes:

```gdscript
class_name Element
enum Type { FIRE, ICE, EARTH, LIGHTNING, WATER, TOXIC, VOID }
```

```gdscript
class_name FishData extends Resource

@export var id: StringName
@export var display_name: String
@export var element: Element.Type
@export var rarity: int  # 0 = Common ... 5 = Mythic
@export var base_price: int
@export var region_ids: Array[StringName]
@export var stamina: float
@export var pull_pattern: StringName
@export var sprite: Texture2D
```

Communicate between systems with signals (for example `fish_caught(fish)`, `auction_finished(sale)`) so scenes stay decoupled.

## Art and sprite spec

Use 16x16 tiles and a limited palette (32 colors) with one dark outline color shared across all assets. Each region gets its own palette shift so it reads at a glance.

| Asset | Size (pixels) | Frames |
| --- | --- | --- |
| Player | 16x24 | 4-direction walk (4 frames each), cast, reel, idle |
| Fish sprites (catch popup and auction) | 32x32 | 1 portrait, 4-frame swim loop |
| NPC bidders | 16x24 | Idle, bid, win, lose |
| Terrain tilesets | 16x16 | 15-piece dual-grid per terrain (water, sand, grass, ice, lava rock, mud) |
| Boat | 32x32 | 4-direction, 2-frame bob |
| Shop building and stage | 48x48 | Per tier (3 tiers) |
| UI icons (elements, items) | 16x16 | 1 each |

Element colors keep the UI readable:

| Element | Main color |
| --- | --- |
| Fire | Orange red (#E8573A) |
| Ice | Pale cyan (#8FE3F0) |
| Earth | Warm brown (#8B6B3E) |
| Lightning | Yellow (#F5D93A) |
| Water | Blue (#3A78E8) |
| Toxic | Acid green (#7CCB3B) |
| Void | Deep purple (#5B2BA0) |

Generate in this order so every asset matches the first: player, one Coral Isles tileset, 5 starter fish, then UI icons and the shop.

## Roadmap

Build vertically: get one fun region working end to end before adding more content.

| Milestone | Scope | Done when |
| --- | --- | --- |
| 1. Walk and fish | Player movement, Coral Isles tiles, cast and reel mini-game, 3 fish | You can catch a fish and see it in a list |
| 2. Sell | Tanks, shop, auction with 3 bidder types, gold | A full catch-to-sale loop works and feels good |
| 3. Progress | Rods, boat, second region, save and load | You can play 1 hour and always have something to buy |
| 4. Elements | Element chart, essence, attunement tree for 3 elements | Rod and fish elements change the reel result |
| 5. World | All 6 regions, fog of war, shops in each, events | The full map can be explored and sold in |
| 6. Polish | Audio, juice, tutorial, balance pass, Mythic fish | A new player finishes the first region without help |

Start with milestone 1 in Godot, generating sprites with SpriteCook as each scene needs them.
