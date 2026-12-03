extends GutTest
## Magnus's element specials (docs/specs/characters/magnus.md#magnus--the-avatar): crying,
## the aimed fireball, the fart burst and the angry earth smash. P1 is Magnus,
## P2 Casper (default moves). Scripted [idle, special] starts a special on step 2, so frame N of it
## is step N + 1. Main platform top y 192 (x 96…384).

const MATCH_SCENE := preload("res://match/match.tscn")
const MAGNUS := "slot_14"

var _match: Match
var _p1: Fighter
var _p2: Fighter
var _saved_ids: Array[String] = []


func before_each() -> void:
	_saved_ids = [Game.character_id, Game.p2_character_id]
	Game.character_id = MAGNUS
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


## [idle, special with `x` / up / down held].
func _special(x := 0.0, up := false, down := false) -> Array[FighterInput]:
	var special := FighterInput.new()
	special.special_pressed = true
	special.special_held = true
	special.move_x = x
	special.up_held = up
	special.down_held = down
	var inputs: Array[FighterInput] = [FighterInput.new(), special]
	return inputs


# --- Data -----------------------------------------------------------------------------------------


func test_magnus_has_his_own_specials_and_default_normals() -> void:
	var defaults := (load("res://fighter/default_stats.tres") as FighterStats).moveset
	var moves := _p1.stats.moveset
	for name in ["neutral_special", "side_special", "up_special", "down_special"]:
		assert_ne(moves.get(name), defaults.get(name), name)
	for name in ["jab", "side_tilt", "up_tilt", "down_tilt", "neutral_air", "down_special_dive"]:
		assert_eq(moves.get(name), defaults.get(name), name)
	assert_true(moves.ability is AvatarData)
	assert_true(moves.neutral_special.ability is CryData)
	assert_true(moves.side_special.ability is FireballData)
	assert_true(moves.up_special.ability is FartData)
	assert_true(moves.down_special.ability is AngryData)


func test_up_and_down_special_numbers() -> void:
	var up := _p1.stats.moveset.up_special
	assert_eq([up.startup, up.active, up.launch_speed, up.drift_speed], [4, 12, 440.0, 90.0])
	assert_eq([up.hitbox_center, up.hitbox_size], [Vector2(0, -16), Vector2(56, 40)])
	assert_eq([up.damage, up.base_knockback, up.knockback_growth, up.angle_deg], [4.0, 250.0, 0.6, 40.0])
	assert_eq(up.direction, MoveData.Direction.AWAY)
	var down := _p1.stats.moveset.down_special
	assert_eq([down.startup, down.active, down.recovery], [10, 6, 12])
	assert_eq([down.hitbox_center, down.hitbox_size], [Vector2(0, -10), Vector2(58, 18)])
	assert_eq([down.damage, down.base_knockback, down.knockback_growth, down.angle_deg],
		[10.0, 200.0, 1.5, 80.0])


func test_crying_numbers() -> void:
	var move := _p1.stats.moveset.neutral_special
	var cry := move.ability as CryData
	assert_eq([move.startup, move.active, move.recovery], [8, 0, 12])
	assert_eq([cry.pairs, cry.interval], [6, 4])
	assert_eq([move.projectile_speed, cry.rise_speed, cry.gravity, move.projectile_lifetime],
		[200.0, 120.0, 900.0, 60])
	assert_eq(move.hitbox_size, Vector2(8, 8))
	assert_eq([move.damage, move.base_knockback, move.knockback_growth, move.angle_deg],
		[1.5, 70.0, 0.25, 15.0])
	assert_eq(cry.eyes.size(), 2, "front eye, back eye")
	assert_gt(cry.eyes[0].x, cry.eyes[1].x, "the front eye is ahead of the back one")


# --- Crying ---------------------------------------------------------------------------------------


func _cry() -> CryData:
	return _p1.stats.moveset.neutral_special.ability as CryData


func _tears() -> Array[MatchEntity]:
	return _match.get_entities(Tear, 0)


func test_crying_has_no_charge_and_sheds_six_pairs_of_tears() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _special())
	_steps(2)
	assert_eq(_p1.move, &"cry")
	_steps(6)  # Step 8: frame 7, nothing yet.
	assert_eq(_tears().size(), 0)
	_steps(1)  # Step 9: frame 8, the first pair.
	assert_eq(_tears().size(), 2)
	_steps(4)  # Step 13: the second.
	assert_eq(_tears().size(), 4)
	_steps(16)  # Step 29: the sixth (frame 28).
	assert_eq(_tears().size(), 12)
	_steps(4)
	assert_eq(_tears().size(), 12, "no more after the sixth")


