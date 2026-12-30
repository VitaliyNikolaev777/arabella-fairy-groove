class_name FarmTools
extends RefCounted
## What the tool button does on the farm with whatever she is holding, on the tile in front of her. (useTool in Game/src/scenes/farm.ts)

const WILD_CUTTINGS := ["thistle", "dandelions", "daisies", "tuft", "leaves"]

var yard: Node
var f: FarmModel
var _tx := 0
var _ty := 0
var _k := 0

func _init(y: Node) -> void:
	yard = y
	f = yard.farm

func use() -> void:
	_tx = yard.tx
	_ty = yard.ty
	if not FarmModel.inside(_tx, _ty):
		return
	_k = FarmModel.idx(_tx, _ty)
	var id := G.selected()
	if id == "sickle":
		yard.player.swing(_cut.bind(_tx, _ty))
		return
	if yard.player.busy():
		return
	var def: Dictionary = Defs.item(id)
	match str(def["kind"]):
		"tool":
			match id:
				"can": _water()
				"hoe": _hoe()
				"shovel": _dig()
				"pick": _pick()
		"seed": _sow(id)
		"place": _set_down(id)
		"crop": _bite(id, def)

func _tired() -> void:
	Hud.toast("Too tired. Eat something or sleep.", 1400)

## The squares a tool or a seed goes to: the one in front of her, and with what she has found underground the two behind it as well.
## (Each can be put aside on the Gear page: the second flag.)
const LONG := {"can": ["has_deep_can", "deep_can_off"], "shovel": ["has_ice_shovel", "ice_shovel_off"], "hoe": ["has_magnet_hoe", "magnet_hoe_off"]}
func row(id: String) -> Array:
	var out: Array = [Vector2i(yard.tx, yard.ty)]
	var tool: Array = LONG.get(id, ["has_pouch", "pouch_off"])
	if not G.flag(tool[0]) or G.flag(tool[1]):
		return out
	var d := Vector2i(yard.player.dir())
	for i in [1, 2]:
		var c: Vector2i = out[0] + d * i
		if FarmModel.inside(c.x, c.y) and f.elev[FarmModel.idx(c.x, c.y)] == f.elev[FarmModel.idx(out[0].x, out[0].y)]:
			out.append(c)
	return out

func dry_bed(c: Vector2i) -> bool:
	var k := FarmModel.idx(c.x, c.y)
	return f.ground[k] == Defs.M["tilled"] and not f.wet[k]

func free_bed(c: Vector2i) -> bool:
	var k := FarmModel.idx(c.x, c.y)
	return f.ground[k] == Defs.M["tilled"] and not f.crops.has(k) and not f.props.has(k)

## Beds to be: grass that can be tilled.
func fresh(c: Vector2i) -> bool:
	return f.is_free(c.x, c.y) and f.ground[FarmModel.idx(c.x, c.y)] != Defs.M["tilled"]

## Ground a canal can be dug in. (Filling one in again is done a square at a time.)
func diggable(c: Vector2i) -> bool:
	var k := FarmModel.idx(c.x, c.y)
	return not f.canal[k] and not f.stair_at(c.x, c.y) and not FarmModel.wall(k) and not f.house_at(c.x, c.y) and not f.props.has(k) and not f.crops.has(k) \
		and not f.pipe[k] and not f.is_water(f.ground[k])

func _pay(vigor: int) -> bool:
	if G.spend_vigor(vigor):
		return true
	_tired()
	return false

