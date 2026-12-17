class_name Rarity
extends RefCounted
## Rarity tiers and their tuning numbers (GDD "Fishing mechanics" table).
## All numbers are starting values to tune in playtests.

enum Type { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY, MYTHIC }

const NAMES: PackedStringArray = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic"]
const DROP_WEIGHTS: PackedFloat32Array = [60.0, 25.0, 10.0, 4.0, 0.9, 0.1]
const REEL_TIME: PackedFloat32Array = [20.0, 30.0, 40.0, 55.0, 75.0, 90.0]
const HOOK_WINDOW: PackedFloat32Array = [0.8, 0.7, 0.6, 0.5, 0.3, 0.3]
## Essence per landed fish: 1 for Common up to 40 for Legendary (Mythic is a guess).
const ESSENCE: PackedInt32Array = [1, 3, 8, 18, 40, 80]
const COLORS: Array[Color] = [
	Color("#c8c8c8"), Color("#6cc060"), Color("#4f8ff0"),
	Color("#b05cf0"), Color("#f5a83a"), Color("#f06a9a"),
]


static func name_of(r: int) -> String:
	return NAMES[clampi(r, 0, NAMES.size() - 1)]


static func color_of(r: int) -> Color:
	return COLORS[clampi(r, 0, COLORS.size() - 1)]


## Deeper water holds rarer fish: depth 0 = shallows, 1 = deep.
static func depth_weight(rarity: int, depth: int) -> float:
	if depth >= 1:
		return 2.0 if rarity >= Type.RARE else (0.7 if rarity == Type.COMMON else 1.0)
	return 0.5 if rarity >= Type.RARE else 1.0
