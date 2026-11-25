extends GutTest
## Nina's up special, the baby launch (docs/specs/characters/nina.md#up-special--baby-launch): the
## default jump boost, with no body hitbox, and a baby shot out under her that falls and hits. P1
## is Nina; scripted [idle, Up+B, …] starts it on step 2, so the launch (frame 4) is step 6.
## Main platform top y 192 (x 96…384); the top platform
## (y 108) is over the middle, so the hit tests are at x 370.

const MATCH_SCENE := preload("res://match/match.tscn")
const NINA := "slot_04"

var _match: Match
var _p1: Fighter
var _p2: Fighter
var _saved_ids: Array[String] = []


func before_each() -> void:
	_saved_ids = [Game.character_id, Game.p2_character_id]
	Game.character_id = NINA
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
	_p1.invulnerable_frames = 0
	_p2.invulnerable_frames = 0
	_match.set_controller(0, ScriptedController.new(p1_inputs))
	_match.set_controller(1, ScriptedController.new(p2_inputs))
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


## [idle, Up+B, idle…].
func _launch() -> Array[FighterInput]:
	return [FighterInput.new(), _up_b()]


func _babies() -> Array[MatchEntity]:
	return _match.get_entities(Baby, 0)


func _shielding(ticks: int) -> Array[FighterInput]:
	var inputs: Array[FighterInput] = []
	for i in ticks:
		var hold := FighterInput.new()
		hold.shield_held = true
		hold.shield_pressed = i == 0
		inputs.append(hold)
	return inputs


# --- Data -----------------------------------------------------------------------------------------


func test_the_baby_launch_matches_the_spec() -> void:
	var up := _p1.stats.moveset.up_special
	assert_true(up.ability is BabyData, "Nina's up special is the baby launch")
	assert_eq([up.startup, up.active, up.recovery], [4, 0, 0], "no body hitbox")
	assert_eq([up.launch_speed, up.drift_speed], [360.0, 80.0], "the default jump boost")
	assert_eq(up.hitbox_center, Vector2(0, 6))
	assert_eq(up.hitbox_size, Vector2(12, 12))
	assert_eq([up.damage, up.base_knockback, up.angle_deg], [8.0, 120.0, -40.0])
	assert_almost_eq(up.knockback_growth, 0.7, 0.001)
	assert_eq(up.direction, MoveData.Direction.AWAY)
	assert_eq([up.projectile_speed, up.projectile_lifetime], [240.0, 120])
	var numbers := up.ability as BabyData
	assert_eq([numbers.gravity, numbers.cry_ticks], [900.0, 30])
	assert_null(_p2.stats.moveset.up_special.ability, "the other fighter keeps the default")


# --- The launch -----------------------------------------------------------------------------------


func test_she_launches_up_and_becomes_helpless() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _launch())
	_steps(6)
	assert_lt(_p1.velocity.y, -300.0, "launched up")
	assert_true(_p1.launched)
	for i in 60:
		_steps(1)
		if _p1.state == Fighter.State.HELPLESS:
			break
	assert_eq(_p1.state, Fighter.State.HELPLESS, "helpless once she stops rising")


func test_one_baby_appears_under_her_on_the_launch() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _launch())
	_steps(5)
	assert_eq(_babies().size(), 0, "not before the launch")
	_steps(1)
	assert_eq(_babies().size(), 1, "one baby on the launch tick")
	var baby := _babies()[0] as Baby
	assert_gt(baby.global_position.y, _p1.global_position.y, "below her")
	assert_almost_eq(baby.global_position.x, 200.0, 1.0)
	_steps(10)
	assert_eq(_babies().size(), 1, "still only one")


func test_the_baby_falls_and_speeds_up() -> void:
	await _place(Vector2(200, 60), Vector2(380, 192), _launch())
	_steps(6)
	var baby := _babies()[0] as Baby
	var y0 := baby.global_position.y
	_steps(1)
	var fall1 := baby.global_position.y - y0
	_steps(1)
	var fall2 := baby.global_position.y - y0 - fall1
	assert_gt(fall1, 3.0, "falls at about 240 px/s")
	assert_gt(fall2, fall1, "speeds up")
	assert_eq(baby.global_position.x, 200.0, "straight down")


# --- Hits -----------------------------------------------------------------------------------------


func test_her_body_never_hits() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _launch())
	for i in 40:
		_steps(1)
		assert_false(_p1.is_hitbox_active(), "no body hitbox on step %d" % (i + 1))


func test_the_baby_hits_a_fighter_below_down_and_away_once() -> void:
	await _place(Vector2(364, 100), Vector2(370, 192), _launch())
	var hit_at := -1
	for i in 60:
		_steps(1)
		if _p2.percent > 0.0:
			hit_at = i
			break
	assert_gt(hit_at, 0, "the baby hit P2")
	assert_eq(_p2.percent, 8.0)
	assert_eq(_babies().size(), 0, "gone on the hit")
	_steps(30)
	assert_eq(_p2.percent, 8.0, "only once")


func test_a_shield_blocks_the_baby() -> void:
	await _place(Vector2(364, 100), Vector2(370, 192), _launch(), _shielding(80))
	for i in 60:
		_steps(1)
	assert_eq(_p2.percent, 0.0, "blocked")
	assert_lt(_p2.shield_health, _p2.stats.shield_max, "the baby hit the shield")
	assert_eq(_babies().size(), 0, "gone on the shield")


# --- On the floor ---------------------------------------------------------------------------------


func test_the_baby_lies_on_the_floor_and_is_gone_after_crying() -> void:
	await _place(Vector2(200, 150), Vector2(380, 192), _launch())
	_steps(6)
	var baby := _babies()[0] as Baby
	var landed_after := -1
	for i in 40:
		_steps(1)
		assert_lte(baby.global_position.y, 192.0, "never below the floor")
		if baby.on_floor:
			landed_after = i
			break
	assert_gt(landed_after, -1, "landed")
	_steps(28)
	assert_true(baby in _babies(), "still crying")
	_steps(3)
	assert_false(baby in _babies(), "gone after cry_ticks")


func test_a_lying_baby_doesnt_hit() -> void:
	await _place(Vector2(200, 150), Vector2(380, 192), _launch())
	_steps(6)
	var baby := _babies()[0] as Baby
	for i in 40:
		_steps(1)
		if baby.on_floor:
			break
	_p2.spawn_at(Vector2(200, 192), -1)
	_p2.invulnerable_frames = 0
	_steps(10)
	assert_eq(_p2.percent, 0.0)


func test_only_once_per_stay_in_the_air() -> void:
	var inputs := _launch()
	for i in 40:
		inputs.append(FighterInput.new())
	inputs.append(_up_b())
	await _place(Vector2(200, 40), Vector2(380, 192), inputs)
	_steps(50)
	assert_false(_p1.is_on_floor(), "still in the air")
	assert_eq(_match.get_entities(Baby, 0).size() <= 1, true)
	assert_ne(_p1.move, &"up_special", "no second up special")
