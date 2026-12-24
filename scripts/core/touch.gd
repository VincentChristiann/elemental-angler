class_name Touch
## Playing with your thumbs: the wording changes from keys to buttons.

## Set by TouchControls when the on-screen buttons are showing.
static var on := false

## Longest phrases first, so the short rules don't eat them.
const WORDS: Array = [
	["WASD or the arrow keys", "the left stick (push it all the way to run)"],
	["the movement keys", "the stick"],
	["Hold Space (or A)", "Hold CAST"],
	["[B] picks it", "MORE > Bait picks it"],
	["Open [T]", "Open MORE > Elements"],
	["[J] your journal", "MORE > Journal for your journal"],
	["Use [1] [2] [3] to hype", "Tap the hype buttons to work up"],
	["[H] hides tips", "MORE > Hide tips"],
	["([T] close)", "(X to close)"],
	["([M] close)", "(X to close)"],
	["([Tab] to close)", "(BAG to close)"],
	["([Esc] cancel)", "(X to cancel)"],
	["press R to", "use MORE > Power to"],
	["[Space]", "CAST"],
	["[Tab]", "BAG"],
	["[M]", "MAP"],
	["[4] ", ""],
	[" [Esc]", ""],
	["Click a region", "Tap a region"],
	["Click to learn", "Tap to learn"],
]


static func text(s: String) -> String:
	if not on:
		return s
	for pair: Array in WORDS:
		s = s.replace(pair[0], pair[1])
	return s
