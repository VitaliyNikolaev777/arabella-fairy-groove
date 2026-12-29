extends Node
## The end of a day and the morning after. The night can fall anywhere (in the Manor's bed, underground), so it is worked out
## on G.farm here, and the place is built again afterwards. (endDay in Game/src/scenes/farm.ts)

## How often it rains (or snows), by season.
const RAIN := {"Spring": 0.22, "Summer": 0.07, "Autumn": 0.18, "Winter": 0.3}

## True while the next place is being built for a new morning: it then leaves out what it does when she merely comes home.
var waking := false
var _turning := false

## `abed`: the day ended in her own bed, so the morning starts beside it and not out on the step.
func end_day(fainted: bool, abed := false) -> void:
	if _turning:
		return
	_turning = true
	G.locked += 1
	if fainted:
		await _fall()
	else:
		Sfx.jingle("jingle-sleep")
		var b: Dictionary = Story.one("bark.arabella.sleep")
		if not b.is_empty():
			Hud.toast("\"%s\"" % b["text"], 1700)
	await Hud.fade(true, 0.6)
	if Stage.place and is_instance_valid(Stage.place):
		if Stage.place.get("player"):
			Stage.place.player.forced = ""
		if Stage.place.has_method("persist"):
			Stage.place.persist()
	var was_winter := G.season() == "Winter"
	var night := turn_over(fainted)
	var f := G.farm
	# A save made in bed opens beside the bed; any other on the front step.
	G.set_flag("abed", 1 if abed else 0)
	G.s["at"] = {"place": "manor", "layer": "in"} if abed else {}
	G.s["px"] = 0.0
	G.s["py"] = 0.0
	G.save_game()
	History.keep_morning()   # the tester's day history, when it is on
	await get_tree().create_timer(0.6 if fainted else 1.8).timeout
	Sfx.play("rooster", 0.6)
	Sfx.jingle("jingle-morning")
	if G.s["rain"] and not f.winter:
		Sfx.play("rain-start")
	if night["drained"]:
		Sfx.play("marsh-drain")
	if not night["frozen"].is_empty():
		Sfx.play("freeze")
	elif f.thirsty:
		Sfx.play("wilt")
	waking = true
	if abed:
		await Stage.main.goto_place("manor", "in", Places.bedside(), "front", true)   # story/mornings.gd gets her up
	else:
		await Stage.main.goto_farm()
	waking = false
	if G.frosty() and not G.flag("bramble_01"):
		Hud.objective = Story.text("farm.goal_first_frost")
	Hud.toast("  ·  ".join(notes(night)), 3000)
	if night["drained"]:
		G.set_flag("marsh_drained")
	if night["stagnant"]:
		Sfx.play("stagnant", 0.6)
	if G.s["rain"] and f.winter:
		Sfx.play("snow-start", 0.6)
	if was_winter and not f.winter:
		Sfx.play("thaw", 0.7)
	G.locked -= 1
	_turning = false
	_morning(fainted, night)   # not awaited: the day has begun

## She lies where she fell. A room underground or a yard may have laid her down already.
func _fall() -> void:
	var p: Variant = Stage.place.get("player") if Stage.place else null
	Hud.toast(Story.text("farm.fainted" if G.s["hp"] <= 0 else "farm.fell_asleep"), 1500)
	if p and p.forced != "faint":
		p.forced = "faint"
		Sfx.play("faint")
	Sfx.jingle("jingle-faint")
	await get_tree().create_timer(1.1).timeout

## The night itself: the save and the land one day on, with nothing shown. Returns what happened, for the notes in the morning.
func turn_over(fainted: bool) -> Dictionary:
	var s := G.s
	var f := G.farm
	Estate.settle(f)
	s["day"] = int(s["day"]) + 1
	s["minutes"] = 6.0 * 60.0
	s["maxHp"] -= s["dayHp"]
	s["dayHp"] = 0
	s["buffs"] = {}
	s["hp"] = s["maxHp"]
	s["vigor"] = int(round(s["maxVigor"] / 2.0)) if fainted else s["maxVigor"]
	s["can"] = maxi(s["can"], 10)
	if s["party"] != "":
		G.add_aff(s["party"], 10)   # a day walked together
	# Whatever was in the basket is lost with the fall.
	var dropped := 0
	if fainted:
		for d in s["basket"]:
			dropped += int(d["n"])
		s["basket"] = []
	var off := G.spoil()
	s["still"] = G.day_roll(s["day"], 1) < 0.25 and not G.flag("moon_pump")
	f.still = s["still"]
	# Rain is rare: it is the canals that keep this farm alive. In winter it falls as snow and waters nothing.
	var forced := bool(G.flag("force_rain"))
	if forced:
		G.set_flag("force_rain", 0)
	var season := G.season()
	s["rain"] = forced or G.day_roll(s["day"], 2) < RAIN[season]
	f.winter = season == "Winter"
	# Whatever Sprocket had not got round to when she went to bed is finished now, before the day is counted.
	var done: Array = [0, 0]
	if G.flag("sprocket"):
		done = Estate.sprocket_finish(f, s["day"] - 1)
	var logs := [0]
	var burn := func() -> bool:
		if G.have("wood") < 1:
			return false
		G.give("wood", -1)
		logs[0] += 1
		return true
	var night := f.new_day(season, (s["rain"] or bool(G.flag("valley_water"))) and not f.winter, burn)
	# Wild dandelions return in spring (build 17: once picked they were gone for good, and the remedy needs them): three on days 1, 11 and 21.
	if season == "Spring" and G.day_of_season() % 10 == 1:
		f.sprout_dandelions(3, s["day"])
	night["frozen"] = f.frost() if G.frosty() else []
	night["logs"] = logs[0]
	night["watered"] = done[0]
	night["brought"] = done[1]
	night["dropped"] = dropped
	night["off"] = off
	var facts := f.facts()
	for k in facts:
		if k != "cleared":
			Achieve.farm_facts[k] = facts[k]
	Barks.watch_zones(facts["cleared"])
	Achieve.check()
	return night

