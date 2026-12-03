extends GutTest
## Gitte's scissors and stances (docs/specs/characters/gitte.md#gitte--scissors-and-stances). P1 is Gitte;
## scripted [idle, input] starts a move on step 2, so its frame N is step N + 1.

const MATCH_SCENE := preload("res://match/match.tscn")
const GITTE := "slot_02"

var _match: Match
var _p1: Fighter
var _p2: Fighter
var _saved_ids: Array[String] = []


func before_each() -> void:
	_saved_ids = [Game.character_id, Game.p2_character_id]
	Game.character_id = GITTE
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
		stance := StanceAbility.Stance.PLUS) -> void:
	_p1.spawn_at(p1_at, 1)
	_p2.spawn_at(p2_at, -1)
	_stance().stance = stance
	_match.set_controller(0, ScriptedController.new(p1_inputs))
	_match.set_controller(1, ScriptedController.new([]))
	await wait_physics_frames(1)


func _steps(count: int) -> void:
	for i in count:
		_match.step()


## [idle, the move, `gap` idle ticks] × times. kind: "jab", "cut" (a tap of neutral special),
## "volley", "switch".
func _moves(kind: String, times := 1, gap := 30) -> Array[FighterInput]:
	var inputs: Array[FighterInput] = []
	for i in times:
		var press := FighterInput.new()
		match kind:
			"jab":
				press.attack_pressed = true
			"cut":
				press.special_pressed = true
			"volley":
				press.special_pressed = true
				press.special_held = true
				press.move_x = 1.0
			"switch":
				press.special_pressed = true
				press.special_held = true
				press.down_held = true
		inputs.append(FighterInput.new())
		inputs.append(press)
		for j in gap:
			inputs.append(FighterInput.new())
	return inputs


func _stances() -> StanceData:
	return _p1.stats.moveset.down_special.ability as StanceData


# --- Data -----------------------------------------------------------------------------------------


## Her tilts and aerials are swung with the scissors: the default's timing and hit values, but the
## hitbox reaches further (the outer edge of its box 6-8 px further out).
func test_scissor_normals_reach_further() -> void:
	var defaults := (load("res://fighter/default_stats.tres") as FighterStats).moveset
	var moves := _p1.stats.moveset
	for name in ["side_tilt", "up_tilt", "down_tilt", "neutral_air", "forward_air", "back_air",
			"up_air", "down_air"]:
		var mine: MoveData = moves.get(name)
		var base: MoveData = defaults.get(name)
		assert_ne(mine, base, name)
		assert_eq([mine.startup, mine.active, mine.recovery, mine.damage, mine.base_knockback,
			mine.knockback_growth, mine.angle_deg], [base.startup, base.active, base.recovery,
			base.damage, base.base_knockback, base.knockback_growth, base.angle_deg], name)
		var a := Rect2(base.hitbox_center - base.hitbox_size / 2, base.hitbox_size)
		var b := Rect2(mine.hitbox_center - mine.hitbox_size / 2, mine.hitbox_size)
		assert_true(b.encloses(a), "%s: the old box is inside the new one" % name)
		assert_gt(b.get_area(), a.get_area(), name)


func test_gitte_has_her_own_specials() -> void:
	var defaults := (load("res://fighter/default_stats.tres") as FighterStats).moveset
	var moves := _p1.stats.moveset
	for name in ["neutral_special", "side_special", "down_special", "up_special"]:
		assert_ne(moves.get(name), defaults.get(name), name)
	assert_eq(moves.jab, defaults.jab, "the jab stays the default")
	var s := _stances()
	assert_eq([s.knockback, s.pull_cone_deg, s.pull_reach, s.pull_speed, s.small_scale,
		s.small_speed, s.large_scale, s.large_special], [1.25, 30.0, 120.0, 300.0, 0.75, 1.25, 1.25, 1.3])
	var volley := moves.side_special
	assert_eq([volley.projectile_count, volley.projectile_spread_deg, volley.damage], [3, 12.0, 4.0])
	var cut := moves.neutral_special
	assert_eq([cut.hitbox_center, cut.hitbox_size, cut.charge_frames], [Vector2(26, -16), Vector2(20, 12), 60])


func test_others_have_no_stance_effects() -> void:
	assert_null((load("res://fighter/default_stats.tres") as FighterStats).moveset.down_special.ability)


# --- Switching ------------------------------------------------------------------------------------


