class_name SplashData
extends AbilityData
## Trine's coffee splash (docs/specs/characters/trine.md#trine--coffee-splash): her up special
## flings her coffee up into a splash above her head, with no lift. Its frames, hitbox and hit are
## the move's own fields. The hot coffee sets whoever it hits burning: `burn` (Kim's Burn, with
## its own numbers).

@export var burn: TorchData


func create_ability() -> FighterAbility:
	return SplashAbility.new()
