# Bunshik Hell — Project Log 010

*Build session log · 14 – 20 December 2026 · Mode: DEV*
*Repo path: `documentation/logs/`*
*Previous log: `bunshik-hell_log-009.md`*

> ✅ decided · 🟡 suggested · ❓ open · 🔍 verify · ⚠️ native-speaker review
> Every gameplay number is 🟡 until playtested.

> **New session? Start here.** Read §1, §2, §3 and §10. Then the Boss Sheet (`bunshik-hell-episode-1-boss-sheet-v0.1.md`) §3 and the kitchen roadmap §3 K5. Read log 009 only if needed.

---

## 1. Where we are

**The kitchen is built up to the boss arena.** Route: dining room → kitchen front → K1 → K2 → K3 → curtain → K4 fryers (basket route) → skimmer flick → shelf → filing cabinet → **the manager's office loft** → binders → desk → **pre-boss 찜기** (heal, save, respawn) → past **the loft rat** → drop through the rat's hole (30 m) → **empty arena space** (~15 m) → temporary end wall.

- Kitchen length: **449.5 m, 163% of the dining room** (275.81 m) after 3c-iii-a2-1.
- Both 찜기 are solid and standable, used by W on the lid.
- The pre-boss 찜기 on the manager's desk is the kitchen's **first and only respawn point**.

**Test baseline (after 3c-iii-a2-8):** fast **969 / 0**; full physics **1461 / 0** (≈70 min). `--fixtures-only` exits 1.
**Leaks at exit:** full physics 1 Jolt shape, 1 Jolt body, **62 ObjectDB / 25 resources** (some runs show 36 / 12; the figure moves). Fast 36 / 12. Single physics files that touch music: 26 / 13.

**Next:** 3c-iii-b, the 치즈라볶이 arena (gray box) and the cutscene trigger (§10).

---

## 2. Working rules (logs 007–009 still apply, plus these)

1. **Every Claude Code prompt is under 5 KiB.** Split work to fit.
2. **Chase and AI tests use real input only.** No teleporting the player mid-chase (a2-5's teleport tests hid a broken chase).
3. **The agent may run the full physics suite** when NHMH is away or when the previous commit skipped it; otherwise NHMH runs it.
4. **Commit before the next prompt.** When two tasks touch the same files uncommitted, commit them together and say so (a2-4 + a2-5).
5. **When the coding agent declines something, don't reword the prompt to get it past.** Offer to keep it as is, have NHMH build it by hand, or a neutral version of the gameplay.
6. Ask for screenshots only when staging or scale is the point.

---

## 3. Environment additions

- **Launch with debug options:**
  ```
  $godot = 'C:\Users\smeefer\nhmh\tools\godot\Godot_v4.7.2-stable_win64_console.exe'
  & $godot --path game -- --start-at=kitchen_preboss_start --seed=1
  ```
  `--path game` is required (without it the Project Manager opens). 🔍 Confirm whether the `--` separator is needed; the fallback is the same line without `--`.
- **New debug start:** `kitchen_preboss_start` (debug-only) is now at the shelf's start, before the filing cabinet. Saving is blocked in debug-only runs; the respawn point still moves.
- **New data:** `data/jjigi/jjigi_preboss.tres`, `data/loft/` (`manager_loft.tres`, `snap_trap.tres`, `glue_trap.tres`, `hiding_cup.tres`, `crawl_passage.tres`), `data/enemies/loft_rat.tres`, `data/hazards/sauce_squirt.tres`, `data/hazards/rat_gore.tres`, `data/env_specials/heavy_stapler.tres`.

---

## 4. Built this session

Commits before this session's tasks: 3c-ii-e2 `91646be`, log 009 `9c62144`, 3c-ii-f `ac12795`.

| Task | What | Tests after (fast / physics) | Commit |
|---|---|---|---|
| 3c-iii-a | Every 찜기 solid and standable (`JjigiPartDef` stack); used only by **W on the lid**; one heal + save + respawn on the lid; **harmless steam**; dining 찜기 = single bamboo tier (25 × 8 cm, moved 2.0 → 3.5 m on r_t8); `jjigi_problems`; `MapFlow.realign_respawn()` for old saves | 809 / listed files | ✅ `acd21a5` |
| 3c-iii-a2-1 | **Manager's office loft:** shelf route required; 8 boxes back up to rim 3; loft block 172 cm (30 m) closes the floor; filing cabinet climb; desk 74 cm (solid slab); 부르스타 + stacked 찜기 on the desk; temporary binder steps; staged figures behind a screen (later removed); one-way drop to the arena space | 826 / listed files | ✅ pushed 🔍 hash |
| 3c-iii-a2-2 | **Loft rat:** 22 cm body, 20 cm tail, jaw 40% of the body, big incisors; patrol, chase 8 m/s, 0.5 s jaw telegraph, bite 1 heart; every 2nd lunge grabs and drags him into the nest; chew ½ heart/s; wiggle free | 865 / **1314 / 0** | ✅ pushed 🔍 hash |
| 3c-iii-a2-3 | **Rework:** the drop becomes the rat's hole; low shelf over the passage (clearance 1.745 m); stomp, roll, slam bounce off; contact grabs; **bites and chews squirt sauce like blood**; a sauce flick to the face **blinds it 4 s**; dipping dish on the desk refills sauce | 887 / listed files | ✅ pushed 🔍 hash |
| 3c-iii-a2-4 + a2-5 | **Kill:** snap trap (crumb bait pushed off the desk, or self bait); stapler pushed off the passage shelf; death gore (blood, 6 teeth, crushed jaw or flattened body), standable corpse. **Home:** the rat hops at real rat range (90 cm up, 120 cm across), its **nest sits on the hole** (guard radius 40 cm), it returns home after blindness; the lit 부르스타 keeps it off the desk | 938 / **1414 / 0** | ✅ one commit, 🔍 hash |
| 3c-iii-a2-6 | **Glue boards** (15 × 20 cm) on the shelf top and loft box 1 (hold him, or the rat for 5 s); **hiding cup** (W under, flipped if the rat is within 2 m); **crawl passage** behind the filing cabinet, out behind the nest while the rat looks back every 3–6 s; guard grab beats roll and i-frames | 949 / listed files | ✅ pushed 🔍 hash |
| tests | `test_lane_rules` waits a frame before building nodes (passes alone); new `test_loft_pause` | **1434 / 0** (full) | ✅ pushed 🔍 hash |
| 3c-iii-a2-7 | Figures behind the screen removed; desk shakes every 2/3/4 s; slippery splatter around him (removed in a2-8) | 963 / listed files | ✅ pushed 🔍 hash |
| 3c-iii-a2-8 | Splatter removed (shake stays, visual only); **paper cup solid and standable** (W beside it hides), moved to 36.25 m; **rat chase fixed** (root cause: sight blocked by his own ledge, small sight window, 16 m range while hunting, short leash, cup not in its route, 3 s give-up) | 969 / **1461 / 0** | 🔍 commit block given; confirm pushed |

---

## 5. Decisions this session (✅)

**찜기**
1. Both 찜기 are used by **standing on the lid and pressing W**. Heal once, save, respawn on the lid.
2. The pre-boss 찜기 saves and is the kitchen's first respawn point.
3. Dining: a small single bamboo tier. Pre-boss: a tall stacked steamer.
4. **Steam is harmless** on the 찜기.
5. The pre-boss 찜기 can't be on the floor: it sits on a **table (the manager's desk)**, found in a mysterious place up the shelf route.

