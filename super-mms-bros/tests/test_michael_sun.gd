extends GutTest
## Michael's up special, the little sun (docs/specs/characters/michael.md#michael-bech--little-sun):
## 50 / 0 / 14 frames, no lift; his hand goes up and on frames 11–50 a sun above it burns whoever
## is in its 60×60 heat aura (2 %, again every 12 ticks). Each sun is one of 3 sunburn steps,
## back to none at every spawn. P1 is Michael, facing right; scripted [idle, Up+B, …] starts it on
## step 2 (frame f is reached after step f + 1). Main platform top y 192 (x 96…384).

const MATCH_SCENE := preload("res://match/match.tscn")
const MICHAEL := "slot_05"

var _match: Match
var _p1: Fighter
var _p2: Fighter
var _saved_ids: Array[String] = []
var _match_steps: int = 0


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
	_match_steps = 0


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
	_match_steps += count


## Steps to the end of Michael's frame `frame` of a sun started on step 2.
func _to_frame(frame: int) -> void:
	_steps(frame + 1 - _match_steps)


func _up_special() -> FighterInput:
	var input := FighterInput.new()
	input.special_pressed = true
	input.special_held = true
	input.up_held = true
	return input


## [idle, Up+B, then `gap` idle ticks] × times.
func _suns(times := 1, gap := 70) -> Array[FighterInput]:
	var inputs: Array[FighterInput] = []
	for i in times:
		inputs.append(FighterInput.new())
		inputs.append(_up_special())
		for j in gap:
			inputs.append(FighterInput.new())
	return inputs


func _held(ticks: int, make: Callable) -> Array[FighterInput]:
	var inputs: Array[FighterInput] = []
	for i in ticks:
		inputs.append(make.call())
	return inputs


func _sun() -> SunAbility:
	return _p1.ability(SunAbility) as SunAbility


## Steps to `frame`, putting P2 back at `at` (standing still) after every step.
func _hold_p2_to_frame(frame: int, at: Vector2) -> void:
	while _match_steps < frame + 1:
		_steps(1)
		_p2.global_position = at
		_p2.velocity = Vector2.ZERO


# --- Data -----------------------------------------------------------------------------------------


func test_the_sun_matches_the_spec() -> void:
	var sun := _p1.stats.moveset.up_special
	assert_eq([sun.startup, sun.active, sun.recovery], [50, 0, 14])
	var data := sun.ability as SunData
	assert_not_null(data, "Michael's up special is the sun")
	assert_eq([data.raise_frames, data.heat_interval], [10, 12])
	assert_eq(data.burn_steps, 3)
	var heat := data.heat_hit
	assert_eq(heat.hitbox_center, Vector2(1, -44))
	assert_eq(heat.hitbox_size, Vector2(60, 60))
	assert_eq([heat.damage, heat.base_knockback, heat.angle_deg], [2.0, 40.0, 50.0])
	assert_almost_eq(heat.knockback_growth, 0.1, 0.001)
	var flare := data.flare_hit
	assert_eq([flare.hitbox_center, flare.hitbox_size], [Vector2(1, -44), Vector2(60, 60)])
	assert_eq([flare.damage, flare.base_knockback, flare.angle_deg], [5.0, 190.0, 60.0])
	assert_almost_eq(flare.knockback_growth, 2.0, 0.001)


func test_nobody_else_has_a_sun() -> void:
	var default := (load("res://fighter/default_stats.tres") as FighterStats).moveset
	assert_null(default.up_special.ability)
	assert_null(_p2.ability(SunAbility))


# --- The move -------------------------------------------------------------------------------------


func test_on_the_ground_he_stays_put_for_64_frames() -> void:
	await _place(Vector2(240, 192), Vector2(380, 192), _suns())
	_to_frame(1)
	assert_eq([_p1.state, _p1.move], [Fighter.State.ATTACK, &"sun"])
	var at := _p1.global_position
	_to_frame(64)
	assert_eq([_p1.state, _p1.move], [Fighter.State.ATTACK, &"sun"], "still on frame 64")
	assert_almost_eq(_p1.global_position.x, at.x, 0.01)
	assert_almost_eq(_p1.global_position.y, at.y, 0.01, "no lift")
	_to_frame(65)
	assert_ne(_p1.state, Fighter.State.ATTACK, "done after 64 frames")


