extends RefCounted
## The font the printed messages (slips, the slip card) are drawn in. The project has no font file of its own: Korean comes from the
## computer's. This asks for a Korean-capable system font by name (the first one found is used) and can say which characters of a
## text it does not cover, so a test (and the machine, at load) can tell a missing glyph from a good slip.

const FONT_NAMES: PackedStringArray = ["Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "Noto Sans KR", "NanumGothic", "Nanum Gothic", "Gulim", "sans-serif"]

static var _font: SystemFont = null


static func font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = FONT_NAMES
		_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _font


## The characters of `text` that `font_to_check` has no glyph for (blank and line breaks do not count); "" = all covered.
static func missing(text: String, font_to_check: Font = null) -> String:
	var f: Font = font_to_check if font_to_check != null else font()
	var out: String = ""
	for i: int in text.length():
		var ch: String = text[i]
		if ch == "\n" or ch == " " or ch == "\t":
			continue
		if not f.has_char(ch.unicode_at(0)) and not out.contains(ch):
			out += ch
	return out
