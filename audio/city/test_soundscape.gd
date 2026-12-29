extends SceneTree

const SCENE := preload("res://audio/city/Soundscape.tscn")
var errors := 0


func _initialize() -> void:
    run.call_deferred()


func check(condition: bool, message: String) -> void:
    if not condition:
        errors += 1
        printerr(message)


func run() -> void:
    var city := SCENE.instantiate()
    root.add_child(city)
    city.transition_seconds = 0.08
    var music: Node = city.get_node("Score")
    var life: Node = city.get_node("Life")
    var cues: Node = city.get_node("Cues")
    check(city.districts.size() == 8 and cues.get_child_count() == 9 and cues.has_node("fit"), "Unexpected track count")
    for track: AudioStreamPlayer in music.get_children() + life.get_children():
        check(track.stream.loop and track.stream.get_length() > 15, "Loop settings for " + str(track.name))
    for effect: AudioStreamPlayer in cues.get_children():
        var clip := effect.stream
        check(clip.loop_mode == AudioStreamWAV.LOOP_DISABLED if clip is AudioStreamWAV else not clip.loop,
                "One-shot should not loop " + str(effect.name))
        city.cue(effect.name)
        check(effect.playing, "Cannot play effect " + str(effect.name))
        effect.stop()
    city.visit(6)
    await create_timer(0.15).timeout
    var tower: AudioStreamPlayer = music.get_node("Sunloom")
    var street: AudioStreamPlayer = life.get_node("Sunloom")
    var start := tower.get_playback_position()
    city.silence_tower(true)
    check(tower.bus == &"DistantMusic" and street.bus == &"MuffledLife", "Tower filter routing")
    for player in [tower, street]:
        var bus := AudioServer.get_bus_index(player.bus)
        var output := &"Music" if player == tower else &"Effects"
        check(bus > 0 and AudioServer.get_bus_send(bus) == output and
                AudioServer.get_bus_effect_count(bus) == 1 and
                AudioServer.get_bus_effect(bus, 0) is AudioEffectLowPassFilter and
                AudioServer.is_bus_effect_enabled(bus, 0), "Live low-pass to original mix")
    await create_timer(0.13).timeout
    city.silence_tower(false)
    check(tower.get_playback_position() > start and tower.bus == &"Music" and street.bus == &"Effects",
            "Reflection restores the original tracks mid-bar")
    city.visit(1, false)
    await create_timer(0.17).timeout
    var station_life: AudioStreamPlayer = life.get_node("Terminal")
    var station_music: AudioStreamPlayer = music.get_node("Terminal")
    var original_gain := station_life.volume_linear
    check(station_life.playing and not station_music.playing, "Ambient-only entry")
    city.visit(1, true)
    await create_timer(0.17).timeout
    check(station_music.playing and station_life.volume_linear < original_gain, "Full score entry")
    city.visit(0)
    var departing_score: Tween = city._fades[station_music]
    var departing_life: Tween = city._fades[station_life]
    city.visit(2)
    check(city._fades.get(station_music) == departing_score and city._fades.get(station_life) == departing_life,
            "Another departure must not extend an earlier district's fade")
    city.visit(1, false)
    check(city._fades.get(station_life) != departing_life and station_life.playing,
            "A return during the fade restores the selected layer")
    for i in city.districts.size():
        city.visit(i)
        var selected: AudioStreamPlayer = music.get_node(city.districts[i])
        check(selected.playing, "Missing track for %d" % i)
        await process_frame
    await create_timer(0.18).timeout
    for track: AudioStreamPlayer in music.get_children() + life.get_children():
        check(track.playing == (track.name == &"Sunrise"), "Abandoned fade for " + str(track.name))
    city.visit(0, true, true)
    city.visit(1, false, true)
    paused = true
    await physics_frame
    await physics_frame
    check(city._index == 7 and not station_life.playing, "Paused arrivals leave the active mix in place")
    paused = false
    await physics_frame
    await physics_frame
    check(city._index == 1 and station_life.playing and not station_music.playing, "Latest arrival on first live tick")
    city.visit(0, true, true)
    city.visit(1, true)
    await physics_frame
    await physics_frame
    check(city._index == 1 and station_music.playing, "Immediate music supersedes a queued arrival")
    city.visit(2, true, true)
    city.listen(true)
    check(city._index == 2 and not city.is_physics_processing(), "Listening applies to the destination")
    city.visit(5, true, true)
    city.read_names(true)
    await create_timer(0.17).timeout
    var archive: AudioStreamPlayer = music.get_node("Archive")
    var water: AudioStreamPlayer = life.get_node("Archive")
    var volume: float = city._base[water] * db_to_linear(city.life_under_score_db)
    var lowered := db_to_linear(city.archive_under_db)
    check(is_equal_approx(archive.volume_linear, city._base[archive] * lowered) and
            is_equal_approx(water.volume_linear, volume * lowered), "Toby can read over both loops")
    var beat := archive.get_playback_position()
    city.read_names(false)
    await create_timer(0.17).timeout
    check(archive.get_playback_position() >= beat and is_equal_approx(archive.volume_linear, city._base[archive])
            and is_equal_approx(water.volume_linear, volume), "Return to the same music without starting it over")
    city.visit(5, false)
    city.read_names(true)
    await create_timer(0.17).timeout
    check(not archive.playing and is_equal_approx(water.volume_linear,city._base[water] * lowered),
            "a quiet scene cannot unlock a track")
    city.visit(1, false, true)
    city.cue(&"travel")
    city.stop_all()
    await create_timer(0.2).timeout
    for track: AudioStreamPlayer in music.get_children() + life.get_children() + cues.get_children():
        check(not track.playing, "Sound remained after stop_all")
    city.visit(1, true)
    await create_timer(0.17).timeout
    check(station_music.playing and station_life.playing, "Restart after stop_all")
    # 두 바퀴가 돌면 곡만 쉬고, 단서와 심문이 곡을 되돌린다.
    var twice: float = 2.0 * station_music.stream.get_length()
    city.hold(true)
    city._process(twice + 1.0)
    check(not city._resting, "a hearing keeps its music")
    city.hold(false)
    city._process(0.0)
    await create_timer(0.17).timeout
    check(city._resting and not station_music.playing and station_life.playing, "only the street is left")
    city.wake()
    await create_timer(0.17).timeout
    check(station_music.playing and not city._resting, "a clue brings the score back")
    city._process(twice)
    city._process(city.rest_seconds)
    await create_timer(0.17).timeout
    check(station_music.playing and not city._resting, "the rest ends by itself")
    city.stop_all()
    city.queue_free()
    await create_timer(0.2).timeout
    if not errors:
        print("PASS 16 loops, 9 cues, score unlock, rapid district changes, stop and restart")
    quit(errors)
