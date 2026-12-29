extends Node
## The written scenes, and playing them. (Game/src/story/dialogue.ts)
## Every scene is in story/text/<language>/<group>.json, where the group is the id up to its first dot: "pip_04.start" is in
## pip_04.json. A line is { who, face, text }, and may carry pose, emote, over, sting, tag. A row { "choice": [ { text, tag, lines } ] }
## asks a question. "after" / "until": see _held_back(). In the editor and in debug runs a changed file is read again the next time one of its scenes plays.

const NAMED := [["greater arabella", "lumi_07"], ["arabella's scowl", "pip_10"]]

var _d: Dictionary = {}          # id -> rows
var _when: Dictionary = {}       # group -> modified time
var BOOKS: Array = []
var _event_re := RegEx.create_from_string("^(pip|ember|lumi|bramble)_(\\d\\d)\\.(?!barks|hold)")

func _init() -> void:
	reload()

func _dir() -> String:
	return "res://story/text/%s/" % Lang.lang

func reload() -> void:
	_d.clear()
	_when.clear()
	for f in DirAccess.get_files_at(_dir()):
		if f.ends_with(".json") and not f.begins_with("_"):
			_read(f.get_basename())
	BOOKS = JSON.parse_string(FileAccess.get_file_as_string(_dir() + "_books.json"))

func _read(group: String) -> void:
	var path := _dir() + group + ".json"
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (v is Dictionary):
		push_error("story text does not parse: " + path)
		return
	_when[group] = FileAccess.get_modified_time(path)
	for id in v:
		_d[id] = v[id]

## A file that was saved since it was read is read again (debug runs only).
func _fresh(id: String) -> void:
	if not OS.is_debug_build():
		return
	var g := id.get_slice(".", 0)
	if _when.has(g) and FileAccess.get_modified_time(_dir() + g + ".json") != _when[g]:
		_read(g)

func has(id: String) -> bool:
	return _d.get(id) is Array and not _d[id].is_empty()

## How many versions an everyday exchange has.
func sets_of(id: String) -> int:
	return 0 if not has(id) else (_d[id].size() if _d[id][0] is Array else 1)

static func _line(e: Dictionary) -> Dictionary:
	var out := e.duplicate()
	if out.get("who", "") == "Letter":
		out["who"] = ""
	out["who"] = out.get("who", "")
	out["text"] = out.get("text", "")
	return out

## Play rows of a scene, choices included. Returns the tags of the answers picked, in order.
func play(entries: Array) -> Array:
	var tags: Array = []
	var run: Array = []
	var letter: Array = []
	for e: Dictionary in entries:
		# Somebody walks into or out of the picture: no words, the interface just moves the figure.
		if e.has("stage"):
			run.append({"who": "", "text": "", "stage": {"act": e["stage"], "who": e.get("who", ""), "side": e.get("side", "")}})
			continue
		if not e.has("choice") and e.get("who", "") == "Letter":
			if not run.is_empty():
				await Hud.say(run)
				run = []
			letter.append(e["text"])
			continue
		if not letter.is_empty():
			await Hud.read("letter", letter)
			letter = []
		if e.has("choice"):
			if not run.is_empty():
				await Hud.say(run)
				run = []
			var texts: Array = e["choice"].map(func(o: Dictionary) -> String: return o["text"])
			var pick: int = await Hud.choose("Arabella", texts)
			var c: Dictionary = e["choice"][pick]
			tags.append(c.get("tag", ""))
			tags.append_array(await play(c.get("lines", [])))
		else:
			run.append(_line(e))
	if not letter.is_empty():
		await Hud.read("letter", letter)
	if not run.is_empty():
		await Hud.say(run)
	return tags

## A scene with values filled in: "The Fair is in {left} days" with { "left": 3 }. Every {name} in its lines is replaced.
func tell(id: String, fill: Dictionary = {}) -> Array:
	_fresh(id)
	if not has(id):
		push_error("no such text: " + id)
		return []
	if fill.is_empty():
		return await scene(id)
	return await play(_fill(_d[id], fill))

## One text by id, for goals, notes, prompts and answers in a list: its first line's words, values filled in.
func text(id: String, fill: Dictionary = {}) -> String:
	_fresh(id)
	if not has(id):
		push_error("no such text: " + id)
		return id
	return str(_fill(rows(id)[0].get("text", ""), fill))

## All the texts of a list by id, one per line (the answers of a question, the pages of a letter).
func texts(id: String, fill: Dictionary = {}) -> Array:
	_fresh(id)
	return _fill(_said(id).map(func(e: Dictionary) -> String: return e["text"]), fill)

func _fill(v: Variant, fill: Dictionary) -> Variant:
	if v is String:
		for k in fill:
			v = v.replace("{%s}" % k, str(fill[k]))
		return v
	if v is Array:
		return v.map(func(x: Variant) -> Variant: return _fill(x, fill))
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = _fill(v[k], fill)
		return out
	return v

## The painting an event opens on, or "".
func still_of(event_id: String) -> String:
	var p := event_id.split("_")
	if p.size() < 2:
		return ""
	var start := "%s-%s" % [p[0], p[1]]
	for l: String in Defs.META["story"].get("event-stills", {}).get("labels", []):
		if l.begins_with(start):
			return "bg-story-" + l
	return ""

