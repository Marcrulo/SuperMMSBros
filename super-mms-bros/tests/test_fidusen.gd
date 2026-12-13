extends GutTest
## Fidusen's specials (docs/specs/characters/fidusen.md#fidusen--banana-book-vine). P1 is Fidusen; scripted
## [idle, special] starts a special on step 2, so frame N of it is step N + 1 (peel on step 9, book
## on step 11, the vine's choice on step 7). Main platform top y 192 (x 96…384, ledges at its
## corners); left platform top y 150 (x 132…204).

const MATCH_SCENE := preload("res://match/match.tscn")
const FIDUSEN := "slot_13"

var _match: Match
var _p1: Fighter
var _p2: Fighter
var _saved_ids: Array[String] = []


func before_each() -> void:
	_saved_ids = [Game.character_id, Game.p2_character_id]
	Game.character_id = FIDUSEN
	Game.p2_character_id = "slot_09"
	_match = MATCH_SCENE.instantiate()
	_match.auto_step = false
	_match.countdown_ticks = 0
	add_child_autofree(_match)
	_p1 = _match.get_fighter(0)
	_p2 = _match.get_fighter(1)


func after_each() -> void:
	Game.character_id = _saved_ids[0]
	Game.p2_character_id = _saved_ids[1]


func _place(p1_at: Vector2, p2_at: Vector2, p1_inputs: Array[FighterInput],
		p2_inputs: Array[FighterInput] = []) -> void:
	_p1.spawn_at(p1_at, 1)
	_p2.spawn_at(p2_at, -1)
	_match.set_controller(0, ScriptedController.new(p1_inputs))
	_match.set_controller(1, ScriptedController.new(p2_inputs))
	await wait_physics_frames(1)


func _steps(count: int) -> void:
	for i in count:
		_match.step()


## [idle, special in `direction`, `gap` idle ticks] × times.
func _special(direction: String, times := 1, gap := 30) -> Array[FighterInput]:
	var inputs: Array[FighterInput] = []
	for i in times:
		var special := FighterInput.new()
		special.special_pressed = true
		special.special_held = true
		match direction:
			"down":
				special.down_held = true
			"up":
				special.up_held = true
			"side":
				special.move_x = 1.0
		inputs.append(FighterInput.new())
		inputs.append(special)
		for j in gap:
			inputs.append(FighterInput.new())
	return inputs


func _walk(ticks: int, x: float, idle_first := 0) -> Array[FighterInput]:
	var inputs: Array[FighterInput] = []
	for i in idle_first:
		inputs.append(FighterInput.new())
	for i in ticks:
		var walk := FighterInput.new()
		walk.move_x = x
		inputs.append(walk)
	return inputs


# --- Data -----------------------------------------------------------------------------------------


func test_fidusen_has_his_own_specials() -> void:
	var defaults := (load("res://fighter/default_stats.tres") as FighterStats).moveset
	var moves := _p1.stats.moveset
	for name in ["neutral_special", "down_special", "side_special", "up_special"]:
		assert_ne(moves.get(name), defaults.get(name), name)
	for name in ["jab", "side_tilt", "neutral_air"]:
		assert_eq(moves.get(name), defaults.get(name), name)
	var peel := moves.down_special.ability as PeelData
	assert_eq([peel.max_out, peel.lifetime, peel.trip_frames], [3, 600, 45])
	assert_eq([peel.damage, peel.fall_speed, peel.size], [3.0, 300.0, Vector2(12, 4)])
	var book := moves.neutral_special
	var book_data := book.ability as BookData
	assert_eq([book_data.angle_deg, book_data.gravity, book.damage], [25.0, 700.0, 7.0])
	assert_eq([book.startup, book.recovery, book.projectile_speed], [10, 12, 240.0])
	var pounce := moves.side_special.ability as PounceData
	assert_eq([moves.side_special.startup, pounce.leap_up, pounce.leap_gravity], [8, 185.0, 900.0])
	assert_eq([pounce.leap_speed, pounce.min_speed, pounce.max_speed, pounce.aim_range],
			[210.0, 100.0, 240.0, 110.0])
	assert_eq([pounce.leap_frames, pounce.landing_frames, pounce.cling_frames, pounce.strike_frame],
			[28, 24, 24, 10])
	var strike := pounce.strike_hit
	assert_eq([strike.damage, strike.base_knockback, strike.knockback_growth, strike.angle_deg],
			[11.0, 230.0, 1.9, 40.0])
	var vine := moves.up_special.ability as VineData
	assert_eq([vine.length, vine.swing_degrees, vine.swing_frames], [170.0, 60.0, 30])
	assert_eq([vine.ledge_range, vine.pull_frames], [150.0, 12])


