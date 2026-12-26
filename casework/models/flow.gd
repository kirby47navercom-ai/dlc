extends RefCounted
## 빛은 거울에서 반사되고 압력은 관의 열린 끝으로만 흐른다.
## 좌표를 암기해 검사하지 않는다. 다른 길로도 세 검수점을 지나 출구에 닿으면 성공한다.
const DELTA := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const BEND := 1
const PIPE := 2
const MIRROR := 3
const STRAIGHT := 4
var columns: int
var rows: int
var kinds := PackedInt32Array()
var rotations := PackedInt32Array()
var path := PackedInt32Array()
var checkpoints := PackedInt32Array()
var travelled := PackedInt32Array()
var exit_side := -1
var lit := 0
var arrived := false
var optical := false


func cell(index: int) -> Vector2i:
    return Vector2i(index % columns,index / columns)


func _side(i: int, j: int) -> int:
    return DELTA.find(cell(j) - cell(i))


func configure(page: Resource, light: bool, random: RandomNumberGenerator) -> void:
    checkpoints.clear()
    columns = page.columns
    path = page.path
    rows = 4
    for index in path:
        rows = maxi(rows,cell(index).y+1)
    optical = light
    kinds.resize(columns * rows)
    rotations.resize(kinds.size())
    for i in kinds.size():
        var seq := path.find(i)
        if seq < 0:
            kinds[i] = (MIRROR if random.randi() % 3 == 0 else STRAIGHT) if light else random.randi_range(BEND, PIPE)
        else:
            var back := _side(i, path[seq-1]) if seq > 0 else 2
            var ahead := _side(i, path[seq+1]) if seq + 1 < path.size() else 0
            var bend := (back + 2) % 4 != ahead
            if light:
                kinds[i] = MIRROR if bend else STRAIGHT
            else:
                kinds[i] = BEND if bend else PIPE
        rotations[i] = random.randi_range(0, period(i) - 1)
    for n in range(1,4):
        checkpoints.append(path[n * (path.size()-1) / 4])
    trace()
    if solved():
        for i in path:
            if period(i)>1:
                rotate(i,1)
                break


func period(index: int) -> int:
    match kinds[index]:
        BEND: return 4
        STRAIGHT: return 1
    return 2


func rotate(index: int, step: int) -> void:
    rotations[index] = posmod(rotations[index] + step, period(index))
    trace()


## heading 은 칸으로 들어오는 빛의 진행 방향이다.
func turn(index: int, heading: int) -> int:
    var angle := rotations[index]
    var from := (heading + 2) % 4
    match kinds[index]:
        BEND:
            if angle == from:
                return (angle + 1) % 4
            if (angle + 1) % 4 == from:
                return angle
        PIPE:
            if heading % 2 == angle:
                return heading
        MIRROR:
            return posmod(1 - heading + angle * 2, 4)
        STRAIGHT:
            return heading
    return -1


func trace() -> void:
    travelled.clear()
    lit = 0
    arrived = false
    var heading := 0
    var i := path[0]
    var visited := {}
    exit_side = -1
    while true:
        var ray := i * 4 + heading
        if visited.has(ray):
            break
        visited[ray] = true
        travelled.append(i)
        heading = turn(i,heading)
        if heading < 0:
            break
        if lit < checkpoints.size() and i == checkpoints[lit]:
            lit += 1
        var at := cell(i) + Vector2i(DELTA[heading])
        if at.x < 0 or at.x >= columns or at.y < 0 or at.y >= rows:
            exit_side = heading
            arrived = i == path[-1] and heading == 0
            break
        i = at.y * columns + at.x


## The first clue follows this trace. The second may suggest one of
## several valid routes. Never invalidate a complete alternative route.
func inspect_cell() -> int:
    if solved(): return -1
    for step in range(travelled.size()-1,-1,-1):
        var at := travelled[step]
        if period(at)>1: return at
    return -1


func next_joint() -> Vector2i:
    if not solved():
        for i in path.size():
            var index := path[i]
            var into := _side(path[i-1],index) if i>0 else 0
            var out := _side(index,path[i+1]) if i+1<path.size() else 0
            if turn(index,into)!=out:
                return Vector2i(index,out)
    return Vector2i(-1,-1)


func solved() -> bool:
    return arrived and lit == checkpoints.size()
