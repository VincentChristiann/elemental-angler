# Elemental Angler: Design Addendum 2 (New Systems)

Dec 17, 2026 · @Automation Engineer

## Scope

This addendum adds ten new systems to Elemental Angler: bait and lures, boats and sea events, player progression, story and quests, deeper auctions and markets, fish care, seasons and weather, crafting, the first hour and interface, and audio. It builds on the main design document and Addendum 1; where it conflicts with either on the same topic, this addendum wins.

Prices use Fish Coins and Gems as defined in Addendum 1. All numbers are starting values for tuning. Multiplayer is out of scope here and stays in Addendum 1.

## Bait and lures

Before each cast the player can attach one bait. Bait is consumed on use (one bait per fish, whether the fish is landed or not) and changes what bites. Players buy basic bait in shops and craft special lures (see Crafting).

| Bait | Cost (Fish Coins) | Effect |
| --- | --- | --- |
| Worm | 2 | None (default) |
| Shrimp | 10 | Common and Uncommon bite 20% more often |
| Glow bug | 25 | Cancels the dark water debuff and boosts Shadow variants |
| Element bait (one per element) | 60 | Fish of that element are 2x as likely to bite |
| Rare bait | 150 | Rare and above weights +30% |
| Golden bait | 12 Gems | Variant chance x3 for one cast |
| Titan lure | Event reward | Required to summon a Titan at its event spot |

Bait must match the rod rank to be effective: a bait stronger than the rod can handle only applies half its effect. Bait stacks up to 99 per type and is carried in the boat hold, which uses cargo space.

Lures are reusable bait made from crafting. A lure lasts 20 casts and gives a smaller, permanent version of a bait effect, which rewards players who invest in crafting.

## Boats and sea travel

The player sails between regions and fishing spots in an open sea. Boats are bought with Fish Coins and each has its own speed, fuel tank, cargo hold and fish tanks (the fish held on board, separate from shop tanks).

| Boat | Cost (Fish Coins) | Speed | Fuel range | Cargo slots | Fish tank slots | Reaches |
| --- | --- | --- | --- | --- | --- | --- |
| Rowboat | Start | Slow | Short | 5 | 5 | Coral Isles only |
| Skiff | 1,500 | Medium | Medium | 15 | 10 | Ember Coast, Mangrove Delta |
| Sloop | 8,000 | Fast | Long | 30 | 20 | Storm Archipelago, Glacier Shelf |
| Galleon | 40,000 | Fast | Very long | 60 | 40 | Midnight Trench |

Fuel is bought at docks and is the main travel cost (5 to 40 Fish Coins per trip, as in the main document). Running out of fuel strands the boat; the player must be towed for a fee. Boats can be upgraded for speed, hull strength, cargo and tank slots.

**Sea events:** while sailing, one random event may trigger per trip, with odds shaped by region and weather.

| Event | What happens | Reward or risk |
| --- | --- | --- |
| Storm | Waves slow the boat and rock the camera | Lose some fuel; Lightning fish nearby |
| Pirates | A fight or pay a toll | Pay 5% of your Fish Coins or defend with powers; loot on win |
| Drifting crate | A floating chest | Bait, crafting materials, rarely Gems |
| Fish run | A school passes the boat | Free bonus catch spot for 2 minutes |
| Fog bank | Navigation is hard | Chance to find a hidden spot |
| Rival ship | A rival auctioneer’s boat | Starts a rivalry quest (see Story) |

Sea events are always short (under 3 minutes) and can be skipped with a fee, so travel stays fun rather than a chore.

## Player progression

Progression has three tracks that grow at the same time: a fishing level with skills, elemental attunement (from the main document) and regional reputation.

**Fishing level.** The player earns fishing XP for every landed fish (more for rarer fish and for variants) and for selling at auction. Each level up gives 1 skill point. The level cap is 50 at launch.

| Skill tree | Example skills (3 tiers each) |
| --- | --- |
| Line control | Wider safe zone, slower tension spikes, line saves one snap per cast |
| Fish sense | Longer hook window, see the fish element before reeling, spot variants early |
| Haggling | Bidders raise faster, higher final prices, fewer lost sales |
| Showmanship | Stronger hype actions, bigger auction crowds |
| Seamanship | Faster boats, less fuel use, fewer bad sea events |

Skills are capped so no tree can be maxed before level 40, which forces choices, and a respec costs 2,000 Fish Coins.

