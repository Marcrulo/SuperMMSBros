class_name MenaceLayer
extends Node2D
## Draws Henrik's menace effect (docs/specs/characters/henrik.md#pointing-and-susanne) in front of
## everything on the stage — platforms and fighters included — like the KO blast. A child of his
## FighterVisuals (so it follows him, origin at his feet); SusanneAbility makes it on his first drawing; it
## redraws itself every frame. Presentation only: it reads the ability.

## In front of the stage's front layer (1) and the fighters, level with the KO blast.
const LAYER := 50

var ability: SusanneAbility


func _init(owner_ability: SusanneAbility) -> void:
	ability = owner_ability
	name = "MenaceLayer"
	z_index = LAYER


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	ability.draw_menace(self)