func test_a_pair_leaves_both_eyes_one_forward_one_back() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _special())
	_steps(9)
	var pair := _tears()
	var front := pair[0] as Tear if (pair[0] as Tear).velocity.x > 0.0 else pair[1] as Tear
	var back := pair[1] as Tear if front == pair[0] else pair[0] as Tear
	var feet := Vector2(200, 192)
	assert_eq(front.global_position, feet + _cry().eyes[0])
	assert_eq(back.global_position, feet + _cry().eyes[1])
	assert_eq(front.velocity, Vector2(200, -120))
	assert_eq(back.velocity, Vector2(-200, -120))


func test_facing_left_the_eyes_and_tears_are_mirrored() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _special())
	_p1.facing = -1
	_steps(9)
	var feet := Vector2(200, 192)
	var starts: Array[Vector2] = []
	for tear: Tear in _tears():
		starts.append(tear.global_position)
		if tear.velocity.x < 0.0:
			assert_eq(tear.global_position, feet + Vector2(-_cry().eyes[0].x, _cry().eyes[0].y),
				"the front tear flies left from the front eye")
	assert_eq(starts.size(), 2)


func test_tears_fly_in_falling_arcs() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _special())
	_steps(9)
	var tear := _tears()[0] as Tear
	var start := tear.global_position
	var side := signf(tear.velocity.x)
	var dt := 1.0 / 60.0
	var highest := start.y
	for n in range(1, 23):
		_steps(1)
		highest = minf(highest, tear.global_position.y)
		assert_almost_eq(tear.global_position.x, start.x + side * 200.0 * dt * n, 0.01)
		# Moved by its velocity, then gravity: y0 + vy0·n·dt + g·dt²·n(n−1)/2.
		assert_almost_eq(tear.global_position.y,
			start.y - 120.0 * dt * n + 900.0 * dt * dt * n * (n - 1) / 2.0, 0.01)
	assert_lt(highest, start.y - 5.0, "it rises first")
	assert_gt(tear.global_position.y, start.y, "then falls below his eyes")


func test_a_tear_is_gone_when_it_lands_on_the_floor() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _special())
	_steps(9)
	var pair := _tears()
	for i in 40:
		_steps(1)
		for tear: Tear in pair:
			if tear in _tears():
				assert_lte(tear.global_position.y, 192.0, "never below the floor")
	for tear: Tear in pair:
		assert_false(tear in _tears(), "landed")
		assert_lt(tear.age, 60, "gone before its time ran out")


func test_crying_ends_twelve_frames_after_the_last_pair() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _special())
	_steps(41)  # Last pair on frame 28; frame 40 (step 41) is the move's last.
	assert_eq(_p1.move, &"cry")
	_steps(1)
	assert_ne(_p1.state, Fighter.State.ATTACK)


func _first_hit_percent(steps: int) -> float:
	for i in steps:
		_steps(1)
		if _p2.percent > 0.0:
			return _p2.percent
	return 0.0


func test_a_tear_hits_in_front_for_one_and_a_half() -> void:
	await _place(Vector2(200, 192), Vector2(260, 192), _special())
	assert_almost_eq(_first_hit_percent(40), 1.5, 0.001)


func test_a_tear_hits_behind_him_too() -> void:
	await _place(Vector2(200, 192), Vector2(140, 192), _special())
	assert_almost_eq(_first_hit_percent(40), 1.5, 0.001)
	assert_lt(_p2.velocity.x, 0.0, "pushed on the way the tear flew")


func test_crying_draws_his_cry_strip() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _special())
	var textures := FighterVisuals.textures_for(MAGNUS)
	assert_true(textures.has("cry"))
	var cry := _p1.ability(CryAbility) as CryAbility
	assert_eq(cry.strip(textures), [], "not outside the move")
	_steps(2)  # Frame 1: the lip wobbles.
	assert_eq(cry.strip(textures), [textures["cry"], 1, 4, 0])
	_steps(8)  # Frame 9: wailing.
	assert_eq(cry.strip(textures)[3], 1)
	_steps(4)  # Frame 13: the other wail.
	assert_eq(cry.strip(textures)[3], 2)
	_steps(20)  # Frame 33: the sniffle.
	assert_eq(cry.strip(textures)[3], 3)


func test_the_cry_strip_has_tear_streaks_below_his_eyes() -> void:
	var image := (FighterVisuals.textures_for(MAGNUS)["cry"] as Texture2D).get_image()
	var width := image.get_width() / 4
	for drawing in 4:
		var blue := 0
		for y in image.get_height():
			for x in width:
				var c := image.get_pixel(drawing * width + x, y)
				if c.a > 0.5 and c.b > 0.85 and c.r < 0.7:
					blue += 1
		assert_gte(blue, 4, "drawing %d has tear streaks" % drawing)


