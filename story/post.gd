extends StoryEvent
## Letters. They come in the night and wait in the mailbox by the door (its flag goes up). Called through Tale and from mornings.gd.
## The words: letter.json (the Council, on occasions), mail.json (mail.council, and mail.<who> with .groove and .year2 versions).
## What a letter brings is in Defs.ENCLOSED ("mail.lumi#0" -> "seed-moon-cabbage*3").
## In the box (G.s.post): "S:<scene id>" for a letter that is a scene, "T:<words>" for a plain one, then perhaps "|<item>*<n>+...".

## The neighbours who write once Arabella has met them.
const NEIGHBOURS := ["barnaby", "saffron", "nerine", "vesper", "rivet", "maris", "chime"]

## Read everything waiting in the mailbox, oldest first, and take what came with it.
func read_post() -> void:
	while not G.s["post"].is_empty():
		var letter: PackedStringArray = str(G.s["post"].pop_front()).split("|")
		sound("page-turn")
		if letter[0].begins_with("S:"):
			await scene(letter[0].substr(2))
		else:
			await Hud.read("letter", [letter[0].substr(2)])
		if letter.size() > 1 and letter[1] != "":
			_unpack(letter[1])

## "pipe*2+dew*30": take what was in the envelope, and say what it was.
func _unpack(enclosed: String) -> void:
	var got: Array = []
	for bit in enclosed.split("+"):
		var item := bit.get_slice("*", 0)
		var n := maxi(1, int(bit.get_slice("*", 1))) if bit.contains("*") else 1
		var times := "%d × " % n if n > 1 else ""
		if item == "dew":
			dew(n)
			got.append("%d %s" % [n, Lang.t("Dew")])
		elif Defs.DISHES.has(item):
			# a cooked dish goes where dishes are kept
			for i in n:
				G.stack_into(G.s["pantry"], item, 99, 99)
			got.append("%s%s (%s)" % [times, Lang.t(Defs.DISHES[item]["name"]), text("letter.note_pantry")])
		else:
			give(item, n)
			got.append(times + Lang.t(Defs.item(item)["name"]))
	toast("%s %s" % [text("letter.note_with"), ", ".join(got)], 2600)

## The Council writes when it has something to be dry about: one letter a morning at most, the first here whose time has come.
func council_letter() -> void:
	# letter.<id>, the flag that says it was sent, and whether its time has come
	var first_heart := G.FAIRIES.any(func(f: String) -> bool: return bool(flag(f + "_01")))
	var all_five := G.FAIRIES.all(func(f: String) -> bool: return G.s["hearts"][f] >= 5)
	var day := int(G.s["day"])
	var due := [
		["first-heart", "letter_first", first_heart and num("first_heart_day") < day],
		["marsh", "letter_marsh", flag("marsh_drained")],
		["year", "letter_year", day > 112],
		["deed", "letter_deed", flag("orchard_deed") and day > num("orchard_deed")],
		["first-boss", "letter_first-boss", flag("boss_blightcap")],
		["all-five", "letter_all-five", all_five],
		["first-winter", "letter_first-winter", G.season() == "Winter"],
		["sprocket", "letter_sprocket", flag("sprocket")],
		["second-year", "letter_second-year", day > 224],
		["after-good", "letter_after-good", flag("ending_good")],
	]
	for l in due:
		if l[2] and not flag(l[1]) and Story.has("letter." + l[0]):
			set_flag(l[1])
			G.s["post"].append("S:letter." + l[0])
			return

## The regular post: every second week a notice from the Council, each more defeated than the last; once a week somebody in the
## valley writes, and may leave something with it.
func regular_post() -> void:
	var day := int(G.s["day"])
	if day % 14 == 11:
		_council_notice()
	if day % 7 == 4 and day > 7:
		_somebody_writes(day)

## The next notice that is already true: some answer a thing she has done ("after" in mail.json) and wait for it, the others go ahead.
## mail_council counts the notices sent without a gap, mail_council_<n> marks those sent out of turn.
func _council_notice() -> void:
	for i in Story.rows("mail.council").size():
		if i < num("mail_council") or flag("mail_council_%d" % i) or Story.held("mail.council", i):
			continue
		set_flag("mail_council_%d" % i)
		G.s["post"].append("T:" + Story.line_at("mail.council", i)["text"])
		while flag("mail_council_%d" % num("mail_council")):
			set_flag("mail_council", num("mail_council") + 1)
		return

func _somebody_writes(day: int) -> void:
	var writers := G.FAIRIES.filter(func(f: String) -> bool: return G.s["hearts"][f] >= 2)
	writers += NEIGHBOURS.filter(func(n: String) -> bool: return num("met_" + n) > 0)
	if writers.is_empty():
		return
	var from: String = writers[int(G.day_roll(day, 9) * writers.size())]
	var n := num("mail_" + from)
	# Which list, and which letter of it: some are written for the time after the good ending, some for the second year.
	var id := "mail." + from
	var at := n % maxi(1, Story.rows(id).size())
	if flag("groove") and n % 2 == 1 and Story.has(id + ".groove"):
		id += ".groove"
		at = (n / 2) % 2
	elif day > 112 and n % 3 == 2 and Story.has(id + ".year2"):
		id += ".year2"
		at = (n / 3) % 2
	# One that speaks of something still to come is passed over for the next of the list.
	for i in Story.rows(id).size():
		if not Story.held(id, at):
			break
		at = (at + 1) % Story.rows(id).size()
	if Story.held(id, at):    # nothing in this list is true yet: an ordinary letter
		id = "mail." + from
		at = range(Story.rows(id).size()).filter(func(i: int) -> bool: return not Story.held(id, i))[n % 2]
	var which := "%s#%d" % [id, at]
	# A letter the writer has replaced since is found under another id.
	var l := {}
	if Defs.MAILFIX.has(which):
		l = Story.line_at(Defs.MAILFIX[which][0], Defs.MAILFIX[which][1])
	if l.is_empty():
		l = Story.line_at(id, at)
	if l.is_empty():
		return
	set_flag("mail_" + from, n + 1)
	# A letter that names nothing brings nothing.
	G.s["post"].append("T:%s|%s" % [l["text"], Defs.ENCLOSED.get(which, "")])

## Say that there is post.
func flag_is_up() -> void:
	var n: int = G.s["post"].size()
	if n > 1:
		toast(text("mail.note_flags", {"n": n}), 2600)
	elif n == 1:
		toast(text("mail.note_flag"), 2600)