func test_down_special_cycles_the_stances() -> void:
	await _place(Vector2(150, 192), Vector2(380, 192), _moves("switch", 4, 20))
	assert_eq(_stance().stance, StanceAbility.Stance.PLUS, "starts in plus")
	_steps(8)
	assert_eq(_stance().stance, StanceAbility.Stance.PLUS, "not before frame 8")
	_steps(1)
	assert_eq(_stance().stance, StanceAbility.Stance.MINUS)
	_steps(22)
	assert_eq(_stance().stance, StanceAbility.Stance.DIVIDE)
	_steps(22)
	assert_eq(_stance().stance, StanceAbility.Stance.MULTIPLY)
	_steps(22)
	assert_eq(_stance().stance, StanceAbility.Stance.PLUS, "back to plus")


func test_stance_switch_is_short() -> void:
	await _place(Vector2(150, 192), Vector2(380, 192), _moves("switch"))
	_steps(16)
	assert_eq(_p1.state, Fighter.State.ATTACK)
	_steps(2)
	assert_ne(_p1.state, Fighter.State.ATTACK, "free after 15 frames")


func test_stance_switch_works_in_the_air() -> void:
	await _place(Vector2(150, 80), Vector2(380, 192), _moves("switch"))
	_steps(9)
	assert_eq(_stance().stance, StanceAbility.Stance.MINUS)
	assert_ne(_p1.move, &"down_special_dive")


func test_stance_resets_on_spawn() -> void:
	_stance().stance = StanceAbility.Stance.MULTIPLY
	_p1.spawn_at(Vector2(150, 192), 1)
	assert_eq(_stance().stance, StanceAbility.Stance.PLUS)


# --- The volley; plus: knockback -----------------------------------------------------------------


func test_volley_throws_three_in_a_fan() -> void:
	await _place(Vector2(150, 192), Vector2(60, 192), _moves("volley"))
	_steps(11)
	var angles: Array[float] = []
	for projectile in _match.get_projectiles():
		angles.append(projectile.angle_deg)
		assert_almost_eq(projectile.global_position, Vector2(166, 178), Vector2(4.1, 0.01))
	angles.sort()
	assert_eq(angles, [-12.0, 0.0, 12.0])


func test_no_new_volley_within_the_throw_cooldown() -> void:
	await _place(Vector2(150, 192), Vector2(60, 192), _moves("volley", 2, 10))
	_steps(11 + 12 + 11)
	assert_eq(_match.get_projectiles().size(), 3)


func test_a_new_volley_after_the_cooldown_while_the_first_flies() -> void:
	await _place(Vector2(150, 192), Vector2(60, 192), _moves("volley", 2, 50))
	_steps(11 + 52 + 1)
	assert_eq(_match.get_projectiles().size(), 6, "two volleys out at once")


## Steps until P2 is first hit; returns [P2's %, its launch speed].
func _first_hit(max_steps: int) -> Array:
	for i in max_steps:
		_match.step()
		if _p2.percent > 0.0:
			return [_p2.percent, _p2.velocity.length()]
	return [0.0, 0.0]


func _volley_hit(stance: StanceAbility.Stance) -> Array:
	# Only the straight one reaches P2 this far away. (A fresh start: no scissors still flying.)
	_match.reset()
	await _place(Vector2(150, 192), Vector2(330, 192), _moves("volley"), stance)
	return _first_hit(60)


func _jab_hit(stance: StanceAbility.Stance) -> Array:
	await _place(Vector2(150, 192), Vector2(165, 192), _moves("jab"), stance)
	return _first_hit(10)


func test_plus_knocks_harder() -> void:
	var plus: Array = await _jab_hit(StanceAbility.Stance.PLUS)
	var minus: Array = await _jab_hit(StanceAbility.Stance.MINUS)
	assert_gt(minus[1], 0.0, "the jab hit")
	assert_almost_eq(plus[1], minus[1] * 1.25, 0.01)


func test_plus_keeps_damage() -> void:
	assert_eq((await _jab_hit(StanceAbility.Stance.PLUS))[0], 3.0)


func test_plus_volley_knocks_harder() -> void:
	var plus: Array = await _volley_hit(StanceAbility.Stance.PLUS)
	var minus: Array = await _volley_hit(StanceAbility.Stance.MINUS)
	assert_eq([plus[0], minus[0]], [4.0, 4.0], "same damage")
	assert_almost_eq(plus[1], minus[1] * 1.25, 0.01)


# --- Minus: no healing ----------------------------------------------------------------------------


