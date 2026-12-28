extends Resource
## One line of the cheese order (task 3d-4; data/arena/cheese_order.tres): who says it, the approved text exactly as written, and its voice file.

## "customer" (never seen: the manager looks off to the side) or "manager" (his mouth moves).
@export_enum("customer", "manager") var speaker: String = "manager"
## The subtitle, exactly as approved. Do not edit.
@export var text: String = ""
## The voice file, played on the Dialogue bus. A missing file plays nothing and never fails: the subtitle shows for `missing_subtitle_s` instead.
@export_file("*.ogg") var audio_path: String = ""
