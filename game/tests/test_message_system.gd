extends "res://tests/base_test.gd"
## Task 3c-ii-c3: the reusable printed-message system (systems/message_pool.gd, message_picker.gd, message_font.gd) and the 50 approved
## order-slip lines in data/messages/ep01_k3_order_slips.json: the file, the picking, the order numbers, the Korean glyphs, the paid
## DDEOK lines in GameState and the save. Fast: fresh instances only.

const MessagePoolScript := preload("res://systems/message_pool.gd")
const MessagePickerScript := preload("res://systems/message_picker.gd")
const MessageFontScript := preload("res://systems/message_font.gd")
const GameStateScript := preload("res://systems/game_state.gd")
const SaveSystemScript := preload("res://systems/save_system.gd")

const FILE := "res://data/messages/ep01_k3_order_slips.json"
const TEMP_DIR := "user://test_tmp_slips"

## The text NHMH approved, as in the task: " / " is a line break. Copied, never edited. id -> text.
const APPROVED: Dictionary = {
	"A01": "참치김밥 2 / 콜라 1",
	"A02": "떡볶이 1 / 순대 1 / 튀김 모둠 1",
	"A03": "라볶이 1 / 단무지 없이",
	"A04": "김밥 3 / 사이다 1",
	"A05": "치즈김밥 1 / 라면 1",
	"A06": "쫄면 1 / 군만두 1",
	"A07": "떡볶이 2 / 어묵 2",
	"A08": "돈가스김밥 2",
	"A09": "순대 1 (내장 X)",
	"A10": "김치볶음밥 1 / 계란 프라이 추가",
	"A11": "라면 1 / 공깃밥 1",
	"A12": "오므라이스 1",
	"A13": "꼬마김밥 5",
	"A14": "떡볶이 1 (순한맛)",
	"A15": "튀김 모둠 2 / 콜라 2",
	"A16": "참치김밥 1 / 라면 1 / 요청: 문 앞에 두고 벨 X",
	"A17": "떡볶이 2 / 순대 1 / 요청: 아기 자요. 노크 금지",
	"A18": "김밥 4 / 요청: 수저 X",
	"A19": "라볶이 1 / 치즈 추가 / 요청: 경비실에 맡겨주세요",
	"A20": "쫄면 1 / 군만두 1 / 요청: 공동현관 #1234",
	"A21": "치즈김밥 2 / 콜라 1 / 요청: 도착하면 문자 주세요",
	"A22": "떡볶이 1 / 튀김 모둠 1 / 요청: 현관 앞 택배함에 넣어주세요",
	"A23": "라면 2 / 요청: 개 있어요. 문 살짝만 열어요",
	"A24": "김밥 2 / 어묵 1 / 요청: 엘베 고장. 계단 이용",
	"A25": "순대 2 / 떡볶이 1 / 요청: 빨리요. 배고파 죽음",
	"B01": "생돼지 등심 육회 XL",
	"B02": "오리 부리 + 깃털 튀김 M",
	"B03": "바퀴벌레 김밥 (다리 많이) 2",
	"B04": "사장님 손톱 떡볶이 L",
	"B05": "쥐꼬리 순대 1 (꼬리 길게)",
	"B06": "삶은 양말 라면 1 / 냄새 진하게",
	"B07": "머리카락 쫄면 XL (긴 머리로)",
	"B08": "개구리 알 사이다 2",
	"B09": "기름때 튀김 모둠 L (환풍기 쪽 걸로)",
	"B10": "땀에 절은 행주 무침 1",
	"B11": "비둘기 통구이 + 치즈 폭탄 M",
	"B12": "고무장갑 어묵 3",
	"B13": "생선 눈알 김밥 (눈 뜬 걸로) 2",
	"B14": "소 혀 떡꼬치 XL / 침 듬뿍",
	"B15": "살아 있는 떡 1 (도망 못 가게 묶어서)",
	"C01": "야 씨발 막내 휴게실로 기어 와라. 무릎 꿇고 대기",
	"C02": "니 엉덩이 내 사무실로 당장 배달해라 개새끼야",
	"C03": "오늘 퇴근 없음. 밤새도록 내 사무실에서 야근해라 ㅋㅋ",
	"C04": "웃어 씨발년아. 웃는 얼굴 안 보이면 월급 깐다",
	"C05": "니 냄새 존나 좋더라. 앞치마 벗어서 내 서랍에 넣어놔",
	"C06": "CCTV로 다 보고 있다. 엉덩이 좀 더 흔들면서 일해라",
	"C07": "싱크대에서 다시 똥 싸러 와라. 이번엔 니가 치워",
	"C08": "화장실 변기 혀로 닦아놔라. 검사한다 씨발",
	"C09": "내 팬티 빨아서 육수 통에 넣어라. 오늘 국물은 그걸로 간다",
	"C10": "니가 토한 거 김밥에 말아서 손님한테 내라 ㅋㅋ 개좆같은 년아",
}
const HEADER := "주문번호 #{order_no}"
const DDEOK_IDS: Array[String] = ["C02", "C04", "C06", "C08", "C10"]


