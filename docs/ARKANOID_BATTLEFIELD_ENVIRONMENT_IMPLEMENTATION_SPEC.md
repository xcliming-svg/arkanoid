# Arkanoid 사계절 전투장 환경 구현 설계서

- 작성일: 2026-12-15
- 대상: C:\GPT-Workspace\arkanoid (현재 main, Godot 4.7.2 Standard / Compatibility)
- 시각 기준: C:\GPT-Workspace\castle-arkanoid의 현재 Godot 환경 구현 및 demo/index.html 활성 Canvas2D 경로
- 상태: 구현 전 설계. 제품 코드·씬·에셋 변경, 실행, Git 반영은 하지 않았다.
- 선행 계약: AGENTS.md, docs/ARKANOID_BATTLEFIELD_DEVELOPMENT_SPEC.md, docs/ARKANOID_BATTLEFIELD_IMPLEMENTATION_PLAN.md 및 현재 전투·드롭 구현. 이 설계는 그 위에 렌더링만 추가하며 기존 전투 규칙을 대체하지 않는다.

## 1. 목표 및 절대 범위

봄·여름·가을·겨울 전장의 흙 바닥, 자갈, 조약돌, 풀, 균열, 잔설, 성벽, 기둥 5종과 해당 깃발·석상, 하단 받침, 성과 기존 전투 캐릭터의 그림자를 기존 화면과 동일한 구도와 원본 가공 방식으로 재현한다. 현재 32 월드 픽셀 그리드와 1024×576 논리 뷰, 카메라·입력·HUD 계약을 그대로 사용한다.

**허용 범위:** 위 환경의 가시 결과를 만드는 최소한의 파생 이미지, 장식 배치·계절 조색·합성 데이터, 환경 렌더링 코드, 그림자 투영/마스크 코드, 필요한 검사·출처 문서. 캐릭터 그림자는 arkanoid에 이미 존재하는 런타임 몬스터 스프라이트를 이용한다. 새 캐릭터 에셋이나 애니메이션은 반입하지 않는다.

**금지:** 원본 시트 전체, demo 전체, source.png, 백업 HTML, 미사용 기둥 4·7, 방벽/설치 그리드·방벽 그림자·숨은 반사판, 배경과 무관한 UI·폰트·몬스터·효과음·이펙트·장식·기능·테스트 조작 패널의 이식, 새로운 날씨/하늘/파티클·계절 조명·랜덤 장식·카메라 규칙. 이미 arkanoid에 있는 몬스터, 공, 드롭, 보호막, 적 봉쇄, 스킬 효과와 HUD는 삭제하지 않는다. 공 및 기타 그림자는 동일 레이어에 나중에 연결할 수 있게 하되 이번에는 신규 표시·에셋·게임 규칙을 추가하지 않는다. 기존 타깃의 디버그 격자와 실제 기능 표시를 구분한다. 안 보이는 에셋도 허용 목록에 없는 것은 저장소, 임포트, PCK에 들어가면 실패다.

계절·기둥 변경은 환경 표시 API로 지원한다. 제품의 계절 선정 규칙은 현재 세션 경로를 유지하고, 기둥 변경 및 돌 토글의 제품 UI·성장/구매·저장 규칙은 임의 신설하지 않는다. 테스트에서 모든 조합을 직접 호출한다. 기본 기둥 ID=5, 조약돌 표시=true는 원본 초기값에 맞춘 기술 기본값이다.

## 2. 조사 근거 및 대상 접점

