extends GutTest
## Nina's painting smash (docs/specs/characters/nina.md#nina--existentialism): Henrik's charged
## overhead swing with a painting that breaks when the hit lands. P1 is Nina; scripted [idle, B]
## starts the charge on step 2 and lets it go on step 3 (no charge), so the swing's frame N is
## step N + 3 (active frames 3…6: steps 6…9). Main platform top y 192 (x 96…384).

const MATCH_SCENE := preload("res://match/match.tscn")
const NINA := "slot_04"
const HENRIK := "slot_06"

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


func _place(p2_x: float, p1_inputs: Array[FighterInput],
		p2_inputs: Array[FighterInput] = []) -> void:
	_p1.spawn_at(Vector2(200, 192), 1)
	_p2.spawn_at(Vector2(p2_x, 192), -1)
	_p1.invulnerable_frames = 0
	_p2.invulnerable_frames = 0
	_match.set_controller(0, ScriptedController.new(p1_inputs))
	_match.set_controller(1, ScriptedController.new(p2_inputs))
	await wait_physics_frames(1)


func _steps(count: int) -> void:
	for i in count:
		_match.step()


## [idle, B (let go at once)], then idle; twice if `twice` (the second B on step 30).
func _smash(twice := false) -> Array[FighterInput]:
	var inputs: Array[FighterInput] = []
	for r in (2 if twice else 1):
		while inputs.size() < r * 29 + 1:
			inputs.append(FighterInput.new())
		var special := FighterInput.new()
		special.special_pressed = true
		special.special_held = true
		inputs.append(special)
	return inputs


func _shielding(ticks: int) -> Array[FighterInput]:
	var inputs: Array[FighterInput] = []
	for i in ticks:
		var input := FighterInput.new()
		input.shield_held = true
		input.shield_pressed = i == 0
		inputs.append(input)
	return inputs


func _painting() -> PaintingAbility:
	for ability in _p1.abilities:
		if ability is PaintingAbility:
			return ability
	return null


func _shards() -> Array[MatchEntity]:
	return _match.get_entities(PaintingShards, 0)


# --- Data ---------------------------------------------------------------------------------------


func test_the_swing_is_henriks_with_a_hitbox_fitted_to_the_painting() -> void:
	var swing := _p1.stats.moveset.neutral_special
	var henrik := Game.roster().find(HENRIK).fighter_stats().moveset.neutral_special
	assert_true(swing.ability is PaintingData)
	# (The knockback is her own: Henrik's was turned down for balance.)
	for name in ["startup", "active", "recovery", "charge_frames", "damage", "charge_damage",
			"angle_deg", "direction"]:
		assert_eq(swing.get(name), henrik.get(name), name)
	assert_eq([swing.hitbox_center, swing.hitbox_size], [Vector2(13, -30), Vector2(26, 20)])
	assert_eq(Game.roster().find(NINA).charge_glow, Vector2(-13, -31))


func test_the_painting_is_drawn_where_the_hitbox_is() -> void:
	var swing := _p1.stats.moveset.neutral_special
	var hitbox := Rect2(swing.hitbox_center - swing.hitbox_size / 2.0, swing.hitbox_size)
	var texture: Texture2D = FighterVisuals.textures_for(NINA)["neutral_special"]
	var image := texture.get_image()
	var width := FighterVisuals.frame_width(texture, 4)
	var height := FighterVisuals.frame_size(texture)
	var rect := FighterVisuals.frame_rect(width, height)
	var s := FighterVisuals.pixel_scale(height)
	var furthest := -INF
	var highest := INF
	for y in height:
		for x in width:
			if image.get_pixel(width + x, y).a > 0.5:   # the strike drawing
				var point := rect.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * s
				furthest = maxf(furthest, point.x)
				highest = minf(highest, point.y)
	assert_almost_eq(furthest, hitbox.end.x, 2.0, "reach")
	assert_almost_eq(highest, hitbox.position.y, 2.0, "height")


func test_a_broken_strip_with_the_same_drawings() -> void:
	var textures := FighterVisuals.textures_for(NINA)
	assert_true(textures.has("neutral_special_broken"))
	var broken: Texture2D = textures["neutral_special_broken"]
	var whole: Texture2D = textures["neutral_special"]
	assert_eq(broken.get_size(), whole.get_size())
	assert_ne(broken.get_image().get_data(), whole.get_image().get_data())


# --- Breaking -----------------------------------------------------------------------------------


func test_a_landed_hit_breaks_the_painting() -> void:
	await _place(215, _smash())
	_steps(5)
	assert_eq(_p1.move, &"neutral_special")
	assert_false(_painting().is_broken(), "whole before the hit")
	_steps(4)
	assert_gt(_p2.percent, 0.0, "the hit landed")
	assert_almost_eq(_p2.percent, 8.0 + 14.0 / 60.0, 0.01, "one tick of charge: Henrik's damage")
	assert_true(_painting().is_broken())
	assert_eq(_shards().size(), 1, "the shards burst out")


func test_the_broken_strip_is_drawn_after_the_hit() -> void:
	await _place(215, _smash())
	var textures := FighterVisuals.textures_for(NINA)
	_steps(5)
	assert_eq(_painting().strip(textures), [], "whole: the usual strip")
	_steps(4)
	var own := _painting().strip(textures)
	assert_eq(own.size(), 4)
	assert_eq(own[0], textures["neutral_special_broken"])
	assert_eq(own[1], _p1.facing)
	assert_eq(own[2], 4)
	var timing: Dictionary = FighterVisuals.ANIMATIONS["neutral_special"]
	assert_eq(own[3], FighterVisuals.frame_index(timing.ticks, false, _p1.state_frame))


func test_a_miss_leaves_it_whole() -> void:
	await _place(330, _smash())
	_steps(20)
	assert_eq(_p2.percent, 0.0)
	assert_false(_painting().is_broken())
	assert_eq(_shards().size(), 0)


func test_a_shield_leaves_it_whole() -> void:
	await _place(215, _smash(), _shielding(30))
	_steps(20)
	assert_eq(_p2.percent, 0.0, "blocked")
	assert_false(_painting().is_broken())
	assert_eq(_shards().size(), 0)


func test_the_next_smash_has_a_new_painting() -> void:
	await _place(215, _smash(true))
	_steps(12)
	assert_true(_painting().is_broken())
	_p2.spawn_at(Vector2(330, 192), -1)    # out of reach for the second swing
	_steps(22)
	assert_eq(_p1.move, &"neutral_special")
	assert_false(_painting().is_broken())


func test_the_shards_fade_out() -> void:
	await _place(215, _smash())
	_steps(9)
	assert_eq(_shards().size(), 1)
	_steps(PaintingShards.LIFE + 1)
	assert_eq(_shards().size(), 0)
