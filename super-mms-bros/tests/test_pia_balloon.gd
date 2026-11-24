extends GutTest
## Pia floats like a balloon (docs/specs/characters/pia.md#movement--a-balloon-floaty-with-many-jumps):
## her own stats (5 air jumps, low gravity, slow fall, more drift) and, presentation only, she's
## drawn puffed up on every air jump: drawing 0 for inflate_ticks, 1 while rising, 2 for
## deflate_ticks once falling, then her usual drawings.
## P1 is Pia, standing on the main platform (top y 192); step 1 is her ground jump.

const MATCH_SCENE := preload("res://match/match.tscn")
const PIA := "slot_01"
const DEFAULT_STATS := "res://fighter/default_stats.tres"

var _match: Match
var _p1: Fighter
var _p2: Fighter
var _saved_ids: Array[String] = []


func before_each() -> void:
	_saved_ids = [Game.character_id, Game.p2_character_id]
	Game.character_id = PIA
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


func _place(inputs: Array[FighterInput]) -> void:
	_p1.spawn_at(Vector2(200, 192), 1)
	_p2.spawn_at(Vector2(380, 192), -1)
	_p1.invulnerable_frames = 0
	_p2.invulnerable_frames = 0
	_match.set_controller(0, ScriptedController.new(inputs))
	_match.set_controller(1, ScriptedController.new([]))
	await wait_physics_frames(1)


func _steps(count: int) -> void:
	for i in count:
		_match.step()


func _jump() -> FighterInput:
	var input := FighterInput.new()
	input.jump_pressed = true
	input.jump_held = true
	return input


func _held_jump() -> FighterInput:
	var input := FighterInput.new()
	input.jump_held = true
	return input


func _attack() -> FighterInput:
	var input := FighterInput.new()
	input.attack_pressed = true
	return input


## A ground jump on step 1, jump held to step `air_jump_at - 1` (no short hop), an air jump on
## step `air_jump_at`, then nothing.
func _jump_then_air_jump(air_jump_at: int = 6) -> Array[FighterInput]:
	var inputs: Array[FighterInput] = [_jump()]
	for i in air_jump_at - 2:
		inputs.append(_held_jump())
	inputs.append(_jump())
	return inputs


func _puff() -> PuffAbility:
	for ability in _p1.abilities:
		if ability is PuffAbility:
			return ability
	return null


func _numbers() -> PuffData:
	return _puff().data as PuffData


# --- Her stats ----------------------------------------------------------------------------------

func test_her_stats_match_the_spec() -> void:
	var s := _p1.stats
	assert_eq(s.max_air_jumps, 5)
	assert_almost_eq(s.gravity, 450.0, 0.001)
	assert_almost_eq(s.max_fall_speed, 170.0, 0.001)
	assert_almost_eq(s.fast_fall_speed, 300.0, 0.001)
	assert_almost_eq(s.air_speed, 110.0, 0.001)
	assert_almost_eq(s.air_accel, 450.0, 0.001)
	assert_almost_eq(s.jump_velocity, 210.0, 0.001)
	assert_almost_eq(s.double_jump_velocity, 165.0, 0.001)
	assert_eq(s.moveset.resource_path, "res://characters/pia/moves/moveset.tres",
		"her own move set is still applied")


func test_the_rest_of_her_stats_are_the_defaults() -> void:
	var defaults := load(DEFAULT_STATS) as FighterStats
	for name in ["run_speed", "dash_speed", "air_friction", "short_hop_cut", "shield_max",
			"roll_frames", "ledge_max_hang", "hitstun_per_knockback"]:
		assert_eq(_p1.stats.get(name), defaults.get(name), name)


func test_five_air_jumps_and_no_sixth() -> void:
	var inputs: Array[FighterInput] = [_jump()]
	for k in 6:
		for i in 3:
			inputs.append(_held_jump())
		inputs.append(_jump())
	await _place(inputs)
	_steps(1 + 4 * 5)
	assert_eq(_p1.jumps_left, 0, "five air jumps used")
	assert_lt(_p1.velocity.y, 0.0, "rising from the fifth")
	var y := _p1.velocity.y
	_steps(4)
	assert_gt(_p1.velocity.y, y, "the sixth press doesn't jump: she keeps slowing")


func test_she_falls_slower_than_the_default() -> void:
	_p1.spawn_at(Vector2(200, 40), 1)
	_match.set_controller(0, ScriptedController.new([]))
	_match.set_controller(1, ScriptedController.new([]))
	await wait_physics_frames(1)
	_steps(30)
	assert_eq(_p1.state, Fighter.State.AIR, "still falling")
	assert_almost_eq(_p1.velocity.y, 170.0, 0.001, "her top falling speed")


