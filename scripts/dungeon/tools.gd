class_name DungeonTools
extends DungeonPuzzles
## Her farm tools underground, and what they work on.
## The seed pouch (found in the Rootway): a seed on soft soil grows a vine, which bridges a gap or weighs down a plate; two vines at a
## time, a third lets the oldest go. The deep can (found in the Sunken Grotto): water turns a wheel for a while, fills a basin until it
## has run out, puts out pale flames and wakes dry roots.
## And what a fairy opens for her on the side: Ember a cracked wall, Pip living roots, Bramble a way over deep water, Lumi a floor nobody
## else can see.
##
## Letters in a room's plan: o a pit; p floor that falls in once the room's "falls" flag is set; ~ deep water that never drains;
## l the floor only Lumi's lantern shows.
## Things in data/rooms.json:
##   soil { x, y, to: [x, y] }   grows over the empty cells from beside the soil as far as `to`
##   soil { x, y, plate: true }  grows on a plate and holds it down
##   soil { x, y, climb: flag }  grows up a shaft and stays for good; the flag is set
##   dryroot { x, y, to }        the same with water, until she goes back up
##   wheel, timed { x, y }       water on the wheel lifts the grates called "timed"
##   basin { x, y }              a plate that wants water
##   flame { x, y, after: flag } bars the way until it is put out ("after": it is not there before that flag)
##   cracked, live, blight { x, y }   Ember's wall, Pip's roots, and roots that only the Blightcap's end will loosen
##   grate { x, y, flag }        open for good once the flag is set
##   lock { x, y }               the look of a way out while it is shut (a door); trapdoor: the same in the floor, shut or open
## A room may also say: keeps: "open" (its plate doors stay open once opened) or [x, y, w, h] (once she has got as far as that patch);
## sealed: true (nobody leaves before the first fight here is won); falls: flag; start: [x, y] (where she stands when no door is given).

const VINES := 2                ## vines the pouch feeds at a time
const THROW := 3.7              ## how far a seed flies, in squares
const POUR := 5                 ## water a pour takes out of the can
const WHEEL_TIME := 7.5         ## seconds a wheel holds a grate up
const BASIN_TIME := 15.0        ## seconds a basin stays full
const ICE_TIME := 12.0          ## seconds Bramble's ice lasts
const PIT := "op"
const EMPTY := Color("0a0612")

var _soils: Array = []
var _dry_roots: Array = []
var _wheels: Array = []
var _timed: Array = []
var _basins: Array = []
var _flames: Array = []
var _stuck: Array = []          # cracked walls, living roots, blighted roots: { kind, x, y, sprite }
var _grates: Array = []
var _locks: Array = []
var _spans: Dictionary = {}     # empty cells with something to walk on: cell -> "vine" or "ice"
var _vine_art: Dictionary = {}  # which vine -> its pictures
var _ice: Dictionary = {}       # cell -> seconds left
var _pits: Node2D
var _marks: Node2D              # where the seed or the water would go
var _hidden: Node2D             # Lumi's floor
var _seed_rest := 0.0
var _safe := Vector2.ZERO       # the last firm ground under her
var _seal_was := false
var _floor_there := false       # the floor that will fall in still holds

# ---------------- the plan ----------------
## Nothing to stand on here, and nothing over it?
func _empty(x: int, y: int) -> bool:
	return _void(x, y) and not _spans.has(Vector2i(x, y))

func _void(x: int, y: int) -> bool:
	var c := _ch(x, y)
	if c == "o" or c == "~":
		return true
	if c == "p":
		return bool(G.flag(str(_def.get("falls", ""))))
	if c == "l":
		return not (friend != null and friend.id == "lumi")
	return false

func _is_water(c: Vector2i) -> bool:
	var s := _ch(c.x, c.y)
	return s == "~" or s == "w" or s == "l" or _is_pool(s)

func _shut_cell(x: int, y: int) -> bool:
	if super(x, y) or _empty(x, y):
		return true
	for f in _flames:
		if f["x"] == x and f["y"] == y and _burns(f):
			return true
	for g in _timed:
		if g["x"] == x and g["y"] == y and not g["up"]:
			return true
	for g in _grates:
		if g["x"] == x and g["y"] == y and not G.flag(g["flag"]):
			return true
	return false

## The first fight in this room is not over, and the way back is shut meanwhile.
func _sealed() -> bool:
	return bool(_def.get("sealed", false)) and not G.flag("clear_" + room_id) and not enemies.is_empty()

func _need(exit: Dictionary) -> String:
	if _sealed():
		return Story.text("dungeon.sealed")
	return super(exit)

func _ground_over(x: int, y: int) -> int:
	if _ice.has(Vector2i(x, y)):
		return ICE
	return DEEP if _ch(x, y) in ["~", "l"] else -1

func surface(x: float, y: float) -> String:
	var over: Variant = _spans.get(Vector2i(int(floor(x / TW)), int(floor(y / TH))))
	return "snow" if over == "ice" else super(x, y)

func _reserved(x: int, y: int) -> bool:
	if _ch(x, y) == "p":
		return true
	for list: Array in [_soils, _dry_roots, _basins, _plates]:
		for t: Dictionary in list:
			if t["x"] == x and t["y"] == y:
				return true
	return false

