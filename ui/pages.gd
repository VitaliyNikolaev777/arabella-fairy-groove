extends RefCounted
## What the pause menu opens: the page of news itself, the journal, the almanac, gear and oils, the bag, the manual, the short lessons
## and Lumi's books. (openMenu and the pages after it in Game/src/scenes/ui.ts.) Settings and saves are in ui/settings.gd.

const FAIRIES := ["pip", "ember", "lumi", "bramble"]

# ---- the pause menu ----
func open_menu() -> void:
	if Hud.auto.is_valid():
		return
	Hud.menu_open = true
	var at := 0
	while true:
		# Asked afresh each time round: the day's news, and the pages that appear as the story opens them. Quit is the last row.
		var news := _news()
		var extra := _extra_pages()
		var rows: Array = ["Back to the game", "Save", "Journal", "Gear and oils", "Settings", "Achievements"] + extra.map(func(e: Array) -> String: return e[0]) + ["Quit to title"]
		if _bench():
			rows.append("Test bench")
		at = await Hud.choose(news["title"], rows, news["deco"], at, _carried())
		var quit := 6 + extra.size()
		if at == 1:
			if save_now():
				break
			Hud.toast("Not down here. The game saves when Arabella sleeps, and from the menu above ground.", 2600)
			break
		elif at == 2:
			await Hud.backdrop("bg-story-journal-page", 160)
			await journal_book()
			await Hud.backdrop("", 160)
		elif at == 3:
			await gear_page()
		elif at == 4:
			if await Hud.settings.settings_page():
				break
		elif at == 5:
			await Hud.backdrop("bg-story-menu-backdrop", 160)
			await Hud.settings.achievements_page()
			await Hud.backdrop("", 160)
		elif at >= 6 and at < quit:
			await extra[at - 6][1].call()
		elif at == quit:
			var line: Dictionary = Story.one("quit.confirm")
			if await Hud.choose("\"%s\"" % line["text"] if not line.is_empty() else "Leave the valley for now?", ["Stay", "Save and quit to title"]) != 1:
				continue
			quit_to_title()
			break
		else:
			if at == quit + 1:
				Hud.menu_open = false
				await _bench().open()
			break
	Hud.menu_open = false

## The test bench (scripts/bench.gd), in debug runs only.
func _bench() -> Node:
	return Hud.get_node_or_null("/root/Bench") if OS.is_debug_build() else null

## The game is saved from the menu above ground; underground only sleep saves it.
func can_save() -> bool:
	return Stage.is_active("Farm") or Stage.is_active("Place")

## The place writes down what it holds, then the save is written. True if this can be done here.
func write_save() -> bool:
	if not can_save():
		return false
	Stage.place.persist()
	return G.save_game()

func save_now() -> bool:
	if not can_save():
		return false
	Sfx.play("save-done")
	if Stage.place.has_method("save_now"):
		Stage.place.save_now()
	else:
		write_save()
		Hud.toast("Saved to slot %d" % G.slot)
		Barks.shout("bark.arabella.save", null, 500)
	return true

func quit_to_title() -> void:
	if write_save():
		to_title()
	else:
		Hud.toast("Not down here. The game saves when Arabella sleeps, and from the menu above ground.", 2600)

func to_title() -> void:
	Stage.main.title.call_deferred()   # deferred: the place that opened this menu is about to be cleared away

## The first page: the date and the weather, with its small picture. { title, deco } (How each friendship stands is in the journal.)
func _news() -> Dictionary:
	var ahead := str(Hearts67.forecast()) if Hearts67.forecast() else ""
	var weather := ("snow" if G.season() == "Winter" else "rain") if G.s["rain"] else ("no wind today" if G.s["still"] else "")
	var head: Array = ["%s %d, year %d" % [G.season(), G.day_of_season(), G.year()], "Level %d" % G.s["level"], weather, ahead]
	var deco: Array = []
	if ahead != "":
		var kind := "sun"
		for sign_ in [["snow", "snow"], ["rain", "rain"], ["frost", "frost"], ["no wind", "still"]]:
			if ahead.contains(sign_[0]):
				kind = sign_[1]
				break
		deco.append([0, "st-forecast-" + kind])
	return {"title": "  ·  ".join(head.filter(func(x: String) -> bool: return x != "")), "deco": deco}

