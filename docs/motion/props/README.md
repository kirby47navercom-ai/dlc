# 솔브릿지의 기계와 소품

흰 배경과 고정 시점으로 촬영한 ComfyUI 영상 23개에서 459장을 골라 [장치 시트 19개](../../../art/mechanisms)를 만들었다. 노라의 손동작은 같은 조건으로 따로 촬영해 [30장](../../../art/sd/detective/motion/pull.png)을 쓴다. 이동용 17개 클립과 분리한 연출이다.

## Godot에서 바꾸는 곳

- [첫 골목](../../../scenes/main.tscn)의 `World/Spots/Lever`에서 `Grip`의 눈 아이콘을 켜면 노라와 레버를 겹쳐 볼 수 있다. 작업을 마치면 다시 숨긴다. 발 기준점은 354, 532이고 배율은 0.3575다. `contact_poses`는 손잡이 15개 자세에 맞닿는 노라의 자세 번호다. 양쪽 모두 0부터 센다.
- [감압기](../../../scenes/mechanisms/Pressure.tscn)에서 손잡이의 이동 시간, 배출 지연, 바늘의 이동 시간과 반동을 조절한다. 기본은 0.21초에 걸쇠가 걸리고 0.12초 후 증기가 빠진다. 빠른 감압을 얻어도 손과 손잡이는 같은 칸에서 움직인다.
- [철문](../../../scenes/mechanisms/Gateway.tscn)의 `Doors`와 첫 골목의 모자, 캡슐, 상자, 열쇠는 각 Sprite2D의 `frame`과 `duration`으로 확인한다. 기관차는 [원화](../../../art/train.png)를 유지하며 [차륜 필름](../../../scenes/mechanisms/running_gear.gdshader)이 이동 거리에 맞춰 넘어간다.
- [복원 작업대](../../../growth/ui/Workshop.tscn)의 `Desk/Invest/Choice/Restore/Handle`에서 `progress`를 0~1로 바꿔 자세를 확인한다. 루트의 `handle_time`과 `catch_time`으로 손잡이 속도와 걸리는 시간을 조절한다. 결제와 저장은 즉시 처리한다. 손잡이가 멎고 나서 현장 변화가 드러난다. 중간에 탭을 옮기거나 창을 닫으면 남은 연출을 취소한다.
- [분기기](../../../scenes/mechanisms/Diverter.tscn)는 `notches`에서 세 선로의 칸을 정한다. [퍼즐](../../../city/machines) 속 저울은 `Balance`, 윤전기는 `Roller`, 광학기는 `Projection` 또는 `Axis/Mechanism`의 `progress`로 미리 본다. 저울의 0.5는 수평이다.
- [거리](../../../city/streets)의 장치는 해당 지점 아래 `Icon`이나 `Decor`에 있다. 프리즘의 유리와 광선은 한 회전 안에서 함께 움직인다. 운하의 다리는 즉시 밟을 수 있고, 도트와 선화의 경계는 단말기의 불빛에서 출발한다. 승강기는 도착 직후 다시 타면 진행 중인 자세에서 방향을 바꾼다.
- **거리에 깃든 몸짓**을 복원하면 `street_clockwork` 그룹의 기계도 스스로 움직인다. 기계마다 `duration`, `rest_time`, `phase`로 다른 작동 주기를 준다. 직접 조작의 결과를 전달하는 자세는 복원 전에도 남긴다. 완성된 동작을 보존하는 과거 버전 저장에도 자동 동작을 적용한다.

## 시트와 촬영 기록