# ---- the sickle ----
func _cut(combo: int, tx: int, ty: int) -> void:
	var k := FarmModel.idx(tx, ty)
	Sfx.play("sickle-%d" % combo, 0.7)
	if Fight.sickle_strike(yard.player, yard.enemies, combo, yard.player.struck):
		Hud.toast("Level %d!" % G.s["level"])
	var kind := f.kind_at(k)
	var def: Dictionary = Defs.prop(kind)
	var cut := str(def.get("cut", ""))
	if kind != "" and cut == "sickle":
		yard.remove_prop(k)
		Sfx.play("cut-weed")
		var drop := str(def.get("drop", ""))
		if drop != "":
			G.give(drop)
			Hud.toast("+1 %s" % Defs.item(drop)["name"], 900)
	elif kind != "" and cut == "pick":
		Hud.toast("Too tough for a sickle. This needs a pickaxe.", 1400)
	elif kind == "thistle" and combo == 1:
		Hud.toast(Story.text("farm.thistle_hoe"), 1600)
	var clean := f.clean[k] > 0
	var got := f.harvest(tx, ty)
	if got == "":
		return
	var crop: Dictionary = Defs.CROPS[got]
	Sfx.play("harvest-big" if crop["sell"] >= 60 else "harvest")
	G.give(got)
	G.set_flag("harvested")
	yard.redraw_crop(k)
	G.add_xp(2)
	if not G.flag("first_" + got):
		G.set_flag("first_" + got)
		var b: Dictionary = Story.one("first." + got)
		if not b.is_empty():
			Bark.say(yard, yard.player.px, yard.player.py, b["text"])
	var bonus := clean and _clean_bonus()
	if bonus:
		G.give(got)
	Hud.toast(("+2 %s: clean water" if bonus else "+1 %s") % crop["name"], 900)

## Filtered water: every fourth harvest from it yields a second crop.
func _clean_bonus() -> bool:
	f.clean_harvests += 1
	return f.clean_harvests % 4 == 0

## A Reap cuts everything ripe or weedy in the three-by-three patch around her.
func reap_patch() -> void:
	var px := int(floor(yard.player.px / Defs.TW))
	var py := int(floor((yard.player.py - 10) / Defs.TH))
	var got: Dictionary = {}   # name -> how many
	var add := func(what: String) -> void: got[what] = int(got.get(what, 0)) + 1
	for y in range(py - 1, py + 2):
		for x in range(px - 1, px + 2):
			if not FarmModel.inside(x, y):
				continue
			var k := FarmModel.idx(x, y)
			var def: Dictionary = Defs.prop(f.kind_at(k))
			if str(def.get("cut", "")) == "sickle":
				yard.remove_prop(k)
				var drop := str(def.get("drop", ""))
				if drop != "":
					G.give(drop)
					add.call(Defs.item(drop)["name"])
				continue
			var clean := f.clean[k] > 0
			var crop := f.harvest(x, y)
			if crop == "":
				continue
			G.give(crop)
			G.set_flag("harvested")
			yard.redraw_crop(k)
			G.add_xp(2)
			add.call(Defs.CROPS[crop]["name"])
			if clean and _clean_bonus():
				G.give(crop)
				add.call(Defs.CROPS[crop]["name"])
	if got.is_empty():
		return
	Sfx.play("harvest")
	Hud.toast(", ".join(got.keys().map(func(n: String) -> String: return "+%d %s" % [got[n], n])), 1300)

# ---- can, hoe, shovel, pickaxe ----
func _water() -> void:
	var tx := _tx
	var ty := _ty
	if f.near_water(tx, ty) and G.s["can"] < 20:
		yard.player.swing(func(_c: int) -> void:
			G.s["can"] = 20
			Sfx.play("water-refill")
			Hud.toast("Watering can filled", 900)
		, "water")
		return
	if G.s["can"] <= 0:
		Hud.toast("The can is empty. Fill it at water.", 1400)
		return
	var beds := row("can").filter(dry_bed)
	if beds.is_empty() or not _pay(1):
		return
	yard.player.swing(func(_c: int) -> void:
		Sfx.play("water-can")
		for c: Vector2i in beds:
			if G.s["can"] > 0 and f.water_by_hand(c.x, c.y):
				G.s["can"] -= 1
		yard.sync_ground()
	, "water")

