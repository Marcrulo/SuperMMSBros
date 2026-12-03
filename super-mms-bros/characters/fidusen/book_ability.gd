class_name BookAbility
extends FighterAbility
## Fidusen's book throw (docs/specs/characters/fidusen.md#fidusen--banana-book-vine): his neutral
## special (no charge, also in the air) is the phase `book_throw`; on its frame `startup` a Book
## leaves his hand, thrown upward at an angle and falling. Again `throw_cooldown` ticks after a throw, even with a
## book still out.

const THROW := &"book_throw"



func _numbers() -> BookData:
	return data as BookData


func _move_data() -> MoveData:
	return fighter.stats.moveset.get(slot) as MoveData


func phases() -> Array[StringName]:
	return [THROW]


## B throws a book, unless he threw one less than `throw_cooldown` ticks ago (then nothing).
func pick_special(input: FighterInput, choice: StringName) -> StringName:
	if Fighter.special_direction(input) != slot:
		return choice
	return THROW if fighter.can_throw(slot) else Fighter.NO_MOVE


## Its move's own frames (no hitbox of its own: the book is the hit).
func phase_data(_move: StringName) -> MoveData:
	return _move_data()


func phase_finished(_move: StringName) -> bool:
	return fighter.state_frame >= _move_data().total_frames()


func spawn_entities(match_: Match) -> void:
	var move_data := _move_data()
	if not (fighter.state == Fighter.State.ATTACK and fighter.move == THROW
			and fighter.state_frame == move_data.startup):
		return
	var hand := move_data.hitbox_center
	var at := fighter.global_position \
			+ Vector2(hand.x * fighter.facing, hand.y) * fighter.size_scale()
	var book := Book.new()
	match_.add_entity(book)
	book.setup(fighter.player_index, fighter.facing, at, fighter.projectile_data(move_data),
			_numbers(), fighter.character_id)
	fighter.note_throw(slot)


# --- Presentation -----------------------------------------------------------------------------


## The throw drawings (his side special strip: wind back, throw, follow-through, stand).
func phase_animation(_move: StringName) -> String:
	return "side_special"


func sounds() -> Dictionary:
	return {"start": {THROW: &"zap"}}
