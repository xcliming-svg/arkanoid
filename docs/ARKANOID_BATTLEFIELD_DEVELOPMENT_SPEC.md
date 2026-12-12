# Arkanoid 사계절 전장과 하단 성 영역 개발 상세 기획서

2026-12-12 · 대상 `C:\GPT-Workspace\arkanoid` · [원본 계획서](ARKANOID_BATTLEFIELD_IMPLEMENTATION_PLAN.md) · 구현 전

## 1. AI에게 맡길 작업

이 문서로 구현을 요청받으면 원본 §2~3의 수치와 §7의 B01~B08을 기준으로 실제 파일 수정, 실행 검사, 원인 수정, 재검증, 한국어 결과 보고까지 진행한다. 작업을 시작할 때 같은 기능의 기존 구현을 확인하고 이미 충족한 부분은 재사용한다. 사용자는 한 번만 실행한다. PowerShell 사용 방식은 §8을 따른다.

**목표**는 기존 전투 화면이 네 계절의 월드 중 하나를 같은 씬으로 표시하고, 성 자리와 카메라가 결정한 좌표 위에 현재 HUD를 유지하는 것이다. 새 게임과 V1 이어하기는 봄으로 시작한다. 다른 계절은 시험 경로에서 전환한다. 실제 성 그림이 없는 제품 화면에는 기존 중립 배경과 HUD만 보인다. 경계와 기둥은 테스트 화면에서 확인한다.

- 고정 사항은 원본 월드 수치, 좌표 규약, Godot 4.7.2 Standard, GL Compatibility, 1024×576, canvas_items/keep, nearest, 기존 V5 기능, 저장 schema_version=1이다.
- 이번 구현에 사용할 기술 기본값은 고정 SubViewport, 봄 기본값, 성 상단에 일부 겹칠 수 있는 HUD다. 향후 계절 진행 순서, 성 종류, 최종 그림의 가림 허용 범위는 미정이다. 기술 대안을 택하면 같은 수치와 검사를 통과시킨 뒤 근거를 보고한다.
- 신규 아트, 텍스처, 그림자, 계절 효과, 충돌·공·적·피해·스킬 배치 규칙, 스테이지 구성, 경제·밸런스, 저장 확장, 제품용 선택 UI는 제외한다. 성 합성 사각형을 충돌체나 스킬 허용 영역으로 쓰지 않는다. 다른 프로젝트에서 코드나 에셋을 가져오지 않는다.

## 2. 착수 시 확인할 기준선

1. SE 파일·Git 조회 또는 해당 저장소의 읽기 도구로 루트와 수정 경로의 AGENTS.md, README.md, docs/architecture.md, docs/ui-design-system/UI_DESIGN_SYSTEM.md, project.godot, export_presets.cfg, 원본과 현재 씬·호출자를 확인한다. 브랜치, HEAD, staged/unstaged/untracked, 대상 파일의 작업 전 내용과 기존 실패 증거를 기록한다. 준비 단계에서 별도 PowerShell 호출을 나열하지 않는다.
2. 작성 시점에는 main의 `10037be`에서 아래 네 파일에 사용자 수정이 있고 원본 계획서는 미추적이다. 실행 시점의 상태가 우선이다. 원본과 이 문서를 보존하고 사용자 변경에 기대어 테스트가 실패할 경우 재현 근거를 분리한다.

   - `assets/ui/data/skill_definitions.gd`
   - `scripts/session/phase6_model.gd`
   - `scripts/ui/components/phase6_graph_edges.gd`
   - `scripts/ui/skill_tree_screen.gd`

3. 현재 작업 트리에서 World, LayoutGeometry, _backdrop, phase6_battle_backdrop, set_geometry, P6_WORLD_PENDING, battle.tscn, prepared, web_pending, HP 판정의 소비자를 찾는다. 씬, 코드, 테스트, 패키지 검사와 Gallery를 함께 조사한다. 변경 전 실패 대조가 필요하면 수정 전 파일을 격리 복사해 같은 검증 묶음에서 비교한다. HEAD만으로 사용자 작업 트리를 대체하지 않는다.
4. 작업은 이 저장소의 로컬 변경에 한정한다. 브랜치 변경, reset, clean, stash, stage, commit, push, 배포를 하지 않는다. 자동 생성 토큰, 승인된 UI 에셋, 외부 프로젝트, 실제 사용자 저장 파일을 건드리지 않는다. GDScript는 정적 타입과 탭, UTF-8/LF를 사용하고 Godot가 생성하는 UID를 보존한다.

