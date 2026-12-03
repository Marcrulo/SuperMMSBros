extends GutTest
## Michael's down special, the camera flash (docs/specs/characters/michael.md#michael-bech--camera-flash):
## bent forward, phone held low and pointing up, the flash (12 / 4 / 20 frames) hits up and in front and dazes for 60
## ticks; no second daze from the flash for 180 ticks. The flash rises from his phone in front. P1 is Michael, facing right; scripted
## [idle, Down+B, …] starts it on step 2. Main platform top y 192 (x 96…384).

const MATCH_SCENE := preload("res://match/match.tscn")
const MICHAEL := "slot_05"

var _match: Match
var _p1: Fighter
var _p2: Fighter
var _saved_ids: Array[String] = []


func before_each() -> void:
	_saved_ids = [Game.character_id, Game.p2_character_id]
	Game.character_id = MICHAEL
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


func _down_b() -> FighterInput:
	var press := FighterInput.new()
	press.special_pressed = true
	press.special_held = true
	press.down_held = true
	return press


## [idle, Down+B, then `gap` idle ticks] × times.
func _flash(times := 1, gap := 40) -> Array[FighterInput]:
	var inputs: Array[FighterInput] = []
	for i in times:
		inputs.append(FighterInput.new())
		inputs.append(_down_b())
		for j in gap:
			inputs.append(FighterInput.new())
	return inputs


# --- Data -----------------------------------------------------------------------------------------


func test_the_camera_flash_matches_the_spec() -> void:
	var flash := _p1.stats.moveset.down_special
	assert_true(flash.ability is FlashData, "Michael's down special is the camera flash")
	assert_eq([flash.startup, flash.active, flash.recovery], [12, 4, 20])
	assert_eq(flash.hitbox_center, Vector2(26, -30))
	assert_eq(flash.hitbox_size, Vector2(44, 56))
	assert_eq([flash.damage, flash.base_knockback, flash.angle_deg], [4.0, 60.0, 80.0])
	assert_almost_eq(flash.knockback_growth, 0.2, 0.001)
	assert_eq(flash.direction, MoveData.Direction.AWAY)
	var numbers := flash.ability as FlashData
	assert_eq([numbers.stun_frames, numbers.stun_immunity_frames], [60, 180])
	assert_null(_p2.stats.moveset.down_special.ability, "Casper keeps the default down special")


# --- The move -------------------------------------------------------------------------------------


func test_on_the_ground_it_lasts_36_frames_in_place() -> void:
	await _place(Vector2(240, 192), Vector2(380, 192), _flash())
	_steps(2)
	assert_eq(_p1.state, Fighter.State.ATTACK)
	assert_eq(_p1.move, FlashAbility.PHASE)
	var at := _p1.global_position
	for i in 34:
		_match.step()
		assert_eq(_p1.state, Fighter.State.ATTACK, "still flashing on step %d" % (i + 3))
	assert_almost_eq(_p1.global_position.y, at.y, 0.01, "stays on the floor")
	_steps(2)
	assert_ne(_p1.state, Fighter.State.ATTACK, "over after 36 frames")


func test_in_the_air_it_flashes_instead_of_diving() -> void:
	await _place(Vector2(240, -60), Vector2(380, 192), _flash())
	_steps(2)
	assert_eq(_p1.move, FlashAbility.PHASE, "no dive")
	var ended := false
	for i in 40:
		_match.step()
		assert_lt(_p1.velocity.y, 300.0, "falls normally, no dive (step %d)" % (i + 3))
		if _p1.state != Fighter.State.ATTACK:
			ended = true
			assert_eq(_p1.state, Fighter.State.AIR, "free in the air after it")
			break
	assert_true(ended, "the flash ended in the air")


func test_it_can_be_used_again_in_the_same_air_stay() -> void:
	await _place(Vector2(240, -100), Vector2(380, 192), _flash(2, 36))
	_steps(40)
	assert_false(_p1.is_on_floor(), "still in the air")
	assert_eq(_p1.move, FlashAbility.PHASE, "the second flash started")


