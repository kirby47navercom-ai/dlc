extends AudioStreamPlayer
## 조작으로 울린 상자의 재료와 내용물이 감쇠 시간과 배음을 바꾼다.
const Synth:=preload("res://audio/city/strike/audio_synth.gd")
const RATE:=24000
const SOUNDS: Array[StringName]=[&"shell",&"timber",&"ingot"]
@export_group("금속 껍데기 · 나무틀 · 무거운 금속")
@export var root_hz:=Vector3(427.0,248.0,144.0)
@export var duration:=Vector3(.65,.285,.225)
@export_range(.0,.2,.01) var touch:=.13
@export_range(.0,.18,.01) var contrast:=.11
static var _samples: Dictionary
var _bank: Array[AudioStreamWAV]
var voice: StringName


func _ready() -> void:
    for i in 3:
        var pitch:=clampf(root_hz[i],80.,800.)
        var length:=clampf(duration[i],.1,1.0)
        var signature:=Vector4(pitch,length,touch,i)
        if not _samples.has(signature):
            _samples[signature]=_strike(i,pitch,length)
        _bank.append(_samples[signature])


func _strike(index: int, hz: float, seconds: float) -> AudioStreamWAV:
    var n:=roundi(RATE*seconds)
    var pcm:=PackedByteArray()
    pcm.resize(n*2)
    var rng:=RandomNumberGenerator.new()
    rng.seed=8137+index
    var damping: float=[8.3,18.5,23.2][index]
    var color: Vector3=[Vector3(1.52,2.68,4.197),Vector3(1.955,3.3,4.0),Vector3(2.08,3.14,5.163)][index]
    var knock:=0.0
    for i in n:
        var t:=float(i)/RATE
        var env:=Synth.sfx_envelope(t,seconds,.004,.26)
        var phase:=hz*t+.13*(1.-exp(-105.*t))
        var ring:=.38*Synth.sine(phase)*exp(-damping*t)
        ring+=.24*Synth.sine(phase*color.x+.05)*exp(-damping*1.2*t)
        ring+=.13*Synth.sine(phase*color.y+.13)*exp(-damping*1.8*t)
        ring+=.085*Synth.sine(phase*color.z)*exp(-damping*2.7*t)
        knock=knock*.34+Synth.noise(rng)*.66
        var grit:=touch*knock*exp(-93.*t)
        # 철판의 뒤쪽에서만 한 번 더 짧게 튕겨 나온다.
        if index==0 and t>.037:
            var bounce:=t-.037
            ring+=.116*Synth.sine(hz*1.531*bounce)*exp(-13.*bounce)*minf(1.,bounce*360.)
        var sample:=clampf((ring+grit)*env,-.95,.95)
        pcm.encode_s16(i*2,roundi(sample*32767.))
    var sound:=AudioStreamWAV.new()
    sound.format=AudioStreamWAV.FORMAT_16_BITS
    sound.mix_rate=RATE
    sound.loop_mode=AudioStreamWAV.LOOP_DISABLED
    sound.data=pcm
    return sound


func strike(material: StringName, force := .5) -> void:
    var i:=SOUNDS.find(material)
    if i<0:
        return
    voice=material
    var target:=_bank[i]
    if stream!=target:
        stream=target
    pitch_scale=1.0+contrast*(clampf(force,0.,1.)-.5)
    play()
