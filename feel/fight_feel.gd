class_name FightFeel
extends Resource
## Every number of the fighting, in one place: open data/feel.tres in Godot, change something in the panel on the right and save (Cmd+S).
## A game started from the editor picks it up within a second, without a restart. Times are in seconds, distances in pixels
## (a square is 128 wide and 96 high).

@export_group("What is switched on")
## Early presses are remembered, hop and brace cut off the end of a swing, she steps into her blows, the sickle hits for its whole strike.
@export var hands := true
## Plain blows no longer stop an attack that has begun, and creatures take turns.
@export var answer := true
## Pauses on a hit, pushes by weight, stunned against walls, shake and rumble.
@export var heft := true
## Smooth walls (Godot's physics), and creatures and companions find their way round things.
@export var bodies := true
## Every sort of creature fights in its own way. Off: they all jump straight at her.
@export var styles := true

@export_group("Arabella: moving")
@export_range(100, 600, 5) var walk_speed := 340.0
## With a dish of speed in her.
@export_range(100, 800, 5) var walk_speed_fast := 425.0
@export_range(0.1, 1.0, 0.01) var hop_time := 0.42
@export_range(100, 1200, 10) var hop_speed := 520.0
## How long nothing can hurt her at the start of a hop.
@export_range(0.0, 1.0, 0.01) var hop_safe := 0.3
## How far off a gap she may be and still be guided into it.
@export_range(0, 60) var corner_help := 40.0

@export_group("Arabella: the sickle")
## Before the blow, the blow itself, and after it. Together: one swing.
@export_range(0.0, 0.5, 0.01) var swing_before := 0.09
@export_range(0.02, 0.5, 0.01) var swing_strike := 0.12
@export_range(0.0, 0.6, 0.01) var swing_after := 0.16
## Where the middle of the blow is in front of her, and how wide it reaches.
@export_range(20, 200) var reach := 80.0
@export_range(20, 250) var reach_wide := 105.0
## The step she takes into the first two blows, and into the third.
@export_range(0, 120) var step := 16.0
@export_range(0, 160) var step_third := 40.0
## She steps only when a creature is nearer than this.
@export_range(0, 600, 10) var step_when_near := 280.0
## Degrees she turns a blow towards a creature beside her line.
@export_range(0, 60) var turn_help := 32.0
## How long a press that came too early is remembered.
@export_range(0.0, 0.5, 0.01) var remember := 0.15
@export_range(0.2, 1.5, 0.01) var reap_hold := 0.55
@export_range(0, 20) var reap_cost := 6

@export_group("Arabella: brace and being hurt")
## A brace this fresh is a perfect one.
@export_range(0.05, 0.6, 0.01) var brace_perfect := 0.22
## The share of the damage that comes through an ordinary brace.
@export_range(0.0, 1.0, 0.05) var brace_share := 0.5
@export_range(0.0, 2.0, 0.05) var safe_after_hurt := 0.9
@export_range(0.0, 1.0, 0.01) var hurt_time := 0.22
@export_range(0, 1000, 10) var hurt_push := 380.0

@export_group("Creatures: noticing and taking turns")
@export_range(100, 1000, 10) var notice := 460.0
## The same with a dish of stealth in her.
@export_range(50, 1000, 10) var notice_stealth := 230.0
## How many may attack at one time. The others go round her and wait.
@export_range(1, 10) var attackers := 2
## Where those who wait walk.
@export_range(100, 500, 5) var wait_ring := 215.0
## A creature rests this long after an attack.
@export_range(0.0, 3.0, 0.05) var rest := 0.8
## Creatures nearer to each other than this push apart.
@export_range(0, 200) var apart := 96.0
## After a blow that stops it.
@export_range(0.0, 1.0, 0.01) var flinch := 0.3
## After a perfect brace.
@export_range(0.0, 3.0, 0.05) var braced_stun := 1.2

@export_group("Creatures: how tough")
## Everything they do to her, times this.
@export_range(0.1, 3.0, 0.05) var damage_times := 1.0
## Plain blows of today's sickle that the smallest and the biggest can take, and a guardian.
@export_range(1, 20, 0.5) var blows_least := 5.0
@export_range(1, 30, 0.5) var blows_most := 7.5
@export_range(5, 100) var blows_guardian := 30.0