**The loft**
6. The skimmer → shelf route is **required**.
7. The place is **the manager's office loft**. The ceiling is high and never seen (true scale exceeded on purpose).
8. A **longer beat** with its own hazards: a rat and a mouse trap. Built over several prompts before the arena.
9. **The rat:** huge mouth, huge teeth, a very long jaw. A grab drags him into the nest.
10. The rat comes **after the 찜기** (before it was too brutal with no other respawn).
11. **No brute force:** the player needs environmental objects, sauce blinding, or a thinking escape. Ways past: snap trap (crumb or self bait), stapler crush, lure and blind, crawl passage.
12. A bite looks like a grab start and is gory: **sauce squirts out of him like blood**. The trapped rat **dies** (blood, flying teeth, crushed jaw).
13. The rat **climbs and jumps at real rat height**, its **nest sits on the hole**, the **desk stays safe** (lit 부르스타), glue traps on the ledges. Trap and stapler unchanged.
14. A **hiding cup** and a **secret crawl passage**, both.
15. The cup must be a **real solid object**. The rat must **follow him onto ledges**.

**Staging**
16. NHMH wanted an explicit sex scene behind the screen (restaged, with fluid). The coding agent declined to build it; NHMH chose to **remove the figures**. The desk shake stays as visual scenery. The fluid splatter mechanic was tried and **removed** after playtest.

**Later (noted)**
17. Make the **K3 boiling-pot and steam-lift steam harmless** too, so 찜기 healing makes sense (today the steam lift costs ½ heart/s).

---

## 6. Deviations

