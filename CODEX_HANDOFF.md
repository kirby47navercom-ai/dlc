# dlc 개발 기록

## 현재 범위

Godot 4.7.2 기반의 PC 가로 화면 2D 탐정 게임이에요. 탐정은 좌우로 직접 이동해요. 추리를 통해 게임의 조작과 기능을 되찾고, 도트로 보이는 세계를 점차 원래 선화로 복원해요.

현재는 공통 기술을 확인하는 단계예요. 첫 사건과 조력자, 복구 순서, 탐정의 의상과 애니메이션 방식은 시안 선택을 기다리고 있어요. 캐릭터 그림과 배경이 아직 없어서 플레이 화면에는 아무것도 나타나지 않아요.

## 에디터에서 수정하는 곳

- `scenes/main.tscn`의 `World` 아래에 거리의 충돌 경계와 탐정의 시작 위치가 있어요.
- `actors/detective.tscn`에서 발밑을 기준으로 `Body`의 충돌 모양과 `Art`의 자식 노드를 배치해요. 루트 인스펙터에서 이동 입력과 속도를 바꿀 수 있어요.
- `scenes/effects/pixel_layer.tscn`의 `Resolution`에서 머티리얼의 `Block Size`를 조절해요. 1이면 원래 해상도예요. 텍스트는 이 효과 위의 별도 레이어에 두면 읽기 쉬워요.

## 검증

프로젝트 루트에서 다음 명령으로 확인했어요. 마지막 테스트는 그래픽 출력이 필요해요.

```sh
godot --headless --import
godot --headless --quit-after 15
godot --headless --script res://tests/movement_test.gd
godot --audio-driver Dummy --script res://tests/pixel_layer_test.gd
```

이동, 바라보는 방향, 정지, 바닥 충돌, 도트 크기별 색상 구간 수와 원본 복원을 확인했어요. 실제 플레이와 사건 진행은 아직 검증할 수 없어요.

## 기획 이어가기

Antigravity CLI의 기존 대화 한 개를 유지해요. 최초 작업 환경의 로컬 Git 디렉터리 아래 `planning/conversation-id.txt`에서 식별자를 읽어 `--conversation`으로 지정해요. 다른 작업 환경에서 식별자가 없다면 먼저 사용자에게 확인해요. 시안을 고르면 첫 사건을 구현하고 실제 화면과 진행 경로를 검증해요.
