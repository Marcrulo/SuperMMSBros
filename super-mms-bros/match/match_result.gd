class_name MatchResult
extends RefCounted
## How a match ended, kept by the Game autoload for the result screen
## (docs/specs/match-and-stage.md#game).

var result: Match.Result = Match.Result.DRAW
## −1 for a draw.
var winner_index: int = -1
## Each player's character, in player order.
var character_ids: Array[String] = []
## Players in the order they lost their last stock.
var knockout_order: Array[int] = []
var stage_id: String = ""