| Item | Planned (roadmap, prompts, earlier logs) | Built or decided |
|---|---|---|
| K5 pre-boss 찜기 | On the floor before the arena | On the manager's desk in a loft reached by the skimmer flick |
| K5 | 찜기 then arena | Loft beat: rat, traps, cup, glue, crawl passage between the 찜기 and the arena |
| Shelf | Optional shortcut (3c-ii-e2) | Required route |
| Floor past the fryer | Leads to the 찜기 | Closed by the loft block; boxes lead back to rim 3 |
| Kitchen checkpoints | None until playtests (log 008 #10) | The pre-boss 찜기 is the first respawn point |
| Arena entry | Walk in | 30 m drop through the rat's hole |
| 찜기 rules | Non-solid, W in the zone, respawn 1.6 m right | Solid, W on the lid, respawn on the lid; `solid` and `spawn_offset` removed from `JjigiDef` |
| Desk | Table | Solid slab (his head hit a thin table top) |
| Shelf | 36 cm | 96 cm; fryer floor landing range moved to 164–186 cm |
| Rat | Patrol between cabinet and binders | Sits at home on the nest over the hole; leash 11 cm |
| Rat stun | Stomps stun | Nothing physical works; sauce blinds |
| Cup | Walk-through, at 51.13 m | Solid, standable, at 36.25 m |
| Shelf glue board | Catches him | Only the rat can reach it |
| Crawl passage | — | W teleports at its two mouths; real crawl space between |
| Staged figures | Partly visible scene behind the screen | Removed |

**Agent changes beyond their prompts (all reviewed):** `PlatformDef` flags `temporary_step` and `closes_floor`; `layout_geometry.open_part`; `progress_graph` checks `jjigi_problems`, loft, passage, `_rat_home_problems`, cup; `STANDING_HEIGHT_M` corrected to 0.64 m; `EnemyBase.on_touched` hook from `Ddeok._handle_contact`; `REACTION_STUN` and rat rows in the reaction table; `sauce_pool.set_enabled`; `heavy_object.gd` landing epsilon and a stapler shape; `heavy_object_placement.drop_platform_id`; `hop_route` tries both sides of stacked surfaces and caches steps; `steamer`/`jjigi_def` fear zone; test helpers `put_on_lid`, `on_lid`, `climb_route` in `map1_base.gd`.

---

## 7. Known issues and risks

- **Unchecked hashes** for 3c-iii-a2-1 to a2-8 (🔍).
- **Self-bait trap:** the rat chases at 8 m/s against his 5.5 m/s walk; probably needs a roll.
- **Crumb** lands right on the trap when pushed off the desk; may be too easy.
- **Real-input gaps:** the shelf top (out of his reach), the second loft box, his own drop back down; the post-release grace (fast test only).
- **Cramped slot** between the cup and the trap (0.34 m).
- **Desk top picture** can sit up to 0.157 m off its collider mid-shake.
- **Dish** is the red gochujang pool, not 간장-coloured → FRONTEND.
- **Rat looks:** turned head, hop pose, cup tip, dark crawl space → FRONTEND.
- `test_loft_rat` is slow (~130 s); other test files may share the first-frame problem `test_lane_rules` had.
- `chopsticks.gd` prints "not inside tree" errors in `test_hazards` (not failing; origin unknown).
- A single death in the loft respawns on the 찜기; any death before the 찜기 still goes back to `kitchen_start`.
- Carried: log 009 §7 and log 008 §7.

---

## 8. Playtests owed by NHMH

1. **3c-iii-a:** dining 찜기 (use, quit, Continue); the pre-boss tiers by hand.
2. **Loft:** the climb (steep 1.6–1.8 m steps); each way past the rat (trap with crumb, trap with self bait, stapler, lure + blind, crawl passage); glue boards; the cup; death resets everything.
3. **K4** and the full kitchen run (log 009 §8).
4. Carried: log 008 §8.

(NHMH has played the loft after a2-8: the cup and the chase pass.)

---

## 9. Later list (not scheduled)

- **K3 steam harmless** (decision 17).
- Loft thumping and shaking set-piece (shelved).
- **FRONTEND:** the loft, rat, nest, gore, cup, glue boards, dish colour, both 찜기, the desk; plus logs 008–009 lists.
- Test cleanup: slow rat tests, first-frame problem in other files, chopsticks errors, music leak.
- K4 tuning pass; K1 minor fixes; dining feet and hands.
- Episodes and Maps v0.2; Systems Spec v0.2; start menu; merchant; DDEOK collectible (`k4_slot_ddeok_shelf` and other slots).

---

## 10. Next

### 10.1 3c-iii-b — the 치즈라볶이 arena (gray box) and the cutscene trigger
- The arena sits in the ~15 m space below the rat's hole (he arrives by a 30 m drop). Room may need to grow.
- Boss Sheet §3.1: the big pan on a gas burner, room for the fight, a heavy object reachable near the burner.
- The trigger point for the delivery cutscene (container → bag → rider) after the boss.
- ❓ Whether the arena needs its own respawn point (today a death there returns to the 찜기, above the loft rat).
- Ideas and questions first; prompts under 5 KiB.

### 10.2 Then
- **3d:** the 치즈라볶이 fight (Boss Sheet).
- **Cutscene** (ANIMATOR).
- Episodes and Maps v0.2.

---

## 11. Docs

- New data files listed in §3.
- No production docs superseded. The kitchen roadmap stays frozen; K5's deviations are in §6.
- Still out of date: Episodes and Maps v0.1 and the master roadmap (Episode 1 structure).
- This log: `documentation/logs/bunshik-hell_log-010.md` (copy into the repo and commit).
