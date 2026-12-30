class_name DungeonPuzzles
extends DungeonRoom
## What can be moved, turned, struck, cut and opened: ice crystals and plates, sluice wheels, the singing stones, the winch,
## knots of roots, chests, and the chest that bites.

const MIMIC := "st-chests-chest-mimic-shut"
## How far each stone's note is from the recorded one, in hundredths of a semitone.
const DETUNE := [-500, 0, 400, 700]

## Crystals broken in this room since she came in (Bramble counts).
var shatters := 0

var _blocks: Array = []        # { x, y, home, sprite, tween }
var _doors: Array = []
var _plates: Array = []
var _stones: Array = []
var _chests: Array = []        # see _place_chest
var _valves: Array = []
var _gates: Array = []
var _winches: Array = []
var _barriers: Array = []
var _listen: Variant = null
var _was_open := false         # the plate doors stand open
var _progress := 0             # notes of the tune struck so far
var _playing := false
var _clock := 0.0              # seconds this room has been running
var _mimic_till := 0.0         # the biting chest stays in sight until then

## Put the room's goal in the frame again, after something changed: dungeon.gd.
func _goal() -> void:
	pass

# ---------------- putting them in the room ----------------
func _place_thing(t: Dictionary) -> void:
	var x := int(t["x"])
	var y := int(t["y"])
	var cell := y * _w + x
	match str(t["kind"]):
		"block":
			_blocks.append({"x": x, "y": y, "home": [x, y], "sprite": _art("ice-block", x, y), "tween": null})
		"plate":
			_plates.append({"x": x, "y": y, "sprite": _art("pressure-plate", x, y, 1.3, true)})
		"door":
			_doors.append({"x": x, "y": y, "sprite": _art("pressure-door", x, y, 1.7)})
		"winch":
			_winches.append({"x": x, "y": y, "sprite": _art("winch-down" if _st["winch"] else "winch-up", x, y)})
			_solid[cell] = true
		"gate":
			var open: bool = int(t["side"]) == int(_st["winch"])
			var shut_s := _art("portcullis-shut", x, y, 1.7)
			var open_s := _art("portcullis-raised", x, y, 1.7)
			shut_s.visible = not open
			open_s.visible = open
			open_s.modulate.a = 0.9
			_gates.append({"x": x, "y": y, "side": int(t["side"]), "shut": shut_s, "open": open_s})
		"valve":
			_valves.append({"x": x, "y": y, "pools": str(t["pools"]), "sprite": _art("lever", x, y)})
			_solid[cell] = true
		"stone":
			_stones.append({"x": x, "y": y, "note": int(t["note"]), "sprite": _art("singing-stone", x, y)})
			_solid[cell] = true
		"chest":
			if _thing_hooks(t).has("absent") and _thing_hooks(t)["absent"].call():
				return   # not here yet: it would stand open, as if somebody had been at it
			_place_chest(t)
			_solid[cell] = true
		"barrier":
			if G.flag("cut_%s_%d_%d" % [room_id, x, y]):
				_art2("root-cut", x, y, true)
				return
			_barriers.append({"x": x, "y": y, "sprite": _art2("root-barrier", x, y)})
			_solid[cell] = true
		"listen":
			_listen = Vector2i(x, y)
			_fitting("drain", x, y)
		"npc":
			_place_npc(t)

func _place_npc(_t: Dictionary) -> void:
	pass

## What a thing does: the hooks know it by its cell, or by cell and label where two share one.
func _thing_hooks(t: Dictionary) -> Dictionary:
	var all: Dictionary = _hooks.get("things", {})
	var at := "%d,%d" % [t["x"], t["y"]]
	return all.get("%s %s" % [at, t.get("label", "")], all.get(at, {}))

