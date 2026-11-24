class_name AngryData
extends AbilityData
## Magnus's angry earth smash (docs/specs/characters/magnus.md#down-special--angry-earth-smash-earth):
## only marks the down special so he's drawn with his angry face (angry.png) through it.


func create_ability() -> FighterAbility:
	return AngryAbility.new()
