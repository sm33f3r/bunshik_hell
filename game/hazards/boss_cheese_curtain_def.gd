extends "res://hazards/boss_attack_def.gd"
## The cheese curtain (task 3d-5c, Phase 2, gray box; a cheese attack: `needs_melted` is set in the data). Telegraph: cheese drips hang down from above along two lines, one on each side of him, with shadows
## on the ground below. The lines are `line_offset_m` from him, never closer than `line_min_m`, and never on the pan, the cup or the shelf steps (a side with no room gets no line). Active: two sheets of
## cheese (`sheet_thick_m` thick) pour down to the fight level (the lid included) in `pour_s`. They stay `life_s` from the start of the pour, outlive the attack (BossCheeseSheets owns them) and at most
## `max_sheets` exist. Walking or jumping into one sticks him (no damage): `wiggle_required` left-right presses free him and he is out on the side he came from. A roll tears the sheet open and removes it.
## If the shell stops being MELTED the sheets harden and shatter at once, harmlessly. Boss attacks, thrown rice cake and sauce pass through them. Every number is 🟡 until a playtest; 🔍 marks a real size
## (real cm x 17.45 game m per real m). Data: data/arena/attacks/cheese_curtain.tres.

## The lines: this far (m) from him, never closer than `line_min_m` nor farther than `line_max_m` (a side that has no room in between gets none); clear of the cup, the lid's edges and the ends of the fight level by `land_margin_m`.
@export var line_offset_m: float = 4.0
@export var line_min_m: float = 3.0
@export var line_max_m: float = 6.0
@export var land_margin_m: float = 0.6
## A sheet: its thickness (m: 2.9 real cm 🔍), its height over the surface it stands on (m), the seconds the pour takes, the seconds it stays (counted from the start of the pour), how many can exist.
@export var sheet_thick_m: float = 0.5
@export var sheet_height_m: float = 14.0
@export var pour_s: float = 0.3
@export var life_s: float = 6.0
@export var max_sheets: int = 2
## The drips of the telegraph: how long they hang at the end of it (m), their thickness (m) and the height of the shadow's disc (m).
@export var drip_len_m: float = 5.0
@export var drip_thick_m: float = 0.2
@export var shadow_height_m: float = 0.06
## The stick (the existing `stick` status): the left-right presses that free him, the enemy hits that shake him loose, the fallback timer (s).
@export var wiggle_required: int = 4
@export var enemy_hits_required: int = 3
@export var timeout_s: float = 10.0
## After he got free he cannot walk back into the sheet for this long (s): it holds him out on the side he came from. He is put this far (m) beside the sheet when it sticks him.
@export var free_grace_s: float = 0.4
@export var stick_gap_m: float = 0.02
## A sheet that is torn or shatters is gone over this long (s), harmless.
@export var shatter_s: float = 0.25
@export var sheet_color: Color = Color(0.99, 0.8, 0.3, 0.85)
@export var hard_color: Color = Color(0.93, 0.88, 0.7, 1)
@export var drip_color: Color = Color(1, 0.72, 0.2, 1)
@export var shadow_color: Color = Color(0.6, 0.15, 0.02, 0.55)