# --- Fireball -------------------------------------------------------------------------------------


func test_fireball_aims_at_the_head_of_a_foe_in_front_and_hits_for_seven() -> void:
	await _place(Vector2(200, 192), Vector2(330, 192), _special(1.0))
	_steps(10)
	var hurt := _p2.get_hurtbox_rect()
	_steps(1)  # Frame 10: the fireball appears.
	var balls := _match.get_entities(Fireball, 0)
	assert_eq(balls.size(), 1)
	var ball := balls[0] as Fireball
	var at := Vector2(216, 178)
	assert_eq(ball.global_position, at)
	var head := Vector2(hurt.get_center().x, hurt.position.y + hurt.size.y * 0.15)
	assert_almost_eq(ball.velocity.length(), 260.0, 0.01)
	assert_almost_eq(ball.velocity.normalized().dot((head - at).normalized()), 1.0, 0.0001,
		"flies straight at the head")
	_steps(1)
	assert_almost_eq(ball.global_position, at + ball.velocity / 60.0, Vector2(0.01, 0.01))
	_steps(40)
	assert_eq(_p2.percent, 5.0)
	assert_eq(_match.get_entities(Fireball, 0).size(), 0, "gone on the hit")


func test_fireball_aims_down_at_a_lower_head() -> void:
	await _place(Vector2(200, 192), Vector2(330, 192), _special(1.0))
	_p1.global_position.y = 120.0  # High above: the head is below the hand.
	_p1.velocity = Vector2.ZERO
	_steps(11)
	var ball := _match.get_entities(Fireball, 0)[0] as Fireball
	assert_gt(ball.velocity.y, 0.0, "aimed downward")


func test_fireball_flies_straight_with_nobody_in_front() -> void:
	await _place(Vector2(200, 192), Vector2(150, 192), _special(1.0))
	_steps(11)
	var ball := _match.get_entities(Fireball, 0)[0] as Fireball
	assert_eq(ball.velocity, Vector2(260, 0), "the foe behind him isn't aimed at")


func test_fireball_flies_straight_with_the_foe_out_of_range() -> void:
	await _place(Vector2(120, 192), Vector2(545, 180), _special(1.0))
	_steps(11)  # Fireball at x 136; the foe over 400 px away.
	var ball := _match.get_entities(Fireball, 0)[0] as Fireball
	assert_eq(ball.velocity, Vector2(260, 0))


func test_no_second_fireball_within_the_throw_cooldown() -> void:
	var inputs := _special(1.0)
	for i in 30:
		inputs.append(FighterInput.new())
	inputs.append_array(_special(1.0))
	await _place(Vector2(150, 192), Vector2(380, 192), inputs)
	_steps(34)
	assert_eq(_match.get_entities(Fireball, 0).size(), 1)
	assert_ne(_p1.state, Fighter.State.ATTACK, "Side+B does nothing within 40 ticks of the throw")


func test_a_second_fireball_after_the_cooldown() -> void:
	var inputs := _special(1.0)
	for i in 50:
		inputs.append(FighterInput.new())
	inputs.append_array(_special(1.0))
	await _place(Vector2(150, 192), Vector2(380, 192), inputs)
	assert_eq(_seen(Fireball, 80), 2, "Side+B throws again 40 ticks after the first")


func test_the_fireball_roars_as_it_appears() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _special(1.0))
	var sounds := _p1.get_node("Sounds") as FighterSounds
	var heard: Array[AudioStream] = []
	sounds.played.connect(func(_sound: StringName) -> void: heard.append(sounds.last_stream))
	_steps(15)
	assert_eq(heard.count(load("res://characters/magnus/sounds/fire.wav")), 1)


# --- Fart burst -----------------------------------------------------------------------------------


func test_fart_burst_launches_him_high_and_blows_others_away() -> void:
	await _place(Vector2(200, 192), Vector2(185, 192), _special(0.0, true))
	_steps(6)  # Frame 5: launch and burst.
	assert_almost_eq(_p1.velocity.y, -440.0 + 0.0, 20.0)
	assert_eq(_p2.percent, 4.0)
	assert_lt(_p2.velocity.x, 0.0, "blown away to the left (he was left of Magnus)")


