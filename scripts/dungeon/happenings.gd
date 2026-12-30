class_name DungeonHappenings
extends DungeonShades
## What the room does when something happens in it: pieces of story, what the creatures and guardians report, what is shouted,
## who walks with her, and the music.

## The fight tune's state, kept between rooms. t: seconds it still plays; seen: seconds something has been after her.
static var battle := {"t": 0.0, "seen": 0.0, "tune": "battle-dungeon"}

var _brawl: Dictionary         # the shared parts of a fight (Fight)
var _story := false            # a piece of story is running: the guardian waits
var _leaving := false
var _held := 0                 # locks of the room's own that must be given back if she leaves meanwhile
var _woke := false             # she has remarked on the sleeping machines
var _fallen: Sprite2D = null   # a friend lying on the floor while Arabella fights on
var _rescue := false           # Pip's three runaway slimes: not to be killed
var _caught := 0

func _go(_exit: Dictionary, _fainted := false) -> void:
	pass   # dungeon.gd

# ---------------- story ----------------
## Run a piece of story with the fight held still. If it returns "leave", she goes home afterwards.
## after: called when it is over (also when another story is already running and this one is passed over).
func tell(story: Callable, after := Callable()) -> void:
	if _story:
		if after.is_valid():
			after.call()
		return
	_story = true
	if boss:
		boss.paused = true
	Fight.tell(self, story, func(out: Variant) -> void:
		_story = false
		if boss:
			boss.paused = false
		_goal()
		if after.is_valid():
			after.call()
		if out is String and out == "leave":
			_go(_way_home()))

## The same for one of the room's own hooks ("enter", "won"), if it has it.
func _tell_hook(what: String) -> void:
	if _hooks.has(what):
		tell(_hooks[what])

func _way_home() -> Dictionary:
	var ways: Array = _def["exits"]
	for e: Dictionary in ways:
		if e["to"] == "farm":
			return e
	if _def.get("home"):
		return {"to": _def["home"], "entry": [30, 23]}
	for e: Dictionary in ways:
		if e["to"].begins_with("place:"):
			return e
	return {"to": "farm", "entry": [30, 23]}

## Coming in: what she says about the room, and the scene that belongs to it. Each once.
func _arrive() -> void:
	if enemies.any(func(e: Enemy) -> bool: return Enemy.is_elite(e.kind)):
		Fight.later(self, 0.9, func() -> void: _bark(Story.any_of("bark.arabella.elite")))
	var party := str(G.s["party"]) if G.s["party"] else ""
	# The first time in a room she has something to say about it, and whoever is with her may answer.
	if not G.flag("entered_" + room_id):
		G.set_flag("entered_" + room_id)
		var own := ""
		var reply := ""
		for e: Dictionary in Story.rows("enter." + room_id):
			if not e.get("tag"):
				own = own if own != "" else str(e["text"])
			elif e["tag"] == party and reply == "":
				reply = str(e["text"])
		Fight.later(self, 1.4, func() -> void: _bark(own))
		if reply != "":
			Fight.later(self, 3.6, func() -> void:
				if friend:
					Bark.say(self, friend.x, friend.y - Npc.head_lift(friend.id), reply, Companion.VOICE))
	# Somebody was walking with her and this is a room she goes into by herself.
	if party != "" and _ask("alone", false) and Story.has("alone." + party) and G.once_per_day("alone_" + room_id):
		Fight.later(self, 0.3, func() -> void: tell(func() -> Variant: return await Story.scene("alone." + party)))
	if _hooks.has("enter") and not G.flag("seen_" + room_id):
		G.set_flag("seen_" + room_id)
		Fight.later(self, 0.5, _tell_hook.bind("enter"))

# ---------------- what the fight reports ----------------
func _start_brawl() -> void:
	_brawl = {"scene": self,
		"on_reap": func() -> void: _cut_roots(player.px, player.py, TW * 1.9),
		"on_bond": func(did: String, by: Companion) -> void:
			# Ember's hammer also brings down any cracked block near her; Pip's vines pull the knotted roots apart.
			if did == "shatter" and _blocks.any(func(b: Dictionary) -> bool: return Vector2((b["x"] + 0.5) * TW - by.x, (b["y"] + 0.5) * TH - by.y).length() < 430):
				_shatter()
			elif did == "root":
				_cut_roots(player.px, player.py, TW * 6)
			_bond_work(did, by)}
	Fight.STOLEN.clear()
	Fight.start_fight(_brawl)

