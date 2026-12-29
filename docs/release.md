# Windows 배포 준비

현재 배포 단위는 Windows x86-64용 `dlc-windows-x64.zip`이다. 정식 게임명이 정해질 때까지 실행 파일, 창 제목과 기존 저장 경로에는 `dlc`를 유지한다. [내보내기 설정](../export_presets.cfg)에서 PCK를 실행 파일에 넣고 코드 서명은 꺼 두었다. 스토어 업로드, 심사와 클라이언트 검증은 별도 단계다.

## 로컬 검증

입력 전환, 저장, 구역 이동과 그래픽 메모리 비교 절차는 [Windows 성능과 반복 실행 기록](performance.md)에 있다. 재현 전에 [저장과 입력 중단 재현](../DEBUG_HANDOFF.md)의 전용 프로필을 준비한다.

- 빌드마다 여섯 칸을 먼저 채운다. 한 칸을 덮어쓰면서 다른 칸을 누르고, 다음에는 뒤로 가거나 창을 닫는다. 자동 기록과 첫 칸은 같은 진행이어야 하고, 각 백업은 해당 칸의 직전 진행이어야 한다. 취소한 칸은 본 파일과 백업 모두 그대로여야 한다.
- 15·30 FPS에서 노선도 선택에 쓴 방향을 떼고 승차 직후 새 방향을 누른다. 도착 전 놓기, 계속 누르기, 도중 일시정지를 구분한다. [불러온 첫 화면](../tests/reload_motion.gd)의 대기 시간과 첫 이동, [구역 이동](../tests/scene_soak.gd)의 가장 긴 프레임을 따로 기록한다.
- 장시간 검사에서는 화면을 켠 상태에서 가만히 둔 실행을 대조군으로 둔다. 같은 거리와 메뉴에 돌아왔을 때의 프로세스 전용 메모리, 작업 집합, 핸들 수, GPU 메모리를 각각 기록한다. 검사 프로세스가 정상 종료돼도 마지막 결과 줄에 요청한 반복 횟수가 없으면 완료로 세지 않는다.

PowerShell 7.2 이상을 사용한다. 소스 검사는 Godot 4.7.2에서, Windows 빌드는 Godot 4.8 정식판과 같은 버전의 Windows x64 내보내기 템플릿으로 진행한다. 엔진을 바꾸면 이미지 가져오기 설정이 다시 기록될 수 있다. 빌드용 폴더를 따로 두고 같은 커밋을 사용한다. 각 폴더에서 사용하는 엔진을 `-Godot`에 지정한다. 아래 `godot`은 해당 폴더에서 쓸 실행 파일을 가리킨다.

```powershell
./tests/full_check.ps1 -Godot godot
./tests/windows_release.ps1 -Godot godot
```

