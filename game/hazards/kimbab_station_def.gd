extends Resource
## One station of the kimbab line (hazards/kimbab_line.gd). Their order in KimbabLineDef.stations is the order they
## stand on the counter, left to right, and the order the cook's hands visit them.

@export var id: String = ""
@export_enum("rice", "fillings", "mat", "knife", "uncut") var kind: String = "rice"
## Real centimetres of counter it takes, and the bare counter before it (not before the first one).
@export var width_cm: float = 30.0
@export var gap_before_cm: float = 8.0
## Seconds the cook's hands work here (rice, fillings, uncut; the mat and the knife have timings of their own).
@export var work_s: float = 3.0
