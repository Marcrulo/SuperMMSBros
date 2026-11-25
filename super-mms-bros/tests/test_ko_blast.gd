extends GutTest
## The smash-style explosion when a fighter is KO'd (docs/specs/match-and-stage.md#ko-blast).

const MATCH_SCENE := preload("res://match/match.tscn")

var _match: Match


func _add_still_match() -> Fighter:
	_match = MATCH_SCENE.instantiate()
	_match.auto_step = false
	_match.countdown_ticks = 0
	add_child_autofree(_match)
	_match.set_controller(0, ScriptedController.new())
	_match.set_controller(1, ScriptedController.new())
	await wait_physics_frames(1)
	return _match.get_fighter(0)


func _effects() -> KoEffects:
	return _match.get_node("KoEffects") as KoEffects


func _camera() -> MatchCamera:
	return _match.get_node("Camera2D") as MatchCamera


func test_origin_is_pulled_inside_the_view() -> void:
	var view := Rect2(0, 0, 480, 270)
	assert_eq(KoBlast.origin_for(Vector2(-90, 100), view), Vector2(4, 100), "off the left")
	assert_eq(KoBlast.origin_for(Vector2(600, 300), view), Vector2(476, 266), "off a corner")
	assert_eq(KoBlast.origin_for(Vector2(240, -200), view), Vector2(240, 4), "off the top")
	assert_eq(KoBlast.origin_for(Vector2(100, 100), view), Vector2(100, 100), "inside: unchanged")


func test_it_points_toward_the_stage() -> void:
	assert_almost_eq(KoBlast.direction_for(Vector2(-40, 160)), Vector2.RIGHT, Vector2(0.0001, 0.0001))
	assert_almost_eq(KoBlast.direction_for(Vector2(240, 400)), Vector2.UP, Vector2(0.0001, 0.0001))
	assert_eq(KoBlast.direction_for(MatchCamera.STAGE_FOCUS), Vector2.UP, "no direction: up")


func test_sparks_are_the_same_for_the_same_seed() -> void:
	var a := KoBlast.spark_velocities(123, Vector2.RIGHT)
	var b := KoBlast.spark_velocities(123, Vector2.RIGHT)
	assert_eq(a.size(), KoBlast.SPARKS)
	assert_eq(a, b)
	for velocity in a:
		assert_lte(absf(rad_to_deg(velocity.angle())), KoBlast.SPARK_SPREAD_DEG + 0.001, "within the fan")
		assert_between(velocity.length(), 4.0, 10.0)


func test_a_ko_spawns_a_blast_on_screen_in_the_players_color() -> void:
	var p1: Fighter = await _add_still_match()
	p1.global_position = Vector2(-100, 150)
	_match.step()
	var blasts := _effects().get_blasts()
	assert_eq(blasts.size(), 1)
	var blast := blasts[0]
	assert_eq(blast.player_index, 0)
	assert_eq(blast.color, Hud.PLAYER_COLORS[0])
	assert_true(_camera().visible_rect().has_point(blast.position), "starts on screen")
	assert_gt(blast.direction.x, 0.0, "shoots back toward the stage")
	assert_eq(blast.age, 0, "the KO tick is its first frame")


func test_the_blast_is_gone_after_50_ticks() -> void:
	var p1: Fighter = await _add_still_match()
	p1.global_position = Vector2(560, 150)
	_match.step()
	for i in KoBlast.FRAMES - 1:
		_match.step()
	assert_eq(_effects().get_blasts().size(), 1, "still there on tick 49")
	_match.step()
	assert_eq(_effects().get_blasts().size(), 0, "gone on tick 50")
	assert_eq(KoBlast.FRAMES, 50)


func test_the_camera_shakes_for_24_ticks() -> void:
	var p1: Fighter = await _add_still_match()
	assert_eq(_camera().offset, Vector2.ZERO)
	p1.global_position = Vector2(240, 320)
	_match.step()
	assert_ne(_camera().offset, Vector2.ZERO, "shaking")
	assert_lte(absf(_camera().offset.x), MatchCamera.SHAKE_STRENGTH)
	for i in MatchCamera.SHAKE_FRAMES:
		_match.step()
	assert_eq(_camera().offset, Vector2.ZERO, "still again")


func test_the_blast_doesnt_touch_the_match_rng() -> void:
	var p1: Fighter = await _add_still_match()
	var before := _match.rng.state
	_match.get_node("KoEffects")._on_ko(0)
	assert_eq(_match.rng.state, before)
	assert_eq(p1.state, Fighter.State.IDLE, "and doesn't change the fighter")
