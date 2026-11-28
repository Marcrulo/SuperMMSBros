class_name ToolSwingData
extends AbilityData
## The tool Kim swings on one of his normal attacks (docs/specs/characters/kim.md#kim--handyman):
## which tool the game draws in his hand, and how it's held in each of the body's five attack
## drawings, so it moves with his arm (the arm and the tool change together, drawing by drawing).
## Positions are relative to the feet, angles in degrees, both facing right: 0 = pointing forward,
## −90 = up, 90 = down.

## &"hammer", &"axe" or &"screwdriver".
@export var tool: StringName
## Where his fist is in each attack drawing (tools/sprites/characters/kim.py prints them).
@export var hands: PackedVector2Array
## Which way the tool points from the fist in each attack drawing.
@export var angles: PackedFloat32Array


func create_ability() -> FighterAbility:
	return ToolSwingAbility.new()
