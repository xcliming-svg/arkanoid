# Arkanoid Phase 6 개발 상세기획서

이 문서는 `UI_MIGRATION_PLAN.md`의 Phase 6을 실행하기 위한 작업 지시서다. 대상은 `C:/GPT-Workspace/arkanoid`, 읽기 전용 레퍼런스는 `C:/GPT-Workspace/castle-arkanoid/demo/index.html`과 같은 디렉터리의 문서·에셋이다. 사용자의 「Arkanoid — Godot UI 디자인 시스템 고도화 및 전투 UI·스킬트리 이식」 1–27절을 전체 요구사항으로 삼는다. 근거, 설계 결정, 구현, 실제 검증, 디자인 승인 상태를 각각 기록한다.

## 1. 확인한 기준선과 승인 범위

- SE 읽기 조사에서 대상 브랜치는 `main...origin/main [ahead 2]`, HEAD는 `5c17d76`이었고 상태 출력에 staged/unstaged/untracked 항목이 없었다. 구현 직전 도구의 읽기 전용 Git 상태·diff·로그로 다시 확인하고 사용자 변경을 보존한다.
- 대상 `README.md`와 `tools/verify.ps1`의 계약은 Godot 4.7.2 Standard다. `project.godot`에는 4.7 기능군, GL Compatibility, 1024×576, `canvas_items / keep`, 기본 nearest 필터, `pause` 액션, 한국어 `ko.po`가 설정돼 있다. Web preset은 단일 스레드다. 설치 바이너리, 템플릿, Node, Chrome/Edge는 승인된 실행으로 다시 확인한다.
- 대상 `battle.tscn`과 `skill_tree.tscn`은 export된 `screen_id`로 동작하는 공통 `scripts/ui/screen.gd` 자리표시자다. 실제 `ScreenRouter`는 숨은 후보를 `configure → prepared → commit/abort`로 교체한다. `scripts/main.gd`가 화면·오버레이 호스트, 포커스, 저장 호출, 세션을 소유한다. `GameSession.snapshot()`은 v1 진행 데이터의 복사본을 반환한다. 설정·오디오, 기존 결과·타이틀·메뉴 동작을 회귀 검사한다.
- `UI_DESIGN_SYSTEM.md` 0.2.0과 루트 `AGENTS.md`의 일반 규칙을 적용한다. `DESIGN_TOKENS.json`의 상태는 `candidate_not_approved`이고 0.1.1 상세 문서의 수치·경로·HTML Gallery·평가 점수는 비교 자료다. 최신 요청에 따라 실제 소비자가 검증한 토큰만 같은 JSON 구조에 등록해 생성의 원천으로 사용하고, 미검증 후보와 개별 승인 대상을 메타데이터로 관리한다. 규칙 충돌·전체 방향 변경·광범위한 팔레트 변경은 `UI_DECISIONS.md`에 표시한다.
- 대상 변경은 UI, 필요한 데이터·시험용 공급자·연결, 검증 도구와 관련 문서의 최소 범위를 포함한다. 원본, 저장 형식·정책, 실제 전투·경제, 배제된 에셋, 엔진·렌더러·의존성, Git commit/push/배포는 사용자 요청의 승인 범위를 따른다. 진행 중 막힌 항목은 사유와 필요한 결정을 기록하고 독립 항목을 계속한다.
- SE의 파일 읽기·쓰기 도구를 사용한다. `se_powershell_exec`는 정확한 명령 문자열에 대한 사용자 명시 승인이 있을 때 `confirmed=true`로 호출한다. 가능한 검사를 묶어 CWD, 정확한 명령, 출력·부작용 범위를 제시한다. 단계별 파일 작업을 셸 승인에 종속시키지 않는다. 승인을 기다리는 동안 읽기·구현·기존 로그 검토 등 승인과 무관한 작업을 진행한다. 기획서 작성 세션에서 Windows 명령과 실제 렌더는 실행하지 않았다.

## 2. Phase A–B · 조회 증거, 완료 기준, 디자인 결정

### 읽기 및 검증 선행 목록

1. 대상 루트와 실제 작업 경로에 적용되는 `AGENTS.md`, `README.md`, `project.godot`, `docs/{architecture,foundation_implementation_plan,reference}.md`, `export_presets.cfg`, 화면·스크립트·Theme·PO·assets·tools·tests·CI를 대조한다.
2. `docs/ui-design-system/`의 모든 문서를 읽고 `DESIGN_TOKENS.json`, `UI_ASSET_MANIFEST.json`, `UI_SOURCE_INDEX.json`의 구조와 상태를 확인한다. HTML Gallery의 CSS·JS·generated JS·`qa_review.mjs`는 과거 비교·정적 진단 도구로 열람한다. `.gdignore`와 실제 export 경계를 확인한다.
3. 원본 `AGENTS.md`, `UI_RULES.md`, `index.html`, `asset-extraction-plan.json`, `assets`, `GuiAssets`, `pixel-cursors-icons-r4`와 관련 manifest·라이선스·Git 이력을 확인한다. 현재 파일의 라인·함수·선택자, 과거 캡처, 이번 실행에서 얻은 증거를 각기 표시한다. 승인된 읽기 전용 원본 브라우저 실행이 가능하면 computed styles, 요청된 PNG의 경로·해시·크기와 지도/장착·잠금·구매·ESC를 실제 조작으로 확인한다. 정적 참조, 도달 가능한 조건부 경로, 무효화된 cascade, 비교·디버그·미구현을 구별한다.
4. 런타임 변경 전에 기존 Import/Smoke, foundation 및 가능한 Native/Web 회귀 기준선을 확보한다. 코드·에셋 변경 전에 `UI_INVENTORY.md` 또는 `UI_AUDIT_REPORT.md`에 새 근거를 보강하고, `UI_MIGRATION_PLAN.md`에 이번 범위·완료 기준·접근 불가 항목을 연결한다. 아래 사실과 숫자가 달라졌으면 원본 변경 여부를 확인하고 원인과 최신 기준을 남긴다.

