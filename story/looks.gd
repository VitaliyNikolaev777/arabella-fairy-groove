extends StoryEvent
## What Arabella makes of the furniture, and the books on the shelves. Called through Tale.
## The words: examine.json (one or more lines for each tag), _books.json.

## Things whose lines stand under another tag than their own name.
const TAGS := {"mirror": "reflection", "windmill-pump": "windmill"}

## The remark on a piece of furniture. False when there is none.
func look_at(kind: String) -> bool:
	if kind == "bookcase" and await bookcase():
		return true
	var said := Story.one("examine", TAGS.get(kind, kind))
	if said.is_empty():
		return false
	await lines([said])
	return true

## Lumi's field notes and the rest turn up on the shelves as Arabella gets to know what they are about. Not listed: there from the start.
func _on_shelf(book: String) -> bool:
	var hearts: Dictionary = G.s["hearts"]
	match book:
		"not-weeds": return bool(flag("pip_03"))
		"one-recipe": return hearts["pip"] >= 5
		"failed-inventions": return bool(flag("ember_03"))
		"sprocket-manual": return bool(flag("sprocket"))
		"wardens-log": return bool(flag("bramble_03"))
		"frost-guide": return hearts["bramble"] >= 5
		"valley-ledger": return hearts["lumi"] >= 5
		"demon-and-turnip": return bool(flag("ending_good")) or hearts.values().all(func(n: int) -> bool: return n >= 8)
		"bloom-roll": return bool(flag("lumi_01"))
		"lanterns": return bool(flag("lumi_03"))
		"rootway": return bool(flag("pip_02"))
		"grotto": return bool(flag("ember_03"))
		"frost": return bool(flag("bramble_03"))
		"copperfall": return bool(flag("copperfall_toll") or flag("ember_09"))
	return true

func bookcase() -> bool:
	var books := Story.BOOKS.filter(func(b: Dictionary) -> bool: return _on_shelf(b["id"]))
	if books.is_empty():
		return false
	var options := books.map(func(b: Dictionary) -> String: return ("" if flag("read_" + b["id"]) else Lang.t("New: ")) + Lang.t(b["title"]))
	var pick := await choose("Bookcase", options + ["Leave it"])
	if pick < books.size():
		await Story.read(books[pick]["id"])
	return true