# --- Puffing up ---------------------------------------------------------------------------------

func test_an_air_jump_puffs_her_up() -> void:
	await _place(_jump_then_air_jump())
	_steps(5)
	assert_eq(_puff().drawing_now(), -1, "a ground jump doesn't puff her up")
	_steps(1)  # The air jump.
	assert_eq(_puff().drawing_now(), 0, "inflating from the air jump's tick")
	_steps(_numbers().inflate_ticks - 1)
	assert_eq(_puff().drawing_now(), 0, "still inflating on its last tick")
	_steps(1)
	assert_eq(_puff().drawing_now(), 1, "then round")


func test_round_while_rising_then_deflating_then_her_usual_drawings() -> void:
	await _place(_jump_then_air_jump())
	_steps(6)
	while _p1.velocity.y < 0.0:
		assert_ne(_puff().drawing_now(), 2, "not deflating while rising")
		_steps(1)
	for i in _numbers().deflate_ticks:
		assert_eq(_puff().drawing_now(), 2, "deflating, tick %d of the fall" % i)
		_steps(1)
	assert_eq(_puff().drawing_now(), -1, "back to her usual drawings")
	assert_eq(_p1.state, Fighter.State.AIR, "still in the air")


func test_another_air_jump_starts_it_again() -> void:
	var inputs := _jump_then_air_jump()
	for i in 9:
		inputs.append(FighterInput.new())
	inputs.append(_jump())
	await _place(inputs)
	_steps(15)
	assert_eq(_puff().drawing_now(), 1)
	_steps(1)
	assert_eq(_puff().drawing_now(), 0, "inflating again")


func test_an_air_attack_ends_it() -> void:
	var inputs := _jump_then_air_jump()
	inputs.append(FighterInput.new())
	inputs.append(_attack())
	await _place(inputs)
	_steps(7)
	assert_eq(_puff().drawing_now(), 0)
	_steps(1)
	assert_eq(_p1.state, Fighter.State.ATTACK)
	assert_eq(_puff().drawing_now(), -1, "her air attack's own drawings")


func test_landing_ends_it() -> void:
	# A short hop (jump let go at once), then an air jump just before she lands.
	await _place(_jump_then_air_jump(2))
	_steps(2)
	assert_eq(_puff().drawing_now(), 0)
	for i in 200:
		_steps(1)
		if _p1.state != Fighter.State.AIR:
			break
	assert_ne(_p1.state, Fighter.State.AIR, "landed")
	assert_eq(_puff().drawing_now(), -1)


func test_a_respawn_ends_it() -> void:
	await _place(_jump_then_air_jump())
	_steps(6)
	assert_eq(_puff().drawing_now(), 0)
	_p1.spawn_at(Vector2(200, 192), 1)
	assert_eq(_puff().drawing_now(), -1)


func test_puffing_up_changes_no_gameplay() -> void:
	await _place(_jump_then_air_jump())
	_steps(8)
	assert_eq(_p1.size_scale(), 1.0, "the hurtbox stays the usual one")
	assert_true(_p1.can_be_hit())


# --- Her balloon strip --------------------------------------------------------------------------

func test_strip_is_the_puff_strip_only_while_puffed() -> void:
	var textures := FighterVisuals.textures_for(PIA)
	await _place(_jump_then_air_jump())
	_steps(5)
	assert_eq(_puff().strip(textures), [], "not puffed: her usual strip")
	_steps(1 + _numbers().inflate_ticks)
	var own := _puff().strip(textures)
	assert_eq(own.size(), 4)
	assert_eq(own[0], textures["puff"])
	assert_eq(own[1], 1, "facing right")
	assert_eq(own[2], 3, "3 drawings")
	assert_eq(own[3], 1, "round")


func test_the_puff_strip() -> void:
	var strip := (load("res://assets/fighters/%s/fighter_puff.png" % PIA) as Texture2D).get_image()
	assert_eq(strip.get_height(), 64)
	assert_eq(strip.get_width(), 64 * 3)
	var fall := (load("res://assets/fighters/%s/fighter_fall.png" % PIA) as Texture2D).get_image()
	assert_gt(_width(strip, 1), _width(fall, 0) + 6, "the round balloon is much wider than her")
	assert_gt(_width(strip, 1), _width(strip, 0), "round is bigger than inflating")


## How many columns of drawing `drawing` (64 px wide) have a visible pixel.
func _width(strip: Image, drawing: int) -> int:
	var columns := 0
	for x in 64:
		for y in strip.get_height():
			if strip.get_pixel(drawing * 64 + x, y).a > 0.5:
				columns += 1
				break
	return columns
