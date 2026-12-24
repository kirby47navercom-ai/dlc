# 솔브릿지의 거리와 발판

기준 화면은 가로 1,600px, 세로 900px이다. 첫 골목과 도시의 일곱 필드를 합치면 가로 71,160px이다. 첫 사건의 하역 골목은 나중에 다시 오는 우체국과 같은 장소라서, 구역 수로는 일곱 곳이다. 화면 수는 지도의 전체 폭을 1,600으로 나눠 반올림한 값이다.

| Godot 씬 | 가로 폭 | 화면 수 | 길을 나눈 기준 |
| --- | ---: | ---: | --- |
| [1화 하역 골목](../scenes/main.tscn) | 5,760 | 3.6 | 상자부터 캡슐까지는 점프가 없어도 오간다. 모자와 캡슐 위의 관은 같은 밸브로 이어진다. 발자국은 배수구 옆 바닥에 남는다. |
| [우체국](../city/streets/post.tscn) | 8,200 | 5.1 | 하역장에 다시 오면 빈 관 아래에 모자와 캡슐이 떨어져 있다. 옛 부국장실로 오르는 길은 벽돌 아치 위를 지난다. |
| [증기 전차 중앙역](../city/streets/station.tscn) | 10,400 | 6.5 | 대합실 벤치 발치에 회중시계가 떨어져 있고 2번 선로에는 급제동 흔적이 남는다. 시간표 위 시계실은 철골 기둥이 받친다. |
| [구리 주조소](../city/streets/foundry.tscn) | 9,200 | 5.8 | 주물과 날인은 각 작업대에서 살핀다. 용광로 옆 굴뚝과 위층 열 흔적, 지상 저울과 냉각 펌프가 이어진다. |
| [유리 온실](../city/streets/garden.tscn) | 9,600 | 6.0 | 온실 벽과 화단에서 열감 투시로 흔적을 찾는다. 유리창 틀 위에는 다락이 있고 테라스를 따라 거울 셋을 조사한다. |
| [공중 인쇄소](../city/streets/press.tscn) | 9,600 | 6.0 | 게시판과 활자함을 지나 기송관으로 올라간다. 한 받침대 위의 윤전기 세 대 사이로 종이가 넘어가고 점검 발판마다 판면을 조사한다. |
| [지하 수로](../city/streets/canal.tscn) | 9,600 | 6.0 | 물증은 옆 수로에 걸려 있다. 벽의 첫 단말기에서 다리를 올리고 위쪽 난간의 단말기를 번갈아 작동해 기록 보관소로 간다. |
| [중앙 의회 탑](../city/streets/tower.tscn) | 8,800 | 5.5 | 렌즈와 태양 편집기는 같은 구동축을 따라 놓인다. 잔상은 현장의 두 지점 사이를 움직이고 마지막 렌즈에는 와이어로 오른다. |

## 수첩에서 이어지는 실내 현장

거리 폭에는 [필름에서 재구성한 아홉 현장](reconstruction.md)을 넣지 않았다. 별도 공간의 합은 36,550px이다. 각 [무대](../reconstruction/rooms)의 `Floor/Right` 위치가 오른쪽 카메라 한계를 정한다. `Instruments`에서 실험 장소를, `Route`에서 두 조사 뒤에 열리는 동선을 옮긴다. 방을 나가면 원래 거리와 카메라 범위로 돌아온다.

- [폐쇄 승강장](../reconstruction/rooms/pause.tscn) 3,960px
- [지하 냉각실](../reconstruction/rooms/replace.tscn) 3,760px
- [거울 뒤 응접실](../reconstruction/rooms/cups.tscn) 4,000px
- [온실 채광 회랑](../reconstruction/rooms/flower.tscn) 4,340px
- [원본 보관실](../reconstruction/rooms/punch.tscn) 3,900px
- [윤전기 상부](../reconstruction/rooms/paper.tscn) 4,230px
- [침수 격실](../reconstruction/rooms/boots.tscn) 4,030px
- [물에 잠긴 골목](../reconstruction/rooms/wing.tscn) 3,880px
- [의회 탑 무대 뒤](../reconstruction/rooms/consent.tscn) 4,450px

## 다시 걸어올 때

