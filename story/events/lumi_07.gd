extends StoryEvent
## Lumi 7, "The Telescope". Starts by talking to Lumi in autumn with a full friendship meter.
##
## The player: fetches a lens from Ember and ring gears from Chime (Copperfall, or by day in the Moss & Key yard), lines up the rings
## (small game: rings) and joins seven stars into a constellation of her own.
## Reward: tomorrow's weather in the menu, and the eyepiece in Lumi's yard.
## Scenes: lumi_07.start, remind.lumi_07, lumi_07.ember, lumi_07.chime or lumi_07.chime-visit, lumi_07.indoors, lumi_07.who, lumi_07.stars
## Flags: lumi_07_started, lumi_07_lens, lumi_07_gears, constellation and constellation_n (the stars, packed), then lumi_07 and telescope

func run():
	if not flag("lumi_07_started"):
		mood("event-warm")
		await scene("lumi_07.start")
		set_flag("lumi_07_started")
		await go_to("lumi", "in")   # the scene is set in her dome: wherever it was asked, they are there when it ends
		goal(text("lumi_07.goal_parts"))
		return
	if not flag("lumi_07_lens") or not flag("lumi_07_gears"):
		await scene("remind.lumi_07")
		toast(text("lumi_07.note_parts", {"lens": text("lumi_07.lens_got" if flag("lumi_07_lens") else "lumi_07.lens_ask"), "gears": text("lumi_07.gears_got" if flag("lumi_07_gears") else "lumi_07.gears_ask")}), 2600)
		return

	# The fitting and the first look are in the dome too.
	await scene("lumi_07.indoors")
	await go_to("lumi", "in")
	if not await play_until_won("lumi_07", Games.rings):
		return
	mood("event-tender")
	await painting("bg-story-night-sky")
	await scene("lumi_07.who")

	# Seven stars, any seven. Walking away from the eyepiece only means she is asked again.
	var stars: Array = []
	while stars.is_empty():
		stars = await Games.constellation()
	var packed := 0
	for star in stars:
		packed = packed * 12 + int(star)
	set_flag("constellation", packed)
	set_flag("constellation_n", stars.size())
	await scene("lumi_07.stars")
	await painting("")

	complete("lumi_07")
	set_flag("telescope")
	await tell("lumi_07.done")
	goal("")

## Talking to Ember or Chime while the telescope waits. True if that is what the talk was about.
func ask_for_part(who: String, place: String) -> bool:
	if not going("lumi_07"):
		return false
	if who == "ember" and not flag("lumi_07_lens"):
		await scene("lumi_07.ember")
		set_flag("lumi_07_lens")
		sound("jingle-get")
		toast(text("lumi_07.note_lens"), 1800)
		return true
	if who == "chime" and not flag("lumi_07_gears"):
		await scene("lumi_07.chime-visit" if place == "shop" else "lumi_07.chime")
		set_flag("lumi_07_gears")
		sound("jingle-get")
		toast(text("lumi_07.note_gears"), 1800)
		return true
	return false

## The stars Arabella joined, in order, or [] before that.
func my_stars() -> Array:
	var packed := num("constellation")
	if packed == 0:
		return []
	var n := num("constellation_n")
	var out: Array = []
	for i in (n if n else 5):   # a sky drawn in an old save has five
		out.push_front(packed % 12)
		packed /= 12
	return out

## Look through the eyepiece. False when there is nothing named up there yet.
func stargaze() -> bool:
	if my_stars().is_empty():
		return false
	await Games.stargaze(my_stars())
	return true

## The eyepiece, just above the telescope in Lumi's yard, wherever that stands.
func marks(place: String, layer: String) -> Array:
	if place != "lumi" or layer != "out" or not flag("telescope"):
		return []
	var eyepiece := {"x": 2, "y": 4, "tex": "st-minigame-eyepiece", "size": 110, "label": "Look through the eyepiece", "run": stargaze}
	var yard: Array = Defs.PLACES["lumi"]["out"]["props"]
	for y in yard.size():
		var x: int = yard[y].find("telescope")
		if x >= 0:
			eyepiece["x"] = x
			eyepiece["y"] = y - 1
			eyepiece["wide"] = true
	return [eyepiece]
