@tool
extends Node2D
## Impressions are the locations Nora actually inspected in this street.
## This ruler never reads solutions, flags or the location of a future lead.
@export_range(1,8,.25,"suffix:s") var lifetime := 4.0
@export_range(.12,.85,.01,"suffix:s") var unroll := .43
@export_range(6,32,1,"suffix:px") var pin_size := 16.0
@export var ink := Color("9c3527")
@export var margin := Color("ffefbe")
@export var seal := Color("d45031")
@export var offset := Vector2(55,-73)
var sites: Array[String] = []
var _left := 0.0
var _quiet := false
@onready var field := get_parent()


func _ready() -> void:
    if Engine.is_editor_hint():
        set_process(get_tree().edited_scene_root==self)
    else:
        reset()


func reset() -> void:
    sites.clear()
    _left = 0
    hide()
    set_process(false)


func take(id: String, at: Vector2) -> void:
    if field.zone<0 or not field.state.field_skill("OC_YIELD"):
        return
    if not sites.is_empty() and sites.back()!=id:
        $Earlier.position=$Recent.position
    sites.erase(id)
    sites.append(id)
    if sites.size()>2:
        sites.pop_front()
    $Recent.position=to_local(at)+offset
    reprint()


func reprint() -> void:
    if sites.is_empty():
        return
    var prefs = field.game.hud.preferences
    _quiet=prefs!=null and (prefs.values.motion or prefs.values.soft_light)
    _left=lifetime
    set_process(true)
    queue_redraw()


func _process(delta: float) -> void:
    if Engine.is_editor_hint():
        queue_redraw()
        return
    var game = field.game
    if not field.active or field.zone<0:
        reset()
        return
    visible=game.mode==game.Mode.FIELD and not field.panel_open()
    if not visible:
        return
    if game.film_paused:
        if _left>lifetime-unroll:
            _left=lifetime-unroll
            queue_redraw()
        return
    _left=maxf(_left-delta,0.0)
    if _left<=0.0:
        hide()
        set_process(false)
        return
    if _left>lifetime-unroll-.1 or _left<.48:
        queue_redraw()


func _pin(at: Vector2, newer: bool, alpha: float) -> void:
    var r := pin_size if newer else pin_size*.81
    draw_circle(at+Vector2(1,2),r+2,Color("452115",alpha*.8),true,-1,true)
    draw_circle(at,r+1,Color(margin,alpha),true,-1,true)
    draw_circle(at,r-2,Color(seal if newer else ink,alpha),true,-1,true)
    draw_arc(at,r*.62,-1.0,4.35,27,Color(margin,alpha*.72),1.5,true)
    draw_circle(at,r*.26,Color(margin,alpha),true,-1,true)


func _leader(at: Vector2, alpha: float) -> void:
    var end := at-offset
    draw_line(at,end,Color(margin,alpha*.92),4,true)
    draw_line(at,end,Color(ink,alpha*.91),2,true)
    draw_circle(end,5.5,Color(margin,alpha),true,-1,true)
    draw_circle(end,3.7,Color(ink,alpha),true,-1,true)


func _draw() -> void:
    var editing := Engine.is_editor_hint()
    if editing and get_tree().edited_scene_root!=self:
        return
    if not is_node_ready() or (not editing and sites.is_empty()):
        return
    var progress := 1.0 if editing or _quiet else smoothstep(0,unroll,lifetime-_left)
    var alpha := 1.0 if editing or _quiet else smoothstep(0,.45,_left)
    var recent: Vector2 = $Recent.position
    var earlier: Vector2 = $Earlier.position
    if (editing or sites.size()>1) and recent.distance_to(earlier)>pin_size*2.2:
        var end := recent.lerp(earlier,progress)
        _leader(earlier,alpha*smoothstep(.85,1,progress))
        var ray := recent.direction_to(earlier)
        var up := ray.orthogonal()
        draw_line(recent,end,Color(margin,alpha*.92),7,true)
        draw_line(recent,end,Color(ink,alpha),3.5,true)
        # One tick per metre, long every five. The press shares the
        # workshop's forty-pixel metre regardless of window size or zoom.
        for i in range(1,ceili((recent.distance_to(end)-pin_size)/40.0)):
            var p := recent+ray*i*40.0
            var length := 9.0 if i%5==0 else 4.5
            draw_line(p-up*length,p+up*length,Color(margin,alpha),5,true)
            draw_line(p-up*length,p+up*length,Color(ink,alpha),2.5,true)
        _pin(end,false,alpha)
    _leader(recent,alpha)
    _pin(recent,true,alpha)
