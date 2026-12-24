class_name WifiCode
extends RefCounted
## Turns a device's address on the local network into a six-letter code and back,
## so friends on the same Wi-Fi can find it with no server and no searching.

const LETTERS := "BCDFGHJKMNPQRTVWXYZ2346789"
const PORT := 28735
## The private address ranges: first address, and how many follow it.
const RANGES := [
	[0xC0A80000, 0x10000],    # 192.168.x.x, most homes
	[0xAC100000, 0x100000],   # 172.16 to 172.31, an iPhone's hotspot among them
	[0x0A000000, 0x1000000],  # 10.x.x.x
	[0xA9FE0000, 0x10000],    # 169.254.x.x, a cable between two computers
	[0x64400000, 0x400000],   # 100.64 to 100.127, some phone hotspots
]
## Every code carries a check, so most typing mistakes are caught before
## anything is tried.
const CHECK := 13
const ALL := 308915776  # 26 to the power 6
## Any number that shares no factor with 26. Mixes neighbouring addresses up.
const MIX := 173961101
const UNMIX := 107001733


static func from_address(address: String) -> String:
	var number := _number(address)
	var index := 0
	for span in RANGES:
		if number >= span[0] and number < span[0] + span[1]:
			index += number - span[0]
			var mixed := posmod((index * CHECK + _check(index)) * MIX, ALL)
			var code := ""
			for i in 6:
				code += LETTERS[mixed % 26]
				mixed /= 26
			return code
		index += span[1]
	return ""


## Empty if no device could have this code.
static func to_address(code: String) -> String:
	if code.length() != 6:
		return ""
	var mixed := 0
	for i in range(5, -1, -1):
		var digit := LETTERS.find(code[i])
		if digit < 0:
			return ""
		mixed = mixed * 26 + digit
	var plain := posmod(mixed * UNMIX, ALL)
	var index := plain / CHECK
	if plain % CHECK != _check(index):
		return ""
	for span in RANGES:
		if index < span[1]:
			var number: int = span[0] + index
			return "%d.%d.%d.%d" % [number >> 24, (number >> 16) & 255, (number >> 8) & 255, number & 255]
		index -= span[1]
	return ""


## This device's addresses that others nearby may reach, likeliest first.
static func own_addresses() -> Array[String]:
	return pick_addresses(IP.get_local_interfaces())


static func own_codes() -> Array[String]:
	var codes: Array[String] = []
	for address in own_addresses():
		codes.append(from_address(address))
	return codes


static func pick_addresses(interfaces: Array) -> Array[String]:
	var found: Array = []
	for card in interfaces:
		var name := (str(card.name) + " " + str(card.get("friendly", ""))).to_lower()
		if ["rmnet", "pdp_ip", "ccmni"].any(func(part: String) -> bool: return part in name):
			continue  # mobile data
		for address: String in card.addresses:
			if from_address(address) == "":
				continue
			# Wi-Fi and cable first. Links into virtual machines and private
			# tunnels have the same kind of address, but nobody nearby is there.
			var rank := 1
			if ["en", "eth", "wl", "ap", "swlan", "wi-fi"].any(func(start: String) -> bool: return name.begins_with(start) or (" " + start) in name):
				rank = 0
			if ["docker", "veth", "virbr", "vmnet", "utun", "tun", "tap", "vethernet", "virtual", "wsl", "tailscale", "wg"].any(func(part: String) -> bool: return part in name):
				rank = 3
			if address.begins_with("169.254.") or address.begins_with("100."):
				rank += 1
			found.append([rank, found.size(), address])
	found.sort()
	var addresses: Array[String] = []
	for item in found:
		if item[2] not in addresses:
			addresses.append(item[2])
	return addresses


static func _number(address: String) -> int:
	var parts := address.split(".")
	if parts.size() != 4:
		return -1
	var number := 0
	for part in parts:
		if not part.is_valid_int() or part.to_int() < 0 or part.to_int() > 255:
			return -1
		number = number * 256 + part.to_int()
	return number


static func _check(index: int) -> int:
	# 10007 is a prime that has nothing to do with 26 or 13. Without that step, a
	# slip in one of the later letters would leave the check unchanged.
	return index % 10007 % CHECK