func test_fidusen_is_light_and_quick() -> void:
	var stats := _p1.stats
	var defaults := load("res://fighter/default_stats.tres") as FighterStats
	assert_ne(stats, defaults, "his own stats")
	assert_eq(stats.weight, 0.85)
	assert_eq([stats.run_speed, stats.dash_speed, stats.sprint_speed], [130.0, 220.0, 195.0])
	assert_eq([stats.ground_accel, stats.air_speed, stats.air_accel], [1800.0, 120.0, 600.0])
	assert_eq([stats.gravity, stats.max_fall_speed, stats.jump_velocity],
			[defaults.gravity, defaults.max_fall_speed, defaults.jump_velocity], "no floatier")
	assert_eq(_p2.stats.weight, 1.0, "the opponent keeps the default weight")


func test_fidusen_flies_further_from_the_same_hit() -> void:
	await _place(Vector2(240, 192), Vector2(300, 192), [])
	var jab := _p2.stats.moveset.jab
	_p1.take_hit(jab, 1, 230.0)
	_p2.take_hit(jab, 1, 290.0)
	assert_almost_eq(_p1.velocity.length(), _p2.velocity.length() / 0.85, 0.01)


func test_floor_below_with_platforms() -> void:
	var stage := _match.get_node("Stage") as Stage
	assert_eq(stage.floor_below(Vector2(160, 100), true), 150.0, "left platform")
	assert_eq(stage.floor_below(Vector2(160, 100)), 192.0, "main platform only")
	assert_eq(stage.floor_below(Vector2(240, 100), true), 108.0, "top platform")


# --- Banana peel ----------------------------------------------------------------------------------


func test_peel_drops_at_his_feet() -> void:
	await _place(Vector2(150, 192), Vector2(380, 192), _special("down"))
	_steps(8)
	assert_eq(_peels().size(), 0, "not before frame 8")
	_steps(1)
	assert_eq(_peels().size(), 1)
	var peel := _peels()[0]
	assert_eq(peel.owner_index, 0)
	assert_almost_eq(peel.global_position, Vector2(158, 192), Vector2(2.1, 0.5))
	assert_true(peel.landed)


func test_peel_falls_to_the_platform_below() -> void:
	await _place(Vector2(160, 80), Vector2(380, 192), _special("down"))
	_steps(9)
	var peel := _peels()[0]
	assert_false(peel.landed)
	_steps(30)
	assert_true(peel.landed)
	assert_eq(peel.global_position.y, 150.0, "on the left platform")


func test_peel_without_floor_falls_away() -> void:
	await _place(Vector2(60, 100), Vector2(380, 192), _special("down"))
	_steps(9)
	assert_eq(_peels().size(), 1)
	_steps(60)
	assert_eq(_peels().size(), 0)


func test_at_most_three_peels() -> void:
	await _place(Vector2(150, 192), Vector2(380, 192), _special("down", 4, 25))
	_steps(9)
	var first := _peels()[0]
	_steps(27 * 3)
	assert_eq(_peels().size(), 3)
	assert_false(first in _peels(), "the oldest is gone")


func test_peels_last_ten_seconds() -> void:
	await _place(Vector2(150, 192), Vector2(380, 192), _special("down"))
	_steps(9 + 598)
	assert_eq(_peels().size(), 1)
	_steps(2)
	assert_eq(_peels().size(), 0)


func test_walking_onto_a_peel_trips() -> void:
	watch_signals(_match)
	await _place(Vector2(150, 192), Vector2(200, 192), _special("down"), _walk(60, -1.0, 12))
	var tripped_at := -1
	for i in 60:
		_match.step()
		if _p2.state == Fighter.State.TRIPPED:
			tripped_at = i
			break
	assert_gt(tripped_at, 0, "P2 slipped")
	assert_eq(_p2.percent, 3.0)
	assert_eq(_p2.velocity.x, 0.0, "no launch")
	assert_eq(_peels().size(), 0, "the peel is used up")
	assert_signal_emitted(_match, "fighter_hit")
	assert_eq(_p2.get_hurtbox_rect().size.y, 15.0, "lying low")
	_steps(44)
	assert_eq(_p2.state, Fighter.State.TRIPPED, "45 ticks on the floor")
	_steps(2)
	assert_ne(_p2.state, Fighter.State.TRIPPED)


