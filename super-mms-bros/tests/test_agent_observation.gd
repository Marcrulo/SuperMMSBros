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
	assert_eq(AgentObservation.V1_SIZE, 2 * AgentObservation.PER_FIGHTER + 9)
	assert_eq(AgentObservation.SIZE, AgentObservation.V1_SIZE + 2 * AgentObservation.MOVE_BUCKETS
			+ 6 + AgentObservation.ENTITIES * AgentObservation.PER_ENTITY)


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


func test_move_bucket_is_set_for_any_move() -> void:
	var p1 := _match.get_fighter(0)
	p1.move = &"some_ability_phase"
	var obs := AgentObservation.build(_match.get_state(), 0)
	var at := AgentObservation.V1_SIZE + AgentObservation.bucket("some_ability_phase",
			AgentObservation.MOVE_BUCKETS)
	assert_eq(obs[at], 1.0)
	# The old "any other move" slot is still set too (older features keep their meaning).
	var other_slot := 5 + AgentObservation.STATES + AgentObservation.MOVES.size()
	assert_eq(obs[other_slot], 1.0)
	p1.move = Fighter.NO_MOVE


func test_entities_are_seen() -> void:
	var entity := MatchEntity.new()
	entity.owner_index = 1
	_match.add_entity(entity)
	entity.global_position = _match.get_fighter(0).global_position + Vector2(20, 0)
	var state := _match.get_state()
	assert_eq(state.entities.size(), 1)
	assert_eq(state.entities[0].owner, 1)
	var obs := AgentObservation.build(state, 0)
	var base := AgentObservation.SIZE - AgentObservation.ENTITIES * AgentObservation.PER_ENTITY
	assert_eq(obs[base], 1.0, "present")
	assert_gt(obs[base + 1], 0.0, "to the right")
	assert_eq(obs[base + 3], 0.0, "not mine")
	assert_eq(obs[base + AgentObservation.PER_ENTITY], 0.0, "only one entity")
	_match.remove_entity(entity)


func test_size_and_holding_flags() -> void:
	var obs := AgentObservation.build(_match.get_state(), 0)
	var at := AgentObservation.V1_SIZE + 2 * AgentObservation.MOVE_BUCKETS
	assert_eq(obs[at], 0.0, "normal size")
	assert_eq(obs[at + 1], 0.0, "not held")