func _hoe() -> void:
	var tx := _tx
	var ty := _ty
	var k := _k
	var kind := f.kind_at(k)
	var tilled: bool = f.ground[k] == Defs.M["tilled"]
	if f.crops.has(k) and not f.ripe(tx, ty):
		_dig_out(k)
	elif kind != "" and str(Defs.prop(kind).get("cut", "")) == "hoe":
		if not _pay(2):
			return
		yard.player.swing(func(_c: int) -> void:
			if f.kind_at(k) != kind:
				return
			Sfx.play("dig")
			yard.remove_prop(k)
			# With Pip's almanac read she knows how to take a weed so that it comes up double.
			G.give("thistle" if kind == "hedge-thistle" else kind, 2 if G.flag("almanac") and kind in WILD_CUTTINGS else 1)
			f.compute_water()
			yard.sync_ground()
		, "hoe")
	elif kind == "" and (f.canal[k] > 1 or f.pipe[k] > 1 or f.bridge[k] or f.filter[k]):
		yard.player.swing(func(_c: int) -> void:
			var got := f.unfit(tx, ty)
			if got != "":
				Sfx.play("pipe-remove")
				G.give(got, f.took)
				Hud.toast("Took up the %s" % Defs.item(got)["name"], 1000)
				yard.sync_ground()
		, "hoe")
	elif f.pipe[k] and kind == "":
		yard.player.swing(func(_c: int) -> void:
			if f.lift_pipe(tx, ty):
				Sfx.play("pipe-remove")
				G.give("pipe")
				yard.sync_ground()
		, "hoe")
	elif f.is_free(tx, ty) and not tilled:
		if not _pay(2):
			return
		var beds := row("hoe").filter(fresh)
		yard.player.swing(func(_c: int) -> void:
			Sfx.play("hoe")
			for c: Vector2i in beds:
				f.till(c.x, c.y)
			yard.sync_ground()
		, "hoe")
	elif tilled and not f.crops.has(k) and kind == "":
		# A second stroke on an empty bed smooths it back to grass (asked on build 15).
		yard.player.swing(func(_c: int) -> void:
			if f.untill(tx, ty):
				Sfx.play("hoe")
				yard.sync_ground()
		, "hoe")
	elif f.ground[k] == Defs.M["marsh"]:
		Hud.toast("Too wet to till. The marsh would have to be drained first.", 1600)

## A wrong sowing can be dug out again. The seed comes back only if it has not grown at all; the bed stays tilled.
func _dig_out(k: int) -> void:
	if not _pay(1):
		return
	var sown: Dictionary = f.crops[k]
	yard.player.swing(func(_c: int) -> void:
		if not f.crops.has(k):
			return
		Sfx.play("dig")
		var back: bool = sown["days"] == 0
		f.crops.erase(k)
		yard.redraw_crop(k)
		if back:
			G.give("seed-" + str(sown["id"]))
		Hud.toast(("Dug up the %s seed" if back else "Dug out the %s") % Defs.CROPS[sown["id"]]["name"], 1100)
		yard.sync_ground()
	, "hoe")

func _dig() -> void:
	if not _pay(3):
		return
	var tx := _tx
	var ty := _ty
	var k := _k
	var more := row("shovel").slice(1).filter(diggable) if diggable(Vector2i(tx, ty)) else []
	yard.player.swing(func(_c: int) -> void:
		if not f.canal[k] and (f.stair_at(tx, ty) or FarmModel.wall(k)):
			Sfx.play("ui-error")
			Hud.toast(Story.text("farm.wall_stays"), 4200)
			return
		if f.canal[k] and f.filter[k]:
			Sfx.play("ui-error")
			Hud.toast("A triple filter is set here. Take it off with the hoe first.", 2600)
			return
		var was: int = yard.wet_canals()
		if not f.dig(tx, ty):
			G.s["vigor"] += 3
			return
		for c: Vector2i in more:
			f.dig(c.x, c.y)
		Sfx.play("dig")
		yard.sync_ground()
		if f.canal[k] and f.above_creek(tx, ty) and G.once_per_day("hint_gully"):
			Hud.toast(Story.text("farm.gully"), 5200)
		yard.water_sound(was)
	, "dig")

