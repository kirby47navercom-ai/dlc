extends Translation
## Keep game state and clue comparisons in their authored language. Godot calls
## this at the presentation boundary for Labels, Buttons and explicit tr().
const STORY := preload("res://interface/language/story.tres")
const UI := preload("res://interface/language/ui.tres")
const FRAGMENTS := preload("res://interface/language/fragments.tres")
const DIALS := preload("res://interface/language/dials.tres")
const MARKS := preload("res://interface/language/marks.tres")
const Bindings := preload("res://interface/keys/bindings.gd")

var _words := {}
var _dial := {}
var _marks := {}
var _patterns: Array[Dictionary] = []
var _memo := {}
var _numbers := RegEx.create_from_string(r"%%|%(?:[0-9]+|\.[0-9]+)?[dfs]")
var _korean := RegEx.create_from_string("[가-힣ㄱ-ㅎㅏ-ㅣ]")
var _spaces := RegEx.create_from_string("[ \t\r\n]+")
var _single := RegEx.create_from_string(r"(?i)(?<![\w.])1(\s+(?:(?:more|extra)\s+)?(?:stamp|rift|case|frame|point|slot|clue|mistake|time|feature|beat|step|unit))s\b")
var _opening := RegEx.create_from_string(r"^(?:›|●|·|◆|◇|[A-Z](?: ?/ ?[A-Z])?|Shift|Space|Enter|Esc|Tab|F[12]) +")
var _markup := RegEx.create_from_string(r"\[/?(?:color(?:=#[0-9a-fA-F]+)?|b|u)\]")
var _bold := RegEx.create_from_string(r"\[color=#[0-9a-fA-F]+\]\[b\]([^\[]+)\[/b\]\[/color\]")
var _keys := RegEx.create_from_string(r"(?<![a-zA-Z0-9])(?:Shift|Space|Enter|Esc|Tab|F1[01]|F[1259]|[ABCDEFGHLMNPQRSTVWX])(?![a-zA-Z0-9])")
var _english := false
var trace := false
var missing := {}


func configure(english: bool) -> void:
    _english = english
    locale = "en" if english else "ko"
    refresh_keys()
    if not english or not _words.is_empty():
        return
    for pair: PackedStringArray in DIALS.lines.values():
        _dial[pair[0]] = pair[1]
    for pair: PackedStringArray in MARKS.lines.values():
        _marks[pair[0]] = pair[1].split("|",false)
    for catalog in [STORY, UI, FRAGMENTS]:
        for pair: PackedStringArray in catalog.lines.values():
            var source: String = pair[0]
            _words[source] = pair[1]
            var compact := _spaces.sub(source, " ", true)
            if compact != source and not _words.has(compact):
                _words[compact] = pair[1]
            if "%" in source:
                _prepare(source,pair[1])
                if compact != source:
                    _prepare(compact,pair[1])
    # A notice can attach the separator to either caption. Once split into
    # pieces the text has no dot. Prefer an explicit standalone caption.
    for pair: PackedStringArray in UI.lines.values():
        var text := pair[0]
        if text.begins_with("·") or text.ends_with("·"):
            var core := text.trim_prefix("·").trim_suffix("·").strip_edges()
            if not core.is_empty() and not _words.has(core):
                var target := pair[1].trim_prefix("·").trim_suffix("·").strip_edges()
                _words[core] = target
                if "%" in core:
                    _prepare(core,target)
    _patterns.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.weight > b.weight)


func refresh_keys() -> void:
    _memo.clear()


func has_commands(source: String) -> bool:
    return _keys.search(source) != null and _korean.search(source) != null


# Some controls receive complete, already formatted lines from a model.
# Match the authored pattern without parsing or rounding the numbers again.
func _prepare(source: String, target: String) -> void:
    var fields := _numbers.search_all(source)
    if fields.is_empty():
        return
    var pattern := "^"
    var literal := ""
    var at := 0
    for field in fields:
        var span := source.substr(at,field.get_start()-at)
        if span.length() > literal.length():
            literal = span
        pattern += "\\Q"+span+"\\E"
        if field.get_string() == "%%":
            pattern += "%"
        elif field.get_string().ends_with("s"):
            pattern += "(.+?)"
        else:
            pattern += "([-+0-9.,]+)"
        at = field.get_end()
    var tail := source.substr(at)
    if tail.length() > literal.length():
        literal = tail
    if _korean.search(source) == null:
        return
    var expression := RegEx.create_from_string(pattern+"\\Q"+tail+"\\E$")
    _patterns.append({"anchor":literal, "expression":expression, "output":target,
            "fields":_numbers.search_all(target), "weight":source.length()-fields.size()*2})


