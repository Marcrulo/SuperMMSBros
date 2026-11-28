extends GutTest
## Match.get_state() (docs/specs/architecture.md#game-state-snapshot) and the tick limit
## (docs/specs/trained-cpu.md).

const MATCH_SCENE := preload("res://match/match.tscn")


## Remembers the state it was asked with.
class Recorder extends Controller:
	var seen: Array = []

	func get_input(state: RefCounted) -> FighterInput:
		seen.append(state)
		return FighterInput.new()


var _match: Match


func before_each() -> void:
	_match = MATCH_SCENE.instantiate()
	_match.auto_step = false
	_match.countdown_ticks = 0
	add_child_autofree(_match)
	await wait_physics_frames(1)


func test_fighters_are_copied() -> void:
	var p2 := _match.get_fighter(1)
	p2.percent = 42.0
	var state := _match.get_state()
	assert_eq(state.fighters.size(), 2)
	var f := state.fighters[1]
	assert_eq(f.index, 1)
	assert_eq(f.position, p2.global_position)
	assert_eq(f.percent, 42.0)
	assert_eq(f.stocks, Match.STOCKS)
	assert_eq(f.character_id, p2.character_id)
	assert_eq(f.facing, p2.facing)
	assert_gt(f.shield_max, 0.0)


func test_stage_is_copied() -> void:
	var state := _match.get_state()
	assert_eq(state.ledges.size(), 2)
	assert_eq(state.ledges[0], state.main_platform.position)
	assert_eq(state.ledges[1].x, state.main_platform.end.x)
	assert_eq(state.ledge_sides, [-1, 1] as Array[int])
	assert_eq(state.platforms.size(), 3)
	assert_eq(state.blast_zone, _match.get_stage().blast_zone)


func test_snapshot_holds_no_objects_but_its_own() -> void:
	var state := _match.get_state()
	for holder: Object in [state, state.fighters[0], state.fighters[1]]:
		for prop in holder.get_property_list():
			if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
				continue
			var value: Variant = holder.get(prop.name)
			if value is Object:
				fail_test("%s holds an object" % prop.name)
	pass_test("checked")


func test_controllers_get_the_snapshot() -> void:
	var recorder := Recorder.new()
	_match.set_controller(1, recorder)
	_match.step()
	assert_eq(recorder.seen.size(), 1)
	assert_true(recorder.seen[0] is MatchSnapshot)
	assert_eq((recorder.seen[0] as MatchSnapshot).tick, 0)


func test_max_ticks_ends_as_timeout() -> void:
	_match.max_ticks = 10
	for i in 9:
		_match.step()
	assert_eq(_match.phase, Match.Phase.PLAYING)
	_match.step()
	assert_eq(_match.phase, Match.Phase.ENDED)
	assert_eq(_match.result, Match.Result.TIMEOUT)
	assert_eq(_match.winner_index, -1)
