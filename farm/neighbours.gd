class_name FarmNeighbours
extends RefCounted
## The fairies on Arabella's land: Pip, Ember and Bramble at their spots by day, Lumi and her lantern in the field at night, Pip's
## errands and her run to the Rootway, and the first frost, with Bramble over a blackened sprout.

const TW := Defs.TW
const TH := Defs.TH
const FW := FarmModel.FW
const FH := FarmModel.FH
const LUMI := Vector2i(42, 27)   ## where she keeps her watch
const LIGHT := 4.5               ## how far her lantern reaches, in tiles
const TALK := 150.0              ## how near Arabella must stand to talk
const STILL := 190.0             ## they stand still while she is as near as this

var yard: Node
var npcs: Array[Npc] = []        ## Pip, Ember, Bramble
var lumi: Npc
var _lantern: Node2D
var _last: Dictionary = {}       # actor -> where it was last frame
var _aloft: Dictionary = {}      # actor -> true while it is drawn in the air
var _pip_ran := false
var _errand_in := 14.0 + randf() * 10.0
var _errand := 0
var _sprout: Sprite2D
var _frost_talk := false

func _init(y: Node) -> void:
	yard = y
	for who in [["pip", "Pip"], ["ember", "Ember"], ["bramble", "Bramble"]]:
		npcs.append(_place(who[0], who[1], FarmModel.SPOTS[who[0]]))
	lumi = _place("lumi", "Lumi", LUMI)
	# Ember hammers at the anvil on her right.
	var anvil: Vector2i = FarmModel.SPOTS["anvil"]
	if yard.farm.kind_at(FarmModel.idx(anvil.x, anvil.y)) == "anvil":
		npcs[1].bench = "right"
	# Whoever is away at the start is simply away.
	for n in npcs:
		n.visible = bool(People.on_farm(n.id))
	_lantern = FarmLandArt.oval(LIGHT * TW * 2, LIGHT * TH * 2, Color(1.0, 0.851, 0.541, 0.16), true)
	yard.floor_layer().add_child(_lantern)
	var tw := _lantern.create_tween().set_loops()
	tw.tween_property(_lantern, "modulate:a", 0.1, 1.4)
	tw.tween_property(_lantern, "modulate:a", 1.0, 1.4)

func _place(id: String, called: String, at: Vector2i) -> Npc:
	var n := Npc.new(yard, id, called, (at.x + 0.5) * TW, (at.y + 0.8) * TH)
	yard.sorted_layer().add_child(n)
	return n

func find(id: String) -> Npc:
	for n in npcs:
		if n.id == id:
			return n
	return lumi if id == "lumi" else null

func _far(n: Npc) -> float:
	return Vector2(n.x - yard.player.px, n.y - yard.player.py).length()

## Whoever is near enough to talk to, or null.
func near() -> Npc:
	if lumi.visible and _far(lumi) < TALK:
		return lumi
	for n in npcs:
		if n.visible and not n.leaving() and _far(n) < TALK:
			return n
	return null

func talk(n: Npc) -> void:
	n.look_at_px(yard.player.px)
	match n.id:
		"lumi": await Tale.talk_lumi()
		"pip": await Tale.talk_pip(yard.thistles_planted)
		"bramble":
			if not G.flag("bramble_01") and not G.frosty():
				await Tale.talk_at("bramble", "farm")   # her first event belongs to the frost
			else:
				await Tale.talk_bramble()
		"ember": await Tale.talk_ember(yard.farm.canal.has(1))
	if is_instance_valid(n):
		n.rest()

## Does somebody stand here?
func solids() -> Array:
	var out: Array = []
	for n in npcs:
		if n.visible:
			out.append([Walls.CIRCLE, n.x, n.y - 16, 40.0, 0.0])
	if lumi != null and lumi.visible:
		out.append([Walls.CIRCLE, lumi.x, lumi.y - 16, 40.0, 0.0])
	return out

func blocks(x: float, y: float) -> bool:
	for n in npcs:
		if n.visible and Vector2(n.x - x, n.y - 16 - y).length() < 58:
			return true
	return lumi != null and lumi.visible and Vector2(lumi.x - x, lumi.y - 16 - y).length() < 58

