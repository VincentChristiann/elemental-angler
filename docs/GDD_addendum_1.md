# Elemental Angler: Design Addendum 1

Dec 17, 2026 · @Automation Engineer

## Scope

This addendum extends the main Elemental Angler design document with six systems: character creation, fish variants, 50+ locations with debuffs, time-of-day effects, rod ranks and hired auctioneers. Where it conflicts with the main document on the same topic, this addendum wins; everything else in the main document still applies.

| Topic | Main document | This addendum |
| --- | --- | --- |
| Fish | 16 starter fish | Many more fish, each with variants inside every rarity |
| Locations | 6 regions | 50+ fishing spots grouped under the regions |
| Rods | Tier table | Ranks with stats, starting at the lowest rank |
| Auctions | Player runs every auction | Player can hire others to run them |
| Player | Fixed character | Created by the player |
| Time | Weather and day cycles | 24-hour cycle with boosts for fish and player |

## Character creation

The player creates a character at the start, choosing a look, a name, an origin and a starting element. The look is cosmetic; the origin and element give a small, permanent bonus that shapes the first hours without locking the build.

**Appearance:** body type (3), skin tone (8), hair style (10) and color (12), outfit (6) and hat (6). Sprites are built from layers, so each part is drawn once and combined in Godot, which keeps the art workload small.

| Origin | Starting bonus | Story hook |
| --- | --- | --- |
| Dockhand | Line tension is 10% more forgiving | Grew up repairing nets in a port town |
| Merchant’s heir | Start with +100 gold, bidders stay 1 extra round at your first shop | Left the family business to fish |
| Island diver | +0.1 second hook window | Dived for pearls as a child |
| Storm chaser | Lightning and Water fish bite 10% more often | Follows weather fronts |
| Scholar | Fish details show their element weakness on first catch | Studies sea creatures |

**Starting element:** pick one of Fire, Ice, Earth, Lightning or Water. It starts at attunement tier 1 for free. Toxic and Void are not available at the start.

The player starts with the lowest-rank rod, a dock to fish from in the Coral Isles and no shop.

## Fish variants

Every rarity category holds many species, and every species can roll a variant. Species are the base content; variants multiply it without needing new art for each one, because most variants are palette swaps and size scaling done in a shader.

**Species targets per rarity** (fish, crustaceans, mollusks, rays, turtles, jellies and small mammals all count):

| Rarity | Species at full release | Typical regions |
| --- | --- | --- |
| Common | 24 | Everywhere |
| Uncommon | 18 | Most spots |
| Rare | 14 | Mid-game regions |
| Epic | 10 | Hard spots and events |
| Legendary | 6 | One per major region |
| Mythic | 3 | Late game |

**Variant rolls**, applied after a species is hooked and independent of rarity:

| Variant | Chance | Price multiplier | Effect |
| --- | --- | --- | --- |
| Runt | 8% | 0.6x | Easier to reel |
| Standard | 70% | 1.0x | None |
| Giant | 12% | 1.8x | Longer reel, bigger sprite |
| Albino | 4% | 2.5x | Collectors pay a premium |
| Golden | 3% | 3.5x | Always sells above reserve to Nobles |
| Shadow | 2% | 4x | Only at night |
| Prismatic | 0.9% | 8x | Carries a second element |
| Primal | 0.1% | 15x | Drops 5x essence |

Chances shift with rod rank, bait and time of day. Selling every variant of a species fills a collection page that gives a permanent small reward (for example +1% sale price for that species).

## Fishing locations and debuffs

The six regions hold 54 fishing spots at full release. A spot is a specific place (a reef, a lagoon, a glacier crack, a trench edge) with its own fish table, water depth and ambient conditions.

| Region | Spots |
| --- | --- |
| Coral Isles | 10 |
| Ember Coast | 9 |
| Mangrove Delta | 9 |
| Storm Archipelago | 9 |
| Glacier Shelf | 9 |
| Midnight Trench | 8 |

**Debuff rule:** about 40% of spots carry one environmental debuff. A debuff hurts the player and at the same time buffs the fish that live there, so harder spots are riskier but have better odds of Rare and above (+50% weight). Spots without a debuff are safe and suit beginners. A debuff can be cleared by the right gear or an elemental power.

