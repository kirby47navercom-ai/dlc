extends AudioStreamPlayer
## 22.05 kHz 짧은 실측음. 소리 높이와 감쇠, 두 발의 순서를 도표와 같은 값으로 움직인다.
@export_range(.03,.35,.01) var impact:=.16
@export_range(.05,.6,.01) var beat:=.22
const RATE:=22050
const CUES:={
    "escapement":[[.04,722.,.053,.71],[.24,930.,.047,.73],[.44,722.,.053,.71],[.64,930.,.047,.73],[.84,722.,.053,.71]],
    "stop":[[.0,205.,.12,.72]],
    "claws":[[.24,1407.,.066,.76],[.32,1157.,.059,.67],[.52,807.,.095,.52]],
    "steps":[[0.0,173.,.22,.84],[.18,296.,.16,.75],[.37,173.,.22,.76],[.37,296.,.16,.6]],
    "spool":[[0.,339.,.08,.6],[.084,474.,.06,.4],[.24,212.,.2,.7],[.34,212.,.17,.66],[.58,975.,.66,.48]],
    "roll":[[0.,187.,.16,.7],[.11,187.,.2,.68],[.39,184.,.25,.68]],
    "bell":[[0.,925.,.94,.7],[.31,422.,.15,.36],[.68,415.,.14,.45]],
    "glass":[[0.,1396.,.28,.47],[.035,1176.,.33,.44]],
    "water":[[0.,484.,.18,.5],[.1,610.,.13,.47],[.17,543.,.18,.39],[.24,733.,.22,.48]],
    "blink":[[0.,980.,.05,.62],[.11,1318.,.085,.52]],
    "wire":[[0.,392.,.09,.48],[.065,490.,.09,.49],[.13,588.,.17,.57]],
    "phase":[[0.,392.,.36,.46],[.085,494.,.33,.41],[.17,587.,.37,.4],[.26,784.,.55,.38]],
    "press":[[0.,95.,.16,.75],[.14,156.,.13,.55],[.175,300.,.1,.37],[.27,119.,.34,.73]],
    "pressure":[[0.,329.,.24,.43],[.22,110.,.18,.6],[.24,515.,.09,.36]],
    "wake":[[0.,153.,.33,.77],[.22,89.,.42,.91]],
    "mute":[[0.,253.,.17,.38],[.49,253.,.16,.38]],
    "rain":[[0.,659.,.7,.3],[.15,587.,.88,.28],[.39,392.,1.12,.41]]}
var cache:={}


func prepare_sample(id:String) -> bool:
    if id != "wet_boots" and not id in CUES and not id.begins_with("weight"):return false
    if not cache.has(id):
        cache[id]=synthesize(id)
    return true


func play_sample(id:String) -> bool:
    if not prepare_sample(id): return false
    stream=cache[id]
    play()
    return true


## 10:21과 10:27의 바퀴 소리를 그대로 포갤 수 있게 한다.
## 두 번째 녹음에만 구두 굽과 밑창에서 물이 튀는 두 걸음이 먼저 들린다.
func _platform_recording() -> PackedFloat32Array:
    var raw := PackedFloat32Array()
    raw.resize(int(1.60 * RATE))
    var rng := RandomNumberGenerator.new()
    rng.seed = 1027
    var rumble := 0.0
    for i in int(0.38 * RATE):
        var t := float(i) / RATE
        var grit := rng.randf_range(-1.0, 1.0)
        rumble = lerpf(rumble, grit, 0.12)
        var rail := (rumble * 0.33 + grit * 0.012) * sin(PI * t / 0.38)
        var hit := t - (0.026 if t < 0.163 else 0.163)
        if hit >= 0.0:
            var steel := sin(1081.0 * hit) + 0.43 * sin(2855.0 * hit) + 0.21 * sin(6527.0 * hit)
            rail += (0.20 * steel + 0.15 * grit) * exp(-31.0 * hit)
        raw[i] = rail
        raw[i + int(1.20 * RATE)] = rail
    for step in [0.49, 0.85]:
        var start := int(step * RATE)
        var heel := 132.0 if step < 0.8 else 110.0
        var filtered := 0.0
        for i in int(0.29 * RATE):
            var t := float(i) / RATE
            var grit := rng.randf_range(-1.0, 1.0)
            filtered = lerpf(filtered, grit, 0.28)
            var sole := sin(TAU * t * (heel - 330.0 * t)) * 0.39 + filtered * 0.62
            var spray := smoothstep(0.012, 0.045, t) * exp(-15.0 * t)
            raw[start+i] += sole * exp(-30.0 * t) + (grit + filtered) * spray * 0.18
        for drop in 53:
            var at := start + int(rng.randf_range(0.023, 0.195) * RATE)
            var pitch := rng.randf_range(470.0, 2350.0)
            var gain := rng.randf_range(0.04, 0.115)
            for i in int(0.035 * RATE):
                var t := float(i) / RATE
                raw[at+i] += gain * sin(TAU * pitch * t * (1.0 + 6.0 * t)) * exp(-109.0 * t)
    return raw


func synthesize(id:String) -> AudioStreamWAV:
    if id == "wet_boots":return _wave(_platform_recording())
    var voices:Array=CUES.get(id,[])
    if id.begins_with("weight"):
        var kg:=clampi(int(id.trim_prefix("weight")),0,14)
        var pitch:=1420.0/(3.1+.34*kg)
        var tail:=.24+.039*kg
        voices=[[0.,pitch,tail,.82],[beat,pitch,tail,.66]]
    var count:=0
    for voice in voices:count=maxi(count,ceili((voice[0]+voice[2])*RATE))
    var raw:=PackedFloat32Array()
    raw.resize(count+8)
    var rng:=RandomNumberGenerator.new()
    rng.seed=109
    for voice in voices:
        var first:=int(voice[0]*RATE)
        var hz:float=voice[1]*TAU
        var ttl:float=voice[2]
        var power:float=voice[3]
        var z:=0.0
        for i in int(ttl*RATE):
            var t:=float(i)/RATE
            var pos:=t/ttl
            var env:=minf(1.0,t*410.0)*exp(-4.4*pos)*minf(1.0,(1.0-pos)*21.0)
            var phi:=hz*t
            if id=="water":phi*=.72+.45*pos
            var bell:=sin(phi)+.31*sin(2.514*phi+.3)+.14*sin(4.1*phi)
            z=lerpf(z,rng.randf_range(-1.0,1.0),.63)
            var noise:=exp(-35.0*t)*z*1.3
            if id in ["pressure","water","wake","steps","press","claws","stop","escapement"]:
                noise+=z*.8
                bell*=.64
            raw[first+i]+=env*(impact*noise+bell*.32)*power
    return _wave(raw)


func _wave(raw:PackedFloat32Array) -> AudioStreamWAV:
    var pcm:=PackedByteArray()
    pcm.resize(raw.size()*2)
    for i in raw.size():
        pcm.encode_s16(i*2,roundi(clampf(raw[i],-.88,.88)*32767.0))
    var wave:=AudioStreamWAV.new()
    wave.mix_rate=RATE
    wave.stereo=false
    wave.format=AudioStreamWAV.FORMAT_16_BITS
    wave.data=pcm
    return wave