# ---------------- putting them in the room ----------------
func _place_thing(t: Dictionary) -> void:
	var x := int(t["x"])
	var y := int(t["y"])
	var cell := y * _w + x
	match str(t["kind"]):
		"soil":
			var s := {"x": x, "y": y, "id": "%d,%d" % [x, y], "to": t.get("to", []), "climb": str(t.get("climb", "")), "plate": bool(t.get("plate", false))}
			_soils.append(s)
			if s["plate"]:
				_plates.append({"x": x, "y": y, "sprite": _art("pressure-plate", x, y, 1.3, true), "soil": s["id"]})
			_draw_soil(s)
		"dryroot":
			var r := {"x": x, "y": y, "id": "%d,%d" % [x, y], "to": t["to"], "sprite": null}
			_dry_roots.append(r)
			r["sprite"] = _art2("blight-root", x, y)
			if r["sprite"]:
				r["sprite"].scale *= 0.72
		"wheel":
			var w := {"x": x, "y": y, "t": 0.0, "sprite": _art("sluice-wheel", x, y, 1.5)}
			_wheels.append(w)
			_solid[cell] = true
		"timed":
			_timed.append({"x": x, "y": y, "up": false, "shut": _art("portcullis-shut", x, y, 1.7), "open": _art("portcullis-raised", x, y, 1.7)})
		"basin":
			var b := {"x": x, "y": y, "t": 0.0, "sprite": _art("seal-socket", x, y, 1.35, true)}
			_basins.append(b)
			_plates.append({"x": x, "y": y, "sprite": b["sprite"], "basin": b})
			_basin_water(b)
		"flame":
			_flames.append({"x": x, "y": y, "after": str(t.get("after", "")), "id": "doused_%s_%d_%d" % [room_id, x, y], "node": _pale_flame(x, y)})
		"cracked", "live", "blight":
			if _loosened(str(t["kind"]), x, y):
				if t["kind"] == "live":
					_art2("root-cut", x, y, true)
				return
			_stuck.append({"kind": str(t["kind"]), "x": x, "y": y, "sprite": _art2({"cracked": "cracked-wall", "live": "root-barrier", "blight": "blight-root"}[t["kind"]], x, y)})
			_solid[cell] = true
		"grate":
			_grates.append({"x": x, "y": y, "flag": str(t["flag"]), "shut": _art("portcullis-shut", x, y, 1.7), "open": _art("portcullis-raised", x, y, 1.7)})
		"lock":
			_locks.append({"x": x, "y": y, "sprite": _art("pressure-door", x, y, 1.5), "open": null})
		"trapdoor":
			_locks.append({"x": x, "y": y, "sprite": _art("trapdoor-shut", x, y, 1.25, true), "open": _art("trapdoor-open", x, y, 1.25, true)})
		_:
			super(t)

func _loosened(kind: String, x: int, y: int) -> bool:
	return bool(G.flag("boss_blightcap")) if kind == "blight" else bool(G.flag("freed_%s_%d_%d" % [room_id, x, y]))

## Called once everything stands in the room.
func _set_up_tools() -> void:
	_pits = Node2D.new()
	_pits.draw.connect(_draw_pits)
	add_child(_pits)
	move_child(_pits, _ground.get_index() + 1)
	_floor_there = _def.get("falls") != null and not G.flag(_def["falls"])
	_marks = Node2D.new()
	_marks.draw.connect(_draw_marks)
	_floor.add_child(_marks)
	if _plan.any(func(row: String) -> bool: return row.contains("l")):
		_hidden = Node2D.new()
		_hidden.draw.connect(_draw_hidden)
		add_child(_hidden)
		move_child(_hidden, _pits.get_index() + 1)
	for key in ["vines", "woken"]:
		if not _st.has(key):
			_st[key] = []
	for s in _soils:
		if s["id"] in _st["vines"] or (s["climb"] != "" and G.flag(s["climb"])):
			_draw_vine(s, false)
	for r in _dry_roots:
		if r["id"] in _st["woken"]:
			_draw_vine(r, false)
			r["sprite"].visible = false
	_respan()

## What there is to walk on over the empty cells just now.
func _respan() -> void:
	_spans.clear()
	for s in _soils:
		if s["id"] in _st["vines"]:
			for c: Vector2i in _over(s):
				_spans[c] = "vine"
	for r in _dry_roots:
		if r["id"] in _st["woken"]:
			for c: Vector2i in _over(r):
				_spans[c] = "vine"
	for c: Vector2i in _ice:
		_spans[c] = "ice"

## The cells a vine from here lies over.
func _over(s: Dictionary) -> Array:
	var out: Array = []
	if s["to"].is_empty():
		return out
	var at := Vector2i(s["x"], s["y"])
	var end := Vector2i(int(s["to"][0]), int(s["to"][1]))
	var way := (end - at).sign()
	while at != end:
		at += way
		out.append(at)
	return out

# ---------------- plates ----------------
func _doors_open() -> bool:
	if _def.get("keeps") and G.flag("open_" + room_id):
		return true
	if _plates.is_empty():
		return false
	return _plates.all(_pressed)

func _pressed(p: Dictionary) -> bool:
	if p.has("soil"):
		return p["soil"] in _st.get("vines", [])
	if p.has("basin"):
		return p["basin"]["t"] > 0
	return _blocks.any(func(b: Dictionary) -> bool: return b["x"] == p["x"] and b["y"] == p["y"])

# ---------------- which tool ----------------
## Next and last tool, as on the farm. On a controller the button also belongs to the bond skill, so there it counts when it is let go
## and the skill has not been called meanwhile: asking a fairy for help never puts the sickle away.
var _turning := 0
func _turn_tools() -> void:
	var n := G.hotbar().size()
	var by := 0
	if Inp.on_pad() and (Inp.held("bond") or Inp.pressed("wrath")):
		_turning = -1   # until both buttons are up
	elif _turning < 0:
		if not Inp.held("next"):
			_turning = 0
	elif Inp.pressed("next"):
		if Inp.on_pad():
			_turning = 1
		else:
			by = 1
	elif Inp.pressed("prev"):
		by = -1
	elif _turning > 0 and not Inp.held("next"):
		by = 1
		_turning = 0
	var slot := posmod(int(G.s["slot"]) + by, n)
	if Inp.digit and Inp.digit <= n:
		slot = Inp.digit - 1
	if slot != int(G.s["slot"]):
		G.s["slot"] = slot
		Sfx.play("ui-tool", 0.5)

## The tool button with anything but the sickle in hand.
func _use_tool(id: String) -> void:
	match id:
		"pouch": _throw_seed()
		"can": _pour()

