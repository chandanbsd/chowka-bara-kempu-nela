class_name WifiRoom
extends Node
## A room that lives inside the game on one player's device, for friends on the
## same Wi-Fi. It speaks the same messages as the server in rooms/ (compare
## Room.cs), so the rest of the game cannot tell the two apart. The host's own
## game joins it like everyone else's.

const PHRASES := 6
const LONGEST_GAME := 6000
const LONGEST_MESSAGE := 500
const MESSAGES_PER_10_SECONDS := 80
const MOST_LINES := 12
## Devices say "ping" every 15 seconds.
const SILENCE := 60.0
const FILE := "wifi.json"

enum { PERSON = 0, STEADY = 2, NOBODY = 4 }

## One device's line to this room.
class Line:
	var socket := WebSocketPeer.new()
	var seat := -1
	var quiet := 0.0
	var count := 0
	var count_for := 0.0
	var closing := false

var port := WifiCode.PORT
var _listener := TCPServer.new()
var _lines: Array[Line] = []
## Everything worth keeping: {rules, shells, owner, started, seats, again, log}.
var _table := {}
var _crypto := Crypto.new()


## Opens a new room. False if this device cannot listen, for example because
## another copy of the game already does.
func open(rules: RulesConfig, kinds: Array[int]) -> bool:
	var secret := new_token()
	var seats := []
	for kind in kinds:
		seats.append({"kind": kind, "key": "", "stand_in": false})
	var owner := kinds.find(PERSON)
	seats[owner].key = secret.sha256_text()
	_table = {"rules": rules.to_dict(), "owner": owner, "started": false, "seats": seats, "again": [], "log": [], "token": secret}
	if not _listen():
		return false
	_maybe_start()
	_save()
	return true


## Opens the room this device was hosting before.
func reopen() -> bool:
	_table = load_saved()
	return not _table.is_empty() and _listen()


## The unfinished room this device was hosting, if any.
static func load_saved() -> Dictionary:
	var path := Settings.folder + FILE
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return {}
	for key in {"rules": TYPE_DICTIONARY, "owner": TYPE_FLOAT, "started": TYPE_BOOL, "seats": TYPE_ARRAY, "again": TYPE_ARRAY, "log": TYPE_ARRAY, "token": TYPE_STRING}:
		if not data.has(key):
			return {}
	if data.seats.size() != 4 or not data.started:
		return {}
	data.owner = int(data.owner)
	data.again = data.again.map(func(v): return int(v))
	for seat in data.seats:
		seat.kind = int(seat.kind)
	return data


static func forget_saved() -> void:
	if FileAccess.file_exists(Settings.folder + FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + FILE))


## The secret for the host's own seat.
func token() -> String:
	return _table.token


static func new_token() -> String:
	return Crypto.new().generate_random_bytes(20).hex_encode()


## Tells everyone the room has closed, and stops listening. The game can be
## opened again later, unless it is over or never began.
func shut() -> void:
	# First, so that a new room can open on this device straight away.
	_listener.stop()
	var goes_on: bool = not _table.is_empty() and _table.started and not load_saved().is_empty()
	for line in _lines:
		_close(line, 4000, "host_left" if goes_on else "host_ended")
	for i in 20:
		await get_tree().process_frame
		for line in _lines:
			line.socket.poll()
	queue_free()


func _listen() -> bool:
	var custom := OS.get_environment("KEMPU_NELA_WIFI_PORT")
	if custom.is_valid_int():
		port = custom.to_int()
	return _listener.listen(port) == OK


func _notification(what: int) -> void:
	# Phones close an app's connections while it is out of sight.
	if what == NOTIFICATION_APPLICATION_RESUMED and _listener.is_listening():
		_listener.stop()
		_listener.listen(port)


func _process(delta: float) -> void:
	while _listener.is_connection_available():
		var stream := _listener.take_connection()
		if _lines.size() >= MOST_LINES:
			stream.disconnect_from_host()
			continue
		var line := Line.new()
		line.socket.inbound_buffer_size = 8192
		line.socket.outbound_buffer_size = 1 << 20
		line.socket.max_queued_packets = 4096
		if line.socket.accept_stream(stream) == OK:
			_lines.append(line)
	for line in _lines.duplicate():
		_tend(line, delta)


