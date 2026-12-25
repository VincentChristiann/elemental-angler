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
const SIGHT_RADIUS := 28.0  # casting this close to a swimming fish...
const SIGHTED_MULT := 3.0    # ...makes that species this much likelier to bite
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
const STATUS_TIME := 1.0     # Ice freeze / Void reversal last this long
const HEAT_PERIOD := 4.0     # Fire fish: a heat pulse spikes tension this often
## Drop weight of the Prism Kraken during a Prism Tide (about 1 cast in 12).
const KRAKEN_WEIGHT := 8.0
const HEAT_PULSE_TIME := 0.25
const HEAT_WARNING := 0.5    # seconds of warning before a pulse
const START_PROGRESS := 0.15
const OFF_ZONE_DRAIN := 0.6  # progress lost per second (x 1/reel_time) outside the zone

var state: State = State.IDLE
var input_locked := false

var power := 0.0
var tension := 0.5
var zone_center := 0.5
## Thunderstorms: a smaller safe zone, faster losses, and waves that tug the line.
const STORM_ZONE := 0.96
const STORM_DRAIN := 1.0
const WAVE_WARNING := 0.6   # seconds of notice before a wave hits
const WAVE_LENGTH := 0.5
const WAVE_PULL := 0.14     # tension a whole wave adds if you don't ease off
var wave_warning := false
var _wave_in := 2.0
var progress := 0.0
var strain := 0.0
var slack := 0.0
var current_fish: FishData
var depth := 0
var bite_time_left := 0.0
var matchup := 1.0
## True when the hooked fish is rarer than the rod can land (Addendum 1): it snaps almost at once.
var overpowered := false
var _line_saved := false
## Variant rolled when the fish was hooked (shown on the catch popup).
var current_variant: StringName = &"standard"
var current_extra := -1
## Tests pin the variant here so reel timings stay deterministic (empty = roll normally).
var forced_variant: StringName = &""
## The spot the bobber landed in (null = no spot data) and whether its debuff bites.
var current_spot: SpotData
var debuff_id: StringName = &""  # active (uncountered) debuff, empty when none
var _static_t := 0.0
## Bait taken for this cast ({} = none): see GameState.current_bait_effect().
var _cast_bait: Dictionary = {}
## True shortly before a Fire fish's heat pulse hits (the HUD flashes).
var pulse_warning := false
## Reel status effect from the fish's element: &"frozen" (Ice), &"reversed" (Void) or &"".
var reel_status: StringName = &""

var _player: Player
var _map: IslandMap
var _target := Vector2.ZERO  # bobber landing point, local space
var _flight_t := 0.0
var _pose_t := 0.0  # seconds in the current state, for the body animation
var _wait_t := 0.0
var _reel_t := 0.0
var _phase := 0.0
var _result_t := 0.0
var _clock := 0.0
var _status_t := 0.0
var _status_next := 0.0
var _jolt_t := 0.0
var _jolt_target := 0.5
var _jolt_center := 0.5
var _splash_t := 0.0
var _splash_at := Vector2.ZERO
var _bite_t := 0.0
var _tick_t := 0.0
var _warn_t := 0.0


func _ready() -> void:
	_player = get_parent() as Player


## Half-width of the reel safe zone, widened by the equipped rod. Toxic fish
## poison the line: the zone shrinks to 55% over the course of the fight.
func zone_half() -> float:
	var h := (ZONE_HALF + GameState.rod.zone_bonus) * Progress.zone_mult() * GameState.difficulty_zone_mult() * Settings.zone_scale * Needs.zone_mult()
	if debuff_id == &"toxic_air":
		h *= 0.85
	if Sea.storming():
		h *= STORM_ZONE
	if state == State.REELING and current_fish != null and current_fish.has_pattern(&"poison"):
		var speed := 2.0 if debuff_id == &"toxic_air" else 1.0  # toxic air: poison works twice as fast
		h *= lerpf(1.0, 0.55, clampf(_reel_t * speed / Rarity.REEL_TIME[current_fish.rarity], 0.0, 1.0))
	return h


## How long strain can build before the line snaps (Tidepull: a third longer).
func snap_time() -> float:
	var forgiving := 1.1 if GameState.origin() == &"dockhand" else 1.0  # Dockhand: tension is 10% more forgiving
	return SNAP_TIME * GameState.line_strength() * forgiving * (1.33 if GameState.power_active(&"tidepull") else 1.0)