# ---------------- the seed pouch ----------------
## Is anything in the way of a seed between her and a point? (Pits and water are not.)
func _clear_flight(to: Vector2) -> bool:
	var from := Vector2(player.px, player.py - 20)
	var steps := maxi(1, int(from.distance_to(to) / 24.0))
	for i in range(1, steps):
		var p := from.lerp(to, float(i) / steps)
		var x := int(floor(p.x / TW))
		var y := int(floor(p.y / TH))
		if not _empty(x, y) and Vector2i(x, y) != Vector2i(int(floor(to.x / TW)), int(floor(to.y / TH))) and _blocked_cell(x, y):
			return false
	return true

## Where a seed thrown now would land: { at, soil } or { at, foe } or { at }.
func _seed_aim() -> Dictionary:
	var d := player.dir()
	var unit := TW if d.x else TH
	var from := Vector2(player.px, player.py - 20)
	var best := {}
	var near := THROW
	for s in _soils:
		var c := _centre(s["x"], s["y"], 0.55)
		var off := c - from
		var ahead := off.dot(d) / unit
		var beside := absf(off.x) / TW if d.y else absf(off.y) / TH
		if ahead > -0.45 and ahead < near and beside < 0.62 and _clear_flight(c):
			near = ahead
			best = {"at": c, "soil": s}
	for e: Enemy in enemies:
		var off := Vector2(e.x, e.y - 20) - from
		var ahead := off.dot(d) / unit
		var beside := absf(off.x) if d.y else absf(off.y)
		if not e.dead and ahead > 0 and ahead < near and beside < (130.0 if e is Boss else 62.0) and _clear_flight(Vector2(e.x, e.y - 20)):
			near = ahead
			best = {"at": Vector2(e.x, e.y - (150 if e is Boss else 50)), "foe": e}
	if best.is_empty():
		var far := from
		for i in range(1, int(THROW * 4)):
			var p := from + d * unit * i / 4.0
			if not _clear_flight(p) or (_blocked_cell(int(floor(p.x / TW)), int(floor(p.y / TH))) and not _empty(int(floor(p.x / TW)), int(floor(p.y / TH)))):
				break
			far = p
		best = {"at": far}
	return best

func _throw_seed() -> void:
	if _seed_rest > 0 or not player.act(0.24, "swing-2", func() -> void: pass):
		return
	_seed_rest = 0.55
	var aim := _seed_aim()
	Sfx.play("sow-row", 0.7)
	var from := Vector2(player.px, player.py - 74)
	var to: Vector2 = aim["at"]
	var seed_ := Fight.picture(self, "st-ui-icons-2-sprout", from.x, from.y, 34, 34, player.py + 6)
	if seed_ == null:
		_seed_lands(aim)
		return
	var holder: Node2D = seed_.get_parent()
	var tw := holder.create_tween()
	var long := clampf(from.distance_to(to) / 1500.0, 0.09, 0.3)
	tw.tween_method(func(k: float) -> void:
		var at := from.lerp(to, k)
		holder.position = Vector2(at.x, maxf(at.y, player.py + 6))
		seed_.position.y = at.y - holder.position.y - sin(k * PI) * 46.0
		seed_.rotation = k * 7.0, 0.0, 1.0, long)
	tw.tween_callback(func() -> void:
		holder.queue_free()
		_seed_lands(aim))

func _seed_lands(aim: Dictionary) -> void:
	var at: Vector2 = aim["at"]
	if aim.has("soil"):
		_grow(aim["soil"])
		return
	var foe: Variant = aim.get("foe")
	if foe != null and is_instance_valid(foe) and not foe.dead:
		_seed_rest = 1.5
		if foe is Boss:
			if foe.seeded():
				Hud.toast(Story.text("dungeon.boss_seeded"), 1500)
				shake(0.2, 7.0)
			else:
				Sfx.play("plant", 0.5)
			return
		foe.root(2.4, "rooted")
		Fight.effect(self, "st-fx-vines", foe.x, foe.y - 40, {"size": 210.0, "depth": foe.y + 3, "alpha": 0.95, "grow": 1.2, "delay": 0.4, "time": 0.4})
		return
	if _empty(int(floor(at.x / TW)), int(floor(at.y / TH))):
		if _is_water(Vector2i(int(floor(at.x / TW)), int(floor(at.y / TH)))):
			Sfx.play("pond-plop", 0.6)
		return   # gone
	Sfx.play("plant", 0.4)
	Fight.effect(self, "st-fx-earth", at.x, at.y, {"size": 80.0, "depth": at.y + 2, "alpha": 0.7, "time": 0.3})

## A seed has fallen on soft soil.
func _grow(s: Dictionary) -> void:
	Sfx.play("grow")
	if s["climb"] != "":
		if G.flag(s["climb"]):
			return
		G.set_flag(s["climb"])
		Sfx.play("skill-pip", 0.7)
		Sfx.play("puzzle-solved", 0.8)
		_draw_vine(s, true)
		_goal()
		return
	var vines: Array = _st["vines"]
	var after := _fed(vines, s["id"])
	if s["id"] in vines:
		_st["vines"] = after
		for sp: Node2D in _vine_art.get(s["id"], []):
			sp.modulate = Color(1.7, 1.9, 1.3)
			sp.create_tween().tween_property(sp, "modulate", Color.WHITE, 0.5)
		return
	for id: String in vines.duplicate():
		if not id in after:
			_wither(id)
	vines.append(s["id"])
	Sfx.play("root-on", 0.8)
	_draw_vine(s, true)
	_respan()
	_check_doors()

## The vines there are, oldest first, once this soil has had a seed: fed again a vine is the youngest once more; and when there are
## too many, the oldest that nobody stands on goes.
func _fed(vines: Array, id: String) -> Array:
	var out := vines.filter(func(v: String) -> bool: return v != id)
	while out.size() >= VINES:
		var oldest := out.find_custom(func(v: String) -> bool: return not _stood_on(v))
		if oldest < 0:
			break
		out.remove_at(oldest)
	out.append(id)
	return out

