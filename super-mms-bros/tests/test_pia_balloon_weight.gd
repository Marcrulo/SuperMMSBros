extends GutTest
## Pia is lighter while puffed up like a balloon (docs/specs/characters/pia.md).

const MATCH_SCENE := preload("res://match/match.tscn")


func test_puffed_up_pia_is_lighter() -> void:
	var before := Game.character_id
	Game.character_id = "slot_01"
	var m: Match = MATCH_SCENE.instantiate()
	m.auto_step = false
	m.countdown_ticks = 0
	add_child_autofree(m)
	Game.character_id = before
	await wait_physics_frames(1)
	var pia := m.get_fighter(0)
	var puff := pia.ability(PuffAbility) as PuffAbility
	assert_not_null(puff)
	assert_almost_eq(pia.weight(), pia.stats.weight, 0.0001, "her usual weight on the ground")
	pia.state = Fighter.State.AIR
	puff._puff_tick = 2
	puff._fall_tick = -1
	assert_almost_eq(pia.weight(), pia.stats.weight * (puff.data as PuffData).puffed_weight, 0.0001)
	assert_lt((puff.data as PuffData).puffed_weight, 1.0)
