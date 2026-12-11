# 상호작용·상태·피드백 명세

> **V5 우선 적용:** 스킬 및 전투 입력/효과/장착 규칙은 [V5 원본](../SKILL_SYSTEM_V5_IMPLEMENTATION_PLAN.md)과 [상세기획](../SKILL_SYSTEM_V5_DEVELOPMENT_SPEC.md)을 적용한다. 아래 Phase 6 기록은 과거 검증·디자인 자료이며 배타 계열, 선행 랭크, 재고 가벽, 누적 랭크 슬롯 및 숫자키 강화 계약은 현행이 아니다. 신규 3개 노드의 이미지는 비워 두며 문자·아이콘 대체를 하지 않는다. 공용 테마 및 접근성 원칙은 유지한다.

아래 상태표는 0.1.1 조사에 따른 기존 동작 기록과 전환 후보다. 시각 효과, 시간, 배율 및 입력 임계값은 실제 적용 시 [현행 UI 가이드](UI_DESIGN_SYSTEM.md)에 따라 검증해 결정한다.

소스 참조 index 1840~1869, 2118~2145, 2381~2400, 2499~2576, 2603~2745, 2790~2844. 상태 모델은 독립 축으로 관리하며 열거 조합 전부를 기계적으로 렌더하지 않는다.

## 축과 우선순위
| 축 | 상태 | 제약 |
|---|---|---|
| 존재 | hidden/visible | hidden은 input/focus/draw 금지. 잠김과 구별 |
| 진행 | undiscovered/locked/excluded/available/owned | undiscovered 기본 숨김(all 예외); locked/excluded node concealed; owned 이후 구매 max/poor와 독립 |
| 구매 | blocked/poor/available/upgrade/max | model 검증으로 결정; disabled는 click 금지, reason 접근 가능 |
| 장착 | empty/locked/occupied/auto-wall | 장착 check는 owned/eligible, wall은 예외 자동; locked 슬롯 drop 불가 |
| 선택 | selected/unselected | 금색 두 링. focus 별개 |
| 입력 | idle/hover/pressed/focused | pressed는 hover 효과 대체; focus는 별도 고대비 marker |
| gesture | none/drag-source/valid-target/invalid-target/click-move/pan | drag/pan 동시 금지; valid target 하나; temporary state 모델과 분리 |
| 화면 | main/battle/tree/result/settings/pause/confirm/debug | modal top만 입력; game loop pause/재개는 router와 session 책임 |

시각 layer: hidden 우선 → base frame(progress/availability) → selected/drag-valid frame → disabled/pressed 규칙 → hover(유효할 때만) → content/badge → focus 독립. disabled는 pointer action 불가; selectable locked node는 disabled로 일괄 처리하지 않음. drag source/target suppress hover/pulse, alpha .4는 artwork/rank 미리보기만. 선택된 frame hover 1.25, 원본 RGB/alpha 규칙 적용. disabled text는 읽을 수 있어야 하며 단순 opacity .45 일괄 금지 후보. selected와 equipped 동시에 허용. check + new badge는 상호 배타. edge state는 destination progression과 req 연결로 결정; selection/hover 영향 금지.

## 전이
| 이벤트 | 전제 | 결과 / 실패 |
|---|---|---|
| pointer enter/exit | visible interactable, no drag conflict | hover true/false; action 없음 |
| down/up/click | enabled, 동일 pointer, 아직 동일 screen/target | pressed→release; 클릭 1회. 밖에서 release/취소면 발동 안 함 |
| keyboard confirm | focus valid, no echo | 동일 command; 중복 input 방지. game Space와 UI confirm 충돌 금지 |
| unlock/upgrade | tree, rank/cost/req/spec 검증 | atomic coin+rank+paid history, 성공 후 snapshot. 실패는 이유 표시/데이터 불변 |
| equip/unequip | tree, eligible/capacity | model 명령; 빈 슬롯 자동 장착; 동일/불가 이동 no-op |
| refund | tree, paid history 존재, dependency satisfied | 직전 비용 반환, rank 감소, capacity 및 장착 정리; 실패 no mutation |
| drag begin | eligible node 또는 occupied unlocked slot | origin ID + immutable payload, preview 32(node)/40(slot); model 변경 없음 |
| drag move/drop | validSlotDrop, tree 활성, capacity와 origin 유효 | 단일 valid target gold, preview .4. empty move/occupied swap/new replace; model 재검증, 한번 commit |
| drag invalid/cancel | ESC/lost focus/capture/screen exit/rerender | clear source/target/preview, origin 복구; 비용·장착 변화 없음 |
| click move | selection + valid target | valid gold hover, preview 없음; 동일 model command |
| pan/zoom | tree active, not drag; blank pointer down | 이동 임계 4px 기존 후보, pointer-anchor zoom .6~1.5, 역변환 hit. 끝/취소 시 pan clear |
| B/edit | battle, unlocked, not ended | enter/leave build; no fire while edit |
| placement | cell valid, stock >0, no collision / existing removal | atomic stock/placed, red ghost+forbidden on invalid; 0 stock에도 remove 가능 |
| ESC | modal/gesture/screen 우선순위 | 최상위 confirm/settings close→restore, tree drag/details, battle edit cancel 먼저, 이후 pause; browser fullscreen OS 동작 별도 |
| route | valid router/source, no duplicate | cancel transient, prepare candidate, durable commit, focus restore/default, resume only battle |
| setting | draft or immediate legacy semantics | Godot apply/cancel 기존 계약 유지 후보. legacy 즉시 저장과 충돌 시 D11 계열 별도 승인 |