func blocks_movement() -> bool:
	return state != State.IDLE


func _process(delta: float) -> void:
	_clock += delta
	_pose_t += delta
	_splash_t = maxf(0.0, _splash_t - delta)
	_bite_t += delta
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
	# Where a fish on the line breaks the surface (read before the state changes).
	var surfaced := _bobber_pos() if state == State.REELING and _player != null else _target
	state = s
	_pose_t = 0.0
	match s:
		State.FLIGHT:
			Audio.play(&"cast", lerpf(0.8, 1.2, power))
		State.WAITING:
			Audio.play(&"splash")
			_splash_t = 0.5
			_splash_at = _target
		State.BITE:
			_bite_t = 0.0
			if not cue_hidden():
				Audio.bite(current_fish.element if current_fish != null else -1)
		State.REELING:
			Audio.play(&"hook")
			_splash_t = 0.5
			_splash_at = _target
		State.RESULT:
			_splash_t = 0.5  # the fish breaks the surface, landed or lost
			_splash_at = surfaced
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
	var reach := lerpf(MIN_CAST, MAX_CAST + GameState.rod.cast_bonus, power)
	if WorldState.weather == &"storm":
		reach *= 0.85  # storms make casting harder
	return Vector2(0, -4) + _player.facing * reach


func _tick_charging(delta: float) -> void:
	power = minf(1.0, power + delta / CHARGE_TIME)
	_tick_t -= delta
	if _tick_t <= 0.0 and power < 1.0:
		_tick_t = 0.11
		Audio.play(&"charge", lerpf(0.7, 1.6, power), -6.0)
	if input_locked or not Input.is_action_pressed("action"):
		_release_cast()


## Spot under a target point (cast local space).
func spot_at_target(target: Vector2) -> SpotData:
	var map := _get_map()
	if map == null:
		return null
	var offset := map.to_local(to_global(target)) - map.pixel_rect.get_center()
	return SpotDatabase.spot_at(GameState.current_region.id, offset)


## The spot you would fish if you cast now (for the HUD).
func aim_spot() -> SpotData:
	if current_spot != null and state != State.IDLE and state != State.CHARGING:
		return current_spot
	return spot_at_target(_cast_target())


func _spot_debuff(spot: SpotData) -> StringName:
	if spot == null or not spot.has_debuff() or GameState.debuff_countered(spot.debuff):
		return &""
	return spot.debuff


## Heavy current shortens the cast by 30%; the spot is looked up again for the landing point.
func _release_cast() -> void:
	_target = _cast_target()
	var s := spot_at_target(_target)
	if _spot_debuff(s) == &"heavy_current":
		var from := Vector2(0, -4)
		_target = from + (_target - from) * 0.7
		s = spot_at_target(_target)
	current_spot = s
	debuff_id = _spot_debuff(s)
	if debuff_id == &"" and WorldState.weather == &"fog" and not GameState.debuff_countered(&"thick_fog"):
		debuff_id = &"thick_fog"  # fog weather acts like the fog debuff at any spot
	_cast_bait = GameState.current_bait_effect()
	_line_saved = false
	if debuff_id == &"dark_water" and bait_effect() == &"glow" and bait_strength() >= 1.0:
		debuff_id = &""  # a Glow bug (full strength) cancels the dark water debuff
	if s != null and not GameState.visited_spots.has(s.id):
		GameState.visited_spots[s.id] = true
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
	if current_fish != null:
		GameState.consume_bait()  # one bait per fish, landed or not
	if current_fish == null:
		if _void_waters_need_rod():
			notice.emit("Something huge stirs far below... you need a Void rod.")
		else:
			notice.emit("Nothing bites here.")
		_set_state(State.IDLE)
		return
	_wait_t = randf_range(WAIT_MIN, WAIT_MAX)
	if GameState.fusion_active(&"storm_surge"):
		_wait_t *= 0.5  # Storm Surge: fish bite in half the time
	if Seasons.spawning_run():
		_wait_t *= 0.5  # the spring spawning run
	if debuff_id == &"thick_fog":
		_wait_t *= 1.1  # fish bite 10% less often in fog
	if GameState.current_region.id == Story.REGION and Story.flag("bell"):
		_wait_t *= 0.8  # the reef is back
	_set_state(State.WAITING)