| 파일 (프로젝트 기준) | 확인 내용 | 이식 판단 |
|---|---|---|
| castle-arkanoid/docs/arena-environment.md | 23개 크롭, 사계절 가공, 성, 그림자, 과거 HTML/Godot 비교 | 환경 결과 기준 |
| castle-arkanoid/tools/bake_arena.py, tools/arena_sources.json | 원본 해시, 크롭, 배치, 조색·노이즈·합성 | 필요한 생성 코드 및 데이터만 재현 |
| castle-arkanoid/scripts/environment/arena_artwork.gd, arena_ground.gd, arena_castle.gd | PNG 내장 Resource, 돌 패치, 성 합성 | 역할과 가공 방식 재사용, 기하 중복 제거 |
| castle-arkanoid/scripts/environment/world_shadow_layer.gd, shadow_mask.gdshader | SubViewport 합집합 투영, 색과 알파 | 공통 그림자 기반으로 적용 |
| castle-arkanoid/scripts/arena.gd, scenes/arena.tscn | 성/바닥 선택, 카메라, 바닥→그림자→배우→성 | 시각 레이어만 참고. Arena 전체 이식 금지 |
| castle-arkanoid/demo/index.html | geometry(), projectedSprite(), footprint(), monsterPose(), rebuildShadows(), drawShadows() | 캐릭터 접지·마스크의 활성 동작 기준. 데모 전투 규칙 복사 금지 |
| arkanoid/scripts/world/battlefield_definition.gd, data/battlefields/*.tres | 네 계절 기하, 32px 셀, 4개 기둥 중심 | 유일한 기하 원천 유지 |
| arkanoid/scripts/world/battlefield.gd, scenes/world/battlefield.tscn | Camera2D, display, projection_zoom, HUD 기하와 역변환 | 환경 준비/적용 책임 추가, 기존 좌표 계약 유지 |
| arkanoid/scripts/ui/battle_screen.gd, scenes/battle/battle.tscn | WorldViewport, HUD, apply_battlefield()의 롤백 | 환경 적용을 기존 트랜잭션에 통합 |
| arkanoid/scripts/world/combat_view.gd | 현재 흙 대신 불투명 두 사각형, 격자, 성벽 위치선 및 실제 전투 표시 | 임시 배경 제거/QA 전용화. 배우·실제 상태 표시 보존 |
| arkanoid/tools/check_pack.gd, export_presets.cfg, assets/README.md, .gitignore | 공개 Git, all_resources Web, 테스트 제외, 라이선스 조건 | 신규 산출물 전수 허용 목록 검사 |

참조 Godot의 환경 문서는 devel 199051a를 과거 기준으로 기록한다. 작성 시점의 위 코드와 원본 폴더 목록을 읽었으나 현재 파일 SHA-256 및 실제 화면을 재측정하지 않았다. 참조와 대상에 기존 사용자 변경이 있으므로 구현 시 HEAD·상태·해시를 기록하고 보존한다. 참조 프로젝트는 읽기 전용이다.

## 3. 월드 기하 및 픽셀 규약

| 계절/ID | W×H 월드 px | 그리드 열×행 | wall_top / wall_bottom | 기준 배율 | 흙 RGB | 기둥 중심 X (월드 px) |
|---|---:|---:|---:|---:|---|---|
| 봄 spring | 1024×576 | 32×15 | 480 / 569 | 1 | 159,155,115 | 32,288,736,992 |
| 여름 summer | 1280×720 | 40×19 | 608 / 711 | 1.25 | 120,139,96 | 40,360,920,1240 |
| 가을 autumn | 1536×866 | 48×23 | 736 / 855 | 1.5 | 150,118,83 | 48,432,1104,1488 |
| 겨울 winter | 2048×1158 | 64×31 | 992 / 1144 | 2 | 164,175,181 | 64,576,1472,1984 |

- 기존 BattlefieldDefinition.CELL=32, CAP_HEIGHT=22, CASTLE_MARGIN=36과 tower_centers(), grid_size(), front_field_rect(), bottom_band_rect()를 그대로 사용한다. 바닥 전체는 [0,W)×[0,H), 장식의 활성 범위는 wall_top 전까지다. 충돌·정지선·배치 제한은 기존 시뮬레이션의 값이다.
- 텍스처의 32px 타일은 원본에서 잘라 가공한 결과다. 모든 원본을 32×32라고 해석하거나 일반 리사이즈/보간하지 않는다. 월드 네이티브 크기에서 합성한 뒤 현재 Camera2D로 한 번 축소한다. 모든 환경·마스크 텍스처 NEAREST, 필터/밉맵으로 인한 흐림과 경계 침범 방지.
- 현재 Battlefield.configure()의 inset 반올림, display.size/world_size 및 field_to_view()/view_to_field()를 보존한다. 1024×576 뷰의 봄·여름 전체 폭, 가을 1022px(좌우 1), 겨울 1018px(좌우 3)을 유지한다. 외곽 여백은 참조 환경의 #0c0e14를 WorldViewport 내부에서만 표현하는 것을 제안하며 전역 clear_color나 다른 화면을 변경하지 않는다. 여백은 입력 불가.
- 성은 월드 네이티브 부품을 반복 합성하므로 확대 전장에서도 부품 자체 크기를 배율만큼 늘리지 않는다. HUD는 독립 Control이다. 하단 받침 #3b3e44는 HP UI 뒤에 배치하고 그림자 실루엣에서 제외한다.

## 4. 에셋 허용 목록과 재현 가능한 생성

원본 경로:
- C:\GPT-Workspace\castle-arkanoid\demo\🏰 MEDIEVAL KINGDOMS — SIDE-SCROLLER TILESET
- C:\GPT-Workspace\castle-arkanoid\demo\🎁 FREE DEMO

두 폴더 목록을 확인했다. 본편 10개 시트 및 무료 PNG 1개 중 기존 환경 생성기가 실제 사용하는 것은 아래 3장뿐이다. FREE DEMO는 이번 반입 0개다. 시트는 읽기만 하며 arkanoid로 복사하지 않는다. 원본 SHA-256 기대값은 기존 bake_arena.py의 값이며 실제 재해시는 구현 단계에서 수행한다.

| 번호 | 원본 파일명 | 기존 생성기 SHA-256 |
|---|---|---|
| 1 | 1. Medieval Terrain & Cobblestone Ground.png | d568f1589df1ad6fb41c611ac9a37a5e370aa385e1e81139bbfe31de3abd5c1e |
| 3 | 3. Medieval Castles & Royal Architecture.png | ad030bb8d8aba22912ca2a1756070b5b61002aed1d325720fbdc70ff1f61cd34 |
| 9 | 9. Medieval Nature, Forest Edges & Farmland.png | 91f49d4e200abff64a9b54ffb67597a34ee8d0ee48a08fd7594ccf26a1d011c2 |

### 4.1 크롭 전수 목록 (좌상단 x,y 및 w×h; 23개)

| ID | 시트 | x,y | 원본 크기 → 사용 크기 | 용도 |
|---|---:|---|---|---|
| wideStone | 3 | 1,24 | 30×8 → 32×8 | 성 몸통 |
| wallCapCrop | 3 | 225,2 | 30×22 → 32×22 | 흉벽 상단 |
| roundBody3 | 3 | 38,58 | 20×5 | 기둥 2/3/8 몸통 |
| roundWindow | 3 | 38,48 | 20×15 | 기둥 2/3/8 창 |
| roof2 | 3 | 36,34 | 24×14 | 기둥 2 |
| roof3 | 3 | 68,35 | 24×25 | 기둥 3 |
| roof8 | 3 | 228,36 | 24×22 | 기둥 8 |
| nativeHead5 | 3 | 136,34 | 16×29 | 기둥 5 |
| nativeHead6 | 3 | 161,38 | 30×25 | 기둥 6 |
| narrowLeft3 | 3 | 38,58 | 3×5 | 기둥 5 |
| nativeCenter6 | 3 | 45,58 | 6×5 | 기둥 5/6 |
| narrowRight3 | 3 | 55,58 | 3×5 | 기둥 5 |
| wideLeft10 | 3 | 38,58 | 10×5 | 기둥 6 |
| wideRight10 | 3 | 48,58 | 10×5 | 기둥 6 |
| windowEnd5 | 3 | 46,53 | 4×5 | 기둥 5 |
| windowEnd6 | 3 | 46,55 | 4×3 | 기둥 6 |
| smallFlag | 3 | 138,195 | 16×14 | 기둥 3 깃발 |
| statue | 3 | 6,228 | 20×28 | 기둥 6 석상 |
| dirt | 1 | 1,65 | 30×30 → 32×32 | 흙 |
| gravelA | 1 | 132,68 | 25×25 | 자갈 |
| gravelB | 1 | 163,67 | 25×26 | 자갈 |
| pebble | 9 | 128,224 | 32×32 | 돌 표시 패치 |
| grass | 9 | 32,64 | 32×32 | 여름 풀 |

30→32 확대는 흙에서 원본 열 14와 행 14를 각각 2개 삽입, wideStone에서 열 14를 2개 삽입, wallCapCrop에서 열 13을 2개 삽입한다(0-based). 전체 이미지 stretch 금지. 그 외 크기는 원본 그대로. alpha 보존. 시트 1,3,9 외 입력은 거절한다.

### 4.2 산출물 및 출처

기존 생성기와 동일한 결과 포맷을 유지한다. 제안 경로는 res://assets/environment/ (기존 assets 관례, NOTICE 포함 규칙 활용).
- art/spring.tres, summer.tres, autumn.tres, winter.tres: 각각 PNG RGBA를 내장한 BattlefieldArtwork Resource, 전체 지형+마지막 32px의 선택적 돌 패치 행.
- art/castle.tres: 위 18개 성 조각의 명명된 Rect2i 아틀라스만. 18×32=576 폭, 32 높이. 그 외 영역 투명.
- NOTICE.txt: SakPix, Medieval Kingdoms — Side-Scroller Tileset, https://sakpix.itch.io/medieval-kingdoms-side-scroller-tileset, 원본/크롭/가공/권리 범위.
- 생성 도구 tools/bake_battlefield_environment.py 및 tools/battlefield_environment_sources.json: 기존 tools/bake_arena.py, arena_sources.json의 해당 부분을 읽어 재현. 입력은 명시적 --source-root, 출력은 대상의 지정 폴더. 외부 원본을 상대 프로젝트에 복제하지 않는다. Python/Pillow/NumPy는 개발 시에만 사용, 런타임 의존 없음.
- 원본 및 산출물 해시/크롭/위치/가공 버전 기록은 도구 매니페스트와 검사 로그에 남긴다. 모든 입력 검증 후 임시 폴더에서 5개 생성 및 대조하고 성공 시에만 교체한다. 누락·해시 불일치·범위 오류 시 기존 결과를 유지한다. 같은 입력의 디코딩 RGBA 및 메타데이터는 결정적이어야 한다. 압축 바이트는 버전 차이를 별도 기록한다.

**라이선스 게이트:** 참조 NOTICE는 기존 castle-arkanoid 저장소 및 Pages에서의 5개 가공 리소스에 대해 소유자 권한 확인을 기록한다. 새 공개 arkanoid 저장소에 자동으로 동일 권리가 적용된다고 단정하지 않는다. 공개 Git/Pages 및 게임 배포 권리 범위를 확인하기 전에는 파생 이미지도 공개 커밋/배포하지 않는다. 필요 시 대상의 이미 존재하는 private local/drop_economy 패턴처럼 승인된 파생 결과만 ignored local 경로 또는 승인된 CI 복원 경로에 보관하는 방식으로 별도 결정한다. 임시 QA의 외부 원본 접근은 런타임 절대경로 의존이나 패키지 포함을 허용하지 않는다. 에셋 경로의 최종 선택 및 CI 보안 등록은 권한 확인 후 이루어지며 임의 배포하지 않는다.

## 5. 바닥과 사계절 장식의 재현

### 5.1 공통 가공

1. 원본 dirt의 휘도 L=0.2126R+0.7152G+0.0722B, 기준색 (119,84,62)의 휘도와 차이 d를 각 계절 RGB에 적용한다. d<0이면 0.50*d, 아니면 0.58*d. 반올림·0~255 제한·알파 유지. 위 규칙으로 gravelA/B도 조색.
2. 30px 원본을 §4의 픽셀 복제로 32px 패턴화. 봄은 단일 패턴, 나머지는 원본 위상 롤 16개: (행=(i*11+5)%32, 열=(i*7+3)%32). 바깥 2px 고정, 3px 혼합, 내부 결 대비 0.85. 원본 hash01(x/32,y/32,241)로 선택한다. 기존 생성기의 uint32 연산 및 floor(x+0.5) 반올림을 그대로 사용한다. 매 실행 랜덤 금지.
3. [0,W)×[0,H) 전체 흙 채움. 성벽 투명 픽셀 뒤도 비지 않는다. 바닥 패턴은 아래 경계에서 잘린다. 자갈 위치와 타입, 돌 위치·좌우 반전, 여름 풀·가을 균열·겨울 눈 위치는 원본 arena_sources.json의 spring/wide 값을 그대로 옮긴다. 배치 수량/좌표를 새로 정하지 않는다.
4. 봄 자갈은 원본 800×383 기준 좌표를 W/800, wall_top/383으로 반올림하며 봄 돌은 기존 spring 위치 그대로. 확대 전장은 겨울 wide 배치를 x-(2048-W)/2, y-(992-wall_top)으로 이동한 후 교차하는 것만 그린다. 음수 위치 및 우측/상단/하단의 투명 잘림을 동일하게 처리.
5. 조약돌은 base*0.70+원본 RGB*0.30. 원래 flip과 alpha 유지. 돌 패치는 월드 전면 경계에서 미리 잘라 각각 32×32의 투명 영역에 저장. 바닥+자갈+계절 효과는 영구, 조약돌만 show_stones로 켜고 끈다. 돌 숨김 시 풀/균열/눈/자갈이 사라지면 실패.

### 5.2 계절 효과

| 계절 | 기존 가공/꾸밈 | 재현 기준 |
|---|---|---|
| 봄 | 황록빛 흙·자갈·돌 | 단일 흙 패턴, spring 원래 배치, 풀·균열·잔설 추가 금지 |
| 여름 | 녹색 흙, 풀, 자갈·돌 | grass RGB=base*0.42+(97,123,78)*0.58+(L-95)*0.42, 원본 알파 그대로, wide 배치 |
| 가을 | 갈색 흙, 균열, 자갈·돌 | 기존 cracks(): Bresenham 6개 주 선분, 두 분기(j=1,3), #584533, alpha 0.64, 공통 끝점 중복 합성 유지 |
| 겨울 | 회청색 흙, 불규칙 잔설, 자갈·돌 | 기존 5개 회전 타원, 53×41/15×12 공간 노이즈, 성긴 가장자리, smoothstep, max alpha 합집합, 1/16 양자화. RGB(208,216,218) 혼합. 눈 위치와 돌의 반전된 최종 픽셀에 따라 alpha*=1-0.65*min(1,snow/140) |

기존 bake_arena.py의 sites(), hash01(), noise(), dirt_variants(), cracks(), snow_mask(), season_art()를 수식 및 seed까지 재사용한다. 기존 JSON 위치를 손으로 재배치하지 않는다. 겨울 눈은 이미지 가공이지 입자/날씨 시스템이 아니다. 참조의 실제 픽셀과 생성 결과가 다르면 원인을 찾고 원본 결과를 우선한다. 임의 보정으로 보기 좋게 바꾸지 않는다.

## 6. 성벽과 기둥 합성

공통: 벽 top은 wall_top, cap 높이 22, wideStone은 top+22부터 y step 8, 가로 step 32로 반복, wall_bottom에서 컷. cap을 그린 후 4개 기둥을 같은 ID로 합성. 높이는 실제 계절 wall_bottom에 따른다. 가장 높은 깃발을 수용하기 위해 합성 원점 y=top+1-25-12=top-36, 텍스처 크기 W×(bottom-origin_y). 투명 배경, alpha blend, nearest. 최종 ImageTexture 한 장을 화면과 성 그림자에 공유한다. 성에 계절색, 접촉 띠, 별도 입체광을 추가하지 않는다.

| ID/전환 순서 | 기존 조합 | 위치·크기 규약 |
|---|---|---|
| 5 (기본) | 좁은 사각 머리·몸통·창 하단 | head_y=top+4-27; 16×29 머리 중심; 몸통 x=center-6, 3+6+3 폭, 5px 반복; windowEnd5 center-2, body_y |
| 2 | 원형 몸통/창, roof2 | x=center-10; body y=top+16부터 5px 반복; 창 top+1; roof top+1-14 |
| 8 | 원형 몸통/창, roof8 | 동일, roof top+1-22 |
| 3 | 원형 몸통/창, roof3, 깃발 | 동일, roof top+1-25; smallFlag x=center-1, roof_top-12 |
| 6 | 넓은 사각 머리·몸통·창 하단·석상 | head_y=top+4-21; 30×25 머리; 몸통 x=center-13, 10+6+10 폭, 5px 반복; windowEnd6 center-2, body_y; statue center-10, bottom-28 |

전환 순서 [5,2,8,3,6]. 모든 계절×5 기둥의 20조합을 지원한다. 같은 시즌/기둥이면 재합성하지 않는다. 기둥만 바꾸면 ground texture, camera, HUD, 전투 시뮬레이션 상태는 유지하고 성 텍스처와 해당 그림자 캐스터만 갱신한다. 계절 변경이면 기존 ID와 돌 표시를 유지하면서 기하 및 지형·성·그림자 extent를 같이 교체한다.

## 7. 환경 씬과 연결 설계

### 7.1 제안 파일/역할 (이름은 신규 구현안)

| 경로 | 책임 |
|---|---|
| scripts/world/environment/battlefield_artwork.gd | 불변 PNG payload, field/경계 검증, atlas regions/sites decode |
| scripts/world/environment/battlefield_ground.gd | 흙/자갈/계절 효과 및 선택 돌 draw, 다시 그리기 최소화 |
| scripts/world/environment/battlefield_castle.gd | 성 아틀라스 준비, 순수 합성/캐시 |
| scripts/world/environment/battlefield_environment.gd | 환경 상태·리소스 준비/적용/실패 원자성, 성 캐스터 관리 |
| scripts/world/environment/world_shadow_layer.gd, shadow_mask.gdshader | 공통 투영 및 접촉 마스크 합성 |
| scenes/world/battlefield.tscn, scripts/world/battlefield.gd | 기존 카메라에 환경 자식 연결, prepare/commit API |
| scripts/ui/battle_screen.gd | 기존 초기 준비 및 apply_battlefield 롤백에 연결 |
| scripts/world/combat_view.gd | 임시 배경 제거/시험 전용화, 캐릭터 그림자 입력 제공 |
| tools/bake_battlefield_environment.py, tools/battlefield_environment_sources.json | 위 최소 5개 아트 생성·검증 |
| tests/battlefield_environment_runner.gd, tests/ui/battlefield_environment_probe.* | 자동 검사 및 네이티브/격리 Web 캡처 |
| tools/check_pack.gd | 신규 필수 환경 리소스 및 금지 원본·검사 도구 패키지 검사 |

선호하는 구조: 기존 Battle/World/WorldViewport/Battlefield를 유지. Battlefield 자식 Environment 아래 Ground(z=-2), CastShadows(z=-1), ContactShadows(z=-1, cast 뒤), Castle(z=2), BottomBand(성 아래 UI 받침 영역, 그림자 제외). CombatView(z=1), Camera2D 기존. 여백은 WorldViewport에서 camera 영향 없는 CanvasLayer나 같은 효과의 국소 렌더 처리. 월드 계층은 카메라를 공유하고 HUD는 현재대로 World TextureRect 위 별도 Control. Ground는 불투명 흙을 월드 전체 그린다. 참조 레이어 순서를 유지하되 활성 공/봉쇄/보호막 등 기능 표시가 성의 불투명 픽셀 뒤에서 판독 불가해지는 경우 해당 기존 기능 표시만 별도 최상위 월드 draw로 분리하고 비교 검증한다. 그림자 때문에 캐릭터/공 위치나 게임 상태를 바꾸지 않는다.

CombatView._draw()의 #19232c, #25323d 사각형과 #79848e 임시 벽 경계선, 32px 디버그 격자는 제품 환경 위에 중첩하지 않는다. 필요하면 테스트에서만 명시적으로 그린다. 실제 enemy.blockade_active/line, player.fields, enemy units/variants/HP/상태, drops, projectiles, balls, shield는 유지한다. 사용자가 요청하지 않은 설치 모드/방벽 시스템을 복사하지 않는다.

### 7.2 환경 API 및 원자적 전환

제안 공개 계약(구현 시 정적 타입):
- prepare_environment(definition, pillar_id, show_stones) -> 준비 결과: ID/기하/크롭/디코딩/텍스처/투영 데이터를 검증하되 기존 노드·상태 미변경.
- commit_environment(prepared) -> bool: 검증된 동일 프레임의 ground/castle/mask extent/pillar/stone 설정 적용.
- select_pillar(id:int) -> bool: 현재 definition 기준 준비 후 적용. [5,2,8,3,6] 외 거절.
- set_show_stones(value:bool) -> void: 선택 패치만 redraw. 변경 없으면 no-op.

BattlefieldDefinition이 월드 기하의 단일 원천이다. 아트에 field, wall_top, wall_bottom이 중복 기록되어 있으면 로드 시 canonical과 완전 일치해야 한다. 아트 값으로 카메라·시뮬레이션 크기를 바꾸지 않는다. 자료 ID, 모든 regions와 패치 위치/행 길이, 이미지 크기, 비어 있지 않은 PNG, 성 조각 목록, 양수 크기·유한 transform 확인. 계절당 전체 지형+32px 높이, 패치 수*32<=W, 각 돌 패치는 전면 범위와 교차해야 한다. 오류를 다른 계절/빈 성공으로 위장하지 않는다.

BattleScreen._ready()는 기존 configure 성공과 환경 준비까지 완료한 뒤 super._ready()를 호출한다. 초기 실패 시 prepared=false, 기존 router의 실패 처리로 현재 화면·세션·저장을 보호한다. apply_battlefield()는 새 definition/환경 후보 준비 → 기존 카메라 적용 → HUD relayout 성공 확인 → 환경 commit → combat_view.configure 및 기존 성공 반환 흐름을 사용한다. 실패 시 이전 definition, display/zoom, HUD, 환경 텍스처, 그림자 extent·caster, pillar/stone 및 현재 세션 ID를 복원/유지한다. 세션 커밋은 기존 호출자가 성공 후 수행한다. 캐스터 등록 등 늦은 실패가 가능하면 준비 단계에서 해소하고 rollback 경로를 테스트한다. 재진입/스킬 트리 왕복/일시정지/종료 시 참조·시그널·SubViewport 해제. 저장 V1에 새 필드를 추가하지 않는다.

## 8. 공통 그림자 시스템 (성 + 기존 캐릭터)

### 8.1 공통 수학과 마스크

모든 투영은 월드 픽셀 기준이다. 데모 LIGHT.dx=.069, stretch=.30, castAlpha=.18, contactAlpha=.36, color=#211c23. 광원은 좌하단, 그림자는 우상단. cast/contact를 각각 투명 마스크에서 먼저 합집합(source-over alpha union)으로 합성하고 최종 색과 opacity를 각 마스크에 한 번 적용한다. 캐스터별로 .18 색칠해 겹치는 부분이 과도하게 어두워지는 방식 금지. 접촉과 투영을 서로 다른 프로필로 유지한다.

공통 projection(sprite_origin, base_y, stretch=.30, edge_y=0, compression=1, lift=0, direction=.069)의 참조 정의:
- dy=origin.y-base_y
- origin_x=origin.x-direction*dy+direction*lift
- origin_y=edge_y+(base_y+stretch*dy-.30*lift-edge_y)*compression
- Transform2D의 X축=(1,0), Y축=(-direction,stretch*compression). flip은 실제 텍스처 좌우 반전과 피벗을 함께 반영한다. 캐릭터 기존 화면의 정수 앵커/반올림을 유지한다.

WorldShadowLayer는 씬 로컬. 기존 참조의 투명 SubViewport/독립 World2D/NEAREST/disable_3d/gui_disable_input 및 shader의 texture alpha 사용. 마스크 extent는 W×H, 카메라 축소는 최종 월드 텍스처에만 적용. static 성 투영은 계절/기둥 변경시에만 재생성. 동적 캐스터가 있을 때는 static 마스크와 dynamic을 합집합한 뒤 한 번 tint한다(별도 static 캐시의 색칠된 결과를 중첩하지 않음). 알파 마스크/별도 접촉 레이어는 필요한 만큼만 두며 측정 전 복잡한 캐시 계층 추가 금지. 빈 contact는 투명.

### 8.2 성 그림자 (필수)

성벽·기둥·깃발·석상이 합성된 동일 texture의 알파를 투영한다. base_y=world_size.y, stretch=1.30, edge_y=wall_top, compression=.30/1.30, lift=0. 성의 진짜 접지점은 보이는 월드 아래 방향이므로 접촉 띠 없음. 하단 HP 받침은 마스크 제외. 기둥 변경 후 기존 캐스터를 교체 갱신하고 이전 기둥 실루엣을 남기지 않는다.

### 8.3 캐릭터 그림자 (필수, 새 에셋 금지)

참조 Godot 환경에는 성 캐스터만 구현되어 있고 데모 HTML의 drawShadows()가 캐릭터의 활성 기준이다. arkanoid의 기존 CombatView는 snapshot의 u.rect와 u.atlas로 기존 local/legion/spritesheet.png의 각 영역을 그린다. 이 텍스처 및 실제 표시 자세를 같은 프레임에 그림자 입력으로 사용한다. 32px 셀이라는 이유로 모든 캐릭터의 실제 보이는 발을 rect.end.y로 가정하지 않는다. 프레임 영역과 스케일, 피벗, 실제 알파를 대조한다.
- 알파>=128인 픽셀의 bottom(최대 y+1), left, right, 열마다 가장 아래 불투명 y를 캐시한다. bottom-4 이상인 연속 열을 foot span으로 묶는다. 프레임/region 변경 시 갱신, 같은 region 매 프레임 readback 금지.
- 현재 캐릭터가 화면에 실제 표시하는 rect/atlas/scale/flip/alpha를 사용해 발 위치와 투영을 계산. 데모의 hover/bob/flip 수식은 해당 상태가 실제 기존 arkanoid 표시에도 존재할 때만 반영한다. 새 보행/부유/뒤집기 연출·몬스터 분류 또는 데모 이동 로직을 이식하지 않는다.
- 접촉 마스크: 참조 footprint()의 broad band x-1,y-2,w+3, 높이 small=3(그 외 4), alpha=.44*pose alpha; core는 small일 때 ceil(W/1024), 아니면 2, x,y-core(일반은 y-1), 폭 w+1, alpha=(small && core>1 ? .70 : .85)*pose alpha. 반올림 및 flip 시 span 좌표를 정확히 역전. 부유 표시가 실제 존재하면 참조의 좁은 접점 폭 max(5,round((right-left)*.55))과 lift/bob 감쇠를 적용. 접촉 전체 tint .36.
- 실제 기존 rect에 프레임의 native size와 다른 배율이 있으면 발·투영도 동일하게 변환. hit_flash/변종 테두리/HP/방어막·아이콘·파티클은 실루엣 입력에서 제외한다. 시각상의 물체 알파만 사용한다.
- 죽음/제거/숨김/필드 불일치/종료 시 마스크 즉시 정리. CombatView가 유효하지 않거나 스프라이트를 읽을 수 없는 경우 기존 fallback 표시를 유지하고 해당 그림자만 비표시 및 진단 기록. 새 이미지로 메우거나 다른 몬스터 팩을 반입하지 않는다. 그림자 의무 QA는 실제 기존 스프라이트가 준비된 환경에서 검증한다.
- snapshot ID와 실제 draw identity의 안정성을 확인한다. 개별 캐스터가 노드가 아닌 데이터일 때는 owner+stable identity로 등록/갱신/해제 또는 프레임 일괄 제출 API 사용. 배열 인덱스를 장기 ID로 오인하지 않는다. frame당 하나의 mask 갱신으로 표시 프레임과 맞춘다.

### 8.4 확장 계약 (공, 기타 물체는 연결하지 않음)

씬 로컬의 add_caster(owner) / update_caster(handle, texture/region, pose, profile) / remove_caster(handle) / set_extent(extent) / invalidate()를 기본 계약으로 하고, 접촉 geometry는 별도 옵션으로 전달한다. Sprite 기반과 snapshot 기반의 소비자를 지원하되 실제 없는 범용 추상화/Autoload를 추가하지 않는다. 동일 texture/region/pose면 no-op. owner tree_exiting 시 자동 제거 및 이중 해제 방지. pose는 world rect/alpha/flip/lift/base_y, 투영 프로필은 stretch/compression/색·alpha 그룹. 원형/각형 마스크도 향후 텍스처 또는 작은 procedural mask로 공급 가능하다. 공은 데모에 짧은 각형 투영·접촉 구현이 있음을 확인했으나 이 설계에서는 추후 확장용으로만 기록한다. 확장성 검사는 테스트 전용 가상 마스크로 등록/이동/삭제를 검증하며 제품에 공 그림자, 방벽 그림자 또는 임의 caster를 활성화하지 않는다.

성+캐릭터가 겹치는 영역의 cast alpha는 합집합에 대한 .18 한 번이다. 정지 상태 성만 있을 때 매 프레임 합성 금지. 이동 캐릭터에서 프레임 정합성을 유지하고 새 Viewport/Texture/노드를 매 프레임 생성하지 않는다. 원본 캐릭터와 그림자만 움직이며 전투 판정/저장에는 영향을 주지 않는다.

## 9. 구현 순서 및 완료 기준 (E01~E10)

| ID | 작업 | 완료 증거 |
|---|---|---|
| E01 | 현재 HEAD/변경 보호, 원본 3장·23크롭·활성 참조·권한 확인 | 원본 해시·매니페스트·파일 허용 목록·권리 상태 |
| E02 | 최소 5개 아트 생성기 및 immutable Resource | 참조 5개와 decoded RGBA/메타데이터 비교, 같은 입력 재생성, 실패 보존 |
| E03 | 사계절 바닥 및 돌 토글 | 4계절×표시/숨김, 영역/크롭/풀·균열·눈·위치 확인 |
| E04 | 5종 성 합성 및 받침 | 20조합 실제 크기·픽셀·기둥 중심·깃발/석상/클립 비교 |
| E05 | 공통 투영/접촉 레이어 및 성 캐스터 | 색·투영·겹침·extent·기둥 교체·해제·캐시 검사 |
| E06 | 실제 기존 캐릭터의 그림자 및 향후 캐스터 API | 실제 atlas와 rect, 발 span, 움직임·겹침·사망·정리 및 가상 caster 테스트 |
| E07 | Battlefield/BattleScreen/CombatView 연결 | 초기화·전환·rollback·기하·HUD·실제 전투 표시·기존 저장 유지 |
| E08 | 에셋 격리, 패키지·출처 검사 | PCK 필수 파일, 허용 5개, NOTICE, 금지 원본/도구/미사용 에셋 0개 |
| E09 | 실제 Native/Web 환경 비교 및 회귀 | §10 시각 조합/입력/콘솔/테스트·결과 로그 |
| E10 | 요구사항 전수 대조 및 수정 루프 | 모든 실패 원인 수정·재검증, diff 확인, 남은 위험 명시 |

## 10. 검증 전략

### 10.1 자동 검사

기존 tests/battlefield_runner.gd, tests/combat_integration_runner.gd, tests/legion_runtime_runner.gd, tests/drop_economy_runner.gd 및 실제 관련 검사를 보존한다. 환경 전용 runner는 원본과 독립 기대값으로 geometry(월드, 4개 기둥, cap, 영역), 5개 산출물, 23크롭, 이미지 알파/좌표, 토글, 마스크 투영, atlas frame feet, 잘못된 ID/파일/해시/region/extent/누락 PNG/캐스터, 반복 전환 및 rollback을 검사한다. 테스트가 같은 함수를 호출해 기대값을 재산출하는 자기검증에 그치지 않는다.

- 4×5×2=40 환경 상태를 순회: 계절·기둥·돌 표시/숨김 전 조합. 5→2→8→3→6→5 및 spring→summer→autumn→winter→spring 두 회 이상, 동일값 no-op, 같은 시즌 기둥 변경 시 카메라 불변, 계절 변경 시 pillar/stone 보존.
- invalid ID/null/실패 이미지/HUD relayout 실패를 주입. 상태·카메라·HUD·session·텍스처·마스크·기존 combat snapshot 보호 확인.
- 성 합성 origin/clip, 돌 alpha/flip, 색/좌표, 참조 원본 및 아트 해시 대조. 눈과 균열이 돌 숨김으로 사라지지 않아야 한다.
- 그림자 fixture에서 불투명 두 캐스터가 겹치는 부분이 단독 캐스터와 같은 cast alpha(.18, 반올림 오차 한 단계), 접촉은 .36 프로필, 받침 제외. 캐릭터 발 span/flip/배율/pose 동기화 및 등록/해제/장면 전환, 멈춤/재개 검사. 누수·잔상·지연 콜백 확인.
- 제품의 몬스터·공·드롭·봉쇄·스킬·보호막·입력·저장 및 UI 기존 테스트 회귀. 화면 변화가 충돌·밸런스 수치 변화로 이어지면 실패.

### 10.2 실제 화면 및 비교

환경만 표시한 기준 캡처에서 Ground, stones, cast, contact, Castle, bottom band를 레이어별로 비교하고 합성 결과를 측정한다. 동적 배우/HUD는 환경 기준 비교에서 분리하지만 최종 제품 화면에서는 반드시 함께 검증한다. Native 월드 해상도 및 논리 1024×576에서 40조합 비교(80 결과쌍 목표). 추가로 1365×768, 1280×800, 853×480 등 비정수/비16:9 조건의 계절별 HUD/입력/여백 검증. 참조 Godot 및 HTML의 동일 상태를 고정하고 실제 창, WebGL에서도 수행한다. QA 빌드는 격리하여 제품 테스트 노출 금지.

기존 참조 문서의 과거 측정치는 네이티브 RGB 완전 일치율 98.73~99.00%, 1024×576 비교에서 채널 최대 오차>3 비율 ≤0.012%였다. Web의 가을/겨울 비정수 스케일에서는 >3 비율 각각 최대 0.75%/0.22% 기록. 이것은 새 arkanoid의 측정 결과가 아니다. 본 이식에서는 먼저 가공 아트의 decoded RGBA/메타데이터 일치(100%)를 요구하고, 순수 환경 Native 캡처의 >3 비율 ≤0.012%를 목표로 한다. Web은 같은 엔진·동일 기준 이미지에서 위 과거 수준 이하를 목표로 하며 초과 시 원인 조사, 사용자 승인 없이 기대값 완화 금지. 단순 전체 면적 수치뿐 아니라 성 윤곽·기둥·장식 위치·그림자·경계 ROI를 비교하며 누락/잘못된 조합/위치 오차는 수치와 무관하게 실패한다. 캐릭터는 다른 시뮬레이션/atlas를 사용하므로 데모 캐릭터와 직접 동일 픽셀을 요구하지 않고 같은 대상 프레임의 실루엣·발·투영 및 기존 표시 결과를 비교한다.

실제 게임 HUD/HP/스킬 버튼/상태 표시와 성의 겹침, 입력 역변환 및 여백 클릭 거절, 적 봉쇄·공 및 스킬 시인성, pause/resume 및 진입 반복을 확인. 스크린샷, overlay/diff, metrics.csv, 실패 로그, 플랫폼·버전·실행 ID를 build/battlefield_environment/<run-id>/에 남긴다. 자동 검증만으로 실제 화면 통과를 주장하지 않는다.

### 10.3 실행·패키지·성능 검사

기존 Godot 4.7.2 콘솔/템플릿과 현재 Web preset을 유지. 프로젝트의 verify.ps1, 기존 전투·드롭 검증 도구, tools/ui/final_acceptance.ps1의 현재 적용 범위를 읽어 중복 없는 일괄 검사로 묶는다. 환경 전용 실행기를 build/battlefield_environment/run_all.ps1에 작성하고 해당 명령에 대한 승인을 받은 뒤 실행한다. 예시 실행 단계(실제 명령 경로와 시간 제한은 구현에서 확인):
```powershell
godot --version
godot --headless --path . --import
godot --headless --path . --script res://tests/battlefield_runner.gd
godot --headless --path . --script res://tests/battlefield_environment_runner.gd
godot --headless --path . --script res://tests/combat_integration_runner.gd
godot --headless --path . --script res://tests/legion_runtime_runner.gd
godot --headless --path . --script res://tests/drop_economy_runner.gd
.\tools\verify.ps1 -Godot <Godot console path> -Export
```
기존 툴이 해당 테스트를 이미 포함하면 중복 실행하지 않는다. 신규 검사 성공 마커 ARKANOID_BATTLEFIELD_ENVIRONMENT_OK와 종료 코드, 실패 수 0, 실제 로그를 함께 확인. native QA는 실제 창, Web QA는 격리 빌드와 Chromium 콘솔 확인. tools/check_pack.gd의 isolated PCK 검사는 5개 환경 아트, 환경 스크립트/셰이더, NOTICE 포함 및 원본/미사용 조각/개발 데이터/QA 미포함을 확인한다. export_filter=all_resources 특성상 경로 제외뿐 아니라 실제 PCK 파일 목록을 검사한다. 기존 UI/몬스터/드롭 및 다른 프로젝트 자산에 대한 검사를 약화하지 않는다. 라이선스 게이트가 해결되지 않았으면 공개 배포는 차단하고 로컬 테스트만 수행한다.

성 정지 및 동일 입력 갱신 없음, 동적 그림자 이동, 겨울 최대 월드와 실제 적 수에서 frame time·메모리·노드 수·Viewport 갱신 횟수를 기존 기준과 비교한다. 측정하지 않은 FPS 보장/성능 주장은 금지한다. 정적 합성은 이벤트 시, 동적 마스크는 실제 상태 변화 시에만 갱신. 실패 시 원인 수정→영향 항목→회귀 검사 반복. HEAD 및 Git diff --check로 관련 없는 변경이나 기존 사용자의 변경 덮어쓰기 없는지 확인. commit/push/deploy는 별도 승인.

## 11. 구현 착수 지시 및 보고 형식

구현 에이전트에는 AGENTS.md와 이 파일 및 기존 Battlefield/Combat 설계를 먼저 읽게 한다. E01~E10의 실제 구현 목록을 고정하고 소스 참조의 현재 버전·해시를 확정한 후 순서대로 구현한다. 원본 폴더에는 쓰지 않는다. 관련 없는 에셋·기능은 복사하지 않는다. 테스트용 전환 UI를 제품에 노출하지 않는다. 실행 시 필요한 명령 승인을 별도로 받는다. 검사 실패의 원인을 수정하고 재실행한다.

완료 보고: E01~E10별 변경 파일/연결/검사/증거/PASS·FAIL·NOT_RUN(사유)·N/A. 실제 구현과 필수 검사를 모두 통과한 항목만 분자에 포함. 별도 라이선스·공개 배포·실제 Native/Web·사용자 시각 QA 상태와 차이 원인을 기록. 현재 문서 작성 시점에는 구현 및 실행 검증은 NOT_RUN이며 기존 참조의 수치를 대상의 실적으로 사용하지 않는다.

### 명시한 기술 선택 및 미확정

- “성 캐릭터”는 성과 이미 존재하는 전투 캐릭터 양쪽 그림자 구현으로 해석했다. 신규 공/방벽/기타 그림자는 미포함.
- 기존 참조의 기둥 기본 5/돌 표시 true와 전환 API를 사용하되 제품 UI/저장/진행 규칙은 신설하지 않는다.
- 환경 리소스 이름·경로, 씬 분리, 상태 API, 국소 여백색, 신규 테스트 파일 및 목표 비교 기준은 기존 구조와 참조 검증을 바탕으로 제안한 기술 설계다.
- 현재 사용 중인 실제 화면, 원본 및 결과의 해시, 현재 캐릭터 atlas별 피벗/alpha, 공개 arkanoid에 대한 아트 배포 권한은 구현 착수/검증 단계에서 확인해야 한다. 참조의 기존 5개 파일을 읽어 확인하는 것과 그대로 반입·공개하는 것은 구분한다.