**Regional reputation.** Each region tracks how well known the player is there, from Stranger to Legend (5 ranks). Reputation rises with sales and quests in that region and drops if the player’s auctions fail or reserves are too high.

| Rank | Effect in that region |
| --- | --- |
| Stranger | Standard prices and crowds |
| Known | Crowd +10% |
| Trusted | Crowd +20%, discounted shop upgrades |
| Famous | Crowd +30%, unlock rare local bidders |
| Legend | Crowd +40%, region-specific title and cosmetic |

Reputation is separate per region, so each new region starts at Stranger, which keeps the early game of each region challenging.

## Story and quests

The player is an unknown angler chasing a legend: the Prism Kraken, a Mythic creature said to hold every element. A rumor leads to the first region, and each region reveals a piece of the story and a clue to the next.

**Main story (6 chapters, one per region):**

| Chapter | Region | Story beat | Reward |
| --- | --- | --- | --- |
| 1 | Coral Isles | An old auctioneer gives you a broken rod and a rumor | First shop, boost to your starting element |
| 2 | Ember Coast | A fisher’s guild offers a map fragment | Skiff access, Fire essence crystal |
| 3 | Mangrove Delta | A healer needs rare Toxic fish for a cure | Reputation, Alchemist bidders |
| 4 | Storm Archipelago | A storm barrier blocks the way | Sloop upgrade, Lightning crystal |
| 5 | Glacier Shelf | Find the frozen ship of the first angler | Ice crystal, route to the Trench |
| 6 | Midnight Trench | The Kraken’s last clue | Prism Rod quest, final event |

**Rival auctioneer.** A rival named Captain Marlow (placeholder) runs shops in the same regions, undercuts your reserves and sometimes steals bidders. The rivalry has 5 encounters, each ending in a contest the player can win with a better auction or a faster catch; winning gives reputation and a unique bait, losing only costs a day. Every encounter can be skipped; skipping forfeits that encounter’s reward but never blocks the main story.

**Side quests** come in three kinds, 8 to 10 per region:

- **Fetch:** catch a named variant for an NPC.
- **Delivery:** bring fish to a shop in another region before it spoils.
- **Contest:** a fishing tournament scored on weight, variety or rarity.

Quests give Fish Coins, XP and reputation, and sometimes Gems (about 5 to 10 each), which adds to the slow Gem income defined in Addendum 1. The ending unlocks the Prism Rod and a new-game-plus mode with harder fish.

## Deeper auctions and markets

Addendum 1 defines the standard auction. This adds auction formats and a market that moves, so the player has real choices about how and where to sell.

| Format | How it works | Best for |
| --- | --- | --- |
| Open bidding (default) | Rising price in rounds | Most fish |
| Sealed bid | Bidders submit one hidden bid; highest wins | Rare fish with strong bidders (Collectors) |
| Falling price | Starts high, drops each round; first buyer wins | Selling fast or fish about to lose freshness |
| Reserve-only | Fixed price; one buyer takes it | Safe sales with Apprentice auctioneers |

**Market prices.** Each region and each species has a demand value from 0.7 to 1.5 (the D in the auction formula). Demand rises when a species has not been sold there recently and falls when the player floods the market. Selling more than 5 of the same species in one region within a day drops its demand by 5% per fish above that.

The player sees a market board in every shop with current demand, the last price paid and a 7-day price graph per species. Events move demand by up to 30% (festivals, shortages, a Noble’s visit).

A fish can also be shipped to another region’s shop to exploit higher demand there, at the cost of travel time and freshness. This makes the world map a real trading game, not just a set of fishing spots.

## Fish care and tanks

Fish in tanks are living creatures, not inventory. Care affects freshness (the F in the auction formula) and how much the fish sells for.

**Freshness.** Freshness starts at 100% at catch and drops 5% per in-game day in a basic tank, as set in the main document. Better tanks slow the loss, and feeding can restore a little.

| Tank upgrade | Freshness loss per day | Cost (Fish Coins) |
| --- | --- | --- |
| Basic tank | 5% | Included |
| Aerated tank | 3% | 1,000 |
| Temperature-controlled tank | 1.5% | 5,000 |
| Element tank (matches one element) | 0.5% for that element | 15,000 |

**Element mixing.** Fish of opposing elements in the same tank stress each other. A fish next to one that beats it in the element ring loses an extra 2% freshness per day. Toxic and Void fish ignore the ring but drain 1% freshness per day from every neighbor, so keep them in their own tanks.

