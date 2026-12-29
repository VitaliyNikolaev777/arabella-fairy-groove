class_name CreatureFeel
extends Resource
## One sort of creature, as numbers. All of them are in data/feel.tres, under Creatures.

## How much it can take. (It is never less than a few plain blows of today's sickle: see "Creatures: how tough" in the same file.)
@export_range(1, 500) var health := 10
## What one of its attacks takes from her.
@export_range(0, 50) var damage := 4
## Pixels a second when it comes after her. She walks at 340.
@export_range(0, 500, 5) var speed := 120.0
## Experience for beating it.
@export_range(0, 1000) var xp := 10
## Its element, or none.
@export_enum("none", "water", "fire", "sprout", "frost") var element := "none"
## Seconds its attack is shown before it comes. Longer is kinder.
@export_range(0.2, 1.5, 0.05) var tell := 0.5
## How heavy it is: pushes are divided by this. 0.5 flies, 1 is a wolf's worth, 3 hardly moves. From 2 up, plain blows do not make it flinch.
@export_range(0.2, 10.0, 0.1) var weight := 1.0
## A small thing that any blow still stops in the middle of its attack.
@export var small := false
## How it fights. plain: jumps straight at her. circle: goes round to her side first. dash: in and out again. sweep: a slow wide blow in
## front of it. curve: comes in an arc. spores: keeps away and marks the floor under her. line: a long straight run.
@export_enum("plain", "circle", "dash", "sweep", "curve", "spores", "line") var style := "plain"
