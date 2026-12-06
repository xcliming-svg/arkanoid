# Phase 6 잔여 인수 작업 — 2026-12-06
기준: PHASE_6_EXECUTION_PLAN.md V01~V10, UI_DESIGN_SYSTEM.md DS-01~20, UI_PRODUCT_STANDARD.md, Loop 6 실측. 현재 550/552 assertion은 구현율이 아니다. 작업은 승인된 UI 범위에 한정하고 미확정 월드/경제/성장 영속화/에셋 권리 및 원본 변경은 제외한다. 1~27절 원문 전체는 독립 파일로 확인되지 않아 기존 실행계획에 명시된 전체 인수 항목을 기준으로 감사한다. 전체 인수는 실제 결과와 사용자 디자인 승인 별도.

## 추가 5개 실행 게이트
1. L7: 공통 반응형 typography/texture filter, 토큰·Import·모델·실제 Native, 기존 OS 포커스 자극 변경 검증.
2. L8: L7 실패 원인 수정, 공통 스타일/여백·상태·해상도 및 V03~V08 미검증 경계 조합.
3. L9: Native 실제 창 및 모달/라우팅/저장 회귀, 소형 해상도 사용자 입력·가독성.
4. L10: 최신 Web Export, 독립 PCK, 소형/정수/비정수 브라우저 렌더 및 실제 클릭.
5. L11: 전체 최종 회귀와 증거·요구사항 매트릭스. 각 실행 결과→원인 수정→재검증. 이미 통과한 조건을 완화하거나 실행 횟수만 채우지 않는다. SE 정확 명령 승인 필수.
## 기술 결정 L7
Loop 6에서 같은 font의 AA/oversampling만 변경한 실물 A/B가 실패했으므로 CanvasItem 필터 및 물리 글자 크기까지 변경한다. Godot 공식 CanvasItem/Using Fonts/Window API 확인. 전체 project nearest/1024x576/canvas_items/keep 유지. UI composition root에서만 비정수 배율 linear sampling, 정수는 nearest. World/geometry는 명시적 nearest. scale<1일 때 일반 본문 및 표준 조작 텍스트 12 logical px(853x480에서 약 10 physical), 큰 제목 및 밀집 조작 10px 역할은 유지하고 실측 후 조정한다. SlotFace 밀집 크기는 실제 폭·높이 여유가 있을 때 12, 아니면 10; compact name/full tooltip 관계 보존. UI 패널 및 버튼 프레임은 비정수에서 글꼴과 동일 CanvasItem 필터를 적용하는 의도적 예외, 정수 픽셀 표현 보존. 이전 후보를 비교용 참조로 유지, 시각 승인 전 해결 판정 금지.
OS 포커스: 기존 별도 프로세스 및 최소화 자극과 assertion 유지. 실제 native 보조 Window(embedded=false, 실제 focus 이벤트 요구)를 추가 자극으로 사용. 실제 focus_exited를 인위적으로 emit하지 않으며 실패는 실패. 자동환경에서 전환이 불가능하면 대화형 수동 검증 필요. 모의 신호와 실제 OS를 별도 기록.
## 감사 및 완료 기준
| ID | 현재 근거 (L6) | 추가 요구 |
|---|---|---|
| V01 | 원본 활성 데이터 40/45+5, 원본 비교 및 공통 가이드 | DS 분류/asset 승인 및 관계 기반 채택 기록, 디자인 승인 |
| V02 | 생성/Import/Export/PCK/Web PASS | 새 토큰/공통 스타일과 filter 소비 및 drift 검사 |
| V03 | HP 5점 pixel, pointer pass, 모델 clamp | 손상/회복/max/비정상값 UI 표시 및 안내 |
| V04 | 키1~6/echo/마우스/poor/빈/ended 모델 | 실제 sparse, disabled/max/poor 입력 조합과 stale/경합 |
| V05 | wall zero/max/ended/B/모의 focus, 긴 HUD | 실제 부족, ESC/전환/실제 focus, 보상·승패 독립 |
| V06 | 데이터/해금/환급/capacity/배타 모델 | DAG 정확성, 전체 상태 UI 및 비용/신규/잠금 검사 |
| V07 | swap/move/remove/stale/cancel/모의 focus | drop same/locked/outside/replace, 실제 focus |
| V08 | fit/reset/bounds/pivot/상세/복귀 | 실제 pan/scroll/hidden selection/keyboard/시각 상태 |
| V09 | Foundation91/91 및 Web41/41, 기존 Native28/30 | 실제 OS 이벤트 및 통합/회귀, 기존 기준 유지 |
| V10 | 853x480 시각 FAIL, 나머지 주요 자동화 PASS | 대응 후보 동일 화면 비교, 해상도별 실제 폰트/경계/입력 |
기존 에셋의 권리 미확정은 manifest에 보류, 실제 UI 프리뷰 artwork는 무단 반입하지 않는다. Git stage/commit/push/배포 범위 밖.

