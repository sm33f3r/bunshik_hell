# Bunshik Hell — Project Log 007

*Build session log · 24–30 November 2026 · Mode: DEV*
*Repo path: `documentation/logs/`*
*Previous log: `bunshik-hell_log-006.md`*

> ✅ decided · 🟡 suggested · ❓ open · 🔍 verify · ⚠️ native-speaker review
> Every gameplay number is 🟡 until playtested.

> **New session? Start here.** Read §1, §2 and §9. Then read log 006 §2–3 (working rules, environment) only if needed. The next task is in §9.

---

## 1. Where we are

Task **3c-i is done** (the kitchen front, the first 라면 mini-boss, heavy objects and pin-tear). All of it is pushed except where §4 says 🔍.

The playable route: prologue → tutorial → dining room → **kitchen front** (last table, the 간장 bottle under it, open fight space, the 정수기 on the back wall, the first 라면 at the kitchen door) → **human-size back-wall door** (W) → **kitchen stub** (temporary end wall; built in 3c-ii).

**Test baseline:** fast **546 / 0**, full physics **811 / 0**; `--fixtures-only` exits 1.

**Next:** two small follow-ups (§9.1), then **3c-ii, the kitchen**.

---

## 2. Working rules (unchanged from log 006 §2, plus these)

1. Short replies. Numbered questions, max 4. Never change NHMH's Korean lines or anything not asked for.
2. One Claude Code prompt per task, in one code block. It never says git add, commit or push.
3. Commit blocks: run `--import` when new files or `.uid`s exist. Name every file, `git rm` deleted files, check `git status`, no `Co-Authored-By` / `Claude-Session` trailers.
4. **New this session:**
   - Prompts ask the agent to **take screenshots with `--screenshot`, view them, and make up to 3 improvement passes** for anything visual. Blind layout fixes failed three times on the doorway.
   - The agent must not write new game Korean without asking. (It added `새 기술: 소스 튕기기` on its own; NHMH approved it afterwards.)
   - Leave `CLAUDE.md`, `game/main.tscn` and audio files out of prompts and commits unless NHMH says otherwise.
   - A pasted report that is lost (for example after `/clear`) can be recovered with `/resume` in Claude Code.

---

## 3. Environment additions

- **Debug options (debug builds only):**
  - `--start-at=<id>` starts a new session at a checkpoint or 찜기 id: `map01_tutorial_start`, `map01_dining_start`, `map01_dining_mid`, `kitchen_front_start`, `kitchen_start`. ⚠️ A 찜기 used in such a session overwrites the real save.
  - `--screenshot=<out.png>` needs `--start-at`. It saves the view and quits. It needs a real window.
  - `--spawn-pick=ganjang_bottle:<spot>` forces a bottle spot (`under_last_table_left`, `under_last_table_right`).
  - `--flag-off=<flag>` forces a flag off. (With the door lock not enforced, `--flag-off=ramen1_defeated` no longer locks the door.)
