# 현장 재구성 필름

[대화 원화](../expressions.md)를 기준으로 인물과 의상을 맞춘 뒤 각 장면의 첫 포즈를 이미지 생성기로 그렸다. 같은 포즈를 양 끝에 놓고 ComfyUI Portable에서 카메라와 흰 배경을 고정해 움직임을 만들었다. 현장과 수첩 속 SD는 [별도 동작](../../motion/README.md)을 쓴다.

[수사와 관측의 연결](../../reconstruction.md)에서 각 필름을 여는 기록과 두 감각을 확인한다. 수첩에서 입증한 기록을 고르고 `L`을 누르면 다시 본다. 후반 필름을 바꿨다면 [마지막 세 장면](../story.md)도 함께 대조한다.

![온실의 노라와 오토](../../reconstruction/flower.webp)

## 교체할 때

- [현장](../../../reconstruction/files) 리소스의 `film`은 장면별 시트, `focus_line`은 마지막 대화에서 재생을 시작하는 줄이다. 첫 줄이 0이며, 반론에 답하는 대화는 자동으로 앞에 붙는다.
- [현장 씬](../../../reconstruction/Reconstruction.tscn)의 `Field/Still`에서 종이 크기와 위치, 초당 재생 장수, 기울기와 잉크가 드러나는 시간을 조절한다. 인물마다 첫 프레임 기준을 고정한다. 896×512 원본 73장 중 1~71번 홀수 프레임을 640×366으로 줄여 가로 6칸, 세로 6칸에 담는다.
- 같은 씬의 `FilmLoader`에서 `Dwell`을 조절한다. 기본값은 0.08초다. 수첩을 넘기다 멈추면 [선택한 현장의 그림](../../../reconstruction/film_loader.gd)만 미리 읽는다. 재연을 마친 기록은 인물 필름도 함께 준비한다. 처음 수사하는 현장에서는 가설을 고를 때 인물 필름을 읽는다. 다른 기록을 선택하거나 수첩을 닫으면 이전 그림을 놓아준다.
- [대화 씬](../../../interface/hud.tscn)에서 `Screen/Talk/Owl`은 움직일 때도 같은 크기다. 원본 768×576에서 736×544 영역을 고정해 자르고 460×340씩 7×4칸을 쓴다. 대화창 자체를 잃으면 초상도 사라진다. 동작을 복원하면 1장, 4장, 7장, 14장, 28장으로 늘어난다. 필드 부엉이와 수집품 그림은 이 필름을 공유하지 않는다.
- [소품](../../../art/inquiry/reels)은 39장 중 홀수 프레임을 288×288씩 5×4칸에 담는다. 움직임과 재생 구간은 [현장 소품](../../../reconstruction/rooms/prop.gd)에서 확인한다.