## 3. B01·B02 데이터와 성의 경계

### 구현 파일

- `scripts/world/battlefield_definition.gd`에 Resource를 정의한다. 직렬화하는 필드는 `id: StringName`, `world_size: Vector2i`, `cell_size: int`, `wall_top: int`, `wall_bottom: int` 다섯 개다.
- `data/battlefields/`에 `spring.tres`, `summer.tres`, `autumn.tres`, `winter.tres`를 추가한다. 네 파일만 수치의 원천으로 두고 런타임에는 별도의 수치표를 만들지 않는다. 아래 표는 테스트의 독립 기대값으로 사용한다.
- 전장 로더 한 곳에서 허용 ID와 경로를 관리한다. 명시된 네 경로를 ResourceLoader로 읽고 타입, 파일명과 ID 일치, 누락, 중복을 검사한다. 인덱스 대입 전에 중복을 거부한다. 패키지에서 디렉터리 열거에 의존하지 않는다. 전역 매니저, 빈 StageDefinition, 별도 등록기를 추가하지 않는다.

| ID | W×H | top / bottom | 그리드 열×행 / 셀 수 | 몸체 / 띠 높이 | 성 Y / 높이 | 캡 끝 Y | 기둥 중심 X |
|---|---|---|---|---|---|---|---|
| spring | 1024×576 | 480 / 569 | 32×15 / 480 | 89 / 7 | 444 / 125 | 502 | 32, 288, 736, 992 |
| summer | 1280×720 | 608 / 711 | 40×19 / 760 | 103 / 9 | 572 / 139 | 630 | 40, 360, 920, 1240 |
| autumn | 1536×866 | 736 / 855 | 48×23 / 1104 | 119 / 11 | 700 / 155 | 758 | 48, 432, 1104, 1488 |
| winter | 2048×1158 | 992 / 1144 | 64×31 / 1984 | 152 / 14 | 956 / 188 | 1014 | 64, 576, 1472, 1984 |

모든 범위는 왼쪽·위 포함, 오른쪽·아래 제외다. 원점은 좌상단이고 오른쪽과 아래가 양수다. W와 H가 양수이고 cell_size가 32인지 먼저 검사한 뒤 나눗셈과 나머지 연산을 한다. `0 < top < bottom < H`, `top >= 36`, `top + 22 <= bottom`, `W % 32 == 0`, `top % 32 == 0`을 요구한다. H는 셀 배수가 아니어도 된다.

| 정의의 조회 메서드 | 반환값과 의미 |
|---|---|
| field_rect() | Rect2(0, 0, W, H) |
| front_field_rect() | Rect2(0, 0, W, top). 앞쪽 그리드의 기하 범위 |
| wall_rect() | Rect2(0, top, W, bottom − top) |
| cap_rect() | Rect2(0, top, W, 22). 몸체에 포함 |
| bottom_band_rect() | Rect2(0, bottom, W, H − bottom) |
| castle_rect() | Rect2(0, top − 36, W, bottom − top + 36). 최대 합성 범위 |
| tower_centers() | PackedInt32Array. [32, 288, 736, 992] 각각에 W / 1024.0을 곱한 뒤 반올림 |
| grid_size() | Vector2i(W / 32, top / 32) |

앞 전장·몸체·띠만 합쳐서 월드 전체가 되어야 한다. 성 최대 영역과 앞 전장은 36단위만큼 겹친다. 캡 22와 장식 여유 36은 배율을 미리 곱하지 않는다. 원본 §2.2의 지붕 종류와 반복 타일 수치는 후속 아트 참고용이다.

## 4. B03·B04 렌더링, 좌표와 전환

