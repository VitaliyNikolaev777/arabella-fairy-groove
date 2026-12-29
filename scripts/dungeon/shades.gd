class_name DungeonShades
extends DungeonPuzzles
## The light and the weather of a room: the pitch dark of the drowned shrine, the whiteout of the snowfields, the night the
## guardians bring with them, the marks under the Empress, and Bramble's ring of frost.

const NIGHT := Color8(5, 4, 26)
## The dimness the Hud lays over every room underground; what a guardian adds comes on top of it.
const HUD_DIM := 0.28

var _shade: ColorRect          # the dark a guardian brings: it multiplies, so that lights and pale things still show in it
var _veil: Control             # drawn over the room and under the gauges
var _dark_hole: GradientTexture2D
var _snow_hole: GradientTexture2D
var _snow_wide := 1.0          # how far she can see in the snow
var _night := HUD_DIM          # how dark it is, 0 to 1
var _pulse := 0.0
var _cold := 0.0
var _heat := 0.0
var _mark: Sprite2D = null     # the picture on the floor under the Empress
var _cast: Dictionary = {}     # { ring, glow, t, mote, n } while Bramble casts
var _going: Array = []         # npcs on their way out in a column of light
var _npcs_seen := false        # false on the first frame, when who is absent has simply not been here

func _build_shades() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.material = CanvasItemMaterial.new()
	_shade.material.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_shade.color = Color.WHITE
	layer.add_child(_shade)
	_veil = Control.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.draw.connect(_draw_veil)
	layer.add_child(_veil)
	if _def.get("dark"):
		_dark_hole = _hole(Color8(4, 3, 18), [[0.078, 0.0], [0.2625, 0.35], [0.41, 0.97], [1.0, 1.0]])
	if _def.get("blizzard"):
		_snow_hole = _hole(Color8(235, 242, 255), [[0.117, 0.0], [0.364, 0.25], [0.559, 0.96], [1.0, 1.0]])
		for at: Array in _def["blizzard"]["warm"]:
			_art2("brazier-lantern", int(at[0]), int(at[1]))

## A sheet of one colour with a soft hole in the middle.
func _hole(colour: Color, stops: Array) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(s: Array) -> float: return s[0]))
	g.colors = PackedColorArray(stops.map(func(s: Array) -> Color: return Color(colour, s[1])))
	return _radial(g, 512)

func _draw_veil() -> void:
	var view := _veil.size
	var eye := get_viewport().get_canvas_transform() * Vector2(player.px, player.py - 70)
	var far := maxf(view.x, view.y)
	if _dark_hole:
		# Lumi's lantern makes the hole wider.
		_draw_hole(_dark_hole, eye, far * (2.3 if friend and friend.id == "lumi" else 1.5), view, Color8(4, 3, 18))
	if _snow_hole:
		_draw_hole(_snow_hole, eye, far * 1.35 * _snow_wide, view, Color8(235, 242, 255))

## The sheet, centred on her, and the same colour solid where the sheet does not reach.
func _draw_hole(t: Texture2D, eye: Vector2, size: float, view: Vector2, colour: Color) -> void:
	var r := Rect2(eye - Vector2(size, size) / 2.0, Vector2(size, size))
	_veil.draw_texture_rect(t, r, false)
	if r.position.x > 0:
		_veil.draw_rect(Rect2(0, 0, r.position.x, view.y), colour)
	if r.end.x < view.x:
		_veil.draw_rect(Rect2(r.end.x, 0, view.x - r.end.x, view.y), colour)
	var left := maxf(0.0, r.position.x)
	var wide := minf(view.x, r.end.x) - left
	if r.position.y > 0:
		_veil.draw_rect(Rect2(left, 0, wide, r.position.y), colour)
	if r.end.y < view.y:
		_veil.draw_rect(Rect2(left, r.end.y, wide, view.y - r.end.y), colour)

func _tick_shades(dt: float) -> void:
	_night = HUD_DIM
	if boss and boss.kind == "empress-shadow":
		_night = 0.66 if boss.stage_name() == "night" else 0.3
	elif boss and boss.kind == "hollow-wick":
		# The Hollow Wick drinks the light in slow pulses.
		_pulse += dt
		_night = HUD_DIM + 0.55 * pow(maxf(0.0, sin(_pulse * 0.8)), 2.0)
	# What is left of each colour at this darkness, less what the Hud's own dimness takes.
	var left := Color.WHITE.lerp(NIGHT, _night)
	var hud := Color.WHITE.lerp(NIGHT, HUD_DIM)
	_shade.color = Color(left.r / hud.r, left.g / hud.g, left.b / hud.b)
	if _snow_hole:
		_tick_cold(dt)
	_veil.queue_redraw()

