extends Node2D
## Arabella's farm on screen: the land, its people and its nights, and the day clock. (Game/src/scenes/farm.ts)
## The rules of the land are in FarmModel. This is the place itself; its larger parts live beside it in farm/:
##   estate.gd       what the story has done to the land, settled on every visit
##   land_art.gd     the creek, the steps, the west verge       pipe_art.gd     pipes, pumps, gates and bridges
##   tools.gd        what the thing in her hand does            targets.gd      what the talk-or-do button offers
##   crossing.gd     hopping pipes, canals and thistles         neighbours.gd   the fairies, Pip's errands, the first frost
##   yard_life.gd    small life about the yard                  night_events.gd slimes, fireflies, the three waves
##   sprocket.gd     the gear-fairy                             glasshouse.gd   Pip's glasshouse

const KIND := "Farm"
const FW := FarmModel.FW
const FH := FarmModel.FH
const TW := Defs.TW
const TH := Defs.TH
const HOUSE := FarmModel.HOUSE
const SPOTS := FarmModel.SPOTS
const ROAD := Vector2i(2, 23)     ## where the west road sets her down when she comes back by it
const LANE_ROWS := [23, 24]

var main: Node
var farm: FarmModel
var player: Player
var enemies: Array = []
var friend: Companion = null      ## who walks with her
var folk: FarmNeighbours
var glass: FarmGlasshouse
var life: FarmYardLife
var tx := 0                       ## the tile in front of her
var ty := 0
var ghost := -1                   ## a tile she may still walk out of: something solid was put down on it while she stood there
var ending := false               ## she is leaving, or the day is over

var npcs: Array[Npc]:
	get: return folk.npcs if folk else ([] as Array[Npc])
var lumi: Npc:
	get: return folk.lumi if folk else null

var _ground: TileGround
var _looks := PackedByteArray()   # what is drawn on each cell
var _pipes_low: Node2D            # bare pipes: under the creek's banks
var _floor: Node2D                # other things lying flat
var _sorted: Node2D               # what stands up, sorted by the line of its foot
var _over: Node2D                 # over everybody's heads
var _cursor: Node2D
var _cam: Camera2D
var _front: Sprite2D
var _front_key := ""
var _prop_sprites: Dictionary = {}
var _crop_sprites: Dictionary = {}
var _pipes: FarmPipeArt
var _crossing: FarmCrossing
var _tools: FarmTools
var _targets: FarmTargets
var _night: FarmNightEvents
var _sprocket: FarmSprocket
var _fight: Dictionary = {}
var _since := {"pipes": 0.0, "marsh": 0.0, "zones": 0.0, "shy": 0.0}
var _marsh_was: Variant = null
var _dry_known := -1
var _raid := 0.0                  # seconds the raid tune still lingers
var _shake_t := 0.0
var _shake := 6.0

func _ready() -> void:
	farm = G.farm
	Estate.settle(farm)
	_lay_ground()
	_put_front()
	for k in farm.props:
		redraw_prop(k)
	for k in farm.crops:
		redraw_crop(k)
	FarmLandArt.west_verge(_sorted)
	_over.add_child(FarmLandArt.way_out(-TW * 0.45, 23.6 * TH))
	glass = FarmGlasshouse.new(self)
	if farm.cold_frame:
		glass.build()
	_pipes.sync()
	if G.flag("sprocket"):
		_sprocket = FarmSprocket.new(self)   # it hovers by the door once Ember has built it
	folk = FarmNeighbours.new(self)

	_crossing = FarmCrossing.new(self)
	var at := Vector2(G.s["px"], G.s["py"]) if G.s["px"] else _spot(SPOTS["start"])
	player = Player.new(_crossing, at.x, at.y)
	player.fighting = true
	_sorted.add_child(player)
	# A save made while standing inside something solid (older builds allowed it) lets her walk out.
	var here := Vector2i(int(floor(player.px / TW)), int(floor(player.py / TH)))
	if FarmModel.inside(here.x, here.y) and farm.props.has(FarmModel.idx(here.x, here.y)) and farm.blocked(here.x, here.y):
		ghost = FarmModel.idx(here.x, here.y)
	_put_camera()

	life = FarmYardLife.new(self)
	_night = FarmNightEvents.new(self)
	_tools = FarmTools.new(self)
	_targets = FarmTargets.new(self)
	_fight = {"scene": self, "on_reap": _tools.reap_patch}
	Fight.start_fight(_fight)

	Hud.show_hud = true
	Hud.indoors = false
	Hud.underground = false
	Hud.prompt = ""
	Tale.refresh_objective(thistles_planted())
	G.set_flag("abed", 0)
	if not Day.waking:
		_come_home()
	Stage.entered(self, "farm")

