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


## Phase 6 현재 검증 경로 (2026-12-06)
실행 위치 C:/GPT-Workspace/arkanoid. 정확한 SE PowerShell 명령은 실행 전 사용자 명시 승인 필요. 아래는 실행 계획이며 실제 실행 결과 아님.
- godot --version; node --version; git diff --check
- node --check tools/ui/generate_tokens.mjs; node tools/ui/generate_tokens.mjs --check; node --check tools/web_qa.mjs
- .\tools\verify.ps1 (Import/Smoke), 변경 .gd --headless --path . --check-only --script res://실경로
- godot --headless --path . --script res://tests/foundation_runner.gd
- godot --headless --path . --script res://tests/ui/phase6_model_runner.gd
- godot --path . --script res://tests/native_ui_runner.gd
- godot --path . --script res://tests/ui/phase6_native_runner.gd
- godot --path . res://tests/ui/ui_gallery.tscn (독립 Gallery 실제 조작/비교)
- .\tools\verify.ps1 -Export; docs/architecture.md의 별도 빈 프로젝트 PCK 검사 방식으로 tools/check_pack.gd 실행.
- node tools/web_qa.mjs (최신 Web export, localhost Chromium). 기존 assertion 외 신규 경로 및 캡처 검사. Web의 구매/장착/드래그 등 남은 실제 GUI 케이스는 추가 검사 필요.
엔진 실행 파일과 Node/브라우저 설치·버전은 이번에 확인하지 못했다. 계획서 지정 환경과 실제 환경을 확인한 뒤 명령을 확정한다. 실제 결과는 UI_VALIDATION_LOG.md 참조.

## Phase 6 실제 환경 및 재검증 경로 — 실행 요청 7
실제 엔진 4.7.2.stable.official.ed1daf0bf, Node v24.13.1, Chrome/158.0.8127.108. 엔진은 PATH 미등록으로 C:/GPT-Workspace/not use/godot/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe 절대 경로 사용. 검증 로그: build/phase6_retest_a6ab1893-ba32-42d8-8c13-c521d2e77d9b/, Native 캡처 build/ui_qa 및 build/phase6_ui, Web build/web_qa_xVvMGq/console.json(개별 assertion 포함). 기존 Native 자동 실행에서 자식 창 및 최소화에도 실제 OS focus_exited 미관측. 동일 SE 자동 실행만 반복하여 통과로 간주하지 않으며 실제 대화형 데스크톱에서 별도 재검증 필요. 비정수 853x480 글리프 결함 유지. 실제 범위 및 판정 UI_VALIDATION_LOG.md 참조.

## Loop 5 최종 실행 결과 — 2026-12-06
사용자 요청에 따른 원본 의도 기반 공통 제품 규격 적용 및 검증·수정 5회 실행 완료. 최종 모델 125/125, Foundation 91/91, 제품 Native 218/218, 기존 Native 28/30, Web 41/41; 총 503/505, Export/PCK PASS, 콘솔 오류 0. 공통 캡션 수정 후 재검증 PASS. 최신 증거 build/ui_standard_l5/ (35 PNG 및 assertions.json/로그), build/web_qa_iR1MPX/ (32 PNG 및 console.json). 상세 판정 UI_VALIDATION_LOG.md. 실제 OS focus 이벤트 미관측(2 FAIL), 853x480 비정수 배율 glyph 손상, 전체 V01–V10 세부 인수 및 디자인 승인 미완료. 기존 world/효과/경제, 성장 영속화, 개별 artwork 권리는 별도 계약. 현 구현은 실제 제품 UI 검증 후보이며 최종 승인 아님. 원본 및 Git stage/commit/push/배포 변경 없음. 이전 0/5 및 NOT_RUN 전 실행 기록은 역사적 기록이며 현재 상태는 5/5 실제 실행 완료.

## Loop 6 후속 검증 결과
최신 모델 135/135, Foundation 91/91, 제품 Native 255/255, 기존 Native 28/30, Web 41/41(합 550/552), Export/PCK PASS, 콘솔 오류 0. HP 실제 pixel 및 클릭, 1~6 입력, 환급·용량 감소·stale drag, 모의 window focus 해제 PASS. 실제 OS 이벤트 미관측 2 FAIL 유지. 동일 853x480 A/B에서 폰트 래스터화 후보의 유의미한 시각 개선 확인 못함, V10 FAIL 유지. 전체 인수 미완료. build/ui_standard_l6/ PNG 37개 및 로그, build/web_qa_sa48k1/ PNG 32개 및 console.json. 구체 근거 UI_VALIDATION_LOG.md. 신규 월드/경제/효과, 성장 저장 및 artwork 정책은 별도 범위. 제품 코드 추가 변경 없이 결과만 기록.

## Loop 11 최신 최종 결과 — 2026-12-06
추가 5회 L7~11 및 이전 L1~6 실행 완료. 최종 통합 941/941 (model 376, Foundation 91, product Native 396, legacy Native 30, Web 48), token/import/smoke/export/isolated PCK PASS, 콘솔 오류 0, exit 0. 실제 OS 포커스, 상세 scroll, Native/Web 853x480 구매/max 차단 재검증 완료. 증거 build/ui_standard_l11/ (44 PNG, assertions.json, 로그), build/web_qa_cSHCY8/ (38 PNG, console.json), build/web/. 최신 V01~V10 판정/잔여 항목은 UI_ACCEPTANCE_CLOSURE.md와 UI_VALIDATION_LOG.md 참조. 이전 FAIL/NOT_RUN은 역사적 기록이며 최신 실행 실패 0건. 전체 디자인 승인 및 미검증 세부 조합은 미완료, 미확정 artwork/world/경제/효과/신규 성장 저장 별도. 최종 100% 자동화 통과와 전체 인수는 구분. 원본/제품 코드 추가 변경 및 Git stage/commit/push/배포 없음.