## The purse, the bag, the pantry and the basket as pictures with a number, for the sheet at the right.
func _carried() -> Array:
	var stacks := func(list: Array) -> Array: return list.map(func(k: Dictionary) -> Array: return ["st-food-" + str(k["id"]), str(int(k["n"]))])
	return [["", [["st-ui-icons-coin", str(int(G.s["dew"]))]]], ["Bag", _bag().map(func(id: String) -> Array: return [Defs.item(id).get("icon", ""), str(G.have(id))])], ["Pantry", stacks.call(G.s["pantry"])], ["Lunch basket", stacks.call(G.s["basket"])]]

## What is in the bag, kind by kind.
func _bag() -> Array:
	var ids: Array = G.s["inv"].keys().filter(func(id: String) -> bool: return G.have(id) > 0)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var x: String = Defs.item(a)["kind"]
		var y: String = Defs.item(b)["kind"]
		return a < b if x == y else x < y)
	return ids

## Pages that appear as the story opens them: [label, what opens it].
func _extra_pages() -> Array:
	var out: Array = []
	if Stage.is_active("Dungeon") and not DungeonMap.place_of(Stage.place.room_id).is_empty():
		out.append(["Map of this place", map_page])
	if Story.has("teach.move"):
		out.append(["How to play", teach_page])
	var tiles := _bag_tiles()
	if not tiles.is_empty():
		out.append(["Bag", func() -> void: await Hud.shelf("Bag  ·  what she is carrying, in the pantry and in the lunch basket", tiles, 0, "close")])
	if Story.has("glossary"):
		out.append(["Words of the valley", glossary_page])
	if G.flag("bookshelf") and Story.has("book.creature.sprout-slime"):
		out.append(["The book of things", things_page])
	out.append(["Irrigation manual", manual_page])
	if Stage.is_active("Farm"):
		out.append(["Water: sources and pumps", func() -> void: await Hud.choose("Water\n\n" + "\n".join(G.farm.report()), ["Back"])])
	if G.flag("bookshelf"):
		out.append(["Bookshelf", bookshelf_page])
	return out

## The dungeon she is in, as far as she has seen it (scripts/dungeon/maps.gd, drawn by ui/map_page.gd).
func map_page() -> void:
	var here: Node = Stage.place
	var map := DungeonMap.page(here.room_id, Vector2(here.player.px / Defs.TW, here.player.py / Defs.TH))
	await Hud.ask_page({"look": "map", "title": map["title"], "options": [], "deco": [], "map": map}, "ui-open")

## One tile for each thing, with how many there are and its sentence in the valley's words underneath.
func _bag_tiles() -> Array:
	var said := func(id: String) -> String: return str(Story.one("item." + id.trim_prefix("seed-")).get("text", ""))
	var tiles: Array = _bag().map(func(id: String) -> Dictionary: return {"name": Defs.item(id)["name"], "icon": Defs.item(id).get("icon", ""), "count": str(G.have(id)), "text": said.call(id)})
	for from in ["pantry", "basket"]:
		for k in G.s[from]:
			tiles.append({"name": Defs.DISHES[k["id"]]["name"], "icon": "st-food-" + str(k["id"]), "count": str(int(k["n"])), "text": said.call(k["id"]), "price": from})
	return tiles