`scenes/world/battlefield.tscn`의 루트는 Node2D, 자식은 Camera2D로 한다. `scripts/world/battlefield.gd`가 현재 정의 참조, 카메라, 표시 영역, 변환을 소유한다. 다음은 `scenes/battle/battle.tscn`의 권장 최종 트리다.

```text
Battle (Control)
├─ World (TextureRect, 기존 World 자리)
│  └─ WorldViewport (SubViewport, 1024×576)
│     └─ Battlefield (공통 씬)
│        └─ Camera2D
└─ Hud (기존 Control)
   ├─ Navigation
   ├─ Arsenal
   └─ 기존 동적 상태·HP·피드백
```

- World는 WorldViewport.get_texture()를 표시한다. 텍스처 최소 크기를 무시하고 nearest를 유지한다. SubViewport의 자동 입력 전달을 차단하고 HUD는 루트 캔버스에 둔다. 중립 배경은 기존 T.WORLD 또는 동일한 프로젝트 clear color를 사용한다. 제품 경로에 검증용 그림을 그리지 않는다.
- Camera2D는 뷰포트 중앙 앵커, 회전·오프셋·드래그·추적 보간 없이 월드 중앙에 놓는다. 해당 SubViewport의 활성 카메라인지 확인한다. 루트 화면과 모달의 캔버스 변환은 변하지 않아야 한다.
- `configure(definition: BattlefieldDefinition) -> bool`은 후보의 ID, 타입, 기하, 투영값, 카메라 참조를 먼저 검증한다. 유한하고 양수인 표시 크기와 줌을 확인한 후 한 번에 반영한다. null, 미등록 ID, 비정상 후보는 false를 반환한다. 실패 시 이전 정의·카메라·변환·HUD·세션을 보존한다. 같은 정상 정의 재적용 시 중복 노드나 시그널이 생기지 않는다. 공유 Resource에 가변 상태를 쓰지 않는다.
- 표시 크기와 좌표는 아래처럼 실수 벡터로 계산한다. 반올림은 inset 각 성분에만 적용한다. 가을과 겨울의 높이와 서로 다른 X/Y 줌을 보존한다.

```text
V = (1024, 576)         S = (W, H)
f = min(V.x / S.x, V.y / S.y)
inset = round((V - S * f) / 2)
D = V - 2 * inset       zoom = D / S
center = S / 2          display = Rect2(inset, D)
field_to_view(p) = inset + p * zoom
view_to_field(q) = (q - inset) / zoom
```

| ID | 중심 | 표시 Rect (x,y,w,h) | zoom X / Y | top / bottom 화면 Y |
|---|---|---|---|---|
| spring | 512,288 | 0,0,1024,576 | 1 / 1 | 480 / 569 |
| summer | 640,360 | 0,0,1024,576 | 0.8 / 0.8 | 486.40 / 568.80 |
| autumn | 768,433 | 1,0,1022,576 | 1022/1536, 576/866 | 489.53 / 568.68 |
| winter | 1024,579 | 3,0,1018,576 | 1018/2048, 576/1158 | 493.43 / 569.04 |

**입력 변환 순서**는 창 또는 브라우저 표시 영역 → Battle 로컬 → World의 실제 텍스처 표시 영역 → 논리 뷰 → 월드다. Godot가 이미 viewport 좌표로 변환한 이벤트는 창 배율을 다시 나누지 않는다. 작은 Gallery 호스트처럼 Battle 크기가 달라지면 부모 안에 16:9로 맞춘 실제 표시 사각형을 구하고 HUD와 입력에 같은 변환을 사용한다. 외부 여백을 먼저 제외하고 내부 display.has_point(q)도 따로 검사한다. 예를 들어 겨울에 논리 X=2와 1021은 거절하고 X=3은 허용한다. 이후 `contains_field_point(p) -> bool`로 유한성과 월드 범위를 확인한다. 순수 변환은 기하 계산을 위해 끝점을 변환할 수 있지만 입력을 가장자리로 강제 이동하지 않는다.

