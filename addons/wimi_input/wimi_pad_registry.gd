class_name WimiPadRegistry
extends RefCounted
## Which pad is which, across plugging order, hot-plugging and restarts.
##
## Godot numbers pads in the order they were plugged in (and reuses a number
## the moment its pad is unplugged), so "the second pad" changes whenever a
## player reorders their cables. This remembers the pads themselves: every pad
## gets a stable key, "pad:<guid>" (and "pad:<guid>#2", "#3"... for identical
## pads), and a place in the order the pads were first seen. A game keys its
## per-pad data (bindings, kit, seat) by that key, and lists its pads in that
## order instead of Godot's.
##
##   var pads := WimiPadRegistry.new()
##   pads.from_data(saved)                      # what to_data() gave last time
##   pads.sync(WimiInputEvents.connected_pads())   # whenever the pads may have changed
##   for device in pads.devices(): ...          # connected pads, in slot order
##   var key := pads.key_of(device)             # "pad:030000005e04..."
##   var device := pads.device_of(key)          # -1 while that pad is unplugged
##   settings["pads"] = pads.to_data()
##
## The rule that says which remembered pad a plugged-in one is, in this order:
##   1. its GUID (it names the model, not the unit); among remembered pads with
##      that GUID, the one with its name, and then the lowest-numbered of them
##      that no connected pad has already;
##   2. else its name alone, as a GUID can change with the driver (the pad
##      keeps the key it had);
##   3. else it is a new pad: it is put last, and gets the next free number
##      among the pads with its GUID.
## Two identical pads (one GUID, one name) can therefore only be told apart by
## their order among themselves: whichever of them was plugged in first is the
## first one. Swap them and they swap places. A pad that stays plugged in keeps
## its identity however the others come and go, until it is unplugged.
##
## A pad that is unplugged leaves the list, and the ones after it move up. With
## `hold_unplugged` on (a lobby, a match) its place waits for it instead:
## places() still lists its key, where it was, until the pad is back, the place
## is given to another pad (give_place) or let go (free_place). While pads of one
## model wait, the next one plugged in takes the first of their places.
##
## Device numbers are used only for "which pad is plugged in as what now"; the
## same number twice, or a negative one, is ignored (one device is one pad).
## Nothing here can tell that two different device numbers are one pair of
## hands (a pad that Steam Input shows twice, or XInput and DirectInput both):
## that can't be known from what Godot reports.

## A pad was plugged in or out, or a new one was remembered.
signal changed

const KEY_PREFIX := "pad:"
## The pads remembered at most; the oldest unplugged ones are forgotten first.
const MAX_KNOWN := 32

## While on, a pad unplugged from now on keeps its place, waiting (see places()).
## Turning it off changes nothing about the places that wait already.
var hold_unplugged := false

## The remembered pads in slot order: {"key", "group", "ordinal", "guid",
## "name", "device", "waiting"}. `device` is -1 while the pad is not plugged in;
## `waiting` then says whether its place is held for it (never saved).
var _known: Array[Dictionary] = []
var _signature := ""


## The key of the pad with `guid` and `pad_name`, the `ordinal`-th of its kind
## (1 is the first; the number is only written from the second on).
static func key_for(guid: String, pad_name: String, ordinal: int = 1) -> String:
	var base := KEY_PREFIX + _group_of(guid, pad_name)
	return base if ordinal <= 1 else "%s#%d" % [base, ordinal]


## Takes the pads now plugged in (WimiInputEvents.connected_pads()' form:
## {"device", "name", "guid"}), matches each to a remembered pad by the rule
## above, and remembers the ones it has not seen. Returns the keys of the
## pads that are new, in the order they were found.
func sync(pads: Array) -> Array[String]:
	var present := _clean(pads)
	var signature := str(present) + str(_bound_devices())
	var new_keys: Array[String] = []
	if signature == _signature:
		return new_keys
	var before := _state()
	# A pad keeps its identity while its device stays the same pad.
	var claimed := {}
	for entry in _known:
		var device := int(entry["device"])
		if device < 0:
			continue
		var pad := _pad_at(present, device)
		if pad.is_empty() or str(pad["guid"]) != str(entry["guid"]):
			_unplug(entry)
		else:
			claimed[device] = true
	# By GUID (the name and then the order settling pads of one model).
	for pad in present:
		if claimed.has(int(pad["device"])):
			continue
		var entry := _match_guid(pad)
		if not entry.is_empty():
			_bind(entry, pad)
			claimed[int(pad["device"])] = true
	# By name alone, for a GUID the driver changed.
	for pad in present:
		if claimed.has(int(pad["device"])):
			continue
		var entry := _match_name(pad)
		if not entry.is_empty():
			_bind(entry, pad)
			claimed[int(pad["device"])] = true
	# What is left is new: last in the order, the next free number of its kind.
	for pad in present:
		if claimed.has(int(pad["device"])):
			continue
		var entry := _remember(pad)
		_bind(entry, pad)
		claimed[int(pad["device"])] = true
		new_keys.append(str(entry["key"]))
	_forget_oldest()
	_signature = str(present) + str(_bound_devices())
	if before != _state():
		changed.emit()
	return new_keys


