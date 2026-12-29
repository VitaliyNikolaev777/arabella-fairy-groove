extends Node
## Things Arabella says to nobody when something happens: a level, a cleared zone, a pump, a late hour, a full purse; the
## first-time prompts; and the small reactions over somebody's head. (Game/src/story/barks.ts)
## The lines are the writer's (bark.arabella.*), read by position where the brief fixed an order. Hud calls watch() and teach().

const RICH := [1000, 5000, 20000, 100000]
const COMPANION_EDGE := "#d8f0ff"
const TOLD_EDGE := "#b9a6d8"

var _quiet_until := 0      # ms: no remark of her own before this
var _react_quiet := 0      # ms: no reaction before this
var _next_prompt := 0      # ms: no first-time prompt before this
var _next_general := 0     # ms: and none about anything but the thing in her hand before this
var _quest_over := false   # an event has just ended: the next calm is a long one
var _pad_lost := false     # a controller was pulled out in this session: the next one to come is it back again

func _ready() -> void:
	# Shell remarks that come from outside the game: a pad pulled out or plugged in.
	Input.joy_connection_changed.connect(_pad_changed)
	G.event_done.connect(func(_id: String) -> void: _quest_over = true)

func _pad_changed(_device: int, on: bool) -> void:
	# (One that is on when the game starts is announced by the system a moment later: that is no news.)
	if not on:
		_aside("pad-lost")
	elif _pad_lost:
		_aside("pad-found")
	_pad_lost = not on

## Called by whoever asked for a save and got false.
func save_failed() -> void:
	_aside("save-failed")

func _aside(id: String) -> void:
	Hud.toast("\"%s\"" % Story.text("shell." + id), 4200)

## The lines of a list that have words.
func _worded(id: String) -> Array:
	return Story.rows(id).filter(func(e: Variant) -> bool: return e is Dictionary and str(e.get("text", "")) != "")

func _tagged(id: String, tag: String) -> Dictionary:
	for e in Story.rows(id):
		if e is Dictionary and e.get("tag", "") == tag:
			return e
	return {}

## The place on screen when Arabella is in it (not the map or the title), or null.
func _world() -> Node:
	var p := Stage.place
	if p and is_instance_valid(p) and Stage.kind() in ["Farm", "Dungeon", "Place"] and p.get("player"):
		return p
	return null

func _later(ms: int, go: Callable) -> void:
	if ms > 0:
		await get_tree().create_timer(ms / 1000.0).timeout
	go.call()

## Float a line over her head in whichever place is on screen. `n` picks a line; without it, any.
func shout(id: String, n: Variant = null, wait := 0) -> bool:
	var all := _worded(id)
	if all.is_empty() or (n != null and (n < 0 or n >= all.size())):
		return false
	var l: Dictionary = all.pick_random() if n == null else all[n]
	_later(wait, _say_aloud.bind(str(l["text"])))
	return true

func _say_aloud(text: String) -> void:
	var at := _world()
	if at == null or G.locked > 0:
		return
	_quiet_until = Time.get_ticks_msec() + 4000
	Bark.say(at, at.player.px, at.player.py, text)