## L7 사전 구현 및 구조 감사 결과
- 실제 8개 변경 GDScript 재조회: 생성 토큰 74개, 새 SMALL_BODY=12, 미정의 토큰/중복 함수 선언/후행 공백 0건, 생성 GD/Theme 독립 pure JS 생성과 파일 2/2 일치. 엔진 parser/Node 실행은 아님.
- DS-02~10/DS-11~14의 주요 역할별 소비자 조사: battle_screen, skill_tree_screen, screen, overlay, ui_layout, phase6_ui, health, skill_button. UI offset/separation/min size의 원시 수치는 제거한 detail extra의 12px 외에는 공통 토큰 또는 산술 관계로 확인. GRAPH_SIZE/MAP_ORIGIN 및 성벽 geometry는 시각 지도/월드 공급자 좌표계, 프레임의 12x12 및 coin/상태 아이콘 픽셀은 내부 제작 recipe로 분류하며 동일 역할의 공통 여백으로 잘못 취급하지 않는다. 전수 시각 검사 완료로 대체하지 않는다.
- 색상 토큰의 sRGB 상대 휘도 계산(배경 world/surface/band): primary 최소 9.06:1, muted 5.31:1, coin 9.20:1. 잠긴 연결선 edge_locked 최소 1.42:1로 배경 대비 의도적 약화; 잠김 텍스트/물음표/조건과 함께 표시되어 색만으로 구분하지 않음. 실제 합성/글자/모달 검증은 별도.
- 공통 FontScale에 UI surface filter(정수 nearest/비정수 linear), small body 12 및 command role, 정수 복원 추가. SlotFace 공통 밀도 제한 및 Theme 변경 시 재배치, graph caption 폭/높이 대응, HP 및 detail_extra 동일 본문 규격, battle world/backdrop nearest 유지. 기존 global project 설정/논리 해상도/데이터 계약 유지. 실물 비교 전 가독성 해결로 판정하지 않는다.
- Native runner: 6개 button 역할×5개 상태의 실제 Theme frame/inset, focus 공유, 4개 panel 역할 inset, 9개 semantic text/background contrast, 소형 body/filter·정수 복귀, 6개 small slot content/inset, same-slot/locked/outside/node replace 실제 pointer drop 추가. Native L7~L11 출력 경로 예약. Legacy runner: 기존 별도 process/minimize 자극 실패 시 unembedded native Window 전환, 선택적 ARKANOID_MANUAL_FOCUS=1(실제 사용자 Alt+Tab/다른 창 클릭 20초)만 추가. 기존 actual OS focus assertion 그대로; 신호 emit/강제 action release로 통과시키지 않는다.
- 현재 L7 실행 NOT_RUN, 추가 5개 게이트 0/5. 정확한 SE 실행 승인 필요. 원본/게임 규칙/v1/Router/전역 project 설정/스테이징/커밋/푸시/배포 변경 없음.

