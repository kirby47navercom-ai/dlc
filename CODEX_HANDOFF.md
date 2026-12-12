# dlc 개발 기록

## 현재 상태

Godot 4.7.2 PC용 첫 사건 ‘공중에 뜬 배달 모자’를 처음부터 끝까지 플레이할 수 있다. 태엽 부엉이와 금색 케이프의 탐정이 하역 골목을 조사한다. 마을의 나머지 구역, 게임 전체 제목과 배후 인물은 정해지지 않았다.

## 편집 위치와 상태

[README](README.md)의 장면 편집 항목을 참고한다. `case/game.gd`는 입력과 사건 순서를, `case/investigation.gd`는 진행 상태 및 저장을, `scenes/world.gd`는 월드 연출을 맡는다. 원화는 `art/`, 스프라이트 영역은 `art/slices/`와 탐정의 SpriteFrames, 음원은 `audio/sound.tscn`에서 관리한다.

단서 보상은 쇠판, 턱끈, 송장, 발자국, 송장 판독 순서다. 우표는 2+2+3+3+2장을 얻고 3+5+4장을 쓴다. 추리 경험치 기준은 누적 30, 80, 100이다. 저장 파일은 `user://postal_case_01.json` 버전 1이다. 테스트마다 독립된 저장 경로를 쓴다.

## 검증

프로젝트 루트에서 다음 명령을 실행했다. 그래픽 검사에는 실제 렌더러가 필요하다.

```sh
godot --headless --import
godot --headless --script res://tests/movement_test.gd
godot --headless --script res://tests/case_test.gd
godot --headless --script res://tests/window_close.gd
godot --audio-driver Dummy --script res://tests/pixel_layer_test.gd
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd
godot --audio-driver Dummy --fixed-fps 60 --script res://tests/playthrough.gd
```

좌우 이동, 조작 봉인, 상자와 차양 점프, 배수구 조사, 세 단계 복원, 오답과 재시도, 저장 후 재진입, 압력 레버와 철문, 엔딩과 재시작이 통과했다. Windows x86_64로 내보낸 파일을 실행했다. 해당 파일의 내장 팩을 Godot의 `--main-pack` 옵션으로 불러와 진행과 창 닫기를 재검증했다. `--quit-after`로 오디오 재생 중 강제 종료할 때의 경고는 [종료 검증 기록](DEBUG_HANDOFF.md)에 남겼다. 실제 플레이 난이도와 다른 운영체제는 미검증이다.

## 기획 이어가기

Antigravity CLI의 같은 대화 하나만 쓴다. 최초 작업 환경에서는 로컬 Git 디렉터리의 `planning/conversation-id.txt`에서 식별자를 읽어 `--conversation`으로 지정한다. 다른 작업 환경에서 식별자가 없다면 먼저 사용자에게 확인한다. 다음 구역을 확정하기 전에 첫 사건의 이동과 추리 난이도에 관한 피드백을 받는다.