# ---- the journal ----
## Four neighbours, the sentence and the almanac as portraits to choose from, then that one's cards in a stack, the latest at the
## bottom.
func journal_book() -> void:
	if Hud.auto.is_valid():
		return
	var who: Array = FAIRIES + ["arabella", "almanac"]
	var at := 0
	while true:
		var tiles: Array = who.map(_portrait)
		at = await Hud.ask_page({"look": "portraits", "title": "Journal", "options": tiles, "tiles": tiles, "cols": tiles.size(), "deco": [], "i": at}, "ui-open")
		if at < 0:
			return
		var f: String = who[at]
		if f == "almanac":
			await almanac()
			continue
		var cards: Array = Journal.sentence_cards(Hud.objective) if f == "arabella" else Journal.fairy_cards(f)
		var open := cards.size() - 1   # it opens on what is to be done now, or else on the newest card
		for n in cards.size():
			if cards[n]["state"] == "now":
				open = n
		await Hud.ask_page({"look": "cards", "title": "The sentence" if f == "arabella" else _name_and_birthday(f), "options": cards, "cards": cards, "art": tiles[at]["icon"], "deco": [], "i": maxi(0, open)}, "page-turn")

func _portrait(f: String) -> Dictionary:
	if f == "almanac":
		return {"name": "Crop almanac", "icon": Defs.CROP_LOOK["golden-glow-turnip"]["ripe"]["tex"], "price": "%d crops" % Defs.CROPS.size(), "text": "seasons, days, water"}
	if f == "arabella":
		return {"name": "The sentence", "icon": "st-cutscene-arabella-calm", "price": "and all five", "text": ""}
	return {"name": G.fairy_data(f)["name"], "icon": "st-cutscene-%s-calm" % f, "price": "%d of 10" % G.s["hearts"][f], "text": Journal.fairy_line(f), "flower": Hud.affinity_flower(100.0 if G.s["hearts"][f] >= 10 else G.s["aff"][f])}

## Her name and, once they have met, her birthday.
func _name_and_birthday(f: String) -> String:
	var when := "?"
	if G.s["hearts"][f] >= 1 and Tale.BIRTHDAYS is Dictionary:
		when = "%s %d" % [Lang.t(Tale.BIRTHDAYS[f][0]), Tale.BIRTHDAYS[f][1]]
	return "%s\n%s: %s" % [Lang.t(G.fairy_data(f)["name"]), Lang.t("Birthday"), when]

# ---- the almanac ----
const THIRST := ["", "Water it every second day.", "Water it every day: it grows only on watered days.", "Water it every day: it wilts after two dry days running."]

## Every crop on a shelf of pictures: when it grows, how long it takes, how thirsty it is and what it fetches.
func almanac() -> void:
	if Hud.auto.is_valid():
		return
	var at := 0
	while true:
		var tiles: Array = Defs.CROPS.keys().map(_crop_tile)
		var i: int = await Hud.shelf("Crop almanac  ·  it is %s: what cannot be sown now is faded" % G.season(), tiles, at, "next")
		if i < 0:
			return
		at = (i + 1) % tiles.size()

func _crop_tile(id: String) -> Dictionary:
	var c: Dictionary = Defs.CROPS[id]
	# The two gift crops stay unnamed until she has them.
	if not (c["seed"] > 0 or G.have(id) > 0 or G.have("seed-" + id) > 0 or G.flag("pip_10" if id == "arabellas-scowl" else "bramble_10")):
		return {"name": "???", "price": "?", "text": "A seed nobody sells. Somebody in the valley may give it, one day.", "dim": true}
	var grows: PackedStringArray = str(c["seasons"]).split(" ")
	var now := G.season() in grows
	var text := "Grows all year" if grows.size() == 4 else "Grows in " + ", ".join(grows)
	if not now:
		text += "  (not now: it is %s)" % G.season()
	text += ".  Ripe in %d days.  %s" % [c["days"], THIRST[c["thirst"]]]
	if c.get("night"):
		text += "  Grows at night."
	if c.get("hardy"):
		text += "  Frost does not hurt it."
	text += "\nSells for %d Dew." % c["sell"]
	text += "  Five seeds cost %d Dew." % (c["seed"] * 5) if c["seed"] else "  The seed is not sold."
	text += "  Under glass it ignores the season."
	var ripe: String = Defs.CROP_LOOK[id]["ripe"]["tex"]
	return {"name": c["name"], "icon": ripe if Tex.exists(ripe) else Defs.item(id)["icon"], "price": " ".join(G.SEASONS.filter(func(sn: String) -> bool: return sn in grows).map(func(sn: String) -> String: return sn.left(2))), "text": text, "dim": not now}

