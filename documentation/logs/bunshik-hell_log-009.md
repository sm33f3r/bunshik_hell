# Bunshik Hell — Project Log 009

*Build session log · 9 – 14 December 2026 · Mode: DEV*
*Repo path: `documentation/logs/`*
*Previous log: `bunshik-hell_log-008.md`*

> ✅ decided · 🟡 suggested · ❓ open · 🔍 verify · ⚠️ native-speaker review
> Every gameplay number is 🟡 until playtested.

> **New session? Start here.** Read §1, §2, §3 and §10. Then the kitchen roadmap (`documentation/roadmaps/bunshik-hell-ep1-kitchen-roadmap.md`) §3 K5 and §6 (3c-iii). Read log 008 only if needed.

---

## 1. Where we are

**K4 is built: curtain door → fryer room.** The whole kitchen is now **K1 break tables → K2 kimbab prep table → K3 stove line → K4 curtain and fryers → temporary end wall.** The kitchen is **347.2 m, 126% of the dining room** (275.81 m). K4 adds 49.9 m.

The K4 route: the curtain (no button; the room fades in halfway through) → cardboard boxes → rim 1 → basket A → rim 2 → basket B → rim 3 → floor → end wall. Optional: ride the skimmer over vat B, get flicked onto the high shelf, walk it and drop to the floor.

**Test baseline:**
- Fast: **794 / 0** after 3c-ii-f. `--fixtures-only` exits 1.
- Full physics: **1165 / 0** after 3c-ii-e1 (last full run NHMH reported). Expected after f: ~1181 🔍 (e2 +7, f +9). 🔍 confirm NHMH's end-of-K4 full run.
- **Leaks at exit (full physics):** 1 Jolt shape, 1 Jolt body, **62 ObjectDB / 25 resources** (same as log 008). One run after 3c-ii-d showed 36 / 12; the figure moves between runs. Fast suite: 36 / 12. Single physics files that touch music still print the known 26 / 13.

**Next:** 3c-iii-a, every 찜기 solid and standable (§10).

---

## 2. Working rules (logs 007 §2 and 008 §2 still apply, plus these)