### 현재 소스에서 직접 확인한 관계

라인은 이번에 읽은 `demo/index.html` 기준이다. 크기·색상과 의도는 별도로 검토한다.

| 역할 | 관찰한 소스 및 관계 | Godot 이행 계약 |
|---|---|---|
| 전투 슬롯·전장 | L934–958 `battlefieldLayout/castleHudLayout`, L2074–2116 `renderEquippedHUD/combatSlotGeometry/skillTreeBandGeometry`. 가시 장착 슬롯과 방벽을 합친 그룹은 중앙 탑 몸체의 두 중심 중간에 정렬한다. 빈 슬롯을 숨겨도 키는 원래 인덱스다. 프로필 `b` 40px, 일반 8px, 방벽 16px, 구매 표면 18px와 별도 hit padding. 트리 슬롯은 해당 y/중심과 크기 관계를 공유한다. | 가시 그룹 중심·원래 ID·방벽 분리 및 하단 기준선을 보존한다. 월드 좌표는 주입받는다. 기능별 표시·입력 영역을 비교한다. |
| HP·상태 패널 | L159–160/L320–321의 frame/fill과 마스크, L2118–2141의 HP와 시간 갱신 및 `rightStatusBounds`. HP는 하단 전체 HUD 폭에 붙고 포인터 입력을 통과시킨다. 우측 패널은 세 번째·네 번째 탑의 **몸체 안쪽 경계** 및 성벽 높이를 쓴다. 코인·처치·시간은 공통 아이콘/숫자 열을 갖는다. | 월드 좌표에서 얻은 HP 폭·우측 bay·하단 기준을 변환하고 소형 bay에는 겹침 없는 대체 배치. HP 비율과 값은 모델에서 공급한다. |
| 활성 외형·에셋 | L1877–1885 `activeHudProfile()`는 `originalSlotProfile("b")`. 기본 아이콘은 L888–899 `willosunaRole/uiIconSource`. L1915의 `selectedFrameSource`는 PNG의 고정 경로가 아닌 Canvas 팔레트 변환 경로이고 L2501–2510의 닫기 badge는 별도 파생이다. HP 32px 변형은 `data-logical-grid` 조건부다. L2371–2377의 `willosunaSkillMap/skillIconMarkup`는 개별 그림이다. | 프레임/표면/상태/커서만 선별한다. 프로필 비교·원본 개별 스킬 그림·HTML 런타임 가공은 이행 범위에서 제외한다. 도달 조건, 규칙 승자, 원본/파생을 manifest에 기록한다. |
| 그래프·상세 | L1838–1861 `progressionData/skillState`, L2420–2428과 L2498–2576 `skillMapLayout/renderSkillTree`. 스킬 40개, 선행 엣지 45개, 가상 root에서 시작 스킬로 연결 5개, 시각 위치 41개다. 선택/장착과 무관하게 목적지 성장을 연결선으로 표현한다. 잠긴 노드는 그래프에서 정체를 감추고 열리는 상세에는 이름·설명·조건을 표시한다. 상세는 노드에 앵커되고 그래프 배율의 영향을 받지 않는다. | 정의와 배치를 별도 데이터로 두고 DAG·루트를 검증한다. 상세를 독립 레이어로 두고 경계에서 위치를 조정한다. 정체 표시 정책, 새 발견과 구매 가능의 차이, 키보드 탐색을 유지한다. |
| 입력·내비게이션 | L1853–1869와 L2603–2696 슬롯/구매 검증 및 공통 place 경로, L2722–2745 확대·패닝·완료·ESC. `startNextBattle`과 `showGameScreen` L2790–2811은 브라우저 화면/전투 수명을 바꾸며 `applyCombatValues` L2379는 빈 함수다. `setPreview` 등은 초기 실험·테스트 경로다. | 공통 명령·취소 계약을 적용한다. 원본 라운드 시작/강제 종료·프리셋·브라우저 입력 코드는 대상 제품에 들이지 않는다. 목표 경로는 기존 라우터와 UI 세션 모델을 통해 연결한다. |

원본 인벤토리에는 소스 위치 → 발동 조건·실측·에셋 → 관측 사실과 해석 → 장점/문제 → Godot 대응·분류 → 채택 근거와 테스트를 남긴다. 정적 정보와 조건부 동작을 포함해 이식·개선·통합·데이터만·인터페이스만·fixture·제외·권리/설계 보류를 기록한다. 크기, 색, 클릭 영역의 사실은 해당 선택자 우선순위와 computed 값을 대조한다.

### 보완할 규칙과 비교 후보

