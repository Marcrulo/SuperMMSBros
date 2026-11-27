extends GutTest
## Stig's up special, angel form (docs/specs/characters/stig.md#up-special--angel-form): he turns
## into an angel and flies freely in any direction for 60 ticks, then has a cooldown.
## P1 is Stig; scripted [idle, up special, …] starts it on step 2. Main platform top y 192.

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


func _place(p1_at: Vector2, p1_inputs: Array[FighterInput]) -> void:
	_p1.spawn_at(p1_at, 1)
	_p2.spawn_at(Vector2(420, 192), -1)
	_match.set_controller(0, ScriptedController.new(p1_inputs))
	_match.set_controller(1, ScriptedController.new([]))
	await wait_physics_frames(1)


func _steps(count: int) -> void:
	for i in count:
		_match.step()


func _held(x: float, up: bool, down: bool) -> FighterInput:
	var input := FighterInput.new()
	input.move_x = x
	input.up_held = up
	input.down_held = down
	return input


## [idle, up special, then holding (x, up, down) for `ticks` ticks].
func _angel(x: float = 0.0, up: bool = false, down: bool = false,
		ticks: int = 80) -> Array[FighterInput]:
	var special := _held(0.0, true, false)
	special.special_pressed = true
	special.special_held = true
	var inputs: Array[FighterInput] = [FighterInput.new(), special]
	for i in ticks:
		inputs.append(_held(x, up, down))
	return inputs


func _numbers() -> AngelData:
	return _p1.stats.moveset.up_special.ability as AngelData


func _ability() -> AngelAbility:
	return _p1.ability(AngelAbility) as AngelAbility


# --- Data -----------------------------------------------------------------------------------------


func test_the_angel_matches_the_spec() -> void:
	var up := _p1.stats.moveset.up_special
	assert_true(up.ability is AngelData, "Stig's up special is the angel form")
	assert_eq([up.startup, up.active, up.recovery], [8, 0, 0])
	var a := _numbers()
	assert_eq([a.flight_ticks, a.fly_speed, a.fly_accel, a.cooldown_ticks], [60, 240.0, 1800.0, 240])


func test_others_keep_the_jump_boost() -> void:
	assert_null(_p2.stats.moveset.up_special.ability, "Casper keeps the default up special")


# --- Flight ---------------------------------------------------------------------------------------


func test_he_hangs_still_while_transforming() -> void:
	await _place(Vector2(240, 80), _angel(1.0, true))
	_steps(2)
	var at := _p1.global_position
	_steps(7)
	assert_eq(_p1.move, AngelAbility.TRANSFORM, "still transforming")
	assert_almost_eq(_p1.global_position.distance_to(at), 0.0, 0.5, "hangs still")
	_steps(2)
	assert_eq(_p1.move, AngelAbility.PHASE, "flying")


func test_he_flies_up_without_gravity() -> void:
	await _place(Vector2(240, 150), _angel(0.0, true))
	_steps(30)
	assert_eq(_p1.move, AngelAbility.PHASE)
	assert_almost_eq(_p1.velocity.y, -240.0, 0.5, "240 px/s up")
	assert_almost_eq(_p1.velocity.x, 0.0, 0.5)


func test_he_flies_in_any_direction() -> void:
	for dir: Array in [[1.0, false, false], [-1.0, false, false], [0.0, false, true],
			[1.0, true, false], [-1.0, false, true]]:
		_match.free()
		before_each()
		await _place(Vector2(240, 60), _angel(dir[0], dir[1], dir[2]))
		_steps(30)
		var want := Vector2(dir[0], (-1.0 if dir[1] else 0.0) + (1.0 if dir[2] else 0.0))
		want = want.normalized() * 240.0
		assert_almost_eq(_p1.velocity.distance_to(want), 0.0, 0.5, "flies %s" % str(dir))


func test_nothing_held_slows_to_a_hover() -> void:
	var inputs := _angel(1.0, false, false, 20)
	await _place(Vector2(200, 60), inputs)
	_steps(40)
	assert_eq(_p1.move, AngelAbility.PHASE)
	assert_eq(_p1.velocity, Vector2.ZERO, "hovering")