func _void_waters_need_rod() -> bool:
	for f in FishDatabase.for_region(GameState.current_region.id, Rarity.Type.MYTHIC):
		if f.element == Element.Type.VOID:
			return true
	return false


## Storm chaser: Lightning and Water fish bite 10% more often.
func origin_bite_mult(f: FishData) -> float:
	if GameState.origin() == &"storm_chaser" and (f.has_element(Element.Type.LIGHTNING) or f.has_element(Element.Type.WATER)):
		return 1.1
	return 1.0


## Weighted draw: each rarity keeps its GDD drop weight (split between the
## fish of that rarity), then deeper water shifts weight toward rarer fish.
## Species swimming close to where the line landed.
func sighted_species() -> Array[StringName]:
	var out: Array[StringName] = []
	if not is_inside_tree() or state == State.IDLE:
		return out
	for n in get_tree().get_nodes_in_group("sea_fish"):
		var fish := n as Wildlife.Swimmer
		if fish != null and fish.species != null and fish.visible and fish.position.distance_to(_target) <= SIGHT_RADIUS:
			out.append(fish.species.id)
	return out


func pick_fish(water_depth: int) -> FishData:
	var pool: Array[FishData] = []
	for f in FishDatabase.for_region(GameState.current_region.id, Rarity.Type.MYTHIC):
		# Void fish can only be hooked with a Void-attuned rod.
		if not f.has_element(Element.Type.VOID) or Element.Type.VOID in GameState.effective_rod_elements():
			pool.append(f)
	# Prism Tide: with the Prism Rod the Mythic Prism Kraken can bite anywhere.
	var kraken := FishDatabase.get_by_id(&"prism_kraken")
	var kraken_on := kraken != null and WorldState.prism_tide_active() and GameState.rod.tier >= 5
	if kraken_on:
		pool.append(kraken)
	if pool.is_empty():
		return null
	var per_rarity: Dictionary = {}
	for f in pool:
		per_rarity[f.rarity] = int(per_rarity.get(f.rarity, 0)) + 1
	var seen := sighted_species()
	var weights: Array[float] = []
	var total := 0.0
	for f in pool:
		var w: float = Rarity.DROP_WEIGHTS[f.rarity] / float(per_rarity[f.rarity])
		if f == kraken:
			w = KRAKEN_WEIGHT
		w *= Rarity.depth_weight(f.rarity, water_depth)
		if f.rarity >= Rarity.Type.RARE:
			w *= 1.0 + GameState.luck()  # rod luck
		# Weather, events and time of day stack, capped at +100% on any fish weight.
		w *= minf(WorldState.fish_odds_mult(f) * TimeManager.fish_weight_mult(f) * Seasons.fish_mult(f, GameState.current_region.id, TimeManager.is_night()), TimeManager.WEIGHT_CAP)
		if f.element == Element.Type.VOID and GameState.power_active(&"rift_cast"):
			w *= 2.0
		w *= origin_bite_mult(f) * bait_weight_mult(f)
		if current_spot != null:
			if f.id in current_spot.favored_fish:
				w *= 3.0
			if f.element in current_spot.favored_elements:
				w *= 1.5
			if current_spot.has_debuff() and f.rarity >= Rarity.Type.RARE:
				w *= 1.5  # risky spots pay off: +50% weight for Rare and above
		if f.id in seen:
			w *= SIGHTED_MULT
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
		bite_time_left = Rarity.HOOK_WINDOW[current_fish.rarity] + GameState.hook_window_bonus() + TimeManager.hook_bonus(current_fish) - hook_penalty()
		if not cue_hidden():
			bite_started.emit(current_fish.element)
		if Progress.has_skill(&"sense_2"):
			var line := "You sense a %s fish." % Element.name_of(current_fish.element)
			if Progress.has_skill(&"sense_3") and current_variant != &"standard":
				line = "You sense a %s %s!" % [FishDatabase.get_variant(current_variant).display_name, Element.name_of(current_fish.element)]
			notice.emit(line)
		_set_state(State.BITE)


func bait_effect() -> StringName:
	return (_cast_bait["bait"] as BaitData).effect if not _cast_bait.is_empty() else &""


func bait_strength() -> float:
	return float(_cast_bait["strength"]) if not _cast_bait.is_empty() else 0.0


