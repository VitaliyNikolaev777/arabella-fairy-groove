@tool
class_name EventOption
extends Resource
## One answer in a CHOOSE step, and what follows when it is picked.
@export var text := ""
@export var steps: Array[EventStep] = []
