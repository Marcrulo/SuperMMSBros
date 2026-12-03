class_name MatchStats
extends RefCounted
## Watches one training match for the balance report (training/balance.py): who played, who won,
## and per fighter and move how often it was used, hit, the damage it did and the KOs it got.
## Only reads the match (its signals and fighters); changes nothing.

## A KO counts for the last move that hit the victim within this many ticks; otherwise it was a
## self-destruct.
const KO_CREDIT_TICKS := 300
const MOVE_SLOTS: Array[StringName] = [&"jab", &"down_tilt", &"up_tilt", &"side_tilt",
		&"neutral_air", &"forward_air", &"back_air", &"up_air", &"down_air", &"neutral_special",
		&"side_special", &"up_special", &"down_special"]

var _match: Match
## Per fighter: move name → [uses, hits, damage, kos].
var _moves: Array[Dictionary] = []
var _self_destructs: Array[int] = []
var _prev_move: Array[StringName] = []
var _last_percent: Array[float] = []
## Per fighter: all the damage it took (hits, burns, acid…), and its % at the last step's end.
var _taken: Array[float] = []
var _step_percent: Array[float] = []
## Per victim: [move name, tick] of the last hit that landed on it.
var _last_hit: Array = []
## Per fighter: MoveData → its move set slot.
var _slot_of: Array[Dictionary] = []


func _init(match_node: Match) -> void:
	_match = match_node
	_match.hit_landed.connect(_on_hit)
	_match.fighter_ko.connect(_on_ko)
	start()


## Forgets everything: a new match starts (call after Match.reset()).
func start() -> void:
	_moves.clear()
	_self_destructs.clear()
	_prev_move.clear()
	_last_percent.clear()
	_taken.clear()
	_step_percent.clear()
	_last_hit.clear()
	_slot_of.clear()
	for fighter in _match.get_fighters():
		_moves.append({})
		_self_destructs.append(0)
		_prev_move.append(Fighter.NO_MOVE)
		_last_percent.append(fighter.percent)
		_taken.append(0.0)
		_step_percent.append(fighter.percent)
		_last_hit.append(null)
		var slots := {}
		for slot in MOVE_SLOTS:
			var data := fighter.stats.moveset.get(slot) as MoveData
			if data != null:
				slots[data] = String(slot)
		_slot_of.append(slots)


## Call before every Match.step().
func before_step() -> void:
	for i in _match.get_fighters().size():
		_last_percent[i] = _match.get_fighter(i).percent


## Call after every Match.step(): counts the moves that started.
func after_step() -> void:
	for i in _match.get_fighters().size():
		var fighter := _match.get_fighter(i)
		# A KO resets % to 0: only rises count.
		_taken[i] += maxf(fighter.percent - _step_percent[i], 0.0)
		_step_percent[i] = fighter.percent
		if fighter.move != _prev_move[i] and fighter.move != Fighter.NO_MOVE:
			_entry(i, String(fighter.move))[0] += 1
		_prev_move[i] = fighter.move


func _entry(i: int, move_name: String) -> Array:
	if not _moves[i].has(move_name):
		_moves[i][move_name] = [0, 0, 0.0, 0]
	return _moves[i][move_name]


func _on_hit(victim_index: int, move: MoveData) -> void:
	var attacker := 1 - victim_index
	var move_name := _move_name(attacker, move)
	var victim := _match.get_fighter(victim_index)
	var damage := maxf(victim.percent - _last_percent[victim_index], 0.0)
	_last_percent[victim_index] = victim.percent
	var e := _entry(attacker, move_name)
	e[1] += 1
	e[2] += damage
	_last_hit[victim_index] = [move_name, _match.tick]


func _move_name(attacker: int, move: MoveData) -> String:
	if move != null and _slot_of[attacker].has(move):
		return _slot_of[attacker][move]
	var fighter := _match.get_fighter(attacker)
	if fighter.move != Fighter.NO_MOVE:
		return String(fighter.move)
	if move != null and move.resource_path != "":
		return move.resource_path.get_file().get_basename()
	return "other"


func _on_ko(victim_index: int) -> void:
	var last: Variant = _last_hit[victim_index]
	if last != null and _match.tick - int(last[1]) <= KO_CREDIT_TICKS:
		_entry(1 - victim_index, String(last[0]))[3] += 1
	else:
		_self_destructs[victim_index] += 1
	_last_hit[victim_index] = null


## The finished match as one record (a JSON line).
func record(names: Array[String]) -> Dictionary:
	return {
		"time": Time.get_unix_time_from_system(),
		"characters": names,
		"winner": _match.winner_index,
		"timeout": _match.result == Match.Result.TIMEOUT,
		"ticks": _match.tick,
		"stocks": [_match.get_fighter(0).stocks, _match.get_fighter(1).stocks],
		"self_destructs": _self_destructs,
		"damage_taken": _taken,
		"moves": _moves,
	}
