extends GutTest
## Stig's side special, holy fire (docs/specs/characters/stig.md#side-special--holy-fire): he prays
## and sends a ball of light ahead, steers it with up/down, and sets it off by letting go of K.
## P1 is Stig; scripted [idle, side special, …] starts it on step 2. Main platform top y 192.

const MATCH_SCENE := preload("res://match/match.tscn")
const STIG := "slot_07"

var _match: Match
var _p1: Fighter
var _p2: Fighter
var _saved_ids: Array[String] = []


func before_each() -> void:
	_saved_ids = [Game.character_id, Game.p2_character_id]
	Game.character_id = STIG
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


## [idle, side special toward `side`, then K held for `held` ticks (holding up/down: `steer`
## −1 up, 1 down), then nothing].
func _cast(held: int, side: float = 1.0, steer: int = 0) -> Array[FighterInput]:
	var special := FighterInput.new()
	special.special_pressed = true
	special.special_held = true
	special.move_x = side
	var inputs: Array[FighterInput] = [FighterInput.new(), special]
	for i in held:
		var hold := FighterInput.new()
		hold.special_held = true
		hold.up_held = steer < 0
		hold.down_held = steer > 0
		inputs.append(hold)
	return inputs


func _numbers() -> HolyFireData:
	return _p1.stats.moveset.side_special.ability as HolyFireData


func _ball() -> HolyFire:
	var balls := _match.get_entities(HolyFire, 0)
	return balls[0] as HolyFire if not balls.is_empty() else null


## Steps until the ball is gone (at most `limit`); returns the steps taken.
func _until_gone(limit: int = 200) -> int:
	for i in limit:
		if _ball() == null:
			return i
		_match.step()
	return limit


# --- Data -----------------------------------------------------------------------------------------


func test_the_holy_fire_matches_the_spec() -> void:
	var side := _p1.stats.moveset.side_special
	assert_true(side.ability is HolyFireData, "Stig's side special is the holy fire")
	assert_eq([side.startup, side.active, side.recovery], [12, 0, 0])
	var h := _numbers()
	assert_eq(h.spawn_at, Vector2(18, -28))
	assert_eq(h.ball_size, Vector2(10, 10))
	assert_eq([h.ball_speed, h.steer_speed, h.steer_accel], [180.0, 150.0, 900.0])
	assert_eq([h.min_ticks, h.max_ticks, h.explosion_ticks, h.recovery_ticks], [8, 48, 8, 18])
	assert_eq(h.air_fall_speed, 40.0)
	assert_eq(h.weak.hitbox_size, Vector2(40, 40))
	assert_eq([h.weak.damage, h.weak.base_knockback, h.weak.knockback_growth, h.weak.angle_deg],
		[5.0, 50.0, 0.8, 50.0])
	assert_eq([h.strong.damage, h.strong.base_knockback, h.strong.knockback_growth,
		h.strong.angle_deg], [13.0, 80.0, 0.9, 50.0])


func test_others_keep_the_projectile() -> void:
	assert_null(_p2.stats.moveset.side_special.ability, "Casper keeps the default side special")


# --- The cast -------------------------------------------------------------------------------------


func test_the_ball_appears_on_the_startup_frame_and_he_prays() -> void:
	await _place(Vector2(150, 192), Vector2(400, 192), _cast(40))
	_steps(12)
	assert_null(_ball(), "not yet")
	_steps(1)
	var ball := _ball()
	assert_not_null(ball, "the ball is out")
	assert_eq(_p1.move, HolyFireAbility.PHASE)
	assert_almost_eq(ball.global_position.x, 150.0 + 18.0, 4.0)
	assert_almost_eq(ball.global_position.y, 192.0 - 28.0, 1.0)
	_steps(1)
	assert_false(_p1.has_projectile, "no default projectile")


func test_it_turns_to_the_held_side() -> void:
	await _place(Vector2(250, 192), Vector2(40, 192), _cast(20, -1.0))
	_steps(13)
	assert_eq(_p1.facing, -1)
	assert_lt(_ball().velocity.x, 0.0, "flies left")


func test_the_ball_flies_forward_while_k_is_held() -> void:
	await _place(Vector2(100, 192), Vector2(420, 192), _cast(40))
	_steps(13)
	var x := _ball().global_position.x
	_steps(20)
	assert_false(_ball().exploded, "still flying while held")
	assert_almost_eq(_ball().global_position.x - x, 180.0 * 20 / 60.0, 2.0, "180 px/s")


