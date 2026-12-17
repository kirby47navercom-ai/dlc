extends "res://tests/automation.gd"
## Validate the same tap in the notebook and at the hoist, including muted play.
var panel
var feel
var sheet


func spectrum() -> void:
    var prior:=1.0
    var previous:=10000.0
    for i in 3:
        var clip: AudioStreamWAV=feel._bank[i]
        check(clip.mix_rate==24000 and clip.format==AudioStreamWAV.FORMAT_16_BITS and not clip.stereo,"PCM")
        check(clip.get_length()<prior and clip.get_length()>.12,"amplitude tails")
        prior=clip.get_length()
        var raw:=clip.data
        var peak:=0
        var power:=0.0
        var last:=0
        var positive:=0
        for j in raw.size()/2:
            var v:=raw.decode_s16(j*2)
            peak=maxi(peak,absi(v))
            power+=v*float(v)
            if j<2400 and v>0 and last<=0:
                positive+=1
            last=v
        var rms:=sqrt(power*2/raw.size())/32767.0
        check(positive<previous and positive>9,"distinct pitch "+str(positive))
        previous=positive
        check(peak<30000 and rms>.028 and rms<.24 and absi(last)<60,"bounded tail "+str(rms))
        print("impact ",i," crossings ",positive," peak ",peak," RMS ",snappedf(rms,.001))
        if not evidence_dir.is_empty():
            check(clip.save_to_wav(evidence_dir.path_join("impact_"+str(i)+".wav"))==OK,"audio")


func measure() -> void:
    city._mode(city.Mode.MACHINE)
    panel.open_device("scale")
    await tap(KEY_D)
    await tap()
    await frames(16)


func trials() -> void:
    await measure()
    check(not panel._ring and not panel._density and feel.voice==&"","tools alone remain quiet")
    await tap(KEY_ESCAPE)
    city.state.research.prove("lead")
    city.state.research.prove("replace")
    await measure()
    check(feel.voice==&"shell" and panel._row.name==&"load","empty case")
    await snap("scale_empty")
    var inclination: float=panel.get_node("Console/Scale/Balance").progress
    await tap(KEY_D)
    check(feel.voice==&"timber","wood")
    await tap(KEY_D)
    await frames(18)
    check(feel.voice==&"ingot","ingot")
    check(panel.get_node("Console/Scale/Balance").progress>inclination+.2,"live weight")
    check("짧은" in panel.get_node("Console/Scale/Log").text,"silent comparison")
    await snap("scale_full")
    await check_scale_labels()
    await tap(KEY_ESCAPE)
    city.music.stop_all()
    check(not feel.playing,"stop all")


func check_scale_labels() -> void:
    # Density is optional. Cycle all three readings, including the wide frame
    # that is never selected on the shortest route through the case.
    var previous := TranslationServer.get_locale()
    var english := preload("res://interface/language/lexicon.gd").new()
    english.configure(true)
    TranslationServer.add_translation(english)
    TranslationServer.set_locale("en")
    var seen := {}
    for action in [KEY_A, KEY_A, KEY_D, KEY_D]:
        await tap(action)
        # The side fasteners sit inside the painted mass plates.
        var mass: Label = panel.get_node("Console/Scale/Weight%d/Mass" % panel._cursor)
        var title := tr(mass.text)
        var point := mass.get_theme_font_size("font_size")
        var span := mass.get_theme_font("font").get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,point).x
        check(span <= mass.size.x - 28 and point >= 20, "Clear the brass fasteners on " + title)
        var log_line: String = panel.get_node("Console/Scale/Log").text
        check(title == tr(log_line).get_slice("·",0).strip_edges(), "Match the sound note for " + title)
        for side in 2:
            var pan: Panel = panel.get_node("Console/Scale/Pan%d" % side)
            var label: Label = pan.get_node("Value")
            var copy := tr(label.text)
            if side == 1:
                seen[copy] = true
            var width := label.get_theme_font("font").get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,
                    -1,label.get_theme_font_size("font_size")).x
            check(copy != label.text and width <= pan.size.x - 8 and label.size.x <= pan.size.x,
                    "Scale plate " + copy)
    check(seen.size() == 3, "All three density readings")
    TranslationServer.set_locale(previous)
    TranslationServer.remove_translation(english)


func notebook() -> void:
    var s=city.state
    for id in ["strap","draft","cups","key"]:
        s.research.prove(id)
    await tap(KEY_N)
    for pair in [["paper","order"],["double","balance"],["reverse","clock"],["punch","overlay"]]:
        sheet.page=sheet.FILES.page(pair[0])
        sheet.model=sheet.Lab.new()
        sheet.model.configure(sheet.page,sheet.page.instruments.find(pair[1]))
        sheet._unfold(sheet.View.LAB)
        sheet.spread.experiment(sheet.model,0)
        await frames(32)
        await tap(KEY_D)
        if pair[1]=="balance":
            var diff: int=sheet.model.reading(0)-sheet.model.reading(0,true)
            check(feel.voice==(&"shell" if diff<0 else &"ingot" if diff>0 else &"timber"),"strike moves")
        await frames(12)
        await snap("scale_"+pair[1])
    sheet.model=null
    sheet._return_field()


func play() -> void:
    file="user://metal_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
    await station()
    city.state.unlock_old(["UI_GUIDE","GFX_01","GFX_02","GFX_03","GFX_04","SYS_THERM"])
    city.apply_growth()
    city.growth.refresh()
    panel=city.get_node("Machines")
    feel=city.music.get_node("Resonance")
    sheet=city.growth.dossier
    spectrum()
    await trials()
    await notebook()
    await unload()
    await drain_audio()
    print("Material · three impacts, live scales and four restored readings · %d failures" % failures)
    quit(int(failures>0))
