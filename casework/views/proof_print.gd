extends TextureRect
## A contact print on the existing evidence card. Its subject is the one
## solved clue. A single frame from an empty street cannot reveal actors,
## another lead, or a location just outside the camera.
@export var negative: PackedScene
@export_file("*.png") var alley: String
@export_file("*.png") var station: String
## Normalized centre of the photograph and the fraction of its height to use.
@export var crops: Dictionary[String,Vector3]
@export var station_clues: PackedStringArray
@export var prints: Dictionary[String,Texture2D]
@export_range(.1,.6,.01,"suffix:s") var develop := .34
@export_range(.6,3.0,.05,"suffix:s") var hold := 1.5
@export_range(.1,.7,.01,"suffix:s") var dry := .35

var _film: SubViewport
var _time := 0.0
var _still := false
var _soft := false
var _emulsion: ShaderMaterial
var _preferences: Node


func _ready() -> void:
    _emulsion=material
    _preferences=get_tree().get_first_node_in_group(&"player_preferences")
    visibility_changed.connect(_visibility)
    set_process(false)
    hide()


func _visibility() -> void:
    if _film and not is_visible_in_tree(): clear()


func clear() -> void:
    set_process(false)
    if _film:
        _film.render_target_update_mode=SubViewport.UPDATE_DISABLED
        texture=null
        _film.queue_free()
        _film=null
    hide()


func _compose(page: Resource) -> void:
    _film=negative.instantiate()
    add_child(_film)
    var view: Sprite2D=_film.get_node("District")
    view.texture=load(station if page.id in station_clues else alley)
    var crop: Vector3=crops[page.id]
    var image:=view.texture.get_size()
    var canvas:=Vector2(_film.size)
    var gain:=maxf(canvas.y/(image.y*crop.z),canvas.x/image.x)
    var extent:=canvas/gain
    var corner:=Vector2(crop.x,crop.y)*image-extent*.5
    view.region_rect=Rect2(corner.clamp(Vector2.ZERO,image-extent),extent)
    view.scale=Vector2.ONE*gain
    var subject: Node2D=_film.get_node("Object")
    _emulsion.set_shader_parameter("subject",subject.position/canvas)
    var is_watch: bool=page.id=="watch"
    subject.get_node("Watch").visible=is_watch
    for part in ["Evidence","Shadow"]:
        var print_layer: TextureRect=subject.get_node(part)
        print_layer.visible=not is_watch
        print_layer.texture=prints.get(page.id,page.art)
    _film.render_target_update_mode=SubViewport.UPDATE_ONCE
    texture=_film.get_texture()


func expose(page: Resource, state, recent: bool, reduced: bool) -> void:
    clear()
    # Only _complete() enters a recent review. Replays, loading a save
    # and following a cross-reference always use the archived card.
    if not recent or not crops.has(page.id) or state.has("GFX_03") or not state.research.proved(page.id): return
    _time=0.0
    _soft=_preferences!=null and _preferences.values.soft_light
    _still=reduced or _soft
    _compose(page)
    _emulsion.set_shader_parameter("still_frame",_still)
    _emulsion.set_shader_parameter("color_back",state.has("GFX_01"))
    _emulsion.set_shader_parameter("grain",float(state.pixels()))
    _emulsion.set_shader_parameter("exposure",1.0 if _still else 0.0)
    _emulsion.set_shader_parameter("fade",1.0 if _still else 0.0)
    show()
    set_process(true)


func settle() -> void:
    _still=true
    _emulsion.set_shader_parameter("still_frame",true)


func _process(delta: float) -> void:
    _time+=minf(delta,.2)
    var last:=hold+(0.0 if _still else develop)
    if _time>=last+dry:
        clear()
        return
    var fade:=1.0-smoothstep(last,last+dry,_time)
    if not _still:
        var opening:=smoothstep(.0,develop,_time)
        _emulsion.set_shader_parameter("exposure",opening*fade)
        fade*=smoothstep(0,develop*.42,_time)
    _emulsion.set_shader_parameter("fade",fade)