## She has come home, not woken here: no post and no dreams. The very first steps are the sentencing and the welcome sheet
## (an old save is past day 1 and never sees them).
func _come_home() -> void:
	if not G.flag("intro"):
		Tale.intro()
	elif G.s["day"] == 1 and not G.flag("welcomed"):
		Tale.welcome()
	else:
		Tale.morning(false, false)

static func _spot(at: Vector2i) -> Vector2:
	return Vector2((at.x + 0.5) * TW, (at.y + 0.8) * TH)

# ---- the layers ----
## Bottom to top: ground, bare pipes, the creek's banks, the cursor, steps, platforms and bridges, things lying flat, everything
## that stands, and what flies or lies over it all.
func _lay_ground() -> void:
	_ground = TileGround.new()
	add_child(_ground)
	_ground.setup(FW, FH, 2, _ground_at, func(_x: int, _y: int) -> int: return Defs.M["meadow"], _ground_group)
	_looks.resize(FW * FH)
	for k in FW * FH:
		_looks[k] = _look(k % FW, k / FW)
	_pipes_low = _layer()
	FarmLandArt.creek(_layer())
	_cursor = _layer()
	_cursor.draw.connect(_draw_cursor)
	FarmLandArt.steps(_layer(), farm)
	var pipes_flat := _layer()
	_floor = _layer()
	_sorted = _layer()
	_sorted.y_sort_enabled = true
	_over = _layer()
	_pipes = FarmPipeArt.new(self, _pipes_low, pipes_flat)

func _layer() -> Node2D:
	var n := Node2D.new()
	add_child(n)
	return n

func sorted_layer() -> Node2D:
	return _sorted

func floor_layer() -> Node2D:
	return _floor

func over_layer() -> Node2D:
	return _over

func _put_camera() -> void:
	_cam = Camera2D.new()
	_cam.limit_left = int(-TW)
	_cam.limit_right = int((FW + 1) * TW)
	_cam.limit_top = 0
	_cam.limit_bottom = int(FH * TH)
	_cam.position = player.position
	_cam.position_smoothing_enabled = true
	_cam.position_smoothing_speed = 7.5
	add_child(_cam)
	_cam.make_current()
	_cam.reset_smoothing()

## The Manor's front, lit after dark and snowed on in winter.
func _put_front() -> void:
	var b: Dictionary = Defs.BUILDINGS["arabella"]
	var foot := Vector2((HOUSE["x"] + HOUSE["w"] / 2.0) * TW, (HOUSE["y"] + HOUSE["h"]) * TH)
	var size := minf(885.0 / b["width"], 836.0 / b["height"])
	_front_key = _front_now()
	var t := Tex.tex(_front_key)
	_front = Tex.standing(t, foot.x, foot.y, b["pivot"][0] / 544.0, b["pivot"][1] / 544.0, t.get_width() * size, t.get_height() * size, foot.y - 20)
	_sorted.add_child(_front)

func _front_now() -> String:
	return Weather.front_key("arabella", G.is_night(), G.season() == "Winter")

# ---- the ground ----
## What a cell looks like right now. Winter lays snow over open grass.
func _look(x: int, y: int) -> int:
	var m := farm.look(x, y)
	if G.season() != "Winter":
		return m
	if m == Defs.M["meadow"]:
		return Defs.M["snow"]
	return Defs.M["frost"] if m == Defs.M["clover"] else m