| 분류 | 검토 대상 | 실행 기준 |
|---|---|---|
| 1 그대로 적용 | DS-01~20의 계층·의미 색·공통 컴포넌트·권리·검증 원칙, 대상의 Fusion Pixel와 번역, Router/Overlay/저장 | 규칙 본문 중복 없이 `UI_COMPONENTS.md`, `UI_INTERACTION_SPEC.md` 등 소비 문서에 연결한다. |
| 2 실행 계약 보완 | 토큰 생성/버전/검사, 상태 축과 의미, 게임과 좌표 데이터 분리, 슬롯/상세·포커스 관리 | 계약, 타입, 키와 실제 검증 위치를 아래 단계에 구현하고 문서에 맞춘다. |
| 3 수치 재검토 | HUD 슬롯·구매 클릭 영역, 상태 계층, 노드 밀도, 상세 크기, 행 높이·글리프 | A는 40/18px 및 근접 상세 후보. B는 공통 슬롯 44px와 구매 hit 28px, 8/16px 슬롯 간격, 16px 안전 여백, Fusion Pixel 10px 배수 기준으로 시작한다. B의 6+방벽 그룹은 364px이며 A는 336px다. 두 후보를 같은 Godot 컴포넌트로 전환해 읽기·히트 영역·겹침을 실측하고 선택한다. |
| 4 충돌 | 과거 토큰의 승인 상태, HTML의 다음 전투/결과 경로와 현재 Router 범위, ESC의 앱 우선 소비 | 현행 가이드와 결정 기록에 근거를 남긴다. 기존 save/result 구조와 호환되는 UI 연결 및 로컬 취소를 구현한다. |
| 5 누락 | geometry 부재 시 fallback, 드롭·닫기 포커스의 수명, 역할별 이미지/마진/핫스팟, 격리 Gallery | 아래 상태·레이아웃·에셋·패키지 계약에 반영한다. |
| 6 실물 검증 | 따뜻한 중립 전경·석재 프레임과 냉색 표면, 합성 대비·색각·키보드·장문, 확대/축소, 정수·비정수 렌더 | 현행 팔레트 중심으로 글자/아이콘/배치와 상태 별 렌더를 확인한다. 포커스 윤곽, 선택 프레임, 재화 아이콘/수치, 위험 문구/게이지로 비색상 구분을 준다. |
| 7 별도 승인 | 새 저장 의미·실제 라운드·경제·대규모 팔레트·새 폰트/외부 의존성, 공개 저장소 배포권 | 보류 사유, 검증 가능한 대체 경로, 필요한 결정만 기록한다. |