## 최신 최종 요구사항 인수 — 2026-12-06
이전 L11 이후 V01 원본 직접 비교(480 field/41 map position 차이0), V04 전체64 mask/0~6 GUI, V05 wall poor/stock/실제 ESC·전이/보상·승패 분리, V08 실제40-node keyboard/scroll/focus, V10 여섯 해상도 최대 밀도 및 Web all/growth 추가. tools/ui/final_acceptance.ps1 실제 실행 종료0, 1991/1991(model969, Foundation91, product Native843, legacy30, Web58), 11단계 PASS, Web 오류0. 상세 UI_REMAINING_ACCEPTANCE.md, UI_VALIDATION_LOG.md, 증거 build/ui_standard_final/ 및 build/web_qa_sKR3PX/. 현재 공통 UI의 기술 인수 완료, 이전 부분/FAIL 판정은 역사적 기록. 실제 월드/효과/경제/성장 저장, 미채택 원본 artwork 권리 및 사용자 주관 디자인 승인은 별도. 원본 변경 없음. 사용자 요청에 따른 로컬 커밋 진행, push/배포 없음.


## 2026-12-07 GuiAssets 검증 게이트
Before HTML audit (CRC/SHA/RGBA, 66 PNG 6해상도), Native 844/844, Web 58/58 PASS. 신규 26 output의 원본/독립 재현성 PASS. `tools/ui/final_acceptance.ps1 -Godot <approved console path> -GuiAssetsAfter`는 기존 최종 스크립트를 확장해 generated asset --check/--check-source, token --check, headless import/start, model/foundation/native/legacy, isolated after export/PCK, Web 실행을 수행한다. 이전 build/ui_guiassets_before·web_guiassets_before·ui_standard_final은 보존. After Native assertion에는 path·9-slice·state identity·focus·control icon 크기를 추가한다. PCK에서 approved PNG/notice 포함 및 tools crop 제외 검사. 실제 6해상도·상태별 직접 시각 검토는 별도. 자동화 성공만으로 디자인 인수 또는 보류 에셋 완료를 선언하지 않는다. 현재 after NOT_RUN.


## 2026-12-07 GuiAssets 부분 이전 실행 결과
신규 통합 실행 Exit 0, 13/13 단계 PASS, model 969/969 + Foundation 91/91 + Native 939/939 + legacy Native 30/30 + Web 58/58 = 2087/2087, PCK 승인 PNG 26개/라이선스 포함 및 crop 제외 PASS, Web errors=[]; before 844개 대비 Native 신규 95개 검사. 이전의 After NOT_RUN은 이력. 6해상도 Native 최대밀도·Web 초기 상태 대표 화면과 주요 조작/모달 화면 직접 확인, 853px 비정수 softness/작은 글자 및 dark skin 대비 제약, Native OS DPI 미계측/모든 상태×DPR 미검증. Stone/b·HP·Willosuna 보류, artwork 제외. 전체 이전/사용자 미학 인수 미완료. 정확한 증거 경로·geometry 차이·판정: UI_GUIASSETS_MIGRATION_PLAN.md §13. Git stage/commit/push/deploy 없음.

## 2026-12-07 렌더링 교정 검증 및 통합 재개
PS014/015 제품 Native1044/1044, Legacy30/30, Web58/58, source check/independent source/tokens/import/startup/model/Foundation/export/PCK 모두 통과. Native HUD 6/6, procedural interior30/30, raster geometry30/30, asset center168/168(312행 중 N/A144). PS014 nominal edge 351 배경픽셀은 원본 실패 기록 그대로 보존; PS015 실제 GUI snap과 정확한 source palette 및 외곽까지 검사해 통과. 이전 2087/2087은 역사 기록. 전체 상태·alpha/edge·Web HUD 게이트는 아직 NOT_RUN. tools/ui/rendering_quality_finish.mjs가 남은 검사들을 foreground resumable batch로 수행하며 build/ui_rendering_quality/after/finish_batch/state.json에 완료/실패 기록; 동일 명령 반복 시 PASS 생략, 기존 증거 덮어쓰기 금지. 사용자 조건부 commit/push 허가는 모든 필수 검증 후 적용. 상세 UI_RENDERING_QUALITY_CORRECTION_PLAN.md.

## 2026-12-07 렌더링 교정 최종 실행 결과
PS-017 최종 retry1 통합 48/48 PASS, 모델969 + Foundation91 + 제품 Native1044 + legacy30 + 실제 Web58 = 2192/2192. Native/Web 각각 procedural30, asset preservation312(균일 불투명 center168/168, center N/A144), tree input96, roles204 및 독립 Range12, HUD6 모두 지정 검사 기준 통과. 원본 전체 텍스처를 그린 뒤 균일 불투명 center만 독립 fill하여 center/outline raster tie의 배경 노출 Native444+Web16픽셀도 제거. 원본/Theme/hash 변경 없음, RGB0 기준 유지; Web 실제 SUBPIXEL_BITS=4의 경계 ownership 반영, 기존 실패 증거 보존. 최종 증거 build/ui_rendering_quality/after_retry1/, 상세 UI_RENDERING_QUALITY_CORRECTION_PLAN.md §22. 위 과거 미실행 표기는 해당 시점의 기록. 일반 입력/상태 자동 검증 및 대표 시각 비교 통과를 전체 디자인의 개별 육안 승인, screen-reader focus, DPR1 이외 환경 또는 비정수 배율에서 모든 글꼴/texture 흐림 제거로 해석하지 않는다. 기존 폰트 AA 및 853px 밀집 캡션 제한 유지. 실제 공개 배포 상태는 GitHub Actions/배포 URL에서 별도 확인.