## Everything that happens in the room comes through here: from the creatures, the guardian, Arabella, her companion, and the
## stories that run in it ("spawn", "clear-all", "hold-bark").
func event(what: String, arg: Variant = null) -> void:
	Fight.event(_brawl, what, arg)
	match what:
		"player-hurt":
			shake(0.12, 6.0)
		"parry":
			Hud.toast(Story.text("dungeon.parry"), 900)
			G.s["wrath"] = mini(100, int(G.s["wrath"]) + 20)
		"revived":
			Sfx.play("revive")
			Hud.toast(Story.text("dungeon.revived"), 1800)
		"kill":
			_killed(arg)
		"wake":
			if not _woke:
				_woke = true
				_bark(Story.nth("bark.arabella.vault", 0))
		"spawn":
			_reinforce(str(arg[0]), int(arg[1]))
		"clear-all":
			_fell_all()
		"hold-bark":
			_hold_bark(int(arg))
		"boss-steal":
			var at := Boss.STEAL_ORDER.find(arg)
			_bark(str(Story.line_at("lumi_08.steal", at).get("text", "")))
			Hud.toast(Story.text("dungeon.steal", {"what": Story.texts("dungeon.steal_what")[at]}), 2600)
		"boss-return":
			var at := Boss.STEAL_ORDER.find(arg)
			Sfx.play("jingle-get", 0.6)
			Hud.toast(Story.text("dungeon.returned", {"what": Story.texts("dungeon.returned_what")[at]}), 1800)
			_bark(str(Story.line_at("lumi_08.returned", at).get("text", "")))
		"boss-tell":
			_boss_tells(str(arg[0]), bool(arg[1]))
		"boss-summon":
			if boss and enemies.size() < 4:
				for dx: float in [-170.0, 170.0]:
					_spawn({"empress-shadow": "shadow-imp", "frost-wolf": "rime-hare"}.get(boss.kind, "redcap"), boss.x + dx, boss.y + 60)
		"boss-phase":
			_boss_half()
		"boss-stage":
			_boss_stage(str(arg[0]), str(arg[1]))
		"boss-dead":
			_boss_down()

## A few more creatures out of the walls, for a story that holds the room (never more than seven at once).
func _reinforce(kind: String, n: int) -> void:
	if enemies.size() >= 7:
		return
	for i in n:
		_spawn(kind, (2.5 if randf() < 0.5 else _w - 2.5) * TW, (3 + randf() * (_h - 6)) * TH)

## Every creature falls, except `but`.
func _fell_all(but: Enemy = null) -> void:
	for e: Enemy in enemies.duplicate():
		if e != but and not e.dead:
			e.hit(999, Vector2(e.x, e.y), 0)

## A short remark on the third and the eighth of a kind she has put down, where the writer gave one.
func _killed(e: Enemy) -> void:
	if _def.get("hot") and e.kind == "cinder-slime":
		Hearts67.core_dropped()
	var id := "bark.arabella.kill." + e.kind
	if not Story.has(id):
		return
	var key := "kills_" + e.kind
	var n := int(G.s["seen"].get(key, 0)) + 1
	G.s["seen"][key] = n
	if n == 3 or n == 8:
		var text := str(Story.line_at(id, 0 if n == 3 else 1).get("text", ""))
		Fight.later(self, 0.35, func() -> void: _bark(text))

## What is said while the gate hall is held: Bramble over her work, Arabella over her shoulder.
func _hold_bark(n: int) -> void:
	var l := Story.line_at("bark.hold", n)
	if l.is_empty():
		return
	var who := _npc_here("")
	if l["who"] == "Arabella" or who == null:
		_bark(l["text"])
	else:
		Bark.say(self, who.x, who.y, l["text"], Companion.VOICE)

