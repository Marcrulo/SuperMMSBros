extends GutTest
## Trine's up special, the coffee splash (docs/specs/characters/trine.md#trine--coffee-splash): she
## flings her coffee up and it splashes above her head (8 / 6 / 14 frames), with no lift and no
## HELPLESS. P1 is Trine, facing right; scripted [idle, Up+B, …] starts it on step 2. Main platform
## top y 192 (x 96…384); left platform x 132…204, top y 150.

const MATCH_SCENE := preload("res://match/match.tscn")
const TRINE := "slot_03"

var _match: Match
var _p1: Fighter
var _p2: Fighter
var _saved_ids: Array[String] = []


func before_each() -> void:
	_saved_ids = [Game.character_id, Game.p2_character_id]
	Game.character_id = TRINE
	Game.p2_character_id = "slot_08"
	_match = MATCH_SCENE.instantiate()
	_match.auto_step = false
	_match.countdown_ticks = 0
	add_child_autofree(_match)
	_p1 = _match.get_fighter(0)
	_p2 = _match.get_fighter(1)


func after_each() -> void:
	Game.character_id = _saved_ids[0]
	Game.p2_character_id = _saved_ids[1]


func _place(p1_at: Vector2, p2_at: Vector2, p1_inputs: Array[FighterInput]) -> void:
	_p1.spawn_at(p1_at, 1)
	_p2.spawn_at(p2_at, -1)
	_match.set_controller(0, ScriptedController.new(p1_inputs))
	_match.set_controller(1, ScriptedController.new([]))
	await wait_physics_frames(1)


func _steps(count: int) -> void:
	for i in count:
		_match.step()


func _up_b() -> FighterInput:
	var press := FighterInput.new()
	press.special_pressed = true
	press.special_held = true
	press.up_held = true
	return press


## [idle, Up+B, then `gap` idle ticks] × times.
func _splash(times := 1, gap := 40) -> Array[FighterInput]:
	var inputs: Array[FighterInput] = []
	for i in times:
		inputs.append(FighterInput.new())
		inputs.append(_up_b())
		for j in gap:
			inputs.append(FighterInput.new())
	return inputs


# --- Data -----------------------------------------------------------------------------------------


func test_the_coffee_splash_matches_the_spec() -> void:
	var splash := _p1.stats.moveset.up_special
	assert_true(splash.ability is SplashData, "Trine's up special is the coffee splash")
	assert_eq([splash.startup, splash.active, splash.recovery], [8, 6, 14])
	assert_eq(splash.hitbox_center, Vector2(12, -48))
	assert_eq(splash.hitbox_size, Vector2(32, 24))
	assert_eq([splash.damage, splash.base_knockback, splash.angle_deg], [10.0, 170.0, 85.0])
	assert_almost_eq(splash.knockback_growth, 0.9, 0.001)
	assert_eq(splash.direction, MoveData.Direction.AWAY)
	assert_null(_p2.stats.moveset.up_special.ability, "Casper keeps the default up special")


# --- On the ground ------------------------------------------------------------------------------


func test_on_the_ground_it_splashes_for_28_frames_and_never_lifts_her() -> void:
	await _place(Vector2(240, 192), Vector2(380, 192), _splash())
	_steps(2)
	assert_eq(_p1.state, Fighter.State.ATTACK)
	assert_eq(_p1.move, &"coffee_splash")
	var y := _p1.global_position.y
	for i in 26:
		_match.step()
		assert_eq(_p1.state, Fighter.State.ATTACK, "still splashing on step %d" % (i + 3))
		assert_almost_eq(_p1.global_position.y, y, 0.01, "she stays on the floor")
	_steps(2)
	assert_ne(_p1.state, Fighter.State.ATTACK, "over after 28 frames")
	assert_true(_p1.up_special_available, "ended standing: available again")


func test_it_hits_a_fighter_above_her_head() -> void:
	# P2 stands on the left platform (top 150), right above her.
	await _place(Vector2(168, 192), Vector2(168, 150), _splash())
	var top := _p2.global_position.y
	for i in 30:
		_match.step()
		top = minf(top, _p2.global_position.y)
	assert_almost_eq(_p2.percent, 10.0, 0.001, "the splash hits once for 10 %")
	assert_lt(top, 140.0, "launched up off the platform")


func test_it_misses_a_fighter_beside_her() -> void:
	await _place(Vector2(240, 192), Vector2(270, 192), _splash())
	_steps(30)
	assert_eq(_p2.percent, 0.0, "nothing in front of her")


# --- In the air -----------------------------------------------------------------------------------


func test_in_the_air_it_never_lifts_her_and_she_is_not_helpless_after() -> void:
	await _place(Vector2(240, -60), Vector2(380, 192), _splash())
	_steps(2)
	assert_eq(_p1.move, &"coffee_splash")
	var ended := false
	for i in 40:
		_match.step()
		assert_gte(_p1.velocity.y, 0.0, "never rises (step %d)" % (i + 3))
		assert_ne(_p1.state, Fighter.State.HELPLESS, "never helpless")
		if _p1.state != Fighter.State.ATTACK:
			ended = true
			assert_eq(_p1.state, Fighter.State.AIR, "free in the air after it")
			break
	assert_true(ended, "the splash ended in the air")


func test_once_per_stay_in_the_air() -> void:
	await _place(Vector2(240, -60), Vector2(380, 192), _splash(2, 28))
	_steps(2)
	assert_eq(_p1.move, &"coffee_splash")
	_steps(29)  # Over on step 30; the second Up+B comes on step 32.
	assert_eq(_p1.state, Fighter.State.AIR, "still falling")
	assert_false(_p1.up_special_available)
	_steps(1)
	assert_ne(_p1.state, Fighter.State.ATTACK, "a second splash in the same air stay does nothing")


func test_landing_mid_splash_she_finishes_it_standing() -> void:
	await _place(Vector2(240, 180), Vector2(380, 192), _splash())
	_steps(12)
	assert_true(_p1.is_on_floor(), "landed during it")
	assert_eq(_p1.state, Fighter.State.ATTACK, "still splashing after landing")
	assert_eq(_p1.move, &"coffee_splash")
	_steps(18)
	assert_ne(_p1.state, Fighter.State.ATTACK)
	assert_true(_p1.up_special_available, "landed: available again")


# --- Drawings -------------------------------------------------------------------------------------


func test_splash_frame_follows_the_spec() -> void:
	var expected := {1: 0, 8: 0, 9: 1, 11: 1, 12: 2, 18: 2, 19: 3, 28: 3}
	for ticks: int in expected:
		assert_eq(SplashAbility.splash_frame(ticks), expected[ticks], "frame %d" % ticks)