func _pool() -> MessagePoolScript:
	return MessagePoolScript.load_file(FILE) as MessagePoolScript


func _picker(seed_value: int) -> MessagePickerScript:
	var picker: MessagePickerScript = MessagePickerScript.new(_pool(), seed_value)
	picker.forced_category = "" # a --slip-category on the command line must not change a test
	return picker


# --- The file ------------------------------------------------------------------------------------------

func test_the_file_loads_with_fifty_lines_25_15_10() -> void:
	var pool: MessagePoolScript = _pool()
	check(pool.valid(), "the file is valid: %s" % str(pool.errors))
	check_eq(pool.line_count(), 50, "50 lines")
	check_eq(pool.lines_of("A").size(), 25, "25 in A")
	check_eq(pool.lines_of("B").size(), 15, "15 in B")
	check_eq(pool.lines_of("C").size(), 10, "10 in C")
	check_eq(pool.header, HEADER, "the header")


func test_every_line_is_exactly_the_approved_text() -> void:
	var pool: MessagePoolScript = _pool()
	for id: String in APPROVED:
		var line: Dictionary = pool.find_line(id)
		check(not line.is_empty(), "line %s exists" % id)
		if not line.is_empty():
			check_eq(line["text"], String(APPROVED[id]).replace(" / ", "\n"), "text of %s" % id)
	for cat_id: String in pool.category_ids:
		for line: Dictionary in pool.lines_of(cat_id):
			check(APPROVED.has(line["id"]), "%s is an approved line" % line["id"])
			check(String(line["id"]).begins_with(cat_id), "%s is in category %s" % [line["id"], cat_id])


func test_ids_are_unique_and_weights_and_ddeok_are_as_specified() -> void:
	var pool: MessagePoolScript = _pool()
	var seen: Dictionary = {}
	for cat_id: String in pool.category_ids:
		for line: Dictionary in pool.lines_of(cat_id):
			check(not seen.has(line["id"]), "id %s once" % line["id"])
			seen[line["id"]] = true
			check(String(line["text"]).strip_edges() != "", "%s has text" % line["id"])
			check(float(line["weight"]) > 0.0, "%s weight above 0" % line["id"])
	check_eq(float(pool.categories["A"]["weight"]), 70.0, "A weight")
	check_eq(float(pool.categories["B"]["weight"]), 25.0, "B weight")
	check_eq(float(pool.categories["C"]["weight"]), 5.0, "C weight")
	for line: Dictionary in pool.lines_of("A") + pool.lines_of("B"):
		check_eq(float(line["weight"]), 1.0, "%s has the default weight" % line["id"])
		check_eq(int(line["ddeok"]), 0, "%s carries no DDEOK" % line["id"])
	for i: int in 10:
		var id: String = "C%02d" % (i + 1)
		var line: Dictionary = pool.find_line(id)
		check_eq(float(line["weight"]), 2.0 if i < 6 else 1.0, "weight of %s" % id)
		check_eq(int(line["ddeok"]), 1 if DDEOK_IDS.has(id) else 0, "DDEOK of %s" % id)


func test_a_broken_file_reports_clear_errors_and_never_crashes() -> void:
	var cases: Dictionary = {
		"not json": "{ this is not json",
		"not an object": "[1, 2, 3]",
		"no header": '{"categories": {"A": {"weight": 1, "lines": [{"id": "A1", "text": "x"}]}}}',
		"no categories": '{"header": "h", "categories": {}}',
		"zero weight": '{"header": "h", "categories": {"A": {"weight": 0, "lines": [{"id": "A1", "text": "x"}]}}}',
		"no lines": '{"header": "h", "categories": {"A": {"weight": 1, "lines": []}}}',
		"empty text": '{"header": "h", "categories": {"A": {"weight": 1, "lines": [{"id": "A1", "text": "  "}]}}}',
		"no id": '{"header": "h", "categories": {"A": {"weight": 1, "lines": [{"text": "x"}]}}}',
		"duplicate id": '{"header": "h", "categories": {"A": {"weight": 1, "lines": [{"id": "A1", "text": "x"}, {"id": "A1", "text": "y"}]}}}',
		"bad line weight": '{"header": "h", "categories": {"A": {"weight": 1, "lines": [{"id": "A1", "text": "x", "weight": -2}]}}}',
		"bad ddeok": '{"header": "h", "categories": {"A": {"weight": 1, "lines": [{"id": "A1", "text": "x", "ddeok": 1.5}]}}}',
		"wrong types": '{"header": 5, "categories": {"A": 7}}',
	}
	for case_name: String in cases:
		var pool: MessagePoolScript = MessagePoolScript.from_text(String(cases[case_name])) as MessagePoolScript
		check(not pool.valid(), "%s: not valid" % case_name)
		check(not pool.errors.is_empty() and String(pool.errors[0]).length() > 8, "%s: says what is wrong (%s)" % [case_name, str(pool.errors)])
	var missing: MessagePoolScript = MessagePoolScript.load_file("res://data/messages/nope.json") as MessagePoolScript
	check(not missing.valid(), "a missing file is an error, not a crash")
	check(String(missing.errors[0]).contains("nope.json"), "it names the file")