- Screenshots: `C:\Users\smeefer\AppData\Roaming\Godot\app_userdata\Bunshik Hell\screenshots\`
- Laptop: Godot's editor reorders `game/project.godot` and adds IDs to `.tscn` files. Those diffs are harmless: `git restore` them, or commit them separately.
- Translation setup now exists: `game/localization/en.po`, `ko.po`. English is forced as the default.

---

## 4. Built this session

| Task | What | Tests after | Commit |
|---|---|---|---|
| 3c-i-a | Section `kitchen_front` (two tables, chair stairs, floor lane), checkpoint `kitchen_front_start`, 정수기 placement, first doorway, **간장 bottle** (roll → knock over; slam or stomp on its side → +3 나트륨, 5 squirts, resets on death/respawn, seeded spawn spot saved per game) | 481 / 704 | `1935563` ✅ |
| 3c-i-a-fix | Distances in data (`from_id` + `along_m`); 정수기 wall-mounted look with drip tray; bottle spots under the last table, ≥ 10 m from the spout; `ramen_start_1` marker; old-save fallback; slam/stomp audit | 486 / 709 | 🔍 pushed |
| 3c-i-a-fix2 | Doorway rebuilt (curtain in front, frame behind). **Failed in playtest.** | 508 / 731 | 🔍 pushed |
| 3c-i-a-fix3 | Doorway at lane depth, table-wide; `--start-at` and `--screenshot`. **Failed in playtest** (looked like a table with strings). | 517 / 740 | 🔍 pushed |
| 3c-i-a-fix4 | **Doorway removed.** Back-wall `wall_door` next to the 정수기, entered with W (fade), two-way; separate `kitchen` section with `kitchen_start`; lock flag `ramen1_defeated` (saved under a `flags` key) | 521 / 748 | `bc3d8d0` ✅ |
| 3c-i-a-fix5 | Door at human scale: **5× the 정수기** (21.8 × 26.2 m), lintel off-screen; longer lanes. **Passed playtest.** | 522 / 749 | ✅ pushed |
| 3c-i-a-bugs | Stage-3 line ("야 씨발 배고파!") no longer plays on a start past the prologue (loaded saves, `--start-at`); 찜기 pauses and uses GameplayInput | 523 / 759 | ✅ pushed |
| 3c-i-a-pause | Section builder root is pausable: enemies and hazards freeze in menus (before, chopsticks, feet and falling items could hurt him while paused) | 523 / 765 | ✅ pushed |
| 3c-i-b | **First 라면 mini-boss** (`ramen_first`): chases at ~40% walk speed, lash 4 m / 0.6 s telegraph / 1 heart, contact 1 heart; stomp → hurt_player; roll/slam/sauce → visible absorb. **정수기 pour** (special button, 1 나트륨, only with a 라면 in the 2 m zone, infinite); 3 swell stages, each wears off after ~8 s; 3rd pour kills; larger 나트륨 drop; flick unlock + toast; flag set. 7 s skippable cutscene placeholder on first sight. Follows through the door within 12 m (1.5 s delay). Door lock not enforced (data). `kitchen_start` only becomes a respawn point after the 라면 dies. | 536 / 791 | ✅ pushed |
| 3c-i-c | **Heavy objects** (뚝배기 8/10 s, pot 6/8 s, steel bowl 4/6 s on a back-wall shelf; ladle 3/5 s, spoon 2/4 s, chopsticks 1/3 s on the last table), dropped with the special (1 나트륨), single use per life, reset on death. **Pin-tear:** 10 body points; when the pin ends the 라면 escapes at points − pin; pin ≥ points kills; size and hitbox scale (min 0.4); countdown on the def (off for `ramen_first`). Pinned: no chase, 1.8 m lash. Toast translated (en "New skill: Sauce Flick", ko `새 기술: 소스 튕기기`), with the button hint appended. Leak report. | 546 / 810 | ✅ pushed |
| 3c-i-pour-range | 정수기 `use_range_m` 3 → 7 m (data); tests at 6 m and 8 m | 546 / 811 | ✅ commit block given (🔍 confirm pushed) |

---

## 5. Decisions this session (✅)

**Kitchen front and door**
1. The 정수기 stands **in front of the kitchen entrance**, mounted on the back wall, with the spout over the lane.
2. The 간장 bottle is a new item: a roll knocks it over, then each slam or stomp on its side squirts **+3 나트륨**, **5 squirts** max. It sits under the last table; the spot is seeded per game. **Squirts reset on death or respawn** (option A; option B "bottle refills at 0 나트륨" kept in reserve if the fight is too hard).
3. Overflow above the 나트륨 cap (7) is lost (option C).
4. The kitchen door is a **back-wall door, human size (5× the 정수기), entered with W**, two-way, kitchen as its own section.
5. Distances: spout ~20 m past the last stair; door 1.5 m right of the 정수기.

**The first 라면**
6. It's a **mini-boss** with no countdown. It starts at the middle of the door, follows and attacks, and follows through the door if within 12 m.
7. An ANIMATOR cutscene (7 s) plays when the 라면 first becomes visible. A placeholder is in.
8. The pour only works when the 라면 is directly under the spout. Ddeok Dude can't carry things (no arms or legs).
9. Respawn goes all the way back to `kitchen_front_start` during this fight.
10. 3 pours to kill, ~8 s wear-off per stage.
11. Pin objects and values: 뚝배기 8 · pot 6 · steel bowl 4 · spatula/ladle 3 · spoon 2 · chopsticks 1. The first 라면 tears like later 라면, without the countdown. Later 라면 count down only at ≤ 5/10 (10 s per point).
12. Pour range 7 m.
13. Difficulty target: **Cuphead / Elden Ring.**

**Other**
14. **Keep both slam and stomp.** The slam gets a **full front flip** in the air so it looks different.
15. **A slammed 단무지 is crushed to pieces with juice flying (a small explosion), then disappears.** (Roster said slam → damage.)
16. Toast: English "New skill: Sauce Flick"; Korean `새 기술: 소스 튕기기` ⚠️.
17. **New, not built yet:** heavy objects that have been used become **solid props he can jump on**, not walkthrough.
18. **New, not built yet:** in the prologue, the **red target outline in the air under the woman's hand goes away**. Only the **shadow on the ground** stays as the telegraph.

---

## 6. Deviations

| Item | Planned (roadmap, roster, log 006) | Built or decided |
|---|---|---|
| Heavy object introduced | At the 튀김 in the kitchen (3c-ii) | At the first 라면 (3c-i-c) |
| Pin | "Held in place" | Pin-tear with body points, size shrink, optional countdown |
| First 라면 | ★★★ regular enemy | Mini-boss with a cutscene |
| 단무지 slam | damage | Crushed, juice explosion, gone (to build) |
| 정수기 | Cup or bottle carried | Pour at the 정수기 only, 라면 must be under the spout |
| Kitchen entrance | Doorway (counter or curtains) | Human-size back-wall door entered with W; kitchen is a separate section |
| 라면 follows | Into the kitchen | Through the door within 12 m, 1.5 s delay (data switch `ramen_follows_through_door`) |
| Door lock | Locked until the 라면 is dead (NHMH's rule for a separate section) | Lock built; enforcement off in data (`door_lock_enforced = false`) for the follow test |
| 라면 activation | Moves on spawn | Waits until first on screen |
| 라면 movement | — | Floor only; can't climb (standing on a table is safe) |
| Stomp | — | Stays active one tick after landing; an absorb-only result doesn't bounce |
| 나트륨 cap | — | 7 (unchanged); a full bar wastes squirts |
| Translation | Language setting later | `.po` files added now; English forced |
| Tests | Real input | Many physics tests teleport him into position, then use real input |

---

## 7. Known issues and risks

- ❓ **Steel bowl overlap:** from 7 to 6 m left of the spout, both the 정수기 and the steel bowl are in reach. "Nearest wins" drops the bowl instead of pouring. Options: (1) the 정수기 wins when a 라면 is in its pour zone (agent's recommendation, small code change); (2) shrink the bowl's reach to ~0.9 m; (3) move the bowl ≥ 1 m left; (4) pour range < 6 m.
- ⚠️ **The fight hasn't been beaten by hand.** It's very hard: the 라면 and Ddeok Dude both end up under the spout. Ideas noted: health nearby, more pin objects nearby. The 7 m pour range is the first change. Pin objects in the kitchen come in 3c-ii.
- The 나트륨 drop is hard to see inside the soggy heap. The 정수기 still highlights after the kill ("no target"). The "absorbed" label overlaps the door's [W].
- The cutscene replays when loading a save made before it was seen.
- `--start-at=kitchen_start` counts the 라면 as beaten.
- Exit leaks: **all three sources are tests** that don't free their objects (`test_prologue.gd`, `test_controls_and_hud.gd`, `test_kitchen_front.gd`: bottle test, which adds the Jolt RIDs). No play leak found in short runs. Cleanup task later.
- `CLAUDE.md` has been modified in the working tree since 3c-i-b or earlier, from an unknown change. ❓ NHMH to check `git diff CLAUDE.md`.
- The toast shows the button hint ("(Mouse left)") after the text. To drop it, delete `first_defeat_toast_action` in `ramen_first.tres`.
- Untested throughout: DualSense, export builds, long real-play sessions.
- Carried from log 006 §7: `rename_absolute` on Windows 🔍; a data checkpoint before a used 찜기 can overwrite respawn; `roll_break_grace_s` feel; gray-box visuals only.

---

## 8. Playtests still owed by NHMH

1. The first 라면: a full win by hand, with water and with pins (tear to 2/10, then kill).
2. The 7 m pour and the steel bowl overlap spot.
3. The door lock with `door_lock_enforced` on (later).
4. The pause fix in a real window: falling items, giant feet, table chopsticks.
5. Older items from logs 005–006 (container pickup, heal order, coat after death, DualSense, quit and reload with key 0).

---

## 9. Next

### 9.1 Two small follow-ups first (🟡 one task, or two)
1. **Used heavy objects become solid and standable.** After the drop, or after the pin ends, the object stays where it landed as a solid prop he can jump on (✅ §5 #17). It must pass lane rules and the progress graph. Check it can't trap him or the 라면, and that it still resets on death.
2. **Prologue telegraph:** remove the red target outline in the air under the woman's hand. Keep only the ground shadow (✅ §5 #18). Her lines and stab patterns stay unchanged.
3. ❓ Possibly the steel bowl overlap fix (§7), once NHMH picks an option.

### 9.2 Task 3c-ii — the kitchen (🟡, to plan at the start)
- Kitchen workers on break eating 라면 at a table (NHMH, 3c-i-a). ❓ Whether they're scenery, a hazard or a later 라면 source.
- 군만두 (small, fast hops) and 김말이튀김 (medium, large; slides and lunges); landing → bounce_off + deteriorate; stomp/roll/slam/sauce → deteriorate; heavy object → kill; boiling water → kill 🟡.
- A fryer that keeps spawning them (cap and interval in data). ❓ Destroyable or not.
- **Pin objects in the kitchen** for the 라면 if it follows him in (NHMH).
- Later 라면 (★★, countdown on).

### 9.3 Then
- **3c-iii:** the pre-boss 찜기, the 치즈라볶이 arena (gray box), the map exit.
- **3d:** the 치즈라볶이 fight.
- **Later polish:** the slam front flip and the slammed-단무지 crush (§5 #14–15); test leak cleanup; Systems Spec v0.2.

---

## 10. Docs

- No production docs changed or superseded.
- This log: `documentation/logs/bunshik-hell_log-007.md` (copy it into the repo and commit it).