func _ground_at(x: int, y: int) -> int:
	if FarmModel.inside(x, y):
		return _look(x, y)
	# Two columns beyond the west edge: the lane runs on out of the farm, so the way to the valley can be seen.
	return Defs.M["path"] if x < 0 and y in LANE_ROWS and _look(0, y) == Defs.M["path"] else -1

## Water of every kind joins up; so do the two tilled looks, and stone with path.
func _ground_group(id: int) -> int:
	var M := Defs.M
	if id == M["watered"]:
		return M["tilled"]
	if id == M["stone"]:
		return M["path"]
	if id == M["canal"] or id == M["creek"] or id == M["canalStale"]:
		return M["pond"]
	return id

## Repaint every tile whose look changed (water moves far when a canal is cut), and the pipes.
func sync_ground() -> void:
	for k in FW * FH:
		var lk := _look(k % FW, k / FW)
		if lk != _looks[k]:
			_looks[k] = lk
			_ground.refresh(k % FW, k / FW)
	_pipes.sync()

func _draw_cursor() -> void:
	if G.locked > 0 or ending or not FarmModel.inside(tx, ty):
		return
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = Color(1.0, 0.906, 0.67, 0.8)
	box.set_border_width_all(3)
	box.set_corner_radius_all(10)
	_cursor.draw_style_box(box, Rect2(tx * TW + 2.5, ty * TH + 2.5, TW - 5, TH - 5))
	# the squares further on that a tool found underground will do at the same time
	var held := G.selected()
	if held in ["can", "hoe", "shovel"] or held.begins_with("seed-"):
		var fits: Callable = {"can": _tools.dry_bed, "hoe": _tools.fresh, "shovel": _tools.diggable}.get(held, _tools.free_bed)
		if held in ["hoe", "shovel"] and not fits.call(Vector2i(tx, ty)):
			return
		box.border_color.a *= 0.55
		for c: Vector2i in _tools.row(held).slice(1):
			if fits.call(c):
				_cursor.draw_style_box(box, Rect2(c.x * TW + 2.5, c.y * TH + 2.5, TW - 5, TH - 5))

# ---- what stands on it ----
func average_hearts() -> float:
	var sum := 0.0
	for id in G.s["hearts"]:
		sum += float(G.s["hearts"][id])
	return sum / 4.0

## How the orchard's old trees look today.
func tree_look() -> String:
	match G.season():
		"Winter": return "snow"
		"Autumn": return "fruit"
		"Spring": return "bare" if G.day_of_season() < 8 else "leaf"
	return "leaf"

## [picture, size] of the things that have a picture of their own on this farm, or []: the scarecrow gains a ribbon and then a crow
## as the friendships grow, the flag is up on post days, the orchard's trees change with the season.
func _own_picture(k: int, kind: String) -> Array:
	var hearts := average_hearts()
	var own: Array = []
	match kind:
		"orchard-gate": own = ["st-orchard-rise-fence-gate-chained", 1.6]
		"apple-tree":
			if Estate.is_orchard_tree(k):
				own = ["st-orchard-rise-old-apple-tree-" + tree_look(), 2.4]
		"scarecrow": own = ["st-farm-life-scarecrow-" + ("plain" if hearts < 4 else ("ribbon" if hearts <= 7 else "crow")), 1.5]
		"wishing-well": own = ["st-props-winter-wishing-well" if G.season() == "Winter" else "obj-wishing-well", 1.9]
		"bench": own = ["st-farm-life-bench-by-the-pond", 1.7]
		"mailbox": own = ["st-farm-life-mailbox-flag-" + ("down" if G.s["post"].is_empty() else "up"), 1.5]
	return own if not own.is_empty() and Tex.exists(own[0]) else []