## How much the attached bait changes this fish's chance to bite.
func bait_weight_mult(f: FishData) -> float:
	var s := bait_strength()
	match bait_effect():
		&"shrimp":
			return 1.0 + 0.2 * s if f.rarity <= Rarity.Type.UNCOMMON else 1.0
		&"element":
			return 1.0 + s if f.has_element((_cast_bait["bait"] as BaitData).element) else 1.0
		&"rare":
			return 1.0 + 0.3 * s if f.rarity >= Rarity.Type.RARE else 1.0
	return 1.0


## Dark water: hook window -0.1 s (half that in daylight).
func hook_penalty() -> float:
	if debuff_id != &"dark_water":
		return 0.0
	var glow := (1.0 - bait_strength()) if bait_effect() == &"glow" else 1.0  # full Glow bug: none; half strength: half
	return glow * (0.05 if TimeManager.period() in [TimeManager.Period.DAWN, TimeManager.Period.DAY] else 0.1)


## Thick fog hides the bite cue: no ring, no sound, no prompt.
func cue_hidden() -> bool:
	return debuff_id == &"thick_fog"


## Stamina after spot buffs: Fire +15% in heat, Ice +15% in frost, Void +20% in void pull.
func stamina_of(f: FishData) -> float:
	var m := 1.0
	if (debuff_id == &"scorching_heat" and f.has_element(Element.Type.FIRE)) \
			or (debuff_id == &"frostbite" and f.has_element(Element.Type.ICE)):
		m = 1.15
	elif debuff_id == &"void_pull" and f.has_element(Element.Type.VOID):
		m = 1.2
	return minf(1.0, f.stamina * m)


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
	_static_t = 0.0
	matchup = GameState.reel_multiplier(current_fish)
	overpowered = current_fish.rarity > GameState.rod.max_rarity
	var vd := FishDatabase.roll_variant(current_fish, GameState.luck(), TimeManager.period() == TimeManager.Period.NIGHT, randf(), (3.0 if debuff_id == &"dark_water" else 1.0) * (1.0 + bait_strength() if bait_effect() == &"glow" else 1.0), 1.0 + 2.0 * bait_strength() if bait_effect() == &"golden" else 1.0, Seasons.giant_mult(GameState.current_region.id))
	if forced_variant != &"":
		vd = FishDatabase.get_variant(forced_variant)
	current_variant = vd.id
	current_extra = -1
	if vd.id == &"prismatic":
		var options: Array[int] = []
		for e in Element.NAMES.size():
			if e not in current_fish.elements():
				options.append(e)
		current_extra = options.pick_random()
	pulse_warning = false
	wave_warning = false
	_wave_in = randf_range(1.5, 2.5)
	reel_status = &""
	_status_t = 0.0
	_status_next = randf_range(2.5, 5.0)
	_jolt_t = 0.0
	_jolt_center = 0.5
	_jolt_target = 0.5
	zone_center = _zone_center(0.0, 0.0)
	reel_started.emit(current_fish)
	_set_state(State.REELING)


## Extra tension from the storm swell this frame. `_wave_in` counts down to the
## next wave; while it is negative the wave is breaking.
func _storm_wave(delta: float) -> float:
	if not Sea.storming():
		wave_warning = false
		return 0.0
	_wave_in -= delta
	wave_warning = _wave_in > 0.0 and _wave_in <= WAVE_WARNING
	if _wave_in > 0.0:
		return 0.0
	if _wave_in <= -WAVE_LENGTH:
		_wave_in = randf_range(2.2, 3.8)
	return WAVE_PULL / WAVE_LENGTH * delta