| 지역 또는 인물 | 첫 포즈 | ComfyUI API 그래프 | 게임 시트 |
| --- | --- | --- | --- |
| 마르코와 회중시계 | [PNG](input/actor0.png) | [actor0](graphs/actor0.json) | [pause](../../../art/inquiry/portraits/pause.webp) |
| 그레타와 수리 쪽지 | [PNG](input/actor1.png) | [actor1](graphs/actor1.json) | [replace](../../../art/inquiry/portraits/replace.webp) |
| 클라라의 손등 | [PNG](input/actor2.png) | [actor2](graphs/actor2.json) | [cups](../../../art/inquiry/portraits/cups.webp) |
| 노라와 소리 나팔 | [PNG](input/actor3.png) | [actor3](graphs/actor3.json) | [flower](../../../art/inquiry/portraits/flower.webp) |
| 첫 줄을 남긴 노라 | [PNG](input/actor4.png) | [actor4](graphs/actor4.json) | [punch](../../../art/inquiry/portraits/punch.webp) |
| 레오와 정정판 | [PNG](input/actor5.png) | [actor5](graphs/actor5.json) | [paper](../../../art/inquiry/portraits/paper.webp) |
| 토비가 펀치를 건네는 동작 | [준비](input/guard.png) · [꺼냄](input/offer.png) · [맞잡음](input/contact.png) · [받음](input/receive.png) | [대기](graphs/wait.json) · [꺼내기](graphs/draw.json) · [내밀기](graphs/extend.json) · [놓기](graphs/release.json) | [필드 SD](../../../art/inquiry/field/boots.webp) |
| 노라의 오른쪽 어깨 | [PNG](input/actor7.png) | [actor7](graphs/actor7.json) | [wing](../../../art/inquiry/portraits/wing.webp) |
| 베르너와 청원서 | [PNG](input/actor8.png) | [actor8](graphs/actor8.json) | [consent](../../../art/inquiry/portraits/consent.webp) |
| 오토의 대답 | [PNG](input/ottoTalk.png) | [ottoTalk](graphs/ottoTalk.json) | [otto](../../../art/dialogue/otto.webp) |
| 나팔 | [PNG](input/obj_horn.png) | [obj_horn](graphs/obj_horn.json) | [horn](../../../art/inquiry/reels/horn.webp) |
| 수조 | [PNG](input/obj_tank.png) | [obj_tank](graphs/obj_tank.json) | [tank](../../../art/inquiry/reels/tank.webp) |
| 저울 | [PNG](input/obj_meter.png) | [obj_meter](graphs/obj_meter.json) | [meter](../../../art/inquiry/reels/meter.webp) |
| 렌즈 | [PNG](input/obj_lens.png) | [obj_lens](graphs/obj_lens.json) | [lens](../../../art/inquiry/reels/lens.webp) |
| 수레 | [PNG](input/obj_cart.png) | [obj_cart](graphs/obj_cart.json) | [cart](../../../art/inquiry/reels/cart.webp) |
| 영사기 | [PNG](input/obj_film.png) | [obj_film](graphs/obj_film.json) | [film](../../../art/inquiry/reels/film.webp) |
| 펀치 | [PNG](input/obj_punch.png) | [obj_punch](graphs/obj_punch.json) | [punch](../../../art/inquiry/reels/punch.webp) |
| 해와 구름 | [PNG](input/obj_sun.png) | [obj_sun](graphs/obj_sun.json) | [sun](../../../art/inquiry/reels/sun.webp) |

## 침수 격실의 펀치

[침수 격실](../../../reconstruction/rooms/boots.tscn)의 `WitnessPlace/Exchange`에서 프레임을 바꿔 두 사람과 펀치를 확인한다. 59번이 손이 만나는 순간이다. 노라의 발 위치는 자식 마커 `Nora`에 맞춘다. [대화 모션](../../../interface/keepsake/motion.gd)의 `exchange_y`가 이때만 대화지를 올린다. 대사 줄을 넘기면 직전 동작의 끝 자세부터 잇고, 수첩 재연에서는 같은 동작을 다시 본다.

[원화 기록](exchange-keys.json)의 네 자세를 양 끝에 써서 896×512, 39장씩 네 구간을 만들었다. `wait`, `draw`, `extend`, `release`의 홀수 장을 골라 양 끝은 정확한 원화로 맞춘 다음 448×256씩 8×10칸에 담는다. 흰 바탕을 걷고 필드의 테두리를 그대로 쓴다. [동작 검사](../../../tests/exchange.gd)는 게임의 동작 복원 단계에 따라 각 구간에서 보이는 1·5·6·11·20장과 대화 중단을 확인한다.

## 원본을 다시 시트로 묶기

1. 필요한 PNG만 ComfyUI 입력 폴더에 둔다. 그래프는 API의 `prompt`에 쓰는 JSON이다. 모델, 시드, 첫 포즈와 끝 포즈를 확인한다. 동일한 설정이라도 환경에 따라 결과는 달라질 수 있다.
2. 각 그래프에서 만든 PNG 묶음을 입력 폴더와 분리한다. 예를 들어 `clips/actor0/f_00001_.png`부터 순서대로 두고 비어 있는 별도 폴더로 내보낸다. 영상을 다시 압축해서 쓰지 않는다.
3. Node.js와 FFmpeg를 사용할 수 있는 곳에서 아래와 같이 [변환기](pack.cjs)를 실행한다. 마지막 인수는 필요한 장면만 남겨도 된다. 출력은 직접 확인한 후 게임 시트 경로에 옮긴다.

```powershell
node docs/art/inquiry/pack.cjs clips packed actor0 actor1 actor2 actor3 actor4 actor5 exchange actor7 actor8 ottoTalk obj_horn obj_tank obj_meter obj_lens obj_cart obj_film obj_punch obj_sun
```

[현장 진행 검사](../../../tests/reconstruction_play.gd)의 `interior_*_film.png`에서 대화지와 필름의 인물, 시선, 의상과 소품 방향을 확인한다. [초상 검사](../../../tests/portraits.gd)는 오토의 날개 끝, 오림선 범위, 화자 변경과 건너뛰기도 검사한다.