# ---- gear ----
const SICKLE_ICONS := ["st-tools-sickle-copper", "st-tools-sickle-brass", "st-tools-sickle-moonsteel"]

## Sickle, apron, two charms, and oil for the blade: a shelf of pictures, as in the shops. Leaving the shelf goes back.
func gear_page() -> void:
	var at := 0
	while true:
		var gear: Dictionary = G.s["gear"]
		var tiles: Array = []
		var does: Array = []          # what choosing each tile does
		var sickle := int(gear["sickle"])
		var better := "Put away. The %s is the better blade." % Defs.SICKLES[sickle]
		var today := G.oil()
		var text := "In her hand, always: +%d to every blow. A better sickle takes the place of the last by itself." % (sickle * 2) if sickle else "Her sickle. Ember forges better ones."
		if today != "":
			text += "\nOiled today: %s." % today
		tiles.append({"name": Defs.SICKLES[sickle], "icon": SICKLE_ICONS[sickle], "text": text, "count": "oiled" if today != "" else "in hand"})
		does.append(func() -> void: Hud.toast(Defs.SICKLES[sickle], 1600))
		# The tools found underground: always at work down there, and on the farm unless she puts them aside.
		for t: Array in [["has_pouch", "pouch_off", "Seed pouch", "st-gear-seed-pouch", "Sows three beds in a row. Underground its seed grows a vine on soft soil."],
				["has_deep_can", "deep_can_off", "Deep can", "obj-watering-can", "Waters three beds in a row. Underground it turns wheels, fills basins and puts out pale flames."],
				["has_ice_shovel", "ice_shovel_off", "Ice shovel", "st-tools-canal-shovel", "Digs three squares of canal in a row. Underground it cuts grooves in the ice for crystals to follow."],
				["has_magnet_hoe", "magnet_hoe_off", "Magnet hoe", "st-tools-hoe", "Tills three beds in a row. Underground it draws iron crates to her and takes the plates off machines."]]:
			if not G.flag(t[0]):
				continue
			var aside := bool(G.flag(t[1]))
			var how := "On the farm it does one bed at a time now: choose it to change that." if aside else "Choose it to do one bed at a time on the farm."
			var many := "one bed" if aside else "three beds"
			if t[0] == "has_ice_shovel":
				how = "On the farm it digs one square at a time now: choose it to change that." if aside else "Choose it to dig one square at a time on the farm."
				many = "one square" if aside else "three squares"
			tiles.append({"name": t[2], "icon": t[3], "text": "%s\n%s" % [Lang.t(t[4]), Lang.t(how)], "count": many})
			does.append(func() -> void:
				G.set_flag(t[1], not aside)
				Sfx.play("equip"))
		for id in _owned("apron"):
			var worn: bool = gear["apron"] == id
			tiles.append(_gear_tile(id, "She is wearing it: choose it to take it off." if worn else "Choose it to put it on.", "worn" if worn else ""))
			does.append(func() -> void:
				G.wear("" if worn else id)
				Sfx.play("equip"))
		for id in _owned("charm"):
			var on: bool = id in gear["charms"]
			tiles.append(_gear_tile(id, "On: choose it to take it off." if on else "Choose it to put it on (two charms at most).", "on" if on else ""))
			does.append(_change_charm.bind(id))
		for id in _owned("oil"):
			tiles.append(_gear_tile(id, "Choose it to oil the sickle for today.", str(G.have(id))))
			does.append(func() -> void:
				if G.apply_oil(id):
					Sfx.play("oil-apply")
					Hud.toast("The blade is slick with %s." % Defs.GEAR[id]["name"], 1400))
		# The sickles she has outgrown stay on the shelf, so that it is plain where they went.
		for n in range(sickle - 1, -1, -1):
			tiles.append({"name": Defs.SICKLES[n], "icon": SICKLE_ICONS[n], "text": better, "count": "put away", "dim": true})
			does.append(func() -> void: Hud.toast(better, 1600))
		var apron: String = Defs.GEAR[gear["apron"]]["name"] if gear["apron"] else "none"
		var charms: String = ", ".join(gear["charms"].map(func(c: String) -> String: return Defs.GEAR[c]["name"])) if gear["charms"] else "none"
		at = await Hud.shelf("Gear  ·  Apron: %s  ·  Charms: %s" % [apron, charms], tiles, mini(at, tiles.size() - 1), "choose")
		if at < 0:
			return
		if tiles.size() == 1:
			Hud.toast("Nothing else to wear yet. Ember builds gear at her workbench.", 1600)
			return
		does[at].call()