func _note(what: String, n: Variant = 0) -> String:
	return Story.text("farm.note_" + what, {"n": n})

## The line at the top of a new morning, item by item.
func notes(night: Dictionary) -> Array:
	var s := G.s
	var f := G.farm
	var out: Array = ["%s %d" % [Lang.t(G.season()), G.day_of_season()]]
	if G.flag("visiting"):
		out.append(_note("visiting"))
	if f.thirsty:
		out.append(_note("dry", f.thirsty))
	if s["rain"]:
		out.append(_note("snow" if f.winter else "rain"))
	elif s["still"]:
		out.append(_note("still"))
	if not night["wilted"].is_empty():
		out.append(_note("wilted", night["wilted"].size()))
	if night["asleep"]:
		out.append(_note("asleep", night["asleep"]))
	if night["logs"]:
		out.append(_note("wood", night["logs"]))
	if night["stagnant"]:
		out.append(_note("stagnant"))
	if night["drained"]:
		out.append(_note("drained"))
	elif night["draining"]:
		out.append(_note("draining", night["draining"]))
	if night["watered"] or night["brought"]:
		out.append(Story.text("farm.note_sprocket", {"beds": night["watered"], "crops": night["brought"]}))
	var post: Variant = Hearts67.deliveries()
	if post is Array:
		out.append_array(post)
	if night["dropped"]:
		out.append(_note("basket", night["dropped"]))
	if night["off"]:
		out.append(_note("spoiled", night["off"]))
	if not night["frozen"].is_empty():
		out.append(_note("frozen", night["frozen"].size()))
	elif G.frosty():
		out.append(_note("frost"))
	if G.frosty(int(s["day"]) + 1) and not G.frosty() and G.flag("bramble_01"):
		out.append(_note("frost_tonight"))
	return out

## The post, the dreams and the story's mornings; then, if she woke on the farm, one remark about the state of the estate.
func _morning(fainted: bool, night: Dictionary) -> void:
	var f := G.farm
	var rain: bool = G.s["rain"] and not f.winter
	var wilted: bool = not night["wilted"].is_empty()
	var spoken := _estate_remark(night)
	if spoken == "" and randf() < 0.3:
		spoken = Story.nth("bark.arabella.farm", 1 if wilted else (2 if rain else 5))
	# With nothing to say aloud, a silent reaction instead: yesterday's faint, a wilted bed, first snow, rain, a ripe crop.
	var first_snow: bool = G.s["rain"] and f.winter and not G.flag("react_snow")
	if first_snow:
		G.set_flag("react_snow")
	var tag := ""
	if fainted:
		tag = "fainted-yesterday"
	elif wilted:
		tag = "wilted"
	elif first_snow:
		tag = "first-snow"
	elif rain:
		tag = "rain"
	elif f.crops.keys().any(func(k: int) -> bool: return f.ripe(k % FarmModel.FW, k / FarmModel.FW)):
		tag = "ripe"
	var on_farm := Stage.is_active("Farm")
	await Tale.morning(fainted)
	if not on_farm or not Stage.is_active("Farm"):
		return
	if spoken != "" and not fainted:
		Bark.say(Stage.place, Stage.place.player.px, Stage.place.player.py, spoken)
	elif tag != "":
		Barks.react(tag, 400)

func _estate_remark(night: Dictionary) -> String:
	var f := G.farm
	if G.day_of_season() == 1:
		return Story.nth("bark.arabella.season", G.SEASONS.find(G.season()))
	var iced := false
	for k in FarmModel.N:
		if f.canal[k] and f.look(k % FarmModel.FW, k / FarmModel.FW) == Defs.M["canalIce"]:
			iced = true
			break
	var about := -1
	if night["drained"]:
		about = 3
	elif night["stagnant"]:
		about = 0
	elif iced and randf() < 0.3:
		about = 1
	elif G.s["rain"] and not f.winter and Estate.has_kind(f, "reservoir"):
		about = 2
	var say := Story.nth("bark.arabella.water", about) if about >= 0 else ""
	if say == "" and f.winter and f.cold_frame and randf() < 0.35:
		say = Story.nth("bark.arabella.frame", randi() % 2)
	if say == "" and randf() < 0.6:
		if G.s["rain"]:
			say = Story.any_of("bark.arabella.snow" if f.winter else "bark.arabella.rain")
		elif G.s["still"] and Estate.has_kind(f, "windmill-pump"):
			say = Story.any_of("bark.arabella.still")
	return say