func test_minus_doesnt_heal() -> void:
	await _place(Vector2(150, 192), Vector2(165, 192), _moves("jab"), StanceAbility.Stance.MINUS)
	_p1.percent = 20.0
	_steps(10)
	assert_eq(_p2.percent, 3.0, "the jab hit")
	assert_eq(_p1.percent, 20.0)


# --- Minus: the tug ------------------------------------------------------------------------------


## A jab in minus, P2 at `p2_at`, stepped to just after its first active frame (frame 5 = step 6).
func _tug_jab(p2_at: Vector2, stance := StanceAbility.Stance.MINUS) -> void:
	await _place(Vector2(150, 192), p2_at, _moves("jab"), stance)
	_steps(6)


func _assert_not_tugged() -> void:
	assert_ne(_p2.state, Fighter.State.HITSTUN, "not tugged")
	assert_eq(_p2.velocity.x, 0.0, "not moved sideways")


func test_in_cone() -> void:
	var o := Vector2.ZERO
	var aim := Vector2(1, 0)
	assert_true(StanceAbility.in_cone(o, aim, Vector2(100, 0), 30.0, 120.0))
	assert_true(StanceAbility.in_cone(o, aim, Vector2(100, 50), 30.0, 120.0))
	assert_false(StanceAbility.in_cone(o, aim, Vector2(100, 70), 30.0, 120.0))
	assert_false(StanceAbility.in_cone(o, aim, Vector2(-100, 0), 30.0, 120.0))
	assert_false(StanceAbility.in_cone(o, aim, Vector2(130, 0), 30.0, 120.0))


func test_minus_tugs_in_front() -> void:
	await _tug_jab(Vector2(230, 192))
	assert_eq(_p2.state, Fighter.State.HITSTUN)
	assert_lt(_p2.velocity.x, 0.0, "toward her")
	assert_eq(_p2.percent, 0.0, "no damage")


func test_tug_points_at_her_center() -> void:
	# P2 in the air, up and in front: pulled down and back, straight at her.
	await _tug_jab(Vector2(230, 152))
	assert_eq(_p2.state, Fighter.State.HITSTUN)
	var to_her := (_p1.get_center() - _p2.get_center()).normalized()
	assert_gt(_p2.velocity.normalized().dot(to_her), 0.98)
	assert_gt(_p2.velocity.y, 0.0)


func test_tug_speed() -> void:
	await _tug_jab(Vector2(230, 192))
	assert_almost_eq(_p2.velocity.length(), 300.0, 1.0)
	await _place(Vector2(150, 192), Vector2(230, 192), _moves("jab"), StanceAbility.Stance.MINUS)
	_p2.percent = 150.0
	_steps(6)
	assert_almost_eq(_p2.velocity.length(), 300.0, 1.0, "doesn't grow with %")


func test_minus_doesnt_tug_behind() -> void:
	await _tug_jab(Vector2(70, 192))
	_assert_not_tugged()


func test_minus_doesnt_tug_too_far() -> void:
	await _tug_jab(Vector2(280, 192))
	_assert_not_tugged()


func test_minus_jab_up_close_hits_normally() -> void:
	await _tug_jab(Vector2(165, 192))
	assert_eq(_p2.percent, 3.0)
	assert_gt(_p2.velocity.x, 0.0, "the jab's launch, away from her")


func test_tug_happens_once() -> void:
	await _tug_jab(Vector2(230, 192))
	var frame := _p2.state_frame
	_steps(2)
	assert_eq(_p2.state, Fighter.State.HITSTUN)
	assert_eq(_p2.state_frame, frame + 2, "hitstun not restarted")


func test_shield_gets_nudged() -> void:
	var shield: Array[FighterInput] = []
	for i in 40:
		var input := FighterInput.new()
		input.shield_held = true
		input.shield_pressed = i == 0
		shield.append(input)
	await _place(Vector2(150, 192), Vector2(230, 192), _moves("jab"), StanceAbility.Stance.MINUS)
	_match.set_controller(1, ScriptedController.new(shield))
	_steps(5)
	var health := _p2.shield_health
	_steps(1)
	assert_eq(_p2.state, Fighter.State.SHIELD)
	assert_lt(_p2.velocity.x, 0.0, "pushed toward her")
	assert_almost_eq(_p2.shield_health, health, 0.5, "no shield damage")


func test_intangible_isnt_tugged() -> void:
	await _place(Vector2(150, 192), Vector2(230, 192), _moves("jab"), StanceAbility.Stance.MINUS)
	_p2.invulnerable_frames = 60
	_steps(6)
	_assert_not_tugged()


