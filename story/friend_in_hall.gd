class_name FriendInHall
extends Npc
## A friend at ten hearts, in the gate hall during the last fight. She lands at her own place round the Shadow, turned to face it,
## with the thing the narrator has just described, stands in a circle of her own colour, and helps every few seconds until the end:
## Pip holds the Shadow in vines, Ember's hammer lands a blow, Lumi mends Arabella, Bramble freezes an attack marked on the floor.
## Made by Finale.ally_breaks(); she belongs to the room and goes with it.

const FRIENDS := {
	# at: the square she stands on. fx, size: the picture she lands with. every: seconds between one casting and the next.
	"pip": {"at": Vector2(5, 7.6), "fx": "st-fx-vines", "size": 300.0, "every": 10.0, "colour": Color("9be36a")},
	"ember": {"at": Vector2(14, 7.6), "fx": "st-fx-shockwave", "size": 420.0, "every": 7.5, "colour": Color("ffa24a")},
	"lumi": {"at": Vector2(4.6, 5.4), "fx": "st-fx-lantern-light", "size": 460.0, "every": 9.0, "colour": Color("ffe08a")},
	"bramble": {"at": Vector2(14.4, 5.4), "fx": "st-fx-ice", "size": 320.0, "every": 11.0, "colour": Color("9cc4ff")},
}
## Four squares between the friends and the gate, where the Shadow's own things stood: the narrator says what becomes of them.
const SPOTS := [Vector2(6.5, 5.2), Vector2(12.5, 5.2), Vector2(8, 6.6), Vector2(11, 6.6)]

var side := "right"   ## the way she faces: towards the middle of the hall

func _init(hall: Node, friend: String) -> void:
	var at: Vector2 = FRIENDS[friend]["at"]
	super(hall, friend, "", at.x * Defs.TW, at.y * Defs.TH)
	side = "right" if at.x < 9.5 else "left"

## Call it once she has been added to the hall.
func land() -> void:
	# Ember's pillars of fire stand a moment before the hammer comes down on them.
	var lead := 0.9 if id == "ember" else 0.0
	_tex(side + ("-jump" if id == "pip" else "-idle"))
	sprite.modulate.a = 0.0
	sprite.position.y = -150
	self_modulate.a = 0.0   # her shadow
	Fight.later(self, lead + 0.2, func() -> void: self_modulate.a = 1.0)
	var fall := create_tween().set_parallel()
	fall.tween_property(sprite, "modulate:a", 1.0, 0.16).set_delay(lead)
	fall.tween_property(sprite, "position:y", 0.0, 0.32).set_delay(lead).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.chain().tween_callback(func() -> void:
		place.shake(0.14, 4.0)
		_cast())
	_landing_picture(lead)
	if id == "ember":
		_burst_the_pillars(lead)
	elif id != "lumi":
		_cover_the_floor()
	_circle(lead)