처음 방문하면 구역의 `Spawn`에서 시작한다. 이미 방문한 곳에 표지판을 통해 걸어 돌아오면, 출발지로 이어지는 표지의 `Arrival` 옆에 선다. 이동 직후 E를 눌러도 원래 구역으로 튕기지 않도록 표지의 조사 범위와 균열의 수거 범위를 모두 피했다.

| 출발지 | 도착지 | 도착지에서 옮길 마커 |
| --- | --- | --- |
| 중앙역 | 우체국 | `Points/East/Arrival` |
| 주조소 | 중앙역 | `Points/Copper/Arrival` |
| 온실 | 중앙역 | `Points/Glass/Arrival` |
| 인쇄소 | 중앙역 | `Points/News/Arrival` |
| 수로 | 우체국 | `Points/Drain/Arrival` |
| 우체국 | 수로 | `Points/Drain/Arrival` |
| 주조소 | 수로 | `Points/Canal/Arrival` |
| 수로 | 주조소 | `Points/Canal/Arrival` |

일반 전차와 저장 이어하기는 구역 시작점을 쓴다. 화물 수레를 되찾으면 중앙역과 주조소·온실 사이에 지름길이 생긴다. 방문한 역을 고르고 F를 누르면 도착지의 `FreightArrival`에 내린다. 승강기로 건너가면 도착지의 승강기에서 내린다. 작업대를 지나쳐 돌아갈 때는 현재 발 위치를 기준으로 방향 그림을 바꾼다.

## 지붕과 높은 통로

[수사 수첩](casework.md)에서 필요한 기록을 골라 E를 누른다. 노선도에서 목적지를 확인하고 현장의 표식을 따라간다. 고층 기록 15건은 아래 일곱 씬의 `Records`에 둔다. 수집품 도감과 별도로 센다.

| 도착지 | 자료의 위치 | 이동 방법 |
| --- | --- | --- |
| [우체국](../city/streets/upper/post.tscn) | 우체국 2층 펀치대 | 방향 도약으로 차양에서 한 번 더 오른다. |
| [중앙역](../city/streets/upper/station.tscn) | 중앙역 고가 시계실 · 중앙역 상부 캣워크 · 중앙역 화물 적재대 | 모아뛰기와 허공 디딤판을 쓰고 주조소를 조사한 뒤 다시 돌아온다. |
| [주조소](../city/streets/upper/foundry.tscn) | 주조소 상부 배수로 · 용광로 배기구 | 상승기류 안에서 W를 유지한다. |
| [온실](../city/streets/upper/garden.tscn) | 온실 거울 뒤 틈 · 온실 위층 다락 | 먼저 높이를 벌고 활공으로 틈을 건넌다. |
| [인쇄소](../city/streets/upper/press.tscn) | 인쇄소 옥상 기송관 · 인쇄소 최상층 보 · 인쇄소 지워진 서고 | 와이어와 활공을 잇는다. 발판 전환을 배워 다시 돌아온다. |
| [수로](../city/streets/upper/canal.tscn) | 수로 상부 수문 · 수로 도트 격실 | 수문을 거쳐 T로 발판을 전환한다. |
| [의회 탑](../city/streets/upper/tower.tscn) | 의회 탑 돔 천장 · 편집기 외벽 첨탑 | 와이어와 오토의 날개로 마지막 높이를 더한다. |

## 2D 뷰포트에서 배치 바꾸기

- 위쪽 길은 각 구역의 `Upper`에서 편집한다. [발판](../city/streets/upper/Deck.tscn)과 [상승기류](../city/streets/upper/Current.tscn)를 옮긴 뒤 [기록](../city/streets/upper/Clipping.tscn)의 `waypoints`를 실제 이동 순서에 맞춘다. 마지막 표식과 자료의 위치가 같아야 한다. `SkyLimit`은 최고점에서 머리가 화면 밖으로 나가지 않게 맞춘다.