### Loop 7 — 2026-12-06
- 승인 명령 cwd C:/GPT-Workspace/arkanoid, Godot 4.7.2.stable.official.ed1daf0bf, ARKANOID_UI_QA_LOOP=7. git diff --check, token check, verify.ps1 Import/Smoke, model, 제품/기존 Native. 종료 0, UI_STANDARD_LOOP7_FAILED=0. model 135/135, 제품 Native 354/354, 기존 Native 30/30, 합 519/519. Foundation/Web/Export 이번 명령 미실행(이전 L6 결과 보존). build/ui_standard_l7/ PNG 38개 및 model/native/legacy_native.log, assertions.json (354/354). Native SCRIPT ERROR/WARNING/leak 검색 0건.
- 실제 OS 포커스: 이전 별도 process/minimize 자극에서 focus_exited=0, 추가 native Window에서 native_id=1 initial=true target=true root=false focus_exited=1 pause_held=false. 기존 T06 두 assertion 및 모달 유지 PASS, 검사 완화/신호 emit 없음. 현재 환경에서 실제 전환 확인. 다른 환경까지 보장하는 것은 아님.
- 공통 6 role×5 state frame/padding, focus 공유, 4 panel insets, 9 text contrast, 5 해상도 UI filter/body, small slot 6개 visibility/inset/nonoverlap/gap/width, 실제 locked/same/outside/replace 드롭 PASS. 직접 열람 tree_853x480_pixel_reference.png / tree_853x480.png / tree_2048x1152.png. 853x480에서 일반 본문 한글 glyph 뭉개짐 현저히 개선, 정수 픽셀 모드 유지. 밀집 수치·소형 조작부는 여전히 작고 linear frame 흐림 관측; 전 상태 시각 인수 및 최신 Web 검증 전 V10 전체 PASS 선언 안 함.
- L8 준비: skill_tree_screen.gd에서 전체→성장 전환 시 미발견 숨은 선택 상세 닫기 및 기본 focus 복구(코드 조사에서 발견한 결함). model runner 전 40개 DAG cycle 및 개별 독립 fixture의 선행조건 도달/new/viewed/해금/장착 가능성/최대/실지불/전액 환급 검증 추가. Native runner 실제 sparse 빈 키/원래 index, poor disabled click/key+feedback, HP 최대/손상/회복/invalid 화면, actual pointer pan/wheel pivot/hidden selection focus/긴 fixture scroll independent 검사 추가. 신규 코드/검사 실행 NOT_RUN. L7~11 추가 인수 게이트 1/5 실행 완료. 원본/게임 규칙/v1/Router/Git stage/commit/push/배포 변경 없음.

### Loop 8 — 2026-12-06
- 승인된 정확한 SE PowerShell 명령, cwd C:/GPT-Workspace/arkanoid, ARKANOID_UI_QA_LOOP=8. git diff --check 및 두 runner --check-only PASS. model 376/376, 제품 Native 375/376, 합 751/752. UI_STANDARD_LOOP8_FAILED=1, 전체 종료 1. build/ui_standard_l8/ PNG 42개, model/native.log, assertions.json. 기존 Native/Foundation/Web/Export 이번 실행 범위 아님.
- 전체 40개 독립 skill fixture 도달/new/view/paid rank/max/refund 및 DAG 순환 검증 추가 241 assertion PASS. 실제 sparse key/poor feedback, HP max/damage/recovery/invalid, pointer pan/wheel pivot, hidden selection close/focus, long scroll 생성 PASS. 단일 실패 V08 actual detail scroll independent of graph zoom. 합성 assertion이라 당시 로그는 scroll 이동과 zoom 중 어느 조건이 실패했는지 분리하지 못함. tree_long_scroll.png 직접 열람, 긴 설명과 scrollbar 존재 확인. 실패 원인을 확정하지 않음.
- L9 준비 수정: 상세 Panel/ScrollContainer STOP 및 mouse_force_pass_scroll_events=false, 내부 컨테이너 PASS, 다른 스킬 선택 시 scroll 초기화. 공통 VScrollBar track/grabber/hover/pressed/focus pixel frame 스타일 적용. 테스트 wheel의 실제 motion 위치/명시 factor=1/release를 포함하고 scroll 위치 변화와 graph zoom/pan 불변 assertion을 각각 독립 기록, before/after 수치 로그 및 선택 변경 scroll reset/style 검사. 기존 목적 및 통과 기준 유지. 실제 OS 전환 보조 Window를 product Native runner에도 도입해 방벽 mode 및 실제 drag 취소 검증(실제 focus 신호, 독립 window id/target focus/root loss 모두 필요; 이전 모의 검사 유지). 수정 후 실행 NOT_RUN. L7~11 추가 인수 게이트 2/5 실행, V08 미통과, L9 검증 대기. 기존 모델/저장/Router/전역 설정/원본 및 Git stage/commit/push/배포 변경 없음.