## Whiteout: the hole in the snow follows her, and the cold bites away from fire and friends.
func _tick_cold(dt: float) -> void:
	var safe := bool(_ask("safe", false))
	_snow_wide = 1.5 if safe else 1.0
	var warm := safe
	for at: Array in _def["blizzard"]["warm"]:
		if Vector2((at[0] + 0.5) * TW - player.px, (at[1] + 0.5) * TH - player.py).length() < TW * 2.4:
			warm = true
	if warm or G.locked > 0 or enemies.is_empty():
		_cold = 0.0
		return
	_cold += dt
	if _cold > 3.5:
		_cold = 0.0
		G.s["hp"] = maxi(1, int(G.s["hp"]) - 1)
		Sfx.play("freeze", 0.4)
		Hud.toast(Story.text("room.snowfield.cold"), 900)

## Ember rock: keep moving or burn. (Only while she is free to move.)
func _tick_heat(dt: float) -> void:
	if not _def.get("hot"):
		return
	_heat = 0.0 if Inp.move().length() > 0.2 else _heat + dt
	if _heat <= 1.1:
		return
	_heat = 0.0
	G.s["hp"] = maxi(0, int(G.s["hp"]) - 1)
	Sfx.play("burn", 0.6)
	player.modulate = Color("ff9a5a")
	Fight.later(self, 0.18, func() -> void: player.modulate = Color.WHITE)
	_bark(Story.nth("bark.arabella.vents", 0))

# ---------------- the Empress's floor ----------------
## The mark on the flags under the Empress for the stage she is in, and the cold ring after.
func _floor_mark(what: String) -> void:
	if not Tex.exists("st-empress-floor-" + what):
		return
	var at := Vector2(boss.x, boss.y) if boss else Vector2(_w * TW / 2, _h * TH / 2)
	var old := _mark
	if old:
		var out := old.create_tween()
		out.tween_property(old, "modulate:a", 0.0, 0.6)
		out.tween_callback(old.get_parent().queue_free)
	_mark = Fight.picture(self, "st-empress-floor-" + what, at.x, at.y + 10, TW * 6.4, TW * 6.4 * 0.75, 0.0, true)
	_floor.move_child(_mark.get_parent(), 0)   # under the rings that warn of a blow
	_mark.modulate.a = 0.0
	_mark.create_tween().tween_property(_mark, "modulate:a", 0.7 if what == "night" else 0.9, 0.7)

# ---------------- people coming and going ----------------
func _place_npc(t: Dictionary) -> void:
	var hooks := _thing_hooks(t)
	var at := _centre(t["x"], t["y"])
	var npc := Npc.new(self, str(t["who"]), str(G.fairy_data(str(t["who"]))["name"]), at.x, at.y)
	_sorted.add_child(npc)
	_npcs.append({"npc": npc, "when": hooks.get("when"), "talk": hooks.get("talk")})

func _tick_npcs() -> void:
	for n: Dictionary in _npcs:
		var npc: Npc = n["npc"]
		var on: bool = n["when"].call() if n["when"] is Callable else true
		if not on and npc.visible and _npcs_seen:
			# she waits for the scene to finish, then goes where it can be seen
			if G.locked == 0:
				_depart(npc)
		elif not _going.has(npc):
			npc.visible = on
	_npcs_seen = true

func _npc_here(who: String) -> Npc:
	for n: Dictionary in _npcs:
		if n["npc"].visible and (who == "" or n["npc"].id == who):
			return n["npc"]
	return null

