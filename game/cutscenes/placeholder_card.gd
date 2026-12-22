extends CanvasLayer
## A placeholder cutscene card (task 3c-iii-b2b-2): the screen fades to black, an English card with the cutscene's label shows for its duration, then `on_done` is called with
## the scene to go to. A real cutscene replaces it by cutscene id (CutsceneDef). Time runs in physics ticks, so a paused world holds it.

const CutsceneDefScript := preload("res://cutscenes/cutscene_def.gd")

enum Phase { FADE, CARD, DONE }

signal finished(scene_path: String)

var phase: Phase = Phase.FADE
## Seconds into the phase.
var t: float = 0.0
var cutscene: CutsceneDefScript
var fade_s: float = 0.6
var scene_path: String = ""
var on_done: Callable = Callable()

var _black: ColorRect
var _label: Label


func start(p_cutscene: CutsceneDefScript, p_fade_s: float, font_size: int, p_scene_path: String, p_on_done: Callable) -> void:
	cutscene = p_cutscene
	fade_s = maxf(p_fade_s, 0.01)
	scene_path = p_scene_path
	on_done = p_on_done
	layer = 60
	_black = ColorRect.new()
	_black.name = "Black"
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	_label = Label.new()
	_label.name = "Card"
	_label.text = cutscene.placeholder_label if cutscene != null else ""
	_label.add_theme_font_size_override("font_size", font_size)
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.visible = false
	add_child(_label)


func alpha() -> float:
	return _black.color.a if _black != null else 0.0


func card_visible() -> bool:
	return _label != null and _label.visible


func card_text() -> String:
	return _label.text if _label != null else ""


func _physics_process(delta: float) -> void:
	match phase:
		Phase.FADE:
			t += delta
			_black.color.a = clampf(t / fade_s, 0.0, 1.0)
			if t >= fade_s:
				_black.color.a = 1.0
				phase = Phase.CARD
				t = 0.0
				_label.visible = true
		Phase.CARD:
			t += delta
			if t >= (cutscene.duration_s if cutscene != null else 3.0):
				phase = Phase.DONE
				_label.visible = false
				finished.emit(scene_path)
				if on_done.is_valid():
					on_done.call(scene_path)