func test_helpless_after_the_flight_in_the_air() -> void:
	await _place(Vector2(240, 120), _angel(0.0, true, false, 12))
	var a := _numbers()
	_steps(2 + 8 + a.flight_ticks - 2)
	assert_eq(_p1.move, AngelAbility.PHASE, "still flying")
	_steps(3)
	assert_ne(_p1.move, AngelAbility.PHASE, "back to Stig")
	for i in 30:
		if _p1.state != Fighter.State.ATTACK:
			break
		_steps(1)
	assert_eq(_p1.state, Fighter.State.HELPLESS)


func test_flying_down_does_not_fast_fall_after() -> void:
	# Down held through the flight and after: helpless, but no fast fall from that hold.
	await _place(Vector2(240, -120), _angel(0.0, false, true, 120))
	_steps(2)
	for i in 100:
		if _p1.state != Fighter.State.ATTACK:
			break
		_steps(1)
	assert_eq(_p1.state, Fighter.State.HELPLESS)
	_steps(_p1.stats.fast_fall_delay + 4)
	assert_false(_p1.is_on_floor(), "still in the air")
	assert_lt(_p1.velocity.y, _p1.stats.fast_fall_speed, "the flying down doesn't fast-fall")


func test_free_after_the_flight_on_the_floor() -> void:
	await _place(Vector2(150, 192), _angel(1.0, false, false, 100))
	_steps(2 + 8 + _numbers().flight_ticks + 2)
	assert_true(_p1.is_on_floor())
	assert_ne(_p1.state, Fighter.State.ATTACK, "free")
	assert_ne(_p1.state, Fighter.State.HELPLESS)


func test_being_hit_ends_it() -> void:
	await _place(Vector2(240, 100), _angel(0.0, true))
	_steps(20)
	assert_true(_p1.can_be_hit(), "hittable while flying")
	_p1.take_hit(_p1.stats.moveset.jab, -1, 999.0)
	assert_eq(_p1.state, Fighter.State.HITSTUN)
	assert_ne(_p1.move, AngelAbility.PHASE)


func test_cooldown() -> void:
	var a := _numbers()
	var inputs := _angel(1.0, false, false, 70)
	# Ends on the floor at about step 70; try again at step 120 (too soon) and 250 (ready).
	while inputs.size() < 119:
		inputs.append(FighterInput.new())
	inputs.append_array(_angel(0.0, false, false, 5).slice(1))
	while inputs.size() < a.cooldown_ticks + 10:
		inputs.append(FighterInput.new())
	inputs.append_array(_angel(0.0, false, false, 5).slice(1))
	await _place(Vector2(100, 192), inputs)
	_steps(122)
	assert_false(_ability().is_angel(), "cooling down: nothing")
	assert_true(_ability().cooling_down())
	_steps(a.cooldown_ticks + 6 - 122)
	assert_false(_ability().cooling_down(), "%d ticks after the start" % a.cooldown_ticks)
	_steps(6)
	assert_true(_p1.move in [AngelAbility.TRANSFORM, AngelAbility.PHASE], "ready again")


# --- Presentation ---------------------------------------------------------------------------------


func test_drawn_as_the_angel() -> void:
	await _place(Vector2(240, 100), _angel(0.0, true))
	var textures := FighterVisuals.textures_for(STIG)
	assert_true(textures.has("angel"), "angel.png")
	var angel: Texture2D = textures["angel"]
	assert_eq([angel.get_width(), angel.get_height()], [128 * 8, 128])
	assert_eq(_ability().strip(textures), [], "not before")
	_steps(4)
	assert_eq(_ability().strip(textures).size(), 4, "his own drawing hidden while transforming")
	assert_between(_ability().angel_size(), 0.01, 0.99, "growing in")
	_steps(20)
	assert_eq(_ability().angel_size(), 1.0)
	assert_eq(_ability().strip(textures).size(), 4, "hidden while flying")
