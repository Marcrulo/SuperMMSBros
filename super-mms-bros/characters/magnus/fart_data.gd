class_name FartData
extends AbilityData
## Magnus's fart burst (docs/specs/characters/magnus.md#up-special--fart-burst-air): the cloud
## his up special leaves behind as he launches, and its sound. The launch and the burst's hit are
## the default up special with the move's own numbers.

## Where the cloud appears: game px from his feet, facing right (his behind).
@export var offset: Vector2 = Vector2(-5, -8)
## How long the cloud hangs there (ticks).
@export var cloud_ticks: int = 45
## The fart (docs/specs/sound.md#character-sounds); none = silent.
@export var sound: AudioStream


func create_ability() -> FighterAbility:
	return FartAbility.new()