func _soil_of(id: String) -> Dictionary:
	for s in _soils:
		if s["id"] == id:
			return s
	return {}

func _stood_on(id: String) -> bool:
	return Vector2i(int(floor(player.px / TW)), int(floor(player.py / TH))) in _over(_soil_of(id))

## A vine lets go: whatever walks on it falls, and a plate comes up.
func _wither(id: String) -> void:
	_st["vines"].erase(id)
	for sp: Node2D in _vine_art.get(id, []):
		var tw := sp.create_tween()
		tw.tween_property(sp, "modulate", Color(0.62, 0.5, 0.42, 0.0), 0.5)
		tw.tween_callback(sp.queue_free)
	_vine_art.erase(id)
	Sfx.play("root-snap", 0.7)
	if not G.flag("told_vines"):
		G.set_flag("told_vines")
		Hud.toast(Story.text("dungeon.vine_lets_go"), 2500)
	_respan()
	_after_a_fall()
	_check_doors()

## Creatures, friends and crystals left standing on nothing.
func _after_a_fall() -> void:
	for e: Enemy in enemies.duplicate():
		if not e.dead and not e is Boss and _empty(int(floor(e.x / TW)), int(floor(e.y / TH))):
			_swallow_foe(e)
	if friend and _empty(int(floor(friend.x / TW)), int(floor(friend.y / TH))):
		friend._beside(player.px, player.py)
	for b in _blocks:   # a crystal is back where it began, as after a blow
		if _empty(b["x"], b["y"]):
			_send_home(b)

func _swallow_foe(e: Enemy) -> void:
	var c := Vector2i(int(floor(e.x / TW)), int(floor(e.y / TH)))
	Sfx.play("pond-plop" if _is_water(c) else "panel-fall", 0.7)
	e.asleep = false
	e.armoured = false
	if e.mode == "dazed":
		e.mode = "idle"
	if e.hit(9999, Vector2(e.x, e.y), 0) and G.add_xp(e.stats["xp"]):
		event("level-up", null)
	Fight.effect(self, "st-fx-water" if _is_water(c) else "st-fx-2-dark-patch", e.x, e.y - 10, {"size": 150.0, "depth": e.y + 2, "alpha": 0.8, "time": 0.4})

## A heavy blow has thrown a creature against something: over an edge, if that something is an edge. (scripts/enemy.gd asks.)
func gulps(e: Enemy, way: Vector2) -> bool:
	if Enemy.is_elite(e.kind) or e.spare or _rescuing():
		return false
	var c := Vector2i(int(floor((e.x + way.x * TW * 0.6) / TW)), int(floor((e.y - 6 + way.y * TH * 0.6) / TH)))
	if not _empty(c.x, c.y):
		return false
	e.x += way.x * TW * 0.55
	e.y += way.y * TH * 0.55
	e.position = Vector2(e.x, e.y)
	_swallow_foe(e)
	return true

func _rescuing() -> bool:
	return false

# ---------------- the deep can ----------------
func _pour() -> void:
	if player.busy():
		return
	var c := _facing()
	var here := Vector2i(int(floor(player.px / TW)), int(floor((player.py - 12) / TH)))
	# with too little for a pour, water at hand always fills it, whatever stands near that could do with some
	if (_is_water(c) and not _wants_water(c)) or (G.s["can"] < POUR and (_is_water(c) or _is_water(here))):
		if G.s["can"] < 20:
			player.swing(func(_n: int) -> void:
				G.s["can"] = 20
				Sfx.play("water-refill")
				Hud.toast(Story.text("dungeon.can_filled"), 900), "water")
		return
	if G.s["can"] < POUR:
		Sfx.play("ui-error")
		Hud.toast(Story.text("dungeon.can_empty"), 1400)
		return
	player.swing(func(_n: int) -> void:
		G.s["can"] -= POUR
		Sfx.play("water-can")
		_wet(c), "water")

## Is there something at that spot that water does anything to? (It is in the picture's middle that she sees it, so half a square off will do.)
func _wants_water(c: Vector2i) -> bool:
	for f in _flames:
		if _burns(f) and _next_to(f, c):
			return true
	for list: Array in [_wheels, _basins]:
		for t: Dictionary in list:
			if _next_to(t, c):
				return true
	for r in _dry_roots:
		if _next_to(r, c) and not r["id"] in _st["woken"]:
			return true
	return enemies.any(func(e: Enemy) -> bool: return not e.dead and Vector2(e.x - (c.x + 0.5) * TW, e.y - (c.y + 0.6) * TH).length() < (250.0 if e is Boss else 110.0))

func _next_to(t: Dictionary, c: Vector2i) -> bool:
	if t["x"] == c.x and t["y"] == c.y:
		return true
	var to := _centre(t["x"], t["y"], 0.6) - Vector2(player.px, player.py - 12)
	return to.length() < 175.0 and to.normalized().dot(player.dir()) > 0.72

func _wet(c: Vector2i) -> void:
	var at := _centre(c.x, c.y, 0.5)
	Fight.effect(self, "st-fx-water", at.x, at.y - 20, {"size": 190.0, "depth": at.y + 40, "alpha": 0.95, "grow": 1.2, "delay": 0.1, "time": 0.35})
	for f in _flames:
		if _burns(f) and _next_to(f, c):
			_douse(f)
	for w in _wheels:
		if _next_to(w, c):
			_turn_wheel(w)
	for b in _basins:
		if _next_to(b, c):
			b["t"] = BASIN_TIME
			Sfx.play("reservoir-fill", 0.7)
			_check_doors()
	for r in _dry_roots:
		if _next_to(r, c) and not r["id"] in _st["woken"]:
			_wake_root(r)
	for e: Enemy in enemies.duplicate():
		if e.dead or Vector2(e.x - at.x, e.y - at.y).length() >= (260.0 if e is Boss else 120.0):
			continue
		if e is Boss:
			if e.drenched():
				Hud.toast(Story.text("dungeon.boss_drenched"), 1500)
			continue
		if e.hit(maxi(1, Fight.sickle_power() / 2), Vector2(player.px, player.py), 260.0, "water") and G.add_xp(e.stats["xp"]):
			event("level-up", null)

