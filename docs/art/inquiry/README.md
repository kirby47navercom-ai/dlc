# 현장 재구성 필름

중앙의 종이는 증거를 보여 준다. [대화 원화](../expressions.md)는 대화지에만 둔다. 사람이 물건을 주고받을 때는 종이를 띄우지 않고 현장의 SD로 두 사람의 손을 맞춘다. [필드의 다른 동작](../../motion/README.md)과 같은 발 위치와 테두리를 쓴다.

[수사와 관측의 연결](../../reconstruction.md)에서 각 필름을 여는 기록과 두 감각을 확인한다. 수첩에서 입증한 기록을 고르고 `L`을 누르면 다시 본다. 후반 필름을 바꿨다면 [마지막 세 장면](../story.md)도 함께 대조한다.

![녹음 띠와 필름에서 같은 모양으로 사라진 네 조각](../../reconstruction/flower.webp)

## 교체할 때

- [현장](../../../reconstruction/files) 리소스의 `film`은 장면별 시트, `focus_line`은 마지막 대화에서 재생을 시작하는 줄이다. 첫 줄이 0이며, 반론에 답하는 대화는 자동으로 앞에 붙는다.
- [현장 씬](../../../reconstruction/Reconstruction.tscn)의 `Field/Still`에서 종이 크기와 위치, 초당 재생 장수, 기울기와 잉크가 드러나는 시간을 조절한다. 한 필름의 기준점과 구도는 끝까지 고정한다. 896×512 원본 73장 중 1~71번 홀수 프레임을 640×366으로 줄여 가로 6칸, 세로 6칸에 담는다.
- 같은 씬의 `FilmLoader`에서 `Dwell`을 조절한다. 기본값은 0.08초다. 수첩을 넘기다 멈추면 [선택한 현장의 그림](../../../reconstruction/film_loader.gd)만 미리 읽는다. 재연을 마친 기록은 증거 또는 인계 시트도 함께 준비한다. 처음 수사하는 현장에서는 가설을 고를 때 해당 시트를 읽는다. 다른 기록을 선택하거나 수첩을 닫으면 이전 그림을 놓아준다.
- [대화 씬](../../../interface/hud.tscn)에서 `Screen/Talk/Owl`은 움직일 때도 같은 크기다. 원본 768×576에서 736×544 영역을 고정해 자르고 460×340씩 7×4칸을 쓴다. 대화창 자체를 잃으면 초상도 사라진다. 동작을 복원하면 1장, 4장, 7장, 14장, 28장으로 늘어난다. 필드 부엉이와 수집품 그림은 이 필름을 공유하지 않는다.
- [소품](../../../art/inquiry/reels)은 39장 중 홀수 프레임을 288×288씩 5×4칸에 담는다. 움직임과 재생 구간은 [현장 소품](../../../reconstruction/rooms/prop.gd)에서 확인한다.

| 화면에 나오는 대상 | 기준 그림 | ComfyUI API 그래프 | 게임 시트 |
| --- | --- | --- | --- |
| 멈춘 회중시계와 승차권 | [PNG](input/pause.png) | [pause](graphs/pause.json) | [pause](../../../art/inquiry/evidence/pause.webp) |
| 쇳가루가 남은 주형과 줄 | [PNG](input/replace.png) | [replace](graphs/replace.json) | [replace](../../../art/inquiry/evidence/replace.webp) |
| 찻잔 옆 두 가지 발자국 | [PNG](input/cups.png) | [cups](graphs/cups.json) | [cups](../../../art/inquiry/evidence/cups.webp) |
| 같은 틈이 난 녹음 띠와 필름 | [PNG](input/flower.png) | [flower](graphs/flower.json) | [flower](../../../art/inquiry/evidence/flower.webp) |
| 턱끈·의뢰장·초고의 마름모 | [PNG](input/punch.png) | [punch](graphs/punch.json) | [punch](../../../art/inquiry/evidence/punch.webp) |
| 묶어 둔 신문과 정정판 | [PNG](input/paper.png) | [paper](graphs/paper.json) | [paper](../../../art/inquiry/evidence/paper.webp) |
| 토비가 펀치를 건네는 동작 | [준비](input/guard.png) · [꺼냄](input/offer.png) · [맞잡음](input/contact.png) · [받음](input/receive.png) | [대기](graphs/wait.json) · [꺼내기](graphs/draw.json) · [내밀기](graphs/extend.json) · [놓기](graphs/release.json) | [필드 SD](../../../art/inquiry/field/boots.webp) |
| 발톱 자국과 마지막 배달표 | [PNG](input/wing.png) | [wing](graphs/wing.json) | [wing](../../../art/inquiry/evidence/wing.webp) |
| 날씨 청원서와 붉은 인장 | [PNG](input/consent.png) | [consent](graphs/consent.json) | [consent](../../../art/inquiry/evidence/consent.webp) |
| 오토의 대답 | [PNG](input/ottoTalk.png) | [ottoTalk](graphs/ottoTalk.json) | [otto](../../../art/dialogue/otto.webp) |
| 나팔 | [PNG](input/obj_horn.png) | [obj_horn](graphs/obj_horn.json) | [horn](../../../art/inquiry/reels/horn.webp) |
| 수조 | [PNG](input/obj_tank.png) | [obj_tank](graphs/obj_tank.json) | [tank](../../../art/inquiry/reels/tank.webp) |
| 저울 | [PNG](input/obj_meter.png) | [obj_meter](graphs/obj_meter.json) | [meter](../../../art/inquiry/reels/meter.webp) |
| 렌즈 | [PNG](input/obj_lens.png) | [obj_lens](graphs/obj_lens.json) | [lens](../../../art/inquiry/reels/lens.webp) |
| 수레 | [PNG](input/obj_cart.png) | [obj_cart](graphs/obj_cart.json) | [cart](../../../art/inquiry/reels/cart.webp) |
| 영사기 | [PNG](input/obj_film.png) | [obj_film](graphs/obj_film.json) | [film](../../../art/inquiry/reels/film.webp) |
| 펀치 | [PNG](input/obj_punch.png) | [obj_punch](graphs/obj_punch.json) | [punch](../../../art/inquiry/reels/punch.webp) |
| 해와 구름 | [PNG](input/obj_sun.png) | [obj_sun](graphs/obj_sun.json) | [sun](../../../art/inquiry/reels/sun.webp) |