func test_the_header_fills_in_the_order_number() -> void:
	var pool: MessagePoolScript = _pool()
	check_eq(pool.header_for("0427"), "주문번호 #0427", "header with number")
	check_eq(pool.slip_text(pool.find_line("A01"), "0427"), "주문번호 #0427\n참치김밥 2\n콜라 1", "the whole slip")


# --- Picking -------------------------------------------------------------------------------------------

func test_the_category_split_is_about_70_25_5() -> void:
	MessagePickerScript.forget_session()
	var picker: MessagePickerScript = _picker(7)
	var counts: Dictionary = {"A": 0, "B": 0, "C": 0}
	var n: int = 20000
	for i: int in n:
		counts[picker.pick_category()] += 1
	check(absf(float(counts["A"]) / n - 0.70) < 0.015, "A about 70%% (%s)" % str(counts))
	check(absf(float(counts["B"]) / n - 0.25) < 0.015, "B about 25%%")
	check(absf(float(counts["C"]) / n - 0.05) < 0.01, "C about 5%%")


func test_inside_c_the_weight_two_lines_come_up_twice_as_often() -> void:
	# The first line of a fresh round: C01-C06 (weight 2) are 12 of 16, each twice as likely as one of C07-C10.
	var first_count: Dictionary = {}
	var n: int = 8000
	for i: int in n:
		var picker: MessagePickerScript = _picker(1000 + i)
		var id: String = String(picker.pick_line("C")["id"])
		first_count[id] = int(first_count.get(id, 0)) + 1
	var heavy: float = 0.0
	var light: float = 0.0
	for i: int in 10:
		var id: String = "C%02d" % (i + 1)
		if i < 6:
			heavy += float(first_count.get(id, 0)) / 6.0
		else:
			light += float(first_count.get(id, 0)) / 4.0
	var ratio: float = heavy / maxf(light, 1.0)
	check(ratio > 1.8 and ratio < 2.2, "weight-2 lines about twice as likely as weight-1 (ratio %.2f)" % ratio)
	check_eq(first_count.size(), 10, "every C line can come first")


func test_no_line_repeats_until_the_pool_is_used_up() -> void:
	var picker: MessagePickerScript = _picker(99)
	for cat_id: String in ["A", "B", "C"]:
		var count: int = picker.pool.lines_of(cat_id).size()
		var seen: Dictionary = {}
		for i: int in count:
			var id: String = String(picker.pick_line(cat_id)["id"])
			check(not seen.has(id), "%s not repeated in its round" % id)
			seen[id] = true
		check_eq(seen.size(), count, "round of %s used every line once" % cat_id)
		var again: String = String(picker.pick_line(cat_id)["id"])
		check(seen.has(again), "then it starts over (%s)" % again)


func test_order_numbers_are_four_digits_and_never_repeat_in_a_session() -> void:
	MessagePickerScript.forget_session()
	var picker: MessagePickerScript = _picker(5)
	var other: MessagePickerScript = _picker(5) # the same seed on another machine: the numbers still differ
	var seen: Dictionary = {}
	for i: int in 1500:
		var no: String = (picker if i % 2 == 0 else other).next_order_no()
		check_eq(no.length(), 4, "four characters")
		check(no.is_valid_int(), "digits only (%s)" % no)
		check(not seen.has(no), "%s is new" % no)
		seen[no] = true
	check_eq(MessagePickerScript.session_order_count(), 1500, "the session remembers them")
	MessagePickerScript.forget_session()


