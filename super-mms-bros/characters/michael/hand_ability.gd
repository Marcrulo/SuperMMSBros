class_name HandAbility
extends FighterAbility
## Michael's summon (docs/specs/characters/michael.md#michael-bech--big-hand): his special (no
## charge) summons a big hand on its frame `startup`, up to `max_hands` at once; the hand (Hand) hovers, slams
## down and is gone.

## His hands still out, oldest first.
var _hands: Array[Hand] = []


func _numbers() -> HandData:
	return data as HandData


func reset() -> void:
	_hands.clear()


## How many of his hands are still out.
func hands_out() -> int:
	var out: Array[Hand] = []
	for hand in _hands:
		if is_instance_valid(hand) and not hand.removed:
			out.append(hand)
	_hands = out
	return _hands.size()


## He can't summon another (`max_hands` are out).
func has_hand() -> bool:
	return hands_out() >= _numbers().max_hands


func pick_special(input: FighterInput, choice: StringName) -> StringName:
	if Fighter.special_direction(input) == slot:
		return slot if not has_hand() else Fighter.NO_MOVE  # A summon: no charge, max_hands at once.
	return choice


func spawn_entities(match_: Match) -> void:
	var summon := fighter.stats.moveset.get(slot) as MoveData
	if not (fighter.state == Fighter.State.ATTACK and fighter.move == slot
			and fighter.state_frame == summon.startup):
		return
	var at := fighter.global_position + Vector2(_numbers().offset.x * fighter.facing, _numbers().offset.y)
	var hand := Hand.new()
	match_.add_entity(hand)
	hand.setup(fighter.player_index, fighter.facing, at, _numbers(),
		match_.get_stage().floor_below(at), fighter.character_id)
	_hands.append(hand)
