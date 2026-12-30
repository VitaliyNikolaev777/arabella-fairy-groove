extends DungeonHappenings
## Every underground room. What is in a room comes from data/rooms.json and room_hooks.gd; this scene builds and runs it.
## The parts are in scripts/dungeon/: room.gd, puzzles.gd, tools.gd, iron.gd, shades.gd, happenings.gd. (Game/src/scenes/dungeon.ts)

const KIND := "Dungeon"

var _spawned := 0              # creatures there were to begin with: a room that had none is never "cleared"
var _thinned := false
var _pip: Npc = null           # Pip in the Rootway, while the runaway slimes are caught

## Where she stands when nobody has said by which door she came: the lowest open square nearest to the middle.
func _way_in() -> Array:
	if _def.get("start"):
		return _def["start"]
	for y in range(_h - 2, 0, -1):
		for off in _w / 2:
			for x: int in [_w / 2 - off, _w / 2 + off]:
				if not _blocked_cell(x, y) and _exit_at(x, y).is_empty():
					return [x, y]
	return [_w / 2, _h - 2]

func _ready() -> void:
	_def = Defs.ROOMS[room_id]
	_hooks = RoomHooks.of(room_id)
	_area = room_id.get_slice("-", 0)
	_plan = _def["plan"]
	_w = str(_plan[0]).length()
	_h = _plan.size()
	if G.run.is_empty():
		battle = {"t": 0.0, "seen": 0.0, "tune": "battle-dungeon"}
	if not room_id.begins_with("keep"):
		Hearts89.keep_dare["on"] = false   # asked again each time she comes to a door of it from outside
	if not G.run.has(room_id):
		G.run[room_id] = {"pools": (_def.get("pools") if _def.get("pools") else {}).duplicate(), "round": 0, "winch": 0}
	_st = G.run[room_id]
	G.s["slot"] = 0   # sickle in hand on the way down

	_build_ground()
	_build_walls()
	var fittings: Array = _hooks["fittings"].call() if _hooks.has("fittings") else _def["fittings"]
	for f: Array in fittings:
		_fitting(str(f[0]), int(f[1]), int(f[2]))
	for t: Dictionary in _list("things"):
		_place_thing(t)
	_set_up_tools()
	_mimic_today()
	_was_open = _doors_open()
	for d in _doors:
		d["sprite"].visible = not _was_open

	var at: Array = entry if entry.size() == 2 else _way_in()
	player = Player.new(self, (at[0] + 0.5) * TW, (at[1] + 0.75) * TH)
	player.face = "back"
	player.fighting = true
	_sorted.add_child(player)
	_people_the_room()
	_build_shades()
	_build_camera()
	_start_brawl()
	if boss and boss.kind == "empress-shadow":
		_floor_mark(boss.stage_name())
	_arrive()

	Hud.show_hud = true
	Hud.indoors = true
	Hud.underground = true
	Hud.prompt = ""
	_goal()
	Hud.toast(str(_def["name"]), 1800)
	Stage.entered(self, room_id)

## The creatures, the guardian, and in Pip's rescue the three runaways and Pip.
func _people_the_room() -> void:
	# During Pip's rescue the Rootway holds only the three runaways, and they are not to be killed.
	_rescue = room_id == "rootway-1" and bool(G.flag("pip_02_started")) and not G.flag("pip_02")
	var spawns := _variety(_hooks["spawns"].call() if _hooks.has("spawns") else _list("spawns"))
	_spawned = spawns.size()
	for sp: Array in (spawns.slice(0, 3) if _rescue else spawns):
		var at := _open_floor((sp[1] + 0.5) * TW, (sp[2] + 0.7) * TH)
		var e := _spawn(sp[0], at.x, at.y)
		e.spare = _rescue
		if sp.size() > 3 and sp[3] == "plated":
			e.wear_plate()
	if _rescue:
		_pip = Npc.new(self, "pip", "Pip", 9.5 * TW, 9.4 * TH)
		_sorted.add_child(_pip)
	var kind := str(_def["boss"]) if _def.get("boss") else ""
	if kind != "" and not G.flag("boss_" + kind):
		boss = Boss.new(self, kind, (_w / 2.0) * TW, 4.6 * TH)
		if kind == "empress-shadow":
			var allied: Variant = Finale.allied_stages()   # stages that break early because a friend at ten arrives in them
			boss.cut = allied if allied is Array else []
		_sorted.add_child(boss)
		enemies.append(boss)
		_spawned += 1