| 시트 | ComfyUI API 그래프 | 장 수 | 열 × 행 | 한 칸의 픽셀 |
| --- | --- | ---: | ---: | ---: |
| [1화 감압 레버](../../../art/mechanisms/relief.webp) | [relief](workflows/relief.json) | 15 | 5 × 3 | 300 × 200 |
| [1화 압력계](../../../art/mechanisms/dial.webp) | [dial0](workflows/dial0.json) · [dial1](workflows/dial1.json) | 24 | 6 × 4 | 128 × 128 |
| [중앙역 분기기](../../../art/mechanisms/rail.webp) | [rail](workflows/rail.json) | 21 | 7 × 3 | 320 × 320 |
| [작업대 손잡이](../../../art/mechanisms/shop.webp) | [shop](workflows/shop.json) | 18 | 6 × 3 | 192 × 192 |
| [운하 단말기](../../../art/mechanisms/toggle.webp) | [toggle](workflows/toggle.json) | 20 | 5 × 4 | 210 × 300 |
| [온실 프리즘](../../../art/mechanisms/glass.webp) | [glass0](workflows/glass0.json) · [glass1](workflows/glass1.json) · [glass2](workflows/glass2.json) | 49 | 7 × 7 | 248 × 320 |
| [나무 상자와 짐표](../../../art/mechanisms/box.webp) | [box](workflows/box.json) | 20 | 5 × 4 | 224 × 224 |
| [날개 열쇠](../../../art/mechanisms/key.webp) | [key](workflows/key.json) | 24 | 6 × 4 | 165 × 165 |
| [검수소 철문](../../../art/mechanisms/doors.webp) | [doors](workflows/doors.json) | 25 | 5 × 5 | 432 × 480 |
| [배달부 모자](../../../art/mechanisms/hat.webp) | [hat](workflows/hat.json) | 20 | 5 × 4 | 252 × 180 |
| [우편 캡슐](../../../art/mechanisms/tube.webp) | [tube](workflows/tube.json) | 24 | 6 × 4 | 300 × 216 |
| [주조소 양팔저울](../../../art/mechanisms/balance.webp) | [scaleL](workflows/scaleL.json) · [scaleR](workflows/scaleR.json) | 25 | 5 × 5 | 336 × 336 |
| [신문사 윤전기](../../../art/mechanisms/press.webp) | [press](workflows/press.json) | 24 | 6 × 4 | 320 × 320 |
| [의회 탑 렌즈와 천구의](../../../art/mechanisms/solar.webp) | [solar](workflows/solar.json) | 30 | 6 × 5 | 352 × 352 |
| [태엽 심장](../../../art/mechanisms/core.webp) | [core](workflows/core.json) | 16 | 4 × 4 | 200 × 200 |
| [와이어 권양기와 밸브](../../../art/mechanisms/valve.webp) | [valve](workflows/valve.json) | 20 | 5 × 4 | 204 × 204 |
| [기억 저장관](../../../art/mechanisms/circuit.webp) | [circuit](workflows/circuit.json) | 24 | 6 × 4 | 216 × 216 |
| [승강기와 온실 금고](../../../art/mechanisms/lift.webp) | [lift](workflows/lift.json) | 24 | 6 × 4 | 264 × 384 |
| [증기 기관차 차륜과 연결봉](../../../art/mechanisms/freight.webp) | [freight](workflows/freight.json) | 36 | 4 × 9 | 944 × 124 |

## 다시 묶기

1. [입력 그림](input)을 ComfyUI의 input 폴더에 놓는다. 노라의 [입력 그림](../input/dlc-sd-idle.png)과 [전용 그래프](../workflows/pull-api.json)도 준비한다. 그래프의 6, 11, 13, 121번 노드가 지정한 MiniMax H3 계열 모델, VAE, Qwen3 VL, Turbo LoRA가 필요하다. 모델 파일은 저장소에 넣지 않았다.
2. API 형식의 JSON을 각각 실행한다. 동일한 자세로 이어지는 동작은 양 끝에 같은 그림을 쓰고 기계의 위치가 변하는 동작은 시작과 끝 그림을 따로 쓴다. 원본은 초당 24장이다. 각 영상의 하위 폴더에 `take_00001_.mp4`와 `f_00001_.png`부터 `f_00039_.png`까지 있어야 한다. 원본 촬영 시 `relief`와 `shop`은 길이 33을 지정했고 사용한 노드가 39장을 반환했다. 다시 생성할 때는 번호와 실제 장수를 먼저 확인한다.
3. [장치 편집표](takes.json)의 번호는 PNG 파일 이름과 같다. 노라의 [편집표](../pull.json)는 0부터 센다. Node.js와 FFmpeg를 준비한 뒤 프로젝트 루트에서 실행한다.

```powershell
node docs/motion/props/pack.cjs "ComfyUI/output" "exports/repack/props"
node docs/motion/pack.cjs "ComfyUI/output" "exports/repack/nora" docs/motion/pull.json
```

첫 명령 끝에 `shop relief dial`처럼 이름을 붙이면 해당 시트만 만든다. 프레임마다 같은 영역을 잘라 크기를 맞춘다. 황동 테두리와 유리관, 사슬 사이의 흰 바탕도 분리한다. 장치에는 외곽선을 추가하지 않는다. 노라는 `ink/pull.png`를 사용하며 기존 필드 셰이더가 얇은 흰 외곽선을 더한다. 모델이나 실행 환경이 바뀌면 같은 시드라도 영상이 달라질 수 있다. 교체할 때는 양 끝의 정지 자세와 손의 접촉점을 대조한다.

[기계음 설계](../../art/mechanisms.json)는 sound-effects의 생성 입력이다. 걸쇠와 감압, 열쇠가 두 번 닿는 소리, 철문을 별도로 합성해 48 kHz 모노 16비트 WAV로 변환했다. [첫 골목의 소리](../../../audio/sound.tscn)와 [작업대의 걸쇠](../../../growth/world/Feedback.tscn)에서 음량을 조절한다.

[장치 검사](../../../tests/mechanisms.gd)는 30·60·144fps의 자세, 재입력, 저장, 공개 시점, 전환 중 이동을 확인한다. 렌더러를 켜면 `gear_*.png` 18장을 남긴다.
