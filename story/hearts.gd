extends Node
## The friendship events: the list of them, which one is waiting, and starting one. (Game/src/story/hearts.ts)
##
## Every event is a file of its own in story/events/<id>.gd (pip_04.gd, all_03.gd ...) that extends StoryEvent and has `func run() -> void:`.
## They are found by themselves: drop a new file into the folder and it is in EVENTS under its file name.
##   await Hearts.play("pip_04")      run one now, whatever the day and the heart count (for testing, or from a trigger of your own)
##   Hearts.waiting("pip")            the id of the event Pip would start or carry on if spoken to now, or ""
##   Hearts.event("pip_07")           the event itself, to call one of the other functions in its file: Hearts.event("pip_07").sow_step()

const FOLDER := "res://story/events/"

## id -> what to call to start it.
var EVENTS: Dictionary = {}
## id -> the StoryEvent made from its file. Kept alive here; an event must keep what it needs to remember in flags, not in itself.
var _files: Dictionary = {}

## Above zero while an event is running.
var _in_event := 0
## Some events hand the field back to her for a while (the fireflies, the three waves), on this place.
var _lent := false
var _her_field: Node

func _ready() -> void:
	# list_directory also works in an exported game, where the .gd files are packed under other names
	for f in ResourceLoader.list_directory(FOLDER):
		if f.ends_with(".gd"):
			_add(f.get_basename())

func _add(id: String) -> void:
	var script: GDScript = load(FOLDER + id + ".gd")
	if script == null or not script.can_instantiate():
		push_error("This event file does not work and is left out: " + FOLDER + id + ".gd")
		return
	var ev: Variant = script.new()
	if not (ev is StoryEvent) or not ev.has_method("run"):
		push_error("An event file must begin with `extends StoryEvent` and have `func run() -> void:`: " + FOLDER + id + ".gd")
		return
	_files[id] = ev
	EVENTS[id] = ev.run

## The event made from story/events/<id>.gd (always the same one), or null. For the functions in its file that are not run().
func event(id: String) -> Variant:
	return _files.get(id)

## The same, safe when there is no such event (its file was taken away, or does not work): then the answer is `otherwise`.
func part(id: String, what: String, args: Array = [], otherwise: Variant = null) -> Variant:
	if not _files.has(id):
		return otherwise
	return await Callable(_files[id], what).callv(args)

## Add events that do not have a file in the folder: { id: Callable }.
func register(more: Dictionary) -> void:
	EVENTS.merge(more, true)

## Run one event by id, whatever the day, the season and the heart count.
func play(id: String) -> Variant:
	if not EVENTS.has(id):
		push_error("There is no event called " + id)
		return null
	# One event at a time. A fade does not lock by itself, and a second press during one used to start the event twice and
	# leave the controls locked. Not a lock: while an event has handed her the field, a word with the fairy is still answered.
	if _in_event and _lent and Stage.place != _her_field:
		# She walked off in the middle of the fireflies: that event will never go on, so it no longer counts.
		_in_event = 0
		_lent = false
	if _in_event and not _lent:
		return null
	_in_event += 1
	var got: Variant = await EVENTS[id].call()
	_in_event = maxi(0, _in_event - 1)
	return got

## Hand the field back to Arabella for part of an event: await Hearts.her_field(Stage.fireflies)
func her_field(doing: Callable) -> void:
	_lent = true
	_her_field = Stage.place
	await doing.call()
	_lent = false

## The id of the event this fairy would start or carry on if spoken to now, or "".
func waiting(id: String) -> String:
	# The first three of each are begun by Tale.talk_pip and the like, before she can walk along: they are not "waiting".
	if G.s["hearts"][id] < 3:
		return ""
	var next := "%s_%02d" % [id, int(G.s["hearts"][id]) + 1]
	if not EVENTS.has(next):
		return ""
	# She has said today that she is getting ready for the Fair: after that she can chat and walk along as usual.
	if next == "pip_04" and G.flag("pip_04_pepped") and int(G.s["seen"].get("pip_fair_soon", 0)) == int(G.s["day"]):
		return ""
	return next if G.flag(next + "_started") or G.event_ready(id) else ""

## Talk to a fairy who has an event waiting. False when there is none, so ordinary talk can go ahead.
func heart_talk(id: String) -> bool:
	var next := waiting(id)
	if next == "":
		return false
	await play(next)
	return true

## After a reminder: if something she asked for cannot be grown outdoors today and Arabella has not got it, she says where it
## will grow. need: [["heart-beet", 2], ...]. The words are hint.grow.<fairy>.<glass|noglass|hollow>.
func grow_hint(f: String, need: Array) -> void:
	for n in need:
		var id: String = n[0]
		if not Defs.CROPS.has(id) or G.have(id) >= int(n[1]) or G.season() in str(Defs.CROPS[id]["seasons"]):
			continue
		var where := "hollow" if id == "frostbloom" else ("glass" if G.flag("cold_frame") else "noglass")
		var l := Story.one("hint.grow.%s.%s" % [f, where])
		if not l.is_empty():
			l["text"] = str(l["text"]).replace("{crop}", Lang.t(Defs.CROPS[id]["name"]))
			await Hud.say([l])
		return

## What a sale is multiplied by today: Bramble's lesson in haggling, and Fair day.
func sale_bonus() -> float:
	var edge := 1.15 if G.flag("haggler") else (1.05 if G.flag("haggler_half") else 1.0)
	return edge * (1.5 if int(G.s["seen"].get("fair", 0)) == int(G.s["day"]) else 1.0)

# ---- What the places call while an event is under way. The words and the rules are in the event files. ----

# pip_04: the Harvest Fair
## "" (nothing on), "early", "today" or "missed".
func pip_fair_state() -> String:
	return _files["pip_04"].fair_state() if _files.has("pip_04") else ""
func pip_fair() -> bool:
	return await part("pip_04", "at_the_fair", [], false)
func pip_fair_talk() -> bool:
	return await part("pip_04", "fair_talk", [], false)

# pip_05: the Blight Heart, below the Rootway
func roots_descent() -> void:
	await part("pip_05", "descent")
func blight_start() -> void:
	await part("pip_05", "guardian_wakes")
func blight_half() -> void:
	await part("pip_05", "half_way")
## "leave" when it is over and she is taken home; "" when this was not the event's fight.
func blight_down() -> String:
	return await part("pip_05", "guardian_falls", [], "")

# ember_04: her greenhouse. ember_05: Boiler Night
func ember_greenhouse() -> void:
	await part("ember_04", "greenhouse")
func boiler() -> void:
	await part("ember_05", "boiler")

# lumi_05: the three waves, then the watch posts
func wave_word(next: int) -> void:
	await part("lumi_05", "wave_word", [next])
func posts_seen() -> void:
	await part("lumi_05", "posts_seen")
func post_lit(n: int) -> void:
	await part("lumi_05", "post_lit", [n])

# bramble_05: the whiteout
func whiteout_lost() -> void:
	await part("bramble_05", "lost")
func whiteout_arrive() -> void:
	await part("bramble_05", "bramble_comes")
## "leave": she is taken home from here.
func whiteout_cave() -> String:
	return await part("bramble_05", "cave", [], "leave")

# all_03: the First Harvest Fair
func fair() -> void:
	await part("all_03", "run")
