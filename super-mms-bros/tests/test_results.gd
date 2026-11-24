extends GutTest
## The result screen (docs/specs/match-and-stage.md#result-screen): the winner in a spotlight, the
## loser(s) in the dark on the sideline, then RESTART / QUIT.

const RESULTS_SCENE := preload("res://ui/results.tscn")

var _results: Results


func before_each() -> void:
	Game.change_scenes = false
	Game.requested_scene = ""


func after_each() -> void:
	Game.change_scenes = true
	Game.last_result = null


## Opens the screen after a match where `winner` (−1: a draw) won, P1 Casper vs P2 Gitte.
func _open(winner: int, knockout_order: Array[int]) -> void:
	var result := MatchResult.new()
	result.winner_index = winner
	result.result = [Match.Result.P1_WIN, Match.Result.P2_WIN][winner] if winner >= 0 \
			else Match.Result.DRAW
	result.character_ids = ["slot_08", "slot_02"] as Array[String]
	result.knockout_order = knockout_order
	result.stage_id = "fc"
	Game.last_result = result
	_results = RESULTS_SCENE.instantiate()
	add_child_autofree(_results)


func _advance(count: int) -> void:
	for i in count:
		_results.advance()


func test_winner_in_spotlight_losers_on_sideline() -> void:
	_open(0, [1] as Array[int])
	_advance(Results.CHOICES_TICK)
	var winner := _results.winner_preview()
	assert_eq(winner.character_id, "slot_08")
	assert_eq(winner.position + winner.feet, Results.SPOT)
	var losers := _results.loser_previews()
	assert_eq(losers.size(), 1)
	assert_eq(losers[0].character_id, "slot_02")
	assert_eq(losers[0].scale, Vector2(0.5, 0.5), "half size")
	assert_eq(losers[0].facing, -1, "faces the winner")
	assert_eq(losers[0].animation, "dizzy")
	assert_gt(losers[0].position.x, Results.SIDELINE_X - 1.0, "on the sideline")


func test_sequence_title_light_drop_name() -> void:
	_open(1, [0] as Array[int])
	assert_true(_results.title.visible)
	assert_eq(_results.title.text, "AND THE WINNER IS...")
	assert_eq(Game.last_announcer, "winner_is")
	assert_false(_results.spotlight.lit, "dark at first")
	assert_false(_results.winner_preview().visible, "no winner yet")
	_advance(Results.LIGHT_TICK)
	assert_true(_results.spotlight.lit)
	_advance(Results.DROP_TICK - Results.LIGHT_TICK)
	assert_true(_results.winner_preview().visible, "dropping in")
	assert_false(_results.name_text.visible)
	_advance(Results.LAND_TICK - Results.DROP_TICK)
	assert_true(_results.name_text.visible)
	assert_eq(_results.name_text.text, "GITTE!")
	assert_eq(Game.last_announcer, "slot_02", "the announcer says the name")


func test_choices_appear_at_210_accept_skips() -> void:
	_open(0, [1] as Array[int])
	assert_false(_results.choices_shown())
	var accept := InputEventAction.new()
	accept.action = "ui_accept"
	accept.pressed = true
	_results._unhandled_input(accept)
	assert_true(_results.choices_shown(), "skipped to the end")
	assert_true(_results.name_text.visible)
	assert_eq(_results.selected, Results.Choice.RESTART)
	assert_eq(Game.requested_scene, "", "the skip press doesn't also choose")


func test_restart_and_quit_go_to_scenes() -> void:
	_open(0, [1] as Array[int])
	_advance(Results.CHOICES_TICK)
	_results.choose(Results.Choice.RESTART)
	assert_eq(Game.requested_scene, Game.MATCH_PATH)
	_results.choose(Results.Choice.QUIT)
	assert_eq(Game.requested_scene, Game.CHARACTER_SELECT_PATH)


func test_left_right_move_highlight() -> void:
	_open(0, [1] as Array[int])
	_advance(Results.CHOICES_TICK)
	var right := InputEventAction.new()
	right.action = "ui_right"
	right.pressed = true
	_results._unhandled_input(right)
	assert_eq(_results.selected, Results.Choice.QUIT)


func test_draw_has_no_winner() -> void:
	_open(-1, [0, 1] as Array[int])
	_advance(Results.CHOICES_TICK)
	assert_eq(_results.title.text, "DRAW")
	assert_null(_results.winner_preview())
	assert_eq(_results.loser_previews().size(), 2, "both on the sideline")
	assert_false(_results.name_text.visible)


func test_empty_last_result_is_safe() -> void:
	Game.last_result = null
	_results = RESULTS_SCENE.instantiate()
	add_child_autofree(_results)
	_advance(Results.CHOICES_TICK)
	assert_true(_results.choices_shown())
	assert_eq(_results.title.text, "DRAW")


func test_winner_music_plays_instead_of_menu_music() -> void:
	Game.stop_menu_music()
	_open(0, [1] as Array[int])
	var music := _results.music_player()
	assert_eq(music.bus, &"Music")
	if ResourceLoader.exists(MusicLibrary.path(Results.MUSIC_TRACK)):
		assert_eq(music.stream.resource_path, MusicLibrary.path(Results.MUSIC_TRACK))
		assert_true(music.playing, "starts when the screen opens")
	_advance(Results.CHOICES_TICK)
	assert_false(Game.menu_music_player().playing, "no menu music on the result screen")
