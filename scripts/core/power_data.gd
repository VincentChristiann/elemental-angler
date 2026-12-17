class_name PowerData
extends Resource
## One node of an element's attunement tree. Tier 1 = fishing power, tier 2 =
## travel power, tier 3 = auction power (GDD "Player elemental powers" table).
## A power only takes effect while its element is one of the two active ones.

@export var id: StringName
@export var element: Element.Type
@export_range(1, 3) var tier: int = 1
@export var display_name: String
@export var description: String
## Essence of this element spent to unlock it.
@export var cost: int = 10
## Element whose essence pays for this power (-1 = its own). Used by the first
## Ice and Void powers, whose own essence can't be earned before you have them.
@export var cost_element := -1
## Key the game code checks with GameState.power_active(effect).
@export var effect: StringName
## False for powers whose effect needs content that doesn't exist yet.
@export var implemented := true


func category() -> String:
	return ["", "Fishing", "Travel", "Auction"][clampi(tier, 1, 3)]


func cost_element_type() -> int:
	return element if cost_element < 0 else cost_element