### Loop 9 — 2026-12-06
- 사용자 명시 승인, cwd C:/GPT-Workspace/arkanoid, ARKANOID_UI_QA_LOOP=9. git diff --check, node token check, verify.ps1 Import/Smoke, model/Foundation/product Native/legacy Native 실제 실행. 종료 0, ARKANOID_VERIFY_OK, UI_STANDARD_LOOP9_FAILED=0. model 376/376, Foundation 91/91, product Native 383/383, legacy Native 30/30, 합 880/880. build/ui_standard_l9/ PNG 42개 및 logs/assertions.json. 최신 Web/Export는 이번 명령 범위 아님.
- L8 V08 단일 실패 재검증 PASS: PHASE6_DETAIL_SCROLL before=0 after=104 zoom_before=0.607143 zoom_after=0.607143 pan_before=(38.42856,-2.928574) pan_after=(38.42856,-2.928574). 공통 scrollbar style, 새 선택 scroll reset PASS. 실제 OS 독립 창 방벽/drag 모두 initial=true target=true root=false signals=1, 실제 방벽 모드 해제/drag atomic 취소 PASS. Legacy 독립 창 focus_exited=1 pause_held=false, 30/30 재확인. 검사 조건 완화 없음. Native 직접 열람 long scroll 및 853x480 A/B 3개: 공통 scrollbar 적용, 소형 본문 개선 유지, 밀집 수치/조작부 크기는 시각 최종 검토 필요.
- L10 준비: 제품 코드 변경 없음. Native runner에서 현재 실제 product Main의 853x480 battle buy/coin/tree, tree attack/detail/done logical geometry 측정과 small profile·실제 전환·상세·정수 복귀·checkpoint 보존 검사 추가. Web QA 최신 Native small geometry 필수, 실제 canvas bounds/keep 비율 매핑, 853x480 실제 구매·최대 구매 차단·Battle→Tree·node detail·Tree→Battle·v1 보존 검사 추가. JS V8 compile-only PASS, 새 테스트 실제 실행 NOT_RUN. L7~11 추가 게이트 3/5 실행. 다음 L10 최신 Native→Export→격리 PCK→Chromium 검증, 이후 L11 최종 회귀/인수. 원본/게임 규칙/v1/Router/Git stage/commit/push/배포 변경 없음.

### Loop 10 — 2026-12-06
- 사용자 승인 정확 명령, cwd C:/GPT-Workspace/arkanoid, ARKANOID_UI_QA_LOOP=10 및 ARKANOID_UI_GEOMETRY=build/ui_standard_l10/assertions.json. git diff --check, token check, node --check web_qa, Native, verify.ps1 -Export, isolated PCK, Chromium loopback. 전체 종료 0, UI_STANDARD_LOOP10_FAILED=0, ARKANOID_VERIFY_OK, ARKANOID_PACK_ISOLATION_OK. Native 393/393 + Web 48/48 = 441/441, browser errors=[]; 모델/Foundation/legacy Native 이번 실행 미실행(L9 376/376,91/91,30/30 PASS 유지 기록).
- build/ui_standard_l10/ Native PNG 44개, assertions.json 및 logs. build/web_qa_u4xRKR/ Web PNG 38개 및 console.json. L9 이후 제품 코드 불변. 실제 OS 방벽/drag focus signal 및 상세 scroll 0→104/zoom·pan 불변 재검증 PASS. Native 853x480 actual viewport/profile, buy rect bounds, Battle→Tree→detail→Battle, standard font restore, checkpoint unchanged PASS. 이 실행의 Native 구매 자체는 1024x576에서 실행되었고 소형 화면에서는 구매 영역과 구매된 상태 확인(소형 실제 클릭은 Web에서 수행).
- Web 7개 small assertion PASS: 853x480 PNG 크기, 실제 구매 시 coin region 변화, 최대 구매 시 불변, Battle→Tree, node detail, Tree→Battle/coin 유지, v1 동일. Native small geometry와 canvas bounds의 keep 배율 사용. 직접 열람 web_small_battle_purchase, web_small_tree_detail, web_phase6_tree_853x480, web_phase6_tree_2048x1152, web_standard_restored. Web 캡처 코인 225, 공격력 +2, 최대 버튼, detail 1/5 및 +2, 장착 1/2 관측. 소형 글꼴 개선 및 정수 복귀 확인. 작은 조작부/숫자는 여전히 작고 선형 샘플링의 프레임 흐림이 있으므로 사용자 시각 승인 별도. 미연결 world 안내/임시 artwork 그대로.
- L11 준비: Native 기존 GUI 구매 assertion을 853x480 실물 화면으로 이동하여 정확 비용/revision, 최대 버튼 disabled, 실제 최대 클릭 상태 불변 3개 추가. 기존 standard key 및 다른 실제 GUI 구매 검사 유지. 신규 검사 미실행. 제품 코드 변경 없음. L7~11 추가 게이트 4/5 실행 완료. L11 전체 최신 통합 회귀 및 근거 맵핑, 디자인 승인 및 미확정 asset/world/persistence 구분. 원본/Git stage/commit/push/배포 변경 없음.