1. 첫 사건에서는 `World/Spots`, 도시에서는 `Points`를 선택한다. 인스펙터의 **Show Reach**를 켜면 청록색 사각형이 고정 조사 범위다. 두 지점이 겹치면 붉은 면과 흰 빗금이 생긴다. 게임에는 표시되지 않는다.
2. 개별 그림 대신 해당 조사 지점의 부모 노드를 움직인다. 중심은 노라의 발이 닿는 자리다. `Reach`는 좌우 한쪽 거리다. 지상에서는 인접한 고정 지점의 중심을 최소 440px 띄우고, 거리마다 840px 이상 트인 구간을 한 군데 이상 남겼다. 와이어 고리는 F를 쓰므로 고정 조사 범위에서 제외했다.
3. 위층을 옮길 때는 `Paths`의 발판, 충돌 모양, 기둥과 위에 놓인 지점을 함께 맞춘다. 인쇄소에서는 `WindStart`와 `WindEnd`가 맞바람을 받는 구간이다. 구역 폭을 바꾸면 양 끝 벽, 보도 타일, `Daylight`도 확인한다. 도시 카메라는 양쪽 벽 좌표로 한계를 계산한다. 먼 풍경은 원화 비율을 유지하고 구역 길이에 따라 스크롤 속도가 달라진다. 지상 점프는 화면이 고정되고, 위층에서는 노라의 발이 화면 위 510px 안으로 들어오면 카메라가 최대 288px 올라간다. 두 씬의 `Detective/Follow`에서 세로 위치와 위쪽 한계를 조절한다.
4. [균열과 배달 지점](../growth/Routes.tscn)의 `Area0`은 첫 골목이다. `Area1`부터 `Area7`까지는 위 표의 도시 순서다. `Rescue`와 `Reserve`는 긴급 균열이 번갈아 나타나는 두 곳이다. `Dispatch`는 중앙역의 특급 배달 접수처, `Mail0`부터 `Mail2`까지는 우체국의 배달 목적지다. 이 임시 목표는 아래 테스트에서 고정 조사 지점과 함께 검사한다.
5. [도시 연출](../growth/world/Visuals.tscn)의 `Anchors`에서 증기와 메모 위치를 확인한다. 인물 크기와 카메라 배율은 모든 구역에서 유지한다.
6. 증인이 있는 거리에서 `Points/NPC`는 노라가 말을 거는 자리다. 증인은 화단이나 작업대 옆 보도에 세운다. `Icon`, `Gesture`, `Shade`의 발 위치를 일치시키고 `Glint`와 대화 안내가 머리 위에 오는지 확인한다. 중앙역에서 사건이 끝난 뒤 모이는 주민은 `Square`에서 옮긴다.
7. [행인](../growth/world/Visuals.tscn)의 `Crowd` 아래에서 진행 방향별 발 위치를 조절한다. 양쪽 행인이 증인 앞을 지나는 시점은 증인의 실제 위치와 보행 밀도에 따라 달라진다. 증인의 왼쪽, 바로 앞, 오른쪽에서 각각 멈춰 얼굴과 대화 안내를 확인한다.

### 물증과 설비를 맞추는 순서