**Feeding.** Fish can be fed with cheap food (2 Fish Coins per fish per day), which stops stress loss for that day and restores 2% freshness. Auctioneers feed fish automatically if the shop has food stored.

**Aquarium collection.** Landing and keeping a species for one day unlocks its entry in the aquarium book, with its variants, element and lore. Completing a region’s page gives a one-time reward (Gems, bait or a cosmetic) and a permanent +1% sale price for each completed species, as described under variants in Addendum 1.

## Seasons and weather

A year lasts 28 in-game days: 7 days per season, which is about 2.8 real hours, or about 11 real hours for the full year. Seasons change fish odds, bidder demand and events in every region, on top of the day and night cycle.

| Season | Fish boost | Auction effect | Event |
| --- | --- | --- | --- |
| Spring | Water and Earth fish +15%, more Uncommon | Chefs +10% | Spawning run (free fish run on one day) |
| Summer | Fire and Lightning fish +15%, more Rare | Collectors +10% | Summer festival (demand +20% on one day) |
| Autumn | Toxic fish +15%, bigger Giant variant chance | Alchemists +10% | Harvest market (extra bidder slots) |
| Winter | Ice fish +15%, Void fish +10% at night | Nobles visit more often | Frost fair (rare bait sold) |

Tropical regions (Coral Isles, Mangrove Delta) have weaker season swings; polar and storm regions have stronger ones.

**Weather** changes hourly within a season and is separate from debuffs:

| Weather | Effect |
| --- | --- |
| Clear | No change |
| Rain | Water fish +20%, visibility slightly lower |
| Storm | Lightning fish x2, casting is harder, boat speed -20% |
| Heatwave | Fire fish +20%, Ice fish -20%, freshness loss +1% per day |
| Snow | Ice fish +20%, reel speed -10% |
| Fog | Same as the fog debuff at that spot |

The weather forecast (shown on the dock board) is accurate for the next 6 hours, so players can plan trips.

## Crafting

Players collect materials from fishing, sea events, quests and breaking down unwanted fish, then craft at a workbench in any shop. Recipes are not handed out: the player discovers them by experimenting at the workbench (see below), and quests, NPCs and scrolls only give hints.

**Materials**

| Material | Source |
| --- | --- |
| Essence | Every landed fish (see main document); element-specific |
| Scales and shells | Break down a fish instead of selling it |
| Driftwood and rope | Sea events and shops |
| Pearls | Rare drop from Water fish and drifting crates |
| Void shards | Void fish and the Midnight Trench only |

**What can be crafted**

| Item | Needs | Result |
| --- | --- | --- |
| Essence crystal | 20 element essence, 1 pearl | Fills a rod element slot (Rank 4 and up) |
| Lure | 5 scales, 1 element essence | Reusable bait with a small version of a bait effect, 20 casts |
| Charm | 8 scales, 10 essence | Wearable item that cancels or halves one location debuff |
| Rod part | Shells, rope, essence | Upgrades one rod stat by 5% per part, up to 3 parts per rod |
| Tank module | Driftwood, rope, 1 pearl | Raises one tank’s capacity by 2 slots |

Breaking down a fish gives a little of each material but forfeits its sale, so players have to choose between selling fish for Fish Coins and keeping them for crafting. Rare fish give uncommon materials, and Epic or higher give crafting items found nowhere else.

Crafting takes real time for large items (up to 3 real minutes) so the workbench is not an instant-buy shortcut. Gems can speed a craft but cannot create materials.

**Discovering recipes.** The table above is the developer reference; in the game the player must find each recipe. The workbench has an experiment mode where the player drops 2 to 4 materials into slots and tries to craft.

- If the combination is a real recipe, it is crafted and saved to the recipe book.
- If it is not, the attempt fails and uses up half the materials, rounded up.
- Experiments never cost Fish Coins.

Material and element matching are the main clues: a Fire lure needs Fire essence, and a charm against a debuff uses materials from the region where that debuff is found. Quests, NPC rumors and found scrolls give hints, such as a partial ingredient list with one slot hidden, but never a full recipe. The recipe book lists discovered recipes and shows unknown ones as “???” with their category, so the player can see how many remain.

## First hour, controls and interface

**The first hour** teaches the game in a fixed order and never blocks the player for long. The goal is to land the first catch within 3 minutes and the first sale within 20.

