class_name Villager
extends Node2D
## One of the named people: keeps their own hours, remembers your visits, and
## has something to say. Drawn with the player's sprite in their own colours.

## [from hour, place, what they are doing]; "" = gone home.
const DAYS := {
	&"bram": [[0.0, "", ""], [6.0, "dock", "watching the water"], [11.0, "nap", "napping"],
		[14.0, "auction", "judging other people's bidding"], [19.0, "store", "mending his gavel"], [23.0, "", ""]],
	&"nerissa": [[0.0, "", ""], [6.0, "stock", "restocking"], [9.0, "market", "selling"], [18.0, "beach", "by the water"],
		[21.0, "", ""]],
	&"sallow": [[0.0, "", ""], [10.0, "patron", "admiring the sales"], [18.0, "", ""]],
}

var id: StringName
## Where each named place is on this island.
var places: Dictionary = {}
## Set for someone inside your house: no timetable.
var at_home := false
var interact_range := 26.0

var _t := 0.0
var _place := "?"


func _ready() -> void:
	add_to_group("villager")
	_keep_hours()


static func slot(who: StringName, hour: float) -> Array:
	var now: Array = DAYS[who][0]
	for entry: Array in DAYS[who]:
		if hour >= float(entry[0]):
			now = entry
	return now


func activity() -> String:
	return "at home" if at_home else str(slot(id, GameState.hour())[2])


func present() -> bool:
	return at_home or visible


func _keep_hours() -> void:
	if not at_home:
		var place := str(slot(id, GameState.hour())[1])
		if Story.flag("promised") and id == &"nerissa" and place == "beach" and places.has("home"):
			place = "home"
		if id == &"sallow" and Story.flag("sallow_met") and Story.state().get("owed", 0) <= 0:
			place = ""
		if place != _place:
			_place = place
			visible = place != "" and places.has(place)
			if visible:
				position = places[place]
				modulate.a = 0.0  # fades in where they've got to
	var want := visible
	if want and not is_in_group("interactable"):
		add_to_group("interactable")
	elif not want and is_in_group("interactable"):
		remove_from_group("interactable")


func prompt_text() -> String:
	return "Talk to %s" % Story.PEOPLE[id]["name"]


func interact(_player: Node) -> void:
	GameState.villager_opened.emit(self)


## Something new to hear: a first meeting or the next scene.
func waiting() -> bool:
	if id == &"sallow":
		return not Story.flag("sallow_met")
	return not (Story.state()["met"] as Dictionary).has(String(id)) or Story.scene_ready(id)


func _process(delta: float) -> void:
	_t += delta
	_keep_hours()
	modulate.a = minf(1.0, modulate.a + delta * 2.0)
	if visible and Screen.sees(self):
		queue_redraw()


func _draw() -> void:
	var tex := SpriteLook.frame("player_default_idle_down", int(_t * 4.0), Story.PEOPLE[id]["look"])
	draw_circle(Vector2(0, -1), 7.0, Color(0, 0, 0, 0.22))
	var top := -28.0
	if tex != null:
		draw_texture(tex, Vector2(-tex.get_width() / 2.0, -tex.get_height() + 2.0))
		top = -tex.get_height() + 2.0
	else:
		Character.draw(self, Story.PEOPLE[id]["look"], Vector2.DOWN)
	var font := ThemeDB.fallback_font
	if waiting():
		var y := top - 4.0 + roundf(sin(_t * 4.0))
		draw_string_outline(font, Vector2(-8, y), "!", HORIZONTAL_ALIGNMENT_CENTER, 16, 12, 3, Color("#1b1b2f"))
		draw_string(font, Vector2(-8, y), "!", HORIZONTAL_ALIGNMENT_CENTER, 16, 12, Color("#f5d93a"))
	elif activity() == "napping":
		draw_string(font, Vector2(6, top + 4.0 - fposmod(_t * 4.0, 6.0)), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
