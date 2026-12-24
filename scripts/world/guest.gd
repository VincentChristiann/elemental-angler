class_name Guest
extends Node2D
## Someone who has taken a bed: walks up the footpath from the dock in the
## evening and back down in the morning. Where they are comes straight from the
## clock, so there is nothing to save.

const SPEED := 34.0
const ARRIVE := 17.0
const LEAVE := 6.5

var home: Home
var index := 0
var route := PackedVector2Array()  ## dock to door

var _look: Dictionary
var _length := 0.0
var _night := -999
var _coming := false
var _t := 0.0
var _left := false


func _ready() -> void:
	add_to_group("guest")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("guest/%s/%d/%d" % [home.region_id, home.plot, index])
	_look = Town.look(rng)
	for i in route.size() - 1:
		_length += route[i].distance_to(route[i + 1])
	visible = false


func _process(delta: float) -> void:
	_t += delta
	var hour := GameState.hour()
	var night := Housing.night_now()
	if night != _night:
		_night = night
		_coming = index < Housing.guests_for(home, night)
	visible = false
	if not _coming or _length <= 0.0 or home.stage() < 1.0:
		return
	var arriving := hour >= ARRIVE
	var start := ARRIVE + index * 0.6 if arriving else LEAVE + index * 0.5
	# A game hour is a real minute.
	var walked := (hour - start) * 60.0 * SPEED
	if walked < 0.0 or walked > _length:
		return
	visible = true
	var along := walked if arriving else _length - walked
	for i in route.size() - 1:
		var step := route[i].distance_to(route[i + 1])
		if along <= step:
			var to := route[i].lerp(route[i + 1], along / maxf(step, 0.001))
			_left = (to.x < position.x) == arriving if not is_equal_approx(to.x, position.x) else _left
			position = to
			break
		along -= step
	if Screen.sees(self):
		queue_redraw()


func _draw() -> void:
	draw_circle(Vector2(0, -1), 5.0, Color(0, 0, 0, 0.22))
	var tex := SpriteLook.frame("player_default_walk_%s" % ("left" if _left else "right"), int(_t * 8.0), _look)
	if tex != null:
		draw_texture(tex, Vector2(-tex.get_width() / 2.0, 3.0 - tex.get_height()))
