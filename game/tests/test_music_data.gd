extends "res://tests/base_test.gd"
## Task A2-core: the background music as data (Map 1's layout) and MapFlow's rule for starting it.
## Fresh instances only; no autoload.

const MapFlowScript := preload("res://maps/layout/map_flow.gd")
const MapLayoutScript := preload("res://maps/layout/map_layout.gd")
const MapSectionScript := preload("res://maps/layout/map_section.gd")
const AudioManagerScript := preload("res://systems/audio_manager.gd")

const PLAYLIST_PATH: String = "res://audio/music/ep1-lunch-playlist.tres"

var _nodes: Array[Node] = []


func after_each() -> void:
	for node: Node in _nodes:
		if is_instance_valid(node):
			if node is AudioManagerScript:
				(node as AudioManagerScript).stop_music()
			node.free()
	_nodes.clear()


func _layout() -> MapLayoutScript:
	return load(MapFlowScript.LAYOUT_PATH) as MapLayoutScript


func test_map_1_has_the_lunch_playlist_and_its_fades() -> void:
	var layout: MapLayoutScript = _layout()
	check(layout.music != null, "a music stream")
	if layout.music == null:
		return
	check_eq(layout.music.resource_path, PLAYLIST_PATH, "the lunch playlist")
	check_eq(layout.music_fade_in_s, 2.0, "fades in over 2 s")
	check_eq(layout.music_fade_out_s, 1.0, "fades out over 1 s")
	var playlist: AudioStreamPlaylist = layout.music as AudioStreamPlaylist
	check(playlist != null and playlist.loop, "a looping playlist")
	check_eq(playlist.fade_time, 4.0, "its own crossfade is untouched")


func test_only_the_prologue_is_music_silent() -> void:
	var silent: Array[String] = []
	for section: MapSectionScript in _layout().sections:
		if section.music_silent:
			silent.append(section.id)
	check_eq(silent, ["prologue"] as Array[String], "silent sections")


func test_a_silent_section_starts_nothing_and_any_other_starts_it_once() -> void:
	var manager: AudioManagerScript = AudioManagerScript.new()
	tree.root.add_child(manager)
	_nodes.append(manager)
	await tree.process_frame
	manager.set_process(false)
	var flow: MapFlowScript = MapFlowScript.new()
	_nodes.append(flow)
	flow.layout = _layout()
	flow.audio_manager = manager
	flow.enable_section("prologue")
	check(not manager.is_music_playing(), "the prologue is silent")
	flow.enable_section("tutorial")
	check(manager.is_music_playing() and manager.current_stream() == flow.layout.music, "the tutorial starts it")
	check_eq(manager.fade_duration, 2.0, "with the data's fade-in")
	manager.advance_fade(0.5)
	flow.enable_section("dining_room_start")
	flow.enable_section("kitchen")
	check_eq(manager.fade_elapsed, 0.5, "more sections do not start it again")
	flow.fade_out_music()
	check_eq(manager.fade_state, AudioManagerScript.Fade.OUT, "fading out")
	check_eq(manager.fade_duration, 1.0, "with the data's fade-out")
	manager.advance_fade(1.0)
	check(not manager.is_music_playing(), "stopped")


func test_a_flow_without_an_audio_manager_or_music_is_quiet() -> void:
	var flow: MapFlowScript = MapFlowScript.new()
	_nodes.append(flow)
	flow.layout = _layout()
	flow.enable_section("tutorial")
	flow.fade_out_music()
	check(flow.enabled_sections.has("tutorial"), "sections work without sound")
	var manager: AudioManagerScript = AudioManagerScript.new()
	tree.root.add_child(manager)
	_nodes.append(manager)
	await tree.process_frame
	flow.audio_manager = manager
	flow.layout = MapLayoutScript.new()
	flow.start_music_for(MapSectionScript.new())
	check(not manager.is_music_playing(), "a layout with no music plays none")
