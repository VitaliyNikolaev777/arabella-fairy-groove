class_name Estate
extends RefCounted
## What the story has done to the land: the Orchard Rise's hedge, the caves and their lanes, the glasshouse beds, how much the
## sources give. Settled every time the farm is entered and once before every night, wherever the night is slept.
## (The first half of create() in Game/src/scenes/farm.ts.)

## The Orchard Rise's three apple trees: two at the back, the old one in the middle in front (the user's decision, build 18).
const ORCHARD_TREES := [[48, 16], [54, 16], [51, 19]]
const WEEDY := ["thistle", "dandelions", "daisies", "tuft", "leaves", "pebbles"]
const SOFT := ["tuft", "daisies", "dandelions", "leaves", "pebbles"]
const LANE_CLEARS := ["boulder", "stump", "pebbles", "tuft", "spruce", "frost-lily"]
const SPROCKET_DOZEN := 12

static func settle(f: FarmModel) -> void:
	f.still = bool(G.s["still"]) and not G.flag("moon_pump")
	f.winter = G.season() == "Winter"
	f.orchard_shut = not G.flag("orchard_deed")
	_orchard(f)
	# A signpost where the lane meets the west road, so the way to the rest of the valley can be found.
	var sign_at := FarmModel.idx(4, 22)
	if f.kind_at(sign_at) == "" or f.kind_at(sign_at) in WEEDY:
		f.props[sign_at] = {"kind": "road-sign"}
	f.warm_reach = 2 if G.flag("ember_06") else 1
	f.cold_frame = bool(G.flag("cold_frame"))
	if f.cold_frame:
		frame_beds(f)
	f.clear_hidden()
	var anvil := FarmModel.idx(FarmModel.SPOTS["anvil"].x, FarmModel.SPOTS["anvil"].y)
	if not has_kind(f, "anvil") and not f.props.has(anvil) and not f.crops.has(anvil) and not f.canal[anvil]:
		f.props[anvil] = {"kind": "anvil"}
	# The slimes rescued in Pip's second event live in a compost pit by the door.
	if G.flag("pip_02") and not has_kind(f, "compost"):
		f.props[FarmModel.idx(FarmModel.SPOTS["compost"].x, FarmModel.SPOTS["compost"].y)] = {"kind": "compost"}
	_caves(f)
	f.supply["manorPond"] = 48 if G.flag("grotto_shortcut") else 24
	f.supply["spring"] = 120 if G.flag("grotto_bottom") else 60
	f.compute_water()

static func has_kind(f: FarmModel, kind: String) -> bool:
	for k in f.props:
		if f.props[k]["kind"] == kind:
			return true
	return false

## Hedged on every open side (the terrace wall closes the north) with a chained gate in the south, until the deed is bought at
## Moss & Key: no unseen wall. Inside, three apple trees and nothing else.
static func _orchard(f: FarmModel) -> void:
	var ring: Array = []
	for y in range(15, 23):
		ring.append(Vector2i(44, y))
		ring.append(Vector2i(56, y))
	for x in range(45, 56):
		ring.append(Vector2i(x, 22))
	for at: Vector2i in ring:
		var k := FarmModel.idx(at.x, at.y)
		var kind := f.kind_at(k)
		if f.orchard_shut:
			var bare: bool = (kind == "" or kind in SOFT) and not f.canal[k] and not f.pipe[k] and not f.crops.has(k)
			if bare and not f.is_water(f.ground[k]):
				f.props[k] = {"kind": "orchard-gate" if at == Vector2i(50, 22) else "orchard-hedge"}
		elif kind == "orchard-gate" or kind == "orchard-hedge":
			f.props.erase(k)
	for y in range(15, 22):
		for x in range(44, 56):
			var k := FarmModel.idx(x, y)
			if is_orchard_tree(k):
				if f.kind_at(k) != "apple-tree":
					f.props[k] = {"kind": "apple-tree"}
			elif f.kind_at(k) in ["apple-tree", "cherry-blossom"]:
				f.props.erase(k)

static func is_orchard_tree(k: int) -> bool:
	for t in ORCHARD_TREES:
		if FarmModel.idx(t[0], t[1]) == k:
			return true
	return false