func _pick() -> void:
	var k := _k
	var kind := f.kind_at(k)
	var def: Dictionary = Defs.prop(kind)
	if kind == "" or str(def.get("cut", "")) != "pick" or not _pay(4):
		return
	yard.player.swing(func(_c: int) -> void:
		if f.kind_at(k) != kind:
			return
		var drop := str(def.get("drop", ""))
		Sfx.play("chop" if drop == "wood" else "break-rock")
		yard.remove_prop(k)
		if drop != "":
			G.give(drop, 2)
			Hud.toast("+2 %s" % Defs.item(drop)["name"], 900))

# ---- sowing, setting down, a bite ----
func _sow(id: String) -> void:
	var crop: Dictionary = Defs.CROPS[id.substr(5)]
	var called := Lang.t(crop["name"])
	var by_night := bool(crop.get("night", false))
	if by_night:
		if not G.is_night():
			Hud.toast(Story.text("farm.night_seed", {"crop": called}), 1600)
			return
		if not G.flag("lumi_01") and not yard.folk.lit(_tx, _ty):
			Hud.toast(Story.text("farm.lantern_circle"), 1600)
			return
	var beds := row(id).filter(free_bed)
	if beds.is_empty():
		Hud.toast("Seeds need tilled, empty soil.", 1200)
		return
	Sfx.play("sow-row" if beds.size() > 1 else "plant")
	for c: Vector2i in beds:
		if G.have(id) < 1 or (by_night and not G.flag("lumi_01") and not yard.folk.lit(c.x, c.y)):
			break
		if f.plant(c.x, c.y, crop["id"]):
			G.give(id, -1)
			yard.redraw_crop(FarmModel.idx(c.x, c.y))
	if by_night:
		Tale.lumi_sown()
	var told := "told_%s_%s" % [crop["id"], G.season()]
	if not str(crop["seasons"]).contains(G.season()) and not G.flag(told):
		G.set_flag(told)
		var when := ", ".join(Array(str(crop["seasons"]).split(" ")).map(func(s: String) -> String: return Lang.t(s)))
		Hud.toast("%s will sit and wait: it grows in %s." % [called, when], 2600)

func _set_down(id: String) -> void:
	match id:
		"fertiliser":
			if f.feed(_tx, _ty):
				Sfx.play("compost")
				Sfx.play("grow")
				G.give(id, -1)
				yard.redraw_crop(_k)
				Hud.toast("The crop perks up: a day further on.", 1400)
			else:
				Hud.toast("Feed it to a growing crop that has not been fed yet.", 1600)
		"sluice", "sluice-valve", "footbridge": _set_fitting(id)
		"triple-filter": _set_filter()
		"pipe": _lay_pipe()
		_: _stand_up(id)

func _set_fitting(id: String) -> void:
	if id == "footbridge" and f.bridge_span(_tx, _ty).is_empty() and (f.canal[_k] or f.is_water(f.ground[_k])):
		Hud.toast("A footbridge spans two tiles of water, no more and no less: the creek, or a canal dug two wide.", 3000)
		return
	var set_it := false
	match id:
		"sluice": set_it = f.set_gate(_tx, _ty)
		"sluice-valve": set_it = f.set_valve(_tx, _ty)
		"footbridge": set_it = f.set_bridge(_tx, _ty)
	if not set_it:
		Hud.toast({"sluice": "A sluice gate goes on a plain stretch of canal.", "sluice-valve": "A valve goes on a plain length of pipe.", "footbridge": "Planks go over a canal or the creek, two tiles of water at most."}[id], 1400)
		return
	Sfx.play("bridge-build" if id == "footbridge" else "pipe-place")
	Sfx.play("craft", 0.4)
	G.give(id, -1)
	f.compute_water()
	yard.sync_ground()

