class_name FishingController
extends Node2D
## Cast -> wait -> hook -> reel -> land mini-game (GDD "Fishing mechanics").
##
## Controls: hold `action` to charge a cast, release to throw; press `action`
## inside the hook window after a bite; hold `action` to raise line tension
## while reeling and keep the marker inside the fish's moving safe zone.
## All constants are starting values to tune in playtests.

signal state_changed(new_state: int)
signal bite_started(element: int)
signal reel_started(fish: FishData)
signal fish_landed(fish: FishData)
signal fish_lost(reason: String)
signal notice(text: String)

enum State { IDLE, CHARGING, FLIGHT, WAITING, BITE, REELING, RESULT }

const MIN_CAST := 28.0
const MAX_CAST := 150.0
const CHARGE_TIME := 1.4
const FLIGHT_TIME := 0.35
const WAIT_MIN := 2.0
const WAIT_MAX := 6.0
const RESULT_TIME := 0.8

const TENSION_RISE := 1.15   # per second while holding
const TENSION_FALL := 0.95   # per second while released
const ZONE_HALF := 0.16      # half-width of the safe zone
const SNAP_LEVEL := 0.95     # tension above this builds strain
const SNAP_TIME := 0.6       # seconds of strain before the line snaps
const SLACK_LEVEL := 0.05    # tension below this builds slack
const SLACK_TIME := 1.2      # seconds of slack before the fish escapes
const HEAT_PERIOD := 4.0     # Fire fish: a heat pulse spikes tension this often
const HEAT_PULSE_TIME := 0.25
const HEAT_WARNING := 0.5    # seconds of warning before a pulse
const START_PROGRESS := 0.15
const OFF_ZONE_DRAIN := 0.6  # progress lost per second (x 1/reel_time) outside the zone

var state: State = State.IDLE
var input_locked := false

var power := 0.0
var tension := 0.5
var zone_center := 0.5
var progress := 0.0
var strain := 0.0
var slack := 0.0
var current_fish: FishData
var depth := 0
var bite_time_left := 0.0
var matchup := 1.0
## True shortly before a Fire fish's heat pulse hits (the HUD flashes).
var pulse_warning := false

var _player: Player
var _map: IslandMap
var _target := Vector2.ZERO  # bobber landing point, local space
var _flight_t := 0.0
var _wait_t := 0.0
var _reel_t := 0.0
var _phase := 0.0
var _result_t := 0.0
var _clock := 0.0


func _ready() -> void:
	_player = get_parent() as Player


## Half-width of the reel safe zone, widened by the equipped rod.
func zone_half() -> float:
	return ZONE_HALF + GameState.rod.zone_bonus


func blocks_movement() -> bool:
	return state != State.IDLE


func _process(delta: float) -> void:
	_clock += delta
	match state:
		State.IDLE:
			_tick_idle()
		State.CHARGING:
			_tick_charging(delta)
		State.FLIGHT:
			_tick_flight(delta)
		State.WAITING:
			_tick_waiting(delta)
		State.BITE:
			_tick_bite(delta)
		State.REELING:
			_tick_reeling(delta)
		State.RESULT:
			_result_t -= delta
			if _result_t <= 0.0:
				current_fish = null
				_set_state(State.IDLE)
	queue_redraw()


func _set_state(s: State) -> void:
	state = s
	state_changed.emit(s)


func _get_map() -> IslandMap:
	if _map == null:
		_map = get_tree().get_first_node_in_group("island_map") as IslandMap
	return _map


func _pressed() -> bool:
	return not input_locked and Input.is_action_just_pressed("action")


# --- Cast --------------------------------------------------------------------

func _tick_idle() -> void:
	if _pressed():
		if not Inventory.can_carry_more():
			notice.emit("Your tank is full! Sell or store fish at your shop.")
			return
		power = 0.0
		_set_state(State.CHARGING)


func _cast_target() -> Vector2:
	return Vector2(0, -4) + _player.facing * lerpf(MIN_CAST, MAX_CAST + GameState.rod.cast_bonus, power)


func _tick_charging(delta: float) -> void:
	power = minf(1.0, power + delta / CHARGE_TIME)
	if input_locked or not Input.is_action_pressed("action"):
		_release_cast()