func _burns(f: Dictionary) -> bool:
	return (f["after"] == "" or bool(G.flag(f["after"]))) and not G.flag(f["id"])

func _douse(f: Dictionary) -> void:
	G.set_flag(f["id"])
	Sfx.play("freeze-shatter", 0.3)
	Sfx.play("burn", 0.6)
	var at := _centre(f["x"], f["y"])
	Fight.effect(self, "st-fx-2-steam", at.x, at.y - 60, {"size": 200.0, "depth": at.y + 4, "alpha": 0.9, "rise": 60.0, "grow": 1.3, "time": 0.8})
	_goal()

func _turn_wheel(w: Dictionary) -> void:
	w["t"] = WHEEL_TIME
	Sfx.play("mill-turn", 0.8)
	Sfx.play("portcullis-rise", 0.7)

func _wake_root(r: Dictionary) -> void:
	_st["woken"].append(r["id"])
	Sfx.play("grow")
	Sfx.play("root-on", 0.8)
	r["sprite"].visible = false
	_draw_vine(r, true)
	_respan()

# ---------------- what a fairy opens for her ----------------
## What the talk button offers with a fairy's help, or {}.
func _tool_target() -> Dictionary:
	var with := friend.id if friend else ""
	for t in _stuck:
		if t["kind"] == "cracked" and with == "ember" and _by(t, 165):
			return {"label": "Let Ember at the wall", "run": _free.bind(t)}
		if t["kind"] == "live" and with == "pip" and _by(t, 165):
			return {"label": "Let Pip talk to the roots", "run": _free.bind(t)}
	if with == "bramble" and not _ice_ahead().is_empty():
		return {"label": "Let Bramble freeze the water", "run": _freeze_ahead}
	return {}

## What there is to look at here, when nothing better is near, or {}.
func _tool_look() -> Dictionary:
	for t in _stuck:
		if _by(t, 165):
			return {"label": "Look at the wall" if t["kind"] == "cracked" else "Look at the roots",
				"run": Story.tell.bind({"cracked": "dungeon.cracked_wall", "live": "dungeon.live_roots", "blight": "dungeon.blight_roots"}[t["kind"]])}
	for f in _flames:
		if _burns(f) and not G.flag("has_deep_can") and _by(f, 190):
			return {"label": "Look at the flame", "run": Story.tell.bind("dungeon.pale_flame")}
	for g in _grates:
		if not G.flag(g["flag"]) and _by(g):
			return {"label": "Look at the portcullis", "run": Story.tell.bind("dungeon.grate")}
	return {}

func _free(t: Dictionary) -> void:
	if not t in _stuck:
		return
	_stuck.erase(t)
	G.set_flag("freed_%s_%d_%d" % [room_id, t["x"], t["y"]])
	var at := _centre(t["x"], t["y"])
	if friend:
		friend._side = "left" if at.x < friend.x else "right"
		friend._swing_t = 0.0
		friend._struck = true
		friend.say(0)
	if t["kind"] == "cracked":
		Sfx.play("skill-ember", 0.8)
		Sfx.play("break-rock")
		shake(0.25, 9.0)
		Fight.effect(self, "st-fx-shockwave", at.x, at.y - 40, {"size": 300.0, "depth": at.y + 4, "alpha": 0.95, "grow": 1.3, "time": 0.45})
		Fight.effect(self, "st-fx-earth", at.x, at.y - 30, {"size": 230.0, "depth": at.y + 5, "alpha": 0.95, "delay": 0.15, "time": 0.6})
	else:
		Sfx.play("skill-pip", 0.8)
		Sfx.play("root-cut", 0.6)
		Fight.effect(self, "st-fx-vines", at.x, at.y - 40, {"size": 260.0, "depth": at.y + 4, "alpha": 0.95, "grow": 1.2, "time": 0.6})
		_art2("root-cut", t["x"], t["y"], true)
	var sp: Sprite2D = t["sprite"]
	if sp:
		var tw := sp.create_tween()
		tw.tween_property(sp, "modulate:a", 0.0, 0.25)
		tw.tween_callback(sp.queue_free)
	_solid.erase(t["y"] * _w + t["x"])
	Fight.later(self, 0.5, func() -> void: Sfx.play("puzzle-solved", 0.7))

## Her bond skill does it too, for whatever is near.
func _bond_work(did: String, by: Companion) -> void:
	for t in _stuck.duplicate():
		var at := Vector2((t["x"] + 0.5) * TW, (t["y"] + 0.5) * TH)
		var far := minf(at.distance_to(Vector2(by.x, by.y)), at.distance_to(Vector2(player.px, player.py)))
		if (did == "shatter" and t["kind"] == "cracked" and far < 430) or (did == "root" and t["kind"] == "live" and far < 430):
			_free(t)
	if did == "freeze" and not _ice_ahead().is_empty():
		_freeze_ahead()

## The water cells in front of her that Bramble can freeze: up to four, with ground on the far side.
func _ice_ahead() -> Array:
	var d := Vector2i(player.dir())
	var c := _facing()
	var out: Array = []
	while out.size() < 5 and _ch(c.x, c.y) == "~":
		out.append(c)
		c += d
	if out.is_empty() or out.size() > 4 or _blocked_cell(c.x, c.y) or out.all(func(w: Vector2i) -> bool: return _ice.get(w, 0.0) > ICE_TIME * 0.5):
		return []
	return out

func _freeze_ahead() -> void:
	Sfx.play("skill-bramble", 0.8)
	Sfx.play("freeze")
	if friend:
		friend._swing_t = 0.0
		friend._struck = true
		friend.say(0)
	for c: Vector2i in _ice_ahead():
		_ice[c] = ICE_TIME
		var at := _centre(c.x, c.y, 0.5)
		Fight.effect(self, "st-fx-ice", at.x, at.y - 20, {"size": 170.0, "depth": at.y + 20, "alpha": 0.9, "delay": 0.1, "time": 0.5})
	_respan()
	_ground.refresh_all()

