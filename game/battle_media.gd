extends Node
## Runtime cues reuse a fixed voice pool. Icons and colors are shared by the HUD and status rings.

const ICONS := {
	&"bleed":"bleed", &"burn":"burn", &"chill":"chill", &"freeze":"freeze", &"shock":"shock", &"poison":"poison",
	&"physical":"physical", &"fire":"fire", &"cold":"cold", &"lightning":"lightning", &"toxin":"toxin",
}
const SOUNDS := {&"hit": "hit", &"critical": "critical", &"block": "block", &"cast": "cast"}
const VOLUMES := {&"hit": -16.0, &"critical": -12.0, &"block": -13.0, &"cast": -16.0}
const MAX_VOICES := 6
var voices: Array[AudioStreamPlayer] = []
var clips: Dictionary = {}
var last_played: Dictionary = {}
var probe_cues: Dictionary = {}
var probe_enabled := false

static func icon_key(kind: StringName) -> StringName:
	return &"toxin" if kind == &"poison" else kind

static func load_icons() -> Dictionary:
	var icons := {}
	for id: StringName in ICONS:
		var path := "res://assets/combat/icons/%s.svg" % ICONS[id]
		if ResourceLoader.exists(path):
			icons[id] = load(path)
	return icons

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for cue: StringName in SOUNDS:
		var path := "res://assets/combat/audio/%s.ogg" % SOUNDS[cue]
		if ResourceLoader.exists(path):
			clips[cue] = load(path)
	for id in ["corrosion_spear","earth_rend","ember_field","blade_storm","frost_nova"]:
		var path := "res://assets/gems/audio/%s.wav" % id
		if ResourceLoader.exists(path):
			clips[StringName(id)] = load(path)
	for i in MAX_VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)

func play(cue: StringName) -> void:
	if not clips.has(cue):
		return
	var now := Time.get_ticks_msec()
	if now - int(last_played.get(cue, -1000)) < 65:
		return
	for voice in voices:
		if voice.playing:
			continue
		voice.stream = clips[cue]
		voice.volume_db = VOLUMES.get(cue,-15.0)
		voice.play()
		last_played[cue] = now
		if probe_enabled:
			probe_cues[cue] = probe_cues.get(cue, 0) + 1
		return