func _release_cast() -> void:
	_target = _cast_target()
	var d := _get_map().depth_at(to_global(_target))
	if d < 0:
		notice.emit("Aim at the water! Cast farther.")
		_set_state(State.IDLE)
		return
	depth = d
	_flight_t = 0.0
	_set_state(State.FLIGHT)


func _tick_flight(delta: float) -> void:
	_flight_t += delta / FLIGHT_TIME
	if _flight_t < 1.0:
		return
	current_fish = pick_fish(depth)
	if current_fish == null:
		notice.emit("Nothing bites here.")
		_set_state(State.IDLE)
		return
	_wait_t = randf_range(WAIT_MIN, WAIT_MAX)
	_set_state(State.WAITING)


## Weighted draw: each rarity keeps its GDD drop weight (split between the
## fish of that rarity), then deeper water shifts weight toward rarer fish.
func pick_fish(water_depth: int) -> FishData:
	var pool := FishDatabase.for_region(GameState.current_region.id, GameState.rod_max_rarity)
	if pool.is_empty():
		return null
	var per_rarity: Dictionary = {}
	for f in pool:
		per_rarity[f.rarity] = int(per_rarity.get(f.rarity, 0)) + 1
	var weights: Array[float] = []
	var total := 0.0
	for f in pool:
		var w: float = Rarity.DROP_WEIGHTS[f.rarity] / float(per_rarity[f.rarity])
		w *= Rarity.depth_weight(f.rarity, water_depth)
		weights.append(w)
		total += w
	var roll := randf() * total
	for i in pool.size():
		roll -= weights[i]
		if roll <= 0.0:
			return pool[i]
	return pool[pool.size() - 1]


# --- Wait + hook -------------------------------------------------------------

func _tick_waiting(delta: float) -> void:
	if _pressed():
		notice.emit("Reeled in too early.")
		_set_state(State.IDLE)
		return
	_wait_t -= delta
	if _wait_t <= 0.0:
		bite_time_left = Rarity.HOOK_WINDOW[current_fish.rarity] + GameState.hook_window_bonus()
		bite_started.emit(current_fish.element)
		_set_state(State.BITE)


func _tick_bite(delta: float) -> void:
	bite_time_left -= delta
	if _pressed():
		begin_reel()
	elif bite_time_left <= 0.0:
		_lose("It got away. Too slow!")


# --- Reel --------------------------------------------------------------------

func begin_reel() -> void:
	tension = 0.5
	progress = START_PROGRESS
	strain = 0.0
	slack = 0.0
	_reel_t = 0.0
	_phase = randf() * TAU
	matchup = Element.matchup(GameState.rod_element, current_fish.element)
	pulse_warning = false
	zone_center = _zone_center(0.0)
	reel_started.emit(current_fish)
	_set_state(State.REELING)


func _tick_reeling(delta: float) -> void:
	_reel_t += delta
	zone_center = _zone_center(_reel_t)

	var holding := not input_locked and Input.is_action_pressed("action")
	var pull := (TENSION_RISE if holding else -TENSION_FALL) * delta
	pull += _heat_pulse(delta)
	tension = clampf(tension + pull, 0.0, 1.0)

	var rate := delta / Rarity.REEL_TIME[current_fish.rarity]
	if absf(tension - zone_center) <= zone_half():
		progress += rate * matchup
	else:
		progress -= rate * OFF_ZONE_DRAIN

	if tension >= SNAP_LEVEL:
		strain += delta
	else:
		strain = maxf(0.0, strain - delta * 0.5)
	if tension <= SLACK_LEVEL:
		slack += delta
	else:
		slack = maxf(0.0, slack - delta * 0.5)

	if strain >= SNAP_TIME:
		_lose("The line snapped!")
	elif slack >= SLACK_TIME:
		_lose("The line went slack. It escaped!")
	elif progress <= 0.0:
		_lose("The fish escaped!")
	elif progress >= 1.0:
		_land()


