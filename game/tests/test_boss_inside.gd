extends "res://tests/base_test.gd"
## Task 3d-2c (the attack inside the boss and the clench), fast checks on fresh instances (no autoload state): every new number is in the boss's data and positive, the meter fills in 5.0 s and drains 2x,
## a mid-air roll knocks 2 teeth, the jump-and-roll hint is made of the input map's key and button names only (no Korean, none of the English action names), and the scheduler's gap after he comes out is
## 0.5 to 1.0 s. The real-input versions: physics/test_boss_inside_run.gd.

const BossDefScript := preload("res://hazards/boss_stand_in_def.gd")
const GlyphsScript := preload("res://systems/action_glyphs.gd")
const InsideScript := preload("res://hazards/boss_inside.gd")

const BOSS_PATH := "res://data/arena/boss_stand_in.tres"


func _def() -> BossDefScript:
	return load(BOSS_PATH) as BossDefScript


func test_the_new_values_are_in_the_boss_data_and_positive() -> void:
	var def: BossDefScript = _def()
	check(def != null, "the boss's data loads")
	var positive: Array[String] = ["roll_window_s", "air_roll_teeth", "inside_front_alpha", "ghost_outline_scale", "jolt_s", "jolt_mass_cm", "jolt_teeth_cm", "jolt_hz", "hint_height_m", "hint_font_size",
		"hint_pixel_size", "clench_s", "clench_wobble_s", "clench_close_s", "clench_bite_cm", "clench_wobble_cm", "clench_wobble_hz", "attack_after_exit_min_s", "attack_after_exit_max_s", "absorb_fill_s", "absorb_drain_mult"]
	for field: String in positive:
		check(float(def.get(field)) > 0.0, "%s is positive (%s)" % [field, str(def.get(field))])
	check(def.clench_bounce_m_s.x > 0.0 and def.clench_bounce_m_s.y > 0.0, "the bounce goes away from the mass and up")
	check(def.ghost_outline_color.a > 0.0 and def.hint_color.a > 0.0, "the outline and the hint are drawn")


func test_the_briefs_numbers() -> void:
	var def: BossDefScript = _def()
	check_eq(def.absorb_fill_s, 5.0, "the meter fills in 5.0 s (was 3.0)")
	check_eq(def.absorb_drain_mult, 2.0, "and drains 2x")
	check_eq(def.air_roll_teeth, 2, "a mid-air roll knocks 2 teeth")
	check_eq(def.teeth_per_hit, 1, "every other hit still 1")
	check_eq(def.hit_invulnerable_s, 0.6, "the normal invulnerability is still 0.6 s")
	check(def.roll_window_s <= 0.15, "a roll and a jump up to 0.15 s apart are one attack, and the exit is at most 0.15 s later")
	check_eq(def.clench_s, 4.0, "the mouth clenches for 4.0 s")
	check_eq(def.clench_wobble_s, 0.5, "with a wobble in its last 0.5 s")
	check(def.clench_wobble_s < def.clench_s, "(the wobble fits in the clench)")
	check(def.attack_after_exit_min_s == 0.5 and def.attack_after_exit_max_s == 1.0, "the next attack starts 0.5 to 1.0 s after he comes out")
	check(def.attack_after_exit_max_s < def.attack_idle_min_s, "(sooner than the full idle gap)")
	check(def.inside_front_alpha < 1.0, "the front of the mass is more see-through inside")
	check(def.ghost_color.a >= 0.9, "his ghost is bright and nearly opaque")


## The hint is the key or button names of the input map: for the jump and then the roll, on each device: no Korean, and no action word the way a label would say it.
func test_the_hint_icons_use_no_korean_and_no_english_action_words() -> void:
	var seen: Dictionary = {}
	for pad: bool in [false, true]:
		for action: String in ["jump", "roll"]:
			var text: String = "[%s]" % GlyphsScript.glyph(action, pad)
			seen[text] = true
			check(text.length() > 2, "%s on %s has a glyph: %s" % [action, "the pad" if pad else "the keyboard", text])
			for i: int in text.length():
				var code: int = text.unicode_at(i)
				check(not (code >= 0xAC00 and code <= 0xD7A3) and not (code >= 0x1100 and code <= 0x11FF) and not (code >= 0x3130 and code <= 0x318F), "no Korean in %s (char %d)" % [text, i])
			for word: String in ["jump", "roll", "slam", "press", "hold", "tap", "attack"]:
				check(not text.to_lower().contains(word), "%s holds no action word '%s'" % [text, word])
	check(seen.size() >= 3, "the jump and the roll differ on a device")
	check(GlyphsScript.glyph("jump", false) != GlyphsScript.glyph("roll", false), "the jump's key is not the roll's")
	check(GlyphsScript.glyph("jump", true) != GlyphsScript.glyph("roll", true), "the jump's button is not the roll's")


func test_the_hint_script_makes_no_text_of_its_own() -> void:
	var source: String = FileAccess.get_file_as_string("res://hazards/boss_inside.gd")
	var start: int = source.find("func _refresh_hint")
	var end: int = source.find("func hint_text")
	var body: String = source.substr(start, end - start)
	check(body.contains("ActionGlyphsScript.glyph"), "it reads the glyphs from the input map")
	var quoted: int = 0
	for line: String in body.split("\n"):
		if line.contains("_hint.text ="):
			quoted += line.count("\"")
	check_eq(quoted, 6, "and the only quotes in its text line are the bracket format and the two action ids")


func test_the_first_attack_flag_is_per_process_and_resets() -> void:
	InsideScript.reset_session()
	check(not InsideScript.attacked_this_session, "a new session has had no attack")
	InsideScript.attacked_this_session = true
	InsideScript.reset_session()
	check(not InsideScript.attacked_this_session, "reset puts it back")
