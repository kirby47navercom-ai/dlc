# 필드 캐릭터 동작

[탐정](../../actors/detective.tscn)의 Art 아래에서 각 AnimatedSprite2D를 선택하고 SpriteFrames를 열면 그림, 순서와 시간을 바꿀 수 있다. 게임의 기동 기능을 잃었을 때는 첫 자세에 머문다. 회복하면 같은 시트를 좌우로 뒤집어 재생하고 발이 닿은 거리에 맞춰 걸음이 진행된다.

1화의 감압 레버는 [별도 연출 30장과 장치 시트](props/README.md)를 쓴다. 손을 뻗는 자세와 손을 거두는 자세는 복원 단계에 따라 바뀌고 손잡이를 밀 때는 압력계와 맞물리는 자세를 유지한다.

## 탐정의 기본 동작 17개

| 동작 | 클립 | 셀 수 | ComfyUI 원본 |
| --- | --- | ---: | --- |
| 대기 | `idle` | 22 | [breathe](workflows/breathe.json) |
| 걷기 | `walk` | 24 | [white1](../walk/detective-walk.json) |
| 달리기 | `run` | 18 | [sprint](workflows/sprint.json) |
| 제자리 회전 | `turn` | 6 | [turn](workflows/turn.json) |
| 걷다가 회전 | `walk_turn` | 6 | [walkingturn2](workflows/walkingturn.json) |
| 달리다가 회전 | `pivot` | 6 | [pivot](workflows/pivot.json) |
| 돋보기 조사 | `look` | 18 | [investigate](workflows/investigate.json) |
| 무릎 꿇기 | `crouch` | 18 | [duck](workflows/duck.json) |
| 가속 | `shift` | 7 | [kickoff](workflows/kickoff.json) |
| 감속 | `ease` | 7 | [slow](workflows/slow.json) |
| 정지 | `brake` | 8 | [stop](workflows/stop.json) |
| 이륙 | `launch` | 3 | [launch](workflows/launch.json) |
| 상승 | `up` | 12 | [launch](workflows/launch.json) |
| 정점 | `apex` | 10 | [summit](workflows/summit.json) |
| 하강 | `down` | 9 | [summit](workflows/summit.json) |
| 제자리 착지 | `land` | 10 | [impact](workflows/impact.json), [touchdown](workflows/touchdown.json) |
| 이동 착지 | `roll` | 4 | [movingland](workflows/movingland.json) |

## 지붕길에서 늘어나는 다섯 동작

노라의 필드 동작은 22개, 총 266컷이다. [원화 순서와 발 기준](upper/flights.json)은 [Sky의 SpriteFrames](../../actors/sky_frames.tres)에서 조정한다. [Traversal](../../actors/Traversal.tscn)은 점프 속도와 증기, 발구름, 공중에서 가라앉는 속도를 다룬다. 물리는 필름 해상도와 독립적이다.

| 동작 | ComfyUI 그래프 | 기준 포즈 | 사용 컷 |
| --- | --- | --- | --- |
| 급강하 | [plunge](upper/plunge.json) | 낙하 | 12 |
| 태엽 모아뛰기 준비 | [spring](upper/spring.json) | 웅크림 | 18 |
| 허공 디딤판과 오토의 받침 | [airstep](upper/airstep.json) | 낙하에서 도약으로 | 12 |
| 증기 상승 | [rise](upper/rise.json) | 도약 | 18 |
| 케이프 활공 | [sail](upper/sail.json) | 낙하 | 18 |

[입력 그림](input)의 흰 배경 576×576 포즈를 첫 장과 끝 장에 지정해 각 39장을 뽑았다. 왕복 영상에서 급강하는 다리를 아래로 뻗은 지점까지 쓰고 착지 필름으로 잇는다. `node docs/motion/pack.cjs INPUT OUTPUT docs/motion/upper/flights.json`에서 INPUT은 ComfyUI의 `output/dlc-sky46` 폴더다. OUTPUT의 ink 폴더에 만든 시트 다섯 장에 밉맵을 켠다. [동작 검사](../../tests/traversal.gd)와 [실제 길 찾기](../../tests/upper_routes.gd)에서 각 입력과 착지 위치를 검사한다.