## A chest is { x, y, label, tex, when, open, sprite, stays, spent, on, mimic, hungry }.
## stays: the picture it keeps once it is empty ("same" for no change, "" for gone with what was in it).
## mimic: "" for an honest chest, "shut" for one that has not bitten yet, "bitten" after that.
func _place_chest(t: Dictionary) -> void:
	var tex := str(t["tex"]) if t.get("tex") else ""
	# The great gate is opened like a chest and has none: "__DEFAULT" is the Phaser name for an empty picture.
	var blank := tex == "__DEFAULT"
	# Chests by make: iron for strongboxes, timber where nothing else is said.
	var rank := "iron" if tex.begins_with("strongbox") else ("wood" if tex == "" else ("gilt" if tex.contains("gilt") else ""))
	# A real chest stays where it stood once it is emptied, with its lid up, and a shrine stays a shrine: only things she truly
	# carries off (a crystal broken from the wall) are gone afterwards (build 15: she seemed to pocket the chest and the shrine).
	var stays := "st-chests-chest-%s-open" % rank if rank != "" else ("same" if tex == "shrine" else "")
	var sprite: Sprite2D = null
	if rank != "":
		sprite = _art("st-chests-chest-%s-shut" % rank, t["x"], t["y"], 1.2)
	elif not blank:
		sprite = _art(tex, t["x"], t["y"], 1.2 if tex == MIMIC else (0.8 if tex.begins_with("st-crops") else 1.45))
	var hooks := _thing_hooks(t)
	_chests.append({"x": int(t["x"]), "y": int(t["y"]), "label": str(t["label"]), "tex": tex,
		"when": t.get("when") if t.get("when") is Callable else hooks.get("when"),
		"open": t.get("open") if t.get("open") is Callable else hooks.get("open"),
		"sprite": sprite, "stays": stays, "spent": false, "on": true, "mimic": "shut" if tex == MIMIC else "", "hungry": false})

## Every frame: what is there to be opened, and what has been emptied.
func _tick_chests() -> void:
	for c: Dictionary in _chests:
		var on: bool = c["when"].call() if c["when"] is Callable else true
		c["on"] = on
		var sp: Sprite2D = c["sprite"]
		if c["stays"] == "":
			if sp:
				sp.visible = on
		elif not on and not c["spent"]:
			c["spent"] = true
			if c["stays"] != "same":
				sp.texture = Tex.tex(c["stays"])
		elif on:
			c["spent"] = false

# ---------------- what is shut ----------------
func _shut_cell(x: int, y: int) -> bool:
	for b in _blocks:
		if b["x"] == x and b["y"] == y:
			return true
	if not _was_open:
		for d in _doors:
			if d["x"] == x and d["y"] == y:
				return true
	for g in _gates:
		if g["side"] != int(_st["winch"]) and g["x"] == x and g["y"] == y:
			return true
	return false

# ---------------- ice crystals and plates ----------------
func _doors_open() -> bool:
	if _plates.is_empty():
		return false
	for p in _plates:
		if not _blocks.any(func(b: Dictionary) -> bool: return b["x"] == p["x"] and b["y"] == p["y"]):
			return false
	return true

func _check_doors() -> void:
	var open := _doors_open()
	if open == _was_open:
		return
	_was_open = open
	for d in _doors:
		d["sprite"].visible = not open
	Sfx.play("gate-slide")
	Hud.toast(Story.text("dungeon.door_opens" if open else "dungeon.door_shuts"), 1800)

func _block_at(cell: Vector2i) -> Dictionary:
	for b in _blocks:
		if b["x"] == cell.x and b["y"] == cell.y:
			return b
	return {}

## A crystal slides until something stops it.
func _push(b: Dictionary, d: Vector2) -> void:
	var dx := int(d.x)
	var dy := int(d.y)
	var x: int = b["x"]
	var y: int = b["y"]
	while not _blocked_cell(x + dx, y + dy) and _exit_at(x + dx, y + dy).is_empty():
		x += dx
		y += dy
	if x == b["x"] and y == b["y"]:
		Hud.toast(Story.text("dungeon.block_stuck"), 900)
		return
	var far: int = absi(x - b["x"]) + absi(y - b["y"])
	b["x"] = x
	b["y"] = y
	Sfx.play("ice-push")
	var sp: Sprite2D = b["sprite"]
	var tw := sp.create_tween()
	b["tween"] = tw
	tw.tween_property(sp, "position", Vector2((x + 0.5) * TW, (y + 1) * TH - 8), 0.09 * far)
	tw.tween_callback(func() -> void:
		if _plates.any(func(p: Dictionary) -> bool: return p["x"] == b["x"] and p["y"] == b["y"]):
			Sfx.play("plate")
		_check_doors())

## Struck, a crystal shatters, and every one of them grows back where it began.
func _shatter() -> void:
	shatters += 1
	Sfx.play("seal-crack")
	Sfx.play("freeze", 0.6)
	Fight.flash(self, Color8(190, 230, 255), 0.16)
	for k in _blocks:
		_send_home(k)
	_check_doors()
	Hud.toast(Story.text("dungeon.shatter"), 2200)

