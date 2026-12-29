class_name FightDrawing
extends Node2D
## The test bench's X-ray: bodies, walls and reaches drawn over the picture, to see why something hit or did not.
## Blue: what cannot be walked through. Green: feet. Yellow: her blow. Red: how near a creature must come, and from where it attacks.

func _process(_dt: float) -> void:
	z_index = 4000
	queue_redraw()

func _oval(at: Vector2, r: float, tall: float, c: Color) -> void:
	draw_set_transform(at, 0.0, Vector2(1.0, tall))
	draw_arc(Vector2.ZERO, r, 0, TAU, 40, c, 3.0)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	var place := Stage.place
	if place == null or not "player" in place or place.player == null:
		return
	var p: Player = place.player
	var w := Walls.of(p.world)
	if w:
		var c := Vector2i(floori(p.px / Defs.TW), floori(p.py / Defs.TH))
		for y in range(c.y - 7, c.y + 8):
			for x in range(c.x - 10, c.x + 11):
				if p.world.cell_solid(x, y):
					draw_rect(Rect2(x * Defs.TW, y * Defs.TH, Defs.TW, Defs.TH), Color(0.3, 0.6, 1.0, 0.35))
		for t: Array in w._thing_list:
			if t[0] == Walls.CIRCLE:
				draw_circle(Vector2(t[1], t[2]), t[3], Color(0.3, 0.6, 1.0, 0.35))
			else:
				draw_rect(Rect2(t[1] - t[3] * 0.5, t[2] - t[4] * 0.5, t[3], t[4]), Color(0.3, 0.6, 1.0, 0.35))
	_oval(Vector2(p.px, p.py), 26, 0.4, Color.GREEN)
	if p.mode == "swing":
		draw_arc(Vector2(p.px, p.py - 4) + Vector2(p.aim.x, p.aim.y * 0.875) * Feel.now.reach, Feel.now.reach_wide, 0, TAU, 48, Color.YELLOW if p._struck else Color(1, 1, 0, 0.3), 3.0)
	for e: Enemy in place.enemies if "enemies" in place else []:
		_oval(Vector2(e.x, e.y), 20, 0.4, Color.GREEN)
		if e is Boss:
			continue
		draw_arc(Vector2(e.x, e.y), Feel.now.touch, 0, TAU, 32, Color(1, 0.2, 0.2, 0.9 if e.mode == "lunge" else 0.25), 2.0)
		draw_arc(Vector2(e.x, e.y), e._reach(), 0, TAU, 48, Color(1, 0.4, 0.2, 0.18), 2.0)
		draw_string(ThemeDB.fallback_font, Vector2(e.x - 40, e.y + 26), "%s %d" % [e.mode, e.hp], HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