- **하역장**에서 [기송관](../scenes/field/PostalLine.tscn)의 `HatOutfall` 안에 `InductionArm/Magnet`을 둔다. `HatFeed`와 `Splitter`가 오른쪽 관으로 이어져야 한다. 오른쪽 끝의 `Mouth`에는 `World/Spots/Capsule/Floating`이 물린다. `Lever/Handle`은 `Manifold` 위에 둔다. 압력을 풀면 두 물건이 각자 `Rest`에 닿은 뒤 `Capsule/Rest/KeyExit`에서 열쇠가 나온다. 조사 안내가 관을 가리면 `prompt_x`와 `prompt_height`를 조절한다.
- **거리**에서는 물증을 받치는 배경과 조사 지점을 함께 편집한다. 우편 분류함은 `Decor/SortingCase`와 `Points/chest`, 온실의 벽과 화단은 `Decor/Plaster`, `Decor/PottingBed`와 `Points/a`, `Points/b`가 짝이다. 수로의 `Decor/SideChannel`에는 수면 높이에 맞춰 물증을 놓는다.
- **인쇄소**의 [윤전기 받침대](../scenes/field/PrintLine.tscn)에서 `Bed`, `Drive`, `Newsprint`, `Impression`을 조절한다. 본체는 `Decor/press11`부터 `press13`까지다. 각 발이 받침대에 닿고 봉인이 해당 점검 발판에 놓여야 한다. 인쇄소와 의회 탑의 `ReplayFrom`과 `ReplayTo`는 노라의 위치에 상관없이 잔상이 지나갈 시작과 끝을 정한다.
- **옥상**의 고정 건물은 `Upper/Decks` 아래 발판에서 `fixed_balcony`를 켜고 `Masonry`와 `Roof`를 맞춘다. `Upper/Records` 아래의 `Paper`는 현장 물증이다. 조사한 다음에도 남는 장비에만 `fixed_equipment`를 켠다. 와이어 받침의 줄은 `Paths/HookLanding/Structure/RailHoist/Trolley/Pin`에 닿게 한다. 열차가 인물과 겹치면 [도시 연출](../growth/world/Visuals.tscn)의 구역별 `Anchors` 아래 `HighLine`을 확인한다.
- **균열**은 [거리 균열](../growth/world/StreetRift.tscn)의 `Crack` 또는 `DeckSeam`에 맞춘다. `rest_at`보다 멀면 금만 남고 `raised_at`보다 가까우면 조각이 떠오른다. 수로 `Area6`의 `Amplifier`와 `Archive`에는 각 발판을 가리키는 `bridge` 메타데이터가 있다. 발판이 사라진 동안 멀리서 균열만 떠 보이지 않는지 확인한다.

## 진행과 저장 검증

- [거리 상호작용](../tests/growth_routes.gd)은 자석을 복원한 뒤 토비와 대화할 수 있는 가장자리에서 E를 누른다. 멀리 있는 균열은 남아 있어야 하며, 대화를 마치고 균열로 걸어가면 수거할 수 있어야 한다. [자동 회수](../tests/automation.gd)와 부엉이 급송도 함께 확인한다.
- [물증 배치](../tests/world_art.gd)는 관과 자석, 지지대, 장치와 물증의 접점을 확인한다. [장치 연출](../tests/mechanisms.gd)은 일반 설정과 화면 움직임 감소 설정에서 낙하 순서, 열쇠가 나오는 시점과 카메라 복귀를 검사한다.

- [배치 검사](../tests/street_layout.gd)는 고정 지점 94곳과 균열, 붉은 봉투, 배달 위치를 합쳐 153곳을 점검한다. 복귀 경로 8개와 양 끝 화면 16장, 중앙역과 인쇄소에서 가장 높이 뛰었을 때 보상 안내와 하늘 경계도 확인한다. 직접 실행할 때는 프로젝트 루트에서 `godot --headless --fixed-fps 60 --script res://tests/street_layout.gd`를 쓴다. 화면 캡처는 [전체 검사](../tests/full_check.ps1)에 포함된다.
- [발판 이동](../tests/city_platforms.gd)은 시작점부터 위층까지 키 입력으로 이동한다. [고층 이동](../tests/upper_routes.gd)은 열다섯 곳을 전부 밟고 저장을 다시 읽는다. [도보 진행](../tests/campaign_continuity.gd)은 노선도를 조사에 쓰되 역 사이를 직접 걷는다. [전차 진행](../tests/campaign_tram.gd)은 같은 사건에서 전차를 이용한다. [화물 수레](../tests/freight.gd)는 처음 가는 역으로 지름길을 쓸 수 없는지 점검한다.
- [배달 검사](../tests/growth_routes.gd)에서 지상 1차, 와이어 2차, 민첩 발놀림을 더한 3차의 도착 시간은 60fps에서 각각 7.50초, 11.53초, 10.20초였다. 해당 구성의 S등급 기준은 15초, 18초, 21초다. 테스트는 도착 후 시계를 등급 경계로 옮겨 보상도 확인한다.
- 첫 사건의 예전 저장본은 상자, 모자, 캡슐, 배수구, 레버, 작업대, 철문과 동쪽 벽 사이의 상대 위치를 새 거리로 환산한다. 오토의 임시 작업대도 같은 방식으로 옮긴다. 저장할 때 `street_layout`에 2가 기록되면 다음부터 다시 환산하지 않는다. 도시 진행은 이전과 같이 구역 단위로 저장한다.
