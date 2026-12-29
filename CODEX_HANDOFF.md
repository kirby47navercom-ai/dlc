# dlc 개발 기록

## 12월 30일 물증으로 기능을 복원하고 현장으로 돌아가기

- [수사 수첩](docs/casework.md)에 물증 42건의 복원 예고를 넣었다. 부품이 부족한 물증을 선택하면 작업대가 해당 부품부터 펼쳐진다. 우표가 모자라면 그 거리에서 실제로 수거할 수 있는 균열을 짚는다. 구매는 따로 확인하며 수첩 선택과 이미 확보한 옥상 기록은 저장 후에도 남는다. [첫 세 거리](tests/early_signals.gd)와 [우표 한 장이 모자란 경로](tests/postage_route.gd)를 함께 확인한다.
- [밀린 우편](case/backlog/Balance.tscn)의 700g 두 통은 하나는 맑은 두 번의 울림, 다른 하나는 종이 마찰음이다. 음소거 상태에서는 파형과 관찰문으로 구분한다. [현장에서 뜬 흔적](casework/imprints/FieldPrints.tscn)은 중앙역과 주조소 양쪽, 인쇄소의 두 시점에서 얻는다. 앞서 본 두 장을 짝지으면 첫 실험 조작을 줄이고 뒷사건에서 증언과 다시 대조한다.
- [온실과 인쇄소의 네 실험](casework/onsite/Exposure.tscn)은 먼저 다룬 물증을 다음 조사에 쓴다. 수첩을 오가도 현장과 같은 기록을 쓰며 되돌리기가 가능하다. 가설과 근거의 반박을 따로 기록한다. [주민 부탁](city/errands/Board.tscn)은 선택 사항이다. 감식 화면은 알아낸 메모와 지금 놓은 물건으로만 그린다. 정답 판정은 자리 확인에 남겨 뒀다.
- [복원 조합](docs/restoration.md)으로 급강하 울림, 열기류 활공, 두 겹 발판과 다섯 지름길을 연다. 튜닝은 오토의 높은 길 정찰, 현장 사이 잉크선, 일곱 구역의 재연으로 이어진다. [결전](tests/press_duel.gd)에서는 한 방향으로 움직일 때 한 번만 0.4초간 감속한다. 가짜 금빛도 같은 비율로 느려지고 실제 반사는 직접 결정한다.
- 기존 Antigravity 대화에서 한국어 2,004줄을 검토한 뒤 주조소 저울의 누락된 비교 문장도 별도로 확인했다. 영어는 비교 문장을 포함한 2,005줄을 검토하고 제안 54건 중 45건을 적용했다. 인쇄판 활자와 일치하는 Courier 표기를 유지했다. 최종 글꼴 검사는 대화 표시 2,900건, 장치 11개, 보고서 18개를 거쳤다.
- 전체 검사 첫 실행에서 현장 실험 종료 경고, 감속 키 추가 전의 검사 기준, 편집 중이던 감식 씬을 불러온 연습과 재구성 화면이 걸렸다. 네 항목은 수정한 뒤 별도로 통과했다. 종료 경고는 조치 전에도 다섯 번 재현되지 않았다. 고정 프레임 검사 종료 시 믹서가 버퍼를 놓을 시간을 두었다. 중복 검사를 우표 경로로 바꾼 뒤의 목록으로 대조하면 자동 검사 131종, 렌더링 69종과 지정 캡처 1,032장이다. 구역 전환은 30fps와 144fps에서 각각 한 번 더 확인했다. 셰이더 59개와 검열 전후, 기입한 기록, 일곱 단계 그래픽 미리보기, 책장 넘김을 확인했다.
- Windows x64 빌드 `0e7c7c8`에서 [지시서](city/story/Dispatch.tscn) 위치를 [본편 HUD](city/campaign.tscn)에 지정했다. 원본 246개 씬의 Control 9,111개가 내장 게임과 일치한다. 내장 데이터에서 [열감 선투자](tests/field_campaign.gd), [영어](tests/english_campaign.gd), [패드와 마우스](tests/pointer_campaign.gd) 입력으로 물증 42건과 기능 33개를 복원하고 같은 결말을 확인했다. Windows 창은 15초간 핸들 수를 살피고 정상 종료했다. 실물 패드와 스토어 설치, 장시간 안정성은 별도 확인 대상이다.

### 첫 플레이에서 확인할 점

처음 접하는 사람에게 해금 순서나 해결법을 미리 알려주지 않는다. 첫 구매 직전에는 무엇을 다시 조사하고 싶은지, 온실이나 인쇄소를 지난 뒤에는 어떤 관찰 때문에 뒤 실험이 짧아졌다고 생각하는지 묻는다. 결전에서는 감속과 반사를 구별하는지 관찰한다. 끝난 뒤 ‘다음 기능을 되찾고 싶은 마음’과 ‘내 추리로 풀었다는 재미’를 각각 10점 만점으로 받는다. 8.5점은 두 항목의 목표다. 자동 진행 시간이나 통과 개수로 체감 점수를 계산하지 않는다.

## 12월 26일 수첩과 마지막 복원

- 첫 작업대에서는 색을 먼저 추천한다. 점프를 먼저 사도 같은 사건을 진행할 수 있다. 2화 역장의 필름에는 `GFX_03`이 필요하다. [초기 물증](tests/brief_print.gd)은 구입 전 수첩 사진과 해당 구조물에만 초점이 돌아온다. [차양](tests/field_discovery.gd)에서는 모자 실험 대신 직접 배선을 볼 수 있다. 시작한 실험과 이미 받은 보상은 유지한다.
- [현장 순서](tests/scene_order.gd)를 바꾸면 중앙역의 전환기와 전광판, 온실의 거울과 문, 인쇄소의 창과 정정판, 의회 탑의 결재인까지 확인한다. 심문에는 [물증 네 점](tests/witness_followup.gd)과 오답별 대꾸가 있다. 인쇄소의 [활판 틀](city/machines/PrintingChase.tscn)은 활자를 모두 채우고 레버를 내려야 인쇄된다.
- [거리 대화](tests/street_beats.gd)는 5·7화에 역과 온실을 지날 때 들을 수 있다. 지나쳐도 필수 물증은 사라지지 않는다. 주물소 저울은 추리 전에도 반응한다. 수로에서 토비가 가족 기록을 읽을 때는 주변 음악과 물소리를 낮춘다. 길이는 [대화 씬](city/story/Story.tscn)의 `archive_lines`로 조정한다.
- [작업대 비교 그림](tests/graphic_previews.gd)은 오토의 답이 끝나고 작업대가 돌아올 때 다시 재생된다. `bought4_study`에 열차가 보이고 대답을 건너뛰어도 인쇄광이 움직이는지 살핀다.
- [검열 역전](city/machines/redaction.gd)은 색·소리·움직임 순서다. [결전 검사](tests/press_duel.gd)는 놓친 판에서 취소, 이어하기, 연습 진입과 시간 제한 해제를 확인한다. [하늘](city/story/daybreak.gd)은 하늘막이 걷히는 장면부터 광장까지 이어진다.
- 6화 가족 기록의 보상은 대화를 마친 뒤, 7화 하늘 업적은 광장을 떠나 우체국으로 돌아온 뒤에 보인다. 도중에 불러오면 업적 이름만 다시 알리고 보상을 더하지 않는다. 우체국에서 오토를 안고 도착하는 위치는 `Points/Desk/SpringApproach`로 조절한다.
- [마지막 필름](city/story/negative/LastProof.tscn)의 `Prepare`는 소개와 정답을 읽을 때 다음 원판 한 장에 필요한 그림 세 장만 준비한다. [원판 검사](tests/last_proof.gd)에서 다음 장으로 넘어가기 전에 소리나 대사가 새어 나오지 않는지, 다시 불러오거나 빨리 넘길 때도 이전 장이 남지 않는지 확인한다.
- 마지막 렌즈를 장착한 뒤 [태엽](city/story/Winding.tscn)을 감는다. [중단과 재개](tests/winding.gd)에서 예전 설치 기록과 새 진행을 분리한다. 결말은 한 번이다. 그 뒤 [편지 인계](city/story/ReturnPacket.tscn)와 [주민 다섯 명에게 돌려주는 순서](tests/returns.gd)를 확인한다. 우체국과 수로의 토비는 수신인 한 명으로 센다.

## 12월 24일 거리와 물증

- [첫 하역 골목](scenes/field/PostalLine.tscn)에는 두 갈래 기송관을 설치했다. 왼쪽 자석 아래에 모자가 뜨고 오른쪽 관에는 캡슐이 걸린다. 압력을 풀면 두 물건이 떨어지고 캡슐이 바닥에 닿아야 열쇠가 나온다. 화면 움직임 감소 설정에서는 두 고정 구도로 보여 준다.
- [거리 배치](docs/streets.md)에 일곱 구역의 조사 지점과 지붕, 발판, 귀환 동선을 정리했다. 위치를 바꿀 때는 먼저 Godot 2D 뷰포트에서 물증을 받치는 설비와 접점을 맞춘다. 조사 범위와 안내가 닿는 곳도 함께 확인한다.
- [실내와 필름](docs/reconstruction.md)은 방의 가구와 거리의 설비를 기준으로 편집한다. [하역 골목](tests/mechanisms.gd), [거리](tests/street_layout.gd), [발판과 수문](tests/city_platforms.gd), [거리 필름](tests/crossing_play.gd), [실내 조사](tests/room_pointer.gd) 검사를 [전체 검사](tests/full_check.ps1)에 포함했다.

