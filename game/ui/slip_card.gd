extends CanvasLayer
## The card that shows what a printer just printed (same text as the slip), for a few seconds, so it can be read without hunting the
## slip's small writing. Laid out for 1920x1080. It is only a picture: nothing depends on it. The text is Korean, drawn in the
## message font (systems/message_font.gd).

const MessageFontScript := preload("res://systems/message_font.gd")

var _box: PanelContainer
var _label: Label
var _left: float = 0.0


## Built at once (not in _ready), so it works before the tree has started and in tests.
func _init() -> void:
	layer = 12
	_box = PanelContainer.new()
	_box.position = Vector2(1920.0 - 720.0, 250.0)
	_box.custom_minimum_size = Vector2(660.0, 0.0)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.96, 0.9, 0.95)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(22)
	_box.add_theme_stylebox_override("panel", style)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_label.custom_minimum_size = Vector2(616.0, 0.0)
	_label.add_theme_font_override("font", MessageFontScript.font())
	_label.add_theme_font_size_override("font_size", 38)
	_label.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
	_box.add_child(_label)
	add_child(_box)
	_box.visible = false


func show_text(text: String, seconds: float) -> void:
	_label.text = text
	_left = seconds
	_box.visible = true
	_box.size = Vector2(660.0, 0.0)


func tick(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		_box.visible = false


func shown_text() -> String:
	return _label.text if _box != null and _box.visible else ""


func is_showing() -> bool:
	return _box != null and _box.visible