func _exit_tree() -> void:
	while _held > 0:
		_let_go()
	Fight.STOLEN.clear()
	Hud.underground = false
	G.s["slot"] = 0   # the tool bar is a longer one up there
	Hud.objective = ""
	Hud.prompt = ""
	Hud.boss = {}

# ---------------- what is asked of her ----------------
func _goal() -> void:
	Hud.objective = Story.text("room.rootway-1.goal_scoop", {"caught": _caught}) if _rescue else str(_ask("objective", ""))

# ---------------- the talk-or-do button ----------------
## What the button would do now: { label, run } or {}.
func target() -> Dictionary:
	var t := Stage.spot_target()
	if not t.is_empty():
		return t
	for w in _winches:
		if _by(w):
			return {"label": "Turn the winch", "run": _turn_winch}
	# Furniture she can have an opinion about: two versions where it is somebody's past, the second with that somebody beside her.
	for f in _furniture:
		if _by(f, 170) and Story.has(f["id"]):
			return {"label": "Look", "run": _look_at.bind(f["id"])}
	for e: Enemy in enemies:
		if e.dazed() and _near(e.x, e.y, 140):
			return {"label": "Scoop the slime into the basket", "run": _scoop.bind(e)}
	if _pip and _near(_pip.x, _pip.y):
		return {"label": "Talk to Pip", "run": func() -> void: Story.tell("room.rootway-1.pip")}
	var cell := _facing()
	var block := _block_at(cell)
	if not block.is_empty():
		return {"label": "Push the crystal, gently", "run": _push.bind(block, player.dir())}
	var tool := _tool_target()
	if not tool.is_empty():
		return tool
	for n in _npcs:
		if n["npc"].visible and not _going.has(n["npc"]) and _near(n["npc"].x, n["npc"].y):
			return {"label": "Talk to %s" % G.fairy_data(n["npc"].id)["name"], "run": _talk_to.bind(n)}
	for v in _valves:
		if _by(v):
			return {"label": "Turn the sluice wheel", "run": _turn.bind(v)}
	for st in _stones:
		if _by(st):
			return {"label": "Strike the stone", "run": _strike_stone.bind(st["note"])}
	if _listen != null and _by({"x": _listen.x, "y": _listen.y}, 190):
		return {"label": "Listen to the water", "run": _play_tune}
	for c in _chests:
		if c["on"] and not c["spent"] and (c["mimic"] != "bitten" or c["hungry"]) and _by(c):
			return _chest_offer(c)
	if _witch != null and _near((_witch.x + 0.5) * TW, (_witch.y + 1) * TH, 190):
		return {"label": "Rest at the witchlight", "run": _rest}
	var look := _tool_look()
	if not look.is_empty():
		return look
	var ex := _exit_at(cell.x, cell.y)
	var shut := _need(ex) if not ex.is_empty() else ""
	if shut == "":
		return {}
	if shut == str(Hearts89.KEEP_ASK):
		return {"label": "The way down into the Underkeep", "run": _ask_keep}
	return {"label": "Look at the door", "run": func() -> void: Hud.say([{"who": "", "text": shut}])}

func _chest_offer(c: Dictionary) -> Dictionary:
	if not c["hungry"]:
		return {"label": c["label"], "run": _open_chest.bind(c)}
	# A mimic that has had its bite sits there with its mouth open, eyeing the lunch basket. Fed the dish in hand, it gives back
	# a better one.
	var basket: Array = G.s["basket"]
	var at := int(G.s["bslot"])
	if at >= basket.size():
		return {"label": "The mimic wants something from the lunch basket", "run": func() -> void: Sfx.play("ui-error")}
	return {"label": "Feed the mimic: %s" % Defs.DISHES[basket[at]["id"]]["name"], "run": _feed_mimic.bind(c)}

func _rescuing() -> bool:
	return _rescue

func _look_at(id: String) -> void:
	if id.ends_with("throne-empty"):
		Sfx.play("throne-dust")
	if id.ends_with("first-doll"):
		Sfx.play("doll-tick")
	var versions := Story.rows(id)
	if not versions.is_empty() and versions[0] is Array:
		Story.round_of(id, 1 if G.s["party"] and versions.size() > 1 else 0)
	else:
		Story.scene(id)