## A pad was just unplugged (Input.joy_connection_changed): it is not the pad
## at `device` any more, even if another pad is plugged in as that number
## before the next sync().
func release(device: int) -> void:
	for entry in _known:
		if int(entry["device"]) == device:
			_unplug(entry)
			_signature = ""
			changed.emit()


## The plugged-in pads' devices, in slot order: the order the pads were first
## seen, whatever order they were plugged in this time.
func devices() -> Array[int]:
	var out: Array[int] = []
	for entry in _known:
		if int(entry["device"]) >= 0:
			out.append(int(entry["device"]))
	return out


## The keys of every place in slot order: the plugged-in pads' and, between
## them, those of the pads whose places wait (`hold_unplugged`). With none
## waiting it is devices(), by key.
func places() -> Array[String]:
	var out: Array[String] = []
	for entry in _known:
		if int(entry["device"]) >= 0 or bool(entry["waiting"]):
			out.append(str(entry["key"]))
	return out


## Whether the pad `key` is unplugged and its place waits for it.
func is_waiting(key: String) -> bool:
	return bool(_entry(key).get("waiting", false))


## The keys of the pads whose places wait, in slot order.
func waiting() -> Array[String]:
	var out: Array[String] = []
	for entry in _known:
		if bool(entry["waiting"]):
			out.append(str(entry["key"]))
	return out


## Lets go of the place that waits for the pad `key`: the places after it move
## up. The pad is still remembered. False when its place wasn't waiting.
func free_place(key: String) -> bool:
	var entry := _entry(key)
	if entry.is_empty() or not bool(entry["waiting"]):
		return false
	entry["waiting"] = false
	changed.emit()
	return true


## Gives the place that waits for the pad `key` to the plugged-in pad
## `to_key`, whose own place closes. The two change places in the order that is
## remembered, so the pad that was waited for has the other's when it returns.
## False when no place waits for `key` or `to_key` isn't plugged in.
func give_place(key: String, to_key: String) -> bool:
	var from := _entry(key)
	var to := _entry(to_key)
	if from.is_empty() or to.is_empty() or not bool(from["waiting"]) or int(to["device"]) < 0:
		return false
	var at := _known.find(from)
	_known[_known.find(to)] = from
	_known[at] = to
	from["waiting"] = false
	_signature = ""
	changed.emit()
	return true


## The place of `device` among the plugged-in pads (0 first), or -1.
func slot_of(device: int) -> int:
	return devices().find(device)


## The key of the pad plugged in as `device`, or "".
func key_of(device: int) -> String:
	for entry in _known:
		if device >= 0 and int(entry["device"]) == device:
			return str(entry["key"])
	return ""


## The device the pad `key` is plugged in as, or -1 while it is not.
func device_of(key: String) -> int:
	for entry in _known:
		if str(entry["key"]) == key:
			return int(entry["device"])
	return -1


## The name the pad `key` last reported, or "" for a pad never seen.
func name_of(key: String) -> String:
	for entry in _known:
		if str(entry["key"]) == key:
			return str(entry["name"])
	return ""


func has_key(key: String) -> bool:
	for entry in _known:
		if str(entry["key"]) == key:
			return true
	return false


## The remembered pads in slot order, as {"key", "name", "guid", "device"}
## (device -1 while unplugged).
func known() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in _known:
		out.append({"key": entry["key"], "name": entry["name"], "guid": entry["guid"], "device": entry["device"]})
	return out


## What to keep between sessions: plain data (JSON and ConfigFile safe).
func to_data() -> Array:
	var out: Array = []
	for entry in _known:
		out.append({"key": entry["key"], "guid": entry["guid"], "name": entry["name"], "ordinal": entry["ordinal"]})
	return out


## Reads what to_data() gave. Anything malformed is skipped (a pad key twice
## keeps its first). No pad is plugged in until the next sync().
func from_data(data: Variant) -> void:
	_known.clear()
	_signature = ""
	if typeof(data) == TYPE_ARRAY:
		for item: Variant in data:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var guid: Variant = (item as Dictionary).get("guid", "")
			var pad_name: Variant = (item as Dictionary).get("name", "")
			var ordinal: Variant = (item as Dictionary).get("ordinal", 1)
			if typeof(guid) != TYPE_STRING or typeof(pad_name) != TYPE_STRING:
				continue
			var number := _int_or(ordinal, 1)
			if number < 1 or number > 99:
				continue
			var stored: Variant = (item as Dictionary).get("key", "")
			var key: String = stored if typeof(stored) == TYPE_STRING and (stored as String).begins_with(KEY_PREFIX) else key_for(guid, pad_name, number)
			if has_key(key):
				continue
			var entry := _new_entry(guid, pad_name, number)
			entry["key"] = key
			_known.append(entry)
	_forget_oldest()
	changed.emit()


