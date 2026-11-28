extends GutTest
## The trained CPU's observation (docs/specs/trained-cpu.md#observation).

const MATCH_SCENE := preload("res://match/match.tscn")

var _match: Match


func before_each() -> void:
	_match = MATCH_SCENE.instantiate()
	_match.auto_step = false
	_match.countdown_ticks = 0
	add_child_autofree(_match)
	await wait_physics_frames(1)


func test_size() -> void:
	var obs := AgentObservation.build(_match.get_state(), 0)
	assert_eq(obs.size(), AgentObservation.SIZE)
	assert_eq(AgentObservation.SIZE, 2 * AgentObservation.PER_FIGHTER + 9)


func test_self_block_comes_first() -> void:
	_match.get_fighter(1).percent = 50.0
	var state := _match.get_state()
	var p1_view := AgentObservation.build(state, 0)
	var p2_view := AgentObservation.build(state, 1)
	var n := AgentObservation.PER_FIGHTER
	assert_eq(p1_view.slice(0, n), p2_view.slice(n, 2 * n))
	assert_eq(p1_view.slice(n, 2 * n), p2_view.slice(0, n))
	# percent is the 9th of the 12 flags/numbers after position, state and move.
	var percent_at := 5 + AgentObservation.STATES + AgentObservation.MOVES.size() + 1 + 8
	assert_almost_eq(p2_view[percent_at], 0.5, 0.0001)


func test_right_ledge_is_x_one() -> void:
	var p1 := _match.get_fighter(0)
	var state := _match.get_state()
	p1.global_position = state.ledges[1]
	var obs := AgentObservation.build(_match.get_state(), 0)
	assert_almost_eq(obs[0], 1.0, 0.0001)


func test_state_one_hot() -> void:
	var obs := AgentObservation.build(_match.get_state(), 0)
	var ones := 0
	for i in AgentObservation.STATES:
		ones += int(obs[5 + i])
	assert_eq(ones, 1)
	assert_eq(obs[5 + Fighter.State.IDLE], 1.0)


func test_character_one_hot_at_roster_index() -> void:
	var obs := AgentObservation.build(_match.get_state(), 0)
	var start := AgentObservation.PER_FIGHTER - AgentObservation.CHARACTERS
	var index := AgentObservation.character_index(_match.get_fighter(0).character_id)
	assert_gte(index, 0)
	assert_eq(obs[start + index], 1.0)
	var total := 0.0
	for i in AgentObservation.CHARACTERS:
		total += obs[start + i]
	assert_eq(total, 1.0)