func test_fidusen_never_trips_on_his_own_peel() -> void:
	var inputs := _special("down", 1, 0)
	inputs.append_array(_walk(30, 1.0))
	await _place(Vector2(150, 192), Vector2(380, 192), inputs)
	for i in 40:
		_match.step()
		assert_ne(_p1.state, Fighter.State.TRIPPED)
	assert_eq(_peels().size(), 1)


func test_a_tripped_fighter_can_be_hit() -> void:
	await _place(Vector2(150, 192), Vector2(200, 192), _special("down"), _walk(60, -1.0, 12))
	for i in 60:
		_match.step()
		if _p2.state == Fighter.State.TRIPPED:
			break
	_p2.take_hit(_p1.stats.moveset.jab, -1, 150.0)
	assert_eq(_p2.state, Fighter.State.HITSTUN)


# --- Book (neutral special) ---------------------------------------------------------------------


func test_book_arcs_and_lands() -> void:
	await _place(Vector2(150, 192), Vector2(380, 192), _special("neutral"))
	_steps(11)
	assert_eq(_books().size(), 1)
	var book := _books()[0]
	assert_almost_eq(book.global_position, Vector2(164, 176), Vector2(4.1, 0.01))
	var start_y := book.global_position.y
	_steps(3)
	assert_lt(book.global_position.y, start_y, "thrown upward")
	_steps(15)
	assert_gt(book.global_position.y, start_y, "then falling")
	_steps(9)
	assert_eq(_books().size(), 0, "landed on the floor")
	assert_eq(_p2.percent, 0.0)
	assert_eq(_match.get_projectiles().size(), 0, "a book, not the default projectile")


## Thrown in the air left of the stage, the book comes down over the left platform (x 132…204,
## top y 150) and falls on past it instead of landing on it.
func test_book_goes_through_platforms() -> void:
	await _place(Vector2(10, 100), Vector2(300, 192), _special("neutral"))
	_steps(11)
	var book := _books()[0]
	var past_platform := false
	for i in 40:
		_match.step()
		if _books().is_empty():
			break
		past_platform = past_platform or book.global_position.y > 152.0
	assert_true(past_platform, "fell past the platform top")


func test_book_hits() -> void:
	await _place(Vector2(150, 192), Vector2(220, 192), _special("neutral"))
	_steps(30)
	assert_eq(_p2.percent, 7.0)
	assert_eq(_books().size(), 0, "gone on the hit")


func test_no_second_book_within_the_throw_cooldown() -> void:
	# The second B comes on step 29, after the first throw (22 frames) and before the book lands.
	await _place(Vector2(150, 192), Vector2(400, 192), _special("neutral", 2, 25))
	_steps(30)
	assert_eq(_books().size(), 1)
	assert_ne(_p1.move, &"book_throw", "no second throw within 40 ticks of the first")
	assert_eq(_p1.state, Fighter.State.IDLE)


func test_a_second_book_after_the_cooldown() -> void:
	await _place(Vector2(150, 192), Vector2(400, 192), _special("neutral", 2, 50))
	assert_eq(_seen(Book, 80), 2, "B throws again 40 ticks after the first throw")


func test_no_charge_on_b() -> void:
	await _place(Vector2(150, 192), Vector2(400, 192), _special("neutral"))
	_steps(2)
	assert_eq(_p1.move, &"book_throw")
	_steps(22)
	assert_eq(_p1.move, Fighter.NO_MOVE, "22 frames, then free")


# --- Pounce (side special) ------------------------------------------------------------------------