func _tick_ice(dt: float) -> void:
	if _ice.is_empty():
		return
	var on := Vector2i(int(floor(player.px / TW)), int(floor(player.py / TH)))
	if _ice.has(on):
		for c: Vector2i in _ice:
			_ice[c] = maxf(_ice[c], 1.5)   # it does not melt from under her
	var gone := false
	for c: Vector2i in _ice.keys():
		_ice[c] -= dt
		if _ice[c] <= 0:
			_ice.erase(c)
			gone = true
	if gone:
		Sfx.play("freeze-shatter", 0.4)
		_respan()
		_ground.refresh_all()
		_after_a_fall()

# ---------------- every frame ----------------
func _tick_tools(dt: float) -> void:
	_seed_rest = maxf(0.0, _seed_rest - dt)
	var held := G.locked > 0
	if not held:
		_tick_ice(dt)
	# wheels and the grates they hold
	var turning := false
	for w in _wheels:
		if not held:
			w["t"] = maxf(0.0, w["t"] - dt)
		turning = turning or w["t"] > 0
		if w["sprite"]:
			w["sprite"].rotation = sin(_clock * 9.0) * 0.035 if w["t"] > 0 else 0.0
	for g in _timed:
		var in_it: bool = int(floor(player.px / TW)) == g["x"] and int(floor(player.py / TH)) == g["y"]
		var up: bool = turning or (g["up"] and in_it)
		if up != g["up"]:
			g["up"] = up
			if not up:
				Sfx.play("portcullis-drop", 0.7)
				shake(0.1, 3.0)
		g["shut"].visible = not up
		g["open"].visible = up
		g["open"].modulate.a = 0.9 if not turning or _wheels.any(func(w: Dictionary) -> bool: return w["t"] > 2.0) or fmod(_clock, 0.3) < 0.15 else 0.55
	for b in _basins:
		if b["t"] > 0 and not held:
			b["t"] -= dt
			if b["t"] <= 0:
				b["t"] = 0.0
				Sfx.play("canal-drain", 0.5)
				_check_doors()
		b["water"].queue_redraw()
	for f in _flames:
		f["node"].visible = _burns(f)
	for g in _grates:
		var open := bool(G.flag(g["flag"]))
		g["shut"].visible = not open
		g["open"].visible = open
	for l in _locks:
		var shut := _need(_exit_at(l["x"], l["y"])) != ""
		l["sprite"].visible = shut
		if l["open"]:
			l["open"].visible = not shut
	if _def.get("falls") and _floor_there and G.flag(_def["falls"]):
		_floor_there = false
		floor_falls()
	_tick_seal()
	_tick_keeps()
	_tick_footing()
	_marks.queue_redraw()
	if _hidden:
		_hidden.queue_redraw()

## The doors drop when the fight in a sealed room begins, and go up when it is won.
var _bars: Array = []
func _tick_seal() -> void:
	var shut := _sealed()
	if shut == _seal_was:
		return
	_seal_was = shut
	if shut:
		for y in _h:
			for x in _w:
				if not _exit_at(x, y).is_empty():
					_bars.append(_art("portcullis-shut", x, y, 1.5))
		Sfx.play("portcullis-drop")
		return
	Sfx.play("portcullis-rise")
	for sp: Sprite2D in _bars:
		sp.queue_free()
	_bars.clear()

func _tick_keeps() -> void:
	var keeps: Variant = _def.get("keeps")
	if not keeps or not _was_open or G.flag("open_" + room_id):
		return
	if keeps is Array:
		var x := int(floor(player.px / TW))
		var y := int(floor(player.py / TH))
		if x < keeps[0] or y < keeps[1] or x >= keeps[0] + keeps[2] or y >= keeps[1] + keeps[3]:
			return
	G.set_flag("open_" + room_id)
	Sfx.play("puzzle-solved", 0.8)
	_goal()

## If the ground goes from under her all the same, she is back where it was firm, a little the worse for it.
func _tick_footing() -> void:
	var x := int(floor(player.px / TW))
	var y := int(floor(player.py / TH))
	if not _empty(x, y):
		if not _spans.has(Vector2i(x, y)) and _ch(x, y) != "l":
			_safe = Vector2(player.px, player.py)
		return
	if _safe == Vector2.ZERO:
		return
	Sfx.play("pond-plop" if _is_water(Vector2i(x, y)) else "panel-fall", 0.8)
	player.px = _safe.x
	player.py = _safe.y
	player.invuln = 1.2
	G.s["hp"] = maxi(1, int(G.s["hp"]) - 2)
	event("player-hurt", 2)

## The floor by the way out goes, the moment the room's flag is set.
func floor_falls() -> void:
	_pits.queue_redraw()
	Sfx.play("break-rock")
	Sfx.play("panel-fall")
	shake(0.5, 10.0)
	for y in _h:
		for x in _w:
			if _ch(x, y) == "p":
				var at := _centre(x, y, 0.5)
				Fight.effect(self, "st-fx-earth", at.x, at.y, {"size": 170.0, "depth": at.y + 40, "alpha": 0.9, "delay": randf() * 0.25, "time": 0.6})
	_after_a_fall()
	Fight.later(self, 0.6, func() -> void: _bark(Story.text("dungeon.floor_falls")))

# ---------------- drawing ----------------
func _is_pit(x: int, y: int) -> bool:
	return PIT.contains(_ch(x, y)) and _void(x, y)