func redraw_prop(k: int) -> void:
	if _prop_sprites.has(k):
		_prop_sprites[k].queue_free()
		_prop_sprites.erase(k)
	var kind := farm.kind_at(k)
	var def: Dictionary = Defs.prop(kind)
	if def.is_empty() or str(def.get("tex", "")) == "":
		return
	var foot := Vector2((k % FW + 0.5) * TW, (k / FW) * TH + TH * float(def.get("foot", 0.9)))
	var own := _own_picture(k, kind)
	var s: Sprite2D
	if not own.is_empty():
		s = Tex.standing(Tex.tex(own[0]), foot.x, foot.y, 0.5, 1.0, own[1] * TW, own[1] * TW, foot.y)
	else:
		var t := Tex.tex(def["tex"])
		if t == null:
			return
		s = Tex.standing(t, foot.x, foot.y, 0.5, def.get("oy", 1.0), def["size"], def["size"], foot.y - (0.0 if def.get("block", false) else 30.0))
	# The waterwheel is painted pouring to the right; mirrored when the creek is on that side, so it pours toward the fields.
	if kind == "waterwheel-pump":
		var wet := func(dx: int) -> bool: return FarmModel.inside(k % FW + dx, k / FW) and farm.is_water(farm.ground[k + dx])
		s.flip_h = wet.call(1) and not wet.call(-1)
	_sorted.add_child(s)
	_prop_sprites[k] = s

func remove_prop(k: int) -> void:
	farm.props.erase(k)
	redraw_prop(k)

func redraw_crop(k: int) -> void:
	if _crop_sprites.has(k):
		_crop_sprites[k].queue_free()
		_crop_sprites.erase(k)
	if not farm.crops.has(k):
		return
	var c: Dictionary = farm.crops[k]
	var grown: float = float(c["days"]) / Defs.CROPS[c["id"]]["days"]
	var foot := Vector2((k % FW + 0.5) * TW, (k / FW) * TH + TH * 0.82)
	var lk: Dictionary = Defs.CROP_LOOK[c["id"]]["ripe" if grown >= 1.0 else ("young" if grown >= 0.45 else "sprout")]
	var s := Tex.standing(Tex.tex(lk["tex"]), foot.x, foot.y, 0.5, lk["oy"], lk["size"], lk["size"], foot.y - 20)
	_sorted.add_child(s)
	_crop_sprites[k] = s

## Arabella's Scowl only opens when she is not looking: a ripe one shuts while she stands close and faces it.
func _shy_scowls() -> void:
	for k in farm.crops:
		if farm.crops[k]["id"] != "arabellas-scowl" or not farm.ripe(k % FW, k / FW) or not _crop_sprites.has(k):
			continue
		var s: Sprite2D = _crop_sprites[k]
		var to := s.position + Vector2(0, 20) - Vector2(player.px, player.py)
		var seen := to.length() < TW * 2.4 and to.dot(player.dir()) > 0
		var t := Tex.tex("st-crops-last-arabellas-scowl-closed" if seen else "st-crops-new-arabellas-scowl-plant")
		if t and s.texture != t:
			s.texture = t

## Pip has just finished her glasshouse.
func draw_frame() -> void:
	glass.build()

# ---- the world, as whoever walks on it asks ----
func _cell(x: float, y: float) -> Vector2i:
	return Vector2i(int(floor(x / TW)), int(floor(y / TH)))

## Solid things: walls, water, the house, whatever stands and blocks, the glasshouse's walls, and people.
## (What holds only Arabella, pipes and canals, is in farm/crossing.gd.)
func cell_solid(x: int, y: int) -> bool:
	if x == -1 and y in LANE_ROWS:
		return false
	return farm.blocked(x, y) and FarmModel.idx(x, y) != ghost

## The bodies of what stops everybody (scripts/walls.gd). Arabella has walls of her own: farm/crossing.gd.
var walls: Walls = null

func solids() -> Array:
	return Stage.spot_solids() + glass.solids() + folk.solids()

func shake(seconds: float, amount: float) -> void:
	if Prefs.shake():
		_shake_t = seconds
		_shake = amount