## The filter is set in the canal itself, and cleans what the water reaches after it.
func _set_filter() -> void:
	if not f.set_filter(_tx, _ty):
		Hud.toast("A triple filter is set in a plain stretch of canal: no gate, no bridge. Put it where the water comes in, upstream of the beds.", 3600)
		return
	Sfx.play("pipe-place")
	Sfx.play("craft", 0.4)
	G.give("triple-filter", -1)
	yard.sync_ground()
	Hud.toast("Set in the canal. The water is clean from here on: beds it reaches after the filter give a second crop now and then." if f.filled[_k] else "Set in the canal, but this stretch is dry. It cleans once water runs through it.", 4200)

func _lay_pipe() -> void:
	if not f.lay_pipe(_tx, _ty):
		Hud.toast("A pipe cannot go there.", 1000)
		return
	Sfx.play("pipe-place")
	G.give("pipe", -1)
	yard.sync_ground()
	# Say at once whether this piece is carrying water, and if not, why: pipes join edge to edge (never corner to corner) back to a running pump.
	if f.powered[_k]:
		Hud.toast("Water is running: it comes out at this open end and wets the beds around it." if f.outlet[_k] else "Joined: water is running through.", 2200)
		return
	var pumps := f.props.keys().filter(func(k: int) -> bool: return Defs.is_pump(f.kind_at(k)))
	var idle := pumps.map(func(k: int) -> String: return f.pump_idle(k))
	if pumps.is_empty():
		Hud.toast("Dry. A pipe needs a pump: set one beside water, and start the pipe on the tile right next to it.", 3600)
	elif "" in idle:
		Hud.toast("Dry. Not joined to the pump, or too far from it: pipes join edge to edge, not corner to corner, starting on a tile right beside the pump.", 3800)
	else:
		Hud.toast("Dry. The pump is not running: %s." % idle[0], 3800)

## Anything that stands on a tile: pumps, sprinklers, braziers, reservoirs, a thistle for the hedge.
func _stand_up(id: String) -> void:
	if not f.is_free(_tx, _ty):
		Hud.toast("No room there.", 1000)
		return
	if Defs.is_pump(id) and not f.near_water(_tx, _ty):
		Hud.toast("A pump has to stand beside water.", 1400)
		return
	f.props[_k] = {"kind": "hedge-thistle" if id == "thistle" else id}
	yard.redraw_prop(_k)
	if yard.touches(_k):
		yard.ghost = _k
	G.give(id, -1)
	Sfx.play("plant" if id == "thistle" else ("sprinkler" if id == "sprinkler" else "craft"), 0.7)
	if id == "thistle":
		G.set_flag("thistles_planted", yard.thistles_planted() + 1)
		Tale.refresh_objective(yard.thistles_planted())
	f.compute_water()
	yard.sync_ground()
	if id == "sprinkler" and not G.flag("react_sprinkler"):
		G.set_flag("react_sprinkler")
		Barks.react("sprinkler", 600)
	if Defs.is_pump(id):
		var why := f.pump_idle(_k)
		if not G.flag("built_" + id):
			Barks.shout("bark.arabella.pump", Defs.PUMPS.keys().find(id), 1900)
		elif why == "":
			Barks.react("pump-running", 1900)
		G.set_flag("built_" + id)
		var called := Lang.t(Defs.PUMPS[id]["name"])
		Hud.toast(("%s: %s." % [called, why]) if why != "" else "%s is running. Lay pipes from it." % called, 1800)

func _bite(id: String, def: Dictionary) -> void:
	if G.s["hp"] >= G.s["maxHp"] and G.s["vigor"] >= G.s["maxVigor"]:
		return
	Sfx.play("eat")
	G.give(id, -1)
	G.s["hp"] = mini(G.s["maxHp"], int(G.s["hp"]) + 4)
	G.s["vigor"] = mini(G.s["maxVigor"], int(G.s["vigor"]) + 12)
	Hud.toast("Ate a raw %s. Cooking will do better." % def["name"], 1400)