## 입력/애니메이션
Godot _gui_input/accept_event + mouse_filter STOP/PASS/IGNORE 의미 검증; noninteractive overlays IGNORE, 필요한 modal scrim STOP; world _unhandled_input + explicit gameplay active/gesture guard, 기존 _input의 ESC는 router 권한으로만. UI hover 드래그/월드 aim에 전파 금지. 포커스 상실 시 held action clear 및 drag cancel; 포커스 복귀 시 자동 commit 금지. controller/keyboard traversal은 screen order, graph에는 키 기반 노드 탐색 후보(지원 범위 승인). click/double-click 별개 신규 의미를 임의 부여하지 않음. touch는 별도 실측. 비가시/비활성 상태에서 key shortcuts 금지.
Pulse는 기존 1.6초씩 2회 + 2초 휴지; frame only, no selected/hover/focus/pressed/drag, 설정 OFF/reduced motion respect. 다른 feedback은 애니메이션 없이도 상태 즉시 표시; 120ms 실험 후보, delay를 입력 lock과 혼동하지 않음. 중단·역전 시 최종 model 상태로 정리, screen exit tween kill. 효과음 중복/음소거/볼륨은 기존 audio settings로 통합하고 실제 음원 별도 승인. modal 중 화면 전환·fast double click·focus loss·동시 mouse/keyboard 검증을 필수 게이트로 둔다.


## Phase 6 구현 후보 계약 (2026-12-06)
Battle↔Tree는 main의 기존 Router prepare/commit 경로와 같은 GameSession의 phase6_model을 사용한다. 입력은 활성 화면/모달 및 revision 확인 후 모델 명령에 전달한다. HP, 해금·강화·환급·장착, 전투 구매, 벽 구매/설치 상태를 직접 UI에서 변경하지 않는다. 키 1–6은 원래 슬롯 인덱스, B는 방벽 설치 모드; ESC는 화면 내부 취소 후 기존 Pause 처리. Tree는 성장/전체 보기, pan·zoom·fit·reset 및 클릭/드래그 장착과 고정 도킹 상세를 제공하는 후보이다. 상세는 그래프 확대와 독립이며 close 시 보이는 이전 노드로 포커스 복귀한다. 실제 키보드/마우스/포커스 경쟁·드래그 테스트는 미실행이다.


## 2026-12-07 승인 부분의 상태 표현
실제 입력 처리·revision·모델·저장 계약은 변경하지 않는다. 일반/Resume/구매 family에서 normal, hover, pressed, disabled를 동일 생성기에서 선택; hover_pressed는 pressed 텍스처로 중복 밝기 적용 금지. disabled 전용 텍스처 사용. focus는 기존 공통 가시 outline이며 원본 구매 focus brightness-only와 다른 제품 접근성 결정임을 기록한다. CheckButton/slider 및 scroll hover/pressed는 승인된 원본 Theme 대응. 기존 클릭·드래그·ESC·modal focus 회귀는 새 Native/Web QA에서 검증; selection/drag stone 미확정 및 Willosuna cursor/hotspot은 반입하지 않는다.


## 2026-12-07 GuiAssets 부분 이전 실행 결과
신규 통합 실행 Exit 0, 13/13 단계 PASS, model 969/969 + Foundation 91/91 + Native 939/939 + legacy Native 30/30 + Web 58/58 = 2087/2087, PCK 승인 PNG 26개/라이선스 포함 및 crop 제외 PASS, Web errors=[]; before 844개 대비 Native 신규 95개 검사. 이전의 After NOT_RUN은 이력. 6해상도 Native 최대밀도·Web 초기 상태 대표 화면과 주요 조작/모달 화면 직접 확인, 853px 비정수 softness/작은 글자 및 dark skin 대비 제약, Native OS DPI 미계측/모든 상태×DPR 미검증. Stone/b·HP·Willosuna 보류, artwork 제외. 전체 이전/사용자 미학 인수 미완료. 정확한 증거 경로·geometry 차이·판정: UI_GUIASSETS_MIGRATION_PLAN.md §13. Git stage/commit/push/deploy 없음.
