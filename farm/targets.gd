class_name FarmTargets
extends RefCounted
## What the talk-or-do button offers where she stands: { label, run: Callable }, or {} for nothing. (target in Game/src/scenes/farm.ts)

const TW := Defs.TW
const TH := Defs.TH
const HOUSE := FarmModel.HOUSE
## The labels of things to look at, by what they are.
const LOOK_LABEL := {"laundry-line": "Look at the washing", "wheelbarrow": "Look at the wheelbarrow", "puddle": "Look at the puddle",
	"snow-drift": "Look at the snow", "leaf-pile": "Look at the leaves", "manor-night": "Look at the windows"}

var yard: Node
var f: FarmModel

func _init(y: Node) -> void:
	yard = y
	f = yard.farm

func now() -> Dictionary:
	var by_hand: Dictionary = Stage.spot_target()   # what the user has laid on the map comes first
	if not by_hand.is_empty():
		return by_hand
	var n: Npc = yard.folk.near()
	if n:
		return {"label": "Talk to %s" % n.called, "run": yard.folk.talk.bind(n)}
	var p: Player = yard.player
	if int(floor(p.px / TW)) == HOUSE["doorX"] and int(floor(p.py / TH)) == HOUSE["doorY"] and p.face == "back":
		return {"label": "Go inside", "run": yard.go_inside}
	var inside := FarmModel.inside(yard.tx, yard.ty)
	if inside:
		var t := _on_tile(yard.tx, yard.ty)
		if not t.is_empty():
			return t
	var near := _beside(Vector2(p.px, p.py))
	if not near.is_empty():
		return near
	if inside:
		var k := FarmModel.idx(yard.tx, yard.ty)
		if f.ground[k] == Defs.M["pond"] and not f.props.has(k) and G.selected() != "can":
			return _look("pond", "Look at the pond")
	return {}

## What stands or grows on the tile in front of her.
func _on_tile(tx: int, ty: int) -> Dictionary:
	var k := FarmModel.idx(tx, ty)
	var kind := f.kind_at(k)
	if kind == "frost-lily" and int(G.s["seen"].get("lily", 0)) != int(G.s["day"]):
		return {"label": "Pick a frost lily", "run": _pick_lily}
	if f.canal[k] > 1 or f.pipe[k] > 1:
		var shut := (f.canal[k] if f.canal[k] > 1 else f.pipe[k]) == 2
		return {"label": "%s the %s" % ["Open" if shut else "Shut", "sluice gate" if f.canal[k] > 1 else "valve"], "run": _turn.bind(tx, ty)}
	if f.crops.has(k) and G.flag("pep_talk") and not f.ripe(tx, ty):
		if int(G.s["seen"].get("pep", 0)) != int(G.s["day"]):
			return {"label": "Give it a pep talk", "run": _pep.bind(tx, ty)}
		if Perks.pip_talks_left() > 0:
			return {"label": "Let Pip give it a pep talk", "run": _pips_pep.bind(tx, ty)}
	if Defs.is_pump(kind):
		return _pump(k, kind)
	match kind:
		"reservoir": return {"label": "Reservoir", "run": _reservoir.bind(k)}
		"wishing-well": return {"label": "Look at the wishing well", "run": _well}
		"workbench": return {"label": "Workbench", "run": Shop.workbench}
		"handcart": return {"label": "Handcart", "run": Shop.cart}
		"compost": return {"label": "Collect compost", "run": _compost}
		"beehive": return {"label": "Collect honey", "run": _honey}
		"grotto-door": return {"label": "Go down into the Sunken Grotto", "run": yard.go_down.bind("grotto-1")}
		"frost-door":
			# Shut by the cold until the first winter; from then on the way in is known and stays open in every season (the user's
			# decision, build 15: the Underkeep must not wait a year for it).
			if G.season() == "Winter" or G.s["day"] > 84:
				return {"label": "Enter the Frost Cavern", "run": yard.go_down.bind("frost-1")}
			return {"label": "Look into the cave mouth", "run": Story.tell.bind("farm.frost_shut")}
		"rootway":
			if G.flag("pip_02_started"):
				return {"label": "Climb down into the Rootway", "run": yard.go_down.bind("rootway-1")}
			return {"label": "Look into the hollow stump", "run": Story.tell.bind("farm.rootway_first")}
		"road-sign": return {"label": "Read the signpost", "run": _signpost}
		"orchard-gate": return {"label": "Look at the chained gate", "run": _orchard_gate}
		"orchard-hedge": return {"label": "Look over the hedge", "run": _orchard_gate}
		"apple-tree", "cherry-blossom":
			if G.flag("orchard_deed") and tx >= 45 and ty >= 15 and ty <= 21:
				return {"label": "Pick an apple" if _apple_ripe(tx, ty, kind) else "Look at the tree", "run": _tree.bind(tx, ty, kind)}
		"bench": return {"label": "Sit down", "run": _sit}
		"mailbox":
			var post: int = G.s["post"].size()
			if post:
				return {"label": "Read the post (%d)" % post if post > 1 else "Read the letter", "run": _post.bind(k)}
			return _look("mailbox")
		"scarecrow": return _look("scarecrow")
	return {}

