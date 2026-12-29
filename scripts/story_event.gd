class_name StoryEvent
extends RefCounted
## One friendship event, in a file of its own: story/events/<id>.gd with `func run()`.
## These short names are all a scene usually needs, so that an event reads like stage directions:
##
##   extends StoryEvent
##   func run() -> void:
##       await scene("pip_04.start")                       # a written scene from story/text/<language>/pip_04.json
##       var pick := await choose("Pip", ["Not now", "Yes"])   # the row picked; backing out counts as the first row
##       if pick == 0: return
##       await painting("bg-story-porch")                  # a painting behind the words; painting("") takes it away
##       goal(text("pip_04.goal_tomorrow"))                # every word she reads is in the text files, never here
##       give("honey", 2)
##       complete("pip_04")

func scene(id: String, fallback: Array = []) -> Array:
	return await Story.scene(id, fallback)
## A written scene with values filled in for its {names}: await tell("pip_04.fair_in", { "left": 3 })
func tell(id: String, fill: Dictionary = {}) -> Array:
	return await Story.tell(id, fill)
## One written text (a goal, a note, a list's title), and all the texts of a list (the answers to a question).
func text(id: String, fill: Dictionary = {}) -> String:
	return Story.text(id, fill)
func texts(id: String, fill: Dictionary = {}) -> Array:
	return Story.texts(id, fill)
func turn(id: String) -> bool:
	return await Story.turn(id)
## One line. `who` "" is the narrator. Faces: neutral joy blush pout anger smug surprise worry sadness sleepy.
func say(who: String, text: String, face := "neutral") -> void:
	await Hud.say([{"who": who, "text": text, "face": face}])
func narrate(text: String) -> void:
	await Hud.say([{"who": "", "text": text}])
func lines(rows: Array) -> void:
	await Hud.say(rows)
func line(who: String, text: String, face := "neutral") -> Dictionary:
	return {"who": who, "text": text, "face": face}
func choose(title: String, options: Array) -> int:
	return await Hud.choose(title, options)
func painting(key: String, ms := 450, cast: Array = []) -> void:
	await Hud.backdrop(key, ms, cast)
## A fade that holds the game still while it runs, so nothing can be pressed half way through a scene.
func fade(dark: bool, ms := 500) -> void:
	G.locked += 1
	await Hud.fade(dark, ms / 1000.0)
	G.locked -= 1
func wait(seconds: float) -> void:
	await Hud.get_tree().create_timer(seconds).timeout
func toast(text: String, ms := 2200) -> void:
	Hud.toast(text, ms)
## A quest Arabella decides on by herself ("pre-accepted"): on waking, `days` or more after the event `after`, she thinks it over in the
## scene <id>.plan. From then the menu names it, and the neighbour does not say what season she is waiting for (Tale.planned).
## Called from an event's own plan(). True if she has just decided.
func decide(id: String, after: String, days := 1) -> bool:
	if not flag(after) or flag(id) or flag(id + "_planned") or flag(id + "_started") or int(G.s["day"]) < num(after + "_day") + days:
		return false
	await turn(id + ".plan")
	set_flag(id + "_planned")
	return true
func goal(text: String) -> void:
	Hud.objective = text
func mood(id: String) -> void:
	Sfx.mood(id)
func sound(id: String, volume := 1.0) -> void:
	Sfx.play(id, volume)
func flag(k: String) -> Variant:
	return G.flag(k)
func set_flag(k: String, v: Variant = 1) -> void:
	G.set_flag(k, v)
func have(id: String) -> int:
	return G.have(id)
func give(id: String, n := 1) -> void:
	G.give(id, n)
func dew(n: int) -> void:
	G.s["dew"] += n
func recipe(id: String) -> void:
	if not id in G.s["recipes"]:
		G.s["recipes"].append(id)
func once_per_day(what: String) -> bool:
	return G.once_per_day(what)
func complete(id: String) -> void:
	G.complete_event(id)

## A flag that counts something.
func num(k: String) -> int:
	return int(G.flag(k))
## Has this event been begun and not finished?
func going(id: String) -> bool:
	return bool(G.flag(id + "_started")) and not G.flag(id)
## Nothing can be pressed from hold() until release(). Always in pairs, on every way out of the function.
func hold() -> void:
	G.locked += 1
func release() -> void:
	G.locked -= 1
## The clock moves on to this hour (18.5 is half past six), never back.
func clock_to(hour: float) -> void:
	G.s["minutes"] = maxf(G.s["minutes"], hour * 60.0)
## They walk to a neighbour's yard ("out") or indoors at her house ("in"). Nothing happens if she is there already, or underground.
func go_to(place: String, layer := "out") -> void:
	if not (Stage.is_active("Farm") or Stage.is_active("Place")):
		return
	if Stage.place_id() == place and Stage.layer() == layer:
		return
	hold()
	if layer == "in":
		await Stage.to_room(place)
	else:
		await Stage.to_place(place)
	release()
## What the fairy says about how a small game went (story/text/<language>/game.json).
func verdict(id: String, won: bool) -> void:
	var l: Dictionary = Story.one("game." + id, "win" if won else "fail")
	if not l.is_empty():
		await Hud.say([l])
## A small game, again and again until it is won (true) or the player would rather come back later (false).
func play_until_won(id: String, game: Callable) -> bool:
	while true:
		Sfx.mood("minigame")
		var won: bool = await game.call()
		await verdict(id, won)
		if won:
			return true
		if await Hud.choose("Arabella", ["Again. Obviously.", "Later."]) == 1:
			return false
	return false

# An event file adds `func run() -> void:`. It is left out here on purpose: a base version would forbid any other return type.
