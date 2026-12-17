class_name Element
extends RefCounted
## The seven elements and the rock-paper-scissors ring from the GDD.

enum Type { FIRE, ICE, EARTH, LIGHTNING, WATER, TOXIC, VOID }

## Rod element value meaning "no element" (e.g. the Wooden rod).
const NONE := -1

const NAMES: PackedStringArray = ["Fire", "Ice", "Earth", "Lightning", "Water", "Toxic", "Void"]

const COLORS: Array[Color] = [
	Color("#E8573A"), # Fire
	Color("#8FE3F0"), # Ice
	Color("#8B6B3E"), # Earth
	Color("#F5D93A"), # Lightning
	Color("#3A78E8"), # Water
	Color("#7CCB3B"), # Toxic
	Color("#5B2BA0"), # Void
]

## element -> elements it beats (Void ignores the ring).
const BEATS := {
	Type.FIRE: [Type.ICE, Type.TOXIC],
	Type.ICE: [Type.EARTH],
	Type.EARTH: [Type.LIGHTNING],
	Type.LIGHTNING: [Type.WATER],
	Type.WATER: [Type.FIRE],
	Type.TOXIC: [Type.WATER, Type.EARTH],
	Type.VOID: [],
}

const STRONG_MULT := 1.5
const WEAK_MULT := 0.6


## The elements a rod can use to beat this fish element (empty for Void).
static func weaknesses_of(fish: int) -> Array[int]:
	var out: Array[int] = []
	if fish == Type.VOID or fish < 0:
		return out
	for e in BEATS:
		if fish in BEATS[e]:
			out.append(e)
	return out


static func name_of(t: int) -> String:
	return NAMES[t] if t >= 0 and t < NAMES.size() else "None"


static func color_of(t: int) -> Color:
	return COLORS[t] if t >= 0 and t < COLORS.size() else Color.WHITE


## Reel-progress multiplier for a rod element against a fish element.
static func matchup(rod: int, fish: int) -> float:
	if rod < 0 or rod == Type.VOID or fish == Type.VOID:
		return 1.0
	if fish in BEATS[rod]:
		return STRONG_MULT
	if rod in BEATS[fish]:
		return WEAK_MULT
	return 1.0
