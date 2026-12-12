# dlc 개발 기록

## 실행 구조

Godot 4.7.2, 기본 뷰포트 1600×900, GL Compatibility. [첫 사건](scenes/main.tscn)에서 시작한다. 1화 완료 화면에서 E를 누르면 기존 월드와 카메라를 해제하고 [도시](city/campaign.tscn)를 연다. 스태프롤 뒤에도 도시가 유지된다. 편집 위치는 [README](README.md)에서 확인한다.

- `case/game.gd`와 `case/investigation.gd`가 1화의 입력, 단서와 저장을 맡는다. 우표는 2+2+3+3+2장을 얻고 3+5+4장을 쓴다. 경험치 기준은 누적 30, 80, 100이다.
- `city/campaign.gd`가 대사, 장치, 이동, 복구와 엔딩을 진행한다. `city/field.gd`는 현장 조사 범위, 잔상, 와이어, 광원, 다리와 문의 충돌을 처리한다. 구역 번호는 우체국 0부터 의회 탑 6까지다.
- `city/record.gd`의 level은 마지막으로 복구한 화수다. 2~7화는 주민 증언과 단서 두 개에 각각 우표 2장, 경험치 20을 주고, 장치 해결로 4장과 40을 준다. 복구에는 구역 해결 기록, 우표 10장, 화수 × 100의 누적 경험치가 필요하다. 수집품은 총 15개, 추가 우표 17장이다.
- 원화와 아틀라스는 `art/`, `art/city/`, 필드 탐정은 `art/sd/detective/`에 있다. 캐릭터 장면에 4개 시트, 20프레임, 7개 동작 클립이 있다. 이전 비율의 탐정 동작 시트는 원본 보관용으로 남기고 내보내기에서 제외했다.
- 1화는 `user://postal_case_01.json`, 도시 진행은 같은 이름 뒤에 `.city`를 붙인 파일에 저장한다. 버전은 각각 1이다. 도시에서는 방문 구역과 해결 기록, 복구한 기능과 수집품을 복원한다. 이동 중의 좌표, 아직 정답에 닿지 않은 거울 각도, 사용 중인 잔상과 수첩의 임시 선택은 저장하지 않는다.

## 검증

프로젝트 루트에서 Godot 실행 파일 경로를 아래 godot 자리에 쓴다. 창 닫기와 오디오 테스트는 실제 경과 시간으로 실행한다.

```sh
godot --headless --import
godot --headless --script res://tests/movement_test.gd
godot --headless --script res://tests/case_test.gd
godot --headless --script res://tests/window_close.gd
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

- `playthrough`는 1화 전 구간을 직접 이동한다. `city_play`는 키 입력으로 노선도, 대사, 장치, 복구와 엔딩을 진행한다. 구역 안의 조사 지점 사이는 좌표를 옮긴다.
- `city_platforms`는 이동 능력을 부여한 뒤 우체국, 온실, 옥상, 수로의 실제 시작 지점에서 키 입력으로 발판을 통과한다. 30, 60, 90, 120 FPS에서 확인했다.
- `city_revisit`는 1화 완료 기록에서 도시로 넘어간다. 엔딩을 본 저장 상태를 구성한 뒤 승강기 이동, 금고, 15개 수집품, 단서 연결, 벤치, 재개와 초기화를 확인한다. 각 테스트는 별도 저장 경로를 쓴다.
- 렌더링 검사에서는 `--headless`를 빼고 `--audio-driver Dummy`를 쓴다. 진행 테스트 끝에 `-- --capture-dir=<기존 절대경로>`를 붙이면 실제 화면을 저장한다.

## 내보내기

`Windows Desktop`은 실행 파일에 리소스를 포함한다. 씬 필터로 첫 장면만 지정하면 스크립트에서 불러오는 도시가 빠지므로 전체 게임 리소스에서 테스트와 옛 동작 시트를 제외한다. 결과는 로컬 `exports/dlc.exe`다.

내장 팩은 프로젝트 밖의 빈 작업 폴더에 검사할 테스트 스크립트만 복사한 뒤 확인한다. Godot에 `--main-pack <실행 파일 절대경로> --headless --fixed-fps 60 --script <테스트 절대경로>`를 준다. 원본 프로젝트의 `--path`를 함께 지정하면 누락된 파일까지 원본에서 읽을 수 있다. 창 닫기 테스트에서는 `--fixed-fps`를 뺀다. [오디오 점검](DEBUG_HANDOFF.md)도 참고한다.

## 기획 이어가기

Antigravity CLI에서 동일 대화 하나를 유지한다. 최초 작업 환경에서는 로컬 Git 디렉터리의 `planning/conversation-id.txt`에서 식별자를 읽어 `--conversation`으로 지정한다. 식별자는 공개 저장소에 포함하지 않는다.
