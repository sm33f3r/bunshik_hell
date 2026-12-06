extends Resource
## Her lines, exactly as written by NHMH (Korean only). Do not "fix" spelling, spacing or
## punctuation here: they are NHMH's text.

@export var opening: String = ""
@export var stage_1_enter: String = ""
@export var stage_1_later: String = ""
@export var stage_2_enter: String = ""
@export var stage_3_enter: String = ""
@export var mandu_break: String = ""
@export var final_stab: String = ""


## Optional recorded voice of each line (empty = silent), played on the Dialogue bus when the line shows.
@export_group("Voice")
@export var opening_voice: AudioStream
@export var stage_1_enter_voice: AudioStream
@export var stage_1_later_voice: AudioStream
@export var stage_2_enter_voice: AudioStream
@export var stage_3_enter_voice: AudioStream
@export var mandu_break_voice: AudioStream
@export var final_stab_voice: AudioStream
## Voices of her reactions (PrologueData.reactions), in the same order. Missing or empty = silent.
@export var reaction_voices: Array[AudioStream] = []


## The voice of a line by its key, or null.
func get_voice(key: String) -> AudioStream:
	var value: Variant = get(key + "_voice")
	return value as AudioStream if value is AudioStream else null


## The voice of reaction number `index`, or null.
func get_reaction_voice(index: int) -> AudioStream:
	return reaction_voices[index] if index >= 0 and index < reaction_voices.size() else null


## "" for an unknown key.
func get_line(key: String) -> String:
	var value: Variant = get(key)
	return value if value is String else ""