## Loop 11 최종 통합 회귀 — 2026-12-06
사용자 명시 승인된 명령, cwd C:/GPT-Workspace/arkanoid, ARKANOID_UI_QA_LOOP=11, ARKANOID_UI_GEOMETRY=build/ui_standard_l11/assertions.json. git diff --check, node token check, node --check web_qa, model/Foundation/product Native/legacy Native, verify.ps1 -Export, TEMP 독립 PCK, Chromium Web 실제 실행. 종료 0, UI_STANDARD_LOOP11_FAILED=0, ARKANOID_PHASE6_TOKENS_OK, ARKANOID_VERIFY_OK, ARKANOID_PACK_ISOLATION_OK.
| 실행 | PASS | FAIL |
|---|---:|---:|
| phase6_model_runner | 376 | 0 |
| foundation_runner | 91 | 0 |
| phase6_native_runner | 396 | 0 |
| native_ui_runner | 30 | 0 |
| web_qa | 48 | 0 |
| 합계(현재 단일 회귀, 이전 실행 중복 합산 없음) | 941 | 0 |
실제 환경 Godot 4.7.2.stable.official.ed1daf0bf, Chrome/158.0.8127.108, WebGL2 Compatibility, Emscripten 4.0.20 single-thread. Native build/ui_standard_l11/ PNG 44개 및 assertions.json, model/foundation/native/legacy_native/export/pack/web.log. Web build/web_qa_cSHCY8/ PNG 38개 및 console.json (checks=48, failures=0, errors=[]). 최신 Native geometry passed=396 사용 확인. Web 산출물 build/web/. Native/legacy/Foundation/model/pack 로그 SCRIPT ERROR/ERROR/WARNING/leak 검색 0건. 실제 독립 창 wall/drag initial=true target=true root=false signals=1, legacy focus_exited=1 pause_held=false. 기존 child process/minimize에서는 이벤트 미관측이나 실제 독립 창 자극 및 동일 assertion으로 통과. 상세 scroll 0→104, zoom 0.607143 불변 및 pan (38.42856,-2.928574) 불변. Native 853x480 실제 구매 exact cost/revision, max disabled/atomic click PASS. Web 동일 작은 창 구매/max 차단/노드 상세/화면 전환/v1 보존 PASS.
### 최신 인수 매트릭스
PASS는 실제 검증 범위에 한정. NOT_RUN은 해당 행의 전체 세부 요구/승인이 아직 충족되지 않았다는 뜻이며 이미 실행한 통과 근거는 유지한다.
| ID | 구현 경로 / 실제 통과 근거 | 전체 인수 판정 / 잔여 |
|---|---|---|
| V01 | 원본 read-only 실측 40/45+5, source QA 15/15, 역사 A/B, UI_DECISIONS 및 UI_PRODUCT_STANDARD 관계/공통화 채택 | NOT_RUN: 전체 원본 에셋 ink/hotspot/권리 및 최종 디자인 승인 미완료. A/B 강제 사용은 최신 사용자 공통 규격 지시로 대체, 과거 증거 유지 |
| V02 | DESIGN_TOKENS.json→generate_tokens.mjs→GD/Theme, phase6_ui/SlotFace/font_scale, 실제 Main/Gallery, import/export/pack/translation | PASS: 실행된 토큰/리소스/Theme/기동/패키지 기준 |
| V03 | phase6_health/phase6_model, 0/1/50/99/100% 픽셀 0/10/511/1011/1022, max/damage/recovery/invalid 및 모델 clamp, pointer pass | PASS: 모델/렌더/입력 경계 검증 범위 |
| V04 | battle_screen/phase6_model, 0/sparse/6, key1~6, actual mouse/echo/poor/max/ended, stale/mismatch 모델, 원자 snapshot/revision | NOT_RUN: 모든 0~6 수 및 동시 key/mouse 경합의 전 조합을 별도 실행한 근거 없음; 실행된 경계 PASS |
| V05 | battle_screen, model wall, zero/max, B/local cancel/실제 focus, 긴 수치/정렬, 종료 입력 | NOT_RUN: wall poor/보상·승패 독립 전체 UI 조합 증거 불충분, 실제 world provider 연결 별도 범위 |
| V06 | skill_definitions/map, phase6_model 376/376, 40개 독립 fixture, 45+5 edge, DAG/요구 레벨/배타/발견/해금/max/refund/종속/용량 | PASS: 데이터/모델 및 대표 실제 GUI 검증, artwork 승인 별도 |
| V07 | phase6_skill_button, tree_screen, model, 실제 equip/remove/move/swap/replace/same/locked/outside/stale/cancel/focus-out 및 capacity shrink | PASS: 실행된 모델/GUI/원자 상태 검증 |
| V08 | tree_screen/graph/SlotFace, growth/all/fit/reset/pan/wheel/hidden/detail scroll 104/close focus, tooltip/상태 문자·수치 | NOT_RUN: 전체 키보드 탐색 및 모든 상태의 사용자 시각 인수 미완료, 실행된 입력 PASS |
| V09 | Main/Router/Session/v1/Overlay, Foundation91/91/legacy30/30/product Native/Web, actual OS focus, modal/continue/checkpoint/failure injection | PASS: 기존 회귀 및 실행된 통합 계약 범위; 신규 성장 영속화와 실제 world 별도 |
| V10 | Native/Web 1024x576,1280x720,1920x1080,2048x1152,853x480,1024x768. 반응형 12px/linear(작은 화면), 표준 복귀, 공통 여백/가시성/실제 입력, 콘솔0 | NOT_RUN: 모든 상태·해상도 조합의 시각 승인 미완료. L7~10 실물 개선 확인, 밀집 수치/작은 버튼 및 linear frame 흐림 관측. 실행된 해상도/조작 PASS |
### 최종 상태
요청된 추가 게이트 L7~11 5/5 실행 완료, 기존 L1~6 포함 11회 공통 UI 실행 라운드. 이전 실패 결과는 역사적 증거로 보존; 마지막 자동화 941/941 PASS. 공통 UI 코드 구현과 실행 검증 완료(검증된 범위). 전체 Phase 6 인수와 디자인 승인, 미검증 세부 조합은 별도이며 100% 프로젝트 완성 선언 금지. 원래 1~27절 독립 원문 전체는 확인되지 않아 PHASE_6_EXECUTION_PLAN.md의 V01~V10 기준으로 맵핑. 미확정 artwork 권리/원본 asset 수입, 실제 world/경제/효과, 신규 성장 저장, Git stage/commit/push/배포는 별도 범위이며 기존 모델 계약/v1/Router 유지. 이번 실행 뒤 제품 코드는 변경하지 않고 문서만 갱신.

## 최신 최종 요구사항 인수 — 2026-12-06
이전 L11 이후 V01 원본 직접 비교(480 field/41 map position 차이0), V04 전체64 mask/0~6 GUI, V05 wall poor/stock/실제 ESC·전이/보상·승패 분리, V08 실제40-node keyboard/scroll/focus, V10 여섯 해상도 최대 밀도 및 Web all/growth 추가. tools/ui/final_acceptance.ps1 실제 실행 종료0, 1991/1991(model969, Foundation91, product Native843, legacy30, Web58), 11단계 PASS, Web 오류0. 상세 UI_REMAINING_ACCEPTANCE.md, UI_VALIDATION_LOG.md, 증거 build/ui_standard_final/ 및 build/web_qa_sKR3PX/. 현재 공통 UI의 기술 인수 완료, 이전 부분/FAIL 판정은 역사적 기록. 실제 월드/효과/경제/성장 저장, 미채택 원본 artwork 권리 및 사용자 주관 디자인 승인은 별도. 원본 변경 없음. 사용자 요청에 따른 로컬 커밋 진행, push/배포 없음.