func test_pounce_with_no_one_ahead_leaps_and_lands() -> void:
	await _place(Vector2(150, 192), Vector2(100, 192), _special("side", 1, 60))
	_steps(8)
	assert_eq(_p1.move, &"pounce")
	assert_almost_eq(_p1.global_position.x, 150.0, 0.01, "crouched, not moving")
	_steps(2)
	assert_almost_eq(_p1.velocity.x, 210.0, 0.01, "leaping at leap_speed")
	assert_lt(_p1.velocity.y, 0.0, "upward")
	assert_false(_p1.is_on_floor())
	var landed := false
	for i in 40:
		_match.step()
		if _p1.is_on_floor():
			landed = true
			break
	assert_true(landed)
	var moved := _p1.global_position.x - 150.0
	assert_between(moved, 75.0, 100.0, "about an 85 px leap")
	assert_eq(_p1.move, &"pounce", "landing lag")
	_steps(25)
	assert_eq(_p1.state, Fighter.State.IDLE)
	assert_eq(_match.get_projectiles().size(), 0, "no projectile")
	assert_eq(_p2.percent, 0.0)


func test_pounce_aims_at_the_opponent_ahead() -> void:
	await _place(Vector2(150, 192), Vector2(190, 192), _special("side"))
	_steps(10)
	assert_almost_eq(_p1.velocity.x, 40.0 / (185.0 / 900.0), 0.5, "reaches them at the top of the arc")


func test_pounce_speed_is_capped() -> void:
	await _place(Vector2(150, 192), Vector2(250, 192), _special("side"))
	_steps(10)
	assert_almost_eq(_p1.velocity.x, 240.0, 0.01)


func test_pounce_latches_on_and_strikes() -> void:
	await _place(Vector2(150, 192), Vector2(200, 192), _special("side", 1, 60))
	var caught_at := -1
	for i in 40:
		_match.step()
		if _p1.move == &"pounce_cling":
			caught_at = i
			break
	assert_gt(caught_at, 0, "caught them")
	assert_eq(_p2.state, Fighter.State.HELD)
	assert_false(_p1.can_be_hit(), "can't be hit while clinging")
	assert_false(_p2.can_be_hit())
	var held_at := _p2.global_position
	_steps(9)
	assert_eq(_p2.state, Fighter.State.HELD)
	assert_almost_eq(_p2.global_position, held_at, Vector2(0.01, 0.01), "held where caught")
	assert_almost_eq(_p1.global_position, held_at + Vector2(-8, -10), Vector2(0.01, 0.01),
			"hanging on their near side")
	_steps(1)
	assert_eq(_p2.state, Fighter.State.HITSTUN)
	assert_eq(_p2.percent, 11.0)
	assert_gt(_p2.velocity.x, 0.0, "launched the way he faces")
	assert_lt(_p1.velocity.x, 0.0, "kicks off backward")
	assert_lt(_p1.velocity.y, 0.0)
	_steps(15)
	assert_ne(_p1.move, &"pounce_cling", "24 frames, then free")


func test_pounce_grabs_through_a_shield() -> void:
	var shield: Array[FighterInput] = []
	for i in 60:
		var hold := FighterInput.new()
		hold.shield_held = true
		shield.append(hold)
	await _place(Vector2(150, 192), Vector2(200, 192), _special("side", 1, 60), shield)
	var caught := false
	for i in 40:
		_match.step()
		caught = caught or _p1.move == &"pounce_cling"
	assert_true(caught)
	assert_eq(_p2.percent, 11.0)


## Started high in the air with no one ahead: the leap ends in the air (no landing within
## leap_frames), and a second side special before landing does nothing.
func test_pounce_once_per_stay_in_the_air() -> void:
	# The second side special comes on step 49: after the leap, still falling.
	await _place(Vector2(240, 40), Vector2(100, 192), _special("side", 2, 45))
	_steps(46)
	assert_ne(_p1.move, &"pounce", "the leap is over")
	assert_false(_p1.is_on_floor())
	assert_ne(_p1.state, Fighter.State.HELPLESS, "a miss isn't helpless")
	_steps(4)
	assert_false(_p1.is_on_floor(), "still in the air")
	assert_ne(_p1.move, &"pounce", "not again before landing")


# --- Vine -----------------------------------------------------------------------------------------