func test_up_steers_it_upward() -> void:
	await _place(Vector2(100, 192), Vector2(420, 192), _cast(40, 1.0, -1))
	_steps(13)
	var y := _ball().global_position.y
	_steps(20)
	assert_lt(_ball().global_position.y, y - 20.0, "up curves it upward")
	assert_almost_eq(_ball().velocity.y, -150.0, 0.5, "at most 150 px/s")


func test_down_steers_it_downward() -> void:
	await _place(Vector2(100, 192), Vector2(420, 192), _cast(40, 1.0, 1))
	_steps(13)
	var y := _ball().global_position.y
	_steps(10)
	assert_gt(_ball().global_position.y, y, "down curves it downward")
	assert_eq(_p1.move, HolyFireAbility.PHASE, "holding down doesn't stop his prayer")


func test_letting_go_sets_it_off() -> void:
	await _place(Vector2(100, 192), Vector2(420, 192), _cast(20))
	_steps(13)
	assert_false(_ball().exploded)
	_steps(10)  # K let go after 20 held ticks.
	assert_true(_ball().exploded, "exploded once K was let go")


func test_a_tap_still_flies_the_minimum() -> void:
	await _place(Vector2(100, 192), Vector2(420, 192), _cast(0))
	_steps(13)
	assert_false(_ball().exploded, "just out")
	_steps(_numbers().min_ticks - 2)
	assert_false(_ball().exploded, "flies at least min_ticks")
	_steps(3)
	assert_true(_ball().exploded)


func test_it_explodes_by_itself_at_the_end() -> void:
	await _place(Vector2(60, 192), Vector2(420, 192), _cast(200))
	_steps(13)
	_steps(_numbers().max_ticks - 2)
	assert_false(_ball().exploded)
	_steps(3)
	assert_true(_ball().exploded, "at max_ticks")


func test_the_explosion_ends_then_he_recovers() -> void:
	await _place(Vector2(100, 192), Vector2(420, 192), _cast(20))
	_steps(13)
	var explode_step := -1
	for i in 60:
		_steps(1)
		if _ball() != null and _ball().exploded:
			explode_step = i
			break
	assert_gt(explode_step, -1, "it exploded")
	var h := _numbers()
	_steps(h.recovery_ticks - 2)
	assert_eq(_p1.state, Fighter.State.ATTACK, "still praying")
	_steps(3)
	assert_ne(_p1.state, Fighter.State.ATTACK, "free %d ticks after the explosion" % h.recovery_ticks)
	_steps(h.explosion_ticks)
	assert_null(_ball(), "the explosion is over")


# --- Hits -----------------------------------------------------------------------------------------


func test_touching_a_fighter_sets_it_off_and_hits_once() -> void:
	await _place(Vector2(100, 192), Vector2(170, 192), _cast(60))
	_steps(13)
	for i in 30:
		_steps(1)
		if _p2.percent > 0.0:
			break
	assert_true(_ball().exploded, "exploded on touching P2")
	var dealt := _p2.percent
	assert_gt(dealt, 4.9)
	assert_lt(dealt, 8.0, "a short flight: weak")
	assert_gt(_p2.velocity.x, 0.0, "launched away from the explosion")
	_steps(20)
	assert_eq(_p2.percent, dealt, "hit once")


func test_a_longer_flight_hits_harder() -> void:
	await _place(Vector2(40, 192), Vector2(205, 192), _cast(200))
	_steps(13)
	_until_gone()
	var far := _p2.percent
	assert_gt(far, 9.0, "after a long flight it's strong")
	assert_lt(far, 13.1)


func test_strength_grows_with_flight_time() -> void:
	await _place(Vector2(100, 192), Vector2(420, 192), _cast(0))
	var ability := _p1.ability(HolyFireAbility) as HolyFireAbility
	var h := _numbers()
	assert_eq(ability.explosion_hit(0).damage, 5.0)
	assert_eq(ability.explosion_hit(h.max_ticks).damage, 13.0)
	assert_almost_eq(ability.explosion_hit(24).damage, 9.0, 0.01)
	assert_almost_eq(ability.explosion_hit(24).base_knockback, 65.0, 0.01)
	assert_eq(ability.explosion_hit(24).hitbox_size, Vector2(40, 40))