| Debuff | Effect on the player | Matching buff for fish | Counter |
| --- | --- | --- | --- |
| Scorching heat | Reel marker drifts upward | Fire fish +15% stamina | Ice power, cooling charm |
| Frostbite | Reel speed -20% | Ice fish +15% stamina | Fire power, warm coat |
| Thick fog | Bite cue is hidden | All fish bite 10% less often but are rarer | Lantern |
| Heavy current | Cast distance -30% | Water fish run 20% farther | Heavy sinker, Water power |
| Toxic air | Safe zone shrinks 15% | Toxic fish poison twice as fast | Mask, Toxin Ward |
| Static field | Random line jolts every 8 seconds | Lightning fish jolt more often | Earth power, grounding charm |
| Dark water | Hook window -0.1 second | Shadow variant chance x3 | Glow lure |
| Void pull | Controls reverse more often | Void fish +20% stamina | Void power |

**Example spots:**

| Spot | Region | Debuff | Notes |
| --- | --- | --- | --- |
| Shell Beach | Coral Isles | None | Tutorial spot |
| Pearl Lagoon | Coral Isles | None | Water fish, Aquarium owner demand |
| Kelp Drop-off | Coral Isles | Heavy current | Rare turtles |
| Lava Vent Shelf | Ember Coast | Scorching heat | Emberjaw Eel |
| Ashfall Cove | Ember Coast | None | Fire commons |
| Rootwater Maze | Mangrove Delta | Toxic air | Gloomscale Lionfish |
| Clay Flats | Mangrove Delta | None | Earth commons |
| Eye of the Storm | Storm Archipelago | Static field | Skyfork Serpent |
| Thunder Reef | Storm Archipelago | Heavy current | Stormray |
| Crevasse Hole | Glacier Shelf | Frostbite | Glass Narwhal |
| Aurora Bay | Glacier Shelf | Thick fog | Night boosts |
| Rift Edge | Midnight Trench | Void pull | Rift Jelly, Abyssal Anglerwitch |

## Time of day

The player can fish at any hour. One real minute equals one in-game hour, so a full day lasts 24 real minutes. Each period gives a boost to some fish and to the player, so timing matters without blocking anything.

| Period | Hours | Fish boost | Player boost |
| --- | --- | --- | --- |
| Dawn | 05:00 to 08:00 | Uncommon and above bite 15% more often | Hook window +0.1 second |
| Day | 08:00 to 17:00 | Common fish +20%, Fire fish +10% | Best visibility, fog and dark water debuffs halved |
| Dusk | 17:00 to 20:00 | Rare weights +20%, Lightning fish +15% | Auction crowds +15% |
| Night | 20:00 to 05:00 | Toxic and Void fish +25%, Shadow variants can appear | Essence gain +10% |
| Midnight | 00:00 to 01:00 | Legendary weights x2, void rifts open | Hook window +0.2 second on Legendary fish |

Boosts stack with weather and location effects, with a cap of +100% on any single fish weight. Auction bidders also have schedules: Chefs visit at dawn and day, Collectors at dusk, Alchemists at night. A player can sleep on the boat or at a shop to skip to the next period.

## Rod ranks

The player starts with the lowest-rank rod and buys better ones as gold allows. A rod’s rank sets the highest rarity it can land: hooking a fish above your rank makes the line snap almost at once. Line strength, reel speed and luck are shown as percentages of the Rank 1 value.

| Rank | Rod | Cost (gold) | Max rarity | Line strength | Reel speed | Luck | Element slots |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Driftwood Rod (start) | 0 | Common | 100% | 100% | 0% | 0 |
| 2 | Bamboo Rod | 400 | Uncommon | 120% | 105% | +2% | 0 |
| 3 | Steel Rod | 2,500 | Rare | 150% | 110% | +5% | 0 |
| 4 | Elemental Rod | 12,000 | Epic | 190% | 120% | +10% | 1 |
| 5 | Relic Rod | 60,000 | Legendary | 240% | 130% | +15% | 2 |
| 6 | Prism Rod (quest reward) | Not sold | Mythic | 300% | 140% | +25% | 2 |

Luck raises the weight of Rare and above, and the chance of a non-Standard variant. An element slot holds an essence crystal that makes the rod count as that element in the element ring.

