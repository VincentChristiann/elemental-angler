class_name Chatter
## What islanders say, and how they warm to you. Friendship is kept by name in
## GameState.friends: a gift raises it, picking a pocket ruins it.

const PER_HEART := 3
const MAX_HEARTS := 5

const SMALL_TALK: Array[String] = [
	"I came out for one fish. That was three days ago.",
	"My cousin swears there's a fish down there as big as a boat.",
	"Never sell on an empty stomach. You'll take the first offer.",
	"The gulls know where the fish are. Watch the gulls.",
	"I sleep better after a roast by the fire.",
	"Some nights the water glows. I don't fish those nights.",
	"They say there are waters no map shows. Old sailors' talk, maybe.",
]
const TIPS: Array[String] = [
	"Cast next to the fish you want. It's far likelier to bite.",
	"Ease off when a wave hits, or your line will pay for it.",
	"Fried fish steadies the hands. Roasted fish warms the legs.",
	"Deeper water, rarer fish. Row out if you dare.",
	"Keep your best catch in a tank. Thieves can't reach it there.",
	"The auction pays more when the island's demand is high. Check your map.",
]


static func hearts(id: String) -> int:
	return clampi(int(GameState.friends.get(id, 0)) / PER_HEART, 0, MAX_HEARTS)


static func greeting(p: Islander) -> String:
	if p.asleep():
		return "Zzz... (they are fast asleep)"
	if p.robbed():
		return "Someone's been in my pockets. I don't feel like talking."
	var hour := GameState.hour()
	var hello := "Morning" if hour < 12.0 else "Afternoon" if hour < 18.0 else "Evening"
	var friend := ", friend" if hearts(p.id) >= 2 else ""
	if p.resting():
		return "%s%s. Just resting my legs and having a bite." % [hello, friend]
	if p.job == Islander.Job.STROLL:
		return "%s%s! Lovely day to walk %s." % [hello, friend, GameState.current_region.display_name]
	return "%s%s. Keep your voice down, I've got a line in." % [hello, friend]


static func small_talk(p: Islander) -> String:
	if WorldState.weather == &"storm":
		return "This storm! Get your boat in, that's my advice."
	if WorldState.weather == &"rain":
		return "Rain's good. They bite when it rains, I say."
	return SMALL_TALK[(hash(p.id) + GameState.day + int(GameState.hour())) % SMALL_TALK.size()]


static func tip(p: Islander) -> String:
	return TIPS[(hash(p.id) + GameState.day) % TIPS.size()]


static func woken() -> String:
	return "Mmh... what? It's the middle of the night. Go to bed."


## Hands over your cheapest carried fish. Friends give something back.
static func give_fish(p: Islander) -> String:
	var cheapest: CatchRecord
	for r in Inventory.catches:
		if r.shop_key == "" and (cheapest == null or r.base_value() < cheapest.base_value()):
			cheapest = r
	if cheapest == null:
		return "A fish? You're not carrying any."
	var before := hearts(p.id)
	Inventory.remove_catch(cheapest)
	GameState.friends[p.id] = int(GameState.friends.get(p.id, 0)) + 1 + int(cheapest.fish.rarity)
	if hearts(p.id) > before:
		var coins := 25 * hearts(p.id)
		GameState.gold += coins
		return "A %s, for me? You're a true friend. Here, take %d coins." % [cheapest.title(), coins]
	return "A %s! That's supper sorted. Thank you." % cheapest.title()