# --- The hit and the daze -------------------------------------------------------------------------


func test_it_hits_and_dazes_a_fighter_in_front() -> void:
	await _place(Vector2(240, 192), Vector2(262, 192), _flash())
	_steps(14)  # The flash comes out on frame 13 (step 14).
	assert_almost_eq(_p2.percent, 4.0, 0.001, "the flash hits for 4 %")
	assert_eq(_p2.state, Fighter.State.SHIELD_BREAK, "dazed")
	_steps(59)
	assert_eq(_p2.state, Fighter.State.SHIELD_BREAK, "still dazed after 59 ticks")
	_steps(2)
	assert_ne(_p2.state, Fighter.State.SHIELD_BREAK, "free after 60")
	assert_almost_eq(_p2.percent, 4.0, 0.001, "hit once")


func test_it_misses_a_fighter_behind_him() -> void:
	await _place(Vector2(240, 192), Vector2(205, 192), _flash())
	_steps(40)
	assert_eq(_p2.percent, 0.0)
	assert_ne(_p2.state, Fighter.State.SHIELD_BREAK)


func test_a_shield_blocks_the_daze() -> void:
	var shield: Array[FighterInput] = []
	for i in 40:
		var hold := FighterInput.new()
		hold.shield_held = true
		shield.append(hold)
	await _place(Vector2(240, 192), Vector2(262, 192), _flash(), shield)
	_steps(16)
	assert_eq(_p2.percent, 0.0, "blocked")
	assert_eq(_p2.state, Fighter.State.SHIELD, "not dazed")


func test_no_second_daze_from_the_flash_for_180_ticks() -> void:
	# Second flash 40 ticks after the first started: P2 is free again by then.
	await _place(Vector2(240, 192), Vector2(262, 192), _flash(2, 38))
	_steps(14)
	assert_eq(_p2.state, Fighter.State.SHIELD_BREAK, "first flash dazes")
	_steps(80)
	assert_ne(_p2.state, Fighter.State.SHIELD_BREAK)
	assert_gt(_p2.percent, 4.0, "the second flash still hit")
	assert_ne(_p2.state, Fighter.State.SHIELD_BREAK, "but didn't daze")


func test_the_flash_can_daze_again_after_180_ticks() -> void:
	var inputs := _flash(1, 200)
	inputs.append_array(_flash())
	await _place(Vector2(240, 192), Vector2(262, 192), inputs)
	_steps(14)
	assert_eq(_p2.state, Fighter.State.SHIELD_BREAK)
	_steps(202)  # The second flash's hit is on step 216.
	assert_eq(_p2.state, Fighter.State.SHIELD_BREAK, "dazed again")
	assert_almost_eq(_p2.percent, 8.0, 0.001)


func test_reset_clears_the_daze_timers() -> void:
	await _place(Vector2(240, 192), Vector2(262, 192), _flash())
	_steps(14)
	var ability := _p1.abilities.filter(func(a: FighterAbility) -> bool: return a is FlashAbility)[0] \
			as FlashAbility
	assert_false(ability.can_daze(_p2))
	_match.reset()
	assert_true(ability.can_daze(_p2))


# --- Drawings -------------------------------------------------------------------------------------


func test_flash_drawing_follows_the_spec() -> void:
	var expected := {1: 0, 6: 0, 7: 1, 12: 1, 13: 2, 16: 2, 17: 3, 28: 3, 29: 4, 36: 4}
	for ticks: int in expected:
		assert_eq(FlashAbility.flash_drawing(ticks), expected[ticks], "frame %d" % ticks)


func test_michael_has_his_camera_flash_strip() -> void:
	var strip: Texture2D = FighterVisuals.textures_for(MICHAEL).get("camera_flash")
	assert_not_null(strip)
	assert_eq(strip.get_width(), 64 * FlashAbility.DRAWINGS)