var _seen: Dictionary = {}     # the save being watched: another one is not a change
var _level := 0
var _low := false
## Called about once a second while the bars are up. At most one thing is said.
func watch() -> void:
	watch_react()
	_mind_the_calm()
	var s := G.s
	if not is_same(_seen, s):
		_seen = s
		_level = s["level"]
		_low = false
		for i in RICH.size():
			if s["dew"] >= RICH[i]:
				G.set_flag("rich_%d" % i)
		return
	if Time.get_ticks_msec() < _quiet_until or G.locked > 0:
		return
	if Perks.small_hours():
		_quiet_until = Time.get_ticks_msec() + 6000
		return
	# The fairy walking with her says something small now and then, when nothing is trying to bite them.
	if s["party"] != "" and G.harm == "" and randf() < 1.0 / 55.0 and _friend_talks():
		return
	if s["level"] > _level:
		_level = s["level"]
		if randf() < 0.35 and react("level-up", 900):
			return
		shout("bark.arabella.level", null, 900)
		return
	var is_low: bool = s["hp"] > 0 and s["hp"] <= s["maxHp"] * 0.25
	if is_low and not _low and G.once_per_day("bark_low"):
		shout("bark.arabella.low")
	_low = is_low
	for i in range(RICH.size() - 1, -1, -1):
		if s["dew"] >= RICH[i] and not G.flag("rich_%d" % i):
			for j in i + 1:
				G.set_flag("rich_%d" % j)
			shout("bark.arabella.rich", i)
			react("rich", 5000)
			return
	if not Stage.is_active("Farm"):
		return
	if s["minutes"] >= 22 * 60 and G.once_per_day("bark_night"):
		shout("bark.arabella.night")
		return
	if G.flag("lumi_07") and s["minutes"] >= 19 * 60 and s["minutes"] < 22 * 60 and G.once_per_day("bark_forecast"):
		_forecast()

func _friend_talks() -> bool:
	var at := _world()
	var who: String = G.s["party"]
	var all := _worded("walk." + who)
	if at == null or not at.get("friend") or all.is_empty():
		return false
	if at.get("enemies") and at.enemies.any(func(e: Variant) -> bool: return is_instance_valid(e) and not e.dead):
		return false
	var n := int(G.flag("walk_" + who))
	G.set_flag("walk_" + who, n + 1)
	_quiet_until = Time.get_ticks_msec() + 6000
	Bark.say(at, at.friend.x, at.friend.y - Npc.head_lift(who), all[n % all.size()]["text"], COMPANION_EDGE)
	return true

## With the telescope mended she reads tomorrow's sky at dusk: rain, clear, snow, or a hard frost. Two lines for each.
func _forecast() -> void:
	var t: int = int(G.s["day"]) + 1
	var sn: String = G.SEASONS[((t - 1) / 28) % 4]
	var wet: bool = G.day_roll(t, 2) < Day.RAIN[sn]
	var pair := (2 if wet else 3) if sn == "Winter" else (0 if wet else 1)
	var many := _worded("bark.arabella.forecast").size()
	var at := pair * 2 + randi() % 2
	if at >= many:
		at = pair * 2
	if at < many:
		Sfx.play("forecast-chime", 0.6)
		shout("bark.arabella.forecast", at)

## A ground cleared is news: Arabella says it over her head, and it stays in the frame at the top until it is dismissed.
func _zone_note(i: int) -> bool:
	var all := _worded("bark.arabella.zone")
	if i >= all.size():
		return false
	Hud.notice(all[i]["text"])
	shout("bark.arabella.zone", i)
	return true

## The farm tells which of its eight grounds are clear (in the order of the lines); she remarks on a new one.
func watch_zones(cleared: Array) -> void:
	var first: bool = not G.flag("zones_primed")
	G.set_flag("zones_primed")
	var said := false
	for i in cleared.size():
		if cleared[i] and not G.flag("zone_said_%d" % i):
			G.set_flag("zone_said_%d" % i)
			if not first and not said:
				said = _zone_note(i)
	if cleared.all(func(c: bool) -> bool: return c) and not G.flag("zone_said_all"):
		G.set_flag("zone_said_all")
		if not said and not first:
			_zone_note(8)

# ---- First-time prompts: one short instruction the first time a thing becomes possible ----
# Few, and never on top of a story: none for a while after a talk or a menu, none for a good while after a quest, and none about
# something the player has already done.
const CALM := 12000            # ms after a conversation, a letter or a menu
const CALM_QUEST := 90000      # ms after a quest
const CALM_REMARK := 15000     # ms after a quest before she says anything to nobody
const GAP := 20000             # ms between two hints
const GAP_GENERAL := 120000    # ms between two that are not about the thing in her hand
const IN_HAND := ["hoe", "sow", "water", "canal", "pipe", "pump", "sickle", "brace", "wrath", "bond", "eat", "sleep"]
## A button once pressed out in the world needs no hint.
const BY_BUTTON := {"prev": "tool", "next": "tool", "hop": "hop", "menu": "menu", "eat": "eat", "basket": "basket", "bond": "bond", "wrath": "wrath"}