- [전체 검사](../tests/full_check.ps1)는 [검사 목록](../tests/checks.psd1)의 진행·저장·표현 테스트, 동작 속도별 재검사와 GL 렌더링을 수행한다. [프로젝트 검수 절차](../AGENTS.md)의 대화 설정은 원래 작업 환경에만 있다. 대사 검수에 실패하면 전체 검사는 미완료로 표시된다. 패드로 언어를 바꿀 때 키 그림 사이에 따로 인쇄되는 짧은 문구는 [부분 문구](../interface/language/fragments.tres)도 확인한다.
- 영어 대사 검수는 `./tests/review_dialogue.ps1 -Godot godot -English`로 따로 실행한다. 같은 Antigravity 대화에 장면별 원문과 번역을 함께 보내므로 전체 검사와 순서대로 실행한다. [영어 감수 기준](../tests/dialogue_review_en.txt)에 따라 제안을 검토하고, 증언과 반박·시간·장소가 일치하는지 확인한다. 적용 후에는 [실제 글꼴 배치](../tests/reading.gd), [오답 안내와 강조 표시](../tests/localization.gd), [제보 18건](../growth/challenges/test_challenges.gd)과 [영어 완주](../tests/english_campaign.gd)를 확인한다.
- 두 검사에서 [화면 검사 순서](../tests/render_pass.ps1)를 공유한다. 검사용 창이 바뀌면 누르고 있던 방향키가 풀릴 수 있어 실제 렌더링과 배포본 첫 실행은 차례로 진행한다. 창을 쓰지 않는 검사는 독립적으로 실행한다. 렌더링 창은 같은 세션의 보이지 않는 데스크톱 `dlc_checks`에 열린다. GPU로 그리지만 사용자 화면에 나타나거나 포커스와 입력을 가져가지 않고, 소리는 `Dummy` 드라이버로 끈다.
- [Windows 빌드](../tests/windows_release.ps1)는 임시 폴더에 내보낸 뒤 원본 프로젝트 밖에서 실행 파일에 포함된 자료로 같은 기본 테스트와 GL 검사를 돌린다. 테스트용 사용자 프로필을 따로 쓴다. 마지막에는 [핸들 검사](../tests/windows_handles.ps1)가 실행 파일 자체를 열고 시작한 프로세스의 `dlc` 창에만 닫기 요청을 보낸다. 실제 출력 경로, 핸들 증가와 정상 종료를 모두 확인한 뒤 ZIP을 만든다.
- 이미 만든 파일은 `./tests/windows_handles.ps1 -Game ./exports/dlc.exe -Seconds 60`으로 다시 검사한다. 별도의 임시 폴더에 실행 기록 `windows.log`와 초별 핸들 수 `handles.txt`를 남긴다. 기본 검사에서는 ANGLE을 사용했는지 확인한다. 지원하지 않는 PC에서 다른 경로로 실행됐다면 그 PC의 결과를 별도로 기록한다. [비교 방법과 실패 기준](../DEBUG_HANDOFF.md#windows-화면-표시와-핸들-증가)을 참고한다.
- [시작과 취소](../tests/title_boot.gd), [창 크기와 전체 화면](../tests/front_display.gd), [메뉴 입력](../tests/front_end.gd), [저장 실패와 재시도](../tests/menu_recovery.gd), [메뉴에서 시작하는 완주](../tests/front_campaign.gd)를 확인한다. `front_*.png`에서 새 게임과 이어하기, 조작 안내, 설정, 저장, 확인창과 일시정지를 비교한다.
- [언어 전환](../tests/language_menu.gd)의 `language_*.png`에서 한영 메뉴, 저장 칸과 글자 크기를 대조한다. [영문 진행](../tests/english_campaign.gd)과 [패드 진행](../tests/gamepad_campaign.gd)은 실제 사건 경로를 입력 이벤트로 따라간다. 실물 패드의 버튼 배열, 스틱 쏠림, 연결 해제와 재연결은 출시 대상 기기에서 따로 확인한다.
- [배치 비교](../tests/pack_layout.gd)는 작업 폴더와 Windows 실행 파일에서 같은 장면을 각각 연다. 겹쳐 넣은 장면까지 `Control`의 네 방향 여백과 앵커, 회전 기준점을 대조한다. 수첩의 제보지와 친전은 [실제 수첩 검사](../tests/enclosure.gd)에서도 펼친 종이의 네 모서리가 모두 오른쪽 지면 안에 있는지 확인한다.
- [ZIP 생성](../tests/windows_archive.ps1)은 `dlc.exe`, `Godot-LICENSE.txt`, `Font-LICENSES.txt`를 파일 단위로 압축한다. 파일이 없거나 비어 있거나 중복되거나 다른 항목이 섞이면 중단한다. 압축 안의 각 파일과 복사한 ZIP의 SHA-256이 원본과 일치해야 로컬 `exports/`에 결과가 남는다. 배포 후보에는 [글꼴 다섯 종의 고지](../interface/type/README.md)를 유지한다. 개발 문서, 영상 원본, 테스트 코드는 게임에 넣지 않는다.
- [도보 완주](../tests/campaign_continuity.gd)와 [전차 완주](../tests/campaign_tram.gd)는 첫 의뢰부터 마지막 수리까지 진행한다. [중간 저장 완주](../tests/campaign_resume.gd)는 토비의 두 번째 질문에서 한 번, 물증 입증 직후 다섯 번, 사건 보고 직후 다섯 번 이어서 진행한다. 두 번째 질문의 선택 위치가 남고 답을 확정하기 전에 보상을 받지 않는지 확인한다. 구역 입구에서 다시 출발할 때 수사 기록과 투자, 우표와 경험치가 그대로인지 대조한다. 세 경로 모두 마지막 수리 직후와 결말을 본 뒤에 다시 시작해 크레딧이 한 번만 나오는지 확인한다. [고층 이동](../tests/upper_routes.gd)은 15개의 기록을 수집한 다음 최신 저장본에서 같은 자료가 돌아오는지 점검한다.
- [후처리 검사](../tests/optics.gd)의 `optics_*.png` 22장을 [장면별 기준](../VISUAL_DESIGN.md)과 대조한다. 일시정지와 역재생, 빛과 움직임을 줄인 상태에서 인물과 단서가 가려지지 않는지 확인한다. 검열 전후와 복원 중인 거리는 [현장 연출 검사](../tests/field_effects.gd)의 `fx_*.png`에서 비교한다.
- 로컬의 `exports/dlc-optics.mp4`는 검열 전후부터 온실·주조소·수로를 지나 잔상과 회상으로 이어지는 약 53초짜리 플레이 영상이다. 16초에 중앙역 잔상, 22초에 회중시계, 26초에 토비의 인계, 39초에 수로에서 열린 과거, 48초에 문턱이 나온다. 후반 단서가 포함된다.
- `exports/dlc-evidence.mp4`는 후처리를 추가하기 전 수첩에서 재연한 아홉 현장을 담은 약 39초짜리 영상이다. 첫 장면에서 청원서와 도장만 보이는지 확인한다. 10~22초에는 대화지가 올라가고 필드에서 토비가 노라에게 펀치를 건넨다. 후반 단서와 대사가 나온다.
- [현재 재연 원화와 ComfyUI 그래프](art/inquiry/README.md)로 물증 여덟 점과 펀치 인계 동작을 편집한다. [첫 조사](../tests/reconstruction_walk.gd)와 [수첩 재연](../tests/film_archive.gd)의 캡처를 대조한다. [인계 검사](../tests/exchange.gd)는 동작 복원 다섯 단계에서 손이 맞닿는 자세와 대화를 중단한 뒤의 복귀를 확인한다.
- `exports/dlc-comfyui-motion.zip`과 `exports/dlc-aerial-motion.zip`은 필드 동작 원본이다. `exports/dlc-dialogue-and-cinematics.zip`은 대화·해결·재회·마지막 필름의 편집용 묶음이다. 내부의 `README.txt`와 `files.csv`에서 제작 방법과 파일별 SHA-256을 확인한다. 이 묶음의 `actor0`~`actor8`은 교체 전 재연 삽화다. 예전 검사 영상 `dlc-inquiry.mp4`와 `dlc-glasshouse.mp4`에도 교체 전 장면이 나온다. 편집용 묶음과 검사 영상은 설치 빌드에서 제외한다.

## 저장과 업데이트

메뉴와 현장을 점검할 때는 빈 프로필에서 **조작 안내 → 조작 연습**을 마친 뒤 불러오기가 계속 비활성인지 확인한다. 첫 사건에서 대조하려고 누른 키를 다른 창에서 놓고 돌아온다. 자동 일시정지 설정과 관계없이 증거가 제출되지 않아야 한다. `practice_*.png` 18장과 `recall_*.png` 5장에서 한영 버튼과 큰 글씨가 종이 안에 들어오는지 확인한다.

[검사 목록](../tests/checks.psd1)에는 기본 검사 117종과 실제 렌더링 54종이 있다. 30·144 FPS에서는 [구역 전환 직후의 입력](../tests/district_switch.gd)만 각각 한 번 더 확인한다. 기본 검사 가운데 4종은 실제 경과 시간으로 실행한다. 필수 캡처 773장에는 수첩의 전표와 결재인, 회중시계 앞뒷면, 한영 글자 크기와 와이드 화면 검사가 포함된다. [거리 복귀와 메뉴 이동](../tests/field_comfort.gd)은 내보낸 게임에서도 실행한다. 일곱 구역에서 평지에 서 있을 때와 걷거나 달릴 때 저장하고 위치와 방향, 추적하던 단서를 확인한다. [전환 중 창 닫기](../tests/reload_safety.gd)는 빠른 불러오기를 확정한 뒤 이전 장면의 진행이 새 저장을 덮는지 점검한다. 구역을 옮긴 뒤에는 이전 위치를 쓰지 않아야 한다. 수첩과 노선도에서 사건 기록으로 들어갔다가 돌아올 때와 작업대에서 선행 부품을 찾고 돌아올 때도 선택이 맞는지 살핀다.

마우스는 [첫 거리](../tests/field_pointer.gd), [지붕](../tests/upper_pointer.gd), [현장 재연](../tests/room_pointer.gd) 순으로 확인한다. 첫 골목에서 바닥을 클릭하거나 드래그하고 이동 키 안내를 눌러도 위치가 유지돼야 한다. 지붕에서는 힘 모으기·도약·대시 안내를 눌러도 움직이지 않는지 확인한다. 키보드나 패드로 뛰어올라 공중에서 T 표시를 클릭하면 발판이 바뀐다. 착지 뒤 화면을 한 번 그리면 직전 발판 안내가 사라져야 한다. `mouse_*.png`에서 첫 동작과 조작 안내, 클릭할 수 있는 키 그림을 대조한다.

[확인창 검사](../tests/quick_slots.gd)는 저장과 불러오기에서 4번 슬롯과 확인 버튼이 겹치는 위치를 두 번 누른다. 연속 클릭 뒤 취소에만 초록색 띠가 보이고 기록은 바뀌지 않아야 한다. 포인터를 그대로 두고 좌우 키를 눌러 띠가 실제 선택한 쪽으로 옮겨 가는지 확인한다. `confirm_*.png` 4장에서 대상 기록의 장과 장소, 날짜, 백업 여부와 경고가 잘리지 않는지 대조한다.

두 언어에서 [첫 복원 제안](../tests/localization.gd)의 부품명과 구매 화면을 맞춰 본다. 오토의 대답을 끝까지 듣거나 건너뛴 뒤 작업대로 돌아왔을 때 [열차가 종이 위를 지나는지](../tests/graphic_previews.gd) 확인한다. [거리 대화](../tests/street_beats.gd)는 `streetbeat_*` 20장에서 주민 얼굴, 수첩 단추와 대사 위치를 대조한다. 수로에서 가족 기록을 읽은 뒤 음악과 환경음이 끊기지 않고 원래 음량으로 돌아와야 한다.

Windows에서 [저장 파일 잠금 검사](../tests/windows_slot_locks.ps1)를 따로 실행할 수 있다. 임시 폴더의 자동 저장, 빠른 저장, 수동 저장과 설정 파일을 사용한다. 주 기록, 백업과 쓰기 중인 임시 파일이 잠겼을 때 기존 두 기록이 보존돼야 한다. 자동 저장 실패 시 수동 칸은 유지된다. 수동 칸에만 쓰지 못하면 최신 진행이 자동 저장에 남는다. 잠금을 풀고 다시 저장한 뒤 두 칸의 실제 내용을 대조한다.

```powershell
./tests/windows_slot_locks.ps1 -Godot godot
./tests/windows_slot_locks.ps1 -Godot godot -Pack ./exports/dlc.exe
```

Windows 기본 경로는 `%APPDATA%\Godot\app_userdata\dlc\`이다. [프로젝트 설정](../project.godot)의 `config/custom_user_dir_name`에 고정했으므로 정식 이름으로 바꿔도 같은 폴더를 쓴다. 다음 파일을 구별한다.

| 파일 | 용도 |
| --- | --- |
| `auto.json` | 첫 골목과 도시를 함께 담은 자동 기록. 이어하기가 여는 칸이다. |
| `manual_01.json` ~ `manual_06.json` | 개별 수동 기록. 새 게임과 자동 저장이 덮어쓰지 않는다. |
| `quick.json` | F5로 갱신하는 빠른 기록. 새 게임을 시작해도 유지된다. |
| `preferences.json` | 해당 PC의 화면·소리·플레이 설정, 키 배치, 언어와 대사 글자 크기 |
| `.bak` | 직전 정상본. 해당 칸의 본 파일과 함께 보관한다. |
| `.tmp`, `.bak.tmp`, `.invalid-*`, `.deleting-*` | 임시 파일과 따로 보관한 손상본. 진행 기록으로 읽지 않는다. |

기존 `user://postal_case_01.json`과 `user://postal_case_01.json.city`의 포맷 1과 2를 지원한다. 새 자동 기록이 없으면 이전 기록을 조회한다. 이어하기를 선택하면 원본을 지우지 않고 `auto.json`을 만든다. 이전 골목의 X 좌표를 읽으면 원래 두 지점 사이의 위치를 새 거리에 대응시킨다. 도시의 구형 기록에 위치가 없으면 구역 입구에서 재개한다. 첫 골목의 `facing`도 선택 항목이다. 값이 없으면 오른쪽을 본다. 수사 수첩이 없던 저장에서는 이미 보고한 사건까지 입증한 것으로 이어 받는다. 보상을 다시 지급하지 않는다. 진행 중인 실험과 가설, 정정 메모도 새 저장본으로 확인한다. [재연 현장](reconstruction.md)의 장치 조작 도중과 결과를 막 확인한 시점, 마지막 세 필름의 인화 전후와 읽기 전후도 나누어 확인한다.

깨끗한 사용자 계정으로 처음 실행하고 이전 빌드의 테스트용 기록으로 업데이트한다. 작업대에서 구매 직후 종료, 사건 보고 전후, 수리 직후와 크레딧 이후를 비교한다. 같은 PC에서 계정을 바꾸는 경우와 서로 다른 PC에서 진행이 엇갈리는 경우를 함께 확인한다. 실제 사용자 저장은 검증에 쓰지 않는다.

## Steam

1. 테스트용 브랜치에 올릴 때 실제 배포 파일 세 개와 Windows 시작 파일 `dlc.exe`의 상대 경로를 확인한다. [SteamPipe 빌드 및 실행 설정](https://partner.steamgames.com/doc/sdk/uploading)을 따라 설치한 뒤 새 설치와 패치 경로 각각에서 실행한다.
2. [콘텐츠 설문](https://partner.steamgames.com/doc/gettingstarted/contentsurvey)에는 플레이어에게 보이는 사전 제작 원화와 애니메이션, 대사 제작 과정에 사용한 AI 도구를 실제 사용 내용에 맞춰 기재한다. 이 빌드는 플레이 중 생성 서비스에 접속하지 않는다. [인물](motion/README.md), [장치](motion/props/README.md), [이야기 연출](art/story.md) 제작 기록과 원화·모델·음원·폰트의 사용 조건을 출시 전에 대조한다.
3. [Steam Cloud](https://partner.steamgames.com/doc/features/cloud)를 쓰기로 하면 저장 위치와 계정별 경로를 먼저 검증한다. 자동·수동·빠른 기록과 복구용 백업을 구분하고 PC별 설정과 임시 쓰기 파일, 손상본을 동기화에서 제외한다.
4. [스토어 페이지 및 빌드 검토 안내](https://partner.steamgames.com/doc/store/review_process)에 맞춰 실제 지원 언어, 실행 방법과 소개 화면의 일치를 확인한다.

## STOVE

1. [빌드 등록 안내](https://developers.onstove.com/docs/stove-studio/release/build)에 따라 테스트 환경의 게임 빌드를 준비한다. [실행 설정](https://developers.onstove.com/docs/stove-studio/release/build/run-options)에서 `dlc.exe`와 가로 화면을 설정하고 런처로 설치·실행·종료·업데이트를 확인한다.
2. 계정·인증·플랫폼 기능의 적용 범위는 대상 상품에 맞춰 [PCSDK 연동 안내](https://developers.onstove.com/docs/stove-studio/integration/pcsdk-docs)와 대조한다. 등록한 상품 정보와 실제 빌드의 기능이 일치하는지 점검한다.

이 문서에서 스토어별 절차는 출시에 앞서 확인할 작업이다. 현재 빌드에는 스토어별 인증, 클라우드 저장과 플랫폼 업적 연동이 들어 있지 않다.