**Rod families:** from Rank 2 each rank is sold in three styles, so players can buy to suit their play.

| Family | Line strength | Reel speed | Best for |
| --- | --- | --- | --- |
| Balanced | As listed | As listed | Learning and general use |
| Heavy | +20% | -10% | Big, slow fish (Earth, Giant variants) |
| Light | -15% | +20% | Fast, erratic fish (Lightning, Water) |

Each spot lists a recommended rank. Fishing below it is allowed but the debuff is stronger. Rods can also be kept in a rack at your shop and swapped on the boat.

## Hired auctioneers

Once you own a shop, you can hire an auctioneer to run its auctions while you are away fishing in another region. This is what lets the player operate a global network of shops.

You leave a listing instruction (which fish, opening price, reserve). The auctioneer runs it in the background and you collect the gold, minus their cut, the next time you visit or by mail. An unattended shop can only sell fish stored in its own tanks.

| Skill level | Hire cost (gold) | Wage cut | Sale result vs. your own auction | Notes |
| --- | --- | --- | --- | --- |
| Apprentice | 200 | 15% | 80% of the price you would get | Sells only Common and Uncommon |
| Journeyman | 1,500 | 12% | 95% | Sells up to Rare |
| Master | 8,000 | 10% | 105% | Sells up to Epic, handles bidder moods well |
| Legend | 40,000 | 8% | 120% | Sells everything, attracts Nobles |

Auctioneers have a specialty that matches a bidder type (Collector, Chef, Alchemist and so on) and earn +10% from that bidder. They gain experience each sale and level up, and they can leave for a rival shop if their wage cut is too low or the shop’s reputation is poor.

The player can still run any auction personally to earn a better price on a valuable fish. A hired Master or Legend simply saves time.

## Godot and data impact

These systems fit the Resource-based design in the main document. New and changed pieces:

| Piece | Type | Change |
| --- | --- | --- |
| SpotData | New Resource | Region, depth, debuff id, recommended rank, fish weights, boost tables |
| DebuffData | New Resource | Player effect, fish buff, counters |
| VariantData | New Resource | Chance, price multiplier, shader palette, size scale |
| RodData | New Resource | Rank, family, stats, element slots, cost |
| AuctioneerData | New Resource | Skill, wage cut, specialty, level |
| CharacterProfile | New Resource | Look layers, origin, starting element |
| TimeManager | New Autoload | Clock (1 real minute = 1 hour), emits `period_changed(period)` |
| FishData | Changed | Add `variants_allowed` and per-spot weights |
| AuctionManager | Changed | Support unattended runs with an auctioneer |

Build order: add TimeManager and SpotData first, then RodData, variants, character creation and hired auctioneers.

## Currencies

The game has two currencies. Fish Coins replace the “gold” used in the main document; every price there is now in Fish Coins.

| Currency | How to earn | What to spend it on |
| --- | --- | --- |
| Fish Coins | Selling fish at auction | Rods, boats, shops, tank upgrades, bait, auctioneer wages |
| Gems | Slowly through play (first catches, collection pages, achievements, events); never sold for real money | Extra shop slots, extra tank space, cosmetics, convenience items |

Gems buy convenience and extras, never the best gear directly. Top rods, Legendary-capable gear and powers must be earned with Fish Coins and essence, so players who do not spend gems are not locked out and the game stays fair.

**Pacing:** Gems are earned slowly on purpose, at about 5 per hour of normal play. At that rate a 3rd shop (150 Gems) takes about 30 hours and a 4th shop (300 Gems) about 60 hours. If playtesting shows players progressing faster than planned, make the game harder instead of making Gems scarcer: tighter hook windows, lower fish drop weights, higher prices and stronger location debuffs.

## Shops and tank limits

A player can own 2 shops per region using Fish Coins. A third or fourth shop in the same region costs Gems. This replaces the one-per-region idea in the main document; the earlier Fish Coin price ladder applies to the first two shops in each region.

| Shop slot in a region | Cost |
| --- | --- |
| 1st shop | Fish Coins (see main document) |
| 2nd shop | Fish Coins, 1.5x the first |
| 3rd shop | 150 Gems |
| 4th shop | 300 Gems |

Every shop has limited tank space. Large fish take more room, so a full tank forces the player to sell or upgrade.