func _owned(kind: String) -> Array:
	return Defs.GEAR.keys().filter(func(id: String) -> bool: return Defs.GEAR[id]["kind"] == kind and G.have(id) > 0)

func _gear_tile(id: String, choose_it: String, count: String) -> Dictionary:
	var words: String = Defs.GEAR[id]["text"]
	return {"name": Defs.GEAR[id]["name"], "icon": Defs.GEAR[id]["icon"], "text": "%s.\n%s" % [words.left(1).to_upper() + words.substr(1), choose_it], "count": count}

func _change_charm(id: String) -> void:
	var on: Array = G.s["gear"]["charms"]
	if id in on:
		on.erase(id)
	elif on.size() < 2:
		on.append(id)
		Sfx.play("equip")
	else:
		Hud.toast("Two charms at most. Take one off first.", 1400)

# ---- the manual, the lessons, the books ----
## Everything that carries, lifts, holds or stops water, as a shelf of pictures; choosing one opens its page of use cases.
func manual_page() -> void:
	var at := 0
	while true:
		var known := func(m: Dictionary) -> bool: return not m.get("gate") or bool(G.flag(m["gate"]))
		var tiles: Array = Defs.MANUAL.map(func(m: Dictionary) -> Dictionary:
			return {"name": m["name"], "icon": m["icon"], "text": m["lines"][0]} if known.call(m) else {"name": "???", "icon": m["icon"], "text": "Ember has not built this yet.", "dim": true})
		var i: int = await Hud.shelf("Irrigation manual  ·  canals, pipes, pumps and fittings", tiles, at, "read")
		if i < 0:
			return
		at = i
		var m: Dictionary = Defs.MANUAL[i]
		if not known.call(m):
			Sfx.play("ui-error")
			continue
		var uses: Array = m["lines"].slice(1).map(func(l: String) -> String: return "•  " + Lang.t(l))
		await Hud.choose("\n\n\n\n%s\n\n%s\n\n%s" % [Lang.t(m["name"]), Lang.t(m["lines"][0]), "\n".join(uses)], ["Back"], [[999, m["icon"]]])

const TOPICS := [["move", "Getting about"], ["farm", "The field"], ["water", "Water"], ["food", "Food"], ["fight", "Fighting"], ["friends", "The neighbours"]]

## Six short pages on how the game is played. Each has a wordless picture; the words sit over it.
func teach_page() -> void:
	var at := 0
	while true:
		var hers: Dictionary = Story.one("shell.how-to-play")
		at = await Hud.choose("How to play" + ("\n\"%s\"" % hers["text"] if not hers.is_empty() else ""), ["Back"] + TOPICS.map(func(t: Array) -> String: return "     " + Lang.t(t[1])), [], at)
		if at == 0:
			return
		var pic := "bg-story-page-how-to-play-%d" % at
		var shown: bool = not Hud.painting() and Tex.exists(pic)
		if shown:
			await Hud.backdrop(pic, 200)
		var rules: Array = Story.rows("teach." + TOPICS[at - 1][0]).map(func(e: Dictionary) -> String: return str(e["text"]).replace(". ", ".\n"))
		await Hud.choose("%s\n\n%s" % [Lang.t(TOPICS[at - 1][1]), "\n".join(rules)], ["Back"])
		if shown:
			await Hud.backdrop("", 200)

const KINDS := [["creature", "Creatures"], ["crop", "Crops"], ["pump", "Pumps"], ["place", "Places"]]

