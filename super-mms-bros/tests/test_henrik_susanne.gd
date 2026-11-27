extends GutTest
## Henrik's side special, Susanne (docs/specs/characters/henrik.md#henrik--guitar): he points
## (6 frames), charges while B is held (up to 45 ticks), and on the release his secretary Susanne
## appears in front of him, glides forward (farther with more charge) and throws an uppercut.
## P1 is Henrik at FEET facing right; main platform top y 192 (x 96…384).

const MATCH_SCENE := preload("res://match/match.tscn")
const HENRIK := "slot_06"
const FEET := Vector2(240, 192)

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


## Side special toward `side`, B held for `held` ticks (1 = a tap), after one idle tick.
func _side_special(held: int, side := 1) -> Array[FighterInput]:
	var inputs: Array[FighterInput] = [FighterInput.new()]
	for i in held:
		var input := FighterInput.new()
		input.special_pressed = i == 0
		input.special_held = true
		input.move_x = side if i == 0 else 0.0
		inputs.append(input)
	return inputs


func _place(held: int, p2_at := Vector2(370, 192), side := 1) -> void:
	_p1.spawn_at(FEET, 1)
	_p2.spawn_at(p2_at, -1)
	_match.set_controller(0, ScriptedController.new(_side_special(held, side)))
	_match.set_controller(1, ScriptedController.new([]))
	await wait_physics_frames(1)


func _steps(count: int) -> void:
	for i in count:
		_match.step()


## Steps until Susanne is out (at most `limit` steps); returns her, or null.
func _until_susanne(limit := 120) -> Susanne:
	for i in limit:
		_match.step()
		var out := _match.get_entities(Susanne, 0)
		if not out.is_empty():
			return out[0] as Susanne
	return null


func _data() -> SusanneData:
	return _p1.stats.moveset.side_special.ability as SusanneData


# --- Data -----------------------------------------------------------------------------------------


func test_susanne_data() -> void:
	var side := _p1.stats.moveset.side_special
	assert_true(side.ability is SusanneData)
	assert_eq([side.startup, side.active, side.recovery], [6, 0, 1])
	var d := _data()
	assert_eq([d.charge_frames, d.point_frames, d.appear_offset, d.reach_min, d.reach_max,
		d.glide_frames, d.windup_frames, d.punch_frames, d.fade_frames],
		[45, 18, 12.0, 32.0, 112.0, 10, 5, 4, 12])
	var u := d.uppercut
	assert_eq([u.hitbox_center, u.hitbox_size, u.damage, u.charge_damage, u.base_knockback,
		u.charge_knockback, u.knockback_growth, u.angle_deg],
		[Vector2(10, -24), Vector2(26, 40), 8.0, 8.0, 200.0, 120.0, 1.3, 80.0])


func test_others_keep_the_default_side_special() -> void:
	assert_null((load("res://fighter/default_stats.tres") as FighterStats).moveset.side_special.ability)


# --- Charging and the release -----------------------------------------------------------------------


func test_startup_then_charge_while_held() -> void:
	await _place(30)
	_steps(2)
	assert_eq(_p1.move, &"side_special", "pointing up")
	_steps(8)
	assert_eq(_p1.move, &"susanne_charge", "charging while B is held")
	assert_eq(_match.get_entities(Susanne, 0).size(), 0, "no Susanne while charging")


func test_tap_sends_her_close_and_weak() -> void:
	await _place(1)
	var her := _until_susanne()
	assert_not_null(her)
	assert_eq(_p1.move, &"susanne_point")
	assert_almost_eq(her.charge, 0.0, 0.03)
	assert_almost_eq(her.global_position, FEET + Vector2(12, 0), Vector2(0.5, 0.5), "appears in front")
	_steps(_data().glide_frames)
	assert_almost_eq(her.global_position.x, FEET.x + 32.0, 0.5, "reach_min")


func test_full_charge_releases_by_itself_and_goes_far() -> void:
	await _place(200)
	var her := _until_susanne()
	assert_not_null(her)
	assert_eq(her.charge, 1.0)
	_steps(_data().glide_frames)
	assert_almost_eq(her.global_position.x, FEET.x + 112.0, 0.5, "reach_max")


func test_he_is_free_after_pointing() -> void:
	await _place(1)
	_until_susanne()
	_steps(_data().point_frames + 1)
	assert_ne(_p1.state, Fighter.State.ATTACK)


