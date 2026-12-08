# Bunshik Hell — Project Log 008

*Build session log · 30 November – 9 December 2026 · Mode: DEV*
*Repo path: `documentation/logs/`*
*Previous log: `bunshik-hell_log-007.md`*

> ✅ decided · 🟡 suggested · ❓ open · 🔍 verify · ⚠️ native-speaker review
> Every gameplay number is 🟡 until playtested.

> **New session? Start here.** Read §1, §2, §3 and §10. Then the kitchen roadmap (`documentation/roadmaps/bunshik-hell-ep1-kitchen-roadmap.md`) §3 K4. Read log 007 only if needed.

---

## 1. Where we are

The kitchen's first three beats are built: **K1 break tables → K2 kimbab prep table → K3 stove line.** The kitchen is now **297.3 m, 108% of the dining room** (275.81 m).

The playable route: prologue → tutorial → dining room → kitchen front (first 라면 mini-boss) → back-wall door (W) → **K1** (wide break tables, seated workers, the gap worker) → **K2** (kimbab line, one cook) → **K3** (gas range, knobs, steam lift, frozen 튀김 tray, pot tip, utensil rail, order printer, mozzarella heads) → temporary end wall.

**Test baseline after 3c-ii-c3 + fix:** fast **720 / 0**, full physics **~1115 / 0** (1112 passed + 3 fixed and re-run alone). `--fixtures-only` exits 1.
**Leaks at exit (full physics):** 1 Jolt shape, 1 Jolt body, **62 ObjectDB / 25 resources** (known: 36 / 12 from old tests + 26 / 13 music streams from the K3 physics tests, §7).

**Next:** K4, the curtain door and the fryers (§10).

---

## 2. Working rules (log 007 §2 still applies, plus these)

1. **NHMH runs the full physics suite himself** (~50 min). Prompts tell the agent to run the fast suite and only the affected physics files (`--only=<name>`), never the full suite.
2. **Prompts implement 2–3 ideas at a time.** One prompt per task, one task at a time.
3. **Screenshots are optional.** NHMH checks visuals by playing. Ask for screenshot passes only when scale or staging is the point of the task.
4. **Old plans are references, not limits.** Don't raise conflicts with earlier docs as blockers; log the deviation and move on.
5. **Standing prompt rules (learned this session):**
   - Every new section piece needs `set_enabled(on)` (c1's `stove_range` and c3's rail/printer both missed it and broke `test_paused_world.gd`).
   - Physics tests must clean up everything they start (nodes, audio playback).
   - True human scale (×17.45: a real 11 cm cup = 1.92 m). Report real cm used, marked 🔍.
   - Each beat gets at least one **environmental set-piece**: the environment is the obstacle (It Takes Two, Ori, Little Nightmares). Bunshik Hell is more complex than Mario.
   - No hands or tools from nowhere: every hand belongs to a visible body.
6. **Content:** Bunshik Hell is **not a children's game**. Sexuality, abuse and degradation are allowed in game text (e.g. the manager slips). Nothing involving minors.
7. **Spelling:** English uses **"kimbab"** (not "kimbap"). Don't rename existing ids.
8. **Commit block** (unchanged): `--import`, `git add` every file by name including `.uid`, `git status --short -uall`, commit, push. No trailer lines. Commit each task before running the next prompt, so tasks don't mix.

---

## 3. Environment additions

- **Debug options (debug builds only):**
  - `--seed=<n>` fixes the run seed (라면 spawns, cook timing, uncut roll, slips, thaw jitter). Without it, every new game is different.
  - `--start-at=kitchen_start` starts behind the back-wall door with the first 라면 counted as beaten.
  - `--start-at=kitchen_k3_start` starts on the range. It's **debug-only** (`checkpoint_def.debug_only`): never a respawn point in normal play, and **saving is blocked** in such a run (`GameState.debug_only_start`). Test DDEOK saving from a normal start.
  - `--slip-category=C` forces every printed slip to the manager category.
