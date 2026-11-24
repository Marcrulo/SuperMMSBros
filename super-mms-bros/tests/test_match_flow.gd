extends GutTest
## A match's flow (docs/specs/match-and-stage.md#phases): 3 · 2 · 1 · FIGHT!, play, then the win
## condition ends it with GAME! and the result screen.

const MATCH_SCENE := preload("res://match/match.tscn")

var _match: Match
var _countdowns: Array[int] = []
var _results: Array[int] = []


func before_each() -> void:
	_countdowns.clear()
	_results.clear()
	Game.change_scenes = false
	Game.requested_scene = ""


func after_each() -> void:
	Game.change_scenes = true
	get_tree().paused = false


## A match with both fighters standing still. `countdown` = the countdown's length in ticks.
func _add_match(countdown: int = Match.COUNTDOWN_TICKS) -> void:
	_match = MATCH_SCENE.instantiate()
	_match.auto_step = false
	_match.countdown_ticks = countdown
	_match.countdown_changed.connect(func(value: int) -> void: _countdowns.append(value))
	_match.match_ended.connect(func(result: int) -> void: _results.append(result))
	add_child_autofree(_match)
	_match.set_controller(0, ScriptedController.new())
	await wait_physics_frames(1)


func _steps(count: int) -> void:
	for i in count:
		_match.step()


## Puts fighter `index` on its last stock outside the blast zone.
func _last_stock_out(index: int) -> void:
	var fighter := _match.get_fighter(index)
	fighter.stocks = 1
	fighter.global_position = Vector2(-100, 150)


# --- Countdown -----------------------------------------------------------------------------------


func test_match_starts_in_countdown_at_3() -> void:
	await _add_match()
	assert_eq(_match.phase, Match.Phase.COUNTDOWN)
	assert_eq(_match.countdown_value(), 3)


func test_countdown_counts_3_2_1_then_plays() -> void:
	await _add_match()
	_steps(60)
	assert_eq(_match.countdown_value(), 2, "tick 60")
	_steps(60)
	assert_eq(_match.countdown_value(), 1, "tick 120")
	_steps(59)
	assert_eq(_match.phase, Match.Phase.COUNTDOWN, "tick 179")
	_steps(1)
	assert_eq(_match.phase, Match.Phase.PLAYING, "tick 180")
	assert_eq(_match.countdown_value(), 0)


func test_countdown_changed_emitted_3_2_1_0() -> void:
	await _add_match()
	_steps(200)
	assert_eq(_countdowns, [2, 1, 0] as Array[int], "3 is where it starts (reset)")


func test_reset_goes_back_to_countdown() -> void:
	await _add_match()
	_steps(200)
	_match.reset()
	assert_eq(_match.phase, Match.Phase.COUNTDOWN)
	assert_eq(_match.countdown_value(), 3)


func test_countdown_blocks_input() -> void:
	await _add_match()
	var right := FighterInput.new()
	right.move_x = 1.0
	var inputs: Array[FighterInput] = []
	for i in 200:
		inputs.append(right)
	_match.set_controller(0, ScriptedController.new(inputs))
	var start := _match.get_fighter(0).position
	_steps(180)
	assert_eq(_match.get_fighter(0).position, start, "no moving during 3 · 2 · 1")
	_steps(10)
	assert_gt(_match.get_fighter(0).position.x, start.x, "moves once it's FIGHT!")


func test_zero_countdown_starts_playing() -> void:
	await _add_match(0)
	assert_eq(_match.phase, Match.Phase.PLAYING)
	assert_eq(_match.countdown_value(), 0)


# --- Win condition -------------------------------------------------------------------------------


func test_last_stock_ends_match_with_winner() -> void:
	await _add_match(0)
	_last_stock_out(0)
	_match.step()
	assert_eq(_match.phase, Match.Phase.ENDED)
	assert_eq(_match.result, Match.Result.P2_WIN)
	assert_eq(_match.winner_index, 1)
	assert_eq(_match.knockout_order, [0] as Array[int])
	assert_eq(_results, [Match.Result.P2_WIN] as Array[int])


func test_ended_match_stops_ticking() -> void:
	await _add_match(0)
	_last_stock_out(1)
	_match.step()
	var tick := _match.tick
	var where := _match.get_fighter(0).position
	_steps(30)
	assert_eq(_match.tick, tick, "the tick loop stopped")
	assert_eq(_match.get_fighter(0).position, where, "frozen where it was")
	assert_eq(_results.size(), 1, "match_ended only once")


func test_both_last_stocks_same_tick_is_draw() -> void:
	await _add_match(0)
	_last_stock_out(0)
	_last_stock_out(1)
	_match.step()
	assert_eq(_match.result, Match.Result.DRAW)
	assert_eq(_match.winner_index, -1)


func test_waiting_respawn_still_counts() -> void:
	await _add_match(0)
	var p1 := _match.get_fighter(0)
	p1.stocks = 2
	p1.global_position = Vector2(-100, 150)
	_steps(30)
	assert_eq(_match.phase, Match.Phase.PLAYING, "P1 still has a stock to come back with")


# --- HUD: countdown text, announcer calls, GAME! (docs/specs/match-and-stage.md#countdown) -------


func _hud() -> Hud:
	return _match.get_node("HUD") as Hud


## Steps the match and lets the HUD animate one frame per tick, as when the game runs.
func _play(count: int) -> void:
	for i in count:
		_match.step()
		_hud().advance()


func test_hud_shows_countdown_text() -> void:
	await _add_match()
	assert_true(_hud().big_text.visible)
	assert_eq(_hud().big_text.text, "3")
	_play(60)
	assert_eq(_hud().big_text.text, "2")
	_play(60)
	assert_eq(_hud().big_text.text, "1")
	_play(60)
	assert_eq(_hud().big_text.text, "FIGHT!")
	_play(60)
	assert_false(_hud().big_text.visible, "FIGHT! is gone after 60 ticks")


func test_hud_plays_announcer_calls() -> void:
	await _add_match()
	assert_eq(_hud().last_call, "three")
	_play(60)
	assert_eq(_hud().last_call, "two")
	_play(60)
	assert_eq(_hud().last_call, "one")
	_play(60)
	assert_eq(_hud().last_call, "fight")
	assert_not_null(Hud.call_stream("fight"), "the clip exists")


func test_game_text_then_results() -> void:
	await _add_match(0)
	_last_stock_out(0)
	_play(1)
	assert_eq(_hud().big_text.text, "GAME!")
	assert_eq(_hud().last_call, "game")
	assert_false((_match.get_node("Music") as AudioStreamPlayer).playing, "the music stops")
	for i in Hud.GAME_FRAMES - 2:
		_hud().advance()
	assert_eq(Game.requested_scene, "", "still on GAME!")
	_hud().advance()
	assert_eq(Game.requested_scene, Game.RESULTS_PATH)
	var result := Game.last_result
	assert_eq(result.result, Match.Result.P2_WIN)
	assert_eq(result.winner_index, 1)
	assert_eq(result.character_ids, [Game.character().id, Game.p2_character().id] as Array[String])
	assert_eq(result.knockout_order, [0] as Array[int])


func test_pause_blocked_outside_play() -> void:
	await _add_match()
	var menu := _match.get_node("PauseMenu") as PauseMenu
	var esc := InputEventAction.new()
	esc.action = "pause"
	esc.pressed = true
	menu._unhandled_input(esc)
	assert_false(menu.is_open(), "not during the countdown")
	_steps(180)
	_last_stock_out(1)
	_match.step()
	menu._unhandled_input(esc)
	assert_false(menu.is_open(), "not after the match ended")