## The two cave mouths on the top terrace, and a trodden lane from each stair up to its cave, so neither can be walled in by boulders.
static func _caves(f: FarmModel) -> void:
	for k in f.props.keys():
		if f.props[k]["kind"] in ["grotto-door", "frost-door"]:
			f.props.erase(k)
	for door in [["grotto-door", FarmModel.DOORS["grotto"]], ["frost-door", FarmModel.DOORS["frost"]]]:
		var at: Vector2i = door[1]
		for dy in range(-3, 3):
			for dx in range(-2, 3):
				if FarmModel.inside(at.x + dx, at.y + dy):
					f.props.erase(FarmModel.idx(at.x + dx, at.y + dy))
		f.props[FarmModel.idx(at.x, at.y)] = {"kind": door[0]}
	_lane(f, 22, 5, 23, 13)
	_lane(f, 13, 5, 23, 6)
	# The frost cave's way down. The steps at 46 land inside the Orchard Rise, which is chained until its deed is bought: so the
	# steps everyone uses stand just west of the hedge, and the old pair is wall until the orchard is hers.
	_step(f, 42, true)
	_step(f, 43, true)
	_step(f, 46, not f.orchard_shut)
	_step(f, 47, not f.orchard_shut)
	_lane(f, 42, 5, 43, 13)
	_lane(f, 42, 5, 48, 6)
	if not f.orchard_shut:
		_lane(f, 46, 7, 47, 13)

static func _lane(f: FarmModel, x0: int, y0: int, x1: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var k := FarmModel.idx(x, y)
			if f.ground[k] == Defs.M["pond"] or f.canal[k] or f.pipe[k] or f.crops.has(k):
				continue
			if f.ground[k] != Defs.M["tilled"]:
				f.ground[k] = Defs.M["path"]
			if f.kind_at(k) in LANE_CLEARS:
				f.props.erase(k)

static func _step(f: FarmModel, x: int, open: bool) -> void:
	var k := FarmModel.idx(x, 14)
	if f.canal[k] or f.pipe[k]:
		return
	f.ground[k] = Defs.M["path"] if open else Defs.M["wall"]
	f.cliff[k] = 0 if open else 1
	if open:
		f.props.erase(k)

## The nine beds under the glass, and the way in kept clear. Whatever wild thing stood there is taken away.
## Returns the cells it was taken from.
static func frame_beds(f: FarmModel) -> Array:
	var gone: Array = []
	var r := FarmModel.FRAME
	for y in range(r[1], r[3] + 1):
		for x in range(r[0] - 1, r[2] + 1):
			var door: bool = x < r[0]
			if door and y != r[1] + 1:
				continue
			var k := FarmModel.idx(x, y)
			if f.props.has(k) and not f.crops.has(k):
				f.props.erase(k)
				gone.append(k)
			if not door and f.is_free(x, y):
				f.ground[k] = Defs.M["tilled"]
			# a trodden step at the door
			if door and f.ground[k] != Defs.M["pond"] and not f.canal[k] and not f.crops.has(k) and f.ground[k] != Defs.M["tilled"]:
				f.ground[k] = Defs.M["path"]
	return gone

# ---- Sprocket's work of the day, counted here because the night can fall while she is away from the farm ----
## How many beds it has watered ("w") or crops it has cut ("h") today, after adding `add`.
static func sprocket_count(what: String, add := 0) -> int:
	_sprocket_day(int(G.s["day"]))
	if add:
		G.set_flag("sprocket_" + what, int(G.flag("sprocket_" + what)) + add)
	return int(G.flag("sprocket_" + what))

static func _sprocket_day(day: int) -> void:
	if int(G.flag("sprocket_day")) != day:
		G.set_flag("sprocket_day", day)
		G.set_flag("sprocket_w", 0)
		G.set_flag("sprocket_h", 0)

## The day is over: the rest of its dozen and its dozen are done at once. Returns [beds, crops] it managed in the day that ended.
static func sprocket_finish(f: FarmModel, day: int) -> Array:
	_sprocket_day(day)
	for k in f.crops.keys():
		var x: int = k % FarmModel.FW
		var y: int = k / FarmModel.FW
		if int(G.flag("sprocket_h")) < SPROCKET_DOZEN and f.ripe(x, y):
			var got := f.harvest(x, y)
			if got != "":
				G.give(got)
				G.set_flag("sprocket_h", int(G.flag("sprocket_h")) + 1)
		elif int(G.flag("sprocket_w")) < SPROCKET_DOZEN and f.parched(k) and f.water_by_hand(x, y):
			G.set_flag("sprocket_w", int(G.flag("sprocket_w")) + 1)
	return [int(G.flag("sprocket_w")), int(G.flag("sprocket_h"))]