func _tick_reeling(delta: float) -> void:
	_reel_t += delta
	_step_status(delta)
	zone_center = _zone_center(_reel_t, delta)

	# Ice freezes the reel (input ignored); Void reverses the controls.
	var holding := not input_locked and Input.is_action_pressed("action")
	if reel_status == &"reversed":
		holding = not holding
	var pull := 0.0
	if reel_status != &"frozen":
		pull = (TENSION_RISE if holding else -TENSION_FALL) * delta
	pull += _heat_pulse(delta) * Progress.spike_mult()
	if debuff_id == &"scorching_heat":
		pull += 0.06 * delta  # the marker drifts upward in the heat
	pull += _static_jolt(delta) * Progress.spike_mult()
	pull += _storm_wave(delta) * Progress.spike_mult()
	tension = clampf(tension + pull, 0.0, 1.0)

	var rate := delta / Rarity.REEL_TIME[current_fish.rarity]
	if overpowered:
		tension = minf(1.0, tension + 3.0 * delta)  # too strong for the rod: the line goes at once
	if absf(tension - zone_center) <= zone_half():
		progress += rate / Quests.reel_difficulty() * matchup * GameState.reel_speed() * FishDatabase.get_variant(current_variant).reel_mult * (0.8 if debuff_id == &"frostbite" else 1.0)
	else:
		progress -= rate * OFF_ZONE_DRAIN * GameState.difficulty_drain_mult() * (STORM_DRAIN if Sea.storming() else 1.0)

	_warn_t -= delta
	if strain > 0.0 and _warn_t <= 0.0:
		_warn_t = 0.22
		Audio.play(&"warn", 1.0 + strain / snap_time() * 0.6, -4.0)
	if tension >= SNAP_LEVEL:
		strain += delta
	else:
		strain = maxf(0.0, strain - delta * 0.5)
	if tension <= SLACK_LEVEL:
		slack += delta
	else:
		slack = maxf(0.0, slack - delta * 0.5)

	if strain >= snap_time():
		if Progress.has_skill(&"line_3") and not _line_saved and not overpowered:
			_line_saved = true  # Spare line: the line holds once per cast
			strain = 0.0
			tension = 0.7
			notice.emit("Your spare line held!")
		else:
			_lose("The line snapped!")
	elif slack >= SLACK_TIME * (1.1 if GameState.origin() == &"dockhand" else 1.0):
		_lose("The line went slack. It escaped!")
	elif progress <= 0.0:
		_lose("The fish escaped!")
	elif progress >= 1.0:
		_land()


## Ice fish randomly freeze your reel for a second; Void fish briefly reverse
## your controls. Each status starts at a random moment every few seconds.
func _step_status(delta: float) -> void:
	var kinds: Array[StringName] = []
	if current_fish.has_pattern(&"cold_snap"):
		kinds.append(&"frozen")
	if current_fish.has_pattern(&"rift"):
		kinds.append(&"reversed")
	if debuff_id == &"void_pull":
		kinds.append(&"reversed")  # in a void pull every fish can reverse your controls
	var kind: StringName = kinds.pick_random() if not kinds.is_empty() else &""
	if kind == &"":
		return
	if reel_status != &"":
		_status_t -= delta
		if _status_t <= 0.0:
			reel_status = &""
			_status_next = randf_range(3.0, 6.0) * (0.5 if debuff_id == &"void_pull" else 1.0)
	else:
		_status_next -= delta
		if _status_next <= 0.0:
			reel_status = kind
			_status_t = STATUS_TIME


## Static field: a random line jolt every 8 s (every 5 s when the fish is Lightning).
func _static_jolt(delta: float) -> float:
	if debuff_id != &"static_field":
		return 0.0
	_static_t += delta
	var period := 5.0 if current_fish.has_element(Element.Type.LIGHTNING) else 8.0
	if _static_t < period:
		return 0.0
	_static_t = 0.0
	return randf_range(0.12, 0.2) * (1.0 if randf() < 0.5 else -1.0) * GameState.spike_mult()


## Fire fish: every HEAT_PERIOD seconds a short heat pulse spikes line tension
## (flashing a warning just before). Returns the tension kick for this frame.
func _heat_pulse(delta: float) -> float:
	pulse_warning = false
	if not current_fish.has_pattern(&"heat_pulse") or _reel_t < HEAT_PERIOD - HEAT_WARNING:
		return 0.0
	var cycle := fmod(_reel_t, HEAT_PERIOD)
	pulse_warning = cycle > HEAT_PERIOD - HEAT_WARNING or cycle < HEAT_PULSE_TIME
	if _reel_t >= HEAT_PERIOD and cycle < HEAT_PULSE_TIME:
		var kick := 0.5 + 0.2 * stamina_of(current_fish)
		kick *= GameState.spike_mult()  # Frost Line, Plasma Line
		return kick * delta / HEAT_PULSE_TIME
	return 0.0