func test_being_hit_fizzles_the_ball() -> void:
	await _place(Vector2(100, 192), Vector2(420, 192), _cast(60))
	_steps(16)
	assert_not_null(_ball())
	var hit := _p1.stats.moveset.jab
	_p1.take_hit(hit, -1, 999.0)
	_steps(1)
	assert_null(_ball(), "gone without exploding")


# --- Limits ---------------------------------------------------------------------------------------


func test_one_at_a_time() -> void:
	var inputs := _cast(0)
	for i in 14:
		inputs.append(FighterInput.new())
	inputs.append_array(_cast(0).slice(1))  # Pressed again while the first is still out.
	await _place(Vector2(100, 192), Vector2(420, 192), inputs)
	var seen := {}
	for i in 60:
		_steps(1)
		var out := _match.get_entities(HolyFire, 0)
		assert_lte(out.size(), 1, "never two at once")
		for fire in out:
			seen[fire] = true
	assert_eq(seen.size(), 1, "the second press did nothing")


func test_in_the_air_he_sinks_slowly_once_per_air_stay() -> void:
	var inputs := _cast(30)
	for i in 4:
		inputs.append(FighterInput.new())
	inputs.append_array(_cast(5).slice(1))
	await _place(Vector2(240, 60), Vector2(420, 192), inputs)
	_steps(20)
	assert_eq(_p1.move, HolyFireAbility.PHASE)
	assert_lte(_p1.velocity.y, 40.0, "sinks at most 40 px/s")
	_until_gone()
	_steps(30)
	assert_eq(_match.get_entities(HolyFire, 0).size(), 0, "a second one in the same air stay: no")
	assert_ne(_p1.state, Fighter.State.HELPLESS, "not helpless after it")


func test_steering_down_in_the_air_does_not_fast_fall_after() -> void:
	# Down held to steer the ball, and still held once he's free: no fast fall from that hold.
	var inputs := _cast(30, 1.0, 1)
	for i in 80:
		var down := FighterInput.new()
		down.down_held = true
		inputs.append(down)
	await _place(Vector2(240, 20), Vector2(420, 192), inputs)
	_steps(4)
	for i in 120:
		if _p1.state != Fighter.State.ATTACK:
			break
		_steps(1)
	assert_ne(_p1.state, Fighter.State.ATTACK, "free again")
	_steps(_p1.stats.fast_fall_delay + 4)
	assert_false(_p1.is_on_floor(), "still in the air")
	assert_lt(_p1.velocity.y, _p1.stats.fast_fall_speed, "the steering down doesn't fast-fall")


func test_a_new_down_press_after_it_fast_falls() -> void:
	var inputs := _cast(30, 1.0, 1)
	for i in 80:
		var down := FighterInput.new()
		down.down_held = true
		inputs.append(down)
	await _place(Vector2(240, 20), Vector2(420, 192), inputs)
	_steps(4)
	for i in 120:
		if _p1.state != Fighter.State.ATTACK:
			break
		_steps(1)
	# Down let go for a tick, then pressed again.
	var again: Array[FighterInput] = [FighterInput.new()]
	for i in 20:
		var down := FighterInput.new()
		down.down_held = true
		again.append(down)
	_match.set_controller(0, ScriptedController.new(again))
	_steps(_p1.stats.fast_fall_delay + 4)
	assert_false(_p1.is_on_floor(), "still in the air")
	assert_eq(_p1.velocity.y, _p1.stats.fast_fall_speed, "a fresh down press fast-falls")


# --- Presentation ---------------------------------------------------------------------------------


func test_he_prays_with_the_halo() -> void:
	await _place(Vector2(100, 192), Vector2(420, 192), _cast(30))
	var ability := _p1.ability(HolyFireAbility) as HolyFireAbility
	var textures := FighterVisuals.textures_for(STIG)
	_steps(3)
	var own := ability.strip(textures)
	assert_eq(own.size(), 4, "his pray strip while casting")
	assert_eq(own[2], 3)
	assert_eq(own[3], 0, "bringing his hands together")
	_steps(15)
	own = ability.strip(textures)
	assert_true(own[3] in [1, 2], "hands folded")
	assert_gt(ability.halo_glow(), 0.0, "the halo glows")
	_p1.spawn_at(Vector2(100, 192), 1)
	assert_eq(ability.strip(textures), [], "not outside the move")