## 다시 만들기

1. [탐정 원화](input)와 [걷기 원화](../walk/dlc-detective-walk-white-576.png)를 ComfyUI의 input에 놓는다. 표에서 필요한 JSON을 열면 원화와 모델 이름을 확인할 수 있다. MiniMax H3 FL2VA, Qwen3 VL, 비디오 VAE와 Turbo LoRA를 사용한다. 로컬 모델 파일은 저장소에 포함하지 않는다.
2. 반복 동작은 원화 한 장을 양 끝에 연결한다. 방향이나 자세가 달라지는 전환은 같은 탐정의 시작 그림과 도착 그림을 지정한다. 고정된 시점에서 흰 배경, 이펙트 없이 576×576, 초당 24장으로 생성한다. 각 작업은 MP4와 압축 전 PNG 39장을 저장한다.
3. [프레임 목록](clips.json)은 첫 PNG를 0번으로 센다. 여러 영상에서 가져오는 프레임은 영상 이름과 번호를 함께 기록한다. 시트를 다시 묶을 때는 다음처럼 실행한다. 끝에 클립 이름을 나열하면 그 동작만 만든다. 같은 경로에서 다시 생성해 파일 번호가 바뀌었다면 새 PNG만 별도 폴더에 모아 1번부터 준비한다.

```powershell
node docs/motion/pack.cjs "ComfyUI/output/dlc-detective" "exports/motion/detective" docs/motion/clips.json
```

Node.js와 FFmpeg가 필요하다. MP4는 고정된 가로 기준점과 흰 배경에서 컷 순서를 확인하기 위한 영상이다. 반복 영상은 마지막에 첫 장을 한 번 더 붙이고 디코딩한 해시가 일치하는지 확인한다. 게임 시트에는 마지막 중복 장을 넣지 않는다.

- **ink**의 투명 PNG를 게임에 넣는다. 탐정의 걷기는 [walk_cycle.png](../../art/sd/detective/walk_cycle.png), 나머지 16개는 [동작별 파일](../../art/sd/detective/motion)이다. 충돌체와 입력 타이밍은 그대로 두고 시트의 다리 자세로 무게 이동을 나타낸다.
- **sheets**는 얇은 흰 선을 포함한 외부 편집용 PNG다. 게임에서는 공유 셰이더로 0.95px 테두리를 한 번 적용한다.
- 모든 셀은 576×576이다. 발 기준선은 532px, 게임의 월드 배율은 0.3575다. 회전 중 가로 기준점은 각 프레임의 x를 따른다. 각 셀의 여백은 AtlasTexture에서 조절한다. 큰 자세도 동일한 배율로 남기고 점프와 달리기에서 발이 뜬 거리는 lift에 남긴다.
- 검수할 때는 머리카락과 부츠가 잘리지 않는지, 손과 렌즈가 이어지는지, 운동 방향이 바뀔 때 무게중심이 흔들리지 않는지 확인한다. 재생성 결과에 맞게 프레임 번호와 발 위치를 다시 측정한다.

## 부엉이와 거리의 사람들

[입력 그림](cast/input)을 하위 폴더까지 유지해 ComfyUI의 input에 복사한 뒤 [워크플로](cast/workflows)를 연다. 아래 편집 위치에서 게임 안에 남긴 프레임 순서와 간격을 확인할 수 있다.

| 인물 | 동작 | Godot 편집 위치 |
| --- | --- | --- |
| 부엉이 | 날갯짓 32장, 대화 32장, 선회 16장 | [부엉이 SpriteFrames](../../art/sd/owl/flight_book.tres) |
| 주민 6명 | 한 명당 대기와 대화에 쓰는 24장 | [각 거리의 주민 리소스](../../city/streets/residents) |
| 행인 4명 | 한 명당 좌우 공용 보행 24장 | [행인 씬](../../growth/world/Walker.tscn) |

탐정용 포장 도구는 다른 캐릭터에게 적용하지 않는다. 부엉이는 날개 끝, 주민과 행인은 신발 밑창과 발 위치를 기준으로 여백을 잡았다.
