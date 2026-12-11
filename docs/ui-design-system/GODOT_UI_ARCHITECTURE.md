# Godot UI 구현 설계 — Phase 6 예정

> **V5 우선 적용:** 스킬 및 전투 입력/효과/장착 규칙은 [V5 원본](../SKILL_SYSTEM_V5_IMPLEMENTATION_PLAN.md)과 [상세기획](../SKILL_SYSTEM_V5_DEVELOPMENT_SPEC.md)을 적용한다. 아래 Phase 6 기록은 과거 검증·디자인 자료이며 배타 계열, 선행 랭크, 재고 가벽, 누적 랭크 슬롯 및 숫자키 강화 계약은 현행이 아니다. 신규 3개 노드의 이미지는 비워 두며 문자·아이콘 대체를 하지 않는다. 공용 테마 및 접근성 원칙은 유지한다.

아래 구조·경로·규격은 0.1.1 단계에서 작성한 구현 후보다. 실제 구현에 적용할 항목은 [현행 UI 가이드](UI_DESIGN_SYSTEM.md)에 따라 프로젝트 상태를 확인하고 결정한다.

실제 config/features 4.7, README 4.7.2 Standard/GDScript/GL Compatibility, viewport 1024×576, canvas_items/keep, default filter nearest 설정. 설치 바이너리 --version 이번 미실행. Godot 공식 4.7 Control/Theme/StyleBoxTexture/Transforms/Multiple resolutions 근거는 UI_DECISIONS E01~03. 기존 scenes/main.tscn + scripts/main.gd의 composition root, ScreenHost/OverlayHost, Router prepare→commit/abort, modal stack, user:// v1 persistence, font duplication, audio services 유지. UI 스타일 전환과 기능 변경 분리.

## 예정 파일 구조
```
docs/ui-design-system/            # 분석·SSOT·레퍼런스 (.gdignore)
assets/ui/fonts/                  # 기존 승인된 10px TTF, 향후 variant 검토
assets/ui/approved/               # 권리 승인 이후에만
assets/ui/generated/arkanoid_theme.tres
assets/ui/generated/ui_tokens.tres
scenes/ui/components/             # game_button, slot_frame, stat_row, ...
scenes/ui/gallery/ui_gallery.tscn
scripts/ui/components/            # typed state + commands/signals
scripts/ui/geometry/              # world/HUD/tree geometry adapters (필요 시)
tools/ui/                         # generation & lint tools (예정)
tests/ui/                         # gallery/scenario tests (예정)
```
경로 실존 주장 금지. 기존 ui_layout.gd helper는 migrate consumers 후 점진적 교체; 임의 삭제 금지. 기존 foundation_theme.tres 유지하다 approved theme 사용 전환(rollback 가능). Theme type variations: GameButton, PrimaryButton, PurchaseButton, IconButton, StonePanel, HudLabel, ResourceLabel 등 후보. Theme 적용은 기존 root theme 상속(필요시 project custom theme 검토); branch override는 documented exception/variant만. 같은 스타일 텍스처 공유하고 상태별 StyleBoxTexture(9-patch), texture_margin/content_margin 별도. StyleBoxFlat은 실제 평면 색/단순 focus/scrim, 원본 픽셀 프레임 대체로 무조건 사용 금지. TextureRect for icon, NinePatchRect는 noninteractive surface. FontFile TTF no AA/subpixel/oversampling 1 기존 설정 확인; regional FontFile fallback을 검증. Label 실제 glyph metrics와 theme font size 정렬; 전체 문자열별 임의 translate offset 대신 common helper.

## 생성 및 사용 계약
DESIGN_TOKENS.json 원본은 docs .gdignore에 있어 runtime 직접 로드하지 않음. 승인된 생성기는 alias DFS, types/ranges, semantic/component dependency graph, validate → deterministically serialize .tres + CSS/JS preview → source hash 비교; 에셋 recipe는 별도 manifest에 기반. 필요한 것만 Resource 생성: theme에 표현 못하는 geometry/scale/time은 typed UiTokens Resource. 외부 tooling 의존성 추가 승인. runtime에는 generated .tres와 approved textures만. generated resource 경로 수동 override 금지. 기존 main의 font override가 새 typography role를 덮지 않도록 theme inheritance와 지역폰트 선택 대조.

