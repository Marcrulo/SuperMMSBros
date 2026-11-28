extends GutTest
## The trained CPU's network in GDScript (docs/specs/trained-cpu.md#policy).

const FIXTURE := "res://tests/fixtures/tiny_policy.json"
const FIXTURE_B64 := "res://tests/fixtures/tiny_policy_b64.json"


func test_scores_match_python() -> void:
	_check_fixture(FIXTURE)


func test_compact_weights_match_python() -> void:
	_check_fixture(FIXTURE_B64)


func _check_fixture(path: String) -> void:
	var policy := AgentPolicy.load_file(path, 0)
	assert_not_null(policy)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var scores := policy.scores(PackedFloat32Array(data.test_input))
	var expected: Array = data.test_scores
	assert_eq(scores.size(), expected.size())
	for i in expected.size():
		assert_almost_eq(scores[i], float(expected[i]), 0.0001)


func test_wrong_obs_size_is_refused() -> void:
	var policy := AgentPolicy.load_file(FIXTURE, AgentObservation.SIZE)
	assert_null(policy)
	assert_push_error("expects")


func test_missing_file_is_refused() -> void:
	assert_null(AgentPolicy.load_file("res://tests/fixtures/nope.json"))
	assert_push_error("no model")


func test_full_size_forward_is_fast() -> void:
	var sizes := [AgentObservation.SIZE, 128, 128, AgentGamepad.ACTIONS]
	var layers := []
	for i in 3:
		var w := []
		w.resize(sizes[i] * sizes[i + 1])
		w.fill(0.01)
		var b := []
		b.resize(sizes[i + 1])
		b.fill(0.0)
		layers.append({"w": w, "b": b})
	var policy := AgentPolicy.from_dict({"obs_size": sizes[0], "actions": sizes[3],
			"hidden": [128, 128], "layers": layers}, AgentObservation.SIZE)
	var obs := PackedFloat32Array()
	obs.resize(AgentObservation.SIZE)
	var start := Time.get_ticks_usec()
	for i in 10:
		policy.scores(obs)
	var ms := (Time.get_ticks_usec() - start) / 10000.0
	gut.p("one forward: %.2f ms" % ms)
	assert_lt(ms, 5.0)