## Fire fish: every HEAT_PERIOD seconds a short heat pulse spikes line tension
## (flashing a warning just before). Returns the tension kick for this frame.
func _heat_pulse(delta: float) -> float:
	pulse_warning = false
	if current_fish.pull_pattern != &"heat_pulse" or _reel_t < HEAT_PERIOD - HEAT_WARNING:
		return 0.0
	var cycle := fmod(_reel_t, HEAT_PERIOD)
	pulse_warning = cycle > HEAT_PERIOD - HEAT_WARNING or cycle < HEAT_PULSE_TIME
	if _reel_t >= HEAT_PERIOD and cycle < HEAT_PULSE_TIME:
		var kick := 0.5 + 0.2 * current_fish.stamina
		return kick * delta / HEAT_PULSE_TIME
	return 0.0


## Where the fish drags the safe zone (0 = low tension, 1 = high tension).
## Water ("smooth_run") and Fire ("heat_pulse", which also kicks tension, see
## _heat_pulse) are tuned so far; milestone 4 adds the other element behaviors.
func _zone_center(t: float) -> float:
	var speed := 1.0 + 0.12 * float(current_fish.rarity)
	var amp := 0.18 + 0.12 * current_fish.stamina
	var c := 0.5
	match current_fish.pull_pattern:
		&"smooth_run":
			c += amp * sin(t * 0.9 * speed + _phase) + 0.06 * sin(t * 2.3 * speed + _phase * 1.7)
		_:
			c += 0.15 * sin(t * 1.4 * speed + _phase)
	return clampf(c, ZONE_HALF + 0.02, 1.0 - ZONE_HALF - 0.02)


func _land() -> void:
	pulse_warning = false
	fish_landed.emit(current_fish)
	GameState.fish_caught.emit(current_fish)
	_result_t = RESULT_TIME
	_set_state(State.RESULT)


func _lose(reason: String) -> void:
	pulse_warning = false
	fish_lost.emit(reason)
	_result_t = RESULT_TIME
	_set_state(State.RESULT)


# --- Drawing -----------------------------------------------------------------

func _rod_tip() -> Vector2:
	var f := _player.facing
	return Vector2(f.x * 13.0, -9.0 + f.y * 5.0 - 9.0)


func _bobber_pos() -> Vector2:
	match state:
		State.FLIGHT:
			var t := clampf(_flight_t, 0.0, 1.0)
			return _rod_tip().lerp(_target, t) + Vector2(0, -sin(t * PI) * 20.0)
		State.REELING:
			return _target.lerp(_rod_tip(), progress * 0.85) + Vector2(0, sin(_clock * 6.0) * 0.8)
		State.BITE:
			return _target + Vector2(sin(_clock * 40.0) * 0.8, 2.0)
	return _target + Vector2(0, sin(_clock * 3.0) * 0.8)


func _draw() -> void:
	if _player == null:
		return
	if state == State.IDLE:
		return
	var f := _player.facing
	var hand := Vector2(f.x * 4.0, -9.0)
	var tip := _rod_tip()
	draw_line(hand, tip, Color("#6b4423"), 1.0)

	if state == State.CHARGING:
		var aim := _cast_target()
		var ok := _get_map() != null and _get_map().depth_at(to_global(aim)) >= 0
		var c := Color(0.5, 1.0, 0.6, 0.9) if ok else Color(1.0, 0.4, 0.4, 0.9)
		draw_arc(aim, 3.0 + sin(_clock * 8.0), 0.0, TAU, 16, c, 1.0)
		return
	if state == State.RESULT:
		return

	var b := _bobber_pos()
	draw_line(tip, b, Color(0.95, 0.95, 0.85, 0.9), 1.0)
	draw_circle(b, 2.0, Color.WHITE)
	draw_circle(b + Vector2(0, -1), 1.0, Color("#e8573a"))

	if state == State.BITE:
		# Bite cue: pulsing ring and sparks in the fish's element color.
		var c := Element.color_of(current_fish.element)
		var p := fmod(_clock * 3.0, 1.0)
		draw_arc(b, 3.0 + p * 8.0, 0.0, TAU, 20, Color(c, 1.0 - p), 1.0)
		for i in 6:
			var ang := TAU * float(i) / 6.0 + _clock * 2.0
			draw_circle(b + Vector2.from_angle(ang) * (4.0 + p * 7.0), 1.0, Color(c, 1.0 - p))
