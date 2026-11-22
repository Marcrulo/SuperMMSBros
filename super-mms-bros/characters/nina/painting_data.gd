class_name PaintingData
extends AbilityData
## Nina's painting smash (docs/specs/characters/nina.md#nina--existentialism): her neutral
## special is Henrik's charged overhead swing (its numbers are the move's own MoveData); this adds
## the painting that breaks when the hit lands. No tuning of its own.


func create_ability() -> FighterAbility:
	return PaintingAbility.new()
