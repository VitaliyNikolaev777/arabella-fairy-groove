extends StoryEvent
## bramble_05: Whiteout  (Bramble, heart 5)
## Starts: talking to Bramble in Winter, once her meter is full.
## The player: chases the wolves into the snowfield alone. With two of them left Bramble walks out of the white; then the ice cave.
## Scenes (story/text/<language>/bramble_05.json): .start, .lost (entering the snowfield), .arrive, .cave (on the painting), .reward;
## remind.bramble_05 when it is not Winter.
## Flags: bramble_05_started; bramble_05_mid once she is there (the cold lets go); at the end bramble_05 and wolf_cloak.

func run() -> void:
	if G.season() != "Winter":
		await scene("remind.bramble_05")
		return
	mood("event-tense")
	await scene("bramble_05.start")
	set_flag("bramble_05_started")
	G.s["party"] = ""    # she goes alone
	set_flag("bramble_05_mid", 0)
	# The snowfield as if never seen: a night that was lost there can be tried again.
	set_flag("seen_snowfield", 0)
	set_flag("done_snowfield", 0)
	await fade(true, 500)
	await Stage.to_dungeon("snowfield")

## Entering the snowfield.
func lost() -> void:
	await scene("bramble_05.lost")

## Two wolves left: Bramble comes without having been asked.
func bramble_comes() -> void:
	await scene("bramble_05.arrive")
	set_flag("bramble_05_mid")
	toast(text("bramble_05.note_beside"), 2200)

## The last wolf is gone. "leave": she is taken home from here.
func cave() -> String:
	mood("event-warm")
	# No small seated figures: the painting has its own brazier. The large speaking figures do the scene.
	await painting("bg-story-ice-cave", 600)
	await scene("bramble_05.cave")
	await painting("")
	complete("bramble_05")
	set_flag("wolf_cloak")
	set_flag("bramble_05_mid", 0)
	await scene("bramble_05.reward")
	goal("")
	return "leave"
