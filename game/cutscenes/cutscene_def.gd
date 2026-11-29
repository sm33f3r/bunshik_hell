class_name CutsceneDef
extends Resource
## One cutscene, as data. `id` is the hook: it is what the game remembers as seen, what MapFlow's
## cutscene signals carry, and what a real cutscene will be looked up by. Until then MapFlow shows a
## gray overlay with `placeholder_label` for `duration_s`.

@export var id: String = ""
@export var duration_s: float = 7.0
## Skipping is ignored for this long, so a press made while playing does not skip it unseen.
@export var skip_guard_s: float = 0.25
@export var placeholder_label: String = "[cutscene placeholder]"
