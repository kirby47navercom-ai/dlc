# 노라와 오토의 짧은 장면

[현장 동작](../motion/README.md), [기계와 소품](../motion/props/README.md), 이야기 전용 필름은 서로 다른 시트를 쓴다. 아래 세 장면은 같은 인물의 원화를 양 끝에 지정하고 흰 바탕에 카메라를 고정해 ComfyUI에서 만들었다. 배경, 편지와 활자, 화면 전환, 빛과 소리는 Godot이 재생한다.

| 장면 | 입력 그림과 ComfyUI API 그래프 | 시드 | 사용한 그림 | Godot에서 바꾸는 곳 |
| --- | --- | ---: | --- | --- |
| 해답을 알아챈 노라 | [원화](story/input/gaze.png) · [gaze](story/gaze.json) | 3819231 | 4~27번에서 위아래 32px씩 자른 1152×448, 24장 | [Insight](../../interface/insight/Insight.tscn)의 `duration`, `exposures`, `left_at`, `right_at` |
| 기록을 읽는 두 사람 | [원화](story/input/notes.png) · [notes](story/notes.json) | 26121253 | 1~55번 중 홀수만 336×336으로 줄인 28장 | [Book](../../city/book/Book.tscn)의 `Notes/Record/Marginalia/Reading`과 `reading_fps` |
| 우체국에서의 재회 | [원화](story/input/duet.png) · [duet](story/duet.json) | 261371 | 1~72번, 960×544를 24장씩 세 시트에 나눔 | [Reunion](../../city/story/Reunion.tscn)의 `sheets`, `listening`, `fps`, `dissolve` |

## 재생

노라의 대화 원화와 같은 선, 머리끈, 눈과 옷깃을 기준으로 해결 컷과 재회를 그렸다. 수첩에 그린 SD 두 사람은 필드와 같은 비율을 유지한다. 해결 컷은 `Insight`의 셰이더 재질에서 `eye_anchor`로 가까운 눈의 원화 좌표를, `focus`로 화면 좌표를, `enlargement`로 배율을 조절한다. 재회 영상을 바꾸면 흰 스카프 아래 끝과 태엽 열쇠 두 구멍의 분리 범위도 [변환기](story/pack.cjs)에서 조절한다.

해결 연출은 화면 가운데를 가로지르는 띠 안에서만 재생한다. 1.18초짜리 완성본에서 왼쪽 ‘해’는 약 0.34초, 오른쪽 ‘결’은 약 0.54초에 찍힌다. [해](../../interface/insight/hae.svg)와 [결](../../interface/insight/gyeol.svg)은 글자마다 판과 소리가 따로 있다. 원화가 한 장인 단계에서는 인쇄 시간을 따로 쓴다. [연출 검사](../../tests/insight.gd)는 중간 추리와 사건 해결, 끊기와 재진입을 구분한다.

수첩의 삽화는 마지막 동작 단계에서 오토가 움직일 때 초당 12장으로 재생한다. 재회는 노라의 질문과 오토의 대답에 맞춰 [재생 구간](../../city/story/reunion.gd)을 바꾼다. 재생 도중 대사를 넘겨도 필드의 발 위치와 이동 상태는 남는다.

## 그림을 교체하려면

1. 세 원본 PNG를 ComfyUI 입력 폴더에 넣는다. 그래프에서 6, 11, 13, 121번 노드의 모델과 114번 입력 파일을 확인한다. 모델과 실행 환경에 따라 같은 시드에서도 결과가 달라질 수 있다.
2. API 요청에는 각 JSON을 `prompt`로 사용한다. 91~93번 노드가 만드는 24fps 영상과 번호가 붙은 PNG 중 PNG를 편집에 쓴다. 첫 파일 이름은 `f_00001_.png`다.
3. 프로젝트의 `docs/art/story/output/` 아래에 `gaze`, `notes`, `duet` 폴더를 두고 각 장면의 PNG를 넣는다. Node.js와 FFmpeg가 설치된 환경에서 프로젝트 루트에서 실행한다.

```powershell
node docs/art/story/pack.cjs gaze notes duet
```

[변환기](story/pack.cjs)는 시트 다섯 장과 비교용 이미지, 제거한 배경의 픽셀 수를 `docs/art/story/packed/`에 쓴다. 머리카락 사이와 날개 안쪽은 원화에 따라 마스크 범위가 달라진다. 비교 이미지의 짙은 바탕에서 눈·리본·깃털이 잘리거나 흰 잔상이 남지 않는지 보고 [게임 원본](../../art/story)에 적용한다.