GUI가 먼저 처리한 이벤트, HUD 버튼·상태·HP 영역, 숨은 후보, 모달, 일시정지, 전환 중 입력은 월드로 보내지 않는다. 마우스와 터치가 중복 명령을 만들지 않게 한다. 실제 게임 명령은 추가하지 않고 테스트에서 변환 결과와 전달 횟수를 관찰한다. 기존 1~6 단축키와 미연결 월드 요청 거절을 유지한다.

## 5. B05 화면 준비와 세션 보호

1. `scripts/session/game_session.gd`에 저장에서 제외되는 현재 전장 ID를 둔다. 새 세션은 spring이다. `snapshot()`의 session_id, resume_point_id, growth, schema_version 및 검증기를 그대로 둔다. 저장에서 불러온 세션도 봄으로 시작하며 스킬 트리에서 이어지는 경우 첫 Battle 진입에 적용한다. 동일 세션 안에서는 스킬 트리 왕복 전의 ID를 유지한다.
2. `scripts/main.gd`의 _new_game, _continue_game, _transition_session_screen에서 Battle 후보에 세션의 ID를 전달한다. 누락을 기본값으로 허용할 경로는 기존 Gallery처럼 ID를 넘기지 않던 직접 생성 경로에 한정하거나 해당 호출자를 명시적으로 갱신한다. 명시한 빈 ID, 오타, null, 로드 실패는 봄으로 대체하지 않는다. 테스트용 계절 전환도 제품의 검증과 적용 경로를 사용하고 성공한 후에만 세션 ID를 바꾼다.
3. `scripts/app/screen_router.gd`의 prepare는 숨김·처리 정지 상태에서 add_child 직후 prepared를 확인한다. `scripts/ui/phase6_screen.gd`의 _ready는 현재 _build 뒤에 prepared=true를 무조건 설정한다. 따라서 Battle의 _build에서 조기 반환만 하면 실패가 유실된다. 예를 들어 Battle._ready에서 전장 구성과 최초 HUD 데이터 검증을 동기적으로 끝내고 성공한 경우에만 super._ready()를 호출한다. 이때 _build가 준비된 값을 소비하게 한다. 다른 방법으로는 기본 true를 반환하는 준비 훅을 공통 화면에 두고 Battle에서만 재정의할 수 있다. Skill Tree 동작을 보존한다.
4. 첫 프레임을 기다려야 확인 가능한 캔버스 실측은 별도 검사로 둔다. 준비 중 호스트 크기가 0이면 논리 뷰로 먼저 검증하고 resized에서 최종 배치한다. 후보 거절 시 기존 abort 경로로 busy 해제, 현재 화면 유지, UI_SCREEN_FAILED 표시를 확인한다. 새 게임은 prepare 성공 후 저장 쓰기, 쓰기 성공 후 commit 순서를 지킨다. 쓰기 실패 시 후보를 해제한다. 준비 실패로 저장·현재 세션·resume_point·기존 모델 활성 상태가 바뀌면 실패다.
5. _exit_tree에서 추가한 연결과 텍스처·전장 참조를 정리하고 부모의 연결 해제 동작을 보존한다. 자식 씬 수명으로 정리되는 노드를 이중 해제하지 않는다. 지연 호출은 노드가 트리에 있고 유효할 때만 처리한다. 반복 진입 후 이전 카메라와 처리기가 남는지 확인한다.

## 6. B06 HUD의 실제 배치 계약

`scripts/ui/battle_screen.gd`에서 _world의 ColorRect 전제, LayoutGeometry, Backdrop.CAP_HEIGHT=24, SHAFT_HALF와 그룹 높이로 성벽을 역산하던 코드를 제거한다. 사용처를 전부 확인한 뒤 폐기된 미리보기 스크립트와 연결을 정리한다. `P6_WORLD_PENDING`은 정상 진입에서 표시하지 않는다. World 텍스처에는 좌우 여백이 이미 들어 있으므로 World 자체를 playfield_rect로 한 번 더 줄이지 않는다.