## Things about the yard that are looked at from close by, whatever tile she faces.
func _beside(her: Vector2) -> Dictionary:
	var life: FarmYardLife = yard.life
	if life.sign_at != null and her.distance_to(life.sign_at) < 190 and Story.has("look.sign"):
		return {"label": "Read the sign", "run": _groove_sign}
	if life.dressing_at != null and her.distance_to(life.dressing_at) < 130 and Story.has("look.farm.dressing"):
		return {"label": "Look at the decorations", "run": _dressing}
	for sp in life.looks:
		var what: String = sp["what"]
		if her.distance_to(sp["at"]) >= 130 or (what == "manor-night" and not G.is_night()):
			continue
		var t := _look(what, LOOK_LABEL[what])
		if t.is_empty():
			continue
		if what == "laundry-line":
			t["run"] = func() -> void:
				Sfx.play("laundry-flap", 0.7)
				_say_look(what)
		return t
	return {}

# ---- looking ----
## Farm life is spoken of differently as the friendships grow. Some of it is written as short exchanges taken in turn instead
## (the puddle, the snow, the leaves).
func _look(what: String, label := "Look") -> Dictionary:
	return {"label": label, "run": _say_look.bind(what)} if Story.has("look.farm." + what) else {}

func _say_look(what: String) -> void:
	var avg: float = yard.average_hearts()
	var tier := "early" if avg < 4 else ("mid" if avg <= 7 else "late")
	var l: Dictionary = Story.one("look.farm." + what, tier)
	if l.is_empty():
		l = Story.one("look.farm." + what)
	if l.is_empty():
		await Story.turn("look.farm." + what)
	else:
		await Hud.say([l])

## One line of a list by tag, or any of it when the tag has none.
func _say_one(id: String, tag := "", or_any := false) -> void:
	var l: Dictionary = Story.one(id, tag)
	if l.is_empty() and or_any:
		l = Story.one(id)
	if not l.is_empty():
		await Hud.say([l])

func _groove_sign() -> void:
	var tag := "new" if not G.flag("sign_seen") else ("snow" if G.season() == "Winter" else "ordinary")
	G.set_flag("sign_seen")
	await _say_one("look.sign", tag, true)

func _dressing() -> void:
	var all: Array = Story.tagged("look.farm.dressing", [G.season().to_lower()])
	if not all.is_empty():
		await Hud.say([all[int(G.s["day"]) % all.size()]])

func _signpost() -> void:
	Sfx.play("sign-hammer", 0.6)
	await Story.tell("farm.signpost")

func _orchard_gate() -> void:
	Sfx.play("gate-chain")
	await Story.scene("need.orchard-gate")
	if G.flag("boss_blightcap"):
		Hud.toast(Story.text("farm.orchard_deed_hint"), 2200)

# ---- doing ----
func _pick_lily() -> void:
	G.s["seen"]["lily"] = int(G.s["day"])
	G.give("frost-lily")
	Sfx.play("pickup")
	Hud.toast(Story.text("farm.lily_picked"), 1600)

func _turn(tx: int, ty: int) -> void:
	var was: int = yard.wet_canals()
	var state := f.toggle(tx, ty)
	Sfx.play("sluice-open" if state == "open" else "sluice-close")
	if state == "open" and randf() < 0.5:
		Bark.say(yard, yard.player.px, yard.player.py, Story.nth("bark.arabella.water", 4))
	yard.sync_ground()
	yard.water_sound(was, 0.7)

func _reservoir(k: int) -> void:
	var n := int(f.props[k].get("store", 0))
	if n:
		Hud.toast("Holds %d dry day%s of water: it waters the eight beds round it, and gives 30 more beds to whatever it stands beside." % [n, "s" if n > 1 else ""], 2600)
	else:
		Hud.toast("Empty. It fills when it rains.", 2600)

## What she thinks of wishes, the first time; what the well does, every time.
func _well() -> void:
	if not G.flag("well_looked"):
		G.set_flag("well_looked")
		await Hud.say([Story.one("examine", "wishing-well")])
	Hud.toast(Story.text("farm.well", {"n": FarmModel.WELL}), 2600)

func _compost() -> void:
	if int(G.flag("compost_day")) == int(G.s["day"]):
		Hud.toast(Story.text("farm.compost_wait"), 1600)
		return
	Sfx.play("compost")
	G.set_flag("compost_day", int(G.s["day"]))
	G.give("fertiliser", 2)
	Hud.toast(Story.text("farm.compost_got"), 1600)

