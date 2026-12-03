extends GutTest
## MatchStats (docs/specs/trained-cpu.md#balance-report): all the damage each fighter took, not
## only hits (burns, acid…).

const MATCH_SCENE := preload("res://match/match.tscn")

var _match: Match


func before_each() -> void:
	_match = MATCH_SCENE.instantiate()
	_match.auto_step = false
	_match.countdown_ticks = 0
	add_child_autofree(_match)
	_match.get_fighter(0).spawn_at(Vector2(150, 192), 1)
	_match.get_fighter(1).spawn_at(Vector2(330, 192), -1)
	_match.set_controller(0, ScriptedController.new([]))
	_match.set_controller(1, ScriptedController.new([]))
	await wait_physics_frames(1)


func _run(stats: MatchStats, steps: int) -> void:
	for i in steps:
		stats.before_step()
		_match.step()
		stats.after_step()


func test_damage_over_time_counts_as_damage_taken() -> void:
	var stats := MatchStats.new(_match)
	var torch := TorchData.new()
	torch.burn_ticks = 60
	torch.burn_interval = 30
	torch.burn_damage = 2.0
	Burn.ignite(_match, 0, _match.get_fighter(1), torch)
	_run(stats, 60)
	var record := stats.record(["A", "B"] as Array[String])
	assert_almost_eq(record.damage_taken[1], 4.0, 0.001, "two burn ticks")
	assert_almost_eq(record.damage_taken[0], 0.0, 0.001)
	assert_eq(record.moves[0], {}, "no hit landed")


func test_a_ko_doesnt_count_as_negative_damage() -> void:
	var stats := MatchStats.new(_match)
	var victim := _match.get_fighter(1)
	victim.percent = 50.0
	_run(stats, 1)
	victim.global_position = Vector2(330, 400)
	_run(stats, 1)
	assert_almost_eq(stats.record(["A", "B"] as Array[String]).damage_taken[1], 50.0, 0.001)