func _send_home(k: Dictionary) -> void:
	k["x"] = k["home"][0]
	k["y"] = k["home"][1]
	_stop_sliding(k)
	var sp: Sprite2D = k["sprite"]
	sp.position = Vector2((k["x"] + 0.5) * TW, (k["y"] + 1) * TH - 8)
	sp.modulate.a = 0.0
	sp.create_tween().tween_property(sp, "modulate:a", 1.0, 0.5)

## Before a crystal or a crate is set going again: two slides at once would pull its picture about.
func _stop_sliding(k: Dictionary) -> void:
	if k["tween"] and k["tween"].is_valid():
		k["tween"].kill()

# ---------------- the singing stones ----------------
func _ring(note: int, say := true) -> void:
	for st in _stones:
		if st["note"] != note:
			continue
		var sp: Sprite2D = st["sprite"]
		sp.modulate = Color("fff2a0") * 1.4
		sp.create_tween().tween_property(sp, "modulate", Color.WHITE, 0.42)
		_halo(sp.position.x, sp.position.y - 60, sp.position.y + 5)
		Sfx.play("singing-stone", 1.0, pow(2.0, DETUNE[note] / 1200.0), 0)
		if say:
			Hud.toast(Story.text("dungeon.stone_sings", {"note": Story.texts("dungeon.stone_notes")[note]}), 900)

## A round light over a stone that has just sung.
func _halo(x: float, y: float, depth: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, depth)
	g.material = Fight.glow_material()
	var ring := Node2D.new()
	ring.use_parent_material = true
	ring.position = Vector2(0, y - depth)
	ring.draw.connect(func() -> void: ring.draw_circle(Vector2.ZERO, 110.0, Color(1.0, 0.949, 0.627, 0.3)))
	g.add_child(ring)
	_sorted.add_child(g)
	var tw := g.create_tween().set_parallel()
	tw.tween_property(ring, "modulate:a", 0.0, 0.52)
	tw.tween_property(ring, "scale", Vector2(1.5, 1.5), 0.52)
	tw.chain().tween_callback(g.queue_free)

## The tune the water wants now, [] when it has had them all.
func _tune() -> Array:
	var tunes := _list("stones")
	return tunes[int(_st["round"])] if int(_st["round"]) < tunes.size() else []

## Lumi's lantern: light the stone the tune wants next.
func hint_stone() -> void:
	var tune := _tune()
	if not tune.is_empty():
		_ring(int(tune[_progress]), false)

func _play_tune() -> void:
	var tune := _tune()
	if tune.is_empty() or _playing:
		return
	_playing = true
	_progress = 0
	Hud.toast(Story.text("dungeon.tune", {"n": tune.size()}), 1600)
	for i in tune.size():
		Fight.later(self, 0.9 + i * 0.75, _ring.bind(int(tune[i]), false))
	Fight.later(self, 0.9 + tune.size() * 0.75, func() -> void: _playing = false)

func _strike_stone(note: int) -> void:
	if _list("stones").is_empty() or _playing:
		return
	_ring(note)
	var tune := _tune()
	if tune.is_empty():
		return
	if int(tune[_progress]) != note:
		_progress = 0
		Fight.later(self, 0.7, func() -> void: Hud.toast(Story.text("dungeon.tune_wrong"), 1600))
		return
	_progress += 1
	if _progress < tune.size():
		return
	_progress = 0
	_st["round"] = int(_st["round"]) + 1
	if not _tune().is_empty():
		Fight.later(self, 0.7, func() -> void: Hud.toast(Story.text("dungeon.tune_longer"), 2200))
		return
	Fight.tell(self, func() -> Variant: return await Tale.stones_solved(), func(_out: Variant) -> void: _goal())

# ---------------- water ----------------
func _turn(v: Dictionary) -> void:
	var pools: String = v["pools"]
	var rose := 0
	for c in pools:
		_st["pools"][c] = not _st["pools"].get(c, false)
		if _st["pools"][c]:
			rose += 1
	_ground.refresh_all()
	v["sprite"].flip_h = not v["sprite"].flip_h
	Sfx.play("lever")
	var fell := pools.length() - rose
	var how := "dungeon.valve_swap" if rose and fell else ("dungeon.valve_fill" if rose else "dungeon.valve_drain")
	Hud.toast(Story.text(how), 2000)
	Sfx.play("sluice-open" if rose else "sluice-close")
	Sfx.play("canal-fill" if rose else "canal-drain", 0.8)
	shake(0.14, 3.0)