func blocked_px(x: float, y: float) -> bool:
	var c := _cell(x, y)
	if c.x == -1 and c.y in LANE_ROWS:
		return false   # the lane runs on past the edge of the farm
	# Never walled in: a solid thing set down where she is standing does not hold her until she has stepped clear of it.
	if farm.blocked(c.x, c.y) and FarmModel.idx(c.x, c.y) != ghost:
		return true
	return glass.wall(x, y) or folk.blocks(x, y) or Stage.spot_blocks(x, y)

func surface(x: float, y: float) -> String:
	var c := _cell(x, y)
	if not FarmModel.inside(c.x, c.y):
		return "stone"   # the lane
	var m := _looks[FarmModel.idx(c.x, c.y)]
	var M := Defs.M
	if m == M["snow"] or m == M["frost"] or m == M["canalIce"]:
		return "snow"
	if m == M["tilled"] or m == M["watered"] or m == M["loam"] or m == M["canalBed"]:
		return "soil"
	if m == M["path"] or m == M["stone"] or m == M["terrace"]:
		return "stone"
	if m == M["canal"] or m == M["marsh"] or m == M["creek"]:
		return "water"
	return "grass"

## A canal with nothing over it.
func ditch(x: int, y: int) -> bool:
	return FarmModel.inside(x, y) and farm.canal[FarmModel.idx(x, y)] > 0 and not farm.bridge[FarmModel.idx(x, y)]

## The pond or the creek, where there is no bridge.
func wet_at(x: float, y: float) -> bool:
	var c := _cell(x, y)
	if not FarmModel.inside(c.x, c.y):
		return false
	var k := FarmModel.idx(c.x, c.y)
	return farm.is_water(farm.ground[k]) and not farm.bridge[k]

## Does her body (the points she collides with) reach into this tile?
func touches(k: int) -> bool:
	for off in [Vector2.ZERO, Vector2(-28, 0), Vector2(28, 0), Vector2(0, -14), Vector2(0, 8.4)]:
		var c := _cell(player.px + off.x, player.py + off.y)
		if FarmModel.idx(c.x, c.y) == k:
			return true
	return false

func wet_canals() -> int:
	return farm.filled.count(1)

## Water runs into a canal, or out of it: heard when more or fewer of them hold water than before.
func water_sound(was: int, vol := 1.0) -> void:
	var now := wet_canals()
	if now != was:
		Sfx.play("canal-fill" if now > was else "canal-drain", vol)

func thistles_planted() -> int:
	return int(G.flag("thistles_planted"))

# ---- fights ----
func add_enemy(kind: String, x: float, y: float) -> void:
	var e := Enemy.new(self, kind, x, y)
	_sorted.add_child(e)
	enemies.append(e)

func clear_enemies() -> void:
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies = []

## What the player and the creatures tell the place.
func event(what: String, arg: Variant = null) -> void:
	match what:
		"player-hurt":
			if Prefs.shake():
				_shake_t = 0.12
				_shake = 6.0
		"parry":
			Hud.toast("Perfect brace!", 900)
			G.s["wrath"] = mini(100, int(G.s["wrath"]) + 20)
		"dazed":
			Barks.prompt("scoop")
		"revived":
			Sfx.play("revive")
			Hud.toast(Story.text("farm.revived"), 1800)
	Fight.event(_fight, what, arg)

# ---- what the farm can do for a story event (Stage) ----
func fireflies() -> void:
	await _night.fireflies()

func waves() -> void:
	await _night.waves()

func parch() -> void:
	farm.parch()
	for k in farm.crops:
		redraw_crop(k)

func caller(id: String) -> Callable:
	return await Npc.caller(self, id, player.px, player.py, wet_at)

# ---- leaving ----
func persist() -> void:
	if _sprocket:
		_sprocket.unload(false)
	G.s["px"] = player.px
	G.s["py"] = player.py
	G.set_flag("abed", 0)

func _exit_tree() -> void:
	if _sprocket:
		_sprocket.unload(false)   # whatever it still carried is hers

## Into the dark, once; false if she is already on her way.
func _leave(seconds: float) -> bool:
	if ending:
		return false
	ending = true
	G.locked += 1
	await Hud.fade(true, seconds)
	G.locked -= 1
	persist()
	return true

