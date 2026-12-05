# 평가 및 검증 표준 (후보)

아래 배점, 테스트 행렬, 명령과 R-규칙 ID는 0.1.1 검증 후보다. R-규칙의 정의는 [이전 검토본](UI_DESIGN_SYSTEM_LEGACY_REVIEW.md)에 있다. 신규 작업의 검증 및 완료 조건은 [현행 UI 가이드](UI_DESIGN_SYSTEM.md)에 따라 정한다.

평가 100은 정의한 가이드 준수율이며 미적 절대값이 아니다. 실행 환경과 요구 지원 범위 승인 후 적용. 정적 소스 사실과 visual/runtime 결과 구별. N/A 제외; U/NOT_RUN은 평가 미완료 분모로 별도 표시하고 0점 처리하지 않는다. 필수 오류(기능/입력/데이터/권리) FAIL이면 평균 점수와 무관하게 릴리스 차단.

## 평가 기준 — 프로젝트 제안, 승인 전 미채점
| 분야 | 배점 | 측정/감점 |
|---|---:|---|
| 시각 스타일·에셋 | 10 | R-002/F01/A01, approved IDs 및 lineage, frame/pixel 비교 |
| 색상·의미·대비 | 10 | R-C01~03, 실제 composite contrast, 상태 비색상 단서 |
| 타이포·정보 계층 | 10 | R-T01~02, glyph/actual height/locale/reading order |
| 크기·비율·hit | 8 | R-S01~02, bounding rect, hit overlap/miss |
| 간격·정렬·layout | 12 | R-L01~03, world alignment & overflow |
| 컴포넌트·재사용 | 10 | R-003/004, duplication & tokens |
| 상태·피드백 | 10 | R-I01/M01, valid combinations |
| 조작·입력·접근성 | 12 | R-I01/X01, focus/gesture/modal |
| 환경·성능·안정성 | 8 | R-E01/P01, native/web/DPI/profile |
| 기능·확장·운영 | 10 | R-001/V01, migrations/regressions/governance |
합계 100. 각 분야에 applicable checks 등록, 중요도 mandatory/recommended 및 예상 결과 미리 고정; 각 실행된 check pass=1, partial=.5(부분 조건 문서화), fail=0. 분야점수=배점×점수합/실행 applicable checks 수. 분야별 coverage=실행/전체 applicable. U 제외 점수는 '부분 점수'만, 100점 최종 표기 금지. 해당 없음은 승인 근거 기록 후 해당 분야의 분모 제외; 전체 N/A 분야 배점 재정규화는 평가 계획 승인 시만. 자동/수동 중복 evidence는 한 check로 계산.