func test_specials_dont_tug() -> void:
	await _place(Vector2(150, 192), Vector2(230, 192), _moves("cut"), StanceAbility.Stance.MINUS)
	_steps(20)
	_assert_not_tugged()


func test_other_stances_dont_tug() -> void:
	await _tug_jab(Vector2(230, 192), StanceAbility.Stance.PLUS)
	_assert_not_tugged()


func test_minus_doesnt_tug_herself() -> void:
	await _tug_jab(Vector2(70, 192))
	assert_eq(_p1.state, Fighter.State.ATTACK, "still jabbing")
	assert_eq(_p1.velocity.x, 0.0)


# --- Divide: small and fast -----------------------------------------------------------------------


func test_divide_is_small() -> void:
	await _place(Vector2(150, 192), Vector2(380, 192), [], StanceAbility.Stance.DIVIDE)
	assert_eq(_p1.size_scale(), 0.75)
	var hurtbox := _p1.get_hurtbox_rect()
	assert_almost_eq(hurtbox.size, Vector2(12, 20.25), Vector2(0.01, 0.01))
	assert_almost_eq(hurtbox.end.y, 192.0, 0.01, "feet stay on the floor")
	assert_almost_eq(_p1.get_center().y, 192.0 - 12.0 * 0.75, 0.01)


func test_divide_scales_move_hitboxes() -> void:
	await _place(Vector2(150, 192), Vector2(380, 192), _moves("jab"), StanceAbility.Stance.DIVIDE)
	_steps(6)
	var hitbox := _p1.get_hitbox_rect()
	assert_almost_eq(hitbox.size, Vector2(14, 10) * 0.75, Vector2(0.01, 0.01))
	assert_almost_eq(hitbox.get_center(), Vector2(150 + 15 * 0.75, 192 - 13 * 0.75), Vector2(0.01, 0.01))


func test_divide_is_faster() -> void:
	var walk: Array[FighterInput] = []
	for i in 40:
		var input := FighterInput.new()
		input.move_x = 1.0
		walk.append(input)
	await _place(Vector2(120, 192), Vector2(380, 192), walk, StanceAbility.Stance.DIVIDE)
	_steps(30)
	assert_almost_eq(_p1.velocity.x, _p1.stats.run_speed * 1.25, 0.01)


# --- Multiply: large, strong specials -------------------------------------------------------------


func test_multiply_is_large() -> void:
	await _place(Vector2(150, 192), Vector2(380, 192), [], StanceAbility.Stance.MULTIPLY)
	assert_eq(_p1.size_scale(), 1.25)
	assert_almost_eq(_p1.get_hurtbox_rect().size, Vector2(20, 33.75), Vector2(0.01, 0.01))


func _cut_damage(stance: StanceAbility.Stance) -> float:
	await _place(Vector2(150, 192), Vector2(178, 192), _moves("cut"), stance)
	_steps(20)
	return _p2.percent


func test_multiply_specials_hit_harder() -> void:
	var normal: float = await _cut_damage(StanceAbility.Stance.PLUS)
	var strong: float = await _cut_damage(StanceAbility.Stance.MULTIPLY)
	assert_gt(normal, 7.9)
	assert_almost_eq(strong, normal * 1.3, 0.01)


func test_multiply_normals_are_not_boosted() -> void:
	await _place(Vector2(150, 192), Vector2(168, 192), _moves("jab"), StanceAbility.Stance.MULTIPLY)
	_steps(10)
	assert_eq(_p2.percent, 3.0)


# --- Player card ----------------------------------------------------------------------------------


func test_card_shows_her_stance() -> void:
	var hud := _match.get_node("HUD") as Hud
	assert_true(hud.cards[0].get_badge(StanceBadge) != null, "Gitte's card has the badge")
	assert_false(hud.cards[1].get_badge(StanceBadge) != null, "Kim's doesn't")
	_stance().stance = StanceAbility.Stance.DIVIDE
	hud.cards[0].refresh()
	assert_eq((hud.cards[0].get_badge(StanceBadge) as StanceBadge).stance, StanceAbility.Stance.DIVIDE)


func test_card_badge_sign_is_stance_colored() -> void:
	var hud := _match.get_node("HUD") as Hud
	var badge := hud.cards[0].get_badge(StanceBadge) as StanceBadge
	for stance in StanceAbility.Stance.values():
		_stance().stance = stance
		hud.cards[0].refresh()
		assert_eq(badge.sign_color(), StanceAbility.stance_color(stance))


# --- Switch pop-up --------------------------------------------------------------------------------