## Lumi's notes on creatures, crops, pumps and places, with Arabella's remark under each.
func things_page() -> void:
	while true:
		var k: int = await Hud.choose("The book of things  ·  in Lumi's hand, with remarks", ["Back"] + KINDS.map(func(x: Array) -> String: return "     " + Lang.t(x[1])))
		if k == 0:
			return
		var kind: String = KINDS[k - 1][0]
		var ids: Array = Story.ids_under("book.%s." % kind)
		var at := 0
		while true:
			at = await Hud.choose(KINDS[k - 1][1], ["Back"] + ids.map(func(id: String) -> String: return "     " + _nice(id)), [], at)
			if at == 0:
				break
			var notes := Story.lines_now("book.%s.%s" % [kind, ids[at - 1]])
			var page: Array = [_nice(ids[at - 1]), notes[0]["text"]]
			if notes.size() > 1:
				page.append("\"%s\"\n\n(scrawled beneath, in a different hand)" % notes[1]["text"])
			await Hud.read("book", page)

func _nice(id: String) -> String:
	return " ".join(Array(id.split("-")).map(func(w: String) -> String: return w.left(1).to_upper() + w.substr(1)))

## Lumi's eight journals.
func bookshelf_page() -> void:
	while true:
		var titles: Array = Story.BOOKS.map(func(b: Dictionary) -> String: return "     " + str(b["title"]))
		var covers: Array = range(Story.BOOKS.size()).map(func(n: int) -> Array: return [-1 - n, "st-book-covers-" + str(Story.BOOKS[n]["id"])])
		var b: int = await Hud.choose("Bookshelf  ·  Lumi's field notes, bound", ["Back"] + titles, covers)
		if b == 0:
			return
		await Story.read(Story.BOOKS[b - 1]["id"])

## The picture that goes with each word of the glossary, in the order of the list: a neighbour ("who:"), a villager ("vil:"), a story
## painting ("bg:"), a ripe crop ("crop:") or a picture's own name. The writer may add words at the end: those stand without one.
const WORD_ART := ["who:arabella", "who:pip", "who:ember", "who:lumi", "who:bramble", "vil:barnaby", "vil:saffron", "vil:nerine", "vil:vesper", "vil:rivet", "vil:maris", "vil:chime", "bg:two-arabellas", "bg:card-exile", "vil:sprocket",
	"bg:card-farm", "bg:the-groove", "bg:potting-bench", "bg:ember-02-workbench", "bg:telescope-dome", "bg:snow-orchard", "bg:market-row", "bg:guild-hall", "bg:root-cavern", "bg:drowned-shrine", "bg:ice-cave", "bg:sealed-hall",
	"bg:bloom-roll", "st-ui-icons-coin", "crop:golden-glow-turnip", "crop:arabellas-scowl", "crop:frostbloom", "crop:firepepper",
	"st-food-honey-tart", "st-food-spiced-stew", "st-food-star-corn-soup", "st-food-frosted-tea", "st-event-props-moon-pump", "st-farm-objects-brazier",
	"st-enemies-3-elite-sprout-slime-idle", "bg:lumi-05-dim-lantern", "st-bosses-blightcap-idle", "st-bosses-unfinished-99-idle", "st-bosses-hollow-wick-idle"]

func _word_art(n: int) -> String:
	if n >= WORD_ART.size():
		return ""
	var code: String = WORD_ART[n]
	var name_ := code.get_slice(":", 1)
	match code.get_slice(":", 0):
		"who": return "st-cutscene-%s-calm" % name_
		"vil": return "st-cutscene-villagers-cutscene-%s-calm" % name_
		"bg": return "bg-story-" + name_
		"crop": return Defs.CROP_LOOK[name_]["ripe"]["tex"]
	return code

func glossary_page() -> void:
	var split := RegEx.create_from_string("(?s)^(.{1,40}?)\\s*[—–:：]\\s*(.+)$")
	var entries: Array = []
	for e in Story.rows("glossary"):
		var m := split.search(e["text"])
		entries.append({"head": m.get_string(1) if m else "", "text": m.get_string(2) if m else e["text"], "art": _word_art(entries.size())})
	await Hud.word_book(entries)