## Scene 및 레이아웃
- Root/CanvasLayer 또는 기존 ScreenHost에 Control 루트 anchor full rect. 월드(Node2D)와 HUD(CanvasLayer/Control) 분리, 전장 카메라에 UI 스케일 종속 금지. 컨테이너 Margin/HBox/VBox/Grid/Center로 가능한 영역, 정확한 월드 동기화는 geometry adapter에서만 절대 좌표 계산.
- WorldGeometry immutable snapshot: wall body bounds, cap, tower shaft bounds/centers, world cell, view transform. world → canvas → UI local 역변환을 실제 viewport/canvas transform으로 계산하고 letterbox 제외. HUD alignment는 R-L02 수식; HP bar는 hit ignore. 계절 변경/창 resize signal 때만 geometry 갱신, 불필요한 매 프레임 계산 금지.
- Tree graph: nodes Control/PackedScene, 연결선 Node2D/Control _draw batch, root+visible node center 좌표. transform을 한 content parent에 적용하고 pointer inverse transform으로 hit. zoom/pan clamped. 픽셀 선은 zoom에 따른 기존 방식과 screen-space 고정 2px 비교; 승인 전 선택 금지. 상세 panel은 zoom 밖 overlay, anchor node rect → viewport clamp; 내부 scroll when content exceeds.
- Modal: 기존 _push_modal/_pop_modal/clear_modals 및 focus stack 유지, lower process disabled; _gui_input, mouse_filter, _unhandled_input 순서와 router ESC owner를 검증. Drag built-in _get_drag_data/_can_drop_data/_drop_data 후보; preview size logical, cancellation NOTIFICATION_DRAG_END/OS focus/screen exit. Custom click move은 같은 typed command, double commit 금지.
- Render-only components signals intent(StringName 또는 typed payload). 모델은 rank/coin/capacity/paid costs/eligibility/round snapshot을 소유. UI에서 mutate 금지. 화면 변경 candidate 준비 → 검증/저장 → commit, 실패 abort; stale UI signal guard 유지. 데이터 저장 버전 변경 필요 시 D11 별도 승인.
- 성능: state/geometry signals로 diff 갱신, 공유 Resource, 그래프 node count/edge count와 p95 frame time/메모리 실제 측정. scene exit 시 연결/tween/gesture 정리, resource cache 재사용. pool/virtualization은 병목 확인 후에만.

## 기존 구조 연결
Screen intent 및 Screen.prepared contract 보존, 신규 battle/tree scene는 기존 Screen 타입 계약 만족 또는 router 계약 승인 변경. Result 다음/재도전/tree 이동은 현재 ALLOWED 제한으로 불가하므로 세션 완료 후 명시적인 새 round 계약 설계 필요. Target v1 schema: 4개 progress field(session_id,resume_point_id,growth,schema_version), growth int dictionary 최대128, settings buses(Master/BGM/SFX)만. 기존 HTML paid history, equip order, coin, discovery, active round 등 저장 의미 미확정. 저장 호환·임시 세션·IO failure 시나리오 승인 전 변경 금지.
Phase 6 공통 theme/asset/scene/Gallery 시범 구현 후 representative screen (result/settings 및 HUD fixture)에서 visual/function gate; 이 후 전 화면 전환. 실제 Godot UI Gallery는 생산과 같은 PackedScene/Theme, force fixture, valid state matrix, UI scale, locale, focus/drag events. 디버그 기능 출시 경로 분리 및 export 제외 여부 확인. 실제 렌더 승인 없이는 HTML Gallery를 final 기준으로 삼지 않는다.