`get_hud_geometry() -> Dictionary`는 투영된 월드와 기둥·성 경계를 공급한다. UI 토큰과 실제 최소 크기 적용은 Battle의 변환 함수에 둔다. 결과는 **Battle 로컬 좌표**로 아래 다섯 키를 모두 채워 `set_geometry(value) -> bool`에 전달한다. 기존 외부 호출자의 부분 입력 계약을 확인하고 전장 공급 경로에서 필수 키, 유한성, 범위, 양수 크기를 먼저 보장한다. 불량 입력에서는 기존 배치를 유지한다.

| 키 | 기본 1024×576에서의 계산 | 검증 |
|---|---|---|
| playfield_rect | 월드 전체의 display | 전면 그리드는 별도 조회. 가을 폭 1022, 겨울 폭 1018 |
| center_x | display.get_center().x | 네 계절 모두 512. 그룹의 실제 중심과 대조 |
| hp_rect | X와 폭은 display, 아래쪽 끝은 투영된 띠의 끝, 높이는 T.HP_HEIGHT | Y=570, 높이 6, 내부 테두리 1. 봄은 기존 전폭 유지 |
| baseline | min(round(투영된 wall_bottom), hp_rect.position.y − T.HP_BORDER) − T.TIGHT | 그룹 하단 Y=565. 월드의 성 높이에 영향을 주지 않음 |
| right_bay | 투영된 X3~X4 안쪽에 양쪽 T.GAP을 적용하고 safe와 교차. 하단은 baseline, 높이는 그룹과 상태 패널의 최소 높이 중 큰 값 | 충분한 폭과 높이, 화면 내 포함, 그룹 비중첩을 모두 만족해야 사용 |

- T.SLOT=48, T.BUY_GAP=4, T.PURCHASE_HEIGHT=24로 최소 높이 76이다. 여섯 슬롯 사이의 간격은 기존 T.GAP을 유지한다. 실제 높이와 폭은 get_combined_minimum_size()도 반영한다. 76이면 위쪽 Y=489로 겨울 성벽 상단 약 493.43보다 약 4.43px 위까지 올라간다. 이 겹침은 기술 기본값이다. 성, 카메라, 버튼 크기를 바꿔 해결하지 않는다.
- 상태 패널에 최소 폭 T.STATUS_WIDTH와 실제 긴 숫자 폭을 적용한다. bay가 부족하면 기존 안전 배치처럼 그룹 위 우측에 T.GAP을 두고 재배치한다. 긴 숫자, 헤더, 알림, 피드백 및 HP 글자까지 겹침을 검사한다. `phase6_health.gd`는 HP 숫자를 컨트롤 위에 그리므로 사각형 검사 외에 렌더된 글리프와 저체력 느낌표도 확인한다.
- _refresh, theme_changed, resized, 계절 변경에서 배치를 갱신하되 동일 데이터 재적용으로 재귀 호출이나 매 프레임 로딩이 생기지 않게 한다. 기존 버튼 포커스·잠금·구매 경합, 가격·쿨다운, HP 업데이트, 상태와 테마를 유지한다.

## 7. B07·B08 테스트 구현과 인수 기준

| ID | 통과에 필요한 검사와 증거 |
|---|---|
| B01 | 네 실제 .tres를 읽어 §3 표와 독립 비교. 누락·중복·잘못된 타입·ID·셀·크기·범위·나눗셈·캡 오류 주입. 두 인스턴스로 공유 불변성 검사 |
| B02 | 모든 사각형의 시작·끝, 셀 수, 기둥 4개, 캡, 합성 영역, 앞 전장+몸체+띠 면적 일치. 잘못된 test fixture가 원본 Resource를 바꾸지 않음 |
| B03 | 네 모서리, 중심, 32 단위 경계, 성 상하단과 기둥의 왕복 오차 각 축 ≤0.01 논리 단위. 활성 Camera2D의 실제 캔버스 변환도 독립 기대값과 대조. 오른쪽·아래 끝, 양쪽 여백, 비유한 입력 거부 |
| B04 | 봄→여름→가을→겨울→봄을 2회 이상 반복. 같은 정의 재적용, 중간 null·오류 주입 전후 ID·카메라·HUD·노드 수 비교. 전환 종료 후 연결·누수 확인 |
| B05 | 새 게임, V1 이어하기 두 재개 지점, 겨울→트리→겨울, 일시정지·복귀, 메뉴·재진입 검증. 후보 구성 및 저장 쓰기 실패를 각각 주입해 기존 화면·세션·저장·busy 보호 확인 |
| B06 | 네 계절과 여섯 크기에서 슬롯 6개, 구매, 상태, HP·글자, 긴 숫자, 모달·포커스, 키보드·클릭·터치와 중복 전달 검사. HP 0/1/25/50/99/100%, 최대치 변경과 잘못된 값 유지 확인 |
| B07 | 테스트 전용 도형에 외곽, 앞 그리드, 몸체·캡, 띠, 합성 경계와 네 중심선을 표시. 직접 캡처와 수치 로그를 남기고 제품 씬·PCK에 검사 도구가 없음을 확인 |
| B08 | 변경 스크립트 파싱, 기동, Foundation, V5 모델·네이티브·기존 UI, Web export·독립 PCK, 실제 Windows 및 브라우저 렌더·입력, 콘솔, diff 검토와 수정 후 재검증 통과 |

