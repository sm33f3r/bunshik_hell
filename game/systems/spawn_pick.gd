extends RefCounted
## The random part of a "spawn choice" (a thing that may stand in one of several spots, see SpawnEntry):
## a pick made from the game's seed, so the same seed always gives the same spot, and the debug options
## that force a spot. No state of its own: GameState keeps the seed and the picks (and saves them).

## A debug build can force a spot from the command line: godot --path game -- --spawn-pick=<choice>:<spot>
## (e.g. --spawn-pick=ganjang_bottle:under_last_table_left). Not read in an exported release build.
const ARG_PREFIX: String = "--spawn-pick="

## A debug build can fix the run seed for a whole session: godot --path game -- --seed=<n> (n above 0). It
## decides every random pick that comes from the run seed (the 간장 bottle's spot, the later 라면's spawns).
const SEED_PREFIX: String = "--seed="

const FNV_OFFSET: int = 2166136261
const FNV_PRIME: int = 16777619
const MASK_32: int = 0xFFFFFFFF


## A fresh non-zero seed (0 means "no seed yet").
static func new_seed() -> int:
	return int(randi() % 2147483646) + 1


## The seed a debug option fixes for this session (0 = none, or not a debug build).
static func seed_from_args(args: PackedStringArray, debug_build: bool) -> int:
	if not debug_build:
		return 0
	for arg: String in args:
		if arg.begins_with(SEED_PREFIX):
			var text: String = arg.trim_prefix(SEED_PREFIX)
			if text.is_valid_int() and int(text) > 0:
				return mini(int(text), 2147483646)
	return 0


static func cmdline_seed() -> int:
	return seed_from_args(OS.get_cmdline_user_args(), OS.is_debug_build())


## A 32-bit number from a seed, a name and a number (a life, an index): the same three always give the same
## number, whatever the engine's string hash does. Used to seed a random stream of its own.
static func mix(seed_value: int, key: String, index: int = 0) -> int:
	var h: int = FNV_OFFSET
	for byte: int in ("%d:%s:%d" % [seed_value, key, index]).to_utf8_buffer():
		h = ((h ^ byte) * FNV_PRIME) & MASK_32
	return (h ^ (h >> 15)) & MASK_32


## Which of `count` spots this seed picks for this choice: deterministic, spread over the spots.
## (FNV-1a over the seed and the choice id, so it does not depend on the engine's string hash.)
static func pick_index(seed_value: int, choice_id: String, count: int) -> int:
	if count <= 1:
		return 0
	var h: int = FNV_OFFSET
	for byte: int in ("%d:%s" % [seed_value, choice_id]).to_utf8_buffer():
		h = ((h ^ byte) * FNV_PRIME) & MASK_32
	h = (h ^ (h >> 15)) & MASK_32 # the low bits of FNV are weak for tiny counts
	return h % count


## The spot a debug option forces for this choice ("" = none).
static func cmdline_override(choice_id: String) -> String:
	if not OS.is_debug_build():
		return ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(ARG_PREFIX):
			var parts: PackedStringArray = arg.trim_prefix(ARG_PREFIX).split(":", false, 1)
			if parts.size() == 2 and parts[0] == choice_id:
				return parts[1]
	return ""