- 의미 토큰은 배경·일반/상승 표면·정적 프레임·주/보조/비활성 전경·재화·선택·포커스·위험·경고·긍정·잠금·edge·grid·장식을 역할로 관리한다. 0.1.1 후보와 foundation 값을 추출해 중복 의미와 대비를 점검한다. 2/4/8/12/16 계열과 10px 글꼴은 첫 비교의 기준이다. 가격/수치 열은 우측 정렬하고 긴 값의 전체 접근성을 보장한다. 최소 영역, 한글 기준선, 수학 기호·시간·항상 같은 열 폭, 장문 wrap을 검증한다.
- B의 상세 후보는 확대와 독립인 폭 제한·내부 스크롤 및 노드 옆 clamp다. 옆 공간이 부족하면 예약된 도킹 영역을 비교하고 실제 선택 기준을 남긴다. fit 상태의 글자는 화면 밀도에 따라 작아질 수 있으므로 상세 텍스트를 별도로 읽을 수 있어야 한다. HP는 texture clip과 Godot 범위 게이지를 비교해 프레임/오버플로/라이선스/0% 렌더에 맞는 쪽을 선택한다.
- 상태 우선순위는 `UI_INTERACTION_SPEC.md`에 실제 조합으로 기록한다. hidden은 시각·입력·포커스 제외, disabled는 실행 차단과 이유 노출, locked는 조건/열람 가능 여부 분리, focus와 selected는 동시 식별, pressed는 hover 위에 표시, drag source/valid target/invalid target은 선택과 다른 단서로 구분한다. available/owned/equipped/new/poor/max를 별도 축으로 유지한다. 피드백은 안정된 레이아웃과 즉시 이해할 수 있는 텍스트/모양을 기본으로 두고, 모션은 짧고 취소 가능하며 제품 설정 스키마 변경을 요구하지 않는 정적 기본 표현을 사용한다.
- 추가 기술 근거가 필요하면 기존 E-레지스트리의 Godot 4.7 [Control](https://docs.godotengine.org/en/4.7/classes/class_control.html), [Theme](https://docs.godotengine.org/en/4.7/classes/class_theme.html), [StyleBoxTexture](https://docs.godotengine.org/en/4.7/classes/class_styleboxtexture.html), [Multiple resolutions](https://docs.godotengine.org/en/4.7/tutorials/rendering/multiple_resolutions.html)을 적용한다. 접근성은 텍스트 대비/포커스/입력 대체를 측정하며 가이드 권장치의 환경과 실제 프로젝트 채택 근거를 구분한다. [Xbox Accessibility Guidelines](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/) · [Game Accessibility Guidelines](https://gameaccessibilityguidelines.com/full-list/) · [DTCG token format](https://www.w3.org/community/reports/design-tokens/CG-FINAL-format-20251028/)

## 3. Phase C · 공통 구현과 에셋

| 작업 | 대상 경로 후보 및 계약 | 종료 조건 |
|---|---|---|
| C1 토큰·생성 | `docs/ui-design-system/DESIGN_TOKENS.json` → `tools/ui/generate_tokens.mjs` → `assets/ui/generated/arkanoid_theme.tres` 및 실제 필요한 geometry·time 값용 typed resource. 도구는 기존 Node 표준 모듈을 사용한다. type/range/unit, duplicate key, alias 방향/미정의/순환, 승인 대상 선택, 결정적 직렬화 및 `--check` drift 통제를 적용한다. 웹 비교 도구가 현재 스키마를 읽는 방식도 확인한다. | 두 번 생성해 바이트가 같고 check가 변경을 검출한다. 런타임은 docs JSON·HTML을 로드하지 않는다. Theme 값과 레이아웃 소비자의 역할이 추적된다. |
| C2 Theme·컴포넌트 | `scripts/main.gd`의 지역 폰트 복제 및 기존 공통 Theme/focus를 재사용한다. 새 문구는 기존 `UiText.get_text`와 `assets/i18n/ko.po`의 안정 키로 연결하고 긴 번역과 누락 키를 확인한다. 새 변형은 `Button/PanelContainer`에 적용하고 기존 메뉴/설정/결과의 일반 스타일 소비자를 보호한다. `scenes/ui/components/`에는 필요한 공통 조합만 둔다. C01/02/03/05/06/09/15/16 우선. 구매·아이콘 버튼은 공통 버튼 변형, 정적 전투 프레임과 조작 가능한 트리 슬롯은 공통 시각 프레임을 공유한다. | 새 화면과 Gallery가 같은 Theme/Resource/컴포넌트를 인스턴스화한다. 라벨과 버튼의 역할, 포커스, 상태 및 텍스트 크기 차이를 실제로 확인한다. |
| C3 에셋 계보 | 후보는 `floor-hp-{frame,fill}-32.png`, stone/b 슬롯 normal과 런타임 selected, original 버튼 및 b 구매 variant, Willosuna의 lock/check/close/warning/plus/minus/coin/skull/hourglass/hammer 및 실제 필요한 커서다. `GuiAssets` atlas와 파생물은 rect·RGB/A·유효 경계·파일 존재·SHA-256·라이선스·사용 경로를 대조한다. `faq.txt` 목록이 보였으나 SE 직접 읽기는 ENOENT였으므로 재조회하거나 권리 미확정으로 둔다. | 승인 자산만 필요한 크롭·파생으로 등록한다. `UI_ASSET_MANIFEST.json`에 ID, 제작자·팩·권리, 사용 근거, 원본/크롭/잉크 크기, 해시, recipe, 소비처, 승인 상태와 커서 hotspot을 남긴다. |

Willosuna 팩 원문은 게임 사용·수정을 허용하고 이미지 자체를 asset pack/library/collection으로 재배포하는 것을 제한한다. 공개 저장소의 원본/파생 소스 배포 근거를 별도로 확인한다. 불명확한 역할은 공통 중립 도형·텍스트·Godot 기본 커서로 즉시 검증 가능하게 표시하고 manifest에 교체 지점을 남긴다. 개별 스킬 artwork 영역은 비워 두고 `artwork` 키 또는 선택적 Texture2D 참조를 제공한다. 원본 비트맵 계열의 색변환이 승인되면 알파·픽셀·nearest를 보존한 오프라인 recipe를 남기고 UV/크롭, nine-slice texture margin과 content margin을 각각 측정한다. 팩 전체·원본 백업·비교 테마·세계/스킬 스프라이트를 반입하지 않는다.

## 4. Phase D · 전투 HUD와 독립 상태 모델

### 파일·경계·입력

- `scenes/battle/battle.tscn`의 기존 루트 경로와 ID를 유지하면서 전투 전용 Screen 스크립트와 HUD를 연결한다. 빈 월드용 Control/Node2D와 HUD Control을 분리해 앵커를 둔다. 데이터는 타입이 지정된 읽기용 HUD 스냅샷, 변경 시그널 및 검증을 수행하는 명령으로 전달한다. `scripts/session/`에 전투 UI 공급자를 두고 컨트롤은 코인·전투 보너스·방벽 수량·HP를 직접 쓰지 않는다.
- geometry 계약은 viewport/UI 좌표의 `playfield_rect`, 하단 HP용 폭/기준선, 중앙 bay/슬롯 x, 우측 정보 bay와 하단 공통선으로 제한한다. 실제 월드 어댑터는 월드/캔버스의 변환을 적용한 Rect/기준선을 제공한다. 현재 화면은 논리 viewport의 안전 영역에서 계산한 교체 가능한 기본 geometry를 주입받는다. resize/geometry 변경에만 갱신하며 월드 스프라이트 크기나 계절 수치를 상수화하지 않는다. 우측 bay에 긴 값이 들어가지 않으면 안전 영역 내 대체 열/행을 선택하며 슬롯 hit와 겹치지 않는다.
- 하단 HP 게이지는 비대화형이며 숫자 및 위험/회복을 색 이외의 단서로 전달할 수 있게 한다. 양의 최대값과 유한 입력을 검증하고 유효한 현재값을 `[0, max]`에 clamp한다. 비정상 max 또는 비유한 입력은 기존 정상 스냅샷을 보존하고 명령 실패로 반환한다. 0%는 실제 빈 fill, 1%는 픽셀 그리드에서 구분 가능, 100%는 프레임 안을 채운다. HP 증감과 최대값 변경은 전달된 현재·최대 스냅샷으로 표현한다. 입력 선점 없이 갱신한다.
- 여섯 슬롯에서 가시 장착 카드만 배치하고 키는 실제 1–6에 대응한다. 구매 및 키보드 입력은 같은 `buy_upgrade(slot_id)`를 호출한다. 검증은 활성 전투 UI, 슬롯·스킬 일치, 추가 강화 한도, 가격·잔액, 재진입 및 stale revision을 포함한다. 정상 구매에서만 코인 차감·보너스 증가·변경 신호가 함께 일어난다. 원본 식은 `20 + 5 × (stage − 1) + 15 × current_bonus`이며 UI 공급자의 초기 데이터 계약으로 둔다. 재화 부족·최대·종료·빈 슬롯은 다른 상태와 안내를 갖게 한다. 키 echo와 중복 이벤트를 처리하되 새로 누른 유효 구매까지 차단하지 않는다.
- `wallUnlock` 권한에 따라 방벽을 표시하며 수량이 0이어도 유지한다. 원본의 `min(20, 50 − stock − placed)`를 0 이상으로 제한하고 구매량과 가격이 같은 규칙을 공급자에서 검증한다. 20/50 및 원본 초기 수량 10은 교체 가능한 UI 공급자 관측값이다. 이번에는 설치 실적 입력이 있다면 읽기용으로만 소비하며 실제 방벽 생성·충돌·수량 소모는 연결 대상 인터페이스로 남긴다. B/버튼은 모드를 동일 명령으로 전환하고, ESC/명시적 종료/종료 스냅샷/화면 이탈 및 포커스 상실로 임시 입력을 정리한다. 모드 상태를 프레임·라벨/피드백·기본 커서로 알린다.
- 우하단 C05 행은 코인·처치·남은 시간의 아이콘 열과 값 열을 공유한다. 긴 수치에는 공간을 예약하거나 축약값과 전체값을 제공하고, 시간은 공급자 값을 `MM:SS` 이상의 필요한 폭으로 표시한다. 시간이 0이어도 UI가 라운드 종료·보상·Result를 결정하지 않는다. 값을 변경하는 QA 조작은 Gallery/테스트가 공급한다.

## 5. Phase E · 40개 스킬 및 트리

### 콘텐츠와 상태 명령

1. `progressionData.nodes`의 안정 ID, 이름/설명, 계열, 단계, 최대/추가 레벨, `req/reqLevels`, 적용 대상·설명에 필요한 원본 메타데이터를 데이터로 추출한다. 활성 `skillMapLayout` 41개 좌표를 별도 시각 데이터에 둔다. 이전 `x/y`는 근거가 필요한 경우만 참고한다. 테스트는 원본과 정규화된 ID·엣지·요구레벨 대조, 중복/미정의/순환/범위/위치 누락 및 subtree 배타 판정을 포함한다. 현재 루트는 `attack, rate, coin, def, heart`다. `fragp`의 `frag Lv.2 + pierce Lv.1`처럼 다중·상위 요구 레벨을 유지한다. `bomb/fire/ice` 후손의 배타성은 그래프 탐색으로 검증한다. artwork 연결 지점만 정의한다.
2. 읽기 전용 정의와 공유 세션 내 성장 모델을 나눈다. 모델은 ranks, 실제 지급 비용 스택, discovered/viewed, 코인과 여섯 개 슬롯의 유일한 소유자다. 성장은 원본 계산 `20 + 5 × (stage − 1) + 15 × current_rank`, 장착 가능성은 `rank > 0 && extra > 0`, 용량은 누적 랭크 `[0, 0, 6, 14, 24, 36]`의 관측값을 초기 데이터로 사용한다. 화면과 UI 토큰에서 규칙 숫자를 정의하지 않는다. 작업 UI의 편집 허용은 활성 트리 화면과 유효한 세션에서 확보한다. 원본 브라우저의 `battleEnded` 플래그를 대상 세션 결과나 전투 승패로 설정해서 얻지 않는다.
3. 모델 API에는 구매/강화, `refund_rank(id)`, `place_skill(id, target_slot, source_slot/expected_revision)`, 해제, 상세 확인 명령이 필요하다. 상세 장착은 첫 유효한 빈 슬롯을 선택한다. 클릭·드래그는 동일 배치 명령으로 합류한다. 이미 장착된 스킬은 빈 슬롯으로 이동하거나 점유 슬롯과 교환한다. 새 스킬을 점유 슬롯에 드롭하면 교체한다. 동일 슬롯·잠금·미등록·캡처가 오래된 payload·외부 드래그는 거부하거나 부작용 없는 no-op으로 처리한다. 대상과 원본·용량·장착 중복 여부를 모두 검증하고 한 번에 커밋한다.
4. 환급은 선행 요구 레벨을 깨는 보유 종속 기술이 없고 실제 마지막 구매 비용이 존재할 때 허용한다. 정확히 마지막 비용을 반환하고 랭크 및 용량이 내려간 뒤 유효하지 않은 장착을 하나의 원자적 변경으로 정리한다. 부족·조건 미충족·배타·최대·실패한 환급에서 코인·기록·랭크·슬롯·발견 상태가 전부 보존되는지 확인한다. UI는 원본 상세 모드에 따른 강화/장착/해제/환급 가시성을 근거로 삼는다. 장착된 기술 및 자동 적용 기술의 환급 경로와 실패 사유를 제공한다.
5. 성장 경로 보기는 루트·발견·보유와 원본 reveal 규칙을 적용한다. 전체 보기는 40개를 열람하되 잠금/배타 노드의 틴트·아이콘·정체 표시 규칙을 유지한다. 신규 접근 표시는 코인 보유와 독립이며 최초로 가시 상세를 확인하면 사라진다. 각 실제 edge는 가시 노드의 요구 레벨과 성장 상태로 idle/ready/active를 계산한다. 선택·장착과 무관하게 갱신한다.

### 씬과 조작

- `scenes/skill_tree/skill_tree.tscn` 및 해당 스크립트는 C05 헤더와 C11 그래프, 독립 C12 상세, C13 여섯 슬롯, 방벽 전용 표면, 완료 버튼을 조합한다. 헤더는 코인·해금/장착 수를 보여 준다. 그래프는 clip된 고정 영역과 한 개의 변환 가능한 콘텐츠 부모로 격자·노드·연결선을 구성한다. 선은 `_draw` 등의 배치 처리로 노드 뒤에 표시한다. 출발/도착 좌표는 노드 정보에서, 관계는 선행 데이터에서 가져온다.
- 그래프 확대·축소 버튼, 포인터 기준 휠, 빈 영역 패닝, fit, reset, 성장/전체 보기 전환을 제공한다. 포인터 좌표는 실제 UI/콘텐츠 트랜스폼의 역변환을 사용한다. 드래그 임계값·pan bound·zoom bound를 토큰으로 검토하고 빈 공간 패닝 종료가 노드 클릭으로 이어지지 않도록 한다. 노드가 가시 영역을 벗어난 키보드 탐색에서는 위치 확인이 가능하게 만든다.
- 노드는 프레임, 비어 있는 artwork 영역, 제목/레벨/상태, focus/selected를 갖는다. 그래프 축소에서 이름과 레벨의 우선순위를 정하되 선택 시 상세에서 이름·설명·조건·비용·실패 사유가 모두 읽혀야 한다. C12는 고정 크기 Preview를 가진 별도 화면 레이어의 패널이다. 좌우·상하 후보 순서로 위치를 맞추고 안전 영역에 clamp하거나 도킹한다. 헤더·슬롯을 침범하면 내부 스크롤을 사용한다. 상세를 닫으면 출발 노드에 포커스를 복귀시키고 화면에 없으면 탐색 기본점으로 보낸다.
- 하단 잠긴 슬롯은 요구 누적 Lv.를 노출하며 드롭을 거부한다. 빈 슬롯과 점유 선택, 이동 취소, 해제, 방벽 보이기, 드래그 source/valid/invalid 피드백을 갖는다. `_get_drag_data/_can_drop_data/_drop_data`, drag-end notification, focus-out 및 screen exit를 사용하고 드래그/클릭 이동을 하나의 상호 배타적 제스처로 처리한다. 유효 대상에만 미리 표시하며 최종 검증과 mutation은 모델에서 수행한다. 창 포커스 상실·ESC·모달/화면 변경 후 임시 표시가 초기화되는지 확인한다.

## 6. Phase F · 화면·세션·저장·입력 통합

| 연결 지점 | 구현 계약 및 실패 기준 |
|---|---|
| `scripts/ui/screen.gd` | 필요 시 표시 구성용 보호 hook만 뽑아 전투/트리 전용 하위 Screen과 기존 공통 화면이 `configure(Dictionary)`, `prepared`, `intent(StringName)`, `focus_default()`, notice를 공유하게 한다. 후보 `_ready`가 모델 명령을 호출하거나 현 화면을 바꾸지 않게 한다. |
| `scripts/main.gd`와 `GameSession` | 모델은 같은 세션에서 한 번 생성하고 앱이 현재 허용된 화면에 주입한다. 세션 성장 모델과 교체 가능한 전투 UI 공급자는 저장 스냅샷과 독립이다. 새 게임/Continue의 후보 모델 생성은 기존 준비 트랜잭션에 결합한다. 실패하면 이전 화면·모델·스냅샷·저장 파일·포커스를 보존한다. 후보 화면은 commit 후에만 입력이 활성화된다. |
| 탐색 | Title → Menu → Battle, Continue → 기존 resume id, Battle의 스킬트리 진입 및 Tree의 완료 → Battle을 기존 `request_session_screen` 계약으로 연결한다. 실제 코드에서 `_on_screen_intent()`가 `_handling=true`를 설정하고 `_can_command_session()`이 그 동안 요청을 거부하므로 내부 공통 transition 경로를 분리하거나 단일 가드를 같은 코드 위치에서 통과하게 한다. 가드를 통째로 풀거나 UI가 Router를 직접 호출하는 방식은 배제한다. |
| 전투 UI 수명 | 전환은 동일 세션 안의 UI 탐색이다. 트리 완료에서 최신 장착과 방벽 권한을 전투 UI 공급자에 전달한다. 기존 장착의 보너스 보존 및 해제 기술의 정리 같은 프리뷰 정책은 명시적, 교체 가능한 메서드로 두고 실제 라운드 초기화와 연결점은 설계 유보한다. 생성 후보가 공유 상태를 쓰지 않고 성공 후 적용하는 경로를 통합 테스트한다. |
| 결과 | 현재 허용 전이는 Battle/Skill Tree → Result → Menu다. Result 도달 및 복귀는 기존 `request_final_result(success)` 호출과 세션 지원 경로에서 테스트한다. HP/시간/임의 UI 버튼으로 결과를 강제하지 않는다. 제품 UI에서 전투/성장 이후 자연 승패, Result → Tree/재도전은 실제 컨트롤러와 별도 기획을 기다린다. |
| 저장 | `schemas.gd`, v1 키 집합, 기존 `GameSession.snapshot()`과 `save_checkpoint()`, 임시 세션, 손상/미지원 처리 및 rollback을 보존한다. 변경 가능한 UI 공급자 시작값은 출처와 목적을 명시한다. 원본 초기 코인 300 후보를 채택하면 세션에서 UI 구매 경로를 조작하기 위한 임시 시작값으로만 쓰며 과거 `setPreview(true,false)`의 선해금·장착·임의 코인 조작을 제품에 노출하지 않는다. 이번 성장·결제·장착 메모리는 Battle↔Tree에서 유지되고 프로세스 재시작 후에는 v1이 실제 보장하는 값만 복원한다. 이전 growth 키나 값, v1 정책을 덮어쓰지 않는다. 신규 영속화는 별도 승인에 기록한다. |
| 입력과 포커스 | 앱이 ESC를 먼저 처리한다. 열린 모달 → 현재 활성 화면의 로컬 취소(드래그/클릭 이동·패닝 → 상세/설치 모드) → 기본 Pause 순으로 위임하고 한 단계만 소비한다. 알림·HP 등 순수 표시 요소는 필요한 곳에서 `mouse_filter = IGNORE`, 실제 조작은 GUI 이벤트 소비, 미래 월드 조작은 처리되지 않은 입력 계약에 둔다. Shortcut은 echo, 입력 편집/팝업, 활성 Screen, 모달 여부, draggable 상태를 확인한다. 활성 화면 변경·focus-out·modal 진입은 임시 입력/커서/신호를 정리하며 모달 stack과 포커스 복원을 유지한다. |

반복 진입에서 연결을 누적하지 않고 노드·타이머·드래그 preview 참조를 해제한다. 화면 측 스냅샷은 내부 가변 컨테이너를 노출하지 않으며 명령 승인 후 관련 UI만 재렌더한다. 명령은 타입이 정해진 성공/실패와 번역 가능한 사유를 반환하고 실패 시 성장·슬롯 변경 시그널을 내보내지 않는다. 이미 공개된 앱 함수의 부작용과 반환값을 회귀 검사한다.

## 7. Phase G · 검증, 수정 및 인수

### Gallery 및 스크립트

- `tests/ui/` 아래에 독립 실행 Gallery 씬과 fixture를 두는 방안을 우선한다. `scenes/ui/gallery/`가 필요하면 `all_resources` Web preset에도 해당 경로를 명시적으로 제외하고 독립 PCK 검사를 확장한다. Gallery에서 생산 Theme과 실제 컴포넌트/화면을 직접 구성하고 모든 상태를 전용 데이터 공급자에만 전달한다. 새로운 user:// 격리 경로나 메모리 Store를 사용한다. 정상 사용자 데이터에 접근하는 앱의 기본 부트스트랩을 우회할 때는 기존 테스트 주입 경계를 재사용한다.
- 팔레트·타이포그래피·패딩·프레임·아이콘·포커스·동작 상태와 A/B 레이아웃 및 HUD/트리 전체 조합을 같은 Gallery에서 전환한다. 대비와 버튼 경계를 포함한 측정, 한글 및 긴 문구, 긴 값을 캡처한다. `UI_VALIDATION_LOG.md`에 캡처 경로, 해상도/배율/로케일, fixture ID, OS·브라우저·버전과 필요한 경우 입력 방식·프레임을 남긴다. 사용 가능한 동일 환경에서 이전/이후를 비교하고 실제 확인되는 차이를 기록한다.
- 결정적 모델 케이스, Godot GUI 입력, 기존 foundation 회귀, 독립 PCK와 Chromium Web을 구별한다. `foundation_runner.gd`, `native_ui_runner.gd`, `web_qa.mjs`, `check_pack.gd`의 기존 실행과 마커를 보존한다. 기존 테스트로 못 잡는 명령 무결성·씬 입력 회귀를 `tests/ui/`의 별도 러너 또는 기존 러너 확장으로 검증한다. PCK에서 새 필수 런타임 파일 및 폰트 라이선스는 포함되고 docs/tests/tools/build, Gallery, fixture, 미승인 파일은 제외되는지 실제로 확인한다.

### 요구사항별 필수 통과 조건

| ID | 항목 | 인수 증거 |
|---|---|---|
| V01 | 소스·가이드·시각 결정 | 활성 cascade·조건부 경로·40/45 원본 데이터·배치 관계·레거시 분류·권리 근거. DS 규칙 7분류 및 같은 Godot 컴포넌트의 A/B 비교. 디자인 채택/검토/승인 상태를 기록한다. |
| V02 | Theme·패키지·실제 구성 | 토큰 형식/alias/drift, GDScript parser, Import, 씬/Resource·번역 키·Theme 소비, 렌더·패키지 검증. 시작 및 검증 마커와 로그를 확인한다. |
| V03 | HP | 0/1/50/99/100%, 손상/회복/최대 재설정, 입력 음수·범위 밖·max 0·비유한 수. 기존값 보존/클램프, 피드백과 클릭 통과를 검증한다. |
| V04 | 슬롯/전투 구매 | 0~6, 원래 인덱스 중간 공백, 키 1–6, 가격·코인·보너스·최대·부족·종료, 마우스/키 echo·경합·stale. 실패 전후 스냅샷을 비교한다. |
| V05 | 방벽/패널 | 미해금, 해금·수량 0·구매·최대/부족·설치 모드/명시적 종료/B/ESC/focus-out. 숫자/타이머 장문, HUD 정렬, 보상/승패 독립 검증을 포함한다. |
| V06 | 스킬 데이터/모델 | 모든 40개 스킬, 45개 선행 엣지와 5개 가상 root edge, 요구 레벨, 배타성, 발견·잠금·신규·접근·해금·최대. 성공/실패 해금·강화·환급, 실제 지불액, 종속 기술에 의한 환급 거부와 용량 감소를 검증한다. |
| V07 | 장착 모델 및 GUI | 여섯 슬롯 잠금/해금, 장착·해제·이동·교환·교체, 클릭과 드래그, 동일·잠김·범위 밖·만료된 drop, 취소·포커스 상실. 명령 한 번과 실패 시 상태 보존을 확인한다. |
| V08 | 그래프/상세/접근성 | 성장/전체, pan·cursor zoom·fit·reset, 있을 수 있는 숨은 선택·드래그 종료, 경계·긴 설명 scroll, 상세의 확대 독립성, 키보드 탐색과 닫기 포커스 복귀. 중요한 상태는 색 없이 식별 가능해야 한다. |
| V09 | 통합/회귀 | Title → Menu → Battle ↔ Tree, 기존 Result 명령 → Result → Menu, Continue의 두 재개 지점, Pause/Settings/Confirm, 취소·ESC·포커스·입력 차단, 후보 준비 실패·저장 실패·과거 v1·임시 세션, 반복 전환/중복 신호/메모리 및 기존 테스트를 검증한다. |
| V10 | 실제 화면/플랫폼 | 1024×576에서 Native 및 Web 실제 실행, 1280×720, 1920×1080, 2048×1152, 작은 창·비정수·다른 종횡비에서 시각 검증. 잘림·겹침·기준선·font glyph·대비·픽셀·클릭 및 콘솔 오류를 검사한다. 지원하지 않는 조합은 이유와 실제 검사한 범위를 남긴다. |

### Windows 검증 명령 및 결과 해석

프로젝트 루트 `C:/GPT-Workspace/arkanoid`에서 실행한다. 아래 각 명령은 계획된 예시다. 실행 전 확인된 환경과 새 러너 실경로를 반영한 정확한 명령 문자열을 승인받는다. 실제 엔진이 `godot_console` 또는 절대경로라면 해당 실행 파일과 `-Godot`을 사용한다.

```powershell
godot --version
.\tools\verify.ps1
godot --headless --path . --script res://tests/foundation_runner.gd
godot --path . --script res://tests/native_ui_runner.gd
.\tools\verify.ps1 -Export
node --check tools/web_qa.mjs
node tools/web_qa.mjs
```

- 기존 `verify.ps1`은 Import, Smoke와 `ARKANOID_SETUP_READY`, Export/PCK 부팅, `ARKANOID_VERIFY_OK`를 검증한다. `-Export`가 만든 최신 `build/web/index.pck`는 `docs/architecture.md`의 분리된 빈 임시 프로젝트 방식으로 `tools/check_pack.gd`를 실행해 검사한다.
- Foundation과 Native는 `ARKANOID_FOUNDATION_OK`, `ARKANOID_NATIVE_UI_OK` 및 assertion 수를 확인한다. Standalone Gallery는 실경로를 만든 뒤 `godot --path . res://tests/ui/ui_gallery.tscn`으로 실제 창을 열어 검증한다. 신규 check 모드는 실행 경로 생성 후 `node tools/ui/generate_tokens.mjs --check`를 사용한다. 변경 GDScript를 `--check-only --script res://…`로 확인한다.
- Web은 기존 Node 표준 WebSocket이 있는 Node와 설치된 Chrome/Edge에서 최신 export를 localhost로 실행한다. `ARKANOID_WEB_QA_OK`, console, 실제 focus/ESC/입력·저장 회귀 및 캡처를 확인한다. web_qa의 기존 범위에 없는 실제 새 HUD/트리 상호작용은 러너를 확장하거나 별도 수동 브라우저 검사로 증거를 채운다. 외부 공개 호스팅은 범위에 없다.
- 모든 실행에서 명령, 환경·버전, 종료 코드, 오류·경고·누수, assertion 수, 출력 경로를 저장한다. 기존 문서의 foundation 85/85, native 30/30, Web 16/16은 당시 보고의 참고값이므로 이번 검증 칸은 새로 채운다. 승인·브라우저·엔진 부재는 해당 항목 `NOT_RUN`, 확인된 결함은 `FAIL`로 남긴다.

### 마무리 및 기록

1. 정적 검사 → Native·로컬 Web 실행 → 시각·입력·모델 실패 재현 → 원인 수정 → 영향을 받은 검사 재실행 → 기존 회귀의 순서로 반복한다. 실패를 통과시키기 위해 목업·기능 삭제·기대값 완화를 사용하지 않는다.
2. `UI_MIGRATION_PLAN.md`에 A–G/Phase 6 매핑과 실제 상태, `UI_DECISIONS.md`에 결정·근거·대안·승인, `UI_VALIDATION.md`와 `UI_VALIDATION_LOG.md`에 현재 실행 방법과 실제 결과를 남긴다. 필요한 경우 `GODOT_UI_ARCHITECTURE.md`, `UI_COMPONENTS.md`, `UI_INTERACTION_SPEC.md`, `UI_ASSET_GUIDE.md`, `UI_ASSET_MANIFEST.json`, `UI_INVENTORY.md`에 실제 경로·토큰·교체 방법을 연결한다. `UI_DESIGN_SYSTEM.md`와 `UI_GOVERNANCE.md`의 일반 규칙은 실제 누락·충돌 범위에서만 보강한다.
3. 운영 문서에는 신규 화면/버튼/패널/슬롯/상태/아이콘/팔레트 역할 등록, 토큰 생성·검사, 스킬 정의와 배치·artwork 교체, HP/경제/효과/방벽/geometry 공급자 연결, Gallery·Native·Web 확인 방법이 실제 소비자 경로와 함께 있어야 한다.
4. 최종 보고는 1–27절의 원범위를 유지하고 V01–V10에 요구사항과 구현 경로를 맵핑한다. 실제로 연결된 기능, `PASS/FAIL/NOT_RUN/N/A` 검증, 디자인 승인 상태를 별도 열로 보고한다. 변경 파일·신규 리소스, 실행 명령/버전/환경, Native 및 Web 경로/캡처, 원본과 개선안 차이, 발견·수정·재검증, 미확정 저장/실제 게임 규칙·에셋 권리·placeholder·잔여 검사를 명시한다. `N/A`는 실제 범위 밖에 근거를 붙여 사용한다. 필수 기준 미충족은 전체 완료와 구분한다.

## 8. 실행 순서와 게이트

| 단계 | 기존 마이그레이션 계획과 대응 | 넘어가기 전에 확보할 것 |
|---|---|---|
| A 조사 | 0 잔여 조사, Phase 1–5 근거 확인 | 문서·Git/경로/계약·정적 원본·조건부 자산 분류·baseline 한계 |
| B 디자인 | 0 잔여와 2 비교 기준 | 규칙 분류, 검증 가능한 A/B 후보, 핵심 상태·레이아웃·완료 기준 |
| C 공통 구현 | 1 생성/Theme/컴포넌트/Gallery | 토큰 생성·공통 자원·임시 표현/권리 경계, 기존 UI Smoke |
| D 전투 | 2 HUD fixture 및 3 전투 UI | health, 구매/방벽, geometry, HUD 실제 진입 |
| E 스킬트리 | 4 데이터·그래프·로드아웃 | 40/45, 모델·그래프·상세·장착·제스처 인수 |
| F 통합 | 5 라우팅·세션·저장 | 기존 계약 하 양방향 진입·실패 롤백·모달·결과·회귀 |
| G 인수 | 6 Native/Web/Gallery 및 승인 | 전체 요구 매핑·캡처·재검증·남은 승인과 제약 |

A–B의 사실과 규칙을 먼저 기록하고 C–F를 검증 가능한 단위로 구현한다. 설계 후보 렌더링은 C 이후에 증거를 보강하며, 개별 승인 대기 중에는 승인된 컴포넌트와 상태·검증을 계속 진행한다.