## A basin runs dry for as long as she stays down here.
func drain(pool: String) -> void:
	_st["pools"][pool] = false
	_ground.refresh_all()
	Sfx.play("canal-drain", 0.8)

# ---------------- one chain, two gates: whichever was up comes down ----------------
func _turn_winch() -> void:
	_st["winch"] = 0 if _st["winch"] else 1
	Sfx.play("gate-slide")
	Sfx.play("portcullis-up", 0.7)
	Fight.later(self, 0.35, func() -> void: Sfx.play("portcullis-down", 0.7))
	shake(0.14, 4.0)
	for w in _winches:
		w["sprite"].texture = Tex.tex("st-dungeon-fittings-3-winch-" + ("down" if _st["winch"] else "up"))
	for g in _gates:
		var open: bool = g["side"] == int(_st["winch"])
		g["shut"].visible = not open
		g["open"].visible = open
	if not G.flag("winch_seen"):
		G.set_flag("winch_seen")
		tell(func() -> Variant: return await Story.scene("underkeep.winch"))
	else:
		_bark(Story.nth("bark.arabella.keep", 0))

## A piece of story with the fight held still: happenings.gd.
func tell(_story: Callable, _after := Callable()) -> void:
	pass

# ---------------- roots ----------------
## Cut every knot of roots within reach of a point.
func _cut_roots(x: float, y: float, reach: float) -> void:
	for b: Dictionary in _barriers.duplicate():
		if Vector2((b["x"] + 0.5) * TW - x, (b["y"] + 0.5) * TH - y).length() > reach:
			continue
		b["sprite"].queue_free()
		_art2("root-cut", b["x"], b["y"], true)
		_solid.erase(b["y"] * _w + b["x"])
		G.set_flag("cut_%s_%d_%d" % [room_id, b["x"], b["y"]])
		_barriers.erase(b)
		Sfx.play("cut-weed")
		Sfx.play("root-cut", 0.8)

# ---------------- chests ----------------
func _open_chest(c: Dictionary) -> void:
	if c["mimic"] == "shut":
		await _bitten(c)
		if not is_inside_tree():
			return
	if c["sprite"]:
		Sfx.play("strongbox" if c["tex"] == "strongbox-shut" else "chest")
	if c["tex"] == "":
		Sfx.play("chest-wood", 0.8)
	elif c["tex"].contains("gilt"):
		Sfx.play("chest-gilt", 0.9)
	var honest: bool = c["mimic"] == ""
	Fight.tell(self, func() -> Variant: return await c["open"].call(), func(_out: Variant) -> void:
		_goal()
		# A word about the box itself: timber or iron-bound.
		var box: String = (c["label"] + c["tex"]).to_lower()
		if honest and (box.contains("chest") or box.contains("strongbox")):
			Barks.shout("bark.arabella.chest", (2 if c["tex"].begins_with("strongbox") else 0) + randi() % 2, 1200))

## It bites, she says what she thinks of that, and it gives up what it swallowed.
func _bitten(c: Dictionary) -> void:
	c["mimic"] = "bitten"
	c["sprite"].texture = Tex.tex("st-chests-chest-mimic-open")
	Sfx.play("mimic-bite", 0.9)
	shake(0.16, 6.0)
	G.s["hp"] = maxi(1, int(G.s["hp"]) - 3)
	event("player-hurt", 3)
	_bark(Story.any_of("bark.arabella.mimic"))
	await get_tree().create_timer(0.7).timeout
	if not is_inside_tree():
		return
	var got := 15 + randi() % 6 * 5
	G.s["dew"] += got
	c["hungry"] = true
	_mimic_till = INF
	Hud.toast(Story.text("dungeon.mimic_eyes" if not G.s["basket"].is_empty() else "dungeon.mimic_sulks", {"got": got}), 3600)

## happenings.gd: what the room does when something in it reports.
func event(_what: String, _arg: Variant = null) -> void:
	pass