func go_inside() -> void:
	Sfx.play("door")
	if await _leave(0.25):
		main.goto_place("manor", "in")

func go_down(room: String) -> void:
	Sfx.play("stairs")
	if await _leave(0.35):
		G.set_meta("down_at", {"room": room, "x": player.px, "y": player.py})
		main.goto_dungeon(room, [], true)

## The west road leads to the rest of the valley.
func _road() -> void:
	if await _leave(0.25):
		G.s["px"] = _spot(ROAD).x
		G.s["py"] = _spot(ROAD).y
		main.goto_map("manor")

## Out along the lane, a little past the edge; or (the old way) into the verge from the west path.
func _on_the_road() -> bool:
	var row := int(floor(player.py / TH))
	if row in LANE_ROWS:
		return player.px < -TW * 0.2
	return player.px < TW * 0.55 and player.face == "left" and FarmModel.inside(0, row) and farm.look(0, row) == Defs.M["path"]

# ---- every frame ----
func _process(delta: float) -> void:
	var dt := minf(0.05, delta)
	var p := player
	var at_ease := G.locked == 0 and not ending and not Hud.swallow()
	p.tick(dt)
	if ghost >= 0 and not touches(ghost):
		ghost = -1
	if _every("shy", dt, 0.18):
		_shy_scowls()
	_tell_of_water(dt)
	if _every("pipes", dt, 0.6):
		_pipes.sync()   # pumps and sprinklers set down or taken up change what is drawn under them
	if _every("zones", dt, 3.0) and at_ease:
		_now_and_then()
	if _sprocket:
		_sprocket.tick(dt, at_ease)
	glass.tick(dt)
	life.tick(dt)
	var d := p.dir()
	tx = int(floor((p.px + d.x * TW * 0.8) / TW))
	ty = int(floor((p.py - 12 + d.y * TH * 0.85) / TH))
	folk.tick(dt, at_ease)
	_walk_friend()
	_crossing.tick()
	if friend:
		friend.tick(dt, p, enemies)
	folk.draw_hops()
	_night.tick(dt)
	if at_ease:
		G.s["minutes"] += dt * G.MINUTES_PER_SECOND
		if G.s["minutes"] >= Perks.day_end() or G.s["hp"] <= 0:
			ending = true
			Day.end_day(true, false)
			return
		if _on_the_road():
			_road()
			return
		_hands()
		_night.raid(dt)
	else:
		Hud.prompt = ""
	for e in enemies:
		e.tick(dt, p)
	enemies = enemies.filter(func(e: Enemy) -> bool: return not e.dead)
	_hear_and_see(dt)

## Has this much time gone by since the last time it had?
func _every(what: String, dt: float, seconds: float) -> bool:
	_since[what] += dt
	if _since[what] <= seconds:
		return false
	_since[what] = 0.0
	return true

## The companion walks along; another one when she has chosen another.
func _walk_friend() -> void:
	var party := str(G.s["party"]) if G.s["party"] else ""
	if friend and friend.id != party:
		friend.destroy()
		friend = null
	if friend == null and party != "":
		friend = Companion.new(self, party, player.px, player.py)
		_sorted.add_child(friend)

## The hotbar and the buttons.
func _hands() -> void:
	var s := G.s
	var bar := G.hotbar()
	var held: int = s["slot"]
	if Inp.pressed("next"):
		s["slot"] = (s["slot"] + 1) % bar.size()
	if Inp.pressed("prev"):
		s["slot"] = (s["slot"] + bar.size() - 1) % bar.size()
	if Inp.digit > 0 and Inp.digit <= bar.size():
		s["slot"] = Inp.digit - 1
	if s["slot"] != held:
		Sfx.play("ui-tool", 0.5)
	var t := _targets.now()
	Hud.prompt = "%s  %s" % [Inp.label("interact"), t["label"]] if not t.is_empty() else ""
	if Inp.pressed("interact") and not t.is_empty():
		t["run"].call()
	elif Inp.pressed("use"):
		_tools.use()
	elif Inp.pressed("menu"):
		persist()
		main.open_menu()
	elif Inp.pressed("wrath") or Inp.pressed("bond"):
		Fight.fight_input(_fight, G.selected() == "sickle")
	else:
		Fight.fight_input(_fight, G.selected() == "sickle")
		Food.basket_input(player, enemies)

