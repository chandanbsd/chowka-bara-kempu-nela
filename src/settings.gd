class_name Settings
extends RefCounted
## Choices and the unfinished game, kept only on this device.

## Automated checks point this elsewhere, to leave the player's own files alone.
static var folder := "user://"

var language := ""
var sound := true
## Where the game is played, one of Place.ALL. Only for this device: friends in
## the same game each see the place they chose.
var place := "kempu_nela"
## One entry per seat: 0 person, 1-3 computer levels, 4 nobody.
var seats: Array[int] = [0, 4, 2, 4]
var rules := RulesConfig.new()
## Seats for a new online room. Seat 0 is always this player.
var online_seats: Array[int] = [0, 4, 0, 4]
## Rooms this device has a seat in: {code, token}, newest first.
var rooms: Array = []
## This device's secret for games on the same Wi-Fi. Whoever joins again with it
## gets their old seat back, even if the host's code has changed.
var wifi_token := ""


func active_seats() -> Array[int]:
	var active: Array[int] = []
	for seat in 4:
		if seats[seat] != 4:
			active.append(seat)
	return active


func load_file() -> void:
	var data := _read("settings.json")
	language = data.get("language", "")
	if language not in ["en", "kn"]:
		language = "kn" if OS.get_locale_language() == "kn" else "en"
	sound = bool(data.get("sound", true))
	if data.get("place", "") in Place.ALL:
		place = data["place"]
	var saved: Variant = data.get("seats", [])
	if saved is Array and saved.size() == 4:
		for i in 4:
			seats[i] = clampi(int(saved[i]), 0, 4)
	saved = data.get("online_seats", [])
	if saved is Array and saved.size() == 4:
		for i in range(1, 4):
			online_seats[i] = clampi(int(saved[i]), 0, 4)
	saved = data.get("rooms", [])
	if saved is Array:
		rooms = saved.filter(func(r): return r is Dictionary and r.get("code") is String and r.get("token") is String)
	if data.get("rules") is Dictionary:
		rules = RulesConfig.from_dict(data["rules"])
	wifi_token = str(data.get("wifi_token", ""))
	if wifi_token.length() != 40 or not wifi_token.is_valid_hex_number():
		wifi_token = WifiRoom.new_token()
		# At once: whoever loses this loses their seat.
		save_file()


func save_file() -> void:
	_write("settings.json", {"language": language, "sound": sound, "place": place, "seats": seats, "rules": rules.to_dict(), "online_seats": online_seats, "rooms": rooms, "wifi_token": wifi_token})


func remember_room(code: String, token: String) -> void:
	forget_room(token)
	rooms.push_front({"code": code, "token": token})
	rooms.resize(mini(rooms.size(), 6))
	save_file()


func forget_room(token: String) -> void:
	rooms = rooms.filter(func(r): return r.token != token)
	save_file()


func save_game(state: GameState, players: Array[int]) -> void:
	_write("game.json", {"state": state.to_dict(), "players": players})


## Returns {state, players}, or an empty dictionary if there is nothing to load.
func load_game() -> Dictionary:
	var data := _read("game.json")
	if not (data.get("state") is Dictionary and data.get("players") is Array):
		return {}
	for key in ["config", "seats", "positions", "kadi", "turn", "phase", "pending", "streak", "extra_throws", "winner"]:
		if not data["state"].has(key):
			return {}
	var players: Array[int] = []
	players.assign(data["players"].map(func(v): return int(v)))
	return {"state": GameState.from_dict(data["state"]), "players": players}


func forget_game() -> void:
	if FileAccess.file_exists(folder + "game.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder + "game.json"))


func _read(name: String) -> Dictionary:
	var path := folder + name
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


func _write(name: String, data: Dictionary) -> void:
	var file := FileAccess.open(folder + name, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