func _process(_dt: float) -> void:
	if G.locked > 0 or _world() == null:
		return
	for a: String in BY_BUTTON:
		if Inp.pressed(a):
			_learnt(BY_BUTTON[a])
	if Inp.pressed("brace") and Stage.is_active("Dungeon"):
		_learnt("brace")

func _learnt(what: String) -> void:
	if not G.flag("taught_" + what):
		G.set_flag("taught_" + what)

## What the save shows she can do already.
func _learn_from_the_save() -> void:
	if Achieve.counted("harvest") > 0:
		for what in ["move", "hoe", "sow", "water"]:
			_learnt(what)
	if G.FAIRIES.any(func(f: String) -> bool: return G.s["hearts"][f] >= 1):
		_learnt("move")
		_learnt("talk")
	for k: String in G.s["flags"].keys():
		if k.begins_with("visited_"):
			_learnt("door")
			if k != "visited_manor":
				_learnt("map")
		elif k.begins_with("cooked_"):
			_learnt("cook")

## Called about once a second. While something is being told or asked the waiting starts again.
func _mind_the_calm() -> void:
	var now := Time.get_ticks_msec()
	if G.locked > 0:
		_next_prompt = maxi(_next_prompt, now + CALM)
	elif _quest_over:
		_quest_over = false
		_next_prompt = maxi(_next_prompt, now + CALM_QUEST)
		_quiet_until = maxi(_quiet_until, now + CALM_REMARK)
		_react_quiet = maxi(_react_quiet, now + CALM_REMARK)

func prompt(what: String) -> bool:
	if G.flag("taught_" + what):
		return false
	var all := _worded("prompt." + what)
	if all.is_empty():
		return false
	var text := str(all[0]["text"])
	for a: String in Inp.ACTIONS:   # "{hop}" in the line becomes the button's name
		if text.contains("{%s}" % a):
			text = text.replace("{%s}" % a, Inp.label(a))
	if not Hud.hint(text):
		return false
	_learnt(what)
	var now := Time.get_ticks_msec()
	_next_prompt = now + GAP
	_next_general = now + (GAP if what in IN_HAND else GAP_GENERAL)
	return true

## Looks at what she is holding and where she is, and teaches at most one thing.
func teach() -> void:
	var now := Time.get_ticks_msec()
	if G.locked > 0 or _quest_over or now < _next_prompt:
		return
	_learn_from_the_save()
	var s := G.s
	var basket: int = s["basket"].size()
	var tries: Array = []   # [is it the moment?, what to teach]
	if Stage.is_active("Dungeon"):
		tries = [[true, "sickle"], [true, "brace"], [s["wrath"] >= 100, "wrath"], [s["party"] != "", "bond"], [basket > 0, "eat"], [basket > 1, "basket"]]
	elif Stage.is_active("Place"):
		var known := G.FAIRIES.any(func(f: String) -> bool: return s["hearts"][f] >= 1)
		tries = [[true, "talk"], [basket > 0 and known, "gift"]]
	elif Stage.is_active("Farm"):
		var sel := G.selected()
		var day: int = s["day"]
		var hour: float = s["minutes"] / 60.0
		tries = [[day == 1, "move"], [true, "tool"], [sel == "hoe", "hoe"], [sel.begins_with("seed-"), "sow"], [sel == "can", "water"], [sel == "shovel", "canal"],
			[sel == "pipe", "pipe"], [sel.ends_with("-pump"), "pump"], [day == 1 and hour >= 19, "sleep"], [day >= 2, "menu"],
			[day >= 2 and hour > 7, "door"], [Achieve.counted("harvest") > 0, "cook"], [day >= 3, "map"], [day >= 2 and hour > 12, "hop"], [s["wrath"] >= 100, "wrath"]]
	for t in tries:
		if t[0] and (now >= _next_general or t[1] in IN_HAND) and prompt(t[1]):
			return

