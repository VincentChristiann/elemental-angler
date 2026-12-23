# Elemental Angler: expansion plan

A plan to agree before building. Names, numbers and odds here are proposals.

## Order of work

| Step | What | Size | Why this order |
| --- | --- | --- | --- |
| 0 | Play the current game and fix what feels wrong | Small | New content multiplies any problem in fishing or money |
| 1 | Forbidden waters: maps, keys, great beasts | Medium | Builds on the reel, regions and boats that exist |
| 2 | Diving | Large | A second way to play; uses the forbidden waters |
| 3 | Multiplayer, in four stages | Very large | Needs finished single-player rules to share |

## 1. Forbidden waters

### Getting in

1. **Map.** Four torn pieces per location, from: island auctions (rare lot), thieves you
   catch, migrating schools, and story or side quests.
2. **Key.** Crafted at the workbench from that region's materials, essence and one gem.
3. **Ship.** Needs the Sloop or better, fuel, and a rod at or above the location's rank.

The map is kept for good. The key is **used up on each visit**, so a trip is a choice.
A visit ends when your line has snapped three times, your fuel runs low, or you leave.

### The locations

| Location | Where it lies | Hazard | Needs |
| --- | --- | --- | --- |
| The Drowned Temple | off Coral Isles | Whirlpools drag the boat | Elemental Rod |
| The Boiling Rift | off Ember Coast | Steam bursts, heat spikes | Relic Rod, Water or Ice element |
| The Abyss Gate | off Midnight Trench | Darkness; only a lantern circle is lit | Prism Rod, Void element |

### The great beasts

| Beast | Location | Elements | Its trick in the fight |
| --- | --- | --- | --- |
| Temple Warden (armoured turtle) | Drowned Temple | Water, Earth | Shell phase: tension does nothing until you switch element |
| Coral Matriarch (giant octopus) | Drowned Temple | Water, Toxic | Ink blanks the meter for a moment |
| Caldera Wyrm | Boiling Rift | Fire | Safe zone shrinks as the water boils |
| Ashen Megalodon | Boiling Rift | Fire, Earth | Long runs: give slack or lose the line |
| Hollow Leviathan | Abyss Gate | Void | The meter drifts upside down |
| The Deep Crown (kraken lord) | Abyss Gate | Void, Lightning | Three stages, each a different element |

**The fight** is a new "beast reel": a health bar, three stages, and one telegraphed
attack per stage that you answer with a key press or an element switch.

**Rewards:** a trophy for your house, beast parts for the best crafting recipes, and a
one-off auction with richer bidders.

**Risk:** losing costs the key and some rod durability (a new, small repair cost).
Carried fish and coins are not lost.

## 2. Diving

- **Where:** dive from your boat at marked spots; a side-on underwater scene with swimming.
- **Air:** a bar that drains; surfacing with your finds is the goal.
- **Gear:** snorkel (short, shallow), tank (long), diving suit (forbidden waters).
- **To do down there:** gather pearls and salvage, open wrecks, find map pieces, photograph
  creatures for a catalogue.
- **Dangers:** currents, stinging jellyfish, sharks you avoid rather than fight.
- **Art needed:** a swimming character, underwater backdrops and props. This is the most
  art-hungry step.

## 3. Multiplayer

The current game keeps its state in single-player globals (`GameState`, `Inventory`,
`WorldState`, `Progress`, `Quests`) and saves to a file the player can edit. So:

| Stage | What | Needs |
| --- | --- | --- |
| 3.0 Groundwork | Separate rules from screens; one state object per player; the host decides bites, fights and sales | No server |
| 3.1 Visit a friend | 2 to 4 players see each other, fish, row and bid at island auctions | Player-hosted; direct IP or LAN first |
| 3.2 Trade | Gift and swap fish, shared auctions, shop visits | Player-hosted |
| 3.3 Guilds and Titans | Guilds of 20, weekly event, 4 to 8 roles (Addendum 1) | **A server**, accounts |
| 3.4 Guild wars | Opt-in raids with limits (Addendum 1) | A server |

Online progress should be **kept apart from the single-player save**, because that file
can be edited.

Decisions needed before stage 3: which platforms; whether you will pay monthly for a
server (3.3 and 3.4); whether there is chat (then moderation, reporting and rules on
player age and personal data).

## Also missing

**Before others play**
- A real playtest, and a balance pass afterwards
- Listening to the audio; trying gamepad and touch (none checked by hand)
- Running the Windows build on a real PC, including a slower one
- Display settings: fullscreen, window size, vsync
- Save slots and a save backup
- A way for testers to report bugs, with a log file

**Before releasing**
- Check the name "Elemental Angler" is free to use
- Check the SpriteCook plan's terms allow commercial use of the art
- Store page, screenshots, trailer, age rating
- Code signing, so Windows stops warning
- Privacy policy (required once there are accounts)
- Translation support (all text is written into the code today)
- Mac, Linux, Android or iOS builds, if wanted

**Content and feel**
- Achievements and a trophy wall
- Best-weight records, daily orders, islander friendships
- Animation for more actions (stealing, being caught, diving)
- A secret final island after the story