### 테스트 파일과 기존 검사의 이관

- `tests/battlefield_runner.gd`는 SceneTree 기반으로 B01~B05와 배치·입력의 자동화 가능한 부분을 검사한다. 실패 수, 검사명, 계절, 기대값과 실제값을 기록한다. 모든 필수 단언이 통과할 때만 `ARKANOID_BATTLEFIELD_OK`와 exit 0을 반환한다. 실패 시 비영 종료한다. Foundation의 격리 저장과 fault_store 패턴을 재사용한다.
- `tests/ui/battlefield_probe.tscn` 및 관련 스크립트는 실제 Battle과 같은 씬·기하를 사용한다. 도형만 표시한 캡처와 HUD를 얹은 캡처를 구분한다. 네이티브 창은 프레임 표시 후 캡처한다. 행렬은 4계절 × 1024×576, 1280×720, 1365×768, 1920×1080, 1280×800, 853×480이다. 플랫폼별 24개 조합의 실제 크기, 표시 영역, 카메라, HUD 바운드, 변환 오차, 입력 판정과 캡처 경로를 남긴다. 1280×800은 상하 40px 여백, 853×480은 비정수 배율을 중점 확인한다.
- `tests/ui/phase6_native_runner.gd`의 _backdrop을 참조하는 V10과 V04는 새 투영 경계, baseline, HP 비가림과 상태 비중첩을 검증하게 교체한다. V03의 기본 봄 전폭·최하단 HP 검증을 유지한다. 테스트 삭제나 허용 오차 확대를 하지 않는다. `tests/ui/ui_gallery.gd`의 직접 생성 경로와 도구 모음 표시·숨김도 검사한다.
- `tools/check_pack.gd`는 현재 phase6_battle_backdrop.gd를 필수로 검사한다. 폐기 시 함께 교체한다. 공통 씬, 두 스크립트와 네 리소스의 존재 및 remap을 검사한다. 테스트 씬·러너와 도구·문서의 패키지 제외 여부도 검사한다. 기존 폰트·라이선스·텍스처 검사는 보존한다.
- 제품 Web은 기존 Web preset과 `tools/web_qa.mjs`로 봄 기본값·실제 입력·저장·재진입·브라우저 오류를 확인한다. 기존 스크립트는 Native의 최신 assertions.json을 요구한다. 다른 계절은 tests가 제외되는 제품 export로 검사할 수 없다. 별도 QA 경로에서 소스와 작업 중인 변경을 격리 복사해 테스트 씬을 시작점으로 지정하고 해당 검사 의존성만 포함한 Web 빌드를 만든다. 복사 시 build, .git, .godot과 이전 결과를 제외한다. 제품 preset, 시작 씬, QA 경로 허용 목록을 완화하지 않는다. 기존 Node 기반 로컬 브라우저 조작 방식을 재사용해 별도 프로필·루프백에서 각 조합을 검증하고 콘솔과 PNG를 기록한다. 제품 Web과 시험 빌드 결과를 구분한다.