## 필수 테스트 행렬
| ID | 내용 / fixture | 검사 방식/게이트 |
|---|---|---|
| V01 | token schema, missing/duplicate keys, cycle, invalid colors/types/ranges, role references, generated hash | CI lint; duplicate raw key 검출 포함, JSON parse만 불충분 |
| V02 | assets refs case, existence, manifest approval, source/hash/license, raw direct ref | lint + rights review; rights gate |
| V03 | theme overrides, style values & shared Scene use; functional constants allowlist | lint/static review; exception IDs |
| V04 | parse/import/startup, missing .tres/.tscn | Godot headless existing verify; no errors |
| V05 | screen route main/start/continue/result win/loss/tree/next/retry/menu/confirm, save fail | scenario runner; model invariance/rollback gate |
| V06 | disabled/focus/pressed/hover/selected, no duplicate action, modal top, escape, focus loss/held keys, UI/world collision | native event tests + manual device QA |
| V07 | combat 0..6 equipped × wall unlocked bool × sparse slots, min/large numbers, time 15:00/00:00, hp 0/1/99/100 | geometry assertions + gallery screenshots; original slot index |
| V08 | all 4 seasonal scales, tower shaft and wall body alignment, resize boundaries, hp/hit gap | geometry tests and screenshots |
| V09 | tree discovery/all/locked/excluded/available/owned/new, equipped/auto/poor/max; 40 nodes/edge req | model tests + gallery states; hidden no focus |
| V10 | loadout thresholds [0,0,6,14,24,36] around threshold; drag source/target same/different, invalid, swap/replace, cancel ESC/focus loss/screen change | model/gesture/native; no state changes on failure |
| V11 | detail requirements/blockers/poor/full/max, concealed identity, popup at each edge, locale and long text | snapshot/visual/manual; no overflow |
| V12 | build valid/invalid collision, stock 0/max, removal, guide no input leak, pause resume | real battle integration; no duplicate decrement |
| V13 | resolution 1024×576, 1280×720, 1920×1080, 2048×1152, 4:3, ultrawide, small window 800×450 candidate; UI scale 1/1.25/1.5/2 candidate | actual Godot native/web; ratio/letterbox/pixel blur/clip; support set approval |
| V14 | ko plus source detail locales en/ja/zh-Hans/zh-Hant/es, fallback missing glyph, large data; font integer rendering | actual viewport capture, measure glyph ink and baseline, no clipping |
| V15 | contrast importance on worst world background; focus, color vision simulation, text alternatives, reduced motion | manual + automated static/actual pixel; usability feedback; XAG limits |
| V16 | hover RGB ×1.25 clamp alpha, pressed not hover, resume alpha flatten, selected ring, check mask, cursor hotspot | pixel unit tests, golden actual; compare input/source images |
| V17 | deterministic screenshot baseline with state fixture/time/locale/resolution/renderer/asset hash/fonts/seed and motion off | native rendered & Web screenshots; headless not substitute |
| V18 | memory/perf UI updates, graph node growth, repeated scene/drag/zoom/reload | profiler with baseline p50/p95, memory after GC, no unjustified budget |
| V19 | existing foundation, native UI, web QA, export pack exclusion | target README commands below; regression gate |
| V20 | docs/Gallery/manifest/SSOT change sync, exceptions approvals and decision/version | review; no unapproved candidate as production |
## Actual checks vs planned
This phase only connector static reads and in-memory analysis checks; source/game run NOT_RUN. Existing target README records past passes, not rerun. No engine or browser command executed. Phase 6 planned tools:
```powershell
# in target root, after specific command approval:
godot --version
.\tools\verify.ps1
godot --headless --path . --script res://tests/foundation_runner.gd
godot --path . --script res://tests/native_ui_runner.gd
.\tools\verify.ps1 -Export
node tools/web_qa.mjs
```
Check exit + engine errors + expected markers, isolated user:// test saves. New tools/ui/validate_ui and tests/ui/gallery_runner paths are planned, not runnable yet. Existing source browser launch via approved play-demo.cmd / node serve-demo.cjs in demo; prefer isolated browser profile, no user saves, deterministic test fixtures, no source change. Need exact commands approved before SE PowerShell. Headless import writes .godot; do not run in analysis phase without explicit approval/safe isolation.

## Visual regression policy
Use actual production scene Gallery (future), screenshots keyed by state/resolution/scale/locale/renderer/version. Capture lossless PNG, known frame timestamp, seeded game data, no mouse cursor except cursor-specific cases, animation paused at defined sample time. Same controlled environment deterministic UI aim exact pixel match; tolerance only after measured repeatability and reviewer-approved documented mask (world particles/time etc); masked region cannot conceal controls. Compare actual layout bounding rects in addition to pixel diff. No automatic baseline overwrite on failure. Actual GPU/OS font/DPI difference distinct baseline, not blind tolerance. Native and browser runs separate. Manual visual QA with zoom/keyboard/mouse/approved controller/touch, record evidence. Required gates: no functional/IO/input/rights errors, all required checks PASS; any NOT_RUN blocks final release. Baseline approvals + UI decisions versioned.

## 0.1.1 로컬 분석용 실행 도구
qa_review.mjs: Node global WebSocket + 기존 Edge/Chrome 설치 필요. 별도 패키지 설치 없음. 대상 프로젝트 루트에서 아래 정확한 명령 실행 승인 후 사용.
```powershell
node .\docs\ui-design-system\qa_review.mjs
```
실행 시 .qa/review-*/review-report.json 및 실제 캡처/격리 browser profile 생성. .qa/는 Git 제외. 원본/제품 소스·설정·에셋 및 기존 저장 파일을 수정하지 않는다. loopback HTTP 경로 allowlist만 서빙하며 기존 사용자 브라우저 profile 사용 안 함. 소스 ready/main/settings/combat/ESC 및 debug-assisted wall/win/loss/tree all/locked detail, Gallery canvas/fonts/images/클릭 이동, 30개 화면/letterbox DOM rect, 모든 allowlist PNG 실제 디코딩·alpha/ink, SHA-256 및 source TRES refs를 검사하는 준비 도구다. 실제 사용자 입력과 synthetic fixture 이벤트를 구분 기록. 일부 상태·자연 플레이/드래그/OS·native Godot는 별도. Exit 1=검사 실패, 2=NOT_RUN 존재, 0=해당 runner 내 모든 검사 완료(현재 계획은 Godot native NOT_RUN 기록이므로 2 이상). report 개별 결과 및 오류를 확인한다. 이 스크립트는 실행 전 구문 검토만 완료; Windows 실행 결과는 아직 없음. 현재 Godot production QA는 승인된 별도 명령으로 실행.
