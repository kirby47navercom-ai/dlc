@tool
extends Node2D
## 기송관에 실린 초고가 빠져나가야 활자 틀이 내려온다. 윤전기 씬에서는 선을 먼저 끊는다.
@export_enum("기송관","외부 배선") var kind := 0:
    set(value):
        kind = value
        if is_node_ready(): _update()
@export_range(0.4,2.4,0.01,"suffix:s") var flight := 1.16
@export_range(0.05,1.0,0.01,"suffix:s") var delay := 0.31
@export_range(0.0,2.0,0.01) var preview := 0.0:
    set(value):
        preview = value
        if is_node_ready() and Engine.is_editor_hint():
            phase = value
            _update()
var phase := 0.0
var step := 0
var elapsed := 0.0


func _ready() -> void:
    if Engine.is_editor_hint():
        phase = preview
        _update()
    else:
        hide()
    set_process(false)


func operate(active:bool, stops:int, fast:bool) -> void:
    visible = active
    step = stops
    if fast or not active: phase = float(step)
    if active: _update()
    set_process(active)


func _process(delta:float) -> void:
    elapsed += delta
    var duration := flight if phase<1.0 else delay
    phase = move_toward(phase,float(step),delta/duration)
    _update()


func _update() -> void:
    var left:Vector2 = $Intake.position
    var right:Vector2 = $Plate.position
    var transit := smoothstep(0.0,0.91,phase)
    var feed := smoothstep(0.74,1.16,phase)
    var press := smoothstep(1.07,1.77,phase)
    var off := smoothstep(0.03,0.47,phase)
    $Intake/Drum.visible = kind==1
    $Intake/Joint.visible = kind==0
    $Intake/Drum.rotation = -off*1.33
    $Pipe.visible = kind==0 and transit<1.0
    $Pipe.position = left.lerp(right,transit)
    $Pipe.modulate.a = 1.0-smoothstep(0.88,1.0,transit)
    $Plate/Press.visible = kind==1
    $Plate/Joint.visible = kind==0
    $Plate/Old.visible = kind==1 and phase>0.0
    $Plate/Old.position.x = lerpf(0.,-223.,off)
    $Plate/Old.position.y = 104.0+off*36.0
    $Plate/Old.modulate.a = off*0.94
    $Plate/Slip.visible = phase>0.0 or kind==1
    $Plate/Slip.modulate.a = feed if kind==0 else 1.0
    $Plate/Slip.position.y = 104.0+62.0*(press if kind==1 else feed)
    $Plate/Slip/Print.modulate.a = press if kind==0 else 1.0-off
    $Plate/Slip/Print.scale = Vector2.ONE * (1.0+0.27*(1.0-press)) if kind==0 else Vector2.ONE
    $Plate/Press.position.y = -11.0+7.0*sin(press*PI)
    $Plate/Trace.position.y = $Plate/Slip.position.y-44.0+press*83
    $Plate/Trace.modulate.a = sin(PI*press)*0.88
    queue_redraw()


func _draw() -> void:
    if not is_node_ready():return
    var left:Vector2=$Intake.position
    var right:Vector2=$Plate.position
    var guide:Vector2 = $Plate/Slip.position-Vector2(0,61)
    if $Plate/Old.visible:
        var print_hook:Vector2 = $Plate/Old.position-Vector2(0,61)
        _bracket(right-Vector2(43,-9),right+print_hook)
    if $Plate/Slip.visible:
        _bracket(right+Vector2(0,7),right+guide)
    for hook in [left,right]:
        _bracket(hook,hook-Vector2(0,357))
    if kind==0:
        draw_line(left,right,Color("291d1d"),43,true)
        draw_line(left,right,Color("a5633d"),38,true)
        draw_line(left,right,Color("213847"),27,true)
        for side in [-1,1]:
            var off:=Vector2(0,16*side)
            draw_line(left+off,right+off,Color("ecc27f"),3,true)
            draw_line(left+off*.59,right+off*.59,Color("8bc7c392"),1.6,true)
        for i in range(1,6):
            var center:=left.lerp(right,i/6.0)
            draw_line(center-Vector2(0,25),center+Vector2(0,25),Color("472917"),18,true)
            draw_line(center-Vector2(0,23),center+Vector2(0,23),Color("e9ac66"),11,true)
            draw_line(center-Vector2(2,23),center+Vector2(-2,23),Color("ffda93"),3,true)
        if phase>0 and phase<0.96:
            for i in 18:
                var pos:Vector2 = $Pipe.position-Vector2(15+i*8,7.5*sin(i*9.0+elapsed*11.0))
                draw_circle(pos,1.4+(i%3)*0.63,Color("ffefc5",.78-i*.041),true,-1,true)
    else:
        var off:=smoothstep(0.03,0.47,phase)
        for strand in 3:
            var rope:=PackedVector2Array()
            for index in 53:
                var f:=index/52.0
                var bend:float=42.0+strand*24.0
                var y:float=(strand-1)*28.0+sin(PI*f)*bend
                if strand==1:
                    y+=sin(f*37.0+elapsed*15.0)*4.5*(1.-off)
                    y+=off*113.0*(1.0-f)*(1.0-f)
                var start:=left+Vector2(31*off,0) if strand==1 else left
                rope.append(start.lerp(right,f)+Vector2(0,y))
            draw_polyline(rope,Color("301f23"),11,true)
            var copper:=Color("fe7451") if strand==1 else Color("b88a52")
            if strand==1: copper=copper.lerp(Color("827956"),off)
            draw_polyline(rope,copper,5,true)
            draw_polyline(rope,Color("ffdb99"),1.3,true)
            if strand==1:
                draw_circle(rope[0],9,Color("6a381d"),true,-1,true)
                draw_circle(rope[0],6,Color("ffbf71"),true,-1,true)

func _bracket(a:Vector2,b:Vector2) -> void:
    draw_line(a,b,Color("331d17"),14,true)
    draw_line(a,b,Color("ae6531"),10,true)
    draw_line(a+Vector2(2,0),b+Vector2(2,0),Color("fde49f"),3,true)
    var joint:=a.lerp(b,0.87)
    draw_circle(joint,9,Color("40251d"),true,-1,true)
    draw_circle(joint,7,Color("cf8e4a"),true,-1,true)
    draw_circle(joint-Vector2(2,2),3,Color("ffe5a2"),true,-1,true)