func test_vine_swings_forward_and_flings() -> void:
	await _place(Vector2(150, 80), Vector2(380, 192), _special("up"))
	_steps(7)
	assert_eq(_p1.move, &"vine_swing")
	var start := _p1.global_position
	assert_almost_eq((_p1.ability(VineAbility) as VineAbility).vine_anchor, start + Vector2(0, -170), Vector2(0.5, 0.5))
	assert_false(_p1.up_special_available)
	_steps(15)
	assert_gt(_p1.global_position.x, start.x + 20.0, "forward")
	assert_lt(_p1.global_position.y, start.y - 5.0, "and up")
	_steps(16)
	assert_eq(_p1.move, &"up_special", "let go")
	assert_almost_eq(_p1.velocity.x, 176.0, 20.0)
	assert_lt(_p1.velocity.y, -200.0)
	for i in 60:
		_match.step()
		if _p1.state == Fighter.State.HELPLESS:
			break
	assert_eq(_p1.state, Fighter.State.HELPLESS)


func test_vine_swings_toward_the_middle_whichever_way_he_faces() -> void:
	# Right of the middle (x 240), facing right: turns and swings left.
	await _place(Vector2(330, 80), Vector2(150, 192), _special("up"))
	_steps(7)
	assert_eq(_p1.move, &"vine_swing")
	assert_eq(_p1.facing, -1, "turned toward the middle")
	var start := _p1.global_position
	_steps(15)
	assert_lt(_p1.global_position.x, start.x - 20.0, "toward the middle")
	_steps(16)
	assert_eq(_p1.move, &"up_special", "let go")
	assert_almost_eq(_p1.velocity.x, -176.0, 20.0)


func test_vine_swings_back_toward_the_stage_from_off_it() -> void:
	# Far off the right side, facing away from the stage (right): swings back toward it.
	await _place(Vector2(530, 270), Vector2(150, 192), _special("up"))
	_steps(7)
	assert_eq(_p1.move, &"vine_swing")
	assert_eq(_p1.facing, -1)


func test_vine_pulls_to_a_nearby_ledge() -> void:
	await _place(Vector2(420, 240), Vector2(150, 192), _special("up"))
	_steps(7)
	assert_eq(_p1.move, &"vine_pull")
	_steps(12)
	assert_eq(_p1.state, Fighter.State.LEDGE)
	assert_eq(_p1.ledge.point, Vector2(384, 192))


func test_a_ledge_too_far_means_a_swing() -> void:
	await _place(Vector2(530, 270), Vector2(150, 192), _special("up"))
	_steps(7)
	assert_eq(_p1.move, &"vine_swing")


## The vine only reaches up to a ledge: never level with his hands, never down.
func test_vine_never_pulls_down_to_a_ledge() -> void:
	await _place(Vector2(420, 200), Vector2(150, 192), _special("up"))
	_steps(7)
	assert_eq(_p1.move, &"vine_swing", "the ledge is below his hands")


func test_vine_never_pulls_level_to_a_ledge() -> void:
	await _place(Vector2(420, 228), Vector2(150, 192), _special("up"))
	_steps(7)
	assert_eq(_p1.move, &"vine_swing", "the ledge is level with his hands")


func test_the_vine_aims_at_least_10_degrees_up() -> void:
	await _place(Vector2(150, 80), Vector2(380, 192), _special("up"))
	assert_eq((_p1.stats.moveset.up_special.ability as VineData).min_aim_degrees, 10.0)


# --- Art ------------------------------------------------------------------------------------------


func test_pounce_strip() -> void:
	assert_eq((load("res://assets/fighters/slot_13/fighter_pounce.png") as Texture2D).get_size(),
		Vector2(320, 64))


func test_peel_and_book_pictures() -> void:
	assert_eq((load("res://assets/fighters/slot_13/peel.png") as Texture2D).get_size(), Vector2(16, 8))
	assert_eq((load("res://assets/fighters/slot_13/projectile.png") as Texture2D).get_size(),
		Vector2(48, 16))


## His books in the match.
func _books() -> Array[Book]:
	var found: Array[Book] = []
	found.assign(_match.get_entities(Book))
	return found


## The banana peels in the match, oldest first.
func _peels() -> Array[Peel]:
	var found: Array[Peel] = []
	found.assign(_match.get_entities(Peel))
	return found


## The distinct entities of `kind` of P1's seen over `steps` steps.
func _seen(kind: Variant, steps: int) -> int:
	var seen := {}
	for i in steps:
		_match.step()
		for entity in _match.get_entities(kind, 0):
			seen[entity] = true
	return seen.size()