func _honey() -> void:
	if int(G.flag("honey_day")) == int(G.s["day"]):
		Hud.toast(Story.text("farm.honey_wait"), 1600)
		return
	Sfx.play("pickup")
	G.set_flag("honey_day", int(G.s["day"]))
	G.give("honey", 2)
	Hud.toast("+2 Honey", 1200)

func _pump(k: int, kind: String) -> Dictionary:
	var pump: Dictionary = Defs.PUMPS[kind]
	if str(pump.get("needs", "")) == "hand" and not f.props[k].get("on"):
		return {"label": "Work the pump", "run": _work_pump.bind(k)}
	return {"label": pump["name"], "run": func() -> void:
		var why := f.pump_idle(k)
		Hud.toast(("Not running: %s." % why) if why != "" else "Running. %s." % pump["text"], 2000)}

func _work_pump(k: int) -> void:
	if not G.spend_vigor(4):
		Hud.toast("Too tired.", 1000)
		return
	Sfx.play("pump-lever")
	yard.player.act(0.8, "crouch", func() -> void:
		if not f.props.has(k):
			return
		f.props[k]["on"] = 1
		f.compute_water()
		yard.sync_ground()
		var why := f.pump_idle(k)
		Hud.toast(("Lever Pump: %s." % why) if why != "" else "The pump is primed for today.", 1400))

## Pep Talk: once a day, a growing crop in front of her gets told what is expected of it.
func _pep(tx: int, ty: int) -> void:
	if not f.pep(tx, ty):
		return
	G.s["seen"]["pep"] = int(G.s["day"])
	yard.redraw_crop(FarmModel.idx(tx, ty))
	Sfx.play("grow")
	# with Pip beside her she does not say what Pip is not to hear ("alone" in the file)
	var said: Array = Story.rows("bark.arabella.pep").filter(func(l: Dictionary) -> bool: return not (l.get("alone") and Perks.with("pip")))
	await Hud.say([said.pick_random(), Story.one("farm.pep_grew")])

## Pip's own two, when she walks with Arabella.
func _pips_pep(tx: int, ty: int) -> void:
	if not f.pep(tx, ty):
		return
	Perks.pip_talked()
	yard.redraw_crop(FarmModel.idx(tx, ty))
	Sfx.play("grow")
	var said := Story.one("bark.pip.pep")
	var told: Array = [said, Story.one("farm.pep_grew_pip")]
	# Arabella has heard it. Once a day she has an opinion; a line that answers something Pip has just said carries the same "about".
	var about := str(said.get("about", ""))
	var answers: Array = Story.rows("bark.arabella.pep.pip").filter(func(l: Dictionary) -> bool: return str(l.get("about", "")) == about)
	if not answers.is_empty() and (G.once_per_day("pep_heard") or about != ""):
		told.append(answers.pick_random())
	await Hud.say(told)

## One apple a day in autumn from each of the three trees.
func _apple_ripe(tx: int, ty: int, kind: String) -> bool:
	return G.season() == "Autumn" and kind == "apple-tree" and int(G.flag("apple_day_%d_%d" % [tx, ty])) != int(G.s["day"])

func _tree(tx: int, ty: int, kind: String) -> void:
	if _apple_ripe(tx, ty, kind):
		G.set_flag("apple_day_%d_%d" % [tx, ty], int(G.s["day"]))
		Sfx.play("pickup")
		G.s["vigor"] = mini(G.s["maxVigor"], int(G.s["vigor"]) + 15)
		if not G.flag("first_apple"):
			G.set_flag("first_apple")
			await Story.scene("first.apple")
		Hud.toast(Story.text("farm.apple_eaten"), 1800)
		return
	await _say_one("look.orchard.old-tree", yard.tree_look())

func _sit() -> void:
	G.locked += 1
	Sfx.play("bench-sit")
	Fight.later(yard, 0.9, Sfx.play.bind("pond-plop", 0.6))
	Sfx.mood("pond-bench")
	await Hud.fade(true, 0.4)
	G.s["minutes"] = minf(23 * 60, G.s["minutes"] + 30)
	G.s["vigor"] = mini(G.s["maxVigor"], int(G.s["vigor"]) + 12)
	await Hud.fade(false, 0.4)
	G.locked -= 1
	var who: String = G.s["party"]
	if who == "" or not await Story.turn("bench." + who):
		await _say_one("bench.alone")
	Hud.toast(Story.text("farm.bench_rest"), 1800)

func _post(k: int) -> void:
	await Tale.read_post()
	if is_instance_valid(yard) and yard.is_inside_tree():
		yard.redraw_prop(k)