## Where the fish drags the safe zone (0 = low tension, 1 = high tension), by
## the element behavior in the GDD table:
##   smooth_run (Water)  long smooth runs, wide swings
##   heat_pulse (Fire)   gentle drift + tension spikes (see _heat_pulse)
##   cold_snap  (Ice)    gentle drift + random reel freezes (see _step_status)
##   stoic      (Earth)  tiny, slow movements (the fight is long: high stamina)
##   erratic    (Lightning) jumps to a new spot every 1-2 seconds
##   poison     (Toxic)  drift while the safe zone shrinks (see zone_half)
##   rift       (Void)   gentle drift + brief reversed controls
func _zone_center(t: float, delta: float) -> float:
	var speed := 1.0 + 0.12 * float(current_fish.rarity)
	var amp := 0.18 + 0.12 * stamina_of(current_fish)
	if GameState.power_active(&"bedrock"):
		amp *= 0.85  # Earth: Bedrock Stance
	if debuff_id == &"heavy_current" and current_fish.has_element(Element.Type.WATER):
		amp *= 1.2  # Water fish run 20% farther in a heavy current
	var c := 0.5
	match current_fish.pull_pattern:
		&"smooth_run":
			c += amp * sin(t * 0.9 * speed + _phase) + 0.06 * sin(t * 2.3 * speed + _phase * 1.7)
		&"stoic":
			c += 0.1 * sin(t * 0.5 * speed + _phase)
		&"erratic":
			_jolt_t -= delta
			if _jolt_t <= 0.0:
				_jolt_t = randf_range(1.0, 2.0)
				_jolt_target = randf_range(0.22, 0.78)
			_jolt_center = move_toward(_jolt_center, _jolt_target, 0.9 * speed * delta)
			c = _jolt_center
		_:  # heat_pulse, cold_snap, poison, rift, steady
			c += 0.15 * sin(t * 1.4 * speed + _phase)
	return clampf(c, ZONE_HALF + 0.02, 1.0 - ZONE_HALF - 0.02)


func _land() -> void:
	pulse_warning = false
	reel_status = &""
	fish_landed.emit(current_fish)
	GameState.next_variant = current_variant
	GameState.next_extra_element = current_extra
	GameState.fish_caught.emit(current_fish)
	if current_fish.rarity >= Rarity.Type.MYTHIC:
		_player.shake(5.0, 0.8)
	elif current_fish.rarity >= Rarity.Type.LEGENDARY:
		_player.shake(4.0, 0.5)
	elif current_fish.rarity >= Rarity.Type.EPIC:
		_player.shake(2.0, 0.3)
	_result_t = RESULT_TIME
	_set_state(State.RESULT)


func _lose(reason: String) -> void:
	if overpowered:
		reason = "Too strong for your rod! The line snapped."
	if reason.begins_with("The line snapped") or overpowered:
		Audio.play(&"snap")
		_player.shake(3.0, 0.3)
	else:
		Audio.play(&"escape")
	pulse_warning = false
	reel_status = &""
	fish_lost.emit(reason)
	_result_t = RESULT_TIME
	_set_state(State.RESULT)


# --- Drawing -----------------------------------------------------------------

## Where the rod is held: beside the body when facing up or down, so it shows.
## Which body animation the fishing calls for: ["cast" or "reel", frame], or
## [] to stand. There is art for facing down, left and right.
func pose() -> Array:
	match state:
		State.CHARGING:
			return ["cast", mini(int(_pose_t * 8.0), 3)]  # wind up, then hold
		State.FLIGHT:
			return ["cast", 4 + clampi(int(_flight_t * 4.0), 0, 3)]
		State.WAITING, State.BITE:
			return ["cast", 7]
		State.REELING:
			return ["reel", int(_pose_t * 8.0)]
	return []


## Where the hands are in each cast frame, and which way the rod points from
## them (facing right; left mirrors it).
const HANDS_SIDE: Array[Vector2] = [Vector2(2, -12), Vector2(-11, -21), Vector2(-12, -25), Vector2(-6, -31),
		Vector2(3, -25), Vector2(8, -16), Vector2(9, -15), Vector2(9, -15)]
const ROD_SIDE: Array[Vector2] = [Vector2(12, -14), Vector2(-16, -6), Vector2(-14, -10), Vector2(-16, -3),
		Vector2(3, -18), Vector2(13, -13), Vector2(14, -12), Vector2(14, -12)]
const HANDS_DOWN: Array[Vector2] = [Vector2(7, -12), Vector2(10, -16), Vector2(13, -20), Vector2(12, -25),
		Vector2(5, -23), Vector2(2, -16), Vector2(2, -14), Vector2(2, -14)]
