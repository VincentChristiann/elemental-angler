class_name HelpMenu
extends PanelContainer
## Help: every first-use tip in one list, so you can review them any time.

const TIPS := {
	"cast": ["Fishing", "Hold Space (or A) to charge a cast and release to throw. Rarer fish live in deeper water."],
	"reel": ["Reeling", "Hold to raise tension, release to lower it. Keep the marker inside the coloured zone. Too high snaps the line, too low lets the fish go."],
	"tank": ["Tanks and freshness", "Fish go stale while carried. Shop tanks keep them fresher; better tanks lose almost nothing."],
	"shop": ["Shops", "Press F at a shop. The Market tab shows demand and prices; List fish for the auction stage."],
	"auction": ["Auctions", "Bidders raise their offers each round. Press 1, 2 or 3 to hype. A reserve price stops a sale below it."],
	"bait": ["Bait", "Press B to pick bait. Element baits pull fish of that element; rare bait raises the rarity of the next bite."],
	"elements": ["Elements", "Strong matchups speed the reel; weak ones slow it. Catches give essence you can spend on powers (T)."],
	"boat": ["Boats and fuel", "Sail from the dock with the boat menu. Trips burn fuel; refuel before you set out or pay a tow fee."],
	"skills": ["Skills", "Press K. Levels give skill points to spend in five trees."],
	"journal": ["Quests", "Press J for the story, Captain Marlow's contests and side quests."],
	"craft": ["Crafting", "The Workbench tab turns materials into crystals, lures and gear. Try mixing to discover recipes."],
	"care": ["Fish care", "Feed fish in the shop tank and keep elements apart to limit stress."],
	"season": ["Seasons and weather", "Each season lifts some fish and bidders. The forecast shows the next six hours."],
	"hire": ["Hiring", "Hire an auctioneer in the Staff tab to run auctions while you fish."],
}

var _col: VBoxContainer


func _ready() -> void:
	visible = false
	size = Vector2(330, 246)
	position = Vector2(75, 12)
	clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#14162b")
	sb.border_color = Color("#3a4470")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6)
	add_theme_stylebox_override("panel", sb)
	var root := VBoxContainer.new()
	add_child(root)
	var title := Label.new()
	title.text = "Help"
	title.add_theme_color_override("font_color", Color("#f5d93a"))
	root.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(316, 208)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 3)
	scroll.add_child(_col)
	for id: String in TIPS:
		var h := Label.new()
		h.text = TIPS[id][0]
		h.add_theme_font_size_override("font_size", 8)
		h.add_theme_color_override("font_color", Color("#8fe3f0"))
		_col.add_child(h)
		var b := Label.new()
		b.text = TIPS[id][1]
		b.add_theme_font_size_override("font_size", 8)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(300, 0)
		_col.add_child(b)
	var hint := Label.new()
	hint.text = "Esc: back"
	hint.add_theme_font_size_override("font_size", 8)
	root.add_child(hint)


func open() -> void:
	GameState.modal_open = true
	visible = true


func close() -> void:
	visible = false
	GameState.modal_open = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
