extends GutTest
## Henrik's moustache lasso up special (docs/specs/characters/henrik.md#henrik--guitar): exactly
## Sjippepigen's lasso, drawn as two hairy moustache strands. P1 is Henrik; [idle, up special]
## starts it on step 2, so its frame 6 (the choice) is step 7.

const MATCH_SCENE := preload("res://match/match.tscn")
const HENRIK := "slot_06"
const SJIPPE_LASSO := preload("res://characters/sjippepigen/moves/lasso.tres")
const SJIPPE_UP := preload("res://characters/sjippepigen/moves/up_special.tres")

var _match: Match
var _p1: Fighter
var _p2: Fighter
var _saved_ids: Array[String] = []


func before_each() -> void:
	_saved_ids = [Game.character_id, Game.p2_character_id]
	Game.character_id = HENRIK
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


func _place(p1_at: Vector2, p2_at: Vector2, p1_facing := 1) -> void:
	_p1.spawn_at(p1_at, p1_facing)
	_p2.spawn_at(p2_at, -1)
	var press := FighterInput.new()
	press.special_pressed = true
	press.special_held = true
	press.up_held = true
	var inputs: Array[FighterInput] = [FighterInput.new(), press]
	_match.set_controller(0, ScriptedController.new(inputs))
	_match.set_controller(1, ScriptedController.new([]))
	await wait_physics_frames(1)


func _steps(count: int) -> void:
	for i in count:
		_match.step()


func _data() -> MoustacheData:
	return _p1.stats.moveset.up_special.ability as MoustacheData


func _ability() -> MoustacheAbility:
	return _p1.ability(MoustacheAbility) as MoustacheAbility


func test_it_is_his_own_up_special() -> void:
	assert_ne(_p1.stats.moveset.up_special, SJIPPE_UP, "his own file")
	assert_not_null(_data(), "a MoustacheData")
	assert_not_null(_ability(), "a MoustacheAbility")
	assert_true(_ability() is VineAbility, "the vine underneath")


func test_the_numbers_are_sjippepigens() -> void:
	var up := _p1.stats.moveset.up_special
	assert_eq([up.startup, up.active, up.recovery],
		[SJIPPE_UP.startup, SJIPPE_UP.active, SJIPPE_UP.recovery])
	var mine := _data()
	for property in ["length", "swing_degrees", "swing_frames", "ledge_range", "pull_frames",
			"grab_range", "reel_frames", "reel_to", "pop_speed", "swing", "miss_frames"]:
		assert_eq(mine.get(property), SJIPPE_LASSO.get(property), property)
	var hit := mine.grab_hit
	var hers := SJIPPE_LASSO.grab_hit
	assert_ne(hit, hers, "his own hit file")
	for property in ["damage", "base_knockback", "knockback_growth", "angle_deg"]:
		assert_eq(hit.get(property), hers.get(property), property)


func test_the_look_matches_the_spec() -> void:
	var m := _data()
	assert_eq(m.strand_starts, PackedVector2Array([Vector2(1, -22), Vector2(5, -22)]))
	assert_eq([m.wave_amplitude, m.wave_length, m.strand_width, m.outline_width, m.hair_every,
		m.hair_length], [2.5, 20.0, 1.0, 3.0, 4.0, 2.0])
	assert_eq(m.hair.to_rgba32(), Color8(128, 96, 56).to_rgba32(), "his beard's brown")
	assert_eq(m.hair_light.to_rgba32(), Color8(164, 128, 80).to_rgba32())


func test_it_pulls_him_to_a_nearby_ledge() -> void:
	await _place(Vector2(420, 240), Vector2(150, 192))
	_steps(7)
	assert_eq(_p1.move, &"vine_pull")
	_steps(15)
	assert_eq(_p1.state, Fighter.State.LEDGE)
	assert_eq(_p1.ledge.point, Vector2(384, 192))