func _tend(line: Line, delta: float) -> void:
	line.socket.poll()
	line.quiet += delta
	line.count_for += delta
	if line.count_for > 10.0:
		line.count_for = 0.0
		line.count = 0
	while line.socket.get_ready_state() == WebSocketPeer.STATE_OPEN and line.socket.get_available_packet_count() > 0:
		var packet := line.socket.get_packet()
		line.quiet = 0.0
		if line.closing:
			continue
		line.count += 1
		if line.count > MESSAGES_PER_10_SECONDS:
			_refuse(line, "busy")
		elif packet.size() > LONGEST_MESSAGE or not line.socket.was_string_packet():
			_refuse(line, "bad_request")
		elif packet.get_string_from_utf8() == "ping":
			line.socket.send_text("pong")
		else:
			var parser := JSON.new()
			if parser.parse(packet.get_string_from_utf8()) != OK or not parser.data is Dictionary:
				_refuse(line, "bad_request")
			else:
				_hear(line, parser.data)
	if line.socket.get_ready_state() == WebSocketPeer.STATE_CLOSED or line.quiet > SILENCE:
		_lines.erase(line)
		if line.seat >= 0:
			line.seat = -1
			_tell_seats()


func _hear(from: Line, message: Dictionary) -> void:
	var kind := str(message.get("t"))
	if kind == "join":
		_join(from, message)
	elif from.seat < 0:
		_refuse(from, "bad_request")
	else:
		match kind:
			"start": _start(from.seat)
			"throw", "move": _act(from.seat, message, kind)
			"say":
				var phrase := _whole(message.get("phrase"), 0, PHRASES - 1)
				if phrase >= 0:
					_tell({"t": "said", "seat": from.seat, "phrase": phrase})
			"stand_in": _stand_in(message)
			"again": _play_again(from.seat)
			"leave": _leave(from)


func _join(from: Line, message: Dictionary) -> void:
	var secret := str(message.get("token"))
	if secret.length() != 40 or not secret.is_valid_hex_number():
		_refuse(from, "bad_request")
		return
	var key := secret.sha256_text()
	var seats: Array = _table.seats
	var seat := seats.find_custom(func(s): return s.key == key)
	if seat >= 0:
		# The same seat opened twice: the newer one wins.
		for other in _lines:
			if other != from and other.seat == seat:
				other.seat = -1
				_close(other, 4001, "elsewhere")
	else:
		if _yes(message.get("returning")):
			_refuse(from, "not_yours")
			return
		if _table.started:
			_refuse(from, "started")
			return
		seat = seats.find_custom(func(s): return s.kind == PERSON and s.key == "")
		if seat < 0:
			_refuse(from, "full")
			return
		seats[seat].key = key
	seats[seat].stand_in = false
	from.seat = seat
	var started_now := _maybe_start()
	_save()
	var welcome := _seating("welcome")
	welcome.merge({"seat": seat, "owner": _table.owner, "rules": _table.rules, "started": _table.started and not started_now, "log": _table.log})
	_send(from, welcome)
	_tell_seats()
	if started_now:
		_tell({"t": "start"})


func _maybe_start() -> bool:
	if _table.started or _table.seats.any(func(s): return s.kind == PERSON and s.key == ""):
		return false
	_table.started = true
	return true


func _start(seat: int) -> void:
	if _table.started or seat != _table.owner:
		return
	for s in _table.seats:
		if s.kind == PERSON and s.key == "":
			s.kind = STEADY
	_maybe_start()
	_save()
	_tell_seats()
	_tell({"t": "start"})


