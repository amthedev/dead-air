extends GutTest
## Voices on the air play on their own bus (VoiceRadio: the set's band, drive and compressor), under
## the voices' volume, not under the radio's static (19/10: Allan's Radio slider at 0 silenced every
## voice in the game).


func test_on_air_voices_follow_the_voice_volume_not_the_static() -> void:
	var vr := AudioServer.get_bus_index("VoiceRadio")
	assert_gt(vr, 0, "the bus exists")
	assert_eq(AudioServer.get_bus_send(vr), &"Voice", "under the voices' volume")
	assert_eq(AudioServer.get_bus_effect_count(vr), 3, "the set's band, drive and compressor")


func test_the_radio_console_plays_its_lines_there() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/station/radio_console.gd")
	assert_true(src.contains('_recorded.bus = "VoiceRadio"'))