# ---------------- guardians ----------------
## What gets shouted over a guardian: 0 on a slam (Arabella), 1 whoever is with her, 2 once it turns ugly, 3 when it falls.
func _boss_shout(pair: int, by_friend := false) -> void:
	if boss == null:
		return
	var id := "finale.barks" if boss.kind == "empress-shadow" else "bark.boss." + ("ninety-nine" if boss.kind == "unfinished-99" else boss.kind)
	if by_friend and Story.has(id + "." + friend.id):
		Bark.say(self, friend.x, friend.y, Story.any_of(id + "." + friend.id), Companion.VOICE)
	elif by_friend:
		Bark.say(self, friend.x, friend.y, Story.nth(id, pair), Companion.VOICE)
	else:
		_bark(Story.nth(id, pair))

func _boss_tells(kind: String, second: bool) -> void:
	if randf() > 0.4 or boss == null:
		return
	if boss.kind == "empress-shadow" and _empress_words():
		return
	if second:
		_boss_shout(2)
	elif kind in ["slam", "steam", "charge"] or friend == null:
		_boss_shout(0)
	else:
		_boss_shout(1, true)

## The last fight has its own voices: hers for the stage she is in, Arabella's by how far it has gone, and whoever stands beside her.
func _empress_words() -> bool:
	var r := randf()
	var far := 1.0 - boss.hp / maxf(1.0, boss.stats["hp"])
	var party := str(G.s["party"]) if G.s["party"] and friend else ""
	if r < 0.45:
		var hers := Story.any_of("bark.empress." + boss.stage_name())
		if hers != "":
			Bark.say(self, boss.x, boss.y - 60, hers, "#e9b8ff")
		return hers != ""
	if r < 0.8 or party == "":
		var said := Story.any_of("bark.arabella.empress", 8 if far > 0.66 else (4 if far > 0.33 else 0), 4)
		_bark(said)
		return said != ""
	var words := Story.any_of("bark.finale." + party)
	Bark.say(self, friend.x, friend.y, words, Companion.VOICE)
	return words != ""

## At half the guardian gathers itself, and the blast of it holds her still for a second: no cutting it down while it stands there.
func _boss_half() -> void:
	_tell_hook("phase")
	Sfx.play("phase-break")
	shake(0.35, 9.0)
	G.locked += 1
	_held += 1
	await get_tree().create_timer(1.0).timeout
	if is_instance_valid(self) and is_inside_tree():
		_let_go()

func _let_go() -> void:
	if _held > 0:
		_held -= 1
		G.locked = maxi(0, G.locked - 1)

func _boss_stage(stage: String, broke: String) -> void:
	Sfx.play("phase-break")
	Sfx.play("health-bar-break")
	Fight.flash(self, Color8(190, 150, 255), 0.22)
	_floor_mark(stage)
	_fell_all(boss)
	tell(func() -> void:
		if broke != "":
			await Finale.ally_breaks(broke)
		await Finale.stage_begins(stage))

func _boss_down() -> void:
	var kind := boss.kind
	_boss_shout(3)
	if kind == "empress-shadow":
		_floor_mark("sealed")
	G.set_flag("boss_" + kind)
	_fell_all(boss)
	Sfx.jingle("jingle-clear")
	await get_tree().create_timer(1.7).timeout
	if is_instance_valid(self) and is_inside_tree():
		_goal()
		_tell_hook("won")

# ---------------- friends ----------------
## Who walks with her here: nobody in rooms she goes into alone, the fairy a story sends along, or whoever she brought.
func _tick_friend(dt: float) -> void:
	var want := ""
	if not _ask("alone", false):
		want = str(_ask("guest", ""))
		if want == "":
			want = str(G.s["party"]) if G.s["party"] else ""
	if friend and friend.id != want:
		friend.destroy()
		friend = null
	if friend == null and want != "":
		friend = Companion.new(self, want, player.px, player.py)
		_sorted.add_child(friend)
	if friend:
		friend.tick(dt, player, enemies)
	# Arabella's Wrath does not run down while a friend lies on the floor.
	if _def.get("fallen") and boss and boss.second and _ask("alone", false):
		G.s["wrath"] = 100
		_show_fallen(str(_def["fallen"]))

## Somebody struck down, lying where the fight has thrown her.
func _show_fallen(who: String) -> void:
	var key := "st-fairy-story-%s-down" % who
	var t := Tex.tex(key)
	if _fallen or t == null:
		return
	var size := Npc.pose_size(key, Npc.stand_height(who), TW * 1.7)
	_fallen = Tex.standing(t, 3.2 * TW, 6.6 * TH, 0.5, 436.0 / 448.0, size, size, 6.6 * TH)
	_sorted.add_child(_fallen)

