class_name MatchSnapshot
extends RefCounted
## A plain read-only copy of the whole game, made by Match.get_state() once per tick
## (docs/specs/architecture.md#game-state-snapshot). Deciding controllers (the trained CPU) see
## only this. Holds no node references and no controller input.

var tick: int = 0
var phase: Match.Phase = Match.Phase.COUNTDOWN
## The match's tick limit (0 = none).
var max_ticks: int = 0
## The main platform's walkable top (zero height).
var main_platform := Rect2()
## The pass-through platforms' tops (zero height).
var platforms: Array[Rect2] = []
## The ledge corners and their outward sides (−1 left, 1 right), left one first.
var ledges: Array[Vector2] = []
var ledge_sides: Array[int] = []
var blast_zone := Rect2()
var fighters: Array[FighterSnapshot] = []
## Each: {"owner": int, "position": Vector2, "direction": int}.
var projectiles: Array[Dictionary] = []
## The abilities' entities (a hand, a peel, a book…), in the order they were added. Each:
## {"owner": int, "position": Vector2, "kind": String (its script's path)}.
var entities: Array[Dictionary] = []
