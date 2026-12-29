extends StoryEvent
## The credits: the people, the tools, and how the pictures and the sound were made. `short` (the Thorn ending) shows only the first two pages.
## All of it is in story/text/<language>/credits.json: credits.page.<picture> are the lines over a painting, with {headings} filled in from
## credits.roles and their plain meaning from credits.plain.<tag>; credits.vignette has a small caption for each painting; credits.road is
## what comes and goes over the long road at the end, credits.thanks the last words.

## The paintings, in order. A page without a text of its own shows only its caption.
const PAGES := ["key-art-wide", "turnip-cart", "pip-and-scarecrow", "ember-asleep-at-bench", "lumi-reading-to-fireflies", "bramble-with-wolf-pup",
	"barnaby-counting", "saffron-and-bees", "nerine-on-her-round", "vesper-brewing", "chime-and-sprocket", "five-bowls", "the-sill"]

func run(short := false):
	var headings := _headings()
	if not short:
		mood("credits")
	for picture: String in PAGES.slice(0, 2) if short else PAGES:
		var words: Array = []
		if Story.has("credits.page." + picture):
			words = texts("credits.page." + picture, headings)
		if not short:
			words.append_array(_caption(picture))
		await painting("bg-story-" + picture, 700)
		if not words.is_empty():
			await lines(words.map(func(t: String) -> Dictionary: return line("", t)))
	if short:
		return
	await Hud.roll("bg-story-credits-roll-bg", 30000, texts("credits.road"))
	await scene("credits.thanks")

## Every heading by its tag, in the game's voice with the plain meaning after it in brackets: "Drafted the Sentence (design and direction)".
func _headings() -> Dictionary:
	var out := {}
	for e: Dictionary in Story.rows("credits.roles"):
		out[str(e["tag"]).replace("-", "_")] = "%s (%s)" % [e["text"], text("credits.plain." + e["tag"])]
	return out

## The small caption of a painting, if it has one.
func _caption(picture: String) -> Array:
	for e: Dictionary in Story.rows("credits.vignette"):
		if e.get("tag", "") == picture:
			return [e["text"]]
	return []
