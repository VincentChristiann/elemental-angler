class_name AuctionHouse
extends Node2D
## The islanders' own open-air auction: a podium, an auctioneer and a few
## bidders. [F] takes a seat. Origin is the middle of the podium's base.

var region_id: StringName
var interact_range := 40.0
var _t := 0.0
var _looks: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("auction_house")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(region_id)
	for i in 3:
		_looks.append(Town.look(rng))


func prompt_text() -> String:
	if Town.is_banned(region_id):
		return "Auction house (you are barred until tomorrow)"
	return "Join the island auction"


func interact(_player: Node) -> void:
	if Town.is_banned(region_id):
		GameState.notice.emit("\"Thieves don't bid here.\" Come back tomorrow.")
		return
	GameState.npc_auction_opened.emit(region_id)


func _process(delta: float) -> void:
	_t += delta
	if Screen.sees(self):
		queue_redraw()


func _draw() -> void:
	var ink := Color("#1b1b2f")
	draw_rect(Rect2(-34, -12, 68, 20), Color("#7a3a34"))     # carpet
	draw_rect(Rect2(-34, -12, 68, 20), ink, false, 1.0)
	var auctioneer := Art.texture("auctioneer_master")
	if auctioneer != null:  # feet on its bottom edge, hidden behind the podium
		draw_texture(auctioneer, Vector2(-auctioneer.get_width() / 2.0,
				-6.0 - auctioneer.get_height() + roundf(sin(_t * 3.0))))
	draw_rect(Rect2(-10, -16, 20, 14), Color("#8a5a32"))     # podium
	draw_rect(Rect2(-12, -18, 24, 4), Color("#c08a4a"))
	draw_rect(Rect2(-10, -16, 20, 14), ink, false, 1.0)
	FxAnim.gavel(self, Vector2(3, -20), _t * 0.6)
	var seats := [Vector2(-27, 14), Vector2(27, 14)]  # clear of the podium
	for i in seats.size():
		var tex := SpriteLook.frame("player_default_idle_up", int(_t * 4.0) + i, _looks[i])
		if tex != null:
			draw_texture(tex, (seats[i] as Vector2) - Vector2(tex.get_width() / 2.0, tex.get_height() - 2.0))
		# Now and then one of them raises a paddle.
		var turn := fposmod(_t * 0.7 + i * 1.1, 3.3)
		FxAnim.paddle(self, (seats[i] as Vector2) + Vector2(9, -14), 1.0 if turn < 0.6 else 0.0, i + 1)
	var font := ThemeDB.fallback_font
	draw_string_outline(font, Vector2(-24, -44), "AUCTION", HORIZONTAL_ALIGNMENT_CENTER, 48, 8, 3, ink)
	draw_string(font, Vector2(-24, -44), "AUCTION", HORIZONTAL_ALIGNMENT_CENTER, 48, 8, Color("#f5d93a"))