func test_she_fades_and_goes() -> void:
	await _place(1)
	var her := _until_susanne()
	var d := _data()
	assert_true(her.removed_with_owner(), "goes with him on a KO")
	_steps(d.glide_frames + d.windup_frames + d.punch_frames + d.fade_frames + 2)
	assert_eq(_match.get_entities(Susanne, 0).size(), 0)


# --- The uppercut ---------------------------------------------------------------------------------


func test_tap_uppercut_launches_up_and_forward() -> void:
	await _place(1, Vector2(284, 192))
	_until_susanne()
	_steps(_data().glide_frames + _data().windup_frames + 1)
	assert_almost_eq(_p2.percent, 8.0, 0.5)
	assert_eq(_p2.state, Fighter.State.HITSTUN)
	assert_lt(_p2.velocity.y, 0.0, "up")
	assert_gt(_p2.velocity.x, 0.0, "a little forward")
	assert_gt(-_p2.velocity.y, _p2.velocity.x * 3.0, "mostly up")


func test_full_charge_hits_hard() -> void:
	await _place(200, Vector2(362, 192))
	_until_susanne()
	_steps(_data().glide_frames + _data().windup_frames + 1)
	assert_almost_eq(_p2.percent, 16.0, 0.5)


func test_out_of_reach_is_safe() -> void:
	await _place(1, Vector2(340, 192))
	_until_susanne()
	_steps(40)
	assert_eq(_p2.percent, 0.0)


func test_hits_once() -> void:
	await _place(1, Vector2(284, 192))
	_until_susanne()
	_steps(_data().glide_frames + _data().windup_frames + 1)
	var percent := _p2.percent
	for i in 3:
		_p2.spawn_at(Vector2(284, 192), -1)
		_p2.percent = percent
		_steps(1)
	assert_eq(_p2.percent, percent)


func test_shield_blocks_it() -> void:
	await _place(1, Vector2(284, 192))
	var shield := FighterInput.new()
	shield.shield_held = true
	var holds: Array[FighterInput] = []
	for i in 60:
		holds.append(shield)
	_match.set_controller(1, ScriptedController.new(holds))
	_until_susanne()
	_steps(_data().glide_frames + _data().windup_frames + 1)
	assert_eq(_p2.percent, 0.0)


func test_points_left_when_held_left() -> void:
	await _place(1, Vector2(196, 192), -1)
	var her := _until_susanne()
	assert_eq(her.facing, -1)
	_steps(_data().glide_frames)
	assert_almost_eq(her.global_position.x, FEET.x - 32.0, 0.5)
	_steps(_data().windup_frames + 1)
	assert_gt(_p2.percent, 0.0)
	assert_lt(_p2.velocity.x, 0.0, "launched left")


# --- Limits ---------------------------------------------------------------------------------------


func test_one_susanne_at_a_time() -> void:
	await _place(1)
	_until_susanne()
	_steps(_data().point_frames + 2)
	var again := FighterInput.new()
	again.special_pressed = true
	again.special_held = true
	again.move_x = 1.0
	_match.set_controller(0, ScriptedController.new([again]))
	_steps(1)
	assert_ne(_p1.move, &"side_special", "nothing while she's out")


func test_hit_while_charging_cancels_her() -> void:
	await _place(60)
	_steps(12)
	assert_eq(_p1.move, &"susanne_charge")
	_p1.take_hit(_p1.stats.moveset.jab, -1, 300.0)
	_steps(40)
	assert_eq(_match.get_entities(Susanne, 0).size(), 0)


# --- The menace effect (presentation) ---------------------------------------------------------------


## Drawn by a MenaceLayer under his visuals, in front of the platforms' front faces and the fighters.
func test_menace_draws_in_front_of_platforms() -> void:
	await _place(30)
	_steps(10)
	await wait_process_frames(3)
	var layer := _p1.get_node("Visuals").get_node_or_null("MenaceLayer") as MenaceLayer
	assert_not_null(layer, "made on his first drawing")
	if layer == null:
		return
	var front := _match.get_stage().get_node("PlatformFront") as Node2D
	assert_gt(layer.z_index + (_p1.get_node("Visuals") as Node2D).z_index, front.z_index)
	assert_eq(layer.get_child_count(), 0)