const ROD_DOWN: Array[Vector2] = [Vector2(6, -14), Vector2(6, -16), Vector2(2, -18), Vector2(-5, -17),
		Vector2(8, -15), Vector2(11, -12), Vector2(12, -11), Vector2(12, -11)]


## [hand, tip] of the rod for this moment.
func _rod_line() -> Array[Vector2]:
	var line := _rod_line_still()
	if _player.aboard != null:  # the rod moves with the boat
		var ride := Vector2(0, Sea.bob(_player.global_position))
		return [line[0] + ride, line[1] + ride]
	return line


func _rod_line_still() -> Array[Vector2]:
	var f := _player.facing
	var now := pose()
	if not now.is_empty() and f != Vector2.UP and Art.texture("player_default_cast_down") != null \
			and _player.aboard == null:
		var i: int = 7 if now[0] == "reel" else now[1]
		var flip := Vector2(-1.0 if f.x < 0.0 else 1.0, 1.0)
		var held: Vector2 = HANDS_DOWN[i] if f.x == 0.0 else HANDS_SIDE[i] * flip
		var along: Vector2 = ROD_DOWN[i] if f.x == 0.0 else ROD_SIDE[i] * flip
		return [held, held + along]
	var at := Vector2(7.0 if f.x == 0.0 else f.x * 6.0, -12.0)
	return [at, at + Vector2(6.0 if f.x == 0.0 else f.x * 12.0, -14.0 + f.y * 4.0)]


func _rod_hand() -> Vector2:
	return _rod_line()[0]


func _rod_tip() -> Vector2:
	return _rod_line()[1]


func _bobber_pos() -> Vector2:
	if state == State.FLIGHT:
		var t := clampf(_flight_t, 0.0, 1.0)
		return _rod_tip().lerp(_target, t) + Vector2(0, -sin(t * PI) * 20.0)
	# Afloat: it rides the swell, and tosses about in a storm.
	var ride := Vector2(0, Sea.bob(to_global(_target)) * 1.2 if is_inside_tree() else 0.0)
	match state:
		State.REELING:
			# The bobber is drawn in towards the shore but never onto dry land.
			return _target.lerp(_rod_tip(), progress * 0.85 * _reel_reach()) + ride + Vector2(0, sin(_clock * 6.0) * 0.8)
		State.BITE:
			return _target + ride + Vector2(sin(_clock * 40.0) * 0.8, 2.0)
	return _target + ride + Vector2(0, sin(_clock * 3.0) * 0.8)


## How far along the line from the bobber to the rod tip is still water (0..1).
func _reel_reach() -> float:
	var map := _get_map()
	if map == null:
		return 1.0
	var best := 0.0
	for i in range(1, 13):
		var t := float(i) / 12.0
		if map.depth_at(to_global(_target.lerp(_rod_tip(), t))) >= 0:
			best = t
		else:
			break
	return best