- **Run the full physics suite and keep the log:**
  ```
  $godot = 'C:\Users\smeefer\nhmh\tools\godot\Godot_v4.7.2-stable_win64_console.exe'
  & $godot --headless --path game -s res://tests/test_runner.gd -- --physics 2>&1 | Tee-Object "$env:TEMP\physics.txt"
  Get-Content "$env:TEMP\physics.txt" -Tail 10
  Select-String -Path "$env:TEMP\physics.txt" -Pattern '^\s*(FAIL|fail|not ok)' -Context 0,6
  ```
- **One physics file only:** add `--only=<name>` after `--physics`.
- **Leak comparison against HEAD** without touching the tree: `git worktree add ..\bh-head HEAD`, `--import` and run there, then `git worktree remove --force ..\bh-head`.
- **Order slips:** edit `game/data/messages/ep01_k3_order_slips.json` (§5 #22).

---

## 4. Built this session

| Task | What | Tests after (fast / physics) | Commit |
|---|---|---|---|
| 3c-i-d | Used heavy objects become solid standable props (per-body pass-through while overlapping; 나트륨 drop moves on top); prologue telegraph = ground shadow only (red column removed) | 550 / 822 | ✅ pushed 🔍 hash |
| 3c-i-e | 라면 hops (`hop_route.gd`: platform graph, hop 1.6 m, crouch 0.25 s, cooldown 0.6 s, gap 2.5 m, `chase_hop_*`); climbs chair stairs, tables, props, the bottle; drops off edges; waits/lashes under the bottom step. Plus NHMH's CLAUDE.md update | 555 / 844 | ✅ pushed 🔍 hash |
| roadmap | `documentation/roadmaps/bunshik-hell-ep1-kitchen-roadmap.md` | — | 🔍 confirm pushed |
| 3c-ii-a | K1: 4 break tables, hot cup and bowl (½ heart/s), worker chopsticks throw him into a container after 2 s, always-present worker feet, random 라면 spawner (8–20 s, 3–6 per life, max 2 alive, 1 s telegraph, no minimum distance), `--seed` | 581 / ~856 | ✅ pushed 🔍 hash |
| 3c-ii-a-fix | Worker chopsticks wooden and grab only; **toothpick workers** stab (shadow telegraph, 1 heart, kills food except noodles); readable gray box (tapered cup and bowl, slipper feet) | 590 / 894 | ✅ pushed 🔍 hash |
| 3c-ii-a-fix2 | Dining chopsticks grab only (no damage); flaky hop test fixed (cause: the 간장 bottle's right-hand spot in test setup) | 590 / 896 | ✅ pushed 🔍 hash |
| 3c-ii-a2 | **K1 rebuilt:** 24 m tables, back wall 110 cm behind the lane, 8 seated human-size back workers (chopsticks/toothpicks, feet on legs, own cup or bowl), **the gap worker** between tables 2 and 3 (land on palm → lift 1.2 s → 2.0 s window → shoulder → table 3; stay → mouth 0.8 s → eaten: 2 hearts, spat to floor; `eaten_kills` false), closed containers with lids and an outline when he's inside | 599 / 914 | ✅ pushed 🔍 hash |
| 3c-ii-b | **K2 kimbab line:** one cook, two entries (hop from table 4, or 8 cardboard box steps), clogs on the floor, stations rice (sticky) → fillings (시금치 slippery, 단무지 springy) → 김발 (rolled inside, 12 wiggles) → knife (2 hearts, slices as platforms) → uncut roll (40%, charges, cut → slice train); `sliced_kills` true; cycle ~50 s | 617 / 950 | ✅ pushed 🔍 hash |
| 3c-ii-c1 | **K3 part 1:** gas range (260 cm), knobs toggle burners (stomp/slam), grates ½ heart/s, flame 1 heart, pots boil after 4 s, stop 3 s after off, **steam lift** (7 m/s, ½ heart/s) — required route k_b3 → p3 → hood; later 라면 wait at lit grates; `kitchen_k3_start` debug-only, saving blocked | 655 / 1023 | ✅ pushed 🔍 hash |
| 3c-ii-c2 | **K3 part 2:** frozen tray (4 군만두, 2 medium + 1 large 김말이), thaw 20 s base, ×3 near lit b3, staggered 4 s; **first fried enemies** (`fried.gd`; 3 / 6 / 9 landings to kill); **pot tip** (p1 only; slam within 6 cm of a handle or roll into its side) → boiling wave (1 heart, kills 튀김 incl. frozen) → puddle 30 s (½/1 s, ½/2 s, ½/3 s; kills 튀김 only in 0–10 s); one use per life | 682 / 1066 | ✅ pushed 🔍 hash |
| 3c-ii-c3 | **K3 part 3:** utensil rail (국자 and 뒤집개 swing, 뒤집개 is the loose hook at 1.5 s, 뜰채 catches, 집게 grabs), **reusable printed-message system** + order printer (slips every 4–7 s, sag, tear 3 s after landing, UI card 3 s), DDEOK slips (once per save), 라볶이 pan, mozzarella heads (10 variants, every 8–12 s). Fix: `set_enabled` on every c3 node | 720 / ~1115 | 🔍 commit block given; confirm pushed |

---

## 5. Decisions this session (✅)

**Kitchen structure**
1. Order: break tables (K1) → kimbab prep table (K2) → stove line (K3) → curtain door → fryers (K4). The kitchen is at least as long as the dining room.
2. Build from the beginning, one beat at a time, quality over quantity. Graphics are fixed later in a FRONTEND pass; layout, staging and behaviour are fixed now.
3. **Workers at break tables:** back workers (behind the table, facing the camera) are enemies only (chopsticks or toothpicks). **Side workers** (in profile, in the lane) are puzzle obstacles. Real human scale: often only torso, arms, shoulders, chin are visible; legs and feet on the floor.
4. **The gap worker** (option c): his hand lifts when Ddeok Dude lands on it; jump to his shoulder; wait too long and he tries to eat him.
5. Worker feet are **always present** (never appear suddenly), standable, and stomp after a lift telegraph. The dining-room feet must follow this model later.
6. **Only toothpicks stab** (for now; 어묵꼬치 might later). All chopsticks grab only. Customers keep metal chopsticks; workers use wooden 나무젓가락.
7. A toothpick stab does nothing to 라면 (noodles). Unchanged unless NHMH decides otherwise.
8. Hot styrofoam containers: a cup (컵라면) and a bowl (큰사발), both hot to stand on or in. 라면 can climb out of them or drop from workers' chopsticks.
9. **Random spawning** is part of the game's fun: frequency, number, place and trigger all random within data ranges; seeded per run, re-rolled each life.
10. No checkpoints or 찜기 in the kitchen until NHMH's playtests.
11. **Every 찜기 becomes a solid standable object** (the dining room's too); heals once, on W / stick up. (Not built yet: 3c-iii-a.)
12. **K2:** one cook (the usual case at kimbab shops); entry from the lunch table or up cardboard boxes; the cook's clogs on the floor are obstacles; sliced inside the roll = death (switch, for playtest).
13. **K3:** no cook at the stove (staff on break eating 라면). Steam is a lift that burns. Ideas built: knobs, steam lift, frozen tray, pot tip, utensil rail, order printer, foreshadowing. (The cook's ladle stir was dropped.)
14. Thaw: timer plus heat, heat ×3. Pot tip by slam on the handle or roll into its side. Splash 1 heart, then ½ heart/s; one use per life (may change). The puddle lasts ~30 s and cools in three steps.
15. The utensil rail is an **optional upper route** for avoiding the stove's hazards.
16. Mozzarella: scenery only; a different head forms every ~10 s and sinks back.

**Printed messages**
17. **The random printed-message mechanism is now part of Bunshik Hell.** Future machines in later scenes and episodes will print messages the same way.
18. Order slips: 4-digit order number + lines. 50 lines: 25 normal orders (10 with delivery instructions), 15 insane orders, 10 manager messages (6 demented, 4 outrageously disgusting), all approved by NHMH ⚠️.
19. Print chance **A 70% · B 25% · C 5%**; inside C, the disgusting ones at half weight. No repeats until a pool is used up.
20. **Half of the manager messages pay DDEOK** (C02, C04, C06, C08, C10; 1 each), once per save file.
21. Korean only for now; English slips may come later. 50 lines is enough to start; maybe 100 later.
22. **To edit the slips:** `game/data/messages/ep01_k3_order_slips.json`. Add an entry with a unique `id` and `text` (`\n` for line breaks); a category's `weight` sets its print chance; `"ddeok": 1` makes a line pay. A bad file reports a clear error, never a crash.

**Story and project**
23. The boss is the **치즈라볶이** (formerly Mutant 라볶이): more of a wild monster, with hot-mozzarella abilities.
24. After the boss, a cutscene: a worker drops him into a styrofoam container, then a plastic bag, and hands it to a delivery rider. **Episode 1 continues** (multiple locations and bosses with cutscenes between): next the school **teacher's lounge**, then the **school cafeteria**. The school gate and 문방구 come later, after school.
25. **DDEOK** is a collectible scattered through every NHMH game's maps, often in hidden areas. Claimable as the token with a connected wallet, otherwise held as unclaimed virtual DDEOK. A mechanism to send unclaimed DDEOK to a wallet comes later.
26. Kitchen roadmap written (frozen): `documentation/roadmaps/bunshik-hell-ep1-kitchen-roadmap.md`.

---

## 6. Deviations

| Item | Planned (roadmap, roster, earlier logs) | Built or decided |
|---|---|---|
| Episode 1 maps | 분식집 → school gate/문방구 → cafeteria; ending: the woman swallows him (Episodes and Maps v0.1, master roadmap) | 분식집 → delivery cutscene → teacher's lounge → cafeteria; school gate later; multiple bosses. Episodes and Maps v0.2 not written |
| Boss | Mutant 라볶이 | 치즈라볶이 |
| 라면 movement | Creeps; floor only (log 007) | Hops onto props, chair stairs, tables; tables no longer safe |
| Chopsticks | Pinch or stab (roster) | Grab only, everywhere |
| K1 | Several break tables, workers above | Wide tables, seated human-size workers, gap-worker set-piece, back wall moved back |
| K2 | Knife, 김발, uncut roll, trays | Full assembly line with one cook; slices from the knife; uncut roll slowed 6 → 4.5 m/s |
| K3 | Boiling pot, steam vents, burners, first 튀김 | Knobs, steam lift (required route), frozen tray, pot tip + puddle, utensil rail, order printer, mozzarella heads; no steam vents |
| Stove cook | — | None (staff on break) |
| Ticket text | — | 50 approved Korean lines incl. explicit manager abuse |
| Spelling | kimbap | kimbab |
| Tests | Agent runs everything | NHMH runs the full physics suite |

Agent changes beyond their prompts (all reviewed): `progress_graph.gd` follows doors, models timed platforms, the knob → boil → steam chain and tippable pots; `layout_geometry.gd` skips the hop check for floor tables; `map_flow.gd` checks `has_meta`; `Ddeok.spring()`; an out-of-tree guard in `set_controlled`; gum patch colours; `checkpoint_def.debug_only`; `GameState.debug_only_start`; `paid_reward_lines` save key (save_version stays 1); the 라볶이 pan moved to 262 cm.

---

## 7. Known issues and risks

- **Test leak:** the K3 physics test files leak 26 ObjectDB / 13 resources (music streams from AudioManager) at exit. Test-side only. Fix in the test-leak cleanup task (with log 007's three test files).
- **K1 (from NHMH's playtest, "minor fixes later"):**
  - The gap is **one-way** (shoulder 4 m above table 3, jump 2.2 m). Nothing needed behind it; graph passes. ❓ Add a way back?
  - Worker feet kept the old 12 × 8 cm size; a real foot is ~25 cm (~4.4 m). ❓ Scale up?
  - A chasing 라면 can land on the gap worker's thigh and stay there.
  - Containers, feet, bodies and chopsticks still look gray-box (lids, legs, shoes) → FRONTEND.
- **Dining room:** customers' hands come from nowhere (no bodies) → later pass. Dining feet should become always-present. Dining chopsticks now only cost time: check they still feel like a threat.
- **K2:** cycle ~50 s may feel slow; a sweeping hand can carry him; the clog (1.75 m) vs his safe jump (1.87 m) is tight on the way back; box steps can clip a sideways jump; the uncut roll is only cut when a chop lands as it passes. 라면 on K2 untested.
- **K3:** a slam must land within 6 cm of p1's handle (hard; the roll is easier); the large 김말이 takes 9 landings; after a tip, p1's steam shortcut is gone until death; the printer beep is silent (no sound file); headless tests can't show how the Korean slips look; lane rules report some K1/K2 worker and cook parts (pre-existing).
- **No kitchen checkpoints:** any death sends him back to `kitchen_start`, before the gap worker.
- Carried from log 007: steel bowl overlap at the 7 m pour spot; the first 라면 fight not beaten by hand; cutscene replays on old saves; `--start-at=kitchen_start` counts the 라면 as beaten; 나트륨 drop hard to see; DualSense, export builds and long sessions untested.

---

## 8. Playtests owed by NHMH

1. **3c-ii-c3:** Korean on slips and the card; DDEOK payout from a normal start (not `--start-at`); swing feel; the 뒤집개 drop; the 뜰채 and 집게; the 10 mozzarella heads; `--slip-category=C`.
2. **3c-ii-c2:** thaw timing; each 튀김's reactions; the pot tip (slam vs roll); the puddle's three phases; reset on death.
3. **3c-ii-c1:** whether a 4 s boil and an unjumpable lit burner read as "turn it off first".
4. **K2:** cycle pace; riding hands; the uncut roll and slice train; `sliced_kills`.
5. **K1:** gap worker window (2.0 s) and eat telegraph (0.8 s); `eaten_kills = true`.
6. Dining chopsticks as grab-only.
7. Carried: log 007 §8.

---

## 9. Later list (not scheduled)

- **FRONTEND session:** containers (lids, closed), workers (legs, bodies, shoes), the gap worker's palm, feet, chopsticks, general kitchen art. Keep collision sizes when art lands.
- K1 minor fixes (§7), dining-room feet and hands pass.
- Test-leak cleanup (log 007's three files + the K3 music leak).
- Slam front flip and the slammed-단무지 crush (log 007 §5 #14–15).
- Episodes and Maps v0.2 (new Episode 1 structure); Systems Spec v0.2.
- Start menu (Start, Load, Settings, Quit); merchant; DDEOK collectible and hidden spots; English slips; growing the slip pool to 100.
- Reserve ideas (kitchen roadmap §7): fryer shutoff, rising temperature, oil waves, 떡튀김 death gag.

---

## 10. Next

### 10.1 K4 — the curtain door and the fryers (3c-ii-d, 3c-ii-e)
From the kitchen roadmap §3 K4 and NHMH's notes (all 🟡 until planned):
- A curtain door like a real kitchen doorway. ❓ Same section or a separate one through the curtain.
- **The fryer spawner:** keeps spawning 군만두 and 김말이튀김 (cap and interval in data); not destroyable; shutoff ❓ undecided (no for now).
- The basket rising and sinking (moving platform); 튀김 arcing out of the oil; oil spatter hot spots.
- **Spatulas and other moving things** carry him across; a flip launches him.
- **Tongs** grab (wiggle free).
- **Oil: 1 heart per second**, always with a quick way out.
- Reuse `fried.gd`, the boiling-water reaction, the 집게 grab, `set_enabled` on every piece.
- Plan with 2–3 ideas per prompt; ideas and questions first.

### 10.2 Then
- **3c-iii-a:** every 찜기 solid and standable (dining room too); the pre-boss 찜기.
- **3c-iii-b:** the 치즈라볶이 arena (gray box) and the cutscene trigger point.
- **3d:** the 치즈라볶이 fight (Boss Sheet; plan in detail later).
- **Cutscene:** container → bag → delivery rider (ANIMATOR).

---

## 11. Docs

- New roadmap: `documentation/roadmaps/bunshik-hell-ep1-kitchen-roadmap.md` (frozen).
- New data doc: `game/data/messages/ep01_k3_order_slips.json` (the approved slip lines live here).
- No production docs superseded. Episodes and Maps v0.1 and the master roadmap are out of date on Episode 1's structure (§6); v0.2 to write.
- This log: `documentation/logs/bunshik-hell_log-008.md` (copy it into the repo and commit it).
