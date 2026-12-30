extends Resource
## The cheese shell and the spare burner (task 3d-5a, Phase 2, gray box), as data: after the cheese order the boss's mouth is covered by a shell of cheese that goes round a cycle of states, and re-melts
## at the spare burner. Every number is 🟡 until a playtest; real sizes are marked 🔍 (real centimetres times the world scale: game m = real m x 17.45). Data: data/arena/boss_shell.tres.
## Pieces: hazards/boss_shell_cycle.gd (the states and their clock, no scene), hazards/boss_shell.gd (the picture, the re-melt's lean and rope, the regrown teeth), hazards/boss_fight.gd (what a hit does in each
## state), hazards/boss_inside.gd (the trap and the wiggle), hazards/boss_attacks.gd (no attack during a re-melt).
##
## The cycle: FORMING (the shreds still melt, `BossStandIn.cheese_melt` below 1: the teeth are open as in phase 1) -> MELTED (`melted_s`: no hit takes a tooth, hits stretch the cheese and it springs back)
## -> HARD (`hard_s`: pale, matte and stiff; a roll from the rim, a face slam, a knocked-back 떡, a mid-air roll inside or the lid landing cracks it) -> CRACKED (`cracked_s`: the teeth are open to every attack)
## -> the RE-MELT (a lean right for `telegraph_s`, the upper mass reaches the spare burner in `reach_s`, holds its cheese in the flame for `hold_s`, comes back in `return_s`; then `heal_teeth` teeth grow
## back, never above `heal_cap`) -> MELTED again. A HARD that runs out without a crack goes to the re-melt too. With the 고추장 tin on the spare burner there is no re-melt ever: a HARD lasts until it is cracked,
## a CRACKED lasts for the rest of the fight, and a re-melt in progress is cancelled with no healing.

@export_group("The cycle (seconds)")
@export var melted_s: float = 10.0
@export var hard_s: float = 6.0
@export var cracked_s: float = 12.0

@export_group("The re-melt at the spare burner")
## The lean to the right (the telegraph), the reach over to the burner, the hold of its cheese in the flame, and the way back.
@export var telegraph_s: float = 1.5
@export var reach_s: float = 0.5
@export var hold_s: float = 2.0
@export var return_s: float = 0.5
## A cancelled re-melt (the tin landed) goes back this fast.
@export var cancel_s: float = 0.3
## The teeth that grow back (held in cheese) when it is done, and the most teeth the boss ever has again.
@export var heal_teeth: int = 2
@export var heal_cap: int = 16
## The next attack starts this soon after it (it must be within 1.0 s).
@export var attack_after_s: float = 0.8
## The upper mass leans this many degrees to the right in the telegraph.
@export var lean_deg: float = 9.0
## The rope of cheese that reaches the burner: this many segments, this thick at the mass (real cm), this high over the straight line (m), its colour and the glow at its tip.
@export var rope_segments: int = 16
@export var rope_thick_cm: float = 4.0
@export var rope_arc_m: float = 2.5
@export var rope_color: Color = Color(0.99, 0.80, 0.30, 1)
@export var rope_tip_color: Color = Color(1.0, 0.55, 0.12, 1)
@export var rope_tip_flicker_hz: float = 6.0

@export_group("Trapped inside")
## Rolling in while it is MELTED (or HARD) takes him inside but cheese seals both exits: the way out is the left-right wiggle (alternations; about 1.5 s of steady mashing), out on the side the stick points to.
@export var wiggle_required: int = 12

@export_group("Hits")
## What cracks a HARD shell (a roll from the rim, a slam beside the face, a knocked-back 떡, the mid-air roll inside, the lid landing). No tooth is lost.
@export var crack_sources: PackedStringArray = PackedStringArray(["roll", "roll_in", "slam", "spit", "air_roll", "lid"])
## A crack leaves the mouth unhurtable for this long (s), so one hit cannot also take a tooth.
@export var crack_grace_s: float = 0.4
## A hit on the MELTED shell stretches it by `stretch_scale` (more along z, toward the camera) and it springs back over `stretch_s`, `stretch_hz` times a second.
@export var stretch_s: float = 0.5
@export var stretch_hz: float = 3.0
@export var stretch_scale: Vector3 = Vector3(0.05, 0.06, 0.4)
## The MELTED shell wobbles a little all the time (a fraction of its size, times a second).
@export var melted_wobble: float = 0.02
@export var melted_wobble_hz: float = 1.7

@export_group("What each state looks like")
## The seal over the mouth is a lens of cheese `seal_margin_cm` wider than the mouth and `seal_depth_cm` thick in front of the teeth; it grows over `seal_s`. The skin changes colour, gloss and clearcoat over `look_blend_s`.
@export var seal_margin_cm: float = 1.0
@export var seal_depth_cm: float = 2.4
@export var seal_s: float = 0.5
@export var look_blend_s: float = 0.6
@export var melted_color: Color = Color(0.98, 0.82, 0.40, 1)
@export var hard_color: Color = Color(0.93, 0.91, 0.78, 1)
@export var cracked_color: Color = Color(0.82, 0.76, 0.58, 1)
@export var melted_roughness: float = 0.16
@export var hard_roughness: float = 0.92
@export var melted_clearcoat: float = 0.7
@export var hard_clearcoat: float = 0.0
## Cracks lie on the skin: `crack_count` of them, `crack_len_cm_min` to `crack_len_cm_max` long; HARD shows the first `crack_hair_frac` of them as hairlines (`crack_hair_cm` wide 🔍 hairline), CRACKED shows
## all of them `crack_wide_cm` wide. They keep `crack_clear_cm` clear of the mouth and the eyes.
@export var crack_count: int = 44
@export var crack_hair_frac: float = 0.4
@export var crack_hair_cm: float = 0.15
@export var crack_wide_cm: float = 0.9
@export var crack_len_cm_min: float = 4.0
@export var crack_len_cm_max: float = 11.0
@export var crack_clear_cm: float = 3.0
@export var crack_color: Color = Color(0.22, 0.15, 0.08, 1)
@export var crack_seed: int = 53
## When it cracks `chunk_count` chunks (`chunk_cm` real cm across, min and max) break off the seal, fly out at `chunk_speed_m_s` under `chunk_gravity_m_s2` and shrink away over `chunk_life_s`.
@export var chunk_count: int = 10
@export var chunk_cm: Vector2 = Vector2(1.2, 2.8)
@export var chunk_speed_m_s: float = 4.0
@export var chunk_gravity_m_s2: float = 30.0
@export var chunk_life_s: float = 0.9


## Teeth that grow back when `teeth` are in the mouth now: `heal_teeth`, never above `heal_cap`.
func healed_teeth(teeth: int) -> int:
	return clampi(heal_cap - teeth, 0, maxi(heal_teeth, 0))


## What is wrong with the numbers (empty = fine).
func problems() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if melted_s <= 0.0 or hard_s <= 0.0 or cracked_s <= 0.0:
		out.append("every state needs a duration")
	if telegraph_s < 0.3 or hold_s <= 0.0 or reach_s <= 0.0 or return_s <= 0.0 or cancel_s <= 0.0:
		out.append("the re-melt needs real time (a telegraph of at least 0.3 s)")
	if heal_teeth < 0 or heal_cap < 1:
		out.append("the healing needs a count and a cap")
	if attack_after_s > 1.0:
		out.append("the next attack must start within 1.0 s of the re-melt")
	if wiggle_required < 2:
		out.append("the wiggle needs at least two alternations")
	if crack_sources.is_empty() or crack_grace_s <= 0.0:
		out.append("a crack needs sources and a grace time")
	return out
