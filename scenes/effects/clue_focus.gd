extends ColorRect
## One local impression on return from the first review. Rectangles are
## relative to authored field landmarks, never to a particular resolution.
@export var alley: Dictionary[String,NodePath]
@export var station: Dictionary[String,NodePath]
@export var focus_areas: Dictionary[String,Rect2]
@export_range(.1,.5,.01,"suffix:s") var appear := .19
@export_range(.4,2.0,.05,"suffix:s") var linger := .85
@export_range(.1,.6,.01,"suffix:s") var dissolve := .33
@export var detective_box:=Rect2(-114,-220,226,252)
@export var owl_box:=Rect2(-71,-70,142,135)
@export var guest_box:=Rect2(-143,-245,300,290)

var _game
var _subject: Node2D
var _area: Rect2
var _owl: Node2D
var _resident: Node2D
var _age := 0.0
var _city := false
var _ink: ShaderMaterial
var _place: ColorRect
var _vista: Sprite2D
var _deck: Sprite2D


func _ready() -> void:
    process_priority=110
    _ink=material
    stop()


func stop() -> void:
    hide()
    set_process(false)
    if is_instance_valid(_place):
        _place.hide()
        _place.material.set_shader_parameter("vista",null)
        _place.material.set_shader_parameter("quay",null)
    _place=null
    _vista=null
    _deck=null
    _subject=null
    _game=null
    _owl=null
    _resident=null
    _ink.set_shader_parameter("weight",0.0)


func consider(game, zone: int, id: String) -> void:
    stop()
    if not focus_areas.has(id) or zone not in [-1,1]: return
    var state=game.book.growth if zone<0 else game.state
    if state.has("GFX_03") or not state.research.proved(id): return
    var prefs:=get_tree().get_first_node_in_group(&"player_preferences")
    # The quiet version already had its one still print in the notebook.
    if prefs and (prefs.values.motion or prefs.values.soft_light): return
    _city=zone>=0
    var paths:=station if _city else alley
    if not paths.has(id): return
    if _city:
        if game.zone!=zone or not is_instance_valid(game.street): return
        if id in ["time","pause"]:
            _subject=game.roofs.get_node_or_null(paths[id])
        else:
            _subject=game.points.get_node_or_null(paths[id])
        _resident=game.points.get_node_or_null("NPC")
        _owl=game.owl
    else:
        _subject=game.world.get_node_or_null(paths[id])
        _owl=game.world.owl
    if not is_instance_valid(_subject):
        stop()
        return
    _game=game
    _area=focus_areas[id]
    var street: Node=game.street if _city else game.world
    _place=game.get_node("Growth/Prototype/Place")
    _vista=street.get_node("Vista" if _city else "City")
    _deck=street.get_node("Quay").get_child(0)
    if not _locate():
        stop()
        return
    _place.material.set_shader_parameter("vista",_vista.texture)
    _place.material.set_shader_parameter("quay",_deck.texture)
    _place.material.set_shader_parameter("painted",state.has("GFX_01"))
    _place.material.set_shader_parameter("weight",0.0)
    _place.show()
    _ink.set_shader_parameter("painted",state.has("GFX_01"))
    _age=0
    show()
    set_process(true)


func _exclude(node: Node2D, region: Rect2) -> Vector4:
    if not is_instance_valid(node) or not node.is_visible_in_tree(): return Vector4(-5,-5,0,0)
    var world_to_layer:=get_canvas_transform().affine_inverse()
    var point: Vector2=world_to_layer*node.get_global_transform_with_canvas().origin
    var center: Vector2=(point+region.get_center()-position)/size
    var half:=region.size*.5/size
    return Vector4(center.x,center.y,half.x,half.y)


func _crop(landmark: Sprite2D) -> Vector4:
    var extent:=landmark.texture.get_size()
    var start:=landmark.to_local(_place.global_position)/extent
    var span:=_place.size/landmark.global_scale/extent
    return Vector4(start.x,start.y,span.x,span.y)


func _locate() -> bool:
    if not is_instance_valid(_subject) or not _subject.is_inside_tree(): return false
    if not is_instance_valid(_game) or _game.mode!=_game.Mode.FIELD: return false
    if _city and (_game.zone!=1 or _game.survey.active or _game.film_paused): return false
    var here:=get_canvas_transform().affine_inverse()*_subject.get_global_transform_with_canvas().origin
    if not get_viewport_rect().has_point(here+_area.get_center()): return false
    position=here+_area.position
    size=_area.size
    _place.global_position=_subject.global_position+_area.position
    _place.size=_area.size
    _place.material.set_shader_parameter("sky_region",_crop(_vista))
    _place.material.set_shader_parameter("deck_region",_crop(_deck))
    _ink.set_shader_parameter("hero",_exclude(_game.hero,detective_box))
    _ink.set_shader_parameter("owl",_exclude(_owl,owl_box))
    _ink.set_shader_parameter("resident",_exclude(_resident,guest_box))
    return true


func _process(delta: float) -> void:
    _age+=delta
    if _age>appear+linger+dissolve or not _locate():
        stop()
        return
    var amount:=smoothstep(.0,appear,_age)*(1.0-smoothstep(appear+linger,appear+linger+dissolve,_age))
    _ink.set_shader_parameter("weight",amount)
    _place.material.set_shader_parameter("weight",amount)