func test_switch_pops_up_the_new_stance_briefly() -> void:
	await _place(Vector2(150, 192), Vector2(380, 192), _moves("switch"))
	assert_eq(_stance().popup_ticks, 0, "none before")
	_steps(9)
	assert_eq(_stance().stance, StanceAbility.Stance.MINUS)
	assert_gt(_stance().popup_ticks, 0, "shown on the switch")
	_steps(StanceAbility.POPUP_TICKS + 1)
	assert_eq(_stance().popup_ticks, 0, "gone again")


func test_popup_cleared_on_respawn() -> void:
	_stance().popup_ticks = 20
	_stance().reset()
	assert_eq(_stance().popup_ticks, 0)


# --- Hand glow ------------------------------------------------------------------------------------


func test_hands_json_covers_her_drawings() -> void:
	var hands: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		FighterVisuals.SPRITES_DIR + GITTE + "/hands.json"))
	for name in ["idle", "jab", "run", "forward_air", "down_special", "neutral_special", "up_special"]:
		var drawings: Array = hands.get(name, [])
		assert_eq(drawings.size(), (FighterVisuals.ANIMATIONS[name].ticks as Array).size(), name)
		for drawing in drawings:
			assert_eq((drawing as Array).size(), 2, name + ": front and back")
			assert_eq((drawing[0] as Array).size(), 2, name + ": x, y")


func test_glow_colors() -> void:
	# Every stance has its own color: + red, − blue, ÷ orange, × green.
	var expect := {
		StanceAbility.Stance.PLUS: func(c: Color) -> bool: return c.r > 0.8 and c.g < 0.4 and c.b < 0.4,
		StanceAbility.Stance.MINUS: func(c: Color) -> bool: return c.b > 0.8 and c.r < 0.4,
		StanceAbility.Stance.DIVIDE: func(c: Color) -> bool: return c.r > 0.8 and c.g > 0.5 and c.g < 0.75 and c.b < 0.4,
		StanceAbility.Stance.MULTIPLY: func(c: Color) -> bool: return c.g > 0.7 and c.r < 0.5 and c.b < 0.5,
	}
	for stance: StanceAbility.Stance in expect:
		_stance().stance = stance
		var color := _stance().glow_color()
		assert_true((expect[stance] as Callable).call(color), "stance %d: %s" % [stance, color])
		assert_eq(color.a, 1.0)
		assert_eq(color, StanceAbility.stance_color(stance))


func test_hands_lookup() -> void:
	assert_eq(StanceAbility.hands(GITTE, "idle", 0).size(), 2)
	assert_eq(StanceAbility.hands(GITTE, "nope", 0), [] as Array[Vector2])


# --- Art ------------------------------------------------------------------------------------------


func test_volley_picture() -> void:
	assert_eq((load("res://assets/fighters/slot_02/projectile.png") as Texture2D).get_size(),
		Vector2(48, 16))


## Her stance ability.
func _stance() -> StanceAbility:
	return _p1.ability(StanceAbility) as StanceAbility


# --- Sounds (docs/specs/characters/gitte.md#sounds) ----------------------------------------------


func _heard(fighter: Fighter) -> Array[AudioStream]:
	var heard: Array[AudioStream] = []
	var sounds := fighter.get_node("Sounds") as FighterSounds
	sounds.played.connect(func(_sound: StringName) -> void: heard.append(sounds.last_stream))
	return heard


func _jab_heard(stance: StanceAbility.Stance) -> Array[AudioStream]:
	await _place(Vector2(150, 192), Vector2(165, 192), _moves("jab"), stance)
	var heard := _heard(_p2)
	_steps(10)
	assert_eq(_p2.state, Fighter.State.HITSTUN, "hit")
	return heard


func test_her_minus_hits_sound_reversed() -> void:
	var heard: Array[AudioStream] = await _jab_heard(StanceAbility.Stance.MINUS)
	assert_has(heard, load("res://characters/gitte/sounds/reverse_hit.wav"))


func test_her_other_hits_sound_as_usual() -> void:
	var heard: Array[AudioStream] = await _jab_heard(StanceAbility.Stance.PLUS)
	assert_does_not_have(heard, load("res://characters/gitte/sounds/reverse_hit.wav"))


func test_the_volley_whooshes() -> void:
	await _place(Vector2(150, 192), Vector2(380, 192), _moves("volley"))
	var heard := _heard(_p1)
	_steps(15)
	assert_eq(heard.count(load("res://characters/gitte/sounds/volley.wav")), 1)
	assert_does_not_have(heard, _p1.get_node("Sounds").sound_set.streams[&"zap"], "instead of the zap")