func test_in_the_air_there_is_no_lift() -> void:
	await _place(Vector2(240, 60), Vector2(380, 192), _suns())
	_to_frame(1)
	assert_eq(_p1.move, &"sun")
	assert_true(_p1.up_special_available, "doesn't use up the up special")
	assert_gte(_p1.velocity.y, 0.0, "no jump boost")
	var y := _p1.global_position.y
	_to_frame(8)
	assert_gt(_p1.global_position.y, y, "he keeps falling")


func test_ending_in_the_air_leaves_him_free() -> void:
	# Off the stage's left side, high up: 64 frames of falling end above the blast zone's bottom.
	await _place(Vector2(40, -120), Vector2(400, 192), _suns())
	_to_frame(65)
	assert_false(_p1.is_on_floor())
	assert_eq(_p1.state, Fighter.State.AIR, "free to act, not helpless")


func test_usable_again_right_away() -> void:
	await _place(Vector2(240, 192), Vector2(380, 192), _suns(2, 64))
	_to_frame(64 + 3)
	assert_eq([_p1.state, _p1.move], [Fighter.State.ATTACK, &"sun"], "the second sun")


# --- The heat aura --------------------------------------------------------------------------------


func test_the_aura_burns_someone_close_once_the_sun_is_out() -> void:
	await _place(Vector2(240, 192), Vector2(266, 192), _suns())
	_to_frame(10)
	assert_eq(_p2.percent, 0.0, "nothing while the hand goes up")
	_to_frame(11)
	assert_eq(_p2.percent, 2.0, "burnt on frame 11")
	assert_eq(_p2.state, Fighter.State.HITSTUN)
	assert_gt(_p2.velocity.x, 0.0, "pushed away from the sun")


func test_it_burns_again_every_12_ticks() -> void:
	var at := Vector2(266, 192)
	await _place(Vector2(240, 192), at, _suns())
	_hold_p2_to_frame(11, at)
	assert_eq(_p2.percent, 2.0)
	_hold_p2_to_frame(22, at)
	assert_eq(_p2.percent, 2.0, "not again for 11 ticks")
	_hold_p2_to_frame(23, at)
	assert_eq(_p2.percent, 4.0, "again 12 ticks later")
	_hold_p2_to_frame(49, at)
	assert_eq(_p2.percent, 8.0, "4 burns (frames 11, 23, 35, 47)")


func test_the_sun_flares_on_its_last_frame_and_launches() -> void:
	var at := Vector2(266, 192)
	await _place(Vector2(240, 192), at, _suns())
	_hold_p2_to_frame(49, at)
	_p2.percent = 120.0
	_to_frame(50)
	assert_almost_eq(_p2.percent, 125.0, 0.001, "the flare hits though the last burn was 3 ticks ago")
	assert_eq(_p2.state, Fighter.State.HITSTUN)
	assert_lt(_p2.velocity.y, -350.0, "launched up and away")
	assert_gt(_p2.velocity.x, 200.0)


func test_a_small_burn_barely_moves_someone_at_high_percent() -> void:
	await _place(Vector2(240, 192), Vector2(266, 192), _suns())
	_p2.percent = 120.0
	_to_frame(11)
	assert_almost_eq(_p2.percent, 122.0, 0.001)
	assert_lt(_p2.velocity.length(), 300.0, "the burns don't launch: only the flare does")


func test_someone_behind_the_sun_is_pushed_the_other_way() -> void:
	await _place(Vector2(240, 192), Vector2(226, 192), _suns())
	_to_frame(11)
	assert_eq(_p2.percent, 2.0)
	assert_lt(_p2.velocity.x, 0.0, "left of the sun's center: pushed left")


func test_someone_far_away_is_not_burnt() -> void:
	await _place(Vector2(240, 192), Vector2(300, 192), _suns())
	_to_frame(64)
	assert_eq(_p2.percent, 0.0)


func test_a_shield_blocks_it() -> void:
	var shield := func() -> FighterInput:
		var input := FighterInput.new()
		input.shield_held = true
		return input
	await _place(Vector2(240, 192), Vector2(266, 192), _suns(), _held(80, shield))
	_to_frame(5)
	var health := _p2.shield_health
	_to_frame(11)
	assert_eq(_p2.percent, 0.0)
	assert_lt(_p2.shield_health, health, "the shield takes it")


