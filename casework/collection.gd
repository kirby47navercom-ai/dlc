extends Resource
## 자료 자체는 변경하지 않는다. 모든 저장 상태는 플레이별 진행 기록에 둔다.
@export var files: Array[Resource]


func page(id: String) -> Resource:
    for chapter in files:
        for item in chapter.pages:
            if item.id == id:
                return item
    return null


func district(id: String) -> int:
    for i in files.size():
        for item in files[i].pages:
            if item.id == id:
                return i
    return -1


func tool_list(index: int) -> PackedStringArray:
    var items := PackedStringArray()
    for page_data in files[index].pages:
        for tool in page_data.tools:
            if tool not in items:
                items.append(tool)
    return items


func first_use(id: String) -> int:
    for i in files.size():
        for item in files[i].pages:
            if id in item.tools:
                return i+1
    return 0