## 8. PowerShell 일괄 실행 규칙

구현 AI가 로컬 검증용 `build/battlefield/run_all.ps1` 하나를 작성한다. 이 경로는 Git 제외 대상이다. 실행 중 사용자가 Godot와 테스트 명령을 복사해 여러 번 실행할 필요가 없게 한다. 소스 조회·수정은 가능한 한 SE 파일·Git 도구 또는 편집 도구로 묶는다. PowerShell은 구현과 테스트 파일이 준비된 뒤 **검증 전체를 한 번의 상위 호출**로 실행한다. 단계별 powershell_exec 호출을 보내지 않는다. 수정 후 재검증이 필요할 때만 같은 묶음을 다시 실행한다. SE에서 정확한 명령 승인이 필요하면 실행할 묶음의 내용과 상위 명령을 함께 제시한다.

**일괄 실행기 내부 순서**

1. 저장소 루트를 기준으로 실행하고 `build/battlefield/<실행 ID>/`에 단계별 로그와 결과 요약을 만든다. git status --short --branch, git rev-parse HEAD, git diff --check, git diff --cached --check를 기록한다. 미추적 신규 파일은 별도로 내용과 공백을 확인한다.
2. 명시된 -Godot 경로, 환경 설정, PATH의 godot_console 또는 godot에서 콘솔 실행 파일을 찾고 --version이 4.7.2.stable인지 확인한다. 같은 버전 Web 템플릿, Node의 내장 WebSocket, 로컬 Chrome 또는 Edge와 실제 창 사용 가능 여부를 기록한다. 도구가 없으면 해당 단계와 의존 단계만 NOT_RUN으로 남기고 독립 검사를 계속한다.
3. Godot의 `--headless --path . --import` 실행 후 변경한 각 .gd에 --headless --path . --check-only --script res://경로를 적용한다. `--headless --path . --script res://tests/battlefield_runner.gd`를 실행하고 전장 마커를 확인한다. 별도 Native 사계절 검사와 §7의 격리 Web 검사를 실행한다. PCK 전용 검사는 기존 격리 프로젝트 방식을 따른다.
4. `tools/ui/final_acceptance.ps1 -Godot <찾은 콘솔의 전체 경로> -V5`를 같은 묶음 안에서 호출한다. 기존 실행기는 exit를 사용하므로 상위 결과 집계가 끊기지 않도록 자식 프로세스의 종료 코드와 로그를 수집한다. 내부에 verify, 기동, 모델, Foundation, 두 Native 러너, verify -Export -WebBuild web_v5, 독립 PCK 및 Web QA가 포함된다. 정상 전체 실행에서 같은 검사를 중복 호출하지 않는다. 기본 Web 산출물도 원본 계획대로 `tools/verify.ps1 -Godot <같은 경로> -Export`로 build/web에 생성하고 HTML·WASM·PCK와 기동 마커를 확인한다.
5. `build/v5_acceptance/web_pending.sha256`이 있으면 이전 실행 결과와 함께 별도 보관해 이번 전체 검사가 Web만 재개되지 않게 한다. 기존 서명에는 미추적 파일의 본문이 포함되지 않는다. V5_RESUME_WEB_SAME_SOURCE가 나오면 생략된 검사를 통과로 계산하지 않는다. 기존 결과와 이번 실행의 파일 시각·실행 ID를 구분한다.
6. 각 검사에 시간 제한을 설정하고 종료 코드, stdout/stderr, 엔진 오류, 누수, 경고, 성공 마커, 출력 파일과 브라우저 콘솔을 확인한다. 장애 주입의 의도한 경고는 해당 테스트에 한해 구분한다. V5의 UI_FINAL_ACCEPTANCE_FAILED=0과 단계별 로그를 함께 확인한다. ARKANOID_VERIFY_OK, ARKANOID_SETUP_READY, ARKANOID_FOUNDATION_OK, ARKANOID_PHASE6_MODEL_OK, ARKANOID_PHASE6_NATIVE_OK, ARKANOID_NATIVE_UI_OK, ARKANOID_PACK_ISOLATION_OK, ARKANOID_WEB_QA_OK를 해당 로그에서 확인한다.
7. 마지막에 Git 상태와 diff를 다시 확인하고 관련 없는 수정, 생성물, 임시 시험 설정 유입 여부를 검토한다. 테스트용 프로세스만 종료하고 사용자의 다른 창과 서비스를 유지한다. 필수 검사 실패나 미실행이 있으면 성공 종료하지 않는다. AI는 요약 로그와 캡처를 검토해 구현 결함을 수정하고 동일한 실행기로 검증한다. 차단이 남으면 사유와 재현 방법을 보고한다.