func _scoop(slime: Enemy) -> void:
	slime.scoop()
	_caught += 1
	_goal()
	if _caught >= 3:
		Fight.tell(self, func() -> Variant: return await Tale.slimes_rescued(), func(_out: Variant) -> void: _rescue = false)

func _talk_to(n: Dictionary) -> void:
	var npc: Npc = n["npc"]
	npc.look_at_px(player.px)
	tell(func() -> Variant: return await n["talk"].call(self), npc.rest)

## A witchlight: another fairy at Arabella's side, a walk to another light of this dungeon, or something simple cooked over it.
func _rest() -> void:
	G.set_flag("witch_" + room_id)
	# a fairy with a quest ready or under way stays home for it
	var able: Array = G.FAIRIES.filter(func(f: String) -> bool: return G.can_join(f) and not Tale.quest_busy(f))
	var lights: Array = [] if _rescue else DungeonMap.others(room_id)
	var dishes := Food.simple_dishes()
	if able.is_empty() and lights.is_empty() and dishes.is_empty():
		Hud.toast(Story.text("dungeon.witchlight_nobody"), 1800)
		return
	var rows: Array = ["Carry on"]
	var does: Array = [Callable()]
	for f: String in able:
		rows.append("Call %s" % G.fairy_data(f)["name"])
		does.append(_call.bind(f))
	if not able.is_empty():
		rows.append("Go on alone")
		does.append(_call.bind(""))
	if not lights.is_empty():
		rows.append("Walk to another witchlight")
		does.append(_to_light.bind(lights))
	if not dishes.is_empty():
		rows.append("Cook something simple")
		does.append(Food.cook_simple)
	var pick: int = await Hud.choose(Story.text("dungeon.witchlight_ask" if not able.is_empty() else "dungeon.witchlight"), rows)
	if pick > 0 and is_inside_tree():
		await does[pick].call()

func _call(who: String) -> void:
	Sfx.play("witchlight")
	Sfx.play("swap", 0.7)
	G.s["party"] = who
	if who != "":
		var comes := Story.text("dungeon.witchlight_comes", {"who": Lang.t(str(G.fairy_data(who)["name"]))})
		if Perks.first_time(who):
			Hud.toast(comes + "\n" + Story.text("party.perk." + who), 3200)
		else:
			Hud.toast(comes, 1800)
	else:
		Hud.toast(Story.text("dungeon.witchlight_alone"), 1600)

## From one light to another she has rested at: out of this room and into that one, as through a door.
func _to_light(lights: Array) -> void:
	var pick: int = await Hud.choose(Story.text("dungeon.witchlight_where"), ["Stay here"] + lights.map(func(id: String) -> String: return str(Defs.ROOMS[id]["name"])))
	if pick <= 0 or not is_inside_tree() or _leaving:
		return
	Sfx.play("witchlight")
	_go({"to": lights[pick - 1], "entry": DungeonMap.beside_light(lights[pick - 1])})

func _ask_keep() -> void:
	var pick: int = await Hud.choose(Story.text("room.keep.ask"), Story.texts("room.keep.ask_answers"))
	if pick == 1:
		Hearts89.keep_dare["on"] = true
		Hud.toast(Story.text("room.keep.ask_open"), 1800)

# ---------------- ways out ----------------
func _go(exit: Dictionary, fainted := false) -> void:
	if _leaving:
		return
	_leaving = true
	if fainted:
		if _def.get("boss") == "empress-shadow":
			G.set_flag("fell_to_shadow")
		Day.end_day(true)   # lays her down, darkens the picture and turns the day
		return
	var goal := str(exit["to"])
	var same: bool = Defs.ROOMS.has(goal) and Defs.ROOMS[goal]["set"] == _def["set"]
	Sfx.play("door" if same else "stairs", 0.7)
	G.locked += 1
	_held += 1
	await Hud.fade(true, 0.35)
	if not is_inside_tree():
		return
	_let_go()
	if goal == "farm":
		# Back up the stair she came down: she stands where she stood at that door, not at a fixed spot by the Manor.
		var was: Dictionary = G.get_meta("down_at", {})
		if not was.is_empty() and str(was["room"]).get_slice("-", 0) == _area:
			G.s["px"] = float(was["x"])
			G.s["py"] = float(was["y"])
		else:
			G.s["px"] = (float(exit["entry"][0]) + 0.5) * TW
			G.s["py"] = (float(exit["entry"][1]) + 0.8) * TH
		main.goto_farm()
	elif goal.begins_with("place:"):
		main.goto_place(goal.trim_prefix("place:"), "out")
	else:
		main.goto_dungeon(goal, [int(exit["entry"][0]), int(exit["entry"][1])], false)

