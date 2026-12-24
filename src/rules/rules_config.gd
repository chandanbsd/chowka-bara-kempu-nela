class_name RulesConfig
extends RefCounted
## House rules. The defaults are the ones the game ships with.

## 5, or 7 for the bigger board: six shells and six pieces each, three rings to
## walk, and games about three times as long.
var board_size := 5
## Pieces wait off the board until a chowka or bara brings them in.
var entry_needs_bonus := false
## A player must capture once (kadi) before any piece may enter the inner ring.
var kadi_required := true
## Two pieces of one player on a square form a gatti: they can move together
## at half the throw, and a single piece cannot land on them.
var pairs := false
## Three bonus throws in a row are all lost, and the turn passes.
var three_bonus_forfeit := true
## A piece must reach the centre with exactly the right throw.
var exact_finish := true


func shell_count() -> int:
	return board_size - 1


func pieces_per_player() -> int:
	return board_size - 1


func value_for(mouths_up: int) -> int:
	return mouths_up if mouths_up > 0 else shell_count() * 2


func mouths_for(value: int) -> int:
	return 0 if value == shell_count() * 2 else value


func is_bonus(value: int) -> bool:
	return value == shell_count() or value == shell_count() * 2


func is_possible_throw(value: int) -> bool:
	return (value >= 1 and value <= shell_count()) or value == shell_count() * 2


## Every shell is a fair fall, mouth up or mouth down.
func roll(rng: RandomNumberGenerator) -> int:
	var up := 0
	for i in shell_count():
		up += rng.randi() & 1
	return value_for(up)


func to_dict() -> Dictionary:
	return {
		"board_size": board_size, "entry_needs_bonus": entry_needs_bonus,
		"kadi_required": kadi_required, "pairs": pairs,
		"three_bonus_forfeit": three_bonus_forfeit, "exact_finish": exact_finish,
	}


static func from_dict(data: Dictionary) -> RulesConfig:
	var config := RulesConfig.new()
	config.board_size = 7 if int(data.get("board_size", 5)) == 7 else 5
	for key in ["entry_needs_bonus", "kadi_required", "pairs", "three_bonus_forfeit", "exact_finish"]:
		config.set(key, bool(data.get(key, config.get(key))))
	return config
