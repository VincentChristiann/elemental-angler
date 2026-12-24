class_name Tutorial
extends PanelContainer
## First-region onboarding: one short instruction at a time, advancing as you do
## each thing (walk, cast, hook, reel, look at the catch, build a shop, run an
## auction, buy a rod). [H] hides the tips; the pause menu turns them back on.

const STEPS: Array[String] = [
	"Welcome to Coral Isles! Walk down to the dock with WASD or the arrow keys.",
	"Face the water and HOLD [Space] to charge a cast. Release to throw.",
	"Wait for the bobber to flash, then press [Space] before the window closes!",
	"Reel it in: HOLD [Space] to raise tension, release to lower it. Keep the marker inside the coloured zone.",
	"Nice catch! Fish go stale while carried, so keep them in a tank and sell soon. Press [Tab] to see your catch and its essence.",
	"Walk to the FOR SALE sign and press [F] to build your shop (300 Fish Coins). Shops are where you sell.",
	"Press [F] at your shop, pick a fish and start an auction. Use [1] [2] [3] to hype the bidders.",
	"Spend Fish Coins on bait (from the market boat by the dock, [B] picks it) and save 400 for the rod maker's Bamboo Rod.",
	"Fish with an element give essence. Open [T] to spend it on powers; strong element matchups speed up the reel.",
	"Hire an Apprentice auctioneer at the desk inside your shop so fish sell while you fish.",
	"That's the first hour! [M] opens the world map and [J] your journal. Board your boat with [F], row out, then press [F] again to sail to new waters.",
]

var _label: Label
var _hud: Hud
var _player: Player
var _fisher: FishingController
var _start_pos := Vector2.INF
var _cast := false
var _hooked := false
var _caught := false
var _listed := false
var _sold := false
var _final_t := 0.0
var _info_t := 0.0
var _shown_step := -2


func _ready() -> void:
	custom_minimum_size = Vector2(250, 0)
	size = Vector2(250, 30)
	position = Vector2(115, 196)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", PixelSkin.box(PixelSkin.PANEL, Color("#f5d93a"), Color("#f5d93a"), 2, Vector2(5, 5)))
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(238, 0)
	_label.add_theme_font_size_override("font_size", 8)
	add_child(_label)
	GameState.fish_caught.connect(func(_f: FishData) -> void: _caught = true)
	GameState.auction_finished.connect(func(_s: AuctionSale) -> void: _sold = true)


func bind(player: Player) -> void:
	_player = player
	_fisher = player.fishing
	_fisher.state_changed.connect(func(s: int) -> void:
		if s >= FishingController.State.FLIGHT:
			_cast = true
		if s == FishingController.State.REELING:
			_hooked = true)


## Called by the HUD when the catch list opens.
func note_list_opened() -> void:
	_listed = true


func _unhandled_key_input(event: InputEvent) -> void:
	if GameState.tutorial_step >= 0 and event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_H and not GameState.modal_open:
		GameState.tutorial_step = -1
		GameState.notice.emit("Tips hidden. Turn them back on in the pause menu.")


func _process(delta: float) -> void:
	var step := GameState.tutorial_step
	# Not indoors, where it would sit over the door.
	visible = step >= 0 and not GameState.modal_open and (_player == null or _player.indoors == null)
	if step < 0 or _player == null:
		return
	if _start_pos == Vector2.INF:
		_start_pos = _player.global_position
	if _done(step, delta):
		advance()
	if GameState.tutorial_step != _shown_step:
		_shown_step = GameState.tutorial_step
		if _shown_step >= 0:
			_label.text = Touch.text("Tip %d/%d: %s  [H] hides tips" % [_shown_step + 1, STEPS.size(), STEPS[_shown_step]])
			size = Vector2(250, 30)
	var floor_y: float = _hud.prompt_top() - 4.0 if _hud != null else 238.0
	position.y = floor_y - size.y  # grows upward, sitting just above the controls hint


func _done(step: int, delta: float) -> bool:
	match step:
		0:
			return _player.global_position.distance_to(_start_pos) >= 20.0
		1:
			return _cast
		2:
			return _hooked
		3:
			return _caught
		4:
			return _listed
		5:
			return not GameState.owned_shops.is_empty()
		6:
			return _sold
		7:
			return GameState.rod.tier >= 1
		8:
			_info_t += delta
			return _info_t >= 20.0 or not GameState.unlocked_powers.is_empty()
		9:
			for region_shops: Array in GameState.shop_states.values():
				for st in region_shops:
					if Auctioneers.has_auctioneer(st):
						return true
			return false
		10:
			_final_t += delta
			return _final_t >= 12.0
	return false


func advance() -> void:
	var next := GameState.tutorial_step + 1
	Audio.play(&"unlock")
	if next >= STEPS.size():
		GameState.tutorial_step = -1
		GameState.notice.emit("Tutorial complete. Happy fishing!")
		return
	GameState.tutorial_step = next