## Phase 6 연결 후보 (2026-12-06)
GameSession.ui_model()은 세션 수명의 RefCounted phase6_model.gd를 반환한다. v1 snapshot/저장 schema는 변경하지 않고 UI 공급자 상태를 직렬화하지 않는다. 따라서 기존 v1 Continue 경로의 호환은 보존하도록 연결하였으나 실제 회귀 미검증이며 신규 성장/구매의 영속화는 추후 저장 계약 승인 대상이다. 모델의 set_health, credit_coins, set_wall_inventory, set_combat_status를 향후 실제 게임 공급자에 연결한다. 전투 geometry는 battle_screen의 별도 공급자 경계를 사용한다. 실제 전투·경제·스킬 효과·보상 및 결과 판정 변경은 하지 않는다. 스킬 정의와 graph 좌표는 assets/ui/data/skill_definitions.gd와 skill_map.gd로 분리, 실제 표시명/설명은 ko.po, artwork는 빈 연결 지점이다. Gallery와 테스트는 tests/ui/에 배치하여 운영 씬과 구성은 공유하고 저장은 분리한다.

## 제품 배치 레이어 (재작업)
Battle tscn World/LayoutGeometry/Hud/Navigation/Arsenal. Geometry 표시 provider 연결 전만 존재. HUD는 기존 model snapshot/commands 소비. SkillTree tscn Bands/Layout/Header/GraphRegion/Graph/Grid/Footer/Loadout/Tools/Actions; 상세 panel은 GraphRegion 내 Graph sibling으로 변환 독립, 노드 근접 popup. UI.apply는 토큰 기반 자체 StyleBoxTexture 변형 설치. 기존 Router/session/v1 불변. 실제 실행 및 시각 확인은 승인 대기.

## 최신 공통 제품 표준
최신 사용자 요구에 따른 UI_PRODUCT_STANDARD.md가 이 파일의 과거 제품 배치 후보/40·18 및 A/B, 원본 절대좌표 일치 기준보다 우선한다. 단일 Theme·SlotFace·공통 크기 및 여백과 실제 화면 조합 구현 후보가 작성되었으며 실행 검증 0/5, 최종 승인 미완료. 이전 관측과 테스트 결과는 삭제하지 않는다.


## 2026-12-07 생성 Theme의 승인 에셋 연결
`tools/ui/generate_guiassets.mjs` → approved PNG 및 GUIASSETS_GENERATED.json; `generate_tokens.mjs` → arkanoid_theme.tres의 ext_resource, role/stylebox, nine-slice 및 control icons. Theme root duplicate는 기존 FontScale/role color/focus와 동일 계약. `phase6_ui.gd`는 승인 role의 스타일을 재작성하지 않고 아직 보류된 slot/panel fallback만 설치한다. _control_mark 제거; coin/HP 임시 구현은 보류 상태로 유지. 패키지에 source inputs/QA/docs가 들어가지 않도록 기존 export exclude 및 isolated checker 확장. 실제 after import/Native/Web 미실행.


## 2026-12-07 GuiAssets 부분 이전 실행 결과
신규 통합 실행 Exit 0, 13/13 단계 PASS, model 969/969 + Foundation 91/91 + Native 939/939 + legacy Native 30/30 + Web 58/58 = 2087/2087, PCK 승인 PNG 26개/라이선스 포함 및 crop 제외 PASS, Web errors=[]; before 844개 대비 Native 신규 95개 검사. 이전의 After NOT_RUN은 이력. 6해상도 Native 최대밀도·Web 초기 상태 대표 화면과 주요 조작/모달 화면 직접 확인, 853px 비정수 softness/작은 글자 및 dark skin 대비 제약, Native OS DPI 미계측/모든 상태×DPR 미검증. Stone/b·HP·Willosuna 보류, artwork 제외. 전체 이전/사용자 미학 인수 미완료. 정확한 증거 경로·geometry 차이·판정: UI_GUIASSETS_MIGRATION_PLAN.md §13. Git stage/commit/push/deploy 없음.
