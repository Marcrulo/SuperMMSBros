class_name SplashData
extends AbilityData
## Trine's coffee splash (docs/specs/characters/trine.md#trine--coffee-splash): her up special
## flings her coffee up into a splash above her head, with no lift. Its frames, hitbox and hit are
## the move's own fields; this data only plugs in the ability.


func create_ability() -> FighterAbility:
	return SplashAbility.new()
