extends Control
@onready var pages := [$Common, $Evidence, $Tools]
var page := 0


func _ready() -> void:
    for i in pages.size():
        $Tabs.get_child(i).pressed.connect(switch.bind(i))


func switch(index: int) -> void:
    page = posmod(index, pages.size())
    for i in pages.size():
        $Tabs.get_child(i).theme_type_variation = &"Seal" if i == page else &""
        pages[i].visible = i == page
    $Tabs.get_child(page).grab_focus()


func handle(code: int) -> bool:
    if code in [KEY_TAB, KEY_D, KEY_RIGHT, KEY_A, KEY_LEFT]:
        switch(page + (-1 if code in [KEY_A, KEY_LEFT] else 1))
        return true
    return false