func _formatted(source: String, depth: int) -> String:
    for row in _patterns:
        if not row.anchor in source:
            continue
        var match_result: RegExMatch = row.expression.search(source)
        if not match_result:
            continue
        var out := ""
        var at := 0
        var index := 1
        for field in row.fields:
            out += row.output.substr(at,field.get_start()-at)
            if field.get_string() == "%%":
                out += "%"
            else:
                out += _resolve(match_result.get_string(index),depth+1)
                index += 1
            at = field.get_end()
        return out + row.output.substr(at)
    return ""


func _resolve(source: String, depth := 0) -> String:
    if _words.has(source):
        return _words[source]
    if depth >= 10 or not _korean.search(source):
        return source
    var bare := source.strip_edges()
    if bare != source:
        var start := source.find(bare)
        return source.left(start) + _resolve(bare,depth+1) + source.substr(start+bare.length())
    var compact := _spaces.sub(source, " ", true)
    if _words.has(compact):
        return _words[compact]
    if "[color=" in source:
        return _marked(source, depth)
    if source.ends_with(" ·"):
        return _resolve(source.trim_suffix(" ·"),depth+1)+" ·"
    if source.begins_with("“") and source.ends_with("”"):
        return "“"+_resolve(source.substr(1, source.length()-2),depth+1)+"”"
    var start_mark := _opening.search(source)
    if start_mark:
        var rest := _resolve(source.substr(start_mark.get_end()),depth+1)
        if not _korean.search(rest):
            return start_mark.get_string() + rest
    var formatted := _formatted(source,depth)
    if not formatted.is_empty() and not _korean.search(formatted):
        return formatted
    if source != compact:
        var reformatted := _resolve(compact,depth+1)
        if not _korean.search(reformatted):
            return reformatted
    for separator in ["\n", "　", "    ", "   ", "  ", " · ", " / ", " | ", " + "]:
        if separator not in source:
            continue
        var pieces := source.split(separator)
        for i in pieces.size():
            pieces[i] = _resolve(pieces[i],depth+1)
        return separator.join(pieces)
    return source


func _marked(source: String, depth: int) -> String:
    var copy := _resolve(_markup.sub(source,"",true),depth+1)
    var applied := {}
    for hit in _bold.search_all(source):
        var span := hit.get_string(1)
        if applied.has(span):
            continue
        applied[span] = true
        # Restore the highlighted clue in the localized sentence, preserving
        # its spelling and any repeated mentions. Don't mark "ink" in "think".
        var terms: PackedStringArray = _marks.get(span,PackedStringArray([_resolve(span,depth+1)]))
        for label in terms:
            if label.is_empty() or copy.findn(label) < 0:
                continue
            var token := RegEx.create_from_string("(?i)(?<![a-z0-9])\\Q"+label+"\\E(?![a-z0-9])")
            if token.search(copy):
                copy = token.sub(copy,hit.get_string().replace(span,"$0"),true)
                break
    return copy


func _commands(source: String, copy: String) -> String:
    if (not Bindings.using_pad and Bindings.assigned.is_empty()) or not _keys.search(source):
        return copy
    var out := ""
    var start := 0
    for hit in _keys.search_all(copy):
        var label := hit.get_string()
        var before := copy.left(hit.get_start())
        var after := copy.substr(hit.get_end())
        if label not in source or after.begins_with("등급") or before.ends_with("등급 ") \
                or before.ends_with("배달 ") or after.left(5).to_lower() == "-rank" or before.ends_with("Rank ") \
                or before.ends_with("Delivery "):
            continue
        var code := KEY_ESCAPE if label == "Esc" else OS.find_keycode_from_string(label)
        var mapped: String = Bindings.pad_name(code,label) if Bindings.using_pad else (
                Bindings.keyboard_name(code) if Bindings.assigned.has(code) else label)
        out += copy.substr(start,hit.get_start()-start) + mapped
        start = hit.get_end()
    return out + copy.substr(start)


func _get_message(src_message: StringName, context: StringName) -> StringName:
    if not _english and not Bindings.using_pad and Bindings.assigned.is_empty():
        return &""
    if _english and context == &"dial" and _dial.has(src_message):
        return _dial[src_message]
    if context != &"commands" and _memo.has(src_message):
        return _memo[src_message]
    var source := String(src_message)
    if not _korean.search(source):
        return &""
    var copy: String = _resolve(source) if _english else source
    if _english and "1 " in copy:
        copy = _single.sub(copy,"1$1",true)
    if trace and _english and _korean.search(copy):
        missing[source] = copy
    if context == &"commands":
        return copy
    copy = _commands(source,copy)
    if _memo.size() > 8192:
        _memo.clear()
    _memo[src_message] = StringName(copy)
    return _memo[src_message]