func test_the_fart_cloud_is_left_where_he_took_off() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _special(0.0, true))
	var fart := _p1.stats.moveset.up_special.ability as FartData
	assert_eq([fart.offset, fart.cloud_ticks], [Vector2(-5, -8), 45])
	_steps(4)
	assert_eq(_match.get_entities(FartCloud, 0).size(), 0, "not before frame 4")
	_steps(1)  # Frame 4: the tick before the launch.
	var clouds := _match.get_entities(FartCloud, 0)
	assert_eq(clouds.size(), 1)
	var cloud := clouds[0] as FartCloud
	assert_eq(cloud.global_position, Vector2(195, 184))
	_steps(20)
	assert_lt(_p1.global_position.y, 150.0, "he's gone up")
	assert_eq(cloud.global_position, Vector2(195, 184), "the cloud hangs where it was")
	_steps(24)  # 44 ticks old.
	assert_true(cloud in _match.get_entities(FartCloud, 0))
	_steps(1)  # 45 ticks old.
	assert_false(cloud in _match.get_entities(FartCloud, 0))


func test_facing_left_the_cloud_is_behind_him_on_the_right() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _special(0.0, true))
	_p1.facing = -1
	_steps(5)
	assert_eq(_match.get_entities(FartCloud, 0)[0].global_position, Vector2(205, 184))


func test_the_fart_cloud_hits_nobody() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _special(0.0, true))
	_steps(6)
	var hits: Array[Dictionary] = []
	var cloud := _match.get_entities(FartCloud, 0)[0] as FartCloud
	_p2.global_position = cloud.global_position
	cloud.collect_hits(_match, hits)
	assert_eq(hits.size(), 0)


func test_the_fart_burst_farts() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _special(0.0, true))
	var sounds := _p1.get_node("Sounds") as FighterSounds
	var heard: Array[AudioStream] = []
	sounds.played.connect(func(_sound: StringName) -> void: heard.append(sounds.last_stream))
	_steps(15)
	assert_eq(heard.count(load("res://characters/magnus/sounds/fart.wav")), 1)


# --- Angry earth smash ----------------------------------------------------------------------------


func test_earth_smash_hits_on_both_sides() -> void:
	await _place(Vector2(200, 192), Vector2(172, 192), _special(0.0, false, true))
	_steps(12)  # Frame 11: the burst.
	assert_eq(_p2.percent, 10.0)
	assert_lt(_p2.velocity.x, 0.0)


func test_the_earth_smash_draws_his_angry_strip() -> void:
	await _place(Vector2(200, 192), Vector2(380, 192), _special(0.0, false, true))
	var textures := FighterVisuals.textures_for(MAGNUS)
	assert_true(textures.has("angry"))
	var angry := _p1.ability(AngryAbility) as AngryAbility
	assert_eq(angry.strip(textures), [], "not outside the move")
	# The down special's own drawings, on the angry strip's first five.
	var timing: Dictionary = FighterVisuals.ANIMATIONS["down_special"]
	var seen := {}
	_steps(1)
	for i in 26:
		_steps(1)
		if _p1.move != &"down_special":
			break
		var drawing := FighterVisuals.frame_index(timing.ticks, false, _p1.state_frame)
		seen[drawing] = true
		assert_eq(angry.strip(textures), [textures["angry"], 1, 6, drawing],
			"frame %d" % _p1.state_frame)
	assert_eq(seen.size(), 5, "all five drawings shown")


func test_the_dive_is_angry_too() -> void:
	await _place(Vector2(200, 100), Vector2(380, 192), _special(0.0, false, true))
	_steps(2)
	assert_eq(_p1.move, &"down_special_dive")
	var textures := FighterVisuals.textures_for(MAGNUS)
	var angry := _p1.ability(AngryAbility) as AngryAbility
	assert_eq(angry.strip(textures), [textures["angry"], 1, 6, 5])


func test_the_angry_face_is_red() -> void:
	var image := (FighterVisuals.textures_for(MAGNUS)["angry"] as Texture2D).get_image()
	var normal := (FighterVisuals.textures_for(MAGNUS)["down_special"] as Texture2D).get_image()
	var red_face := 0
	for y in 40:  # The head (top of the drawing).
		for x in 64:
			var c := image.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if c.r > 0.75 and c.g < 0.45 and c.b < 0.4:
				red_face += 1
	assert_gt(red_face, 60, "a flushed face")
	assert_eq(image.get_height(), normal.get_height())


## The distinct entities of `kind` of P1's seen over `steps` steps.
func _seen(kind: Variant, steps: int) -> int:
	var seen := {}
	for i in steps:
		_match.step()
		for entity in _match.get_entities(kind, 0):
			seen[entity] = true
	return seen.size()