## A pit: the rock face goes down from its upper edge and is lost in the dark.
func _draw_pits() -> void:
	var faces := Tex.tex("dg-walls")
	var row: int = Defs.DUNGEON["walls"].find(_def["set"])
	for y in _h:
		for x in _w:
			if not _is_pit(x, y):
				continue
			var at := Vector2(x * TW, y * TH)
			_pits.draw_rect(Rect2(at, Vector2(TW, TH)), EMPTY)
			var down := 0
			while _is_pit(x, y - down - 1):
				down += 1
			if down > 1 or faces == null:
				continue
			# two squares of rock, darker all the way down
			var shade := func(k: float) -> Color: return Color(0.78, 0.7, 0.86).lerp(EMPTY, clampf(k, 0.0, 1.0))
			var u := (x % 4) * 128.0 / faces.get_width()
			var v := (row * 128.0 + (96.0 if down else 0.0)) / faces.get_height()
			var uv := Vector2(128.0 / faces.get_width(), (32.0 if down else 96.0) / faces.get_height())
			var deep := 40.0 if down else TH
			var a: Color = shade.call(0.18 + down * 0.62)
			var b: Color = shade.call(0.8 + down * 0.2)
			_pits.draw_polygon(PackedVector2Array([at, at + Vector2(TW, 0), at + Vector2(TW, deep), at + Vector2(0, deep)]), PackedColorArray([a, a, b, b]),
				PackedVector2Array([Vector2(u, v), Vector2(u + uv.x, v), Vector2(u + uv.x, v + uv.y), Vector2(u, v + uv.y)]), faces)
	# the broken rim
	for y in _h:
		for x in _w:
			if not _is_pit(x, y):
				continue
			for i in 4:
				var n: Vector2i = N4[i]
				if _is_pit(x + n.x, y + n.y) or _wall(x + n.x, y + n.y):
					continue
				_rim(x, y, i)

## Stones along one edge of a pit: 0 above, 1 right, 2 below, 3 left. The same ones every time.
func _rim(x: int, y: int, side_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = x * 7919 + y * 104729 + side_ * 31
	var long := TW if side_ in [0, 2] else TH
	var a := Vector2(x * TW, y * TH) + (Vector2(TW, 0) if side_ == 1 else (Vector2(0, TH) if side_ == 2 else Vector2.ZERO))
	var along := Vector2.RIGHT if side_ in [0, 2] else Vector2.DOWN
	var in_: Vector2 = [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT][side_]
	var at := 0.0
	while at < long:
		var size := maxf(12.0, minf(rng.randf_range(16, 34), long - at + 6))
		var deep := rng.randf_range(7, 15)
		var p := a + along * at
		var quad := PackedVector2Array([p - in_ * 5, p + along * size - in_ * 5, p + along * (size - 3) + in_ * deep, p + along * 4 + in_ * deep * 0.8])
		var tone := rng.randf_range(0.8, 1.1)
		_pits.draw_colored_polygon(quad, Color(0.33 * tone, 0.24 * tone, 0.3 * tone))
		_pits.draw_line(quad[0], quad[1], Color(0.55 * tone, 0.42 * tone, 0.44 * tone), 3.0)
		_pits.draw_line(quad[3], quad[2], Color(0.1, 0.06, 0.12), 3.0)
		at += size

## Soft dark earth with a few green tips in it.
func _draw_soil(s: Dictionary) -> void:
	var n := Node2D.new()
	n.position = Vector2((s["x"] + 0.5) * TW, (s["y"] + 0.52) * TH)
	var t := Tex.tex("atlas-tilled")
	var small: bool = s["plate"]
	n.draw.connect(func() -> void:
		var r := Vector2(33, 20) if small else Vector2(53, 36)
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in 28:
			var a := i * TAU / 28
			var wob := 1.0 + sin(i * 2.7 + s["x"]) * 0.07
			var p := Vector2(cos(a) * r.x, sin(a) * r.y) * wob
			pts.append(p)
			uvs.append((Vector2(64, 48) + p * 0.8 + Vector2(6 * 128, 5 * 96)) / (t.get_size() if t else Vector2.ONE))
		var dark := PackedVector2Array(Array(pts).map(func(p: Vector2) -> Vector2: return p * 1.1 + Vector2(0, 2)))
		n.draw_colored_polygon(dark, Color(0.13, 0.07, 0.09, 0.75))
		if t:
			n.draw_colored_polygon(pts, Color(1.05, 0.9, 0.85), uvs, t)
		for i in (3 if small else 5):
			var a: float = i * 2.4 + s["y"]
			var p := Vector2(cos(a) * r.x * 0.55, sin(a) * r.y * 0.5)
			n.draw_arc(p + Vector2(-5, 0), 6.0, -PI * 0.5, 0.15, 6, Color("6fbf4a"), 3.0)
			n.draw_arc(p + Vector2(6, 0), 6.0, PI * 0.85, PI * 1.5, 6, Color("9fe06a"), 3.0))
	_floor.add_child(n)

## A mat of living roots over the empty cells, a knot on a plate, or a climber up a shaft.
func _draw_vine(s: Dictionary, now: bool) -> void:
	var out: Array = []
	var cells := _over(s)
	if s.get("climb", "") != "":
		for k in 3:
			var up := _stand_picture("st-fx-vines", s["x"], s["y"] - k, 1.15, 0.93, false)
			if up:
				up.modulate = Color(0.95, 1.0, 0.9)
				out.append(up)
	elif cells.is_empty():
		var knot := _stand_picture("st-fx-vines", s["x"], s["y"], 1.05, 0.9, false)
		if knot:
			out.append(knot)
	else:
		var t := Tex.tex("st-dungeon-fittings-2-root-barrier")
		var level: bool = cells[0].y == s["y"]
		for c: Vector2i in cells:
			var n := Node2D.new()
			n.position = Vector2((c.x + 0.5) * TW, (c.y + 0.5) * TH)
			var flip := (c.x + c.y) % 2 == 0
			n.draw.connect(func() -> void:
				# a shadow in the dark below, then the woven roots, lying flat
				var half := Vector2(TW * 0.5 + 9, 33) if level else Vector2(41, TH * 0.5 + 9)
				n.draw_rect(Rect2(-half + Vector2(0, 12), half * 2), Color(0.02, 0.0, 0.05, 0.55))
				if t == null:
					return
				var part := Rect2(110, 205, 220, 190)
				n.draw_set_transform(Vector2.ZERO, 0.0 if level else PI / 2, Vector2(-1 if flip else 1, 1))
				var long := half if level else Vector2(half.y, half.x)
				n.draw_texture_rect_region(t, Rect2(-long, long * 2), part, Color(0.93, 0.95, 0.88))
				n.draw_set_transform(Vector2.ZERO))
			_floor.add_child(n)
			out.append(n)
		# leaves where it takes hold
		var far: Vector2i = cells[-1]
		for e: Array in [[Vector2i(s["x"], s["y"]), 0.8], [far, 0.62]]:
			var tuft := _stand_picture("st-status-fx-rooted-1", e[0].x, e[0].y, e[1], 1.0, true)
			if tuft:
				out.append(tuft)
	_vine_art[s["id"]] = out
	if not now:
		return
	for i in out.size():
		var sp: Node2D = out[i]
		var full := sp.scale
		sp.scale = full * 0.2
		sp.modulate.a = 0.0
		var tw := sp.create_tween()
		tw.tween_interval(mini(i, 4) * 0.09)
		tw.tween_property(sp, "modulate:a", 1.0, 0.1)
		tw.parallel().tween_property(sp, "scale", full, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## A pale watch-flame: the kind that burns on water, and minds it all the same.
func _pale_flame(x: int, y: int) -> Node2D:
	var n := Node2D.new()
	var at := _centre(x, y, 0.92)
	n.position = at
	var t := Tex.tex("st-boss-extras-hollow-wick-flame")
	var g := Node2D.new()
	g.material = Fight.glow_material()
	g.draw.connect(func() -> void:
		for i in 5:
			g.draw_circle(Vector2(0, -60), 34.0 + i * 22.0, Color(0.32, 0.42, 1.0, 0.05)))
	n.add_child(g)
	for i in 3:
		if t == null:
			break
		var tall := 190.0 - absi(i - 1) * 42.0
		var s := Tex.standing(t, (i - 1) * 34.0, 0, 0.5, 0.9, tall * 0.75, tall, 0)
		n.add_child(s)
		var bright := Sprite2D.new()   # it lights itself
		bright.texture = s.texture
		bright.centered = s.centered
		bright.offset = s.offset
		bright.modulate = Color(1, 1, 1, 0.75)
		bright.material = Fight.glow_material()
		s.add_child(bright)
		var full := s.scale
		var tw := s.create_tween().set_loops()
		var d := 0.22 + 0.07 * i
		tw.tween_property(s, "scale", Vector2(full.x * 0.88, full.y * 1.1), d)
		tw.tween_property(s, "scale", Vector2(full.x * 1.05, full.y * 0.92), d)
	_sorted.add_child(n)
	return n

func _basin_water(b: Dictionary) -> void:
	var n := Node2D.new()
	n.position = Vector2((b["x"] + 0.5) * TW, (b["y"] + 0.47) * TH)
	n.draw.connect(func() -> void:
		if b["t"] <= 0:
			return
		var k := clampf(b["t"] / BASIN_TIME, 0.0, 1.0)
		var r := lerpf(20.0, 46.0, sqrt(k))
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.62))
		n.draw_circle(Vector2.ZERO, r, Color(0.16, 0.5, 0.78, 0.92))
		n.draw_circle(Vector2(0, 2), r * 0.8, Color(0.3, 0.68, 0.92, 0.9))
		n.draw_arc(Vector2(-r * 0.15, -r * 0.1), r * (0.45 + 0.08 * sin(_clock * 4.0)), PI * 1.05, PI * 1.75, 12, Color(0.86, 0.97, 1.0, 0.9), 4.0))
	_floor.add_child(n)
	b["water"] = n