## Adds a throw or a move, if the sender has seen everything before it.
func _act(from: int, message: Dictionary, kind: String) -> void:
	var seat := _whole(message.get("seat"), 0, 3)
	var length: int = _table.log.size()
	if not _table.started or seat < 0 or length >= LONGEST_GAME:
		return
	if seat != from and not (_is_computer(seat) and from == _driver()):
		return
	if _whole(message.get("n"), length, length) < 0:
		return
	var entry := {"n": length, "t": kind, "seat": seat}
	if kind == "throw":
		entry.value = _throw_shells()
	else:
		entry.piece = _whole(message.get("piece"), 0, 5)
		entry.value = _whole(message.get("value"), 1, 12)
		entry.pair = _yes(message.get("pair"))
		if entry.piece < 0 or entry.value < 0:
			return
	_table.log.append(entry)
	_save()
	_tell({"t": "act", "entry": entry})


## Every shell is a fair fall. No mouths showing counts double.
func _throw_shells() -> int:
	var shells := 6 if int(_table.rules.get("board_size", 5)) == 7 else 4
	var bits := _crypto.generate_random_bytes(1)[0]
	var up := 0
	for i in shells:
		up += (bits >> i) & 1
	return up if up > 0 else shells * 2


func _stand_in(message: Dictionary) -> void:
	var seat := _whole(message.get("seat"), 0, 3)
	if not _table.started or seat < 0 or _table.seats[seat].kind != PERSON or _is_here(seat):
		return
	_table.seats[seat].stand_in = true
	_save()
	_tell_seats()


## A fresh game in the same room, once every person in it has asked. Asking a
## second time means going on without those who have left.
func _play_again(seat: int) -> void:
	if not _table.started or _table.log.is_empty():
		return
	var insists: bool = seat in _table.again
	if not insists:
		_table.again.append(seat)
		_table.again.sort()
	var missing := range(4).filter(func(i: int) -> bool:
		return _table.seats[i].kind == PERSON and not _table.seats[i].stand_in and i not in _table.again)
	if insists and not missing.any(_is_here):
		for i: int in missing:
			_table.seats[i].stand_in = true
		missing = []
	var everyone := missing.is_empty()
	if everyone:
		_table.again = []
		_table.log = []
	_save()
	_tell_seats()
	if everyone:
		_tell({"t": "start"})


func _leave(from: Line) -> void:
	if not _table.started and from.seat != _table.owner:
		_table.seats[from.seat].key = ""
		_save()
	from.seat = -1
	_close(from, 1000, "bye")
	_tell_seats()


func _is_computer(seat: int) -> bool:
	return _table.seats[seat].stand_in or _table.seats[seat].kind in [1, 2, 3]


func _is_here(seat: int) -> bool:
	return _lines.any(func(line): return line.seat == seat)


## The one device that plays the computer seats.
func _driver() -> int:
	var lowest := 9
	for line in _lines:
		if line.seat >= 0:
			lowest = mini(lowest, line.seat)
	return lowest


func _seating(kind: String) -> Dictionary:
	var seats := []
	for i in 4:
		var s: Dictionary = _table.seats[i]
		seats.append({"kind": s.kind, "taken": s.key != "", "here": _is_here(i), "stand_in": s.stand_in})
	return {"t": kind, "seats": seats, "driver": _driver(), "again": _table.again}


func _tell_seats() -> void:
	_tell(_seating("seats"))


func _tell(message: Dictionary) -> void:
	for line in _lines:
		if line.seat >= 0:
			_send(line, message)


func _send(line: Line, message: Dictionary) -> void:
	if not line.closing and line.socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		line.socket.send_text(JSON.stringify(message))


func _refuse(line: Line, error: String) -> void:
	_send(line, {"t": "error", "error": error})
	_close(line, 4000, error)


func _close(line: Line, code: int, reason: String) -> void:
	if not line.closing:
		line.closing = true
		line.socket.close(code, reason)


## Only a real yes counts. Comparing other kinds of value with `true` is an error.
func _yes(value: Variant) -> bool:
	return value is bool and value


## A whole number between two limits, or -1.
func _whole(value: Variant, low: int, high: int) -> int:
	if value is not float and value is not int:
		return -1
	return int(value) if value == floorf(value) and value >= low and value <= high else -1


func _save() -> void:
	if not _table.started:
		return
	var file := FileAccess.open(Settings.folder + FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_table))