## 12월 23일 Windows 프레임 표시

- [Windows 출력 설정](project.godot)은 호환 렌더러에서 ANGLE을 우선 사용한다. 이 PC의 실행 로그에는 Direct3D 11이 표시된다. 저장 형식, 게임의 프레임 복원 규칙과 다른 플랫폼 설정은 유지했다.
- [Windows 빌드](tests/windows_release.ps1)는 실행 파일 내보내기와 화면 검사를 마친 뒤 [실행 파일의 핸들 증가](tests/windows_handles.ps1)를 검사한다. [재현 절차](DEBUG_HANDOFF.md#windows-화면-표시와-핸들-증가)에서 기본 경로와 이전 경로를 같은 파일로 비교할 수 있다.
- [Godot 4.8의 Windows 초기화](https://github.com/godotengine/godot/blob/4.8-stable/platform/windows/display_server_windows.cpp#L8439-L8456)는 ANGLE을 초기화할 수 없고 네이티브 OpenGL을 쓸 수 있는 경우 대체 경로를 지원한다. 해당 기기에서는 출력 경로와 증가 추이를 따로 기록한다. 사용자의 그래픽 드라이버와 오버레이 설정은 바꾸지 않는다.

## 12월 23일 덮어쓰기와 도착 직후 입력

- [저장 메뉴](interface/front/front.gd)에서 수동 저장은 클릭한 시점의 진행을 고정한다. [저장 기록](case/journal.gd)은 자동 칸과 수동 칸을 순서대로 쓰고 실제로 저장된 두 칸을 다시 읽는다. 날짜 표시와 버튼 갱신은 메인 스레드가 맡는다. 저장이 길어질 때 제목을 바꾸는 시간은 메뉴 인스펙터의 `save_notice_delay`에서 조절한다.
- 다른 칸을 눌렀을 때 다음 선택은 하나만 기억한다. 뒤로 가면 대기 중이던 선택을 지우고, 창을 닫으면 두 칸 저장에 성공한 뒤 종료한다. 저장에 실패하면 현재 화면에 남는다. 빠른 저장은 별도 작업으로 처리한다. F5 직후 F9를 입력하면 방금 쓴 결과를 확인한 뒤 불러오기를 제안한다.
- [패드 입력](interface/keys/gamepad.gd)은 확인창에서만 방향과 확정을 [메뉴의 같은 처리 함수](interface/front/front.gd)로 바로 보낸다. 취소 직후 같은 입력 묶음에 남은 키로 아래 칸을 다시 열지 않는다. 수동 저장 중 새로 누른 다른 칸과 마우스의 놓기 동작은 막지 않는다.
- [구역 전환](city/campaign.gd)은 입력과 물리 계산이 끝난 뒤 게임이 진행 가능한 첫 프레임에 거리를 교체한다. 탑승을 확정한 뒤 들어온 방향은 누르고 있을 때만 이동에 반영한다. 화면에 메뉴가 떠 있을 때 목적지를 고른 입력은 이동으로 이어지지 않는다. [거리 음향](audio/city/soundscape.gd)은 다음 물리 갱신에 음악과 환경음을 시작한다.
- [불러오기](interface/front/front.gd)는 렌더링 주기가 30ms 이상이거나 상한이 33 FPS 이하일 때 한 프레임을 아낄 수 있다. 이때 이전 장면 분리에 걸린 시간이 8.5ms 이하면 같은 프레임에 새 장면을 만든다. 첫 바닥 판정 전에는 [탐정](actors/detective.gd)이 보도 확인을 마친 위치를 잠시 기억한다. 그 자리에서 바로 종료하면 [저장](case/game.gd) 시 위치를 유지하며 같은 진행을 다시 써서 백업을 밀어내지 않는다.
- 원화 크기와 프레임 기준점은 그대로 뒀다. 캐릭터 동작 시트 6개와 기계·배경 소품 시트 6개의 GPU용 압축을 바꿨다. [비교 조건과 남은 문제](docs/performance.md), [재현 방법](DEBUG_HANDOFF.md)을 함께 확인한다.

## 12월 23일 거리 전환과 저장 입력

- [거리 이동](city/campaign.gd)의 `travel`은 출발지를 보이는 상태로 두고 다음 거리의 노드를 만든다. 다음 프레임에 충돌체와 카메라를 바꾸고 이전 거리는 분리한다. 이동 직후 역이나 문 위치가 필요하면 `await travel(...)` 뒤에 읽는다. 이동 도중 나가면 준비 중인 거리와 분리해 둔 거리를 함께 해제한다.
- [도시 기록](city/record.gd)의 `queue_checkpoint`는 이동과 작업대에서 확정한 값을 복사한다. [저장 기록](case/journal.gd)의 `finish_checkpoint`가 작업 완료를 확인한 뒤 메인 스레드에서 결과를 알린다. 불러오기와 직접 저장, 창 닫기에서는 앞선 쓰기가 끝날 때까지 기다린다. 수동 저장은 먼저 자동 저장을 마친 뒤 같은 내용을 선택한 칸에 쓴다. 기존 기록과 백업의 검증은 칸마다 따로 한다.
- [메뉴](interface/front/front.gd)에서 버튼을 누르면 손을 뗄 때까지 종이가 이동하지 않는다. 마지막 마우스 이동을 받지 못한 경우에는 [포인터 처리](interface/keys/pointer.gd)가 손을 뗀 좌표를 사용한다. 버튼 밖에서 놓거나 창이 비활성화되면 동작을 취소한다. 재현 방법은 [저장과 입력 중단 재현](DEBUG_HANDOFF.md)에 있다.
- [수첩](city/book/Book.tscn)의 `archive_scene`은 [의뢰장](case/post/Exhibit.tscn)을 직접 가리킨다. 편지를 처음 펼칠 때 붙이고, 페이지를 인쇄할 때에는 제외한다. [책장 넘김](city/book/Turn.tscn)의 `Release`와 [장면 연출](interface/hud.tscn)의 `Screen/Cinema/Release`에서 닫힌 화면의 자원을 정리하기까지 걸리는 시간을 조절한다.

## 12월 22일 저장과 장면 수명

- [저장 칸](case/save_slot.gd)에서 불러올 때 주 파일과 백업을 모두 확인한다. 수동·빠른 저장을 불러오거나 자동 저장을 복구할 때는 선택한 파일의 검증된 바이트를 자동 저장으로 옮긴다. 같은 기록을 다시 불러와도 이전 백업이 유지된다. 미리보기 데이터는 불러오기와 쓰기에 사용하지 않는다.
- [저장 기록](case/journal.gd)은 자동·빠른 저장마다 직전 검증 파일 한 개를 128KiB까지 기억한다. 두 파일은 항상 다시 읽는다. 백업이 이전 주 파일과 완전히 같을 때만 중복 검증을 생략한다. 일반 게임 기록은 수~수십 KiB다. 4MiB를 넘는 파일은 보호한다.
- [조작 연습](interface/front/Practice.tscn)의 `Street`에서 `Floor`, `Takeoff`, `Landing`, `Crate/TopLeft`를 옮기면 바닥과 상자 기준점이 바뀐다. 점프 높이와 체공 시간은 연습장 루트, 미리 누른 점프를 기억하는 시간은 [탐정](actors/detective.tscn)의 `jump_buffer_time`에서 조절한다.
- [의뢰장](case/post/Exhibit.tscn)과 [지난 대사](interface/keepsake/Readback.tscn)는 처음 열 때 [HUD](interface/hud.tscn)에 붙는다. [필름 인쇄](reconstruction/view/ImprintPress.tscn)의 `Imprints`에서 증거 도장 위치를 수정한다. [재연](reconstruction/Reconstruction.tscn)의 `press_scene`이 재생 시 불러온다.
- [복원 목록](growth/catalog.gd)이 품목 색인을 한 번 만든다. 복원 가격과 명칭은 [설계도](growth/catalog.tres)에서 수정한다. 튜닝 가격은 진행별 복사본에서 계산한다.

## 12월 22일 마우스와 화면 배치

- [조작 안내](interface/front/Controls.tscn)의 마우스 탭에 [동작 그림](interface/front/MouseGesture.tscn)을 배치했다. [거리 안내](interface/hud.tscn)의 이동 키는 [키 표기](interface/keys/line.gd)의 `field_hints`에서 읽기 전용으로 구분한다. 이동은 키보드·패드로 하고 가까운 물건의 조사와 장치 조작에는 마우스도 쓴다. 같은 키로 수첩과 장치를 조작할 때는 해당 화면의 클릭 동작을 유지한다.
- [지붕 안내](city/streets/upper/ClimbDirections.tscn)의 힘 게이지와 공중 동작은 [다음 발판](city/streets/upper/climb_note.gd)에 맞춰 바뀐다. 공중에서 발판을 전환할 때는 T 표시를 클릭해도 된다. [현장 재연](reconstruction/Reconstruction.tscn)의 화살표와 고리는 방향을 알린다. 상호작용 범위에 들어왔을 때만 클릭을 받는다.
- [작업대](growth/ui/Invest.tscn)에서 부품 이름과 가격을, [필름 보기](growth/film/Viewer.tscn)에서 동작 설명을 편집한다. 업적 이름과 수치의 공통 배치는 [도장](growth/ui/BadgeStamp.tscn) 한 곳에서 고친다. 960×540 창에서도 영어와 긴 키 이름을 확인한다.
- [검열 직후 화면](growth/raw/Prototype.tscn)과 [필드 인물](art/field_ink.gdshader)의 흑백 단계를 함께 확인한다. 노라의 윤곽이 하늘과 상자 양쪽에서 보이고 복원 전에 세부 색이 드러나지 않아야 한다.

클릭과 취소를 다시 확인하는 순서는 [재현 기록](DEBUG_HANDOFF.md)에 있다. [플레이 테스트](docs/playtest-2026-12.md)와 [성능 측정](docs/performance.md)은 실행 조건별로 기록한다.

## 12월 21일 불러오기와 거리 표시

- [메뉴](interface/front/front.gd)에서 기록을 열 때는 선택한 기록을 먼저 확정한다. 이전 게임을 분리한 뒤 새 게임을 준비하고 거리를 붙이는 동안 입력과 플레이 시간을 멈춘다. 창을 닫아도 이전 장면이 선택한 기록을 덮지 않는다. 새 게임과 통상 구역 이동의 등장 연출은 따로 유지한다.
- [저장 칸](case/save_slot.gd)의 미리 보기는 두 파일을 매번 새로 읽는다. 같은 바이트만 재사용하고 실제 불러오기와 쓰기 직전에는 다시 해석한다. 저장 날짜를 새로 만들거나 백업을 바꾸는 중복 저장은 [도시 진입 시점](city/record.gd)에서 거른다.
- 화면을 편집하려면 [수첩](city/book/Notes.tscn), [노선도](city/book/Route.tscn), [사건 기록](casework/views/Pages.tscn), [작업대](growth/ui/Invest.tscn), [업적](growth/ui/Badges.tscn), [관측](reconstruction/survey/Pane.tscn), [필름](growth/film/Exposure.tscn) 씬을 연다. 각 화면은 처음 필요할 때만 생성한다. 표시 여부만 알아볼 때는 화면을 만드는 속성을 직접 읽지 않는다.
- [거리 연출](growth/world/Visuals.tscn)에서 `Anchors` 아래 구역별 `Memo`를 옮기고 `remark_seconds`로 지나가는 행인의 말풍선 시간을 조절한다. 메모를 옮기면 와이어를 되찾은 뒤에도 양쪽에서 읽히는지 [거리 검사](tests/field_comfort.gd)로 확인한다.

## 12월 19~20일 조작과 첫 사건

- [시작 메뉴](interface/front/front.gd)는 버튼에 전달된 실제 포인터 이동에만 반응한다. 손을 뗀 채 움직였을 때만 선택을 넘긴다. [메뉴 테마](interface/front/front.tres)의 `Directory`와 `DirectoryIdle`은 포인터 아래에 새 확인창이 떠도 선택된 버튼 한 곳에만 띠를 그린다. [조작 안내](interface/front/controls.gd)에서 다른 탭을 가리킨 뒤 Enter를 누르면 그 탭을 열고, 열린 탭에서 다시 누르면 연습을 시작한다.

- [처음 배우는 조작](case/first_steps.gd)은 [첫 사건 씬](scenes/main.tscn)의 `FirstSteps` 노드다. 이동과 상자, 기송관, 잃은 기능, 복원, 증거 대조 순서를 현재 물증과 구입 기록에서 판단한다. 저장 파일에 진행 플래그를 추가하지 않는다. `wait_seconds`, `repeat_seconds`, `tip_seconds`와 문구를 인스펙터에서 바꾼다. 잠긴 조작을 눌렀을 때는 [HUD](interface/hud.gd)의 `explain`을 쓴다. 방향 안내를 잠시 보관하고 저장 경고는 덮지 않는다.
- [조작 연습](interface/front/Practice.tscn)은 [조작 안내](interface/front/Controls.tscn) 안에 있다. 연습의 이동·점프·조사·복원·대조는 연습용 상태만 사용한다. [입력 설정](interface/keys/bindings.gd)을 통해 실제 키 배치와 게임패드 표시를 따른다. 첫 사건 안내를 꺼도 연습은 사용할 수 있다.
- [패드 설정](interface/keys/pad_profile.gd)에서 단추와 조합, 기종별 표기를 관리한다. 키보드 배치와 패드 배치는 따로 저장한다. [조작 안내](interface/front/Controls.tscn)와 [설정](interface/front/Options.tscn)을 한국어와 영어로 확인한다. 언어를 바꿀 때는 `Preferences`의 `change`를 거쳐 숨겨진 페이지의 글자 크기까지 다시 계산한다.
- [지난 대사](interface/keepsake/Readback.tscn)는 현재 대화에서 출력한 줄만 보관한다. `capacity` 기본값은 8이다. 원문과 일치하는 줄만 언어를 다시 적용한다. 미공개 문구나 아직 검열된 부분은 표시 당시 상태를 지킨다. 기록을 읽을 때 사건의 콜백이나 보상 로직을 실행하지 않는다.
- [키 그림](interface/keys/command.gd)의 `clickable`을 켜면 키와 설명이 같은 신호를 보낸다. 쌍으로 쓰는 키는 각각의 방향을 유지한다. [클릭 처리](interface/keys/pointer.gd)와 `Bindings.shortcut`을 쓸 때 시스템 키 입력을 합성하지 않는다. 버튼과 바닥이 한 번에 둘 다 반응하지 않도록 겹친 영역을 확인한다.
- [노선도](city/book/Book.tscn)의 `Route/SelectDelay`에서 행선지 미리보기 지연을 조절한다. 기본값은 0.18초다. 핀과 이름을 직접 누를 때는 지연이 없다. [수첩](city/book/book.gd)은 노선도를 펼친 동안 [게임 상태](growth/state.gd)의 `tick_tram`만 호출한다. 필드 보상과 배달 시간은 멈춰야 한다.
- [거리](city/field.gd)의 `street_position()`은 자동 수거 시 안전한 평지에 멈춘 노라의 위치와 방향을 기록한다. 플레이어가 직접 저장할 때 쓰는 `street_position(true)`는 걷거나 뛰던 중에도 평지라면 같은 자리를 기억한다. [기록](city/record.gd) 속 `city.street`는 선택 항목이다. [도시 진입](city/campaign.gd)에서 현재 씬의 지면과 벽을 다시 확인한다. 이전 기록에 위치가 없거나 통행할 수 없으면 구역 입구에서 시작한다. 구역 이동 직후에는 직전 거리의 좌표를 가져오지 않는다.
- 추적 대상은 `city.growth.research.tracking`에 단서 ID로 보관한다. 해결한 단서나 아직 열리지 않은 장의 ID를 읽으면 추적만 해제한다. [거리 복귀 검사](tests/field_comfort.gd)는 위치와 추적, 메뉴를 겹쳐 열고 돌아갈 때의 선택, 선행 부품 이동과 언어 변경을 함께 검사한다.

## 메뉴와 한영 전환

[저장 관리](case/journal.gd)의 `revision`은 확인에 관계된 기록과 백업의 내용을 비교하기 위해 쓴다. 자동 기록으로 옮기기 전의 구판 세이브는 첫 사건과 도시 파일을 함께 확인한다. 확인 대기나 시작 화면의 로딩이 끝났을 때 파일이 바뀌면 목록을 갱신하고 작업을 취소한다. 저장 형식이나 저장 경로는 바꾸지 않는다.

[메뉴](interface/front/front.gd)의 `_ask_record`는 기록을 바꾸기 전에 대상의 장, 장소, 저장 시각을 확인한다. 확인창이 열릴 때 클릭을 놓은 위치를 기준으로 바로 이어지는 클릭을 걸러 낸다. 인스펙터의 **확인창** 그룹에서 시간과 반경을 조절한다. 버튼으로 포인터를 옮기거나 키보드로 명시적으로 선택하면 기다릴 필요가 없다.

- [메뉴](interface/front/front.gd)는 기록을 조회해 불러오기 버튼과 포커스를 같이 갱신한다. 자동 기록이 없어도 수동 또는 빠른 기록이 있으면 열 수 있다. 마지막 기록을 지웠을 때, 창으로 돌아왔을 때, 목록을 열기 직전에 다시 확인한다. F9의 확인창은 취소에 초점을 둔다.
- [키 설정 씬](interface/front/Bindings.tscn)의 세 쪽은 [동작 목록](interface/keys/bindings.gd) 순서대로 채운다. 게임 코드는 논리 키를 사용하고, 물리 키를 바꾸면 연속 입력을 받는 InputMap도 갱신한다. [패드](interface/keys/gamepad.gd)는 버튼을 누른 시점의 물리 키를 놓을 때까지 기억한다. 스틱의 입력·해제 기준은 [시작 씬](scenes/application.tscn)에서 조절한다.
- [본문](interface/language/story.tres), [UI](interface/language/ui.tres), [조합 문구](interface/language/fragments.tres)의 각 항목은 고정 ID와 원문·영문 한 쌍이다. 단서와 선택지의 판정에는 원문을 유지한다. [짧은 계기판 표기](interface/language/dials.tres)와 [증언 강조 위치](interface/language/marks.tres)는 별도로 편집한다. 대사와 기록을 수정하면 ID, 치환 기호와 강조 어구를 대조한다.
- 일반 레이블은 Godot 번역을 사용한다. [줄바꿈 계산](interface/press/paragraph.gd)을 적용한 레이블은 원문을 보관하고 완성된 문구를 한 번만 배치한다. 같은 레이블에 다른 문구를 넣을 때도 `Paragraph.balance`를 거친다. 언어나 키가 바뀌면 [설정](interface/front/preferences.gd)에서 열려 있는 쪽의 줄바꿈과 제목 폭을 다시 계산한다.

## 12월 17일 저장과 입력 수정

- [저장 장부](case/journal.gd)는 디스크에 기록한 내용과 첫 사건 완료 직후 저장을 기다리는 내용을 나눠 보관한다. 불러오기와 새 게임에 성공하면 대기 중인 내용은 비운다. 저장 형식은 기존 버전 2를 유지한다.
- [반복 의뢰](growth/runtime.gd)는 거짓 제보를 반박한 순간에 물증, 우표, 경험치를 함께 기록한다. 해설을 닫을 때는 이미 계산한 결과를 보여 준다. 긴급 균열의 다음 위치도 구역별로 저장한다.
- [중단 상황별 재현 순서](DEBUG_HANDOFF.md)에 단서 링, 작업대, 특급 배달, 상자 위에서 불러오기와 화면 설정 검사를 정리했다. 타이밍이 필요한 장치는 움직임을 줄여도 조작에 필요한 바늘과 판정 시간을 유지한다.

## 12월 플레이테스트 후속 점검

- [11개 항목의 확인 결과](docs/playtest-2026-12.md)에 동선과 재현 조건을 정리했다. [현장 가독성 검사](tests/field_readability.gd)는 촬영을 위해 위치를 고정한다. [고가 동선 검사](tests/upper_routes.gd)는 시작점에서 입력으로 직접 오른다.
- [등반 쪽지](city/streets/upper/ClimbNote.tscn)의 위치, 유지 시간, 잘못 전환했을 때의 안내 시간과 키 글씨 크기를 씬에서 조절한다. `Upper.climb_record`가 가리키는 기록의 `waypoints`는 수첩과 공유한다. 도착할 발판의 `climb_moves`로 필요한 동작을 고른다. 출발점, 차양과 단말기처럼 거리 씬에 딸린 발판도 순서에 넣는다.
- [재구성](reconstruction/Reconstruction.tscn)의 `Field/Way`가 거리와 방향을 보여 준다. 거리는 작업대와 같은 40px 단위로, 조사 범위까지의 수평 거리를 올림한다. 소품을 옮길 때는 조사 지점을 유지하고 `Icon`, `Shade`, `Bench`의 가로 기준을 함께 옮긴다. 거리의 큰 장치는 [장치 필름](scenes/mechanisms/film.gd)의 `crossing_opacity`로 겹칠 때만 옅어진다.
- 도트 전환과 검열 파동은 [도시](city/campaign.tscn)의 `Detective/MemoryGrid`에서 배경에 적용한다. 게임이 복원한 해상도는 `PixelLayer/Resolution`이 담당한다. 재구성 방을 열 때는 전자만 숨긴다. 노라와 오토는 복원한 수준으로 남아야 한다.

## 실행 구조

기본 뷰포트는 1600×900이고 GL 호환 렌더러를 쓴다. 소스 검사는 Godot 4.7.2, Windows 배포 검사는 별도 폴더의 4.8에서 진행한다. F5와 Windows 실행 파일은 [시작 씬](scenes/application.tscn)의 메뉴를 연다. 새로 시작하거나 저장을 고르면 `Session` 아래에 [첫 사건](scenes/main.tscn)을 한 번만 붙인다. 1화 완료 화면에서 E를 누르면 기존 월드와 카메라를 해제하고 [도시](city/campaign.tscn)를 연다. 스태프롤 뒤에도 도시가 유지된다. 편집 위치는 [README](README.md)에서 확인한다.

- [메뉴](interface/front/front.gd)는 `PROCESS_MODE_ALWAYS`인 CanvasLayer다. `Session`은 일시정지에 따라 멈춘다. Esc는 창을 닫거나 길 안내를 접는 데 먼저 쓴다. F10은 장치와 연출 도중에도 쓴다. [준비](interface/front/arrival.gd)는 타이틀에서 리소스만 읽는다. Esc로 취소하면 새 게임이나 수동 기록의 적용을 보류한다.
- [설정](interface/front/preferences.gd)은 별도의 `user://preferences.json`을 사용한다. [오디오 버스](default_bus_layout.tres)는 Master 아래 Music과 Effects로 나뉜다. 게임에서 잃은 소리는 음량 설정을 바꿔도 되살아나지 않는다.
- `case/game.gd`와 `case/investigation.gd`가 1화의 입력, 단서와 저장을 맡는다. 사건 단계는 현장 목표만 정한다. 단서 보상 배열은 Investigation에서 편집한다.
- `growth/state.gd`의 인스턴스가 1화에서 도시까지 XP, 우표, 업적, 투자, 연계, 냉각과 기록을 유지한다. [복원 설계](docs/restoration.md)의 표를 카탈로그와 함께 갱신한다. 게임 레벨은 누적 XP로만 정한다.
- `growth/Growth.tscn`은 양쪽 필드에서 공유한다. `Prototype`은 해상도와 동작 갱신을 맡고 `Visuals`는 광원, 행인, 구름, 기차와 효과를 맡는다. `Routes`의 Area0은 1화, Area1~7은 우체국부터 의회 탑까지다. `Visuals/Anchors`의 구역별 마커에서 메모와 증기, 선로를 배치한다.
- `city/campaign.gd`가 대사, 장치, 이동, 복구와 엔딩을 진행한다. `city/field.gd`는 현장 조사 범위, 잔상, 와이어, 광원, 다리와 문의 충돌을 처리한다. 구역 번호는 우체국 0부터 의회 탑 6까지다.
- `city/record.gd`의 level은 사건의 노선 진도다. 각 구역의 증언과 단서, 여섯 기록의 입증, 가설 검증과 메모 정정, 실제 현장 장치를 마치면 무료 보고로 다음 구역이 열린다. 부엉이는 의회 탑을 마치고 광장에 들른 뒤 우체국 검수 작업대에서 수리한다.
- 원화와 아틀라스는 `art/`, `art/city/`, 필드 탐정은 `art/sd/detective/`에 있다. 기존 17개 동작 188장에 공중 동작 다섯 개 78장을 더해 필드 노라는 총 22개 동작, 266장이다. 이전 비율의 탐정 동작 시트는 원본 보관용으로 남기고 내보내기에서 제외했다.
- [진행 기록](case/journal.gd)은 한 칸의 첫 골목과 도시 기록, 누적 플레이 시간과 저장 시각을 하나의 `dlc.journal` 파일로 묶는다. 자동은 `user://auto.json`, 수동은 `user://manual_01.json`부터 `manual_06.json`까지다. F5는 현재 현장을 `user://quick.json`에 따로 쓴다. 새 게임과 수동·빠른 불러오기는 새 자동 저장을 검증한 다음 현재 씬을 닫는다. 플레이 시간은 본편에서 멈추지 않은 시간만 더한다.
- 자동 저장이 없으면 이전 `user://postal_case_01.json`과 같은 이름의 `.city`를 읽는다. 포맷 1은 기존 보상과 기능을 계산하고 2는 진행 상태를 복원한다. 조회는 디스크를 바꾸지 않는다. 이어하기를 선택하면 원본을 보존하고 새 자동 저장을 만든다. 기존 단일 씬 테스트는 `journal`을 주입하지 않아 종전 경로를 유지하므로 별도 프로필을 쓴다.
- [저장 처리](case/save_slot.gd)는 검증한 임시 파일과 직전 정상본(`.bak`)을 사용한다. 손상본은 쓰기·복구 시 따로 보관하고 상위 버전 기록을 보호한다. 재시작은 수동 기록을 유지한다. 도시에서는 방문 구역과 해결 기록, 복구한 기능과 수집품을 복원한다. 이동 중의 좌표, 아직 정답에 닿지 않은 거울 각도, 사용 중인 잔상과 수첩의 임시 선택은 저장하지 않는다.

## 수사와 복원의 연결

- [사건별 자료](casework/chapters)의 22개 물증에서 설명과 근거를 고른다. 수로의 `toby`, 탑의 `order`와 `double`에는 [두 번째 질문](casework/interpretation.gd)이 있어 판단은 모두 25회다. 수첩 실험 52단계와 별도로 센다. 첫 선택에는 표시가 없어 방향키나 마우스로 직접 골라야 한다. `basis`의 첫 항목이 정답이며 `objections`는 같은 순서로 오답의 이유를 적는다. 두 번째 답까지 맞춰야 입증과 기능 복원이 일어난다.
- [Story 씬](city/story/Story.tscn)의 각 구역에서 `clue_proofs`와 `revealed_names`를 현장 단서 순서대로 편집한다. `link_proof` 입증 전에는 질문을, 그 뒤에는 `link`를, 배달을 마치면 `after_link`를 보여 준다. 우체국은 기존 네 단계의 가설 정정을 유지한다. 탑에서 작은 태엽을 받는 금속음은 `finale` 안의 `spring_line`으로 맞춘다.
- [추가 심문](tests/witness_followup.gd)은 기본 심문과 `interview_proof`를 모두 마치면 열린다. 레오는 수로에서 탈취를 입증한 뒤 `interview_return`으로 바뀐다. 우체국의 질문은 오토를 수리한 뒤에만 열린다. 두 언어에서 대화 8개씩과 단서 조합 18가지씩을 검사하고 읽은 질문을 저장 파일에서 확인한다. 결말 뒤 행인의 대사는 [구역별 목록](growth/catalog.tres)의 `after_chatter`에서 편집한다.

- [수첩의 현장 조건](casework/page.gd)에서 `source`는 첫 자료, `corroboration`은 함께 필요한 두 번째 자료다. 유리 온실의 벽과 열쇠, 수로의 증언과 가방은 순서와 무관하게 둘 다 필요하다. [수첩 안내](casework/registry.gd)가 아직 없는 쪽으로 바뀐다. 예전 저장의 입증 기록은 유지하며, 진행 중인 실험은 빠진 자료를 찾고 같은 단계부터 이어 간다.
- [우체국 첫 가설](city/story/city_lines.gd)은 `punch` 입증 때 고친다. 창턱에는 시험 삼아 구멍을 낸 종이만 있고 펀치는 토비가 갖고 있다. 토비가 의뢰인이라는 사실은 `5:asked` 때 드러난다. 누구를 감쌌는지는 가방 주소와 말을 대조한 뒤에 밝힌다. 선택 수집 일지를 읽지 않아도 수로 격실의 서명으로 하인리히를 알 수 있다.
- [선택 수집 대화](city/story/city_lines.gd)의 `collectible`은 이미 입증한 사실과 오토의 상태에 따라 수집 대화를 고른다. [Story 씬](city/story/Story.tscn)의 각 구역에서 늦게 찾았을 때의 반응을 편집한다. 금고 번호를 둘 다 모으면 우체국으로 안내한다. 수로 일지를 입증했거나 주조소에서 발송 대목을 먼저 읽었다면 오토는 우체국 일지에서 발신인을 다시 묻지 않는다. 수집 여부와 보상은 기존 저장의 표시를 그대로 쓴다.
- [도보](tests/campaign_continuity.gd)와 [전차](tests/campaign_tram.gd)는 온실과 수로에서 반대 순서로 조사한다. 전차 경로는 기억 단말기 넷을 먼저 맞춰도 보관소가 수첩 입증을 기다리는지 확인한다. `bridge`에서 전환 규칙과 T 조작을 되찾고, 가족 기록은 기억 보관소를 열 때 돌아온다. [반송 의뢰](tests/return_mail.gd)에서는 추리 정정과 증언 다시 듣기, [이어하기](tests/campaign_resume.gd)에서는 펀치 대조 직후의 저장과 마지막 수리를 확인한다.

- 6화 [수로 단면도](casework/observations/CanalMap.tscn)는 실제 거리의 기억 단말기 넷과 계단 두 칸, 긴 발판, 문 두 개의 순서를 따른다. `Preview`에서 도트와 선화, 중계 상태를 볼 수 있다. 배치와 클릭 영역은 같은 `Site`와 `Terminal`을 쓴다. 이전에 회전하던 관과 거울은 그 단계에 한해 보존한다.
- 수첩 실험은 [물증 42건, 52단계](docs/casework.md#수첩-실험-52단계)다. [사건별 자료](casework/chapters)의 `instruments`에서 새 진행 순서를 정한다. 그중 47단계는 [실험대](casework/models/bench.gd)가 [시료](casework/observations/sample.gd)의 `fits`로 도구를 찾는다. 기존 83단계의 번호는 `original_sequence`에 보존한다. [이전 기록 검사](tests/folio_history.gd)는 진행 중인 도구를 먼저 마치고 남은 단계만 이어 가는지 확인한다. `frames`는 필름의 여섯 순간이다. 입증 후 수첩에 쓸 `brief`가 비어 있으면 `finding`을 그대로 쓴다.
- [사건 제목](casework/file.gd)은 `heading`으로 읽는다. 3·4·7화의 `title_before`는 각각 `replace`, `wall`, `sun`을 입증한 뒤 `title`로 바뀐다. [회수 전표](casework/views/Transfer.tscn)는 중앙역과 수로, 의회 탑에서 함께 쓴다. [명령서](casework/views/Reason.tscn)의 `Directive`와 [전표 결재인](casework/views/Approval.tscn)을 나란히 대조하고 [인쇄 폭 검사](tests/reading_cards.gd)로 한영 전환을 확인한다.
- [실험 화면](casework/views/Experiment.tscn)의 `Gauge`에서 `specimen`, `page_index`, `step_index`로 장치 미리 보기를 바꾼다. 두 번호는 0부터 시작한다. `Gauge/Tray`에서 조명색, 영사 속도와 저울의 중심 등 배치를 편집한다. [시료 판정과 저장](casework/observations/inspection.gd)은 [그림과 입력 위치](casework/observations/tray.gd)와 분리돼 있다. 기존 저장의 `work`에 `sample`이 없으면 진행 중이던 한 단계만 기존 방식으로 작동한다.
- [가설 보드](casework/models/board.gd)는 오른쪽 첫 줄에서 탐색을 시작한다. 다른 실을 옮기는 경우 두 번 확인한다. [의회 탑](city/machines/Reverse.tscn)은 금빛 구간 전후로 오토의 날개와 테두리 신호에 맞춰 X를 받는다. [실험 입력](tests/observations.gd), [실 연결](tests/revision.gd), [역전](tests/assembly.gd)에서 각 동작을 검사한다.

- [아홉 필름](docs/reconstruction.md)은 실험이 끝날 때마다 게임의 관측 기능에 반영된다. [재연 진행](reconstruction/director.gd)이 방과 카메라를 준비하고, [진행 기록](reconstruction/log.gd)이 먼저 복원한 감각과 장치 상태를 보관한다. 결과가 나왔지만 대화를 아직 읽지 않았으면 `work.report`로 이어진다. 정상 종료하면 수사 수첩으로 제어권이 돌아간다.
- [재연 씬](reconstruction/Reconstruction.tscn)의 `result_hold`는 결과표가 펼쳐지는 시간이다. `Field/Still`의 중앙에는 여덟 현장의 물증만 나온다. [인쇄 씬](reconstruction/view/Imprints.tscn)의 `Example`과 `Cell`로 그림과 시침, 절단선, 배달표와 인장을 함께 편집한다. [펀치 인계](reconstruction/rooms/boots.tscn)는 대화지를 위로 올리고 `WitnessPlace/Exchange`의 두 SD가 필드에서 연기한다. 두 손은 50번 프레임에서 만나 59번까지 맞잡는다. [거리 관측](reconstruction/survey/Survey.tscn)은 일반 필드와 실내를 함께 다룬다. [거리 재조사](reconstruction/crossings/ledger.gd)는 2·3·4·5·7화의 두 가지 경로를 따로 기억한다. 이미 보고한 구버전 사건은 다시 열 필요가 없다.
- 마지막 작업대의 오토 수리로 [세 장의 인화](city/story/negative/LastProof.tscn)가 열린다. `lens:installed`부터 각 장면을 읽은 기록까지의 순서는 [원판 판정](city/story/negative/exposure.gd)에서 검사한다. [마지막 필름](docs/art/story.md)의 편집 위치와 이전 버전 재회 저장의 처리도 참고한다.
- [수사 수첩과 조사표](docs/casework.md)는 플레이 순서와 실험 조작을 설명한다. [일곱 사건](casework/files.tres)은 입증할 사실과 필요한 도구를 갖는다. [작업대](growth/ui/workshop.gd)는 `first_use`로 조사 시점을 표시한다. 여섯 조사의 배치나 도구를 바꿀 때 [우표 검산](tests/growth_economy.gd)과 [도구 표](docs/restoration.md)를 함께 확인한다.
- [진행 기록](casework/progress.gd)의 `records`는 높은 곳에서 획득한 자료, `facts`는 영구 복원, `work`와 `boards`는 진행 중인 실험과 가설, `sealed`는 메모까지 바로잡은 사건이다. 수사 기록이 없던 구버전에서 이미 보고한 사건을 이전할 때 보상을 지급하지 않는다. 32개 도구와 일곱 사건의 검증을 마치고 의회와 광장을 거쳐야 마지막 오토 수리가 열린다.
- [아홉 종류의 실험](casework/models/bench.gd)과 [관과 거울](casework/models/flow.gd), [결과 해석](casework/models/argument.gd), [가설](casework/models/board.gd), [메모 수정](casework/models/revision.gd)은 화면과 분리돼 있다. 연출은 [수첩 장면](casework/Casework.tscn)과 [각 페이지](casework/views)에서, 편집기 결전은 [조립 장면](city/machines/Assembly.tscn)에서 조정한다.
- [지붕과 발판](docs/streets.md)은 각 구역의 `Upper`에서, 이동 물리는 [Traversal](actors/Traversal.tscn)에서, 공중 프레임은 [Sky](actors/sky_frames.tres)에서 바꾼다. [현장 흔적](city/traces)과 [증언 표시](interface/keepsake/Imprint.tscn)는 입증 상태를 읽는다.
- [거리 대화](growth/asides/Aside.tscn)는 상자, 시계실 도약, 전차, 꽃밭 착지, 와이어 다섯 행동에 반응한다. 기본 간격은 조작 가능한 필드 시간 45초다. 본 대화는 `growth.runs`에 남는다. 초상화·색·화면 전환은 본편 대화의 복원 조건을 따른다. 위치와 간격, 대사 원문은 씬에서 바꾼다.

## 캐릭터 작화와 기준점

- [대화지와 심문](docs/art/expressions.md)은 노라 아홉 표정과 주민 여섯 명의 세 표정을 같이 쓴다. [아홉 재연과 오토의 대화, 소품 여덟 종](docs/art/inquiry/README.md)은 독립된 필름이다. [해결과 재회](docs/art/story.md)는 연출용 시트에서 읽는다.
- [탐정 씬](actors/detective.tscn)의 266장 모두 AtlasTexture의 region과 margin을 합친 캔버스가 1024×768이다. 발 기준점은 (512, 720), AnimatedSprite2D의 offset은 (−512, −720)이다. 동작이 커지면 그만큼 여백을 사용한다. 1600×900 화면에서 대기 키는 약 168px이다.
- 원화 교체 시 정수리와 턱, 부츠 위치를 확인한다. 모든 자세의 배율은 0.3575다. [프레임 목록](docs/motion/clips.json)의 x는 각 셀에서 몸의 기준점, lift는 발이 들린 거리를 뜻한다. [크기 검사](tests/cast_scale.gd)는 원화별 실루엣 높이와 발 위치를 확인한다. 기동 복원 후 발판 이탈 허용 시간은 0.10초, 점프 입력 예약은 0.12초다. 착지할 때도 가로세로 배율을 유지한다. 무릎과 허리가 접히는 깊이는 원화로 표현한다.
- [탐정의 Art](actors/detective.tscn)에서 한 걸음 길이, 프레임별 발 위치, 시작·정지·회전 시간과 점프 정점 구간의 수직 속도 범위를 조절한다. Walk와 Run의 SpriteFrames에 지정한 각 프레임 길이의 비율을 [실제 수평 이동량](actors/footwork.gd)에 대응한다. 기본 보폭은 걷기 64px, 달리기 96px다. 양방향 모두 같은 첫발로 출발하고 두 걸음의 프레임 길이를 대칭으로 맞춘다. 월드 좌표를 빼며 생기는 0.001px 미만의 오차는 속도와 시간으로 보정하고 벽에 막히면 실제 이동 거리를 쓴다. [걷기](docs/walk-cycle.jpg)는 24장, 달리기는 18장이다. Godot에서 0부터 세면 걷기 0·12, 달리기 2·11에서 발소리와 먼지가 난다. 달리기 0·9은 양발이 뜨는 자세로 대시 때도 쓴다. 오버클럭에도 같은 연출을 쓰되 발판 판정은 도전 씬이 맡는다.
- [점프와 착지](docs/jump.jpg)는 `Art/Air`의 이륙과 정점, `Art/Pose`의 상승과 하강, `Art/Landing`의 두 가지 착지로 나뉜다. `launch`는 0.05초다. 정점의 `apex`는 수직 속도가 −280에서 +280px/s로 바뀌는 동안 재생한다. `Art.apex_speed`와 프레임별 상대 길이로 조절한다. 제자리의 `land`는 10장이다. 방향키를 누르고 착지하면 `roll` 4장으로 다음 보폭에 진입한다. 땅을 밟을 때 소리와 먼지가 한 번 나고, 다음 발부터 이동 거리로 계산한다.
- [속도 전환](docs/pace.jpg)은 `Art/Pace`의 `shift`, `ease`, `brake`에 각각 7장, 7장, 8장이 있다. 가속과 감속은 0.12초씩이고, 달리다 멈추면 0.16초 동안 앞발로 버틴 뒤 선다. 걷다 멈추면 마지막 6장을 0.10초 동안 쓴다. `Art.walk_brake_time`과 각 클립의 SpriteFrames 재생 속도로 조절한다. 새 그림은 판정과 독립적이며 점프·방향 전환·조사가 들어오면 바로 다음 동작으로 이어진다.
- [방향 전환](docs/turn.jpg)은 `Art/Turn`의 `turn`(정지), `walk_turn`(걷기), `pivot`(달리기)에 6장씩 있다. `Art`의 `turn_time`은 전체 시간(기본 0.10초), SpriteFrames의 프레임 길이는 각 그림이 머무는 비율이다. 시트의 원래 방향은 오른쪽에서 왼쪽이므로 `Turn.flip_h`를 켜 둔다. 각 그림의 AtlasTexture 여백은 발의 기준점을 맞추고 반전 때도 같은 폭을 유지한다. 방향 입력은 첫 물리 틱에 적용하며, 공중·대시·조사·앉기·조작 잠금과 기동 박탈은 전환보다 우선한다.
- [필드 인물](docs/cast.jpg)의 신발 중심은 각 인물 아틀라스의 가로 여백으로 고정한다. 각 거리의 Points/NPC 아래 Icon과 Gesture의 offset이 발바닥의 세로 위치, scale이 키를 결정한다. 광장과 잔상도 같은 기준을 쓴다. [부엉이](actors/companion.tscn)는 양쪽 필드에서 한 씬을 공유한다. 루트에서 추종 지연과 기울기, 부유 및 고개 움직임을 조절한다. [도시](city/campaign.tscn)에서 주민의 호흡, 발화, 시선 전환을 바꿀 수 있다. 중앙역 광장에 모이는 대화 중에는 주민을 가릴 수 있는 상호작용 표시를 걷어 낸다.
- [주민 원화](city/streets/residents)는 6명에게 각각 24장이 있다. 각 거리의 Icon에서 poses를 펼치면 대기와 대화 순서를 편집할 수 있다. [부엉이 원화](art/sd/owl/flight_book.tres)는 비행 32장, 대화 32장, 선회 16장이다.
- [행인](growth/world/Walker.tscn)의 `Contacts`에서 걸음별 그림자를, [도시 연출](growth/world/Visuals.tscn)의 `walker_foot_span`에서 인물별 발 간격을 맞춘다. 개별 프레임 여백은 신발과 머리에 맞춘다. [월드 연출](growth/world/Visuals.tscn)의 walker_scale이 배역별 배율, Crowd의 y가 발판 높이, dialogue_space가 대화 중 두 주인물 주변 행인의 투명도 적용 범위다.
- [흰 배경 영상과 22개 클립](docs/motion/README.md)에서 시작과 끝에 쓰는 참조 그림 및 ComfyUI 워크플로를 찾을 수 있다. 앉기와 조사를 끝내면 거꾸로 재생한다. 이동을 누르면 바로 보행으로 넘어간다.
- [걷기 워크플로](docs/walk/README.md)로 흰 배경의 원화 한 장에서 두 걸음 영상을 만든다. `Art/Walk`에서 머리와 부츠 크기를 유지하도록 24장의 배율을 0.3575로 고정한다. 보폭의 경계를 지나친 틱에도 접지 컷을 먼저 보여 준 뒤 누적 거리로 복귀한다.
- [외곽선 두께](art/field_ink.gdshaderinc)의 기본값은 0.95px다. [가장자리 처리](art/field_edge.gdshaderinc)는 기본 인물과 복원 이후의 움직이는 옷에 함께 적용한다. 탐정, 부엉이, 주민, 행인 및 인물 잔상에 적용하며 캡슐과 UI는 제외한다. 텍스처를 바꿀 때 밉맵과 필터도 점검한다. [대화창](interface/hud.tscn)의 인물별 AtlasTexture로 흉상 위치를 맞춘다. 팔을 크게 편 그림은 손끝까지 넣으려고 얼굴을 줄이지 않고 가로 끝을 부드럽게 처리한다.

## 화면 편집과 연출

- [거리의 빛과 회상 편집](VISUAL_DESIGN.md)에서 열 가지 뷰포트 예시와 인계 구도를 확인한다. [Optics](scenes/effects/Optics.tscn)의 `Skylights`로 일곱 광원을, [문턱 재연](reconstruction/rooms/wing.tscn)의 `Instruments/Meeting/Lens`로 빗속 회상이 열리는 위치를 조절한다.
- [HUD](interface/hud.tscn)의 `Screen/Talk`와 `Screen/Chapter`는 하나씩 표시해 편집한다. [조사 카드](interface/keepsake/CaseCard.tscn)와 [증거 선택판](interface/keepsake/EvidenceRing.tscn)은 각 씬을 직접 연다. 처음 쓰는 순간 `Screen` 아래에 `Card`, `Ring`, `Matched` 순서로 놓인다. 대화창은 말하는 사람의 이름과 삽화를 분리한다. `Draft`는 검열 직후에 쓰는 흑백 서식이다. [수채화 장식](interface/keepsake)에서 테이프와 리본, 도장, 말풍선을 수정한다. `Prompt`는 근접 조작을, `Duration`은 투시와 잔상 시간을 표시한다. `hint`의 세 번째 인수로 true를 주면 근접 조작이 나타날 때 길 안내만 걷힌다.
- [복원 작업대](growth/ui/Workshop.tscn)의 `Desk/Invest`와 `Desk/Badges`, [사건 수첩](city/book/Book.tscn)의 `Notes`와 `Route`는 같은 위치에 겹쳐 있다. 편집할 쪽만 켠다. 청사진은 `Desk/Invest/Blueprint`, 단서 카드는 `Notes/Case/First`와 `Second`, 목표와 삽화는 `Notes/Record`에 있다. F1로 여는 조작 별지는 `Notes/Curtain`과 `Notes/Insert`를 함께 켠다. [엔딩](city/story/Credits.tscn)의 `Credits/Roll/Leaf`도 같은 제본과 삽화를 쓴다. `Campaign`의 `credits_scene`은 엔딩 때만 열리고 마을로 돌아오면 해제된다.
- [글꼴 목록과 출처](interface/type/README.md)에서 제목, 설명, 필기, 표찰, 계측기를 나눠 확인한다. [공용 서식](interface/press)의 SVG와 StyleBoxTexture로 종이 모서리와 키 안내를 조절한다.
- [거리](city/streets)의 지지대와 고리는 `pier.tscn`, `suspension.tscn`에서 편집한다. 발판을 옮기면 `Surface`의 상단과 [균열 마커](growth/Routes.tscn), 조사 지점의 발 높이를 함께 확인한다. 가로등은 `lantern.tscn`, 방향 표지는 `engraving.tscn`이다.
- [월드 연출](growth/world/Visuals.tscn)의 `crossing_space`는 통행할 때 행인이 옅어지는 거리다. `sunlight`와 `shadows`는 구역 순서대로 배치한다. [후처리](scenes/effects/pixelate.gdshader)의 `daylight`는 월드에서만 켠다. 글자와 조작 버튼은 월드 필터 위의 CanvasLayer에서 그린다.
- 수첩의 [물감 효과](city/book/watercolor.gdshader)는 복구한 그래픽 수에 따라 제본과 장소 사진, 탐정 삽화에만 적용한다. 조사 하이라이트를 사면 사진에 테이프가 붙고 단서 조합을 사면 추리 기록이 고정된다. [작업대](growth/ui/print_quality.gd)와 [황동 장치](city/machines/drafting/patina.gdshader)에서도 복구 정도를 확인한다.
- 대화창은 [HUD](interface/hud.tscn)의 `PaperMotion`, 수첩은 [Book](city/book/Book.tscn)의 `PageMotion`, 작업대는 [Workshop](growth/ui/Workshop.tscn)의 `Motion`에서 등장 시간과 진폭을 조절한다. 장치·제보·오버클럭의 전환 시간은 각 씬의 인스펙터에서 편집한다. UI_GUIDE 복구 전후를 구분하고 등장 중에도 입력을 받는다. 닫거나 다른 창으로 넘어갈 때 이전 애니메이션을 중지하고 원래 위치로 되돌린다.
- [기송관 증기](city/streets/Exhaust.tscn)는 각 파이프 아래의 Exhaust에서 위치를 바꾼다. [화분](city/streets/foliage.tres)의 period와 leaf_travel은 잎의 흔들림 주기와 폭이다. [가로등](city/streets/lantern.tscn)의 Light에서 밝기 변화와 주기를 수정한다.

## 검증

전체 검사는 [PowerShell 절차](docs/release.md)를 따른다. [검사 목록](tests/checks.psd1)의 기준은 기본 116종, 구역 전환 직후 입력 검사(30·144 FPS 각 1회), 실제 렌더링 53종과 필수 캡처 769장이다. `lab_handoff`의 전표 두 줄과 `lab_approval`의 명령서, `watch_dial`과 `watch_back`의 양면, `reading_*`의 큰 글자와 `display_wide`의 여백을 대조한다. 개별 실행은 프로젝트 루트에서 Godot 실행 파일 경로를 아래 godot 자리에 쓴다. 창 닫기와 오디오 테스트는 실제 경과 시간으로 실행한다.

- [메뉴와 현장](tests/desktop_input.gd), [단서 제출과 창 전환](tests/evidence_controls.gd), [조작 연습](tests/practice.gd), [지난 대사](tests/readback.gd), [도시의 마우스 입력](tests/pointer_play.gd)을 함께 돌린다. [창 크기 검사](tests/front_display.gd)는 여백을 포함한 창 좌표로 연습 진입과 복귀를 반복한다. 렌더러가 필요하다.

- [저장 칸](tests/quick_slots.gd), [키 교환](tests/bindings.gd), [패드 입력과 연결 해제](tests/gamepad.gd)는 별도 폴더에서 기본값과 변경값을 검사한다. [패드 완주](tests/gamepad_campaign.gd)는 키보드 배치를 바꾸고 패드 이벤트로 진행한다. 본편 열한 곳에서 빠른 저장을 남긴 뒤 다른 언어로 불러와 수사 기록과 투자 내역을 대조한다. 마지막 수리와 결말 뒤에는 각각 자동 저장으로 이어간다.
- [번역 목록](tests/localization.gd), [대사 배치](tests/reading.gd), [설정과 재실행](tests/language_menu.gd), [영어 완주](tests/english_campaign.gd)를 함께 확인한다. 메뉴 캡처는 `language_*.png`다. 언어를 바꾼 다음에도 대화의 현재 줄과 열려 있는 사건을 확인한다.

```sh
godot --headless --import
godot --headless --script res://tests/scrapbook_resources.gd
godot --headless --fixed-fps 60 --script res://tests/footwork.gd
godot --headless --fixed-fps 60 --script res://tests/mirrored_motion.gd
godot --headless --fixed-fps 60 --script res://tests/turning.gd
godot --headless --fixed-fps 60 --script res://tests/transitions.gd
godot --headless --fixed-fps 60 --script res://tests/companion_motion.gd
godot --headless --fixed-fps 60 --script res://tests/automation.gd
godot --headless --fixed-fps 60 --script res://tests/chain_fx.gd
godot --headless --fixed-fps 60 --script res://tests/motion_feel.gd
godot --headless --fixed-fps 60 --script res://tests/optics.gd
godot --headless --fixed-fps 60 --script res://tests/save_recovery.gd
godot --headless --fixed-fps 60 --script res://tests/cast_scale.gd
godot --headless --fixed-fps 60 --script res://tests/world_art.gd
godot --headless --fixed-fps 60 --script res://tests/walkers.gd
godot --headless --fixed-fps 60 --script res://tests/resident_motion.gd
godot --headless --fixed-fps 60 --script res://tests/portraits.gd
godot --headless --fixed-fps 60 --script res://tests/campaign_continuity.gd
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
godot --audio-driver Dummy --rendering-method gl_compatibility --script res://tests/field_outline.gd
godot --headless --fixed-fps 60 --script res://tests/field_readability.gd
godot --headless --fixed-fps 60 --script res://tests/upper_routes.gd
godot --headless --fixed-fps 60 --script res://tests/campaign_tram.gd
godot --headless --fixed-fps 60 --script res://tests/campaign_resume.gd
godot --headless --fixed-fps 60 --script res://tests/playthrough.gd
godot --headless --fixed-fps 60 --script res://tests/city_play.gd
godot --headless --fixed-fps 60 --script res://tests/city_platforms.gd
godot --headless --fixed-fps 60 --script res://tests/city_revisit.gd
```

- `scrapbook_resources`는 내장 글꼴 다섯 종과 대표 글자, 라이선스와 그림 네 점을 점검한다. `test_book`은 일곱 사건의 메모 크기와 강조, 별지의 키보드·마우스 입력을 확인한다. `test_workshop`은 부품 클릭 위치와 이름 폭, 선행 조건과 도면의 연결을 확인한다.
- `world_art`는 검열 전후 효과, 가로등과 표지, 와이어 연결, 균열 착지 위치와 행인 겹침을 검사한다. `test_hud`는 본편과 도시 씬에서 발화를 읽어 2줄 높이와 화자, 거짓 증언 표시를 확인한다.
- `automation`은 1화 첫 투자까지 키보드를 쓰고, 이후 테스트 전용 기록에서 이동량, 시간, 하이파이브, 특수 보상 중복을 점검한다. `chain_fx`는 복원과 연계의 음높이와 시점, `motion_feel`은 착지와 예약 입력 경계, `save_recovery`는 저장 손상·종료·마이그레이션을 점검한다.
- `transitions`는 가속·감속·멈춤, 점프 궤적, 정점과 착지 순서, 재점프, 착지 후 첫걸음의 거리와 입력 우선순위를 검사한다.
- `mirrored_motion`은 같은 월드 좌표에서 걷기와 달리기를 양방향으로 실행한다. 첫 출발과 정지 후 재출발, 짧은 회전, 이동 중 반전에서 원화 번호와 접지 횟수를 물리 틱마다 대조한다.
- `turning`은 양방향 회전 3종, 짧은 입력, 첫 틱의 실제 이동량, 9가지 중단 조건을 확인한다. `footwork`는 양방향 보폭과 기동 기관 최대 강화, 접지 시점과 발소리, 벽에 막혔을 때의 정지, 점프 정점의 눈높이, 기능 박탈과 대시를 확인한다. `--fixed-fps`에 30, 60, 144를 각각 넣어 확인한다. `companion_motion`은 세 가지 갱신 간격의 부엉이 추종, 일곱 구역 인물의 방향과 자세, 광장 대화 및 재방문을 확인한다.
- `cast_scale`은 탐정 266컷, 양쪽 방향의 고공 착지, 주민의 대기·발화, 부엉이, 광장과 잔상 크기를 잰다. `walkers`는 행인 4명의 96프레임과 접지를, `portraits`는 초상화와 심문 삽화를 확인한다.
- `campaign_continuity`는 새 기록에서 출발해 좌표 이동과 진행도 주입 없이 키 입력으로 7화까지 진행한다. 확대경 선구매, 조기 판독 방지, 지도를 복원하고도 전차를 타지 않는 경로, 수리 직후 재접속, 크레딧 중복 방지와 재방문을 확인한다. `campaign_tram`은 전차를 타며 동일한 목표를 검증한다. `campaign_resume`은 토비의 두 번째 질문을 포함해 진행 도중 열한 번 이어서 플레이한다. 수로에서는 스위치로 도트 다리를 다시 켜고 수문 위로 올라간다. 재접속 뒤 구매 비용은 도시 저장의 우표 잔액을 기준으로 확인한다. `evidence_input`과 `upper_input`은 실제 조작을 전달한다. `checkpoint_guard`는 입력 검사 도중 저장할 수 없는 순간을 오류로 잡는다. 내장 팩을 확인할 때 이 보조 스크립트는 외부 검사 폴더에 복사한다.
- `growth_economy`는 가격, 모든 레벨 경계, 보상과 명성을 검산한다. `growth_loop`는 첫 6장을 모두 쓰고 재접속한 뒤 긴급 균열까지 이용해 점프를 회복한다. 심문과 오답 보호를 지급한 별도 중앙역 상태에서 제보 취소 및 저장을 검사한다.
- `growth_routes`는 각 균열로 이동해 수거 입력을 검사한다. 배달 세 노선과 오버클럭은 키로 직접 플레이하며 냉각과 등급 경계 시점은 시간을 진행해 확인한다.
- `reconstruction_play`는 아홉 현장을 직접 이동한다. `-- --study=3 --readable`은 온실 채광 회랑 한 곳을 천천히 통과한다. `survey`는 결과표가 아직 열려 있을 때 관측을 막는지 확인한다. `exchange`는 SD 4동작을 5단계로 복원하고 대사마다 도중 복귀를 확인한다. `film_archive`는 오토의 필름을 열기 전에 설계자 일지가 필요한지, 재열람으로 우표나 진행도가 변하지 않는지 확인한다.
- `crossing_play`는 거리 열 경로를 한 번씩 관측한 뒤 저장에서 다시 불러온다. `last_proof`는 얻은 관측 기능의 조합과 세 장면의 조작을 검사한다. 마지막 기능을 사면 재회 대화 전에 `last_proof_input`에서 세 장면을 조작해야 한다.
- [필름 반복 검사](tests/reel_soak.gd)는 매 바퀴마다 한 편을 끝까지 재생하고 여덟 편을 서로 다른 시점에 중단한다. 관측을 한 바퀴 돌린 뒤 카메라와 이동 입력, 우표와 수첩, 무대와 필름의 정리를 확인한다. `-- --loops=8`로 준비 한 바퀴와 여덟 바퀴를 돌면 모두 한 편씩 끝까지 보게 된다. `--fixed-fps`를 빼고 렌더러에서 실행하면 수첩을 읽는 30틱 동안 그림을 준비한 횟수(`ready before L`)와 재생 키를 누른 구간의 최대 프레임 간격(`open film`, 마이크로초)을 확인할 수 있다. 고정 속도 검사는 실제 파일을 읽는 시간보다 빨리 진행될 수 있다. [기록 변경과 취소 검사](tests/film_archive.gd)는 읽기를 마칠 때까지 기다려 앞 장의 그림이 남지 않는지 확인한다.
- `playthrough`는 1화 전 구간을 직접 이동한다. `city_play`는 도시의 조사 지점 사이를 좌표로 이동하고 필요한 기능을 구매한다. 대사, 장치, 사건 보고와 엔딩은 키로 진행한다.
- `city_platforms`는 이동 능력을 부여한 뒤 우체국, 온실, 옥상, 수로의 실제 시작 지점에서 키 입력으로 발판을 통과한다. 30, 60, 90, 120 FPS에서 확인했다.
- [첫 실행](tests/title_boot.gd)에서는 본편 씬을 미리 불러오지 않는다. 준비 중 시작·취소·설정·재시작과 창 종료를 확인한다. [창과 화면](tests/front_display.gd)은 실제 GL에서만 돌린다. [메뉴](tests/front_end.gd)는 마우스와 키보드로 별도 프로필의 새 게임, 두 기록, 다시 시작과 설정을 검사한다. [저장 실패](tests/menu_recovery.gd)는 일부러 쓰기를 막고 닫기와 복구를 확인하므로 일반 완주용 저장 경고 감시기를 쓰지 않는다. [메뉴 완주](tests/front_campaign.gd)는 메뉴에서 시작하고 본편 도중 12번 타이틀로 돌아가 이어 간다.
- `city_revisit`는 1화 완료 기록에서 도시로 넘어간다. 엔딩을 본 저장 상태를 구성한 뒤 승강기 이동, 금고, 15개 수집품, 단서 연결, 벤치, 재개와 초기화를 확인한다. 각 테스트는 별도 저장 경로를 쓴다.
- 렌더링 검사에서는 `--headless`를 빼고 `--audio-driver Dummy`를 쓴다. 진행 테스트 끝에 `-- --capture-dir=<기존 절대경로>`를 붙이면 실제 화면을 저장한다.

## 내보내기

`Windows Desktop`은 실행 파일에 리소스를 포함한다. 씬 필터로 첫 장면만 지정하면 스크립트에서 불러오는 도시가 빠지므로 전체 게임 리소스에서 테스트와 옛 동작 시트를 제외한다. 결과는 로컬 `exports/dlc.exe`다. 글꼴 고지는 `include_filter`에서 포함한다. ZIP을 만들 때 [글꼴별 고지](interface/type) 다섯 개의 본문을 합친 `Font-LICENSES.txt`와 `Godot-LICENSE.txt`를 실행 파일 옆에 넣는다.

[빌드 스크립트](tests/windows_release.ps1)는 검사 코드와 입력 도우미를 프로젝트 밖에 복사하고 그 아래 빈 배포 폴더에서 내장 팩을 확인한다. Godot에 `--main-pack <실행 파일 절대경로> --headless --fixed-fps 60 --script <테스트 절대경로>`를 준다. 원본 프로젝트의 `--path`를 함께 지정하면 누락된 파일까지 원본에서 읽을 수 있다. 창 닫기 테스트에서는 `--fixed-fps`를 뺀다. [오디오 점검](DEBUG_HANDOFF.md)도 참고한다.

## 기획 이어가기

Antigravity CLI에서 동일 대화 하나를 유지한다. 최초 작업 환경에서는 로컬 Git 디렉터리의 `planning/conversation-id.txt`에서 식별자를 읽어 `--conversation`으로 지정한다. 식별자는 공개 저장소에 포함하지 않는다.

영문을 감수할 때는 `./tests/review_dialogue.ps1 -Godot <실행 파일> -English`를 실행한다. [감수 기준](tests/dialogue_review_en.txt)과 함께 실제 대사의 ID, 화자·표정, 한국어 원문과 영어 번역을 장면별로 묶어 보낸다. 원문이 바뀌었거나 영어가 비어 있으면 전송 전에 중단한다. 제안은 로컬에만 보관한다. 물증·수치·거짓 증언과 앞뒤 대화를 대조한 뒤 채택한 번역만 편집한다. 전체 검사의 한국어 감수 절차는 그대로 유지한다.