## The sowing circle is wherever Lumi is standing with the lamp.
func lit(tx: int, ty: int) -> bool:
	return Vector2(tx + 0.5 - lumi.x / TW, ty - LUMI.y).length() <= LIGHT

func tick(dt: float, at_ease: bool) -> void:
	_first_frost(at_ease)
	var held := G.locked > 0
	# Lumi keeps her watch in the field from dusk. She takes a few steps on it, and the lamplight goes with her; she stands still
	# while Arabella is close, so there is always time to sow inside it.
	lumi.visible = bool(People.on_farm("lumi"))
	_lantern.visible = lumi.visible
	if lumi.visible:
		lumi.potter(dt, held or _far(lumi) < STILL)
		_lantern.position = Vector2(lumi.x, lumi.y - 30)
	# On their spots the fairies do not stand like posts: a few steps, a bit of work; still while Arabella is close enough to talk.
	var view := Bark.view_of(yard)
	for n in npcs:
		if n.potter(dt, held or _far(n) < STILL) == "hammer" and view.has_point(Vector2(n.x, n.y)):
			Sfx.play("hammer-mark", 0.35)
	_pip_errand(dt)
	_pip_to_rootway()
	# Nobody leaves in the middle of a conversation; and she walks off, she does not vanish.
	if not held:
		for n in npcs:
			n.attend(bool(People.on_farm(n.id)), dt, view, yard.wet_at)

## Fairies are never held by a pipe or a canal, and they hop them too: anyone walking across one is drawn in the air over it.
func draw_hops() -> void:
	var walkers: Array = []   # not a copy of npcs: that list takes neighbours only, and whoever walks with her is a Companion
	walkers.append_array(npcs)
	walkers.append(lumi)
	if yard.friend:
		walkers.append(yard.friend)
	for a in walkers:
		var now := Vector2(a.x, a.y)
		var d: Vector2 = now - _last.get(a, now)
		_last[a] = now
		var tx := int(floor(a.x / TW))
		var ty := int(floor((a.y - 8) / TH))
		var over: bool = FarmModel.inside(tx, ty) and (yard.farm.pipe[FarmModel.idx(tx, ty)] > 0 or yard.ditch(tx, ty))
		if d != Vector2.ZERO and a.visible and over:
			var part := fposmod(a.x / TW, 1.0) if absf(d.x) >= absf(d.y) else fposmod((a.y - 8) / TH, 1.0)
			# to the side she jumps; up and down she goes over with her step, and does not turn round for it
			var up_down := absf(d.y) > absf(d.x)
			var t := Tex.tex("ch-%s-%s" % [a.id, ("back-2" if d.y < 0 else "front-2") if up_down else ("left-jump" if d.x < 0 else "right-jump")])
			if t:
				a.sprite.texture = t
				Npc.mirror(a.sprite, a.id, false)
			a.sprite.position.y = -sin(part * PI) * 34
			_aloft[a] = true
		elif _aloft.has(a):
			a.sprite.position.y = 0
			_aloft.erase(a)

# ---- errands ----
## The shortest way over the tiles from where she stands to any of `goals`, four ways, as the corners only. [] when there is none.
func _way(n: Npc, goals: Array, open: Callable) -> Array:
	var from := Vector2i(int(floor(n.x / TW)), int(floor((n.y - 10) / TH)))
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	var end: Variant = null
	while not queue.is_empty() and end == null:
		var c: Vector2i = queue.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var to: Vector2i = c + d
			if prev.has(to) or not open.call(to):
				continue
			prev[to] = c
			if to in goals:
				end = to
				break
			queue.append(to)
	if end == null:
		return []
	var cells: Array[Vector2i] = []
	var at: Vector2i = end
	while at != from:
		cells.push_front(at)
		at = prev[at]
	var path: Array = []
	for i in cells.size():
		var bend: bool = i == 0 or i == cells.size() - 1 or cells[i + 1] - cells[i] != cells[i] - cells[i - 1]
		if bend:
			path.append(Vector2((cells[i].x + 0.5) * TW, (cells[i].y + 0.8) * TH))
	return path