## Somebody whose reason for being in this room has ended does not blink out (build 18): she goes in a column of frost light,
## drawn thin and upward, with a few motes left behind.
func _depart(npc: Npc) -> void:
	if _going.has(npc):
		return
	_going.append(npc)
	Sfx.play("freeze", 0.6)
	var beam := Node2D.new()
	beam.position = Vector2(npc.x, npc.y + 2)
	beam.material = Fight.glow_material()
	beam.draw.connect(func() -> void: beam.draw_rect(Rect2(-45, -522, 90, 520), Color(0.749, 0.847, 1.0, 0.55)))
	beam.scale.x = 0.2
	beam.modulate.a = 0.0
	_sorted.add_child(beam)
	var light := beam.create_tween()
	light.tween_property(beam, "modulate:a", 1.0, 0.22)
	light.parallel().tween_property(beam, "scale:x", 1.0, 0.22)
	light.tween_interval(0.26)
	light.tween_property(beam, "modulate:a", 0.0, 0.22)
	light.parallel().tween_property(beam, "scale:x", 0.2, 0.22)
	light.tween_callback(beam.queue_free)
	var sp := npc.sprite
	var was := sp.scale
	sp.modulate = Color("cfe2ff")
	var tw := sp.create_tween()
	tw.tween_interval(0.2)
	tw.tween_property(sp, "scale", Vector2(was.x * 0.15, was.y * 1.7), 0.38).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(sp, "modulate:a", 0.0, 0.38).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		npc.visible = false
		sp.scale = was
		sp.modulate = Color.WHITE
		_going.erase(npc))
	for i in 8:
		var y := npc.y - randf() * 160
		Fight.effect(self, "st-fx-ice", npc.x + (randf() - 0.5) * 110, y, {"size": 30.0, "depth": npc.y + 3, "alpha": 0.9, "rise": 120.0, "delay": 0.25 + i * 0.05, "time": 0.8})

## What the Demon Did: while Bramble casts she kneels inside a ring of frost that fills in as the two minutes pass, with a pale
## glow under her and motes of ice rising off it (build 18). Everything is taken away when the casting ends.
func _tick_cast(dt: float) -> void:
	var k := float(Hearts89.casting()) if room_id == "gate-hall" else -1.0
	var who := _npc_here("bramble")
	if k < 0 or who == null:
		if not _cast.is_empty():
			for piece: CanvasItem in [_cast["ring"], _cast["glow"]]:
				var out := piece.create_tween()
				out.tween_property(piece, "modulate:a", 0.0, 0.5)
				out.tween_callback(piece.get_parent().queue_free)
			_cast = {}
			if who:
				who.sprite.modulate = Color.WHITE
				who.pose("")
				who.rest()
		return
	if _cast.is_empty():
		var ring := Fight.picture(self, "st-minigame-3-seal-ring-0", who.x, who.y - 8, 470, 215, who.y - 3)
		ring.modulate.a = 0.0
		var under := Node2D.new()
		under.position = Vector2(who.x, who.y - 4)
		under.material = Fight.glow_material()
		var glow := Node2D.new()
		glow.use_parent_material = true
		glow.position.y = -4
		glow.draw.connect(func() -> void:
			glow.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
			glow.draw_circle(Vector2.ZERO, 200.0, Color("9cc4ff")))
		under.add_child(glow)
		_sorted.add_child(under)
		_cast = {"ring": ring, "glow": glow, "t": 0.0, "mote": 0.0, "n": 0}
	var c := _cast
	c["t"] += dt
	c["mote"] -= dt
	var ring_: Sprite2D = c["ring"]
	var n := mini(4, int(k * 5))
	var pulse := sin(c["t"] * 3.2)
	if n != c["n"]:
		c["n"] = n
		ring_.texture = Tex.tex("st-minigame-3-seal-ring-%d" % n)
		Fight.flash(self, Color8(150, 190, 255), 0.18)
		Sfx.play("freeze", 0.5)
	# A ring lying on the floor: wide and squat, breathing a little. (Squashed, so it must not turn: it would wobble like a plate.)
	ring_.scale = Vector2((470 + pulse * 14) / ring_.texture.get_width(), (215 + pulse * 6) / ring_.texture.get_height())
	ring_.modulate.a = minf(0.95, c["t"] * 2)
	c["glow"].scale = Vector2.ONE * (1 + pulse * 0.08)
	c["glow"].modulate.a = 0.2 + 0.12 * (pulse + 1) / 2 + k * 0.15
	# She kneels to it, staff down, looking toward whichever side Arabella is fighting on, and rises a breath with each pulse.
	who.pose("cast", TW * 2.3, player.px < who.x)
	who.sprite.modulate = Color("cfe2ff") if pulse > 0.6 else Color.WHITE
	if c["mote"] <= 0:
		c["mote"] = 0.28 - k * 0.12
		var a := randf() * TAU
		var m := Fight.effect(self, "st-fx-ice", who.x + cos(a) * 200, who.y - 8 + sin(a) * 90, {"size": 34.0, "alpha": 0.85, "depth": who.y + 60, "turn": 90.0, "rise": 150.0 + randf() * 80, "time": 1.1})
		m.rotation = randf() * TAU
