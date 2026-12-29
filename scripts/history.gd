extends Node
## A tester's tool: a copy of the save every morning, so that after a change to the game one can go back to an earlier day, look at
## what was fixed, and return to where the playthrough really stands. Switched on in Settings. (Game/src/core/history.ts)
##
## - Every morning, after the night's save, that save is copied under its day. A day that is locked is never replaced.
## - "Lock this moment" keeps the present moment as a locked copy.
## - Travelling to a copy is a visit: the real progress is put by first ("My progress"), nothing played during a visit is copied into
##   the history, and one choice goes back. "Stay here" makes the visited day the real progress instead.
##
## The copies are files in <user data>/history. An entry of the list is { id, day, min, label, locked, kind }; kind is "morning",
## "kept" or "progress".

func _dir() -> String:
	return Prefs.DIR + "history/"
func _file(id: String) -> String:
	return _dir() + id + ".save"
func _index_file() -> String:
	return _dir() + "index-%d.txt" % G.slot

func _read_index() -> Array:
	if not FileAccess.file_exists(_index_file()):
		return []
	var v: Variant = str_to_var(FileAccess.get_file_as_string(_index_file()))
	return v if v is Array else []

func _write(path: String, text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	return f != null and f.store_string(text)

func _write_index(list: Array) -> bool:
	return _write(_index_file(), var_to_str(list))

func _find(id: String) -> Dictionary:
	for e in _read_index():
		if e["id"] == id:
			return e
	return {}

## The save as it stands in the slot being played.
func _saved() -> String:
	return FileAccess.get_file_as_string(G.path_of(G.slot)) if G.has_save(G.slot) else ""

func _hhmm(minutes: float) -> String:
	return "%02d:%02d" % [int(minutes) / 60 % 24, int(minutes) % 60 / 10 * 10]

func _store(id: String, state: Dictionary, label: String, locked: bool, kind: String, raw: String) -> bool:
	if not _write(_file(id), raw):
		return false
	var list := _read_index().filter(func(x: Dictionary) -> bool: return x["id"] != id)
	list.append({"id": id, "day": state["day"], "min": state["minutes"], "label": label, "locked": locked, "kind": kind})
	return _write_index(list)

## Is the day history switched on?
func history_on() -> bool:
	return bool(Prefs.get_pref("history", false))

## Is the game being played from an earlier copy, with the real progress put by?
func visiting() -> bool:
	return bool(G.flag("visiting"))

## The copies of this slot, newest day first. The real progress put by during a visit is first of all.
func entries() -> Array:
	var list := _read_index()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a["kind"] == "progress") != (b["kind"] == "progress"):
			return a["kind"] == "progress"
		return a["day"] > b["day"] or (a["day"] == b["day"] and a["min"] > b["min"]))
	return list

## Call right after the night's save: copies it under its day. Not during a visit, and never over a locked day.
func keep_morning() -> void:
	if not history_on() or visiting():
		return
	var raw := _saved()
	var s := G.state_of(raw)
	if s.is_empty():
		return
	var id := "%d-d%d" % [G.slot, s["day"]]
	if _find(id).get("locked", false):
		return
	_store(id, s, G.describe(s), false, "morning", raw)

## Keep the save as it stands now as a locked copy. The caller saves first.
func keep_now() -> bool:
	var raw := _saved()
	var s := G.state_of(raw)
	if s.is_empty():
		return false
	return _store(_new_id(), s, "%s  ·  %s" % [_hhmm(s["minutes"]), G.describe(s)], true, "kept", raw)

func _new_id() -> String:
	return "%d-k%d" % [G.slot, int(Time.get_unix_time_from_system() * 1000)]

func set_locked(id: String, on: bool) -> void:
	var list := _read_index()
	for e in list:
		if e["id"] == id:
			e["locked"] = on
	_write_index(list)

func remove(id: String) -> void:
	DirAccess.remove_absolute(_file(id))
	_write_index(_read_index().filter(func(x: Dictionary) -> bool: return x["id"] != id))

## Put a copy in the slot, to be loaded when the game starts again. Going out from the real progress, that progress is put by first
## (the caller has just saved it) and the copy is marked as a visit. Going back to the progress ends the visit.
func travel(id: String) -> bool:
	var e := _find(id)
	if e.is_empty() or not FileAccess.file_exists(_file(id)):
		return false
	var s := G.state_of(FileAccess.get_file_as_string(_file(id)))
	if s.is_empty():
		return false
	if e["kind"] == "progress":
		s["flags"].erase("visiting")
	else:
		if not visiting():
			var mine := _saved()
			var ms := G.state_of(mine)
			if ms.is_empty() or not _store("%d-progress" % G.slot, ms, "My progress  ·  %s  ·  %s" % [_hhmm(ms["minutes"]), G.describe(ms)], true, "progress", mine):
				return false
		s["flags"]["visiting"] = 1
	if not _write(G.path_of(G.slot), var_to_str(s)):
		return false
	if e["kind"] == "progress":
		remove(id)
	return true

## The visited day becomes the real progress. What was put by stays in the list as an ordinary locked copy, in case that was a mistake.
func stay() -> void:
	var list := _read_index()
	for e in list:
		if e["kind"] == "progress":
			var id := _new_id()
			if DirAccess.rename_absolute(_file(e["id"]), _file(id)) == OK:
				e["id"] = id
				e["kind"] = "kept"
				e["label"] = str(e["label"]).replace("My progress", "Was my progress")
	_write_index(list)
	G.s["flags"].erase("visiting")