func test_the_same_seed_gives_the_same_slips_and_another_seed_others() -> void:
	MessagePickerScript.forget_session()
	var a: MessagePickerScript = _picker(4242)
	var first: Array[String] = []
	for i: int in 12:
		first.append(String(a.next_slip()["text"]))
	MessagePickerScript.forget_session()
	var b: MessagePickerScript = _picker(4242)
	for i: int in 12:
		check_eq(String(b.next_slip()["text"]), first[i], "slip %d repeats with the same seed" % i)
	MessagePickerScript.forget_session()
	var c: MessagePickerScript = _picker(4243)
	var same: int = 0
	for i: int in 12:
		if String(c.next_slip()["text"]) == first[i]:
			same += 1
	check(same < 12, "another seed gives other slips")
	MessagePickerScript.forget_session()


func test_a_forced_category_only_in_a_debug_build() -> void:
	check_eq(MessagePickerScript.category_from_args(PackedStringArray(["--slip-category=C"]), true), "C", "forced in a debug build")
	check_eq(MessagePickerScript.category_from_args(PackedStringArray(["--slip-category=C"]), false), "", "ignored in a release build")
	check_eq(MessagePickerScript.category_from_args(PackedStringArray(["--seed=5"]), true), "", "nothing asked")
	var picker: MessagePickerScript = _picker(3)
	picker.forced_category = "C"
	for i: int in 20:
		check_eq(picker.pick_category(), "C", "always C")


# --- The glyphs ----------------------------------------------------------------------------------------

func test_the_font_covers_every_character_the_file_prints() -> void:
	var pool: MessagePoolScript = _pool()
	var chars: String = pool.characters()
	check(chars.length() > 100, "the file has plenty of characters (%d)" % chars.length())
	var missing: String = MessageFontScript.missing(chars)
	check_eq(missing, "", "characters the message font has no glyph for")
	check_eq(MessageFontScript.missing("가나다ㅋ#X+()0123456789:."), "", "the odd ones: jamo, digits, signs")
	check(MessageFontScript.missing(String.chr(0xE000)) != "", "missing() does report a character no font has")


# --- The paid lines in GameState and the save ---------------------------------------------------------------

func test_a_reward_line_pays_once_per_save_file() -> void:
	var gs: GameStateScript = GameStateScript.new()
	check(not gs.is_reward_paid("C02"), "not paid yet")
	check(gs.pay_reward("C02", 1), "first touch pays")
	check_eq(gs.ddeok, 1, "one DDEOK")
	check(gs.is_reward_paid("C02"), "paid")
	check(not gs.pay_reward("C02", 1), "the same line never pays twice")
	check_eq(gs.ddeok, 1, "still one")
	check(gs.pay_reward("C04", 1), "another line pays")
	check_eq(gs.ddeok, 2, "two")
	check(not gs.pay_reward("A01", 0), "a line with no DDEOK pays nothing")
	check(not gs.pay_reward("", 1), "an empty id pays nothing")
	check(not gs.is_reward_paid("A01"), "and is not marked")
	gs.free()


func test_paid_lines_are_saved_and_survive_a_reload_and_a_new_game_clears_them() -> void:
	DirAccess.make_dir_recursive_absolute(TEMP_DIR)
	var saves: SaveSystemScript = SaveSystemScript.new()
	saves.save_path = TEMP_DIR + "/slot_test.json"
	var a: GameStateScript = GameStateScript.new()
	a.pay_reward("C06", 1)
	check(saves.save_game(a), "saved: %s" % saves.last_error)
	var b: GameStateScript = GameStateScript.new()
	check(saves.load_game(b), "loaded: %s" % saves.last_error)
	check_eq(b.ddeok, 1, "the DDEOK is back")
	check(b.is_reward_paid("C06"), "the paid line is back")
	check(not b.pay_reward("C06", 1), "it does not pay again after the reload")
	check(b.to_dict().has("paid_reward_lines"), "the additive save key")
	check_eq(int(JSON.parse_string(FileAccess.get_file_as_string(saves.save_path))["save_version"]), 1, "save_version stays 1")
	b.reset()
	check(not b.is_reward_paid("C06"), "a new game starts unpaid")
	var old: GameStateScript = GameStateScript.new()
	old.from_dict({"hearts": 4, "ddeok": 3})
	check(old.paid_reward_lines.is_empty(), "an older save without the key loads with none paid")
	old.from_dict({"paid_reward_lines": ["C02", 5, "", "C02", "C04"]})
	check_eq(old.paid_reward_lines, ["C02", "C04"] as Array[String], "junk and duplicates in the key are dropped")
	DirAccess.remove_absolute(saves.save_path)
	DirAccess.remove_absolute(TEMP_DIR)
	for node: Object in [saves, a, b, old]:
		node.free()
