class_name FireballData
extends AbilityData
## Magnus's fireball (docs/specs/characters/magnus.md#side-special--fireball-fire). Its speed,
## lifetime, size and hit are the side special's own MoveData values.

## Where a fighter's head is: this share of its hurtbox's height down from the hurtbox's top.
@export var head_from_top: float = 0.15

## Ticks for one flicker cycle of the drawn flame (presentation only).
@export var flicker_ticks: int = 6
## The fireball appearing (docs/specs/sound.md#character-sounds); none = silent.
@export var sound: AudioStream


func create_ability() -> FighterAbility:
	return FireballAbility.new()
