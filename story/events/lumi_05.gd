extends StoryEvent
## lumi_05: The Night the Lantern Dimmed  (Lumi, heart 5)
## Starts: talking to Lumi in Autumn in the field after dark, once her meter is full.
## The player: keeps three waves off Lumi's lantern, then lights the four dark watch posts in the Observatory yard.
## Scenes (story/text/<language>/lumi_05.json): .dome (once, on the painting), .start, .wave2 and .wave3 (between the waves),
## .after, .hollow (walking into the yard), .forgot (the last post), .reward; .not_here when she is asked anywhere but in the
## field; remind.lumi_05 while posts are dark.
## Flags: lumi_05_running during the waves; lumi_05_posts while the posts are dark, lumi_05_arrived; at the end lumi_05 and
## watch_posts (after dark the valley roads take a quarter of the time).

var _field: Node    # the farm the waves come onto

func run() -> void:
	if flag("lumi_05_posts"):
		await scene("remind.lumi_05")
		goal(text("lumi_05.goal_road"))
		return
	# Only while they really are coming: if Arabella walked off the farm half way, it begins again.
	if flag("lumi_05_running") and is_instance_valid(_field) and _field == Stage.place:
		return
	if not Stage.can("waves"):
		await turn("lumi_05.not_here")    # turn: the painting is kept for the event itself
		return
	mood("event-tense")
	await _look_at_the_dome()
	await scene("lumi_05.start")
	set_flag("lumi_05_running")
	if G.s["party"] == "lumi":
		G.s["party"] = ""
	goal(text("lumi_05.goal_waves"))
	_field = Stage.place
	await Hearts.her_field(Stage.waves)    # goes on when the last creature falls
	set_flag("lumi_05_running", 0)
	await scene("lumi_05.after")
	set_flag("lumi_05_posts")
	goal(text("lumi_05.goal_posts", {"n": 0}))
	await go_to("lumi")

## The painting is the Observatory's dome, so it is shown as what it is: a look away at the great lantern going low,
## before the talk in the field. Once.
func _look_at_the_dome() -> void:
	if flag("still_lumi_05"):
		return
	set_flag("still_lumi_05")
	await painting("bg-story-lumi-05-dim-lantern", 500)
	await scene("lumi_05.dome")
	await painting("")

## Between the waves, with the field clear: what Lumi sees coming. next: 2 or 3.
func wave_word(next: int) -> void:
	await scene("lumi_05.wave%d" % next)

## Walking into the Observatory yard with the posts dark, once.
func posts_seen() -> void:
	if not flag("lumi_05_posts") or flag("lumi_05_arrived"):
		return
	set_flag("lumi_05_arrived")
	mood("event-tense")
	await scene("lumi_05.hollow")
	goal(text("lumi_05.goal_posts", {"n": 0}))

## Called by the Observatory yard each time a post is lit; n: how many burn now.
func post_lit(n: int) -> void:
	sound("lantern-light")
	goal(text("lumi_05.goal_posts", {"n": n}))
	if n < 4:
		return
	mood("event-sad")
	await scene("lumi_05.forgot")
	complete("lumi_05")
	set_flag("lumi_05_posts", 0)
	set_flag("watch_posts")
	await scene("lumi_05.reward")
	goal("")
	# "Walk home with me": and they do.
	if Stage.is_active("Place"):
		hold()
		await Stage.home()
		release()