func _open(c: Vector2i) -> bool:
	var px := (c.x + 0.5) * TW
	var py := (c.y + 0.5) * TH
	return FarmModel.inside(c.x, c.y) and not yard.farm.blocked(c.x, c.y) and not yard.wet_at(px, py) and not yard.glass.wall(px, py)

## Pip does not stand by the manor all day (build 19): now and then she walks to the handcart and sorts through it, or out to the
## beehive by the creek and looks in on the bees, then comes back. Only once she is a neighbour (after her first event), by day,
## with nothing being said.
func _pip_errand(dt: float) -> void:
	var pip := npcs[0]
	if pip.away() or not pip.visible or G.locked > 0:
		return
	if not G.flag("pip_01") or G.is_night() or not People.on_farm("pip") or not pip.at_home() or _far(pip) < STILL:
		return
	_errand_in -= dt
	if _errand_in > 0:
		return
	_errand_in = 30.0 + randf() * 25.0
	var jobs := [[FarmModel.SPOTS["cart"], "handcart", ["look", "crouch", "crouch", "look", "jump"]], [Vector2i(55, 22), "beehive", ["look", "crouch", "look", "jump", "look"]]]
	var job: Array = jobs[_errand % jobs.size()]
	_errand += 1
	var at: Vector2i = job[0]
	if yard.farm.kind_at(FarmModel.idx(at.x, at.y)) != job[1]:
		return
	var free := func(c: Vector2i) -> bool: return _open(c) and not yard.farm.crops.has(FarmModel.idx(c.x, c.y))
	var goals: Array = [at + Vector2i(1, 0), at + Vector2i(-1, 0), at + Vector2i(0, 1)].filter(free)
	var path := _way(pip, goals, free)
	if not path.is_empty():
		pip.send_on(path, job[2], (at.x + 0.5) * TW)

## Slime in the Seedbeds: once she has raised the alarm Pip does not just walk off the edge of the picture, she runs to the hollow
## stump and goes down it, which is where the quest tells Arabella to follow (build 19).
func _pip_to_rootway() -> void:
	if _pip_ran or G.locked > 0 or not G.flag("pip_02_started") or G.flag("pip_02"):
		return
	var pip := npcs[0]
	if not pip.visible or pip.running():
		return
	_pip_ran = true
	var stump: Vector2i = FarmModel.SPOTS["rootway"]
	var path := _way(pip, [stump + Vector2i(0, 1)], _open)
	if path.is_empty() and Vector2i(int(pip.x / TW), int((pip.y - 10) / TH)) != stump + Vector2i(0, 1):
		return   # no way round: she leaves as anybody does
	path.append(Vector2((stump.x + 0.5) * TW, (stump.y + 0.75) * TH))   # the last steps, into the stump's mouth
	pip.leave_by(path)

# ---- the first frost ----
## Bramble's first event. It must not hang on Arabella having sown anything, or on her happening to walk to the bench: one
## blackened sprout stands by the Manor door with Bramble over it, and the scene begins as Arabella steps out to it (the user's
## idea, build 15).
func _first_frost(at_ease: bool) -> void:
	if not G.frosty() or G.flag("bramble_01"):
		if _sprout:
			_sprout.queue_free()
			_sprout = null
		return
	var at := Vector2((FarmModel.HOUSE["doorX"] + 1.4) * TW, (FarmModel.HOUSE["doorY"] + 2.5) * TH)
	var bramble := npcs[2]
	if _sprout == null:
		var lk: Dictionary = Defs.CROP_LOOK["golden-glow-turnip"]["young"]
		_sprout = Tex.standing(Tex.tex(lk["tex"]), at.x, at.y, 0.5, lk["oy"], lk["size"], lk["size"], at.y - 20)
		_sprout.modulate = Color("4a4250")
		_sprout.rotation_degrees = -14
		yard.sorted_layer().add_child(_sprout)
		bramble.stand(at.x + TW * 1.05, at.y + 6)
		bramble.visible = true
		bramble.look_at_px(at.x)
		bramble.rest()
	if at_ease and not _frost_talk and not Hud.busy() and at.distance_to(Vector2(yard.player.px, yard.player.py)) < TW * 2.6:
		_frost_talk = true
		bramble.look_at_px(yard.player.px)
		await Tale.talk_bramble()
		_frost_talk = false