## 9. 실행 지시와 최종 보고

**SE 채팅에서 사용할 지시문**은 아래와 같다. Windows에서 Codex CLI로 직접 시작할 때는 아래 PowerShell 블록만 사용한다. 둘 중 하나만 실행한다.

```text
[@se] C:\GPT-Workspace\arkanoid에서 AGENTS.md와 docs/ARKANOID_BATTLEFIELD_IMPLEMENTATION_PLAN.md, docs/ARKANOID_BATTLEFIELD_DEVELOPMENT_SPEC.md를 읽고 B01~B08을 지금 실제 구현해. 계획만 다시 작성하고 끝내지 마. 기존 변경과 저장 V1을 보존하고 상세 기획서 §8대로 PowerShell 검사를 한 실행 파일에 모아 일괄 수행해. 오류는 원인을 수정하고 같은 묶음으로 재검증해. 미실행은 NOT_RUN으로 남기고 §9 형식으로 한국어 보고해. Git 스테이징·커밋·푸시·배포는 하지 마.
```

**Windows PowerShell에서 한 번에 시작**하려면 설치·로그인된 Codex CLI가 필요하다. 아래 블록은 작업 위치를 지정하고 AI를 한 번 실행한 뒤 원래 위치로 돌아온다. CLI 종료 코드는 B01~B08의 판정과 별개다.

```powershell
& {
    $ErrorActionPreference = 'Stop'
    $root = 'C:\GPT-Workspace\arkanoid'
    Push-Location -LiteralPath $root
    try {
        $spec = 'docs/ARKANOID_BATTLEFIELD_DEVELOPMENT_SPEC.md'
        foreach ($file in @('AGENTS.md','project.godot','docs/ARKANOID_BATTLEFIELD_IMPLEMENTATION_PLAN.md',$spec)) {
            if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing file $file" }
        }
        $cli = Get-Command codex.exe,codex.cmd,codex -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $cli) { throw 'Codex CLI is required. See section 9 for the SE prompt.' }
        & $cli.Source exec --sandbox workspace-write "Read AGENTS.md, docs/ARKANOID_BATTLEFIELD_IMPLEMENTATION_PLAN.md and $spec. Implement B01 through B08 now in this repository. Follow sections 8 and 9 for batched PowerShell, verification, fixes and Korean reporting. Preserve existing edits. No staging, commits, push or deployment."
        if ($LASTEXITCODE -ne 0) { throw "Codex exit code $LASTEXITCODE" }
    } finally {
        Pop-Location
    }
}
```

**AI의 최종 응답**에는 다음을 포함한다.

- B01~B08별 변경 파일, 연결 지점, 판정, 검증 명령과 증거 경로를 표로 제시한다. 실제 구현·연결과 해당 필수 검사가 모두 통과한 행만 분자에 넣어 `완료 수/8 (백분율)`을 계산한다.
- PASS, FAIL, NOT_RUN(차단 사유), N/A(실제 비대상)를 구분한다. 부분 구현이나 문서 작성은 완료 수에 포함하지 않는다. 실행하지 않은 시각·입력 검증은 통과로 표시하지 않는다.
- 오류 재현, 원인, 수정과 재검사, 사용자 변경 보존, 실제 Windows와 Web의 한계, 후속 아트에서 재확인할 겹침과 고해상도 렌더링을 적는다. 로컬 빌드, 배포, 사용자 시각 승인을 구분한다.

작성 시점에는 개발 상세 기획서와 실행 지시만 준비했다. 제품 구현과 실행 검증은 시작 전이다.
