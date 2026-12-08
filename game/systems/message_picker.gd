extends RefCounted
## Picks what a machine prints from a MessagePool: a category by weight, then a line by its weight inside the category; no line
## repeats until its category's lines are used up (then that category starts over). An order number is four random digits
## (0000-9999) that never repeats in a session. Seeded: the same seed gives the same slips; a machine builds its picker anew each
## life with a seed of that life, so every life prints something else. A debug build can force the category from the command line:
##   godot --path game -- --slip-category=C        (not read in an exported release build)

const MessagePoolScript := preload("res://systems/message_pool.gd")

const CATEGORY_ARG_PREFIX: String = "--slip-category="
const ORDER_DIGITS: int = 10000

## Order numbers already used in this session (every machine, every life) until `forget_session()`.
static var _session_orders: Dictionary = {}

var pool: MessagePoolScript
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## "" = by weight; else always this category (debug).
var forced_category: String = ""
## Category id -> ids of the lines already printed in this round of the category.
var _used: Dictionary = {}


func _init(p_pool: MessagePoolScript = null, seed_value: int = 1) -> void:
	pool = p_pool
	rng.seed = seed_value
	forced_category = category_from_args(OS.get_cmdline_user_args(), OS.is_debug_build())


static func category_from_args(args: PackedStringArray, debug_build: bool) -> String:
	if not debug_build:
		return ""
	for arg: String in args:
		if arg.begins_with(CATEGORY_ARG_PREFIX):
			return arg.trim_prefix(CATEGORY_ARG_PREFIX)
	return ""


static func forget_session() -> void:
	_session_orders.clear()


static func session_order_count() -> int:
	return _session_orders.size()


## One slip: {"category", "line" (the line's dictionary), "order_no" (4 digits), "text" (header + line)}.
func next_slip() -> Dictionary:
	var cat_id: String = pick_category()
	var line: Dictionary = pick_line(cat_id)
	var order_no: String = next_order_no()
	return {"category": cat_id, "line": line, "order_no": order_no, "text": pool.slip_text(line, order_no)}


func pick_category() -> String:
	if forced_category != "" and pool.categories.has(forced_category):
		return forced_category
	var total: float = 0.0
	for cat_id: String in pool.category_ids:
		total += float(pool.categories[cat_id]["weight"])
	var roll: float = rng.randf() * total
	for cat_id: String in pool.category_ids:
		roll -= float(pool.categories[cat_id]["weight"])
		if roll < 0.0:
			return cat_id
	return pool.category_ids[pool.category_ids.size() - 1]


func pick_line(cat_id: String) -> Dictionary:
	var lines: Array[Dictionary] = pool.lines_of(cat_id)
	var used: Array = _used.get(cat_id, [])
	var open: Array[Dictionary] = []
	for line: Dictionary in lines:
		if not used.has(line["id"]):
			open.append(line)
	if open.is_empty():
		used = []
		open = lines
	var total: float = 0.0
	for line: Dictionary in open:
		total += float(line["weight"])
	var roll: float = rng.randf() * total
	var chosen: Dictionary = open[open.size() - 1]
	for line: Dictionary in open:
		roll -= float(line["weight"])
		if roll < 0.0:
			chosen = line
			break
	used.append(chosen["id"])
	_used[cat_id] = used
	return chosen


## Four digits, never one that was used before in this session. (All 10000 used: it starts over rather than hang.)
func next_order_no() -> String:
	if _session_orders.size() >= ORDER_DIGITS:
		_session_orders.clear()
	var n: int = rng.randi_range(0, ORDER_DIGITS - 1)
	while _session_orders.has(n):
		n = (n + 1) % ORDER_DIGITS
	_session_orders[n] = true
	return "%04d" % n