# ---------------- every frame ----------------
## One sickle blow: on the creatures, and on what stands right in front of her.
func _swung(combo: int) -> void:
	Sfx.play("sickle-%d" % combo, 0.7)
	if Fight.sickle_strike(player, enemies, combo, player.struck):
		Hud.toast(Story.text("fight.level", {"level": G.s["level"]}))
	var cell := _facing()
	if not _block_at(cell).is_empty():
		_shatter()
	for st in _stones:
		if st["x"] == cell.x and st["y"] == cell.y:
			_strike_stone(st["note"])

## What the buttons do while she is free. False when she has left the room or fallen.
func _tick_free(dt: float) -> bool:
	var s := G.s
	s["minutes"] += dt * G.MINUTES_PER_SECOND
	if s["hp"] <= 0 and Hearts89.shared_flame():
		player.invuln = 2.0
	if s["hp"] <= 0 or s["minutes"] >= Perks.day_end():
		_go({}, true)
		return false
	var out := _exit_at(int(floor(player.px / TW)), int(floor((player.py - 10) / TH)))
	if not out.is_empty() and _need(out) == "":
		_go(out)
		return false
	var t := target()
	Hud.prompt = "%s  %s" % [Inp.label("interact"), Lang.t(t["label"])] if not t.is_empty() else ""
	if Inp.pressed("interact") and not t.is_empty():
		t["run"].call()
	if _hooks.has("tick"):
		Hud.objective = _hooks["tick"].call(dt)
	_tick_heat(dt)
	if not Fight.STOLEN.has("basket"):
		Food.basket_input(player, enemies)
	elif Inp.pressed("basket"):
		Hud.toast(Story.text("dungeon.basket_stolen"), 1400)
	var sickle := G.selected() == "sickle"
	if Inp.pressed("use"):
		if sickle:
			player.swing(_swung)
		else:
			_use_tool(G.selected())
	_turn_tools()
	if Inp.pressed("menu"):
		Hud.open_menu()
	Fight.fight_input(_brawl, sickle)
	return true

func _process(delta: float) -> void:
	var dt := minf(0.05, delta)
	_clock += dt
	player.tick(dt)
	_tick_npcs()
	_tick_cast(dt)
	_tick_chests()
	_tick_tools(dt)
	if G.locked == 0 and not _leaving and not Hud.swallow():
		if not _tick_free(dt) or not is_inside_tree():
			return
	else:
		Hud.prompt = ""
	_tick_friend(dt)
	for e: Enemy in enemies.duplicate():
		e.tick(dt, player)
	var before := enemies.size()
	enemies = enemies.filter(func(e: Enemy) -> bool: return not e.dead)
	if boss and boss.dead:
		boss = null
	Hud.boss = {"name": boss.title, "hp": boss.hp, "max": boss.stats["hp"], "second": boss.second} if boss else {}
	if before:
		_count_the_living()
	_tick_shades(dt)
	_tick_music(dt)
	_follow(delta)

## Two or fewer left, or none: what the room has for that.
func _count_the_living() -> void:
	if not _thinned and _hooks.has("thinned") and enemies.size() in [1, 2]:
		_thinned = true
		_tell_hook("thinned")
	if not enemies.is_empty():
		return
	if G.has_charm("charm-turnip") and not _rescue and int(G.s["hp"]) < int(G.s["maxHp"]):
		G.s["hp"] = mini(int(G.s["maxHp"]), int(G.s["hp"]) + 5)
		Sfx.play("cure", 0.7)
	if _hooks.has("cleared") and not _story and not G.flag("done_" + room_id):
		G.set_flag("done_" + room_id)
		_tell_hook("cleared")
	# Pip's slimes are not a room cleared, and the Rootway's first floor is not hers to clear before that.
	if _spawned and not G.flag("clear_" + room_id) and not _rescue and not (room_id == "rootway-1" and not G.flag("pip_02")):
		G.set_flag("clear_" + room_id)
		G.s["dew"] += 40
		Sfx.jingle("jingle-clear")
		Hud.toast(Story.text("dungeon.cleared"), 2600)
		_goal()