## The equipped rod's sprite (drawn handle bottom-left, tip top-right) turned
## and scaled so it runs from the hand to the rod tip; a plain line without it.
func _draw_rod(hand: Vector2, tip: Vector2, rod_el: int) -> void:
	var tex := Art.texture("rod_%s" % GameState.rod.id)
	var tint := Element.color_of(rod_el) if rod_el != Element.NONE else Color("#b98a52")
	if tex == null:
		draw_line(hand, tip, tint, 2.0)
		return
	var side := float(tex.get_width())
	var diagonal := Vector2(side - 4.0, -(side - 4.0))
	var along := tip - hand
	var flip := -1.0 if along.x < 0.0 else 1.0
	var scale_by := along.length() / diagonal.length() * 1.15
	var turn := along.angle() - Vector2(diagonal.x * flip, diagonal.y).angle()
	draw_set_transform(hand, turn, Vector2(scale_by * flip, scale_by))
	draw_texture(tex, Vector2(-2.0, -side + 2.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if rod_el != Element.NONE:
		draw_circle(tip, 1.5, tint)


## One frame of a water effect, standing on `at` (or centred on it). False if
## there is no sprite, so the caller can draw its own.
func _effect(sprite: String, index: int, at: Vector2, scale_by: float, centred: bool) -> bool:
	var tex := Art.frame(sprite, index)
	if tex == null:
		return false
	var size := tex.get_size() * scale_by
	draw_texture_rect(tex, Rect2(at - Vector2(size.x / 2.0, size.y / 2.0 if centred else size.y), size), false)
	return true


func _draw_splash() -> void:
	if _splash_t <= 0.0:
		return
	var sp := 1.0 - _splash_t / 0.5
	if _effect("effect_splash", int(sp * 4.0), _splash_at + Vector2(0, 5), 0.85, false):
		return
	draw_arc(_splash_at + Vector2(0, 1), 2.0 + sp * 9.0, 0.0, TAU, 16, Color(1, 1, 1, 0.8 * (1.0 - sp)), 1.0)
	for i in 7:
		var ang := TAU * float(i) / 7.0
		var dpos := _splash_at + Vector2(cos(ang) * sp * 8.0, -sin(sp * PI) * 9.0 * (0.6 + 0.4 * sin(i * 2.1)) + 1.0)
		draw_circle(dpos, 1.0, Color(0.85, 0.95, 1.0, 1.0 - sp))


func _draw() -> void:
	if _player == null:
		return
	if state == State.IDLE:
		return
	var f := _player.facing
	var hand := _rod_hand()
	var tip := _rod_tip()
	var rod_el := GameState.effective_rod_element()
	_draw_rod(hand, tip, rod_el)

	if state == State.CHARGING:
		var aim := _cast_target()
		var ok := _get_map() != null and _get_map().depth_at(to_global(aim)) >= 0
		var c := Color(0.5, 1.0, 0.6, 0.9) if ok else Color(1.0, 0.4, 0.4, 0.9)
		draw_arc(aim, 3.0 + sin(_clock * 8.0), 0.0, TAU, 16, c, 1.0)
		return
	if state == State.RESULT:
		_draw_splash()
		return

	var b := _bobber_pos()
	# Water rings around a resting bobber, and a splash when it lands.
	if state == State.WAITING:
		if not _effect("effect_ripple", int(fmod(_clock, 1.6) * 2.5), b + Vector2(0, 2), 0.7, true):
			var rp := fmod(_clock, 1.6) / 1.6
			draw_arc(_target + Vector2(0, 1), 2.0 + rp * 7.0, 0.0, TAU, 16, Color(1, 1, 1, 0.45 * (1.0 - rp)), 1.0)
		if fmod(_clock, 4.0) < 0.8:  # something stirs below
			_effect("effect_bubbles", int(fmod(_clock, 4.0) * 5.0), _target + Vector2(9, 3), 0.6, true)
	_draw_splash()
	if state == State.BITE and not cue_hidden():  # the strike: a burst, then churning water
		var frame := int(_bite_t * 10.0)
		_effect("effect_bite", frame if frame < 4 else 1 + frame % 3, b + Vector2(0, 5), 0.8, false)
	if state == State.REELING:
		_effect("effect_bite", 1 + int(_clock * 8.0) % 3, b + Vector2(0, 5), 0.55, false)
		_effect("effect_bubbles", int(_clock * 6.0) % 4, b + Vector2(-8, 2), 0.6, true)
	draw_line(tip, b, Color(0.95, 0.95, 0.85, 0.9), 1.0)
	var bobber := Art.texture("item_bobber")
	if bobber != null:
		draw_texture_rect(bobber, Rect2(b - Vector2(5, 6), Vector2(10, 10)), false)
	else:
		draw_circle(b, 2.0, Color.WHITE)
		draw_circle(b + Vector2(0, -1), 1.0, Color("#e8573a"))

	if state == State.BITE and not cue_hidden():
		# Bite cue: pulsing ring and sparks in the fish's element color.
		var c := Element.color_of(current_fish.element)
		if current_fish.is_dual() and fmod(_clock, 0.6) > 0.3:
			c = Element.color_of(current_fish.element2)
		var hook := Art.texture("item_hook")
		if hook != null:  # hook it now!
			draw_texture_rect(hook, Rect2(b + Vector2(-7, -20 - absf(sin(_clock * 8.0)) * 3.0), Vector2(14, 14)), false)
		var p := fmod(_clock * 3.0, 1.0)
		draw_arc(b, 3.0 + p * 8.0, 0.0, TAU, 20, Color(c, 1.0 - p), 1.0)
		for i in 6:
			var ang := TAU * float(i) / 6.0 + _clock * 2.0
			draw_circle(b + Vector2.from_angle(ang) * (4.0 + p * 7.0), 1.0, Color(c, 1.0 - p))
