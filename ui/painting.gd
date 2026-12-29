extends Control
## The painted scene behind a conversation and the people standing in front of it: story paintings, posed stand-ins, the talking
## figures who walk in and out, the little bubbles over their heads, comic panels, a thing held up to be looked at, and the long
## picture behind the credits. All of it lies over the world and under the words.

const CAST := ["arabella", "pip", "ember", "lumi", "bramble", "shadow", "barnaby", "saffron", "nerine", "vesper", "rivet", "maris", "chime", "sprocket"]
const VILLAGERS := ["barnaby", "saffron", "nerine", "vesper", "rivet", "maris", "chime", "sprocket"]
const EMPRESS_POSES := ["contempt", "mocking", "fury", "wavering", "kneeling", "relief"]
const TRUE_POSES := {"calm": "calm", "resolve": "resolve", "tender": "tender", "joy": "laugh", "blush": "tender", "sad": "tender", "anger": "resolve", "surprise": "calm"}
## How much larger than a fairy's cell each villager is drawn, so that the faces come out the same size. Measured on the paintings.
const FIG_BIG := {"barnaby": 1.6, "chime": 1.85, "saffron": 1.85, "maris": 1.9, "nerine": 1.9, "rivet": 1.9, "vesper": 1.9}

## The painting up now, or "".
var key := ""
var _art: TextureRect
var _cast_box: Control      # posed stand-ins
var _held_box: Control      # a thing held up
var _fig_box: Control       # the talking figures
var _panel_box: Control     # comic panels
var _bubble_box: Control
## Comic panels asked for above the black of a fade (a dream told in the dark). The Hud puts this layer over its veil.
var late_box: Control

var _cast: Array = []       # { rect, x, near }
var _figs: Dictionary = {}  # who -> { rect, right, slot }

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art = TextureRect.new()
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)
	_cast_box = _layer()
	_held_box = _layer()
	_fig_box = _layer()
	_panel_box = _layer()
	_bubble_box = _layer()
	for box in [_cast_box, _held_box, _fig_box, _panel_box, _bubble_box]:
		add_child(box)
	late_box = _layer()

static func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func W() -> float:
	return get_viewport_rect().size.x
func H() -> float:
	return get_viewport_rect().size.y