| Tank level | Slots | Cost |
| --- | --- | --- |
| 1 (start) | 10 | Included |
| 2 | 20 | 1,500 Fish Coins |
| 3 | 35 | 8,000 Fish Coins |
| 4 | 50 | 30,000 Fish Coins or 120 Gems |

Slot size: Common to Uncommon 1 slot, Rare 2 slots, Epic 3 slots, Legendary and above 5 slots. Only Giant and Primal variants take one extra slot. Gems can also buy extra slots on top of level 4, up to 10.

**Upgrading buildings and containers:** every shop building, tank, boat hold and storage crate has upgrade levels, each paid for with Fish Coins and each raising how much it can hold. A shop building upgrade adds tank slots, bidder slots and vault space. Upgrades get steeply more expensive, so the player has to choose between expanding storage and buying better gear.

## Auctioneer working and sleeping

A hired auctioneer keeps working on their own whenever the shop has fish in stock, whether or not the player is in that region. They have two states:

- **Working:** the shop has fish in its tanks. They list, run auctions back to back and pay out sales.
- **Sleeping:** the tanks are empty. The shop shows a sleeping auctioneer, no wage is earned and no auctions run. They wake as soon as the player delivers new fish.

Wages are a cut of each sale, so a sleeping auctioneer costs nothing. Unattended auctions follow the player’s standing instructions (reserve as a percentage of base price, which rarities to sell). Fish above the auctioneer’s skill level are never sold; the auctioneer leaves them in the tank and sleeps if nothing else is left.

## Multiplayer guilds (later phase)

Multiplayer comes after the single-player game is complete. Players form guilds of up to 20 members. Guilds fish together for a new tier above Mythic, called **Titan**, and can fight other guilds in limited, opt-in wars.

**Titan fish.** Titans cannot be caught alone. A guild group of 4 to 8 players hooks one at a special spot that opens during a weekly guild event, and each player takes a role:

| Role | Job during the fight |
| --- | --- |
| Hooker | Lands the hook in the brief opening window |
| Reeler | Keeps the shared tension bar in the safe zone |
| Anchor | Uses Earth or Water power to stop the Titan from running |
| Breaker | Matches the Titan’s current element to break its shield phase |
| Healer | Repairs the line and cleanses debuffs |

The fight has 3 phases, each with a different element shield and tension pattern. A Titan is worth roughly 100,000 to 500,000 Fish Coins, sold in a guild auction. The proceeds are split by contribution, and every participant receives Titan essence and a rare Gem reward.

**Guild wars.** Wars are opt-in and limited so players cannot be griefed.

| Rule | Detail |
| --- | --- |
| Declaring | A guild declares war with 24 hours’ notice; war lasts 48 hours, then a 5-day cooldown |
| Open or protected shops | Each shop is set to Open (+10% bidder crowd, can be raided during war) or Protected (cannot be raided) |
| Raid | Real-time event of 3 to 5 minutes: attackers enter the shop and must break its defenses. Online owners defend live; otherwise guards and locks defend |
| Defenses | Hired guards, tank locks and the auctioneer’s skill level; online defenders can join |
| Loot | Up to 20% of the fish in tanks and active auctions; never Fish Coins in the vault, Gems, rods or equipment |
| Protection | New shops have a 7-day shield; a shop can be raided at most twice per war |
| Matching | Wars are matched by guild power to avoid strong guilds crushing weak ones |
| Rewards | War points feed a seasonal ladder with Gems and cosmetic prizes |

Stolen fish lose 10% value (freshness) and the victim gets a partial refund of 25% of the loot’s value from a guild insurance fund.

**Technical note.** Multiplayer needs a backend for accounts, guilds and shop state, with the server deciding the outcome of fights and raids. Write the single-player systems now so that game rules are separate from the interface and run from data. That makes the later move to a server much easier.

## Decisions

**Decided**

- Gems are earned slowly and are never sold for real money; if progress is too fast, the game gets harder.
- Buildings and containers can be upgraded to hold more.
- Titan fish appear only through weekly guild events.
- Guilds hold up to 20 members; a Titan fight takes 4 to 8 players.
- Raids are real-time.
- Auctioneers keep selling while the game is closed, with offline progress capped at 8 hours.
- Each guild gets one Titan event per week, lasting 2 hours.
