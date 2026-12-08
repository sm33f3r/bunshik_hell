extends RefCounted
## A pool of printed messages for one machine (an order printer, later a fax or a ticket machine), read from a JSON file made
## to be edited by hand (data/messages/*.json). Outside data is JSON only, never a .tres. Format:
##   { "header": "주문번호 #{order_no}",
##     "categories": { "A": {"weight": 70, "lines": [ {"id": "A01", "text": "...\n...", "weight": 2, "ddeok": 1}, ... ]}, ... } }
## A line's "weight" is optional (default 1) and so is its "ddeok" (how much DDEOK the printed slip carries, default 0).
## `load_file` never crashes on a bad file: it returns a pool with `errors` filled (one readable line each) and `valid()` false.

const MAX_FILE_BYTES: int = 1_048_576
const DEFAULT_LINE_WEIGHT: float = 1.0

var header: String = ""
## Category id -> {"weight": float, "lines": Array[Dictionary{id, text, weight, ddeok}]}; ids in file order in `category_ids`.
var categories: Dictionary = {}
var category_ids: Array[String] = []
var errors: Array[String] = []
var source_path: String = ""


static func load_file(path: String) -> RefCounted:
	var pool: RefCounted = (load("res://systems/message_pool.gd") as GDScript).new()
	pool.source_path = path
	if not FileAccess.file_exists(path):
		pool.errors.append("%s: file not found" % path)
		return pool
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		pool.errors.append("%s: cannot open (error %d)" % [path, FileAccess.get_open_error()])
		return pool
	if file.get_length() > MAX_FILE_BYTES:
		pool.errors.append("%s: file is too big (%d bytes)" % [path, file.get_length()])
		return pool
	pool.parse(file.get_as_text())
	return pool


static func from_text(text: String) -> RefCounted:
	var pool: RefCounted = (load("res://systems/message_pool.gd") as GDScript).new()
	pool.source_path = "(text)"
	pool.parse(text)
	return pool


func valid() -> bool:
	return errors.is_empty()


## Reads the JSON text; every problem found is added to `errors` (the pool is then not valid and holds what could be read).
func parse(text: String) -> void:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		errors.append("%s: not valid JSON (line %d: %s)" % [source_path, json.get_error_line(), json.get_error_message()])
		return
	var root: Variant = json.data
	if not root is Dictionary:
		errors.append("%s: the top level must be an object" % source_path)
		return
	var data: Dictionary = root
	if not data.get("header") is String or String(data["header"]) == "":
		errors.append("%s: \"header\" must be a non-empty string" % source_path)
	else:
		header = data["header"]
	var cats: Variant = data.get("categories")
	if not cats is Dictionary or (cats as Dictionary).is_empty():
		errors.append("%s: \"categories\" must be an object with at least one category" % source_path)
		return
	var seen_ids: Dictionary = {}
	for cat_id: Variant in cats:
		_read_category(String(cat_id), (cats as Dictionary)[cat_id], seen_ids)


func _read_category(cat_id: String, raw: Variant, seen_ids: Dictionary) -> void:
	if not raw is Dictionary:
		errors.append("category %s: must be an object" % cat_id)
		return
	var cat: Dictionary = raw
	var weight: float = _number(cat.get("weight"), -1.0)
	if weight <= 0.0:
		errors.append("category %s: \"weight\" must be a number above 0" % cat_id)
		weight = 0.0
	var lines: Array[Dictionary] = []
	var raw_lines: Variant = cat.get("lines")
	if not raw_lines is Array or (raw_lines as Array).is_empty():
		errors.append("category %s: \"lines\" must be a list with at least one line" % cat_id)
	else:
		for i: int in (raw_lines as Array).size():
			var line: Dictionary = _read_line(cat_id, i, (raw_lines as Array)[i], seen_ids)
			if not line.is_empty():
				lines.append(line)
	categories[cat_id] = {"weight": weight, "lines": lines}
	category_ids.append(cat_id)


func _read_line(cat_id: String, index: int, raw: Variant, seen_ids: Dictionary) -> Dictionary:
	var where: String = "category %s, line %d" % [cat_id, index + 1]
	if not raw is Dictionary:
		errors.append("%s: must be an object" % where)
		return {}
	var line: Dictionary = raw
	var id: String = String(line["id"]) if line.get("id") is String else ""
	if id == "":
		errors.append("%s: \"id\" must be a non-empty string" % where)
		return {}
	where = "line %s" % id
	if seen_ids.has(id):
		errors.append("%s: id used twice" % where)
	seen_ids[id] = true
	var text: String = String(line["text"]) if line.get("text") is String else ""
	if text.strip_edges() == "":
		errors.append("%s: \"text\" must not be empty" % where)
	var weight: float = DEFAULT_LINE_WEIGHT
	if line.has("weight"):
		weight = _number(line["weight"], -1.0)
		if weight <= 0.0:
			errors.append("%s: \"weight\" must be a number above 0" % where)
			weight = DEFAULT_LINE_WEIGHT
	var ddeok: int = 0
	if line.has("ddeok"):
		var amount: float = _number(line["ddeok"], -1.0)
		if amount < 0.0 or amount != floorf(amount):
			errors.append("%s: \"ddeok\" must be a whole number, 0 or more" % where)
		else:
			ddeok = int(amount)
	return {"id": id, "text": text, "weight": weight, "ddeok": ddeok}


static func _number(value: Variant, fallback: float) -> float:
	if value is int or value is float:
		var n: float = float(value)
		return n if is_finite(n) else fallback
	return fallback


# --- Questions ----------------------------------------------------------------------------------------

func lines_of(cat_id: String) -> Array[Dictionary]:
	var cat: Dictionary = categories.get(cat_id, {})
	var out: Array[Dictionary] = []
	for line: Dictionary in cat.get("lines", []):
		out.append(line)
	return out


func line_count() -> int:
	var n: int = 0
	for cat_id: String in category_ids:
		n += lines_of(cat_id).size()
	return n


func find_line(line_id: String) -> Dictionary:
	for cat_id: String in category_ids:
		for line: Dictionary in lines_of(cat_id):
			if line["id"] == line_id:
				return line
	return {}


func category_of(line_id: String) -> String:
	for cat_id: String in category_ids:
		for line: Dictionary in lines_of(cat_id):
			if line["id"] == line_id:
				return cat_id
	return ""


## The header with the order number filled in ("{order_no}" -> four digits).
func header_for(order_no: String) -> String:
	return header.replace("{order_no}", order_no)


## The whole slip as printed: the header, then the line.
func slip_text(line: Dictionary, order_no: String) -> String:
	return "%s\n%s" % [header_for(order_no), String(line["text"])]


## Every distinct character the pool prints (the header and the lines; the digits of the order number are added).
func characters() -> String:
	var seen: Dictionary = {}
	var out: String = ""
	var all_text: String = header.replace("{order_no}", "0123456789")
	for cat_id: String in category_ids:
		for line: Dictionary in lines_of(cat_id):
			all_text += String(line["text"])
	for i: int in all_text.length():
		var ch: String = all_text[i]
		if ch != "\n" and not seen.has(ch):
			seen[ch] = true
			out += ch
	return out