@export_group("Attacks: plain")
## It shows its attack from this near.
@export_range(50, 600, 5) var plain_from := 150.0
@export_range(100, 1500, 10) var plain_speed := 520.0
@export_range(0.05, 1.0, 0.01) var plain_time := 0.28
## How near a jump must come to hurt.
@export_range(20, 150) var touch := 70.0
@export_group("Attacks: circle")
@export_range(50, 600, 5) var circle_from := 235.0
@export_range(100, 1500, 10) var circle_speed := 640.0
@export_range(0.05, 1.0, 0.01) var circle_time := 0.36
## The longest it goes round before it jumps anyway.
@export_range(0.0, 5.0, 0.1) var circle_patience := 1.3
@export_group("Attacks: dash")
@export_range(50, 600, 5) var dash_from := 210.0
@export_range(100, 1500, 10) var dash_speed := 720.0
@export_range(0.05, 1.0, 0.01) var dash_time := 0.26
## And away again for this long.
@export_range(0.0, 2.0, 0.05) var dash_away := 0.4
@export_group("Attacks: sweep")
@export_range(50, 600, 5) var sweep_from := 150.0
@export_range(30, 300, 5) var sweep_wide := 125.0
@export_group("Attacks: curve")
@export_range(50, 600, 5) var curve_from := 260.0
@export_range(100, 1500, 10) var curve_speed := 600.0
@export_range(0.05, 1.5, 0.01) var curve_time := 0.55
## Degrees it starts off to the side.
@export_range(0, 90) var curve_bend := 48.0
@export_group("Attacks: spores")
@export_range(50, 800, 5) var spores_from := 330.0
@export_range(30, 300, 5) var spores_wide := 105.0
## It backs away when she is nearer than this.
@export_range(0, 500, 5) var spores_shy := 190.0
@export_group("Attacks: line")
@export_range(50, 800, 5) var line_from := 360.0
@export_range(100, 2000, 10) var line_speed := 780.0
@export_range(0.05, 1.5, 0.01) var line_time := 0.52

@export_group("Fairies: their spells")
## Off: they only strike, and now and then hold or stun what they strike, as it was.
@export var spells := true
## Seconds between two spells at three hearts, and how much sooner for each heart more.
@export_range(2.0, 30.0, 0.5) var spell_every := 10.0
@export_range(0.0, 1.0, 0.05) var spell_sooner := 0.5
## She is seen casting for this long before it happens.
@export_range(0.1, 2.0, 0.05) var spell_cast := 0.5
## Pip, Root Bind: vines hold everything near one creature, and prick it.
@export_range(50, 600, 10) var pip_wide := 210.0
@export_range(0.5, 8.0, 0.1) var pip_hold := 2.8
## Ember, the hammer: everything near is thrown back and stunned.
@export_range(50, 600, 10) var ember_wide := 230.0
@export_range(0.2, 5.0, 0.1) var ember_stun := 1.3
@export_range(1.0, 5.0, 0.1) var ember_blow := 2.0
## Lumi, the lantern: a share of Arabella's Health, and a veil that takes one blow for her. It lasts this many seconds.
@export_range(0.0, 1.0, 0.01) var lumi_heal := 0.12
@export_range(1.0, 30.0, 0.5) var lumi_veil := 9.0
## Bramble, winter: the nearest few freeze where they stand.
@export_range(1, 8) var bramble_many := 3
@export_range(0.5, 8.0, 0.1) var bramble_hold := 2.6

@export_group("Weight of a blow")
## Everything stands still for the two who touched: on a plain blow, on the third, and when she is hurt.
@export_range(0.0, 0.3, 0.005) var pause := 0.04
@export_range(0.0, 0.3, 0.005) var pause_third := 0.08
@export_range(0.0, 0.3, 0.005) var pause_hurt := 0.06
## Pushes, divided by the creature's weight.
@export_range(0, 1500, 10) var push := 260.0
@export_range(0, 2000, 10) var push_third := 560.0
## Stunned for this long when thrown against a wall.
@export_range(0.0, 3.0, 0.05) var wall_stun := 0.7
## Pixels the picture shakes on a third blow.
@export_range(0, 30) var shake := 4.0
## Controller rumble, times this.
@export_range(0.0, 1.0, 0.05) var rumble := 0.6

@export_group("Creatures")
@export var creatures: Dictionary[String, CreatureFeel] = {}