1. **Full physics suite:** NHMH runs it at the end of a beat, and after any task that changes shared code outside the beat (player, enemies, systems). A task that only touches the beat's own files plus `progress_graph.gd` can be committed on the fast suite and the affected physics files (used for 3c-ii-e2).
2. **Conditional commit blocks:** when a full run is still pending, the commit block is given with "run only if 0 failed; otherwise send the FAIL lines".
3. **Every PowerShell block that runs Godot starts with the `$godot = …` line**, since a new shell doesn't have it (§3).
4. **Screenshots:** when a task is about staging or scale, ask for 1–3 and name the folder: `C:\Users\smeefer\nhmh\shots_<task>\`.
5. **Large ideas are split** to keep 2–3 ideas per prompt (task e became e1 + e2).
6. Physics tests that walk to the kitchen's end must read the end wall from layout data, never a hard-coded position (learned in 3c-ii-d-fix).

---

## 3. Environment additions

- **New debug start:** `--start-at=kitchen_k4_start`, 3.5 m before the curtain. Debug-only like `kitchen_k3_start`: never a respawn point, saving blocked.
- **Playtest commands** (the window opens normally):
  ```
  $godot = 'C:\Users\smeefer\nhmh\tools\godot\Godot_v4.7.2-stable_win64_console.exe'
  & $godot --path game -- --start-at=kitchen_k4_start --seed=1
  & $godot --path game -- --start-at=kitchen_start --seed=1
  ```
- **Full physics run:** same as log 008 §3, but always set `$godot` first in the same block.
- **K4 data:** all fryer values in `game/data/fryer/fryer.tres` (sub-resources: spawner, basket, hand, spatter); curtain in `game/data/fryer/kitchen_curtain.tres`; cook's clogs in `game/data/hazards/fryer_cook_clog.tres`; geometry in `game/data/maps/ep01/map01_layout.tres`.

---

## 4. Built this session

| Task | What | Tests after (fast / physics) | Commit |
|---|---|---|---|
| (status) | 3c-ii-c3 and log 008 confirmed pushed | — | ✅ `ddbf24a`, `f7695f3` |
| 3c-ii-d | **K4 part 1:** curtain (6 strips, no collider, sway; dark panel fades out at the doorway's middle), fryer room (two vats, three standable rims, oil 7 cm below the rim), working fryer cook (full body, standable clogs that never stomp, hand hooks for later tools), **fryer oil** (float, full jump, first burn 0.25 s then 1 heart/s, `fryer_problems` exit check every 0.1 m), **fryer spawner** (1.0 s bubbles, arc out, cap 3, 6–10 s, weights 60/30/10, seeded, re-rolled per life), **re-fry** (reaction row `fryer_oil → refry`), `kitchen_k4_start` | 740 / 1143 + 1 fail | — |
| 3c-ii-d-fix | `test_kitchen_door_run` read the old K3 end wall; now finds the right-most end wall in the layout, timeout scales with distance. Route was never blocked | 740 / door 6/0, K4 8/0 | ✅ `743dfde` (d + fix) |
| 3c-ii-e1 | **Required top route:** the fryer stands on a solid cabinet (floor route closed); `fryer_route_problems`. **Two baskets** (13 × 25 cm, AnimatableBody3D, ride with them): up 4.0 → rattle 0.5 → sink 1.0 → down 3.0 (oil) → lift 0.7 → two shakes 0.5; cycle 10.2 s, offsets 0 / 5.1 s. **Drain shake:** the cook's left hand lifts and shakes, tossing him and 튀김 (10 m/s up, 5.9–8.0 sideways, seeded) | 754 / **1165 / 0** (full) | ✅ `e8e66ef` |
| 3c-ii-e2 | **Right hand:** skimmer (13 cm head, 35 cm handle) sweeps vat B 0.6 cm over the oil and flicks on a fixed arc to the **high shelf** (130 cm, 36 cm long, optional, way down off its right end; empty slot `k4_slot_ddeok_shelf`); **tongs** (30 cm; aim locked at turn start, 0.6 s shadow, no damage, 2.0 s wiggle, else dropped into the nearest vat; grab 튀김 when he's out of reach). Loop 10.2 s: sweep 2.7 → 2.0 → tongs 3.5 → 2.0. `fryer_hand_problems` | 772 / K4 files pass (full not run, by plan) | ✅ pushed 🔍 hash |
| 3c-ii-f | **Oil spatter:** events (spawn, anything entering the oil, basket sink start; 2–4 droplets, 0.5 s cooldown per vat) + ambient (every 3–6 s, 0.3 s bubble, 1–2 droplets, seeded per life). **Hot spots** (2 cm) on rims, raised baskets and floor within 25 cm of the fryer: ½ heart/s via HeatClock, shared clock (no stacking), 0.5 s grace if one forms underfoot, fade 2.5 s, cap 12; 라면 avoid them | 794 / K4 files pass | 🔍 commit block given (after full run); confirm pushed |

---

## 5. Decisions this session (✅)

**K4 structure**
1. The curtain leads into the **same continuous section**: no load, chases carry through.
2. A **working fryer cook** stands behind the vats with a full visible body; both his tools are always in his hand or visibly at rest.
3. Spawner values (cap 3, 6–10 s, 60/30/10, 1.0 s bubbles) and **re-fry** (a damaged 튀김 that falls into the oil comes back at full strength) approved as starting points.
4. **Oil:** he floats at the surface and keeps his full jump; 1 heart/s; an exit within one jump from every oil point, checked in data.
5. A sunk basket counts as oil. K4 length ~45–55 m (built 49.9 m). The cook was a body only in part 1.
6. **The top route over the fryer is required:** the floor route under it is closed by the cabinet.
7. The cook's right-hand tool is a **skimmer that sweeps and flicks** (the natural fryer tool), not a literal 뒤집개 flip.
8. The skimmer's flick lands on a **high shelf**: an optional faster route with a reserved hidden spot.
9. **Tongs:** no damage, 2.0 s wiggle, then the cook **drops him into the oil**.
10. Right-hand loop: sweep → pause → tongs → pause (~12 s planned; built 10.2 s, §6).
11. **Oil spatter:** both event and ambient; **½ heart per second** while standing on a spot; spots land on rims, raised baskets and the floor near the fryer, never the shelf or the skimmer.
12. Tuning waits for NHMH's playtest.

---

## 6. Deviations

| Item | Planned (roadmap, prompts, earlier logs) | Built or decided |
|---|---|---|
| Curtain / fryer area | ❓ same or separate section | Same continuous section |
| Fryer staff | — (K3 has no cook) | A working fryer cook |
| Spatula | A cook's spatula flips and launches him | A **skimmer** sweeps the oil and flicks him onto a shelf |
| Basket | Rises and sinks | Plus the cook's **drain shake** set-piece |
| Route | Spatulas and moving things carry him across | Required route on baskets and rims; skimmer + shelf optional |
| Tongs | Grab, wiggle free | Grab, wiggle 2.0 s, else dropped into the oil; also grab 튀김 |
| Re-fry | — | New: worn 튀김 restored by the oil |
| Right-hand loop | ~12 s | 10.2 s, locked to one basket cycle so the skimmer never passes through a raised basket |
| Tongs reach | Rims, baskets, floor | Never the floor or rim 1 (the cook's reach is 88 cm) |
| Shelf height | Out of jump reach | 130 cm, 40 cm over the rims, kept above the 튀김 spawn arcs |
| Cook's clogs | In the lane, standable | Behind the cabinet at the cook's z (the cabinet fills the lane); no longer reachable |
| Droplet flight | 0.4–0.8 s | Floor-aimed droplets up to 1.28 s (the floor is 14 m below the oil) |
| Spot step-on | — | Grace only when a spot forms under him; stepping onto one burns at once |
| K3 back wall | Ran to the end wall | Stops 3.6 m past K3's end; K4 has its own |
| Basket jitter | Optional seeded jitter | Not built |

**Agent changes beyond their prompts (all reviewed):**
- `stomps` flag on worker foot defs (default on); optional first delay on `heat_clock.gd` (default 0).
- `refry` reaction, `durability_lost()` and a `refried` signal in `enemy_base`; `wake_now()` in `fried.gd`; 라면 check the `hot_places` group.
- `Ddeok.toss(Vector2)`; `FryerCook.rest_at`, `has_hand_target`; leg z follows the clogs.
- `progress_graph.gd`: `fryer_problems`, `fryer_route_problems`, `fryer_hand_problems`; the shelf in `stove_ledge_ids`; the landing-range rule skips platforms above the spawn arcs.
- `fryer.gd` helpers `_world_pos`, `_put`. The fryer builds 튀김 from enemy defs (the `fried_*.tscn` scenes are old stationary dummies).
- Tests repointed to K4 as the last section: `test_map_layout`, `test_kitchen_front`, `test_kitchen_k1`, `test_kitchen_k3`, `test_kitchen_door`, `physics/test_tutorial_run`. The lane-rules test skips basket meshes and allows `Shadow`, `Droplet`, `Spot`. Older oil tests hold both baskets down; two tests switch the spatter off (oil-only burn count, basket route walk).
- Line endings converted back to Unix after scripted edits (3c-ii-d).

---

## 7. Known issues and risks

- **No end-to-end run by hand** from `kitchen_start` through the curtain to the end wall (covered in pieces by tests).
- **Fryer 튀김 can land in the doorway** (the left landing range lies between the doorway and the boxes).
- **Re-fry of a frozen piece** tested only through the reaction table.
- **The cook's hands** read as resting on the control-panel dials → FRONTEND. Arms in motion not checked for clipping; accepted overlaps: the right arm near the left hand, the resting skimmer under the shelf's left end.
- **Baskets** start on their clock when the section is built (random phase on arrival). Standing on a basket's side walls counts as being in the basket for the toss. A toss near the fryer's ends can throw him back onto the boxes or floor (setback, no damage).
- **Toss spread** leans toward the rims (21 rim / 13 oil of 40), not "as often as the oil".
- **Skimmer:** riders at the extreme ends of the head not stress-tested (model 95–105 cm vs measured 111 cm, shelf 92–128 cm).
- **Medium and large 튀김** dropped by the tongs may catch on a basket's side (the strip beside a basket is ~1.3 m).
- **Shelf drop** is 130 cm (22.7 m), higher than rim 3's 90 cm drop: check it doesn't feel like a punishment.
- **Spatter frequency** on the rims and baskets he crosses may be high (the agent's note).
- **The K4 screenshots were staged** (teleports and hand-set fade ages).
- Carried: log 008 §7 (K1 gap one-way, foot size, 라면 on the gap worker's thigh; dining-room hands and feet; K2 pace and clog height; K3 p1 handle slam, large 김말이 durability, printer beep silent; no kitchen checkpoints; log 007 carries) and the test leaks.

---

## 8. Playtests owed by NHMH

1. **K4** (`--start-at=kitchen_k4_start --seed=1`):
   - Curtain sway and the fade-in; a 라면 chase carrying through.
   - Climbing the boxes; oil burn (0.25 s, then 1 heart/s); jumping out from mid-vat.
   - Crossing basket by basket; riding a basket down; the drain shake's fairness; no way under the fryer.
   - Skimmer ride and flick onto the shelf; walking the shelf and the 130 cm drop.
   - Tongs: dodge, wiggle free, being dropped into the oil.
   - Spatter: how often spots land on the route; the 0.5 s grace; spot readability.
   - Fryer 튀김 landing in the doorway.
2. **Full kitchen run** from `--start-at=kitchen_start` through K1–K4 to the end wall.
3. Carried: log 008 §8 (3c-ii-c3, c2, c1, K2, K1, dining chopsticks, log 007 §8).

---

## 9. Later list (not scheduled)

- **K4 tuning pass** after NHMH's playtest (§7, §8).
- **FRONTEND:** fryer, baskets, cook (hands, arms, clogs), curtain, spatter look; plus log 008 §9's list. Keep collision sizes.
- K1 minor fixes; dining-room feet and hands pass; test-leak cleanup; slam front flip and the slammed-단무지 crush.
- Episodes and Maps v0.2; Systems Spec v0.2.
- Start menu; merchant; **DDEOK collectible** (fill `k4_slot_ddeok_shelf` and other slots); English slips; 100 slips.
- Reserve ideas: fryer shutoff, rising temperature, oil waves and explosions, 떡튀김 death gag, conveyor belts → Fryer Hell.
- Optional basket phase jitter (data already planned for it, not built).

---

## 10. Next

### 10.1 3c-iii-a — every 찜기 solid and standable
From the kitchen roadmap §2 #12, §3 K5 and log 008 §5 #11 (all 🟡 until planned):
- Every 찜기 becomes a solid, standable object, **including the dining room's** (`map01_dining_mid`).
- It heals **once**, only when the player presses **W / stick up** in its zone.
- The **pre-boss 찜기** goes after the fryers, before the arena.
- ❓ Whether the pre-boss 찜기 also becomes the first kitchen checkpoint (log 008 §5 #10: no kitchen checkpoints until playtests).
- Ideas and questions first; 2–3 ideas per prompt.

### 10.2 Then
- **3c-iii-b:** the 치즈라볶이 arena (gray box) and the cutscene trigger point; the temporary end wall moves past it.
- **3d:** the 치즈라볶이 fight (Boss Sheet).
- **Cutscene:** container → bag → delivery rider (ANIMATOR).

---

## 11. Docs

- New data: `game/data/fryer/fryer.tres`, `game/data/fryer/kitchen_curtain.tres`, `game/data/hazards/fryer_cook_clog.tres`.
- No production docs superseded. The kitchen roadmap stays frozen; K4's deviations are in §6.
- Still out of date: Episodes and Maps v0.1 and the master roadmap on Episode 1's structure (log 008 §6).
- This log: `documentation/logs/bunshik-hell_log-009.md` (copy it into the repo and commit it).
