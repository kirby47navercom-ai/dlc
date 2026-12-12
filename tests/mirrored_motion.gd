extends SceneTree
## godot --headless --fixed-fps 60 --script res://tests/mirrored_motion.gd
## 좌우 입력을 같은 월드 좌표에서 따로 재생한다. 첫 발 이후 64/96px마다 접지해야 한다.

const HERO := preload("res://actors/detective.tscn")
const START := Vector2(512.0, -0.5)
const TICKS := 204
const TURN_FRAMES := [0, 1, 2, 3, 4, 5]

var failures := 0
var contacts := 0
var hz := Engine.physics_ticks_per_second


func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, message: String) -> void:
    if not ok:
        if failures < 20:
            push_error(message)
        failures += 1


func drive(direction: int, running: bool) -> void:
    for key in [&"left", &"right", &"sprint"]:
        Input.action_release(key)
    if direction:
        Input.action_press(&"right" if direction > 0 else &"left")
        if running:
            Input.action_press(&"sprint")


func wait_ticks(count: int) -> void:
    for i in count:
        await physics_frame


# Vector2i(원화 번호, 누적 접지 횟수). 회전은 끝까지 확인하고 보행 첫 틱부터 비교한다.
func trace(direction: int, running: bool, start: String, count: int) -> Array[Vector2i]:
    var gait := &"run" if running else &"walk"
    var label := "%s %s %+d" % [gait, start, direction]
    var speed := 565.0 if running else 320.0
    var step := 96.0 if running else 64.0
    var first := 2 if running else 0
    var turning := start in ["tap", "reverse"]
    var hero = HERO.instantiate()
    root.add_child(hero)
    hero.position = START
    hero.facing = -direction if turning else direction
    hero.arrive()
    await wait_ticks(6)
    check(hero.is_on_floor(), label + " missing floor")
    if start != "fresh":
        # 첫 발을 딛고 반대쪽 발이 닿기 전에 멈추거나 방향을 바꾼다.
        drive(int(hero.facing), running)
        await wait_ticks(5)
        check(hero.clip.animation == gait, label + " setup gait")
        if start != "reverse":
            drive(0, false)
            await wait_ticks(14)
            check(hero.clip.animation == &"idle", label + " failed to stop")
    contacts = 0
    hero.stepped.connect(func(): contacts += 1)
    var result: Array[Vector2i] = []
    var poses := {}
    var turn := []
    var turn_ticks := 0
    var contact_x := 0.0
    var previous_x: float = hero.position.x
    var held := true
    drive(direction, running)
    for i in count + ceili(0.2 * hz):
        await physics_frame
        var dx: float = hero.position.x - previous_x
        previous_x = hero.position.x
        var expected := direction * speed if held else 0.0
        check(is_equal_approx(hero.velocity.x, expected) and absf(dx - expected / hz) < 0.001,
                "%s tick %d dx %.6f" % [label, i + 1, dx])
        check(hero.is_on_floor() and hero.facing == direction and hero.art.transform.x.x == direction,
                label + " floor or heading")
        if hero.clip == hero.get_node("Art/Turn"):
            var action := &"turn" if start == "tap" else (&"pivot" if running else &"walk_turn")
            check(turning and result.is_empty() and hero.clip.animation == action and contacts == 0,
                    label + " unexpected turn")
            if turn.is_empty() or turn.back() != hero.clip.frame:
                turn.append(hero.clip.frame)
            turn_ticks += 1
            if start == "tap" and held:
                drive(0, false)
                held = false
            continue
        if not held:
            check(hero.clip.animation == &"idle", label + " did not finish tap at rest")
            drive(direction, running)
            held = true
            continue
        check(hero.clip.animation == gait and not hero.clip.flip_h, label + " wrong gait orientation")
        if result.is_empty():
            contact_x = hero.position.x
            check(hero.clip.frame == first and contacts == 1,
                    "%s first frame %d expected %d, contacts %d" % [label, hero.clip.frame, first, contacts])
        elif contacts != result.back().y:
            var distance: float = absf(hero.position.x - contact_x)
            check(contacts == result.back().y + 1 and absf(distance - step * (contacts - 1)) <= speed / hz + 0.1,
                    "%s step %d at %.4f px" % [label, contacts, distance])
        poses[hero.clip.frame] = true
        result.append(Vector2i(hero.clip.frame, contacts))
        if result.size() == count:
            break
    if turning:
        check(turn == TURN_FRAMES and turn_ticks >= roundi(0.09 * hz) and turn_ticks <= ceili(0.12 * hz),
                "%s turn %s over %d ticks" % [label, turn, turn_ticks])
    var pose_count := 18 if running else 24
    check(poses.size() == pose_count, "%s saw %d of %d poses" % [label, poses.size(), pose_count])
    check(result.size() == count and contacts >= 1 + floori((count - 2) * speed / hz / step), label + " incomplete")
    drive(0, false)
    hero.free()
    return result


func compare(a: Array[Vector2i], b: Array[Vector2i], label: String) -> void:
    for i in mini(a.size(), b.size()):
        if a[i] != b[i]:
            check(false, "%s tick %d (frame, contacts) %s vs %s" % [label, i + 1, a[i], b[i]])
            break


func run() -> void:
    var floor_node := StaticBody2D.new()
    var collider := CollisionShape2D.new()
    collider.shape = WorldBoundaryShape2D.new()
    floor_node.add_child(collider)
    root.add_child(floor_node)
    for running in [false, true]:
        var reference: Array[Vector2i] = []
        for start in ["fresh", "restart", "tap", "reverse"]:
            var count := TICKS if start == "fresh" else 48
            var right := await trace(1, running, start, count)
            var left := await trace(-1, running, start, count)
            var label: String = ("run " if running else "walk ") + start
            compare(right, left, label + " right vs left")
            if start == "fresh":
                reference = right
            else:
                compare(right, reference, label + " vs fresh")
    if not failures:
        print("PASS mirrored gait frames, movement, footsteps, restart, tap turn and moving reversal")
    quit(1 if failures else 0)