## Full canals beside dry beds look like a fault unless she is told why: the source has no more to give. And the marsh: say so the
## moment its canal reaches the creek, and say why not if she stops one tile short and walks off.
func _tell_of_water(dt: float) -> void:
	if farm.thirsty != _dry_known:
		if _dry_known >= 0 and farm.thirsty > _dry_known and G.locked == 0:
			var spent := "The source"
			for src in farm.sources:
				if src["used"] >= src["total"]:
					spent = src["name"]
					break
			Sfx.play("wilt", 0.4)
			Hud.toast(Story.text("farm.source_spent", {"source": Lang.t(spent), "n": farm.thirsty}), 5200)
		_dry_known = farm.thirsty
	if farm.drained or not _every("marsh", dt, 1.5):
		return
	var linked := farm.marsh_linked()
	if _marsh_was != null and linked != _marsh_was and G.locked == 0:
		Sfx.play("canal-fill" if linked else "canal-drain")
		Hud.toast(Story.text("farm.marsh_found") if linked else Story.text("farm.marsh_lost", {"why": Lang.t(farm.marsh_why())}), 5200)
	_marsh_was = linked

## Every few seconds, when nothing else is going on.
func _now_and_then() -> void:
	_orchard_first()
	if G.locked == 0 and enemies.is_empty():
		Tale.arabella_birthday()
	if G.locked == 0 and enemies.is_empty() and not Hud.busy():
		Tale.birthday_note()
	Barks.watch_zones(farm.facts()["cleared"])
	if wet_canals() > 0 and not G.flag("react_canal"):
		G.set_flag("react_canal")
		Barks.react("first-canal")

## The first walk into the Orchard Rise after the deed: Arabella, and whoever is with her.
func _orchard_first() -> void:
	if not G.flag("orchard_deed") or G.flag("orchard_seen"):
		return
	var c := _cell(player.px, player.py)
	if c.x < 45 or c.x > 55 or c.y < 15 or c.y > 21:
		return
	G.set_flag("orchard_seen")
	var lines: Array = [Story.one("enter.orchard-rise")]
	if G.s["party"]:
		lines.append(Story.one("enter.orchard-rise", str(G.s["party"])))
	lines = lines.filter(func(l: Dictionary) -> bool: return not l.is_empty())
	if not lines.is_empty():
		Hud.say(lines)

func _hear_and_see(dt: float) -> void:
	var winter := G.season() == "Winter"
	var raining: bool = G.s["rain"] and not winter
	var p := player
	# Music follows the season and the hour; the raid tune lingers a little after the last slime.
	_raid = 6.0 if not enemies.is_empty() else maxf(0.0, _raid - dt)
	var tune := "farm-" + G.season().to_lower()
	if _raid > 0:
		tune = "farm-raid"
	elif G.is_night():
		tune = "farm-night"
	elif G.flag("orchard_deed") and p.px > 45 * TW and p.px < 56 * TW and p.py > 15 * TH and p.py < 22 * TH:
		tune = "orchard-rise"
	elif raining:
		tune = "farm-rain"
	Sfx.music(tune)
	Sfx.ambience("amb-snow" if winter else ("amb-rain" if raining else ("amb-farm-night" if G.is_night() else "amb-farm-day")))
	var front := _front_now()
	if front != _front_key:
		_front_key = front
		_front.texture = Tex.tex(front)
	_cursor.queue_redraw()
	_cam.position = Vector2(p.px, p.py)
	_shake_t = maxf(0.0, _shake_t - dt)
	_cam.offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake)) if _shake_t > 0 else Vector2.ZERO