## Feeding a mimic: it swallows one of the dish in hand and, after some chewing, gives back the next dish up the table
## (by how much it restores), whether or not she knows the recipe; fed the best there is, it gives two of the same.
## Once a mimic, then it shuts and goes.
func _feed_mimic(c: Dictionary) -> void:
	var s := G.s
	if not c["hungry"] or int(s["bslot"]) >= s["basket"].size():
		return
	c["hungry"] = false
	G.locked += 1
	var worth := func(id: String) -> float:
		var d: Dictionary = Defs.DISHES[id]
		return minf(40, float(d.get("heal", 0))) + float(d.get("vigor", 0)) + (12 if d.get("buff") else 0)
	var ladder: Array = Defs.DISHES.keys().filter(func(id: String) -> bool: return Defs.DISHES[id].get("kind", "") != "throw")
	var order := ladder.duplicate()   # dishes worth the same keep the order of the table
	ladder.sort_custom(func(a: String, b: String) -> bool:
		return worth.call(a) < worth.call(b) if worth.call(a) != worth.call(b) else order.find(a) < order.find(b))
	var fed: String = s["basket"][int(s["bslot"])]["id"]
	var at := ladder.find(fed)
	var back: String = ladder[ladder.size() / 2] if at < 0 else ladder[mini(ladder.size() - 1, at + 1 + randi() % 2)]
	var n := 2 if back == fed else 1
	G.take_from(s["basket"], int(s["bslot"]))
	Sfx.play("mimic-bite", 0.5)
	var sp: Sprite2D = c["sprite"]
	sp.texture = Tex.tex(MIMIC)
	var chew := sp.create_tween().set_loops(4)
	var tall := sp.scale.y
	chew.tween_property(sp, "scale:y", tall * 0.88, 0.16)
	chew.tween_property(sp, "scale:y", tall, 0.16)
	await get_tree().create_timer(1.3).timeout
	G.locked = maxi(0, G.locked - 1)
	# what it gives goes into the basket, or into the pantry when the basket is full
	var put := func(list: Array) -> bool:
		for k: Dictionary in list:
			if k["id"] == back:
				k["n"] += n
				return true
		return false
	if not put.call(s["basket"]):
		if s["basket"].size() < int(s["basketSlots"]):
			s["basket"].append({"id": back, "n": n, "made": s["day"]})
		elif not put.call(s["pantry"]):
			s["pantry"].append({"id": back, "n": n, "made": s["day"]})
	if not is_inside_tree():
		return
	sp.texture = Tex.tex("st-chests-chest-mimic-open")
	Sfx.play("pickup")
	Hud.toast(Story.text("dungeon.mimic_twice" if n > 1 else "dungeon.mimic_better", {"fed": Lang.t(Defs.DISHES[fed]["name"]), "back": Lang.t(Defs.DISHES[back]["name"])}), 3400)
	_bark(Story.any_of("bark.arabella.mimic-fed"))
	_mimic_till = _clock + 2.2

## One room in five has a chest today that was not there yesterday: the same box as any other but for the eye in the keyhole.
## It stands in open floor, never in a doorway, and is gone for the day once it has bitten.
func _mimic_today() -> void:
	var spawns := _list("spawns")
	var key := "mimic_" + room_id
	var day := int(G.s["day"])
	var salt := _salt(3, 991)
	if _def.get("boss") or _def.get("sealed") or spawns.is_empty() or room_id == "rootway-1" or int(G.s["seen"].get(key, 0)) == day or G.day_roll(day, salt) > 0.2:
		return
	var at: Array = entry if entry.size() == 2 else [_w / 2, _h - 2]
	var open_cells: Array = []
	for y in range(3, _h - 3):
		for x in range(2, _w - 2):
			if Vector2(x - at[0], y - at[1]).length() <= 3 or spawns.any(func(s: Array) -> bool: return s[1] == x and s[2] == y) or _reserved(x, y):
				continue
			var clear := true
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if blocked_px((x + dx + 0.5) * TW, (y + dy + 0.5) * TH):
						clear = false
			if clear:
				open_cells.append([x, y])
	if open_cells.is_empty():
		return
	var spot: Array = open_cells[int(G.day_roll(day, salt + 1) * open_cells.size())]
	_place_thing({"kind": "chest", "x": spot[0], "y": spot[1], "tex": MIMIC, "label": "Open the chest",
		"when": func() -> bool: return int(G.s["seen"].get(key, 0)) != int(G.s["day"]) or _clock < _mimic_till,
		"open": func() -> void:
			G.s["seen"][key] = int(G.s["day"])
			_mimic_till = maxf(_mimic_till, _clock + 2.6)   # (a hungry one has already been told to stay)
			_solid.erase(spot[1] * _w + spot[0])})