## 물증을 편집할 때

[원화 기록](evidence-keys.json)에서 장면별 구도와 분할 기준을 확인한다. 원화에 글자와 수치를 그려 넣으면 프레임마다 내용이 달라질 수 있다. 고정된 흰 배경의 원화를 시작과 끝에 지정해 ComfyUI Portable에서 움직임을 만든 뒤, [인쇄 씬](../../../reconstruction/view/Imprints.tscn)을 열어 물증의 자국과 활자를 맞춘다. 인스펙터의 `Example`과 `Cell`로 장면과 기준 프레임을 고른다. 게임에 들어갈 때는 선택한 증거 시트만 읽는다.

- 승강장의 시침과 분침은 10시 20분을 가리킨다. `Tracks`의 `pause` 애니메이션이 10시 30분 출발표의 인쇄를 종이와 함께 움직인다.
- 온실의 두 배경화는 절단선에 같은 반쪽 홈을 남긴다. 턱끈, 의뢰장, 초고에는 첫 골목의 [펀치 모양](../../../case/post/punch.gdshaderinc)을 쓴다. 오른쪽 구멍 윗귀와 초고의 잉크 단면을 확인한다.
- 망토의 발톱 자국은 입은 사람의 오른쪽에 와야 한다. 시트를 묶을 때 망토 그림만 좌우로 뒤집고 배달표는 그 뒤에 인쇄한다. 발신인은 비워 둔다.
- 청원서의 해와 비 그림 아래 붉은 원에 ‘모두 동의’를 찍는다. 중앙에는 도구와 종이만 보인다.
- 동작을 잃은 동안은 물증이 한 장으로 멈춘다. 복원하면 7장, 10장, 19장, 36장으로 늘어난다. 어느 단계에서도 시간과 문구, 구멍의 위치는 바뀌지 않는다.

## 침수 격실의 펀치

[침수 격실](../../../reconstruction/rooms/boots.tscn)의 `WitnessPlace/Exchange`에서 프레임을 바꿔 두 사람과 펀치를 확인한다. 80장 중 50번에서 손이 닿고 59번에서 맞잡은 자세가 끝난다. 내미는 동작의 `touch_cell`이 첫 접점으로, 기본값은 10이다. [인계 구도](../../../VISUAL_DESIGN.md)의 네 마커는 `WitnessPlace/Framing` 아래에 있다. 노라의 발 위치는 자식 마커 `Nora`에 맞춘다. [대화 모션](../../../interface/keepsake/motion.gd)의 `exchange_y`가 이때만 대화지를 올린다. 대사 줄을 넘기면 직전 동작의 끝 자세부터 잇고, 수첩 재연에서는 같은 동작을 다시 본다.

[원화 기록](exchange-keys.json)의 네 자세를 양 끝에 써서 896×512, 39장씩 네 구간을 만들었다. `wait`, `draw`, `extend`, `release`의 홀수 장을 골라 양 끝은 정확한 원화로 맞춘 다음 448×256씩 8×10칸에 담는다. 흰 바탕을 걷고 필드의 테두리를 그대로 쓴다. [동작 검사](../../../tests/exchange.gd)는 게임의 동작 복원 단계에 따라 각 구간에서 보이는 1·5·6·11·20장과 대화 중단을 확인한다.

## 원본을 다시 시트로 묶기

1. 필요한 PNG만 ComfyUI 입력 폴더에 둔다. 그래프는 API의 `prompt`에 쓰는 JSON이다. 모델, 시드, 첫 포즈와 끝 포즈를 확인한다. 동일한 설정이라도 환경에 따라 결과는 달라질 수 있다.
2. 각 그래프에서 만든 PNG 묶음을 입력 폴더와 분리한다. 예를 들어 `clips/pause/f_00001_.png`부터 순서대로 두고 비어 있는 별도 폴더로 내보낸다. 영상을 다시 압축해서 쓰지 않는다.
3. Node.js와 FFmpeg를 사용할 수 있는 곳에서 아래와 같이 [변환기](pack.cjs)를 실행한다. 마지막 인수는 필요한 장면만 남겨도 된다. 출력은 직접 확인한 후 게임 시트 경로에 옮긴다.

```powershell
node docs/art/inquiry/pack.cjs clips packed pause replace cups flower punch paper exchange wing consent ottoTalk obj_horn obj_tank obj_meter obj_lens obj_cart obj_film obj_punch obj_sun
```

[현장 진행 검사](../../../tests/reconstruction_play.gd)의 `interior_*_film.png`에서 대화지와 물증, 인계 동작을 살피고 [수첩 재연](../../../tests/film_archive.gd)의 `rewatch_*_frame.png`과 비교한다. [초상 검사](../../../tests/portraits.gd)는 오토의 날개 끝, 오림선 범위, 화자 변경과 건너뛰기도 검사한다.