# ---- Reactions: one sentence of narration and a small emote over somebody's head ----
func _float_over(at: Node, x: float, y: float, l: Dictionary) -> void:
	Bark.say(at, x, y, str(l.get("text", "")), TOLD_EDGE, true)   # on a card, so it can be read against grass and stone alike
	var t := Tex.tex("st-emotes-%s" % l["emote"]) if str(l.get("emote", "")) != "" else null
	if t == null:
		return
	var b := Sprite2D.new()
	b.texture = t
	b.position = Vector2(x + 58, y - 200)
	b.z_index = 1000
	b.scale = Vector2.ONE * 30.0 / t.get_width()
	at.add_child(b)
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2.ONE * 84.0 / t.get_width(), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.28)
	tw.tween_property(b, "modulate:a", 0.0, 0.3)
	tw.tween_callback(b.queue_free)

## Arabella's own reaction by tag. False when there is no such line.
func react(tag: String, wait := 0) -> bool:
	var l := _tagged("react.arabella", tag)
	if l.is_empty():
		return false
	_later(wait, _react_now.bind(l))
	return true

func _react_now(l: Dictionary) -> void:
	var at := _world()
	var now := Time.get_ticks_msec()
	if at == null or G.locked > 0 or _quest_over or now < _react_quiet:
		return
	_react_quiet = now + 6000
	_quiet_until = maxi(_quiet_until, now + 3500)
	Sfx.play("reaction-pop", 0.5)
	_float_over(at, at.player.px, at.player.py, l)

## Somebody she walks past: a fairy (react.pass.<id>) or a villager (react.villager, by name). Once a day each.
func react_pass(at: Node, id: String, called: String, x: float, y: float) -> void:
	if G.locked > 0 or Time.get_ticks_msec() < _react_quiet:
		return
	var fairy: bool = id in G.FAIRIES
	var total := 0
	for f in G.FAIRIES:
		total += int(G.s["hearts"][f])
	var late: bool = G.s["hearts"][id] >= 6 if fairy else total >= 16
	var first := called.to_lower().get_slice(" ", 0)
	for l in Story.rows("react.pass." + id if fairy else "react.villager"):
		if not fairy and str(l.get("over", "")).to_lower() != first:
			continue
		if l.get("tag", "") != ("late" if late else "early"):
			continue
		if G.once_per_day("pass_" + id):
			_react_quiet = Time.get_ticks_msec() + 7000
			_float_over(at, x, y - Npc.head_lift(id), l)
		return

## Sprocket, by what it is doing.
func react_sprocket(at: Node, tag: String, x: float, y: float) -> void:
	var l := _tagged("react.sprocket", tag)
	if l.is_empty() or Time.get_ticks_msec() < _react_quiet:
		return
	_react_quiet = Time.get_ticks_msec() + 6000
	_float_over(at, x, y + 120, l)

var _known: Dictionary = {}    # the save the two below were read from
var _party := ""
var _recipes := 0
## Slow changes worth a reaction: company joined or left, a new recipe, an empty purse.
func watch_react() -> void:
	var s := G.s
	if not is_same(_known, s):
		_known = s
		_party = s["party"]
		_recipes = s["recipes"].size()
		return
	if s["party"] != _party:
		react("fairy-joins" if s["party"] != "" else "fairy-leaves", 600)
		_party = s["party"]
	if s["recipes"].size() > _recipes and not _quest_over and Time.get_ticks_msec() > _quiet_until:
		react("new-recipe", 800)
	_recipes = s["recipes"].size()
	if s["dew"] == 0 and s["day"] > 2 and G.once_per_day("react_broke"):
		react("broke")