# --- inside ------------------------------------------------------------------

static func _group_of(guid: String, pad_name: String) -> String:
	return guid if not guid.is_empty() else "name:" + pad_name


static func _new_entry(guid: String, pad_name: String, ordinal: int) -> Dictionary:
	return {"key": key_for(guid, pad_name, ordinal), "group": _group_of(guid, pad_name), "ordinal": ordinal, "guid": guid, "name": pad_name, "device": -1, "waiting": false}


## `pads` as {"device", "guid", "name"}, one per device, in device order.
static func _clean(pads: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen := {}
	for pad: Variant in pads:
		if typeof(pad) != TYPE_DICTIONARY:
			continue
		var device := _int_or((pad as Dictionary).get("device"), -1)
		if device < 0 or seen.has(device):
			continue
		seen[device] = true
		out.append({"device": device, "guid": str((pad as Dictionary).get("guid", "")), "name": str((pad as Dictionary).get("name", ""))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["device"]) < int(b["device"]))
	return out


static func _pad_at(present: Array[Dictionary], device: int) -> Dictionary:
	for pad in present:
		if int(pad["device"]) == device:
			return pad
	return {}


func _bound_devices() -> Array[int]:
	var out: Array[int] = []
	for entry in _known:
		out.append(int(entry["device"]))
	return out


## The remembered pad of `pad`'s model that no pad is using: the one with its
## name, else the lowest number. Empty when there is none.
func _match_guid(pad: Dictionary) -> Dictionary:
	var group := _group_of(str(pad["guid"]), str(pad["name"]))
	var best := {}
	for entry in _known:
		if int(entry["device"]) >= 0 or str(entry["group"]) != group:
			continue
		var better := best.is_empty()
		if not better:
			var same_name := str(entry["name"]) == str(pad["name"])
			var best_same := str(best["name"]) == str(pad["name"])
			better = same_name if same_name != best_same else _before(entry, best)
		if better:
			best = entry
	return best


## Of two free pads of one model and name, the one whose place waits is first, then the lowest number.
static func _before(entry: Dictionary, best: Dictionary) -> bool:
	if bool(entry["waiting"]) != bool(best["waiting"]):
		return bool(entry["waiting"])
	return int(entry["ordinal"]) < int(best["ordinal"])


## The unused remembered pad called `pad`'s name, for a GUID that changed (one whose place waits first).
func _match_name(pad: Dictionary) -> Dictionary:
	if str(pad["name"]).is_empty() or str(pad["guid"]).is_empty():
		return {}
	var found := {}
	for entry in _known:
		if int(entry["device"]) < 0 and str(entry["name"]) == str(pad["name"]) and not str(entry["guid"]).is_empty():
			if found.is_empty() or (bool(entry["waiting"]) and not bool(found["waiting"])):
				found = entry
	return found


func _remember(pad: Dictionary) -> Dictionary:
	var ordinal := 1
	while has_key(key_for(str(pad["guid"]), str(pad["name"]), ordinal)):
		ordinal += 1
	var entry := _new_entry(str(pad["guid"]), str(pad["name"]), ordinal)
	_known.append(entry)
	return entry


static func _bind(entry: Dictionary, pad: Dictionary) -> void:
	entry["device"] = int(pad["device"])
	entry["waiting"] = false
	entry["guid"] = str(pad["guid"])
	entry["name"] = str(pad["name"])
	entry["group"] = _group_of(str(pad["guid"]), str(pad["name"]))


## The pad of `entry` is not plugged in any more; its place waits when places are held.
func _unplug(entry: Dictionary) -> void:
	entry["device"] = -1
	entry["waiting"] = hold_unplugged


## What `changed` is about: who is plugged in, who is remembered and whose place waits.
func _state() -> String:
	return "%s %d %s" % [devices(), _known.size(), waiting()]


func _entry(key: String) -> Dictionary:
	for entry in _known:
		if str(entry["key"]) == key:
			return entry
	return {}


## Forgets the oldest unplugged pads past MAX_KNOWN, but none whose place waits.
func _forget_oldest() -> void:
	var i := 0
	while _known.size() > MAX_KNOWN and i < _known.size():
		if int(_known[i]["device"]) < 0 and not bool(_known[i]["waiting"]):
			_known.remove_at(i)
		else:
			i += 1


static func _int_or(value: Variant, fallback: int) -> int:
	if typeof(value) == TYPE_INT:
		return value
	if typeof(value) == TYPE_FLOAT and is_finite(value) and float(value) == floorf(value):
		return int(value)
	return fallback
