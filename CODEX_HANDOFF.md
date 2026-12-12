# dlc 개발 기록

## 실행 구조

Godot 4.7.2, 기본 뷰포트 1600×900, GL Compatibility. [첫 사건](scenes/main.tscn)에서 시작한다. 1화 완료 화면에서 E를 누르면 기존 월드와 카메라를 해제하고 [도시](city/campaign.tscn)를 연다. 스태프롤 뒤에도 도시가 유지된다. 편집 위치는 [README](README.md)에서 확인한다.

- `case/game.gd`와 `case/investigation.gd`가 1화의 입력, 단서와 저장을 맡는다. 사건 단계는 현장 목표만 정한다. 단서 보상 배열은 Investigation에서 편집한다.
- `growth/state.gd`의 인스턴스가 1화에서 도시까지 XP, 우표, 업적, 투자, 연계, 냉각과 기록을 유지한다. [복원 설계](docs/restoration.md)의 표를 카탈로그와 함께 갱신한다. 게임 레벨은 누적 XP로만 정한다.
- `growth/Growth.tscn`은 양쪽 필드에서 공유한다. `Prototype`은 해상도와 동작 갱신을 맡고 `Visuals`는 광원, 행인, 구름, 기차와 효과를 맡는다. `Routes`의 Area0은 1화, Area1~7은 우체국부터 의회 탑까지다. `Visuals/Anchors`의 구역별 마커에서 메모와 증기, 선로를 배치한다.
- `city/campaign.gd`가 대사, 장치, 이동, 복구와 엔딩을 진행한다. `city/field.gd`는 현장 조사 범위, 잔상, 와이어, 광원, 다리와 문의 충돌을 처리한다. 구역 번호는 우체국 0부터 의회 탑 6까지다.
- `city/record.gd`의 level은 사건의 노선 진도다. 각 구역의 증언, 단서 두 개와 사건 해결을 마치면 무료 보고로 다음 구역이 열린다. 부엉이는 의회 탑을 마치고 광장에 들른 뒤 우체국 검수 작업대에서 수리한다.
- 원화와 아틀라스는 `art/`, `art/city/`, 필드 탐정은 `art/sd/detective/`에 있다. 캐릭터 장면에 4개 시트, 20프레임, 7개 동작 클립이 있다. 이전 비율의 탐정 동작 시트는 원본 보관용으로 남기고 내보내기에서 제외했다.
- 1화는 `user://postal_case_01.json`, 도시 진행은 같은 이름 뒤에 `.city`를 붙인 파일에 저장한다. 저장 포맷은 양쪽 모두 2다. 포맷 1을 읽을 때 기존 진행도와 수집품에 맞춰 사용 가능했던 기능과 보상을 계산한다. 잘못된 형식은 덮어쓰기 전에 복사본을 남긴다. 도시에서는 방문 구역과 해결 기록, 복구한 기능과 수집품을 복원한다. 이동 중의 좌표, 아직 정답에 닿지 않은 거울 각도, 사용 중인 잔상과 수첩의 임시 선택은 저장하지 않는다.

## 검증

프로젝트 루트에서 Godot 실행 파일 경로를 아래 godot 자리에 쓴다. 창 닫기와 오디오 테스트는 실제 경과 시간으로 실행한다.

```sh
godot --headless --import
godot --headless --script res://tests/movement_test.gd
godot --headless --script res://tests/case_test.gd
godot --headless --script res://tests/window_close.gd
godot --headless --fixed-fps 60 --script res://tests/growth_economy.gd
godot --headless --fixed-fps 60 --script res://tests/growth_loop.gd
godot --headless --fixed-fps 60 --script res://tests/growth_routes.gd
godot --headless --fixed-fps 60 --script res://growth/ui/test_workshop.gd
godot --headless --fixed-fps 60 --script res://growth/challenges/test_challenges.gd
godot --headless --fixed-fps 60 --script res://city/book/test_hud.gd
godot --headless --script res://city/book/test_book.gd
godot --headless --script res://city/machines/test_record.gd
godot --headless --fixed-fps 60 --script res://city/machines/test_devices.gd
godot --headless --script res://audio/city/test_soundscape.gd
godot --audio-driver Dummy --script res://tests/pixel_layer_test.gd
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd
godot --headless --fixed-fps 60 --script res://tests/city_play.gd
godot --headless --fixed-fps 60 --script res://tests/city_platforms.gd
godot --headless --fixed-fps 60 --script res://tests/city_revisit.gd
```

- `growth_economy`는 가격, 모든 레벨 경계, 보상과 명성을 검산한다. `growth_loop`는 첫 6장을 모두 쓰고 재접속한 뒤 긴급 균열까지 이용해 점프를 회복한다. 심문과 오답 보호를 지급한 별도 중앙역 상태에서 제보 취소 및 저장을 검사한다.
- `growth_routes`는 각 균열로 이동해 수거 입력을 검사한다. 배달 세 노선과 오버클럭은 키로 직접 플레이하며 냉각과 등급 경계 시점은 시간을 진행해 확인한다.
- `playthrough`는 1화 전 구간을 직접 이동한다. `city_play`는 도시의 조사 지점 사이를 좌표로 이동하고 필요한 기능을 구매한다. 대사, 장치, 사건 보고와 엔딩은 키로 진행한다.
- `city_platforms`는 이동 능력을 부여한 뒤 우체국, 온실, 옥상, 수로의 실제 시작 지점에서 키 입력으로 발판을 통과한다. 30, 60, 90, 120 FPS에서 확인했다.
- `city_revisit`는 1화 완료 기록에서 도시로 넘어간다. 엔딩을 본 저장 상태를 구성한 뒤 승강기 이동, 금고, 15개 수집품, 단서 연결, 벤치, 재개와 초기화를 확인한다. 각 테스트는 별도 저장 경로를 쓴다.
- 렌더링 검사에서는 `--headless`를 빼고 `--audio-driver Dummy`를 쓴다. 진행 테스트 끝에 `-- --capture-dir=<기존 절대경로>`를 붙이면 실제 화면을 저장한다.

## 내보내기

`Windows Desktop`은 실행 파일에 리소스를 포함한다. 씬 필터로 첫 장면만 지정하면 스크립트에서 불러오는 도시가 빠지므로 전체 게임 리소스에서 테스트와 옛 동작 시트를 제외한다. 결과는 로컬 `exports/dlc.exe`다.

내장 팩은 프로젝트 밖의 빈 작업 폴더에 검사할 테스트 스크립트만 복사한 뒤 확인한다. Godot에 `--main-pack <실행 파일 절대경로> --headless --fixed-fps 60 --script <테스트 절대경로>`를 준다. 원본 프로젝트의 `--path`를 함께 지정하면 누락된 파일까지 원본에서 읽을 수 있다. 창 닫기 테스트에서는 `--fixed-fps`를 뺀다. [오디오 점검](DEBUG_HANDOFF.md)도 참고한다.

## 기획 이어가기

Antigravity CLI에서 동일 대화 하나를 유지한다. 최초 작업 환경에서는 로컬 Git 디렉터리의 `planning/conversation-id.txt`에서 식별자를 읽어 `--conversation`으로 지정한다. 식별자는 공개 저장소에 포함하지 않는다.