## Pip's fifth, when the Blightcap is half down, played with the figures as the old games did: Pip runs in under the mushroom,
## the first line waits for a button, the mushroom strikes and throws her across the chamber, and the rest is said over her
## where she lies.
func pip_shield(lines: Array) -> void:
	var pip := friend
	if boss == null or pip == null or pip.id != "pip" or lines.size() < 2:
		await Hud.say(lines)
		return
	var from_right := pip.x >= boss.x
	var to := Vector2(boss.x + (84 if from_right else -84), boss.y + 30)
	var way := "left" if to.x < pip.x else "right"
	pip.staged = true
	G.locked += 1
	_held += 1
	var ms := maxf(380.0, to.distance_to(Vector2(pip.x, pip.y)) / 460.0 * 1000.0)
	await _move_friend(to, ms / 1000.0, func(k: float) -> String: return "%s-walk-%d" % [way, int(k * ms / 110.0) % 4 + 1])
	if not is_inside_tree():
		return
	pip.show_frame(("left" if from_right else "right") + "-crouch")
	boss.show_pose("windup")
	Sfx.play("boss-roar", 0.5)
	await get_tree().create_timer(0.25).timeout
	if not is_inside_tree():
		return
	_let_go()
	await Hud.say([lines[0]])
	if not is_inside_tree():
		return
	G.locked += 1
	_held += 1
	boss.show_pose("slam")
	Sfx.play("blight-slam")
	Sfx.play("hit-hard", 0.8)
	shake(0.28, 14.0)
	pip.sprite.modulate = Color("ffb0a0")
	# She lands where the fight leaves her lying.
	await _move_friend(Vector2(3.2 * TW, 6.6 * TH), 0.42, func(_k: float) -> String: return ("right" if from_right else "left") + "-jump", 70.0)
	if not is_inside_tree():
		return
	pip.sprite.modulate = Color.WHITE
	pip.visible = false
	_show_fallen("pip")
	await get_tree().create_timer(0.45).timeout
	if not is_inside_tree():
		return
	boss.show_pose("idle")
	_let_go()
	await Hud.say(lines.slice(1))

## Take her companion somewhere by hand. frame: func(how far, 0 to 1) -> the picture; arc: how high she flies on the way.
func _move_friend(to: Vector2, seconds: float, frame: Callable, arc := 0.0) -> void:
	var pip := friend
	var from := Vector2(pip.x, pip.y)
	var tw := pip.create_tween()
	if arc:
		tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(func(k: float) -> void:
		var at := from.lerp(to, k)
		pip.x = at.x
		pip.y = at.y
		pip.position = at
		pip.show_frame(frame.call(k), false, arc * sin(PI * k)), 0.0, 1.0, seconds)
	await tw.finished

# ---------------- the tune ----------------
const TUNES := {"frost": "frost-cavern", "vault": "scrap-vault", "hollow": "rootway", "shrine": "grotto", "keep": "underkeep", "warden": "underkeep", "gate": "gate-hall"}
const AIRS := {"frost": "amb-ice", "shrine": "amb-shrine", "grotto": "amb-grotto", "vault": "amb-vault", "keep": "amb-keep", "warden": "amb-keep", "gate": "amb-keep"}

## Battle music only for a real fight: something has noticed her for half a second. It then keeps its one tune, through doors
## and all, until nothing has troubled her for eight seconds; so it no longer flips with every room and every stray slime.
func _tick_music(dt: float) -> void:
	var roused := not _rescue and enemies.any(func(e: Enemy) -> bool: return e.roused())
	battle["seen"] = battle["seen"] + dt if roused else 0.0
	if roused and battle["seen"] > 0.5:
		if battle["t"] <= 0:
			battle["tune"] = "battle-elite" if enemies.any(func(e: Enemy) -> bool: return Enemy.is_elite(e.kind) and not e.dead) else "battle-dungeon"
		battle["t"] = 8.0
	else:
		battle["t"] = maxf(0.0, battle["t"] - dt)
	Sfx.music("boss-guardian" if boss else (str(battle["tune"]) if battle["t"] > 0 else str(TUNES.get(_area, _area))))
	Sfx.ambience(AIRS.get(_area, "amb-cave"))