func test_a_hit_stops_the_sun() -> void:
	var at := Vector2(266, 192)
	await _place(Vector2(240, 192), at, _suns())
	_hold_p2_to_frame(11, at)
	_p1.take_hit(_p1.stats.moveset.jab, -1, _p2.global_position.x)
	_hold_p2_to_frame(40, at)
	assert_eq(_p2.percent, 2.0, "no more burns once he's hit")


# --- Sunburn --------------------------------------------------------------------------------------


func test_each_sun_burns_him_a_little() -> void:
	await _place(Vector2(240, 192), Vector2(380, 192), _suns(2))
	assert_eq(_sun().burn(), 0.0)
	_to_frame(10)
	assert_eq(_sun().burn(), 0.0, "not before the sun is out")
	_to_frame(11)
	assert_almost_eq(_sun().burn(), 1.0 / 3.0, 0.001)
	_to_frame(72 + 11)
	assert_almost_eq(_sun().burn(), 2.0 / 3.0, 0.001, "the second sun")


func test_a_sun_stopped_before_it_comes_out_doesnt_burn() -> void:
	await _place(Vector2(240, 192), Vector2(380, 192), _suns())
	_to_frame(5)
	_p1.take_hit(_p1.stats.moveset.jab, -1, 300.0)
	_to_frame(40)
	assert_eq(_sun().burn(), 0.0)


func test_the_sunburn_stops_at_the_max() -> void:
	await _place(Vector2(240, 192), Vector2(380, 192), _suns(7, 64))
	_steps(66 * 3)
	assert_almost_eq(_sun().burn(), 1.0, 0.001, "fully burnt after 3 suns")
	_steps(66 * 4)
	assert_almost_eq(_sun().burn(), 1.0, 0.001, "7 suns, still fully burnt")


func test_a_new_stock_clears_the_sunburn() -> void:
	await _place(Vector2(240, 192), Vector2(380, 192), _suns())
	_to_frame(20)
	assert_gt(_sun().burn(), 0.0)
	_p1.spawn_at(Vector2(240, 192), 1)
	assert_eq(_sun().burn(), 0.0)


## The shader's skin colors are the ones his drawings use (all four appear in his idle strip).
func test_the_sunburn_colors_are_his_skin() -> void:
	var idle := (load("res://assets/fighters/%s/fighter_idle.png" % MICHAEL) as Texture2D).get_image()
	var found := {}
	for y in idle.get_height():
		for x in idle.get_width():
			var c := idle.get_pixel(x, y)
			if c.a > 0.5:
				found[Color8(c.r8, c.g8, c.b8)] = true
	for skin: Color in SunAbility.SKIN:
		assert_true(found.has(skin), "his drawings use %s" % skin)
	assert_eq(SunAbility.SKIN.size(), SunAbility.BURNT.size())


func test_the_sunburn_material_follows_the_burn() -> void:
	await _place(Vector2(240, 192), Vector2(380, 192), _suns())
	_to_frame(20)
	var material := _sun().sunburn_material()
	assert_almost_eq(float(material.get_shader_parameter("burn")), 1.0 / 3.0, 0.001)


# --- Drawings -------------------------------------------------------------------------------------


func test_sun_drawings_follow_the_move() -> void:
	var expected := {1: 0, 5: 0, 6: 1, 10: 1, 11: 2, 50: 2, 51: 3, 64: 3}
	for ticks: int in expected:
		assert_eq(SunAbility.sun_drawing(ticks), expected[ticks], "tick %d" % ticks)


func test_the_sun_strip_has_4_drawings() -> void:
	var textures := FighterVisuals.textures_for(MICHAEL)
	assert_true(textures.has("sun"))
	var strip: Texture2D = textures["sun"]
	assert_eq(strip.get_width(), strip.get_height() * 4)


func test_the_sun_draws_from_his_own_strip() -> void:
	await _place(Vector2(240, 192), Vector2(380, 192), _suns())
	_to_frame(20)
	var textures := FighterVisuals.textures_for(MICHAEL)
	var own := _sun().strip(textures)
	assert_eq(own[0], textures["sun"])
	assert_eq(own.slice(2), [4, 2])
	_to_frame(70)
	assert_eq(_sun().strip(textures), [], "not outside the move")
