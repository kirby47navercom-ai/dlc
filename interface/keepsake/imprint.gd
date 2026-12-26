extends Control
## 말이 끊긴 자리에만 연필 자국을 남긴다. 수첩 재생과 현장 대화는 같은 판독을 쓴다.
@export_group("말이 끊긴 자리")
@export var waiting := "도착 칸 직전 표정 끊김"
@export var rewind := "벽 뒤 직후 인사 되감김"
@export var changed := "‘신원 미상’ 위에 겹친 잉크"
@export var altered_name := "신원 미상"
@export var plate := "같은 판"
@export var second_copy := "같은 판, 서로 다른 두 호외"
@export var shelter := "묻기 전 신문사부터 감쌈"
@export var underlying := "맑음 밑 사고·항의 밑글"
@export var safety := "복원 기록 이중 보관 표식"
@export var typeset := PackedStringArray(["수취인","부고","도착 칸","단 한 사람도","사고사","사망","맑음"])
@export_range(.06,.4,.01) var reveal_seconds := .19
@export_range(.0,.04,.001) var slip := .021
@export var pencil := Color("366056")
@export var vermilion := Color("993422")
var _times:=RegEx.create_from_string(r"(?i)(?:[0-9]+시\s*)?[0-9]+분|열\s+분|\b[0-9]{1,2}:[0-9]{2}\b|\b(?:ten|10)[- ]minutes?\b")
var _weights:=RegEx.create_from_string(r"[0-9]+(?:\.[0-9]+)?\s*kg")
var _news:=RegEx.create_from_string(r"(?i)\b(?:recipient|obituary|unidentified|arrival\s+(?:box|slot|column)|not\s+a\s+single\s+person|accidental\s+death|dead|death|clear\s+skies|sunny)\b")
var _motion: Tween
var _paper: ShaderMaterial
var _key := ""
var _seen := false
var _storage
var active := ""


func bind(progress, lines: String) -> void:
    _storage=progress
    # 대사 교체, 새 증언 추가, 책에서 다시 읽는 묶음은 따로 기록한다.
    # 기존 읽음 기록은 연출용 주민 표정 번호가 붙기 전의 대본과 이어진다.
    var printed:=lines.split("\n")
    for i in printed.size():
        var token:=printed[i].get_slice("|",0)
        if not "@" in token or token.trim_prefix("!").begins_with("탐정@"):continue
        printed[i]=token.get_slice("@",0)+printed[i].substr(token.length())
    _key="read_"+"\n".join(printed).md5_text()
    _seen=_storage!=null and _storage.runs.has(_key)


func finish() -> void:
    if not _seen and _storage!=null and _key:
        _storage.runs[_key]=1
    reset()


func reset() -> void:
    _clear_sign()
    $Skip.hide()
    _key=""
    _seen=false
    _storage=null


func may_skip() -> bool:
    return _seen and _storage!=null and _storage.research.proved("watch")


func _clear_sign() -> void:
    if _motion:
        _motion.kill()
    if _paper:
        _paper.set_shader_parameter("interruption",0.0)
        _paper=null
    active=""
    $Annotation.hide()


func _mark(kind: String, phrase: String, color: Color, face: ShaderMaterial=null) -> void:
    active=kind
    var detail := $Annotation/Words
    detail.text=phrase
    var font: Font=detail.get_theme_font("font")
    var size: int=detail.get_theme_font_size("font_size")
    var right: float=32.0+detail.position.x+font.get_string_size(tr(phrase),HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
    if phrase.is_empty():
        right=58.0
    $Annotation/Tape.offset_right=right
    $Annotation/Paper.polygon=PackedVector2Array([Vector2(-11,-1),Vector2(right-11,-3),Vector2(right-11,39),Vector2(-11,40)])
    detail.add_theme_color_override("font_color",color)
    $Annotation/Ink.modulate=color
    $Annotation/Ink/Pair.visible=kind=="diary"
    $Annotation/Ink/Bounds.visible=kind not in ["diary","toby"]
    $Annotation/Ink/Notch.visible=kind=="toby"
    $Annotation.show()
    _motion=create_tween()
    _motion.tween_property($Annotation,"modulate:a",1.0,reveal_seconds).from(.0)
    _motion.parallel().tween_property($Annotation/Ink,"scale:x",1.0,reveal_seconds).from(.16)
    if face:
        _paper=face
        _motion.parallel().tween_method(_shift,0.0,slip,reveal_seconds*.47)
        _motion.tween_interval(.08)
        _motion.tween_method(_shift,slip,0.0,reveal_seconds*.55)


func _shift(amount: float) -> void:
    if _paper:
        _paper.set_shader_parameter("interruption",amount)


func read(speaker: String, original: String, wrapped: String, guest: TextureRect, lies: bool, more: bool) -> String:
    _clear_sign()
    $Skip.visible=may_skip() and more
    if not _storage:
        return wrapped
    var proof=_storage.research
    var memory := speaker=="마르코" and "도착 칸" in original
    var greeting := speaker=="클라라" and original.begins_with("…어서 오세요")
    var protect: bool = speaker=="토비" and lies and "신문사" in original and proof.proved("toby")
    if protect:
        _mark("toby",shelter,vermilion,guest.material)
    elif proof.proved("ledger") and ("맑음" in original or "아래가 참 아름답지요" in original):
        _mark("ledger",underlying,pencil)
    elif proof.proved("diary") and ("기록은 이중" in original or "우표와 업적" in original):
        _mark("diary",safety,pencil)
    elif proof.proved("type") and speaker=="레오" and plate and plate in original:
        _mark("type",second_copy,vermilion)
        wrapped=_highlight(wrapped,tr(plate))
    elif proof.proved("type") and speaker=="레오" and altered_name and altered_name in original:
        _mark("type",changed,vermilion)
    elif greeting and proof.proved("loop"):
        _mark("loop",rewind,pencil,guest.material)
    elif proof.proved("pause") and (memory or greeting or lies or (speaker=="클라라" and "벽 뒤라고요" in original)):
        _mark("pause",waiting if memory else "",pencil,guest.material)
    # 문장을 먼저 줄바꿈한 뒤, 되찾은 단위만 표시한다. 거짓 증언의 붉은 밑줄은 그대로 둔다.
    if not lies:
        var reading:="[color=#%s][u]$0[/u][/color]" % pencil.to_html(false)
        if proof.proved("time"):
            wrapped=_times.sub(wrapped,reading,true)
        if proof.proved("replace"):
            wrapped=_weights.sub(wrapped,reading,true)
    if proof.proved("type"):
        wrapped=_highlight(wrapped,altered_name)
        for word in typeset:
            wrapped=_highlight(wrapped,word)
        if TranslationServer.get_locale().begins_with("en"):
            wrapped = _news.sub(wrapped,_emboss("$0"),true)
    if protect:
        wrapped=wrapped.replace("신문사",_emboss("신문사"))
        wrapped=wrapped.replace("newspaper",_emboss("newspaper"))
    return wrapped


func _highlight(text: String, word: String) -> String:
    if word.is_empty():
        return text
    if word in text:
        return text.replace(word,_emboss(word))
    # The dialogue fitter can insert a single line break inside the evidence.
    if "\n" in text and " " in word:
        var at := text.replace("\n"," ").find(word)
        if at >= 0:
            var span := text.substr(at,word.length())
            return text.replace(span,_emboss(span))
    return text


func _emboss(word: String) -> String:
    return "[color=#%s][u]%s[/u][/color]" % [vermilion.to_html(false),word]