func test_it_catches_someone_in_the_air() -> void:
	await _place(Vector2(200, 100), Vector2(250, 50))
	_steps(7)
	assert_eq(_p2.state, Fighter.State.HELD, "caught on frame 6")
	assert_eq(_p1.move, &"lasso_reel")
	_steps(12)
	assert_eq(_p2.state, Fighter.State.HITSTUN, "whipped away")
	assert_almost_eq(_p2.percent, 7.0, 0.001)
	assert_gt(_p2.velocity.x, 0.0, "forward")
	assert_eq(_p1.move, &"up_special", "he pops up")
	assert_lt(_p1.velocity.y, 0.0)


func test_it_misses_someone_below_him() -> void:
	await _place(Vector2(200, 100), Vector2(250, 140))
	_steps(7)
	assert_ne(_p2.state, Fighter.State.HELD)
	assert_eq(_p1.move, &"lasso_miss")


func test_with_nothing_in_reach_it_misses() -> void:
	await _place(Vector2(200, 20), Vector2(380, 192))
	_steps(7)
	assert_eq(_p1.move, &"lasso_miss")
	_steps(19)
	assert_eq(_p1.state, Fighter.State.AIR, "free after 18 frames")


# --- The look --------------------------------------------------------------------------------------


func test_no_strands_outside_the_move() -> void:
	await _place(Vector2(200, 100), Vector2(250, 50))
	assert_eq(_ability().strands().size(), 0)
	_steps(3)
	assert_eq(_ability().strands().size(), 0, "not during the wind-up")


func _check_strands(facing: int) -> void:
	var strands := _ability().strands()
	assert_eq(strands.size(), 2, "two strands")
	var tip := _ability().strand_tip()
	for i in 2:
		var start := _data().strand_starts[i]
		var points: PackedVector2Array = strands[i]
		assert_almost_eq(points[0], Vector2(start.x * facing, start.y), Vector2(0.01, 0.01),
			"strand %d starts at its moustache corner" % i)
		assert_almost_eq(points[points.size() - 1], tip, Vector2(0.01, 0.01),
			"strand %d ends at the tip" % i)


func test_the_strands_run_from_the_moustache_to_the_caught_fighter() -> void:
	await _place(Vector2(200, 100), Vector2(250, 50))
	_steps(10)
	assert_eq(_p1.move, &"lasso_reel")
	_check_strands(1)
	assert_almost_eq(_ability().strand_tip(), _p2.get_center() - _p1.global_position,
		Vector2(0.5, 0.5))


func test_facing_left_the_corners_mirror() -> void:
	await _place(Vector2(300, 100), Vector2(250, 50), -1)
	_steps(10)
	assert_eq(_p1.move, &"lasso_reel")
	_check_strands(-1)


func test_the_strands_twist_round_each_other() -> void:
	await _place(Vector2(200, 100), Vector2(280, 60))
	_steps(10)
	var strands := _ability().strands()
	var tip := _ability().strand_tip()
	var a: PackedVector2Array = strands[0]
	var b: PackedVector2Array = strands[1]
	# Measured across the line from the moustache's middle to the tip, the two strands swap sides.
	var middle := (a[0] + b[0]) / 2.0
	var across := (tip - middle).normalized().orthogonal()
	var sides := {}
	for k in range(1, mini(a.size(), b.size()) - 1):
		sides[signf((a[k] - b[k]).dot(across))] = true
	assert_true(sides.has(1.0) and sides.has(-1.0), "they cross")


func test_the_strands_are_hairy() -> void:
	await _place(Vector2(200, 100), Vector2(250, 50))
	_steps(10)
	var hairs := _ability().hairs()
	assert_gt(hairs.size(), 10, "tufts along both strands")
	for tuft in hairs:
		assert_almost_eq((tuft[1] - tuft[0]).length(), 2.0, 0.01, "2 px tufts")


func test_the_miss_shoots_out_and_back() -> void:
	await _place(Vector2(200, 20), Vector2(380, 192))
	_steps(7)
	var mouth := (_data().strand_starts[0] + _data().strand_starts[1]) / 2.0
	var reaches: Array[float] = []
	for i in 18:
		reaches.append((_ability().strand_tip() - mouth).length())
		_steps(1)
	assert_almost_eq(reaches.max(), 100.0, 0.5, "out to grab_range halfway")
	assert_lt(reaches[17], 15.0, "back again at the end")