| Minute | Player does | Taught |
| --- | --- | --- |
| 0 to 3 | Create character, walk the dock, first cast and catch | Movement, cast, hook, reel |
| 3 to 10 | Catch 5 fish with a Driftwood Rod, learn tanks | Tank use, freshness |
| 10 to 20 | Old auctioneer opens a stall; first auction | Auction rounds, reserve price |
| 20 to 35 | Buy bait and Bamboo Rod; first shop | Shops, upgrades |
| 35 to 50 | First elemental fish; absorb essence | Elements, essence |
| 50 to 60 | Hire Apprentice auctioneer, set sail to second spot | Hiring, boats, travel |

Tips appear as short pop-ups the first time a system is used and can be turned off or reviewed in a help menu.

**Controls**

| Platform | Move | Cast and reel | Menus |
| --- | --- | --- | --- |
| Keyboard and mouse | WASD | Hold and release Space or left click | Mouse and hotkeys |
| Gamepad | Left stick | Hold and release A | D-pad and face buttons |
| Touch | On-screen stick | Hold and release on-screen button | Tap |

**Interface.** The main HUD shows Fish Coins, Gems, the clock with the season, the equipped rod and bait, and fuel when on a boat. The fishing screen shows only the tension bar and progress bar so the mini-game stays clear. Shops use a market board, tank view and auction stage as three separate screens.

**Accessibility.** Options include colorblind-safe element icons (shapes as well as colors), adjustable mini-game difficulty, a larger tension bar, no-flash mode for lightning effects, remappable controls and scalable text.

**Difficulty modes:** Relaxed (wider safe zones, slower decay), Standard, and Hard (tight windows, faster freshness loss, higher prices). The mode can be changed at any time except for Hard, which cannot be lowered after choosing it.

## Audio

Music and sound reinforce the region and the state of play. Each region has one calm day track, one night variant of the same melody and one short stinger for Titan or boss-like fights.

| Region | Music mood | Key instruments |
| --- | --- | --- |
| Coral Isles | Warm and relaxed | Ukulele, steel drum, soft waves |
| Ember Coast | Rhythmic and fiery | Hand drums, brass |
| Mangrove Delta | Slow and murky | Bass, marimba, swamp ambience |
| Storm Archipelago | Tense and electric | Strings, synth pulses |
| Glacier Shelf | Quiet and spacious | Piano, bells, wind |
| Midnight Trench | Low and eerie | Drones, deep choir |

**Sound cues the player must hear:**

- A distinct bite sound per element (spark crackle, ice crack, electric zap, bubble pop, earth thud, toxic hiss, void hum), so the player can tell what is on the line without looking.
- A rising tension tone while reeling, which warns of line snap.
- Auction sounds: gavel, bidder murmur that grows with the crowd, a rising chime for each higher bid.
- Sleeping auctioneer: a soft snoring loop in the shop.

Volume sliders cover music, effects and ambience separately. All sound cues are paired with a visual cue for accessibility.

## Godot and data impact

These systems fit the Resource-based approach in the main document and Addendum 1. New and changed pieces:

| Piece | Type | Change |
| --- | --- | --- |
| BaitData | New Resource | Cost, effect, rod rank requirement, stack size |
| BoatData | New Resource | Speed, fuel, cargo and tank slots, reachable regions |
| SeaEventData | New Resource | Trigger odds, event scene, reward and risk |
| SkillData | New Resource | Skill tree, tier, effect, point cost |
| QuestData | New Resource | Type, objectives, rewards, prerequisites |
| AuctionFormat | New Resource | Format rules and bidder behavior |
| MarketState | New Autoload | Per-region, per-species demand and price history |
| RecipeData | New Resource | Inputs, outputs, craft time, hint text; discovered state is stored in the save |
| SeasonData | New Resource | Fish and demand modifiers, events |
| WeatherManager | New Autoload | Hourly weather, 6-hour forecast |
| TankData | Changed | Freshness loss, element stress, feeding |
| Player stats | Changed | Fishing level, skill points, reputation per region |

**Build order suggestion:** TimeManager and SpotData first (Addendum 1), then bait, boats, market, fish care, progression, crafting, seasons and weather, quests, and last audio and polish.

**Decided**

- Hard difficulty is locked once chosen.
- Crafting recipes are discovered by experimenting at the workbench.
- Rival encounters can be skipped.
