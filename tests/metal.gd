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


func trials() -> void:
    city.state.research.prove("lead")
    city.state.research.prove("replace")
    city._mode(city.Mode.MACHINE)
    panel.open_device("scale")
    await frames(20)
    check(panel._ring and panel._row.name==&"scale","seal removed before the demonstration")
    var beam = panel.get_node("Console/Scale/Balance")
    check(beam.progress < .5,"reference alone")
    await tap()
    await frames(40)
    check(panel._row.name==&"scale" and is_equal_approx(beam.progress,.1),"the empty case moves only the needle")
    await tap(KEY_D)
    await tap()
    await frames(24)
    check(feel.voice==&"ingot" and panel._row.name==&"load","lead strikes the pan")
    check(is_equal_approx(beam.progress,.5),"equal weights")
    await snap("scale_empty")
    await tap()
    await frames(40)
    check(not panel._covered and is_equal_approx(beam.progress,.5),"weighing again tells nothing new")
    await tap(KEY_A)
    await tap()
    await frames(24)
    var outline:Line2D=panel.get_node("Console/Scale/Evidence/Outline")
    var sample:TextureRect=panel.get_node("Console/Scale/Evidence/Sample")
    check(outline.is_visible_in_tree() and sample.is_visible_in_tree(),"casing and lead are visible together")
    check(outline.points[1].x-outline.points[0].x>sample.size.x and is_equal_approx(beam.progress,.5),"same weight, different size")
    check(feel.voice==&"shell","hollow case sound")
    await snap("scale_full")
    await tap(KEY_ESCAPE)
    city.music.stop_all()
    check(not feel.playing,"stop all")


func notebook() -> void:
    var s=city.state
    for id in ["strap","draft","cups","key"]:
        s.research.prove(id)
    await tap(KEY_N)
    for pair in [["paper","order"],["double","balance"],["double","clock"],["wall","overlay"]]:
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
    panel=city.machines
    feel=city.music.get_node("Resonance")
    sheet=city.growth.dossier
    spectrum()
    await trials()
    await notebook()
    await unload()
    await drain_audio()
    print("Material · three impacts, live scales and four restored readings · %d failures" % failures)
    quit(int(failures>0))
