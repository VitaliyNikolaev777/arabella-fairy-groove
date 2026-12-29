extends StoryEvent
## Bramble 9, "What the Demon Did". Starts with Arabella's own decision: on waking, a week after Bramble 8 (.plan). Bramble would never
## ask, and from that morning she is down at the gate. (Talking to Bramble after a week starts it too, should that morning be missed.)
##
## The player: breaks off a Frost Crystal at the crystal shrine, gets a Brass Ingot from Ember, goes down the warden's stair and talks to
## Bramble in the gate hall. Arabella gives a chip of her own horn, then holds the hall for two minutes against shadow imps while Bramble
## casts. Reward: Bramble walks with her again; her portrait carries the notch from now on.
## Scenes: bramble_09.plan (that morning), bramble_09.wait (too early), remind.bramble_09, bramble_09.brass (Ember), bramble_09.crystal (line), bramble_09.start,
##         bramble_09.seal (told in comic panels), bramble_09.hold (barks), bramble_09.after
## Flags: bramble_09_planned, bramble_09_started, horn_notch, then bramble_09

const SEAL := [["frost-crystal", 1, "bramble_09.from_shrine"], ["brass-ingot", 1, "bramble_09.ask_ember"]]
const WEEK := 7
## Seconds the casting takes.
const HOLD_TIME := 120.0

## The casting while it runs. It waits when she leaves the hall. Not saved.
var is_casting := false
var _t := 0.0
var _next_imp := 0.0
var _quarters := 0

func seal_line() -> String:
	return ",  ".join(SEAL.map(func(p: Array) -> String: return text("bramble_09.part", {"have": mini(p[1], have(p[0])), "need": p[1], "item": Lang.t(Defs.item(p[0])["name"]).to_lower(), "from": text(p[2])})))

func what_next() -> String:
	return text("bramble_09.goal_parts", {"parts": seal_line()})

## A week has gone by and nobody has come to anybody's door.
func plan() -> bool:
	if not await decide("bramble_09", "bramble_08", WEEK):
		return false
	set_flag("bramble_09_started")
	goal(what_next())
	return true

func run():
	var since := int(G.s["day"]) - num("bramble_08_day")
	if not flag("bramble_09_started") and since < WEEK:
		await scene("bramble_09.wait")
		toast(text("bramble_09.note_days", {"n": WEEK - since, "s": "" if WEEK - since == 1 else "s"}), 1800)
		return
	await scene("remind.bramble_09")
	set_flag("bramble_09_started")
	goal(what_next())

## The crystal shrine at the bottom of the Frost Cavern.
func take_crystal():
	give("frost-crystal")
	sound("pickup")
	toast(Story.line_at("bramble_09.crystal", 0)["text"], 3200)
	goal(what_next())

## Ember casts the brass without asking what it is for. True if that is what the talk was about.
func ask_ember() -> bool:
	if not going("bramble_09") or have("brass-ingot") > 0:
		return false
	await scene("bramble_09.brass")
	give("brass-ingot")
	sound("jingle-get")
	goal(what_next())
	return true

## Talking to her in the gate hall: with both parts in the bag the seal is begun, and then the hall has to be held.
func gate_talk():
	if not going("bramble_09") or is_casting:
		return
	if SEAL.any(func(p: Array) -> bool: return have(p[0]) < p[1]):
		await scene("remind.bramble_09")
		toast(seal_line(), 3200)
		return
	hold()
	for p in SEAL:
		give(p[0], -p[1])
	mood("event-tense")
	await scene("bramble_09.start")
	await horn_chip()
	set_flag("horn_notch")
	is_casting = true
	_t = 0.0
	_next_imp = 1.0
	_quarters = 0
	release()

## The horn chip, told in comic panels: the stroke and the chip while the narrator says it, her notched portrait from the next
## line on, and the chip set in the ring of frost when it fuses. If the scene is rewritten to another length it is played plain.
func horn_chip():
	var told: Array = Story.rows("bramble_09.seal")
	if told.size() != 4:
		await scene("bramble_09.seal")
		return
	# each panel: [picture, x, y (parts of the screen), width, tilt, scale of the picture, no frame of its own]
	var clear: Callable = await Hud.panels([["st-fx-sickle-slash", 0.36, 0.3, 300, -4], ["st-items-2-horn-chip", 0.62, 0.34, 340, 3]])
	await Story.play(told.slice(0, 1))
	clear.call()
	set_flag("horn_notch")
	await Story.play(told.slice(1, 3))
	clear = await Hud.panels([["st-arabella-faces-2-notch-determined-notch", 0.3, 0.3, 300, -3], ["st-minigame-3-seal-ring-4", 0.56, 0.32, 360, 2], ["st-items-2-horn-chip", 0.56, 0.32, 150, 2, 1, true]], 200)
	sound("seal-set")
	await Story.play(told.slice(3))
	clear.call()

## How far the casting has come, 0 to 1, or -1 when nobody is casting. The gate hall draws Bramble's circle from it.
func casting() -> float:
	return minf(1.0, _t / HOLD_TIME) if is_casting else -1.0

## Every running frame in the gate hall: imps come, first one at a time and after a minute in pairs. Returns the line at the top of the screen.
func hold_tick(dt: float) -> String:
	if not is_casting:
		if going("bramble_09"):
			return text("bramble_09.goal_alone")
		if flag("bramble_09"):
			return text("bramble_09.goal_sealed")
		return text("bramble_09.goal_voices")
	_t += dt
	_next_imp -= dt
	if _next_imp <= 0:
		_next_imp = maxf(2.2, 5.0 - _t / 40.0)
		_hall("spawn", ["shadow-imp", 2 if _t > 60 else 1])
	# at each quarter one of them calls something out
	var quarter := int(_t / (HOLD_TIME / 4.0))
	if quarter > _quarters and quarter < 4:
		_quarters = quarter
		_hall("hold-bark", quarter - 1)
	if _t >= HOLD_TIME:
		is_casting = false
		sealed()   # not awaited: this runs inside a frame
	return text("bramble_09.goal_hold", {"seconds": maxi(0, ceili(HOLD_TIME - _t))})

## Tell the room something (spawn, hold-bark, clear-all).
func _hall(what: String, about: Variant = null):
	if Stage.is_active("Dungeon"):
		Stage.place.event(what, about)

## The two minutes are over.
func sealed():
	_hall("clear-all")
	hold()
	sound("freeze")
	mood("event-tender")
	await painting("bg-story-gate-hall-vigil")
	await scene("bramble_09.after")
	await painting("")
	complete("bramble_09")
	await tell("bramble_09.done")
	goal("")
	release()

## For tests: jump the casting forward to this second.
func skip_to(seconds: float):
	_t = maxf(_t, seconds)