## The floor in the black water, where Lumi's light falls on it.
func _draw_hidden() -> void:
	if friend == null or friend.id != "lumi":
		return
	var t := Tex.tex("gs-dungeon-ground-2")
	for y in _h:
		for x in _w:
			if _ch(x, y) != "l":
				continue
			var far := Vector2((x + 0.5) * TW - player.px, ((y + 0.5) * TH - player.py) * 1.2).length()
			var k := clampf(1.35 - far / 520.0, 0.0, 1.0) * (0.86 + 0.14 * sin(_clock * 2.0 + x * 1.3 + y))
			if k <= 0:
				continue
			var r := Rect2(x * TW + 5, y * TH + 4, TW - 10, TH - 8)
			if t:
				_hidden.draw_texture_rect_region(t, r, Rect2(128, (x + y) % 4 * 96, 128, 96), Color(1.15, 1.08, 0.85, k))
			_hidden.draw_rect(r, Color(1.0, 0.86, 0.5, k * 0.55), false, 4.0)

## A ring where a seed or the water would do something.
func _draw_marks() -> void:
	if G.locked > 0 or not Hud.underground:
		return
	var id := G.selected()
	if id == "pouch":
		var aim := _seed_aim()
		if aim.has("soil"):
			_mark_out(aim["soil"], Color("c9f58a"))
	elif id == "can":
		var c := _facing()
		for list: Array in [_flames.filter(_burns), _wheels, _basins, _dry_roots.filter(func(r: Dictionary) -> bool: return not r["id"] in _st["woken"])]:
			for t: Dictionary in list:
				if _next_to(t, c):
					_mark_out(t, Color("a8e4ff"))

func _mark_out(t: Dictionary, tint: Color) -> void:
	var beat := 0.5 + 0.5 * sin(_clock * 6.0)
	_marks.draw_set_transform(Vector2((t["x"] + 0.5) * TW, (t["y"] + 0.52) * TH), 0.0, Vector2(1.0, 0.68))
	for i in 4:
		var a := i * PI / 2 + _clock * 0.6
		_marks.draw_arc(Vector2.ZERO, 62.0 + beat * 5.0, a, a + 1.0, 12, Color(tint, 0.55 + 0.35 * beat), 6.0, true)
	_marks.draw_set_transform(Vector2.ZERO)
