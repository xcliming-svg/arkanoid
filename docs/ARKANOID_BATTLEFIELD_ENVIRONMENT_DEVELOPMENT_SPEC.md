# 사계절 전투장 환경 개발 상세 기획서

대상 `C:\GPT-Workspace\arkanoid` · Godot 4.7.2 Standard / GDScript / GL Compatibility · 구현 전

[환경 원본 명세](ARKANOID_BATTLEFIELD_ENVIRONMENT_IMPLEMENTATION_SPEC.md) · [기존 전장 설계](ARKANOID_BATTLEFIELD_IMPLEMENTATION_PLAN.md) · [기존 전장 개발 규격](ARKANOID_BATTLEFIELD_DEVELOPMENT_SPEC.md) · [구현 시작 명령](#9-구현-시작-명령)

## 1. 구현 AI의 작업 계약

구현 요청을 받으면 이 문서 E01~E10을 기준으로 **코드·씬·생성기·테스트를 실제로 작성하고 연결**한다. §8의 단일 PowerShell 실행기로 검증하고 실패 원인을 수정한 뒤 같은 실행기로 재검증한다. 원본 명세 §3~8의 모든 수치·크롭 표·공식과 §10의 검사 조건을 함께 적용한다. 여기서 생략된 세부 수치도 유효하다. 문서만 다시 작성하고 종료하지 않는다.

- 기존 전장 문서의 중립 배경과 미구현 아트 전제는 이번 환경 명세로 갱신한다. 실제 진행은 현재 `scripts/main.gd`의 `request_stage_start()`와 `Combat.SEASONS`가 결정한다. 수동 환경 전환은 테스트에서만 호출한다.
- 바닥, 선택적 조약돌, 계절별 장식, 성벽·기둥 5종, 깃발·석상, 받침, 성과 기존 몬스터의 그림자만 구현한다. 성 합성 범위를 물리 경계로 사용하지 않는다. 세션, 충돌·정지선, 전투 수치, 스폰, 적 봉쇄, 드롭 정산, 스킬, 입력, HUD 좌표, 저장 V1을 유지한다.
- 공·방벽·기타 그림자, 설치 모드, 숨은 반사판, 기둥 4·7, 신규 선택 UI·저장·성장, 새 캐릭터·애니메이션, 날씨·광원·임의 장식은 제외한다. 전역 clear color, Autoload, 엔진 버전과 웹 스레드 설정을 바꾸지 않는다.
- `C:\GPT-Workspace\castle-arkanoid`는 읽기 전용이다. 원본 시트, demo, HTML, 백업, source.png, FREE DEMO, 타 프로젝트 전체 씬·스크립트·검사 패널을 대상에 복사하지 않는다. 참조 프로젝트에서 editor/import를 실행해 캐시나 UID를 만들지 않는다.
- 허용된 로컬 변경과 검증까지만 진행한다. 사용자 파일 폐기, 브랜치 전환, Git add/commit/push, 비밀 등록, CI 실행·배포, 의존성 임의 설치는 수행하지 않는다. 관련 없는 변경은 보존한다.

| 단계 | 완료에 필요한 결과 | 주요 증거 |
|---|---|---|
| E01 | 작업 전 상태, 허용 입력·크롭, 출처 및 권리 구분 확인 | baseline.json, sources.json, 경로별 권한 기록 |
| E02 | 아트 5개 생성·검증·교체와 실패 복구 | 2회 생성 및 참조 비교, 손상 주입 로그 |
| E03 | 네 바닥과 돌 토글 | 8개 상태의 바닥·패치 차이 |
| E04 | 성 합성, 기둥 전환과 받침 | 성 20개 조합의 픽셀·위치·캐시 검사 |
| E05 | 성 투영과 공통 마스크 | 합집합·접촉·교체·정적 갱신 검사 |
| E06 | 기존 몬스터와 그림자의 프레임 동기화 | 실물 아틀라스, 이동·제거·가상 caster 검사 |
| E07 | 실제 전투 화면과 원자적 전환 | 실패 주입 전후의 카메라·HUD·세션·전투 비교 |
| E08 | 에셋과 제품 PCK 격리 | 실제 파일 목록, NOTICE, 필수·금지 목록 검사 |
| E09 | 자동 회귀, Native·Web 실화면과 성능 | 실행 로그, 캡처, metrics.csv, perf.csv |
| E10 | 전수 대조, 수정·재검증과 보고 | checks.json, 변경 내역, 최종 판정표 |

## 2. E01 기준선과 에셋 경계

1. 편집 전 SE 파일·Git 도구로 양쪽 HEAD, 브랜치, staged/unstaged/untracked, 수정할 파일의 현재 내용과 적용되는 AGENTS.md를 확인한다. 작업 시작 시점의 원문과 기존 변경을 구분해 보존한다. 작성 시 조회한 대상은 main `0255255`이며 환경 원본 명세와 드롭 문서 2개는 미추적이었다. 참조 HEAD는 `2519a20`이다. 실행 시 현재 값으로 다시 확인한다. 변경된 참조가 있으면 HEAD와 별도로 실제 읽은 입력의 해시를 남긴다.
2. 루트 README, 프로젝트 설정, export_presets.cfg, .gitignore, assets/README.md, 위 세 설계, 전투 인수인계·봉쇄·드롭 문서 및 해당 코드·테스트를 확인한다. `scripts/main.gd → battle_screen.gd → battlefield.gd / combat_view.gd`와 `combat_world.gd → legion_simulation.gd`의 실제 호출 경로를 확인한다.
3. 참조의 `docs/arena-environment.md`, NOTICE, `tools/{bake_arena.py,arena_sources.json,compare_arena.py}`, `scripts/environment/`, `scripts/arena.gd`, `data/arena/art/`, `demo/index.html` 활성 Canvas2D 함수를 읽는다. 1·3·9번 시트의 **실측 SHA-256**을 원본 §4의 기대값과 대조한다. 파일명만 확인해서 통과시키지 않는다. 23개 크롭은 이름·순서·시트·좌표·크기를 비교하고 실제 입력 크기 안에 있어야 한다.
4. 작업 전 기준은 파일 조회로 고정한다. 해시·도구 버전 등 명령이 필요한 실측은 §8 실행기의 첫 단계에서 한꺼번에 수행한다. 성능 비교가 필요하므로 편집 전 버전을 보존한 격리 사본 또는 동일 소스임이 입증된 기존 자료를 확보한다. 기존 작업 트리를 되돌려 기준을 만들지 않는다.
5. 새 공개 저장소의 소스 공개, 게임 포함 배포, Pages 배포 권리를 따로 확인한다. 기존 참조의 허가를 그대로 적용하지 않는다. 권한 미확정 시 **로컬 QA용**으로만 기존 ignore 규칙 아래 `res://local/battlefield_environment/art/`를 사용하고 `git check-ignore`와 추적 여부를 확인한다. 파생물 5개는 Git 수집 대상에서 제외한다. 로컬 이용도 불가능하면 실제 생성과 의존 검사는 NOT_RUN으로 남기고 독립 구현·fixture 검사는 계속한다.
6. 출처는 `assets/environment/NOTICE.txt`에 SakPix, Medieval Kingdoms — Side-Scroller Tileset, 원본 §4.2 URL, 3개 입력, 크롭·조색·합성 내역, 사용·재배포 범위와 미확정 사항을 기록한다. 공개 반입 근거가 확인되고 해당 방식이 승인된 경우에만 `assets/environment/art/`를 채택한다. 두 디렉터리를 동시에 패키징하지 않는다. 로드 경로는 단일 상수로 관리하고 다른 경로로 자동 대체하지 않는다. 로컬 경로를 사용한 경우 클린 체크아웃과 CI에서 복원 전 전투 진입·배포가 차단됨을 보고한다.

## 3. E02~E03 생성기와 지형

### E02 재현 가능한 5개 리소스

- `tools/battlefield_environment_sources.json`에 원본 §4의 23개 항목, 시트별 기대 해시, 가공 버전, 계절 팔레트, spring/wide 배치의 수치와 순서를 보존한다. 참조 JSON의 3번 시트 순서 그대로 성 조각 18개를 추출한다. 이름 정렬로 슬롯을 바꾸지 않는다.
- `tools/bake_battlefield_environment.py`는 명시적 `--source-root`와 허용된 출력 위치만 받는다. 원본은 읽기 전용이며 실행기에서 경로를 해석한다. Python 3, Pillow, NumPy는 개발 도구에만 사용한다. 입력 3장의 해시, 중복·누락·추가 키, 범위와 치수를 모두 확인한 뒤에만 처리한다.
- `scripts/world/environment/battlefield_artwork.gd`의 `BattlefieldArtwork extends Resource`에 png, field, wall_top, wall_bottom, sites, regions를 타입 지정해 저장한다. PNG를 RGBA8로 디코딩한다. 크기·타입·빈 payload·잘못된 영역을 거부한다. 공유 Resource에 현재 선택이나 캐시를 쓰지 않는다. 기존 `BattlefieldDefinition`이 기하를 소유한다.
- 네 계절 파일은 각 `<season>.tres`에 W×(H+32) PNG 하나를 내장한다. `castle.tres`는 576×32, 18개 Rect2i만 허용하며 사용하지 않은 픽셀은 투명해야 한다. 30→32 변환은 흙 열·행 14, wideStone 열 14, wallCapCrop 열 13을 각각 두 번 더 복제한다. 일반 리사이즈를 금지한다.
- 실행별 임시 폴더 두 곳에서 재생성한다. 참조 5개와 후보 두 세트의 디코딩 RGBA, 영역·좌표·순서·경계를 전수 비교해 **100% 일치**를 요구한다. 대상 클래스와 스크립트 경로는 대상 계약으로 별도 검증한다. 파일 SHA, 디코딩 SHA, 버전과 압축 차이는 구분한다. 참조 리소스를 대상에서 실행하지 않고 데이터만 읽는다.
- 전체 세트 검증 후 같은 볼륨의 준비 폴더와 이전 세트를 교환한다. 교체 중 실패하면 이전 5개를 복구하고 실패를 기록한다. 원본 누락·해시 불일치·범위 초과·PNG 손상·교체 도중 실패를 격리 fixture에 주입해 이전 해시가 유지되는지 검사한다. 원본을 손상시켜 시험하지 않는다.

### E03 독립 기대값과 그리기

아래 수량은 참조 JSON에서 `sites()`의 교차 조건을 적용한 값이다. 테스트 기대값으로 고정하고 런타임 기하에 복제하지 않는다. 수량과 함께 각 좌표·타입·반전 순서도 대조한다.

| 계절 | 월드 / 열×행 | top / bottom | 흙 RGB | 자갈 / 돌 | 추가 장식 | 논리 표시 폭 |
|---|---|---|---|---|---|---|
| spring | 1024×576 / 32×15 | 480 / 569 | 159,155,115 | 12 / 6 | 없음 | 1024 |
| summer | 1280×720 / 40×19 | 608 / 711 | 120,139,96 | 16 / 6 | 풀 6 | 1024 |
| autumn | 1536×866 / 48×23 | 736 / 855 | 150,118,83 | 23 / 10 | 균열 시작점 24 | 1022 |
| winter | 2048×1158 / 64×31 | 992 / 1144 | 164,175,181 | 40 / 18 | 잔설 타원 5 | 1018 |

1. 원본 §5 및 참조 생성기의 palette, hash01, noise, dirt_variants, sites, cracks, snow_mask, season_art를 수식·seed·호출 순서까지 대조한다. uint32 오버플로, floor(x+0.5), 봄 단일 패턴과 그 외 16개 위상, 자갈 좌표 변환, wide 기준 이동과 음수 클립을 유지한다.
2. 흙을 월드 전체에 채운 뒤 자갈·계절 효과를 합성한다. 여름 풀의 알파, 가을 Bresenham 양 끝점 중복, 겨울 눈의 max 결합과 1/16 양자화를 검사한다. 돌은 좌우 반전 후 해당 위치의 적설량으로 알파를 조정하고 전면 경계에서 잘라 마지막 32px 행에 저장한다.
3. `battlefield_ground.gd`는 본체 (0,0,W,H)를 그대로 그리고 표시 시에만 i번째 (32i,H,32,32)를 sites[2i], sites[2i+1]에 겹친다. 좌표쌍 길이, 패치 수×32 ≤ W, 각 패치와 전면의 교차, 투명 여백을 확인한다. 모든 텍스처는 NEAREST, 밉맵 없음, 월드 1배로 그린다. 토글은 redraw만 요청하고 같은 값은 무시한다. ON/OFF 차이가 패치 밖에 한 픽셀이라도 있으면 실패다.

## 4. E04~E06 성과 그림자

이 절의 신규 런타임 파일은 `scripts/world/environment/` 아래에 둔다. 공개 API와 준비 결과, 핸들에 정적 타입을 지정하고 .gd는 탭·UTF-8·LF를 유지한다.

### E04 성 한 장 합성

`battlefield_castle.gd`는 유효한 18개 조각을 분리해 재사용한다. 원점은 (0, top−36), 크기는 W×(bottom−top+36)이다. 월드 x를 32씩 이동하며 top+22부터 wideStone을 8px씩 bottom 직전까지 찍고 cap을 top에 덮는다. 마지막 조각은 잘라낸다. `tower_centers()`의 네 중심에 같은 ID를 적용한다. 아래에서 c는 중심 X다.

| 순서 | 합성 규칙 |
|---|---|
| 5 | head_y=top−23, 폭 16. body_y=head_y+29, x=c−6에서 3+6+3. 창 끝은 c−2, body_y |
| 2 | roundBody3을 c−10, top+16부터 반복. roundWindow는 c−10, top+1. roof2는 c−12, top+1−14 |
| 8 | 2와 같은 몸통·창에 roof8을 c−12, top+1−22에 배치 |
| 3 | 같은 몸통·창에 roof3을 c−12, top+1−25에 배치. 깃발은 c−1, roof_top−12 |
| 6 | head_y=top−17, 폭 30. body_y=head_y+25, x=c−13에서 10+6+10. 창 끝은 c−2, body_y. 석상은 c−10, bottom−28 |

몸통은 5px 반복한다. 머리·창·지붕·부속을 원본 순서로 덮는다. 합성한 ImageTexture 하나를 성 표시와 성 caster가 공유한다. 캐시 키는 계절·기둥·아트 버전이다. 같은 조합에서 다시 합성하지 않는다. 받침은 `bottom_band_rect()`에 #3b3e44로 따로 그려 HP 뒤에 놓고 실루엣에서는 제외한다. 20개 조합의 중심·윤곽·상단 깃발·하단 석상·끝 행을 기준 이미지와 비교한다.

### E05 공통 투영과 합집합

- `world_shadow_layer.gd`와 `shadow_mask.gdshader`는 씬별로 소유한다. 투명 SubViewport, 별도 World2D, W×H, NEAREST, 3D·GUI 입력 비활성, 평상시 UPDATE_DISABLED를 사용한다. 변경을 모아 각 필요한 마스크당 프레임 한 번만 UPDATE_ONCE를 요청한다.
- `dy=origin.y−base_y`. 위치는 `(origin.x−0.069×dy+0.069×lift, edge_y+(base_y+stretch×dy−0.30×lift−edge_y)×compression)`이다. X축 (1,0), Y축 (−0.069, stretch×compression)에 실제 스프라이트 배율·반전을 적용한다. 일반 투영은 stretch=0.30, edge_y=0, compression=1, lift=0이다.
- 성은 base_y=H, stretch=1.30, edge_y=top, compression=0.30/1.30, lift=0이다. 정적 투영은 계절·기둥 전환 때만 교체한다. 이전 실루엣과 접촉 띠가 남으면 실패다.
- 성의 무색 정적 알파와 동적 캐릭터 알파를 동일 cast 마스크에서 source-over로 결합한다. 접촉은 별도 마스크다. 각각 결합 후 #211c23을 한 번만 입히고 cast 0.18, contact 0.36을 적용한다. 빈 마스크는 투명해야 한다. 검사용 불투명 사각형 둘의 겹침·단독 cast 알파는 모두 약 46/255, 불투명 contact는 약 92/255다. 채널 오차 한 단계만 허용한다. 실제 발 밴드의 부분 알파는 따로 계산한다.
- `add_caster(owner)`, `update_caster(handle, texture, region, pose, profile)`, `remove_caster(handle)`, `set_extent(extent)`, `invalidate()`를 구현한다. 동일 입력은 no-op이다. 잘못된 소유자·해제된 핸들·비유한 값·잘못된 크기는 기존 상태를 보존한다. owner.tree_exiting과 명시적 제거가 겹쳐도 한 번만 해제한다. 가상 마스크의 등록·이동·삭제는 테스트 전용이다.

### E06 기존 몬스터와 같은 프레임 사용

1. 현재 `CombatView._draw()`의 snapshot 획득을 프레임 준비 시점으로 옮겨 본체와 그림자에 같은 데이터 한 벌을 제공한다. `configure()` 직후 첫 표시, 전투 해제, 필드 불일치도 처리한다. `enemy.units[].instance_id`는 현재 `legion_simulation.gd`에 있다. 전투 바인딩 세대와 묶어 식별하거나 화면 소유자별 일괄 교체를 사용한다. 배열 순번이나 몬스터 종류 ID를 장기 키로 쓰지 않는다. tick만으로 정지 여부를 판단해 드롭 정산 화면을 멈추지 않는다.
2. 기존 `res://local/legion/spritesheet.png`와 실제 `u.atlas`, `u.rect`를 사용한다. 텍스처·region별로 한 번만 알파≥128의 left, right(배타), bottom=max_y+1, 열별 최대 y를 구한다. 최대 y≥bottom−4인 연속 열을 (x,w)로 묶는다. 빈 영역은 제외한다. GPU readback과 노드·텍스처 생성을 매 프레임 반복하지 않는다.
3. sx,sy는 rect 크기 / region 크기다. 현재 표시 기준 발 Y는 rect.y+bottom×sy, 발 X는 rect.x+x×sx, 폭은 w×sx다. 반전 시 x 대신 region.width−x−w를 적용한다. 원본의 반올림 시점과 피벗을 확인하고 투영에도 배율을 한 번만 적용한다. 현재 표시에는 별도 bob·hover·flip이 없으므로 새 동작을 넣지 않는다.
4. 활성 HTML의 몬스터 호출은 small=true다. 화면상의 x,y,w를 반올림하고 w≥1로 한다. broad는 (x−1,y−2,w+3,3), 알파 0.44×pose alpha다. core=ceil(W/1024), (x,y−core,w+1,core), 알파는 core>1이면 0.70, 그 외 0.85에 pose alpha를 곱한다. 원본 §8.3의 일반·부유 분기는 실제 표시 상태가 있을 때만 쓴다. hit_flash 색, 테두리, 보호막, HP, 상태 아이콘은 제외한다.
5. 사망·숨김·마지막 개체 제거·재바인딩·필드 불일치·종료 시 이전 동적 마스크를 즉시 비운다. 일시정지는 표시와 그림자를 함께 고정한다. 시트 누락 시 기존 대체 표시와 진단을 유지하고 해당 그림자만 생략한다. 이 경로를 실물 그림자 PASS로 인정하지 않는다.

## 5. E07 실제 화면 연결과 실패 복구

- `scenes/world/battlefield.tscn`의 Camera2D를 유지한다. `Battlefield/Environment` 아래에 Ground(z=−2), CastShadows와 ContactShadows(z=−1, 이 순서), Castle(z=2), BottomBand를 둔다. `battle_screen.gd::bind_combat()`가 동적으로 추가하는 CombatView는 z=1로 설정하고 같은 Battlefield의 그림자 소비자를 주입한다. 중복 생성·시그널 중복 연결을 막는다.
- `scripts/world/battlefield.gd`의 configure, display, projection_zoom, inset 반올림, 좌표 변환과 HUD 기하 반환 계약을 유지한다. 기존 테스트의 독립 configure 호출과 두 인스턴스 공유 리소스 사용도 검사한다. 여백 #0c0e14는 WorldViewport 내부에만 적용한다. 가을 좌우 1px, 겨울 좌우 3px에서 입력을 거절한다.
- `battlefield_environment.gd`가 현재 definition, pillar_id=5, show_stones=true, 텍스처와 캐스터를 소유한다. `prepare_environment(definition, pillar_id, show_stones)`는 정식 카탈로그와 대조한 불변 후보 또는 실패를 반환한다. 현재 노드·카메라는 건드리지 않는다. `commit_environment(prepared) -> bool`은 소유자·세대와 준비 상태를 확인한 후 await 없이 한 프레임에 교체한다. 이전 상태는 성공 확정까지 유지한다.
- `select_pillar(id:int) -> bool`은 [5,2,8,3,6]만 받고 성과 해당 투영만 갱신한다. `set_show_stones(value:bool) -> void`는 돌 그리기만 바꾼다. 계절 변경은 기존 기둥·돌 선택을 보존한다. 같은 값은 재생성 없이 성공한다.
- `combat_view.gd`에서 #19232c·#25323d 사각형, #79848e 선과 디버그 그리드만 제거 또는 시험 격리한다. 봉쇄선, 장판, 몬스터·변종·보스 HP·방어막·경고, 드롭·회복 표시, 투사체·공·플레이어 보호막은 유지한다. 특히 wall_top−1 보호막과 기둥의 겹침을 확인한다. 가려지는 기능 표시만 같은 snapshot을 쓰는 상단 월드 레이어로 분리하고 좌표·판정은 유지한다.

| 상황 | 처리 순서 | 실패 시 보존할 값 |
|---|---|---|
| BattleScreen._ready | definition·환경 준비 → configure → 환경 적용 → 월드 텍스처 연결 → super._ready → 기존 geometry 5개 확인 | prepared=false로 기존 router 실패 처리. 기존 화면·저장·세션 유지 |
| apply_battlefield | 이전 상태 보관 → 후보 준비 → configure → _try_relayout → 환경 commit → CombatView.configure → 성공 반환 | 이전 definition·카메라·display·zoom, _view_rect·월드 Control·실제 HUD 배치, 환경 텍스처·extent·캐스터·선택, combat 바인딩과 snapshot |
| request_battlefield | 기존 main.gd가 성공 반환을 받은 뒤에만 session.battlefield_id 기록 | 실패 전 ID와 진행 상태 |
| 종료·재진입 | 연결 해제, 동적 제출 취소, 마스크·텍스처 참조 해제, 이전 세대 콜백 무시 | 다음 씬에 잔상·중복 입력·노드 누수 없음 |

기존 롤백은 이전 configure만 다시 호출한다. HUD 성공 뒤 commit이 실패하면 이미 변경된 HUD도 복구해야 한다. 가능하면 실패 가능한 작업을 준비 단계에서 끝낸다. 실패 주입으로 복구 직후와 다음 렌더 프레임의 상태를 모두 대조한다.

## 6. E08 제품과 QA의 격리

1. `tools/check_pack.gd`의 기존 폰트·UI·스킬 41종·legion·드롭 6종·테스트 제외 검사를 보존한다. `export_presets.cfg`는 Web, all_resources다. assets 하위 txt 포함 규칙과 tools/docs/tests/build 제외 규칙을 실제 PCK에서 확인한다. 필요한 경우에만 좁게 보완한다.
2. 제품 export의 index.pck를 별도 최소 프로젝트에서 마운트한다. 전체 목록을 재귀 수집하고 변환된 .remap, .res, .gdc, .import 및 대응되는 내부 경로까지 원본 논리 경로에 매핑한다. 검사기 자체 파일은 마운트 전 목록으로 구분한다. 필수 5개·스크립트·셰이더·NOTICE 존재, 아트 로드·디코딩, 18개 성 영역, 허용되지 않은 환경 파일 0개를 검사한다.
3. 원본·시트·개별 크롭·다른 기둥·데모·개발용 매니페스트·생성기·시험 스크립트·캡처가 Git 변경 목록, 대상 임포트, 제품 PCK에 섞이지 않았는지 각각 확인한다. 승인된 기존 타 기능 자산은 그대로 유지한다. 격리 QA 빌드는 제품 export와 출력 경로·시작 씬을 분리하고 제품 설정에 테스트 진입점을 추가하지 않는다.
4. 참조 Godot를 구동해야 할 때는 실행용 최소 사본을 프로젝트 밖의 격리된 임시 경로에 준비한다. 읽기 전용 원본에는 쓰지 않는다. 허용된 참조 데이터만 사용하고 원본 시트·demo 전체를 복제하지 않는다. HTML은 원본을 읽기만 하는 localhost 서버와 브라우저 세션에서 제어한다. 패키지와 런타임에는 외부 절대 경로가 없어야 한다.

## 7. E09 검증 설계

### 자동 검사와 실패 주입

`tests/battlefield_environment_runner.gd`를 추가한다. 기하 기대값·원본 크롭 표·참조 해시·손계산 fixture를 제품 함수와 독립적으로 유지한다. headless는 데이터와 상태를, 렌더 결과는 실제 창과 WebGL에서 검사한다.

- 4계절 × 5기둥 × 돌 2상태 = **서로 다른 키 40개**를 확인한다. 5→2→8→3→6→5와 봄→여름→가을→겨울→봄을 각각 두 바퀴 이상 순회한다. 같은 값 재호출, 기둥만 바꿀 때의 지형·카메라·HUD 불변, 시즌 전환 시 선택 유지, 독립 인스턴스 간 상태 분리를 검사한다.
- null, 미등록 계절·기둥, 위조된 기하, 누락·손상 PNG, 잘못된 region·패치·extent, 무효 caster, 비활성 카메라, viewport 크기 불일치, HUD 실패와 늦은 commit 실패를 주입한다. 초기 진입 거절과 진행 중 전환 실패를 나눠 §5 보존값과 저장 V1 무변경을 검증한다.
- 실제 시트로 발이 프레임 하단보다 위에 있는 사례, 복수 span, 확대된 rect, 변종·보스, 겹침과 이동·사망을 확인한다. flip·빈 프레임 등 부족한 조건은 합성 fixture로 보충한다. 공·HUD·보호막의 신규 투영이 없어야 한다. 마커 `ARKANOID_BATTLEFIELD_ENVIRONMENT_OK`는 runner의 실패 수가 0일 때만 출력한다.

### Native와 Web 화면 비교

1. `tests/ui/battlefield_environment_probe.tscn`과 .gd, `tools/compare_battlefield_environment.py` 및 필요한 브라우저 검사 코드를 작성한다. 같은 장면을 고정한 후 실제 렌더 완료를 기다려 캡처한다. 파일 키는 플랫폼/계절/기둥/돌/해상도/레이어다. 누락·중복·이전 실행 파일을 거부한다.
2. 참조의 `arena_environment_test.gd`와 `compare_arena.py`는 5번 기둥에서만 돌 숨김을 검사해 24상태·48행이다. 참조 원본을 수정하지 않고 독립 검사 도구에서 **모든 기둥**에 ON/OFF를 적용한다. HTML의 floorStyle, roof, sceneryStyle 값과 실제 적용 상태를 확인한다. 참조 Godot 및 HTML 결과의 출처와 차이를 구분한다.
3. Native는 월드 원본과 1024×576에서 각각 40쌍, 총 **80쌍**을 대조한다. WebGL도 40상태의 논리 화면을 별도 수집한다. Ground·돌·cast·contact·Castle·받침과 최종 합성을 분리한다. 순수 환경 비교에서는 배우와 HUD를 제외하고 실제 제품 화면 검증에서는 모두 표시한다. 다른 게임의 캐릭터와 직접 픽셀을 비교하지 않는다.
4. `metrics.csv`에는 기준 출처, 상태 키, 이미지 크기, 정확 일치율, RGB 채널 중 최대 절댓값이 3을 넘는 픽셀 수/전체 수, 평균·최대 오차, 관심 영역과 판정을 기록한다. 원본·결과·50% overlay·8배 diff를 저장한다. 순수 환경 Native 목표는 초과 비율 ≤0.012%다. 참조 문서의 Web 비교 수준은 봄·여름 ≤0.001%, 가을 ≤0.75%, 겨울 ≤0.22%다. 같은 비교 조건에서만 사용하며 과거 값을 새 실적으로 쓰지 않는다. 초과는 원인을 조사하고 해결 전 PASS 처리하지 않는다. 윤곽·장식 누락·위치 오류는 전체 수치와 무관하게 실패다.
5. 실제 Windows 창과 Chromium WebGL에서 1024×576, 1365×768, 1280×800, 853×480의 네 계절을 점검한다. 실제 스테이지 1·5·9·13 진입 경로, 여백 거절·월드 왕복·마우스/터치, HP·스킬 버튼·봉쇄·공·보호막·드롭 가독성, 정지/복귀·스킬 트리 왕복·재진입을 확인한다. 사용자 저장과 분리된 QA 세션을 쓴다. 브라우저 콘솔·페이지 오류와 실제 조작 기록을 남긴다.
6. 동일 기기·화면·seed·적 수·관측 구간에서 변경 전후를 비교한다. 정지 성, 캐릭터 이동·겹침, 겨울 최대 월드를 포함한다. 프레임 시간 중앙값과 p95, 메모리, 노드 수, 성 합성 횟수와 마스크 갱신 수를 기록한다. 같은 입력의 추가 합성 0회, 마스크별 한 프레임 최대 1회, 반복 진입 후 해제 대기 프레임을 거쳐 누적 증가가 없는지 확인한다. 비교 근거가 없는 성능 주장은 하지 않는다.

## 8. PowerShell 단일 실행과 E10 판정

### 사용자에게 보이는 실행은 하나로 묶는다

구현 AI는 파일·Git 조회와 편집을 SE 등 전용 도구로 처리한다. 코드·검사·도구를 준비한 뒤 Git 제외 경로 `build/battlefield_environment/run_all.ps1`에 전체 절차를 작성한다. **단계별 PowerShell 호출, 명령마다 승인 요청, 사용자가 순서대로 실행할 명령 목록을 만들지 않는다.** 아래 명령은 구현 AI가 실행기를 만든 뒤 사용하는 단일 상위 호출이다. 지금 구현을 시작하는 명령은 §9에 있다.

```powershell
powershell.exe -NoProfile -File "C:\GPT-Workspace\arkanoid\build\battlefield_environment\run_all.ps1"
```

SE에서는 `cwd=C:\GPT-Workspace\arkanoid`로 지정한다. 실행기 내용과 범위, 실제 상위 명령을 제시해 그 명령에 대한 명시적 승인을 받은 뒤에만 powershell_exec를 호출한다. 긴 검증은 도구가 지원하는 시간 제한을 확인하고 실행 ID와 진행 로그를 사용한다. 한도보다 길면 동일 호출에서 관리되는 작업으로 시작하고 SE 파일 읽기로 최종 결과까지 추적한다. 시작 성공을 검사 성공으로 간주하지 않는다. 실패를 수정한 경우에만 같은 실행기로 재검증하고 변경된 명령·범위에 필요한 승인을 준수한다.

### run_all.ps1 내부 순서

| 순서 | 실행기가 처리할 작업 | 확인할 증거 |
|---|---|---|
| 1 | PSScriptRoot 기준 프로젝트 루트 고정, 고유 run-id 생성, 기존 변경·해시와 도구 탐색, 격리 환경 준비 | `build/battlefield_environment/<run-id>/` 아래 baseline.json, sources.json, 버전 로그 |
| 2 | 입력 검증, 두 번 생성, 실패 복구·참조 비교, 허용 세트만 적용 | 아트 5개 해시·메타데이터 일치, 원본 불변 |
| 3 | 기존 `tools/verify.ps1 -Godot <exe> -Export`를 자식으로 호출해 import·최소 기동·기본 Web export·main-pack 기동. 변경 .gd의 --check-only도 검사 | ARKANOID_SETUP_READY, ARKANOID_VERIFY_OK, 새 index.html·wasm·pck의 크기와 해시 |
| 4 | 아래 headless runner와 실제 전투 --capture, 환경 Native probe 실행 | 각 성공 마커, 실패 0, 캡처 목록 |
| 5 | 기존 V5 UI·Foundation·제품 PCK·브라우저 회귀 범위 실행 | UI_FINAL_ACCEPTANCE_FAILED=0, 단계별 로그, ARKANOID_PACK_ISOLATION_OK, ARKANOID_WEB_QA_OK |
| 6 | 별도 QA Web 빌드와 참조 캡처, 두 플랫폼 비교, 입력·성능 검사 | metrics.csv, perf.csv, 콘솔·원본·결과·차영상 |
| 7 | Git 전후 비교, E01~E10 대조, 이번에 만든 프로세스·임시 서버 정리, 환경값·위치 복원 | checks.json, summary.md, 종료 코드 |

- `-Godot` 지정값, 환경 설정, PATH의 godot_console/godot, 기존 `tools/verify_drop_economy.ps1`의 탐색 후보 순으로 확인한다. 4.7.2.stable Standard와 맞는 Web 템플릿, Python/Pillow/NumPy, Node 내장 WebSocket, Chrome/Edge, 필요한 브라우저 제어 도구와 창 사용 가능 여부를 기록한다. Windows PowerShell 5.1에서 한글·이모지 경로는 UTF-8 BOM 스크립트 또는 UTF-8 데이터에서 안전하게 읽고 LiteralPath를 쓴다.
- 실행 전 `tools/verify.ps1`, `tools/ui/final_acceptance.ps1`, `tools/combat_remaining_verify.ps1`, `tools/verify_drop_economy.ps1`, `tools/web_qa.mjs`의 현재 포함 범위와 부작용을 대조한다. 동일 테스트·옵션·빌드 조합은 한 번만 맡긴다. 기본 web과 V5의 web_v5는 서로 다른 출력이다. V5 내부 verify를 별도로 다시 호출하지 않는다. 기본 export에 대해서도 기존 최소 프로젝트 방식으로 PCK를 검사한다.
- V5는 `tools/ui/final_acceptance.ps1 -Godot <exe> -V5`를 자식 프로세스로 실행한다. 기존 web_pending.sha256과 로그는 보존하고 새 전체 실행에 과거 재개 결과가 섞이지 않게 분리한다. V5_RESUME_WEB_SAME_SOURCE가 나오면 생략된 검사는 새 PASS로 세지 않는다. Foundation, Phase6 model, 두 Native UI, V5 export·pack·Web QA 마커를 확인한다.
- 드롭 검증기는 기존 이미지를 재생성하고 밸런스 행렬까지 수행하므로 전체 검증기를 중첩 호출하지 않는다. 기존 6종 해시·크기 확인과 전투·드롭 관련 검사를 같은 실행기에 편입한다. 기존 전투·드롭·시뮬레이션 입력과 결과를 비교하며 관련 규칙 변경이 발견되면 범위 위반을 먼저 바로잡는다. 배포용 도구나 Publish 옵션은 사용하지 않는다.

각 headless 항목은 같은 실행기 내부에서 `--headless --path . --script res://tests/<파일>`로 수행한다. 별도 창의 `combat_integration_runner.gd -- --capture`는 headless 검사와 구분한다.

| 파일 | 필수 마커 |
|---|---|
| battlefield_runner.gd | ARKANOID_BATTLEFIELD_OK |
| battlefield_environment_runner.gd | ARKANOID_BATTLEFIELD_ENVIRONMENT_OK |
| enemy_catalog_runner.gd | ARKANOID_ENEMY_CATALOG_OK |
| legion_runtime_runner.gd | ARKANOID_LEGION_RUNTIME_OK |
| combat_integration_runner.gd | ARKANOID_COMBAT_INTEGRATION_OK |
| drop_economy_runner.gd | ARKANOID_DROP_ECONOMY_OK |

### 실패 처리와 최종 보고

- 각 단계의 실행 인수, 시작·종료, 시간 제한, 종료 코드, stdout/stderr 경로, 기대 마커, 오류·경고·누수, 판정과 사유를 즉시 기록한다. 초기 시간 제한은 버전 30초, import·export 묶음 1200초, runner별 1800초, 화면 묶음별 1800초를 제안한다. 실제 소요와 도구 제한에 맞춰 조정 근거를 적는다. 자식의 exit나 예외가 전체 결과 집계를 끊지 않게 한다.
- 의존성 누락은 해당 단계와 의존 단계만 NOT_RUN으로 남긴다. 입력 검증 실패 시 과거 리소스로 이번 결과를 통과시키지 않는다. 독립 검사는 계속한다. 예상한 장애 주입 경고를 제외한 SCRIPT ERROR, ERROR, 유출, 마커 누락, 오래된 산출물, 필수 검사 실패·미실행은 성공 종료를 막는다. 모든 필수 검증이 완료된 경우에만 상위 종료 코드 0이다.
- 실패 시 재현 → 원인 확인 → 구현 및 회귀 테스트 수정 → 같은 일괄 실행기 재실행 순으로 진행한다. 기준을 완화하거나 검사를 삭제하지 않는다. 실행별 증거를 보존한다. `git diff --check`, `git diff --cached --check`, HEAD·브랜치·상태와 새 미추적 파일의 내용·공백·경로·UID를 대조한다. 참조 저장소와 사용자 변경 보호를 확인한다.
- 한국어 최종 보고는 E01~E10 각각에 변경 파일·연결 지점·실행 검사·증거 경로·PASS/FAIL/NOT_RUN(사유)/N/A를 기재한다. 구현·연결·필수 검사가 모두 확인된 행만 세어 완료 수/10과 백분율을 적는다. 실제 명령, 실패 원인과 재검증, Native·Web 측정값, 남은 차이, 권리 상태, 클린 체크아웃 제약, 사용자 시각 QA와 공개 배포 상태를 구분한다. 미실행은 실적으로 계산하지 않는다.

## 9. 구현 시작 명령

두 방법 중 하나만 사용한다. SE 채팅은 다음 요청 한 번으로 시작한다.

```text
[@se] C:\GPT-Workspace\arkanoid에서 AGENTS.md와 docs/ARKANOID_BATTLEFIELD_ENVIRONMENT_IMPLEMENTATION_SPEC.md, docs/ARKANOID_BATTLEFIELD_ENVIRONMENT_DEVELOPMENT_SPEC.md를 읽고 E01~E10을 지금 실제 구현해. 계획 재작성으로 끝내지 말고 코드·씬·생성기·테스트를 연결해. 상세 기획서 §8대로 PowerShell 전체를 build/battlefield_environment/run_all.ps1 하나로 묶고 정확한 상위 명령 승인 후 한 번에 실행해. 실패는 원인을 수정한 뒤 같은 묶음으로 재검증해. 기존 변경과 저장 V1을 보존하고 castle-arkanoid는 읽기 전용으로 사용해. 권한 미확정 아트는 로컬 QA로 제한해. 스테이징·커밋·푸시·배포 없이 E01~E10별 결과와 증거, 미실행 사유를 한국어로 보고해.
```

Windows에서 설치·로그인된 Codex CLI를 사용하는 경우 아래 블록 전체를 한 번 실행한다. 대화형 세션에서 필요한 실행 승인을 확인할 수 있다. CLI 시작만으로 검증이 끝나지는 않는다.

```powershell
& {
    $ErrorActionPreference = 'Stop'
    $root = 'C:\GPT-Workspace\arkanoid'
    Push-Location -LiteralPath $root
    try {
        $spec = 'docs/ARKANOID_BATTLEFIELD_ENVIRONMENT_IMPLEMENTATION_SPEC.md'
        $plan = 'docs/ARKANOID_BATTLEFIELD_ENVIRONMENT_DEVELOPMENT_SPEC.md'
        foreach ($file in @('AGENTS.md', 'project.godot', $spec, $plan)) {
            if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing $file" }
        }
        $cli = Get-Command codex.exe,codex.cmd,codex -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $cli) { throw 'Codex CLI required. Use the SE prompt in section 9.' }
        $task = "Read AGENTS.md, $spec and $plan. Implement E01 through E10 now. Edit and connect the code, scenes, generator and tests. Follow section 8 of the development spec. Batch all PowerShell verification into build/battlefield_environment/run_all.ps1 and run it as one approved top-level command. Fix failures and rerun the same batch. Preserve user edits and V1 saves. Keep castle-arkanoid read-only. Keep uncleared art local. No staging, commits, push or deployment. Report results, evidence and blockers in Korean."
        & $cli.Source --sandbox workspace-write --ask-for-approval on-request $task
        if ($LASTEXITCODE -ne 0) { throw "Codex exit code $LASTEXITCODE" }
    } finally {
        Pop-Location
    }
}
```

이 문서는 구현 지시서다. 작성 시점에 제품 구현, 생성, PowerShell 실행, Native·Web 검증, 배포는 수행하지 않았다.