## The picture she lands with. Lumi's light stays, dimmer, for the rest of the fight.
func _landing_picture(lead: float) -> void:
	var size: float = FRIENDS[id]["size"]
	var s: Sprite2D = Fight.picture(place, FRIENDS[id]["fx"], x, y - 50, size, size, y + 3)
	if s == null:
		return
	if id == "lumi":
		s.material = Fight.glow_material()
	var full := s.scale
	s.scale = full * 0.4
	s.modulate.a = 0.0
	var t := s.create_tween().set_parallel()
	t.tween_property(s, "modulate:a", 0.95, 0.26).set_delay(lead + 0.3)
	t.tween_property(s, "scale", full, 0.26).set_delay(lead + 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.chain().tween_interval(0.94)
	t.chain().tween_property(s, "modulate:a", 0.35 if id == "lumi" else 0.0, 0.7)
	if id != "lumi":
		t.chain().tween_callback(s.get_parent().queue_free)

## Pillars of fire stand round the Shadow, and Ember's hammer bursts them.
func _burst_the_pillars(lead: float) -> void:
	for at: Vector2 in SPOTS:
		# 170 by 300, standing on its foot (a tenth of the picture is below it)
		var fire: Sprite2D = Fight.picture(place, "st-fx-flame", at.x * Defs.TW, at.y * Defs.TH - 120, 170, 300, at.y * Defs.TH + 2)
		if fire == null:
			return
		var full := fire.scale
		fire.modulate.a = 0.0
		var t := fire.create_tween()
		t.tween_property(fire, "modulate:a", 0.95, 0.2)
		for i in 3:
			t.tween_property(fire, "scale:y", full.y * 1.12, 0.11)
			t.tween_property(fire, "scale:y", full.y, 0.11)
		var gone := fire.create_tween()
		gone.tween_interval(lead + 0.33)
		gone.tween_callback(t.kill)
		gone.tween_property(fire, "modulate:a", 0.0, 0.38)
		gone.parallel().tween_property(fire, "scale", Vector2(full.x * 1.9, full.y * 0.25), 0.38).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		gone.tween_callback(fire.get_parent().queue_free)
	Fight.later(self, lead + 0.33, func() -> void:
		Sfx.play("hammer-mark", 0.8)
		place.shake(0.26, 10.0))

## Pip's vines or Bramble's frost come up, one after another, where the Shadow's own things were.
func _cover_the_floor() -> void:
	for n in SPOTS.size():
		var at: Vector2 = SPOTS[n]
		Fight.later(self, 0.36 + n * 0.11, _grow.bind(FRIENDS[id]["fx"], at.x * Defs.TW, at.y * Defs.TH - 30, 230.0, 60.0 / 230.0, at.y * Defs.TH + 2, 1.5, 0.6, false))

## A picture that springs up from small to `size`, stands for a moment and fades.
func _grow(key: String, at_x: float, at_y: float, size: float, from: float, depth: float, stand_for: float, fade: float, glows: bool) -> void:
	var s: Sprite2D = Fight.picture(place, key, at_x, at_y, size, size, depth)
	if s == null:
		return
	if glows:
		s.material = Fight.glow_material()
	var full := s.scale
	s.scale = full * from
	s.modulate.a = 0.95
	var t := s.create_tween()
	t.tween_property(s, "scale", full, 0.23).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.tween_interval(maxf(0.0, stand_for - 0.23))
	t.tween_property(s, "modulate:a", 0.0, fade)
	t.tween_callback(s.get_parent().queue_free)

## A circle of her own colour on the floor under her, lit as she lands and breathing while she stands in it: she is casting, not watching.
func _circle(lead: float) -> void:
	var colour: Color = FRIENDS[id]["colour"]
	var floor_: Node2D = place.floor_layer()
	var ring := _ellipse(floor_, 125, 56, colour, 7.0, 0.95)
	var inner := _ellipse(floor_, 90, 40, colour, 3.0, 0.8)
	var glow := _ellipse(floor_, 125, 56, colour, 0.0, 0.3)
	glow.material = Fight.glow_material()
	for e: Node2D in [ring, inner, glow]:
		e.modulate.a = 0.0
		e.create_tween().tween_property(e, "modulate:a", 1.0, 0.26).set_delay(lead + 0.32)
	_breathe(glow, 1.14, 1.1, lead)
	_breathe(inner, 0.82, 1.5, lead)

func _breathe(e: Node2D, to: float, seconds: float, lead: float) -> void:
	Fight.later(e, lead + 0.6, func() -> void:
		var t := e.create_tween().set_loops().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
		t.tween_property(e, "scale", Vector2(to, to), seconds)
		t.tween_property(e, "scale", Vector2.ONE, seconds))

## An ellipse lying on the floor under her: a line this wide, or filled when `line` is 0.
func _ellipse(parent: Node2D, half_w: float, half_h: float, colour: Color, line: float, alpha: float) -> Node2D:
	var e := Node2D.new()
	e.position = Vector2(x, y - 6)
	var rim := PackedVector2Array()
	for i in 49:
		rim.append(Vector2(cos(i * TAU / 48) * half_w, sin(i * TAU / 48) * half_h))
	e.draw.connect(func() -> void:
		if line > 0:
			e.draw_polyline(rim, Color(colour, alpha), line, true)
		else:
			e.draw_colored_polygon(rim.slice(0, 48), Color(colour, alpha)))
	parent.add_child(e)
	return e

# ---- what she does on landing, and then now and then for as long as she stands there ----
func _cast() -> void:
	_help()
	match id:
		"pip":
			_tex(side + "-jump")
			var hop := create_tween()
			for i in 2:
				hop.tween_property(sprite, "position:y", -46.0, 0.17)
				hop.tween_property(sprite, "position:y", 0.0, 0.17)
			hop.tween_callback(_idle_again)
		"ember":
			if pose("hammer", Defs.TW * 2.2, side == "left"):
				Fight.later(self, 0.9, _idle_again)
			else:
				_tex(side + "-swing-1")
				Fight.later(self, 0.12, _tex.bind(side + "-swing-2"))
				Fight.later(self, 0.24, _tex.bind(side + "-swing-3"))
				Fight.later(self, 0.7, _idle_again)
		"lumi", "bramble":
			if pose("bright" if id == "lumi" else "cast", Defs.TW * 2.2, side == "left"):
				Fight.later(self, 1.8, _idle_again)
			else:
				_tex(side + "-think")
				Fight.later(self, 1.3, _idle_again)
	Fight.later(self, float(FRIENDS[id]["every"]) + randf() * 3.0, _cast)

func _idle_again() -> void:
	pose("")
	_tex(side + "-idle")

## What her casting does. Not while a scene is being told.
func _help() -> void:
	Finale.HELPED[id + "-asked"] = Finale.HELPED.get(id + "-asked", 0) + 1
	var shadow: Boss = place.boss
	var her: Player = place.player
	if shadow == null or not is_instance_valid(shadow) or shadow.dead or her == null or G.locked > 0:
		return
	match id:
		"pip":
			if shadow.root_for(1.8):
				_it_landed()
				_puff("st-fx-vines", shadow.x, shadow.y - 30, 330)
				Sfx.play("root", 0.6)
		"ember":
			Fight.later(self, 0.33, _hammer_blow)
		"lumi":
			if G.s["hp"] < G.s["maxHp"]:
				G.s["hp"] = mini(G.s["maxHp"], int(G.s["hp"]) + maxi(2, ceili(G.s["maxHp"] * 0.12)))
				_it_landed()
				_puff("st-fx-healing", her.px, her.py - 40, 260, true)
				Sfx.play("heal", 0.6)
		"bramble":
			# her frost waits for the next attack the Shadow marks, and takes that one
			if not shadow.frost_ready.is_valid():
				shadow.frost_ready = _it_landed

func _hammer_blow() -> void:
	var shadow: Boss = place.boss
	if shadow == null or not is_instance_valid(shadow) or not shadow.hammered(roundi(Enemy.sickle_power() * 1.5)):
		return
	_it_landed()
	_puff("st-fx-shockwave", shadow.x, shadow.y - 20, 420)
	Sfx.play("hammer-mark", 0.7)
	place.shake(0.18, 7.0)

## Counted for the checks; and what she calls out as it lands, over her own head, not every time.
func _it_landed() -> void:
	Finale.HELPED[id] = Finale.HELPED.get(id, 0) + 1
	if randf() < 0.6:
		Bark.say(place, x, y, Story.any_of("finale.help." + id))

func _puff(key: String, at_x: float, at_y: float, size: float, glows := false) -> void:
	_grow(key, at_x, at_y, size, 0.5, at_y + 4, 0.9, 0.5, glows)
