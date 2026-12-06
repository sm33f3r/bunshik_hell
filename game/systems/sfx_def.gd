class_name SfxDef
extends Resource
## One sound effect of the catalog (data/audio/sfx_catalog.tres). A new sound or variation is an edit of
## this data only: put the files in res://audio/sfx/ and add them to `streams`.

@export var id: String = ""
## The variations; AudioManager picks one at random. Empty = silent.
@export var streams: Array[AudioStream] = []
@export var volume_db: float = 0.0
## Random pitch, as a part of normal speed (0.05 = ±5%).
@export_range(0.0, 0.5, 0.01) var pitch_variation: float = 0.0
## How many of this sound may play at once (0 = no limit).
@export var max_instances: int = 0
## The shortest time between two starts, in seconds.
@export var min_interval_s: float = 0.0
@export_enum("SFX", "Dialogue") var bus: String = "SFX"


## The streams that are really there (empty slots left out).
func usable_streams() -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	for stream: AudioStream in streams:
		if stream != null:
			out.append(stream)
	return out