static func _picture(tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

# ---- the painting ----
## Put a painting up at once (the Hud does the fade). `cast`: [texture, x as a part of the screen, flip, near].
func show_art(key_: String, cast: Array = []) -> void:
	key = key_
	_art.texture = Tex.tex(key_)
	_clear_people()
	# Now and then somebody stands in the picture. The models have no expressions, so this is kept for scenes where a pose says enough.
	for c: Array in cast:
		if not Tex.exists(c[0]):
			continue
		var r := _picture(Tex.tex(c[0]))
		r.flip_h = c.size() > 2 and bool(c[2])
		_cast_box.add_child(r)
		_cast.append({"rect": r, "x": float(c[1]), "near": c.size() > 3 and bool(c[3])})
	_place_cast()

func hide_art() -> void:
	key = ""
	_art.texture = null
	_clear_people()

func _clear_people() -> void:
	_clear_cast()
	for f in _figs.values():
		f["rect"].queue_free()
	_figs.clear()

func _clear_cast() -> void:
	for c in _cast:
		c["rect"].queue_free()
	_cast.clear()

func _place_cast() -> void:
	for c in _cast:
		# near: close to the camera, cut at the knee by the text box, in front of a view, not standing in it
		var tall := H() * (1.02 if c["near"] else 0.46)
		var t: Texture2D = c["rect"].texture
		var wide := tall * t.get_width() / t.get_height()
		c["rect"].size = Vector2(wide, tall)
		c["rect"].position = Vector2(W() * c["x"] - wide / 2, (H() + tall * 0.2 if c["near"] else H() - 372.0) - tall)

# ---- the talking figures ----
static func first_name(who: String) -> String:
	return who.to_lower().get_slice(" ", 0)

func has_figure(who: String) -> bool:
	return _figs.has(first_name(who))

## Somebody stands in the picture (walking in if they were not there yet), in this pose. False when they cannot: no painting is up,
## three stand there already, or there is no figure of them.
func stand(name_: String, side := "", pose := "calm") -> bool:
	var who := first_name(name_)
	if key == "" or not who in CAST:
		return false
	var fresh := not _figs.has(who)
	if fresh and _figs.size() >= 3:
		return false
	var right: bool = _side_for(who, side) if fresh else _figs[who]["right"]
	var tex := _pose_key(who, pose, right)
	if tex == "":
		if not fresh:
			_figs[who]["rect"].queue_free()
			_figs.erase(who)
		return false
	if fresh:
		_clear_cast()   # posed stand-ins give way to the real figures
		# The first place on that side nobody stands in: counting heads put a newcomer on top of whoever was left when the nearer
		# one had walked off (build 15, the fair: Lumi behind Ember).
		var taken := _figs.values().filter(func(f: Dictionary) -> bool: return f["right"] == right).map(func(f: Dictionary) -> int: return f["slot"])
		var slot := 0
		while slot in taken:
			slot += 1
		var r := _picture(null)
		_fig_box.add_child(r)
		_figs[who] = {"rect": r, "right": right, "slot": slot, "off": 0.0}
	_figs[who]["rect"].texture = Tex.tex(tex)
	_figs[who]["true"] = tex.contains("finale-figures-true")
	_place_figure(who)
	if fresh:
		_walk_in(who)
	return true

func _side_for(who: String, side: String) -> bool:
	if side != "":
		return side == "right"
	var rights := _figs.values().filter(func(f: Dictionary) -> bool: return f["right"]).size()
	var lefts := _figs.size() - rights
	if who == "arabella":
		return rights <= lefts and lefts > 0
	return lefts > rights or (lefts == rights and lefts > 0)

## Which painting shows this person in this mood, facing the middle; the calm one if there is no such mood.
func _pose_key(who: String, pose: String, right: bool) -> String:
	var L := "-left" if right else ""
	var want := "st-cutscene-%s-%s%s" % [who, pose, L]
	var calm := "st-cutscene-%s-calm%s" % [who, L]
	if who in VILLAGERS:
		# The villagers have two moods each: anything glad is joy, the rest calm. Sprocket is calm or alarmed.
		var mood := "joy" if pose in ["joy", "blush", "tender"] else "calm"
		if who == "sprocket":
			mood = "alarm" if pose in ["surprise", "anger", "sad", "alarm"] else "calm"
		want = "st-cutscene-villagers-cutscene-%s-%s%s" % [who, mood, L]
		calm = "st-cutscene-villagers-cutscene-%s-calm%s" % [who, L]
	elif who == "shadow":
		# The Shadow has her own six poses.
		want = "st-finale-figures-empress-%s%s" % [pose if pose in EMPRESS_POSES else "contempt", L]
		calm = "st-finale-figures-empress-contempt" + L
	elif who == "arabella" and pose == "reach":
		want = "st-finale-figures-arabella-reach" + L
	elif who == "arabella" and Hud.true_form:
		# in the good ending she stands in her true form
		want = "st-finale-figures-true-%s%s" % [TRUE_POSES.get(pose, "calm"), L]
	elif who == "arabella" and Hud.notched():
		# her horn carries the notch once the gate is sealed
		want = "st-cutscene-arabella-notch-%s-notch%s" % [pose, L]
	return want if Tex.exists(want) else (calm if Tex.exists(calm) else "")

func _place_figure(who: String) -> void:
	var f: Dictionary = _figs[who]
	var t: Texture2D = f["rect"].texture
	# The villagers are painted head to foot in the same cell the fairies fill from the waist up, so beside them they came out
	# small: they are drawn nearly twice as big and stand lower, the legs off the bottom of the screen, heads level with the others.
	# Bramble is the tall one in the world, so her figure stands a head above theirs here as well: larger from the feet up, not lowered.
	var up := 1.12 if who == "bramble" else 1.0
	# Her true form is painted head to foot like the villagers (build 18): 1.6 times as big, lowered the same way.
	var big := 1.0
	if f["true"]:
		big = 1.6
	elif who in VILLAGERS and who != "sprocket":
		big = FIG_BIG.get(who, 1.8)
	# The paintings end a hair above the bottom of their cell (about one part in seventy is empty), which showed as a gap under the
	# legs once the text box was hidden. The figure is drawn that much larger from the head down: the head stays where it was.
	var gap := 0.014
	var tall := H() * 0.8 * big * up / (1.0 - gap)
	var wide := tall * t.get_width() / t.get_height()
	var foot := H() + tall * gap + (big - 1.0) * H() * 0.8 * 0.94
	# room for two a side without one hiding the other
	var x: float = W() * (0.82 - f["slot"] * 0.22) if f["right"] else W() * (0.18 + f["slot"] * 0.22)
	f["rect"].size = Vector2(wide, tall)
	f["rect"].position = Vector2(x - wide / 2 + f["off"], foot - tall)
	f["head"] = Vector2(x, maxf(90.0, foot - tall * 0.9))

func _walk_in(who: String) -> void:
	var f: Dictionary = _figs[who]
	var r: TextureRect = f["rect"]
	r.modulate.a = 0.0
	var from := 160.0 if f["right"] else -160.0
	var tw := r.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_property(r, "modulate:a", 1.0, 0.26)
	tw.tween_method(func(k: float) -> void:
		f["off"] = from * (1.0 - k)
		if _figs.get(who) == f:
			_place_figure(who)
	, 0.0, 1.0, 0.26)

func walk_off(name_: String) -> void:
	var who := first_name(name_)
	if not _figs.has(who):
		return
	var f: Dictionary = _figs[who]
	_figs.erase(who)
	var r: TextureRect = f["rect"]
	var tw := r.create_tween().set_parallel()
	tw.tween_property(r, "modulate:a", 0.0, 0.24)
	tw.tween_property(r, "position:x", r.position.x + (160.0 if f["right"] else -160.0), 0.24)
	tw.chain().tween_callback(r.queue_free)

## The one who speaks is in full light, the others a shade darker. "" lights everybody.
func light(speaker: String) -> void:
	var who := first_name(speaker)
	for n in _figs:
		_figs[n]["rect"].self_modulate = Color.WHITE if speaker == "" or n == who else Color("9d9ab8")

## A bubble over somebody's head; false when they are not in the picture.
func bubble_over(name_: String, emote: String) -> bool:
	var who := first_name(name_)
	if not _figs.has(who):
		return false
	var f: Dictionary = _figs[who]
	bubble(f["head"] + Vector2(-70 if f["right"] else 70, 0), emote)
	return true

func bubble(at: Vector2, emote: String) -> void:
	var t := Tex.tex("st-emotes-" + emote)
	if t == null:
		return
	Sfx.play("emote-pop", 0.6)
	var b := Sprite2D.new()
	b.texture = t
	b.position = at
	b.scale = Vector2.ONE * 40.0 / t.get_width()
	_bubble_box.add_child(b)
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2.ONE * 150.0 / t.get_width(), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(b, "position:y", at.y - 30, 0.22)
	tw.tween_interval(1.28)
	tw.tween_property(b, "modulate:a", 0.0, 0.3)
	tw.tween_callback(b.queue_free)

# ---- a thing held up ----
static var _disc_tex: GradientTexture2D
## A round of light `across` wide, added to what is behind it.
func _light(across: float, colour: Color) -> Sprite2D:
	if _disc_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.985, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
		_disc_tex = GradientTexture2D.new()
		_disc_tex.gradient = g
		_disc_tex.fill = GradientTexture2D.FILL_RADIAL
		_disc_tex.fill_from = Vector2(0.5, 0.5)
		_disc_tex.fill_to = Vector2(1.0, 0.5)
		_disc_tex.width = 512
		_disc_tex.height = 512
	var s := Sprite2D.new()
	s.texture = _disc_tex
	s.scale = Vector2.ONE * across / 512.0
	s.modulate = colour
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = add
	return s

## A thing held up in the middle of the screen while a scene talks about it, with a soft glow behind. Call what it returns to take
## it away.
func hold(tex: String, size_: float, glow: Color) -> Callable:
	if not Tex.exists(tex):
		return func() -> void: pass
	var at := Vector2(W() / 2, H() * 0.36)
	var halo := _light(size_ * 1.24, Color(glow, 0.0))
	halo.position = at + Vector2(0, size_ * 0.08)
	var wide := halo.scale
	var img := Sprite2D.new()
	img.texture = Tex.tex(tex)
	img.scale = Vector2(size_ / img.texture.get_width(), size_ / img.texture.get_height())
	img.position = at + Vector2(0, 40)
	img.modulate.a = 0.0
	_held_box.add_child(halo)
	_held_box.add_child(img)
	var tw := img.create_tween().set_parallel()
	tw.tween_property(img, "modulate:a", 1.0, 0.42)
	tw.tween_property(img, "position:y", at.y, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(halo, "modulate:a", 0.22, 0.6)
	var pulse := halo.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(halo, "scale", wide * 1.12, 1.4)
	pulse.tween_property(halo, "scale", wide, 1.4)
	return func() -> void:
		if not is_instance_valid(img):
			return
		pulse.kill()
		var off := img.create_tween().set_parallel()
		off.tween_property(img, "modulate:a", 0.0, 0.26)
		off.tween_property(halo, "modulate:a", 0.0, 0.26)
		off.chain().tween_callback(func() -> void:
			img.queue_free()
			halo.queue_free())

# ---- comic panels ----
## Framed pictures that pop in one after another in the upper part of the screen, slightly tilted, the way old console role-playing
## games told their big moments. Each is [texture, centre x and y as parts of the screen, width, tilt in degrees, picture scale, bare].
## `depth` over 100 puts them above a fade's black. Await it; call what it returns to take them away.
func panels(list: Array, gap_ms: float, depth: float) -> Callable:
	var made: Array = []
	for p: Array in list:
		var t := Tex.tex(p[0])
		if t == null:
			continue
		var w := float(p[3])
		var h := w * 1.08
		var zoom := float(p[5]) if p.size() > 5 else 1.0
		var bare: bool = p.size() > 6 and p[6]   # no frame of its own: a picture laid inside the panel before it
		var box := Node2D.new()
		if not bare:
			_sheet(box, Vector2(10, 12), Vector2(w + 16, h + 16), Color(0, 0, 0, 0.45))
			_sheet(box, Vector2.ZERO, Vector2(w + 16, h + 16), Color("00011e"))
			_sheet(box, Vector2.ZERO, Vector2(w + 6, h + 6), Color("f4efe1"))
			_sheet(box, Vector2.ZERO, Vector2(w - 6, h - 6), Color("1b1736"))
			box.add_child(_light(w * 0.72, Color("8fb6ff", 0.16)))
		var pic := Sprite2D.new()
		pic.texture = t
		pic.scale = Vector2.ONE * minf((w - 36) / t.get_width(), (h - 36) / t.get_height()) * zoom
		box.add_child(pic)
		box.position = Vector2(W() * p[1], H() * p[2] + 30)
		box.rotation_degrees = float(p[4]) if p.size() > 4 else 0.0
		box.modulate.a = 0.0
		box.scale = Vector2.ONE * 0.86
		(late_box if depth > 100 else _panel_box).add_child(box)
		made.append(box)
		var tw := box.create_tween().set_parallel()
		tw.tween_property(box, "modulate:a", 1.0, 0.24)
		tw.tween_property(box, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(box, "position:y", H() * p[2], 0.24)
		if gap_ms > 0:
			await get_tree().create_timer(gap_ms / 1000.0).timeout
	return func() -> void:
		for box in made:
			if is_instance_valid(box):
				var off: Tween = box.create_tween()
				off.tween_property(box, "modulate:a", 0.0, 0.22)
				off.tween_callback(box.queue_free)

func _sheet(into: Node2D, centre: Vector2, size_: Vector2, colour: Color) -> void:
	var r := ColorRect.new()
	r.color = colour
	r.size = size_
	r.position = centre - size_ / 2
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	into.add_child(r)

# ---- the credits' road ----
## A tall picture that travels upward behind the last of the credits, with short lines that come and go over it. The talk button
## hurries it; the use button hides the words, as over any painting.
func roll(tex: String, ms: float, captions: Array) -> void:
	var t := Tex.tex(tex)
	if t == null:
		return
	await Hud.fade(true, 0.6)
	hide_art()
	var img := _picture(t)
	img.size = Vector2(W(), W() * t.get_height() / t.get_width())
	_cast_box.add_child(img)
	var words: Control = load("res://ui/road_words.gd").new()
	words.lines = captions
	words.ms = ms
	_cast_box.add_child(words)
	await Hud.fade(false, 0.6)
	words.start()
	var tw := img.create_tween()
	tw.tween_property(img, "position:y", -maxf(0.0, img.size.y - H()), ms / 1000.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	while tw.is_running():
		await get_tree().process_frame
		if Inp.pressed("use") and not captions.is_empty():
			words.shown = not words.shown
			Sfx.play("ui-move", 0.5)
		elif Inp.pressed("interact") or Inp.pressed("menu"):
			tw.set_speed_scale(6.0)
	await get_tree().create_timer(1.2).timeout
	await Hud.fade(true, 0.7)
	img.queue_free()
	words.queue_free()
	await Hud.fade(false, 0.4)