## A whole scene by id. `fallback` is played when the file has no such scene.
func scene(id: String, fallback: Array = []) -> Array:
	_fresh(id)
	if not has(id):
		if not fallback.is_empty():
			await Hud.say(fallback)
		return []
	# The first scene of a friendship event opens on its painting, once, unless a picture is already up.
	var m := _event_re.search(id)
	if m:
		var ev := "%s_%s" % [m.get_string(1), m.get_string(2)]
		var still := still_of(ev)
		if still != "" and not Hud.painting() and not G.flag("still_" + ev):
			G.set_flag("still_" + ev)
			await Hud.backdrop(still, 500)
			var got: Array = await play(_d[id])
			await Hud.backdrop("")
			return got
	return await play(_d[id])

## A line that speaks of something not yet named in the story waits for that event.
func _early(text: Variant) -> bool:
	if not (text is String):
		return false
	for n in NAMED:
		if text.to_lower().contains(n[0]) and not G.flag(n[1]):
			return true
	return false

## The same for a whole line: "after": "<flag>" keeps it back until that has happened, "until": "<flag>" drops it from then on.
func _held_back(e: Dictionary) -> bool:
	return _early(e.get("text")) or (e.has("after") and not G.flag(e["after"])) or (e.has("until") and bool(G.flag(e["until"])))

## An everyday exchange with several versions: plays the next one each time. False when the file has none.
func turn(id: String) -> bool:
	_fresh(id)
	if not has(id):
		return false
	var sets: Array = _d[id] if _d[id][0] is Array else [_d[id]]
	var n := int(G.flag("said_" + id))
	var tries := 0
	while tries < sets.size() and sets[n % sets.size()].any(_held_back):
		n += 1
		tries += 1
	if tries >= sets.size():
		return false
	G.set_flag("said_" + id, n + 1)
	await play(sets[n % sets.size()])
	return true

## One line out of a list: one with this tag, or, when no tag is asked for, one of those without any: a marked line is for its own moment
## (a time of life, a friend who is there). Only a list where every line is marked gives any of them. {} when there is none.
func one(id: String, tag := "") -> Dictionary:
	_fresh(id)
	var said := _said(id)
	var all := said.filter(func(e: Dictionary) -> bool: return e.get("tag", "") == tag)
	if all.is_empty() and tag == "":
		all = said
	all = all.filter(func(e: Dictionary) -> bool: return not _held_back(e))
	return _line(all.pick_random()) if not all.is_empty() else {}

func _said(id: String) -> Array:
	return rows(id).filter(func(e: Variant) -> bool: return e is Dictionary and e.has("text"))

## The text of one line by position, for barks ordered by occasion. `pair` picks one of two.
func nth(id: String, pair: int) -> String:
	if pair < 0:
		return ""
	var l := rows(id)
	var at := pair * 2 + randi() % 2
	if at >= l.size():
		at = pair * 2
	return str(l[at].get("text", "")) if at < l.size() else ""

## A book, on the painted open book, a spread at a time.
func read(id: String) -> bool:
	for b in BOOKS:
		if b["id"] == id:
			var parts: Array = ["%s\n\nin %s's hand" % [b["title"], b["author"]]]
			for pg: String in b["pages"]:
				for para in pg.split("\n\n"):
					var bit := " ".join(Array(para.split("\n")).map(func(x: String) -> String: return x.strip_edges())).strip_edges()
					if bit != "":
						parts.append(bit)
			await Hud.read("book", parts)
			G.set_flag("read_" + id)
			return true
	return false

## Every line of a list that carries one of these tags.
func tagged(id: String, tags: Array) -> Array:
	return _said(id).filter(func(e: Dictionary) -> bool: return e.get("tag", "") in tags and not _held_back(e)).map(_line)

## Whether entry `n` of a list (a line, or the first line of an exchange) must still wait, or is over.
func held(id: String, n: int) -> bool:
	var l := rows(id)
	if n < 0 or n >= l.size():
		return true
	var e: Variant = l[n][0] if l[n] is Array else l[n]
	return e is Dictionary and _held_back(e)

## The lines of a list that may be said now, in file order.
func lines_now(id: String) -> Array:
	return _said(id).filter(func(e: Dictionary) -> bool: return not _held_back(e)).map(_line)

## A scene exactly as the file has it, for lists that are read by position or by tag.
func rows(id: String) -> Array:
	return _d.get(id, []) if _d.get(id, []) is Array else []

## Any one text out of part of a list; "" when the file has none.
func any_of(id: String, from := 0, n := 99) -> String:
	var all := rows(id).slice(from, from + n).filter(func(e: Variant) -> bool: return e is Dictionary and str(e.get("text", "")) != "" and not _held_back(e))
	return all.pick_random()["text"] if not all.is_empty() else ""

## The last part of every id that starts this way, in file order.
func ids_under(prefix: String) -> Array:
	var out: Array = []
	for k: String in _d:
		if k.begins_with(prefix):
			out.append(k.substr(prefix.length()))
	return out

## One line of a list by position; {} when there is none.
func line_at(id: String, n: int) -> Dictionary:
	var l := rows(id)
	return _line(l[n]) if n >= 0 and n < l.size() and l[n] is Dictionary and l[n].has("text") else {}

## One of a set of exchanges, picked by number (rounds of a game, days of a job). `part`: only that line of it.
func round_of(id: String, n: int, part := -1) -> bool:
	_fresh(id)
	var l := rows(id)
	if n < 0 or n >= l.size() or not (l[n] is Array):
		return false
	await play(l[n] if part < 0 else l[n].slice(part, part + 1))
	return true

## The game's own sentence in the writer's words, and in the language being played.
func fixed(text: String) -> String:
	return Lang.t(text)
