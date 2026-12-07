# 마이그레이션 계획 — 구현 미착수

아래는 0.1.1 단계의 전환 후보와 미검증 항목이다. 표의 기능 대응은 후속 전환 검토에 활용하고, 적용 범위와 구현 착수 조건은 별도 전환 요청 시 [현행 UI 가이드](UI_DESIGN_SYSTEM.md)에 따라 확정한다.

상태 전부 PLANNED/BLOCKED. UI_INVENTORY.md와 UI_COMPONENTS.md의 ID를 참조. R-001 기능 보존. 소스와 target 모두 그대로 유지.
| 기존 ID/소스 | 목적·데이터/명령 | target 후보 및 결정 | 보존 검증 |
|---|---|---|---|
| I01 main 2785~2808 | ready/start/resume/new/tree/settings | G01/G02 C18. 타이틀/저장 메뉴 유지 여부 승인; 새 게임 vs 새 전투 분리 | loading, continue enabled, cancel, save data invariance |
| I02 settings 864~871/2829~2844 | fullscreen/scenery/motion/SFX/volume | G06 C04/C14, bus settings 추가 기존 기능 유지; 계약 D11 | applied/cancel/reload, fullscreen failure, motion/sound off |
| I03 confirm 2715/2816~2818 | 종료/새 전투/tree reset 확인 | G06 C04; 별도 confirm intents, no mutation cancel | cancel/focus/back/confirm once |
| I04 result 2578~2585 | lastBattleResult win/loss kills HP time coin | G05 C18/C05; route/round contract BLOCKED A01 | natural win/loss, snapshot, next/retry/tree/menu |
| I05 HP 1967/2119 | castleHP | G03 C09; preserve health calculation | 0/1/99/100, no click-through |
| I06 combat slots 2074~2120 | runSlots/runCapacity/bonus, buyUpgrade | G03 C07/C06; sparse original index keys | 0~6, cost max/poor, key+click once, unchanged model |
| I07 barrier 2083/2121~2130 | runBase.wallUnlock, stock, pack, editing | G03 C08; zero stock visible, resume action variant | unlock/no unlock, 0/max/poor, B/ESC, buy/remove |
| I08 status 1963/2135 | coins/kills/time | G03 C05; shaft-aligned | all seasons, long values, independent HUD scale |
| I09 aim/feedback 1750~1827 | launch/projectile/kills/rewards | world controller & C20; actual gameplay BLOCKED | aim click/Space/touch release, no modal/wall click fire |
| I10 build 1095~1209/2186~2210 | place/remove/stock/collision | world BuildController + C17; rules unchanged | valid/invalid, cancel, overlap, remove at 0, stock atomic |
| I11 tree head 876/2539 | counts/view result state | G04 C05/C19/C18 | growth/all/fit/reset, coin/count |
| I12 graph 2512~2534 | skill state/data/req/discovery | G04 C10/C11; artwork replacement, same IDs/edges | 40 data IDs, visibility/exclusion/edge, click |
| I13 tree navigation 2721~2728 | zoom/pan/fit | C11 | pointer inverse transform, no false click, bounds |
| I14 detail 2536~2577 | unlock/equip/refund/req/cost/history | C12/C15; conceal behavior confirm | available/poor/max/full/blocked, long locale, popup clamp |
| I15/I16 loadout/drag 2603~2696 | capacity thresholds, slots, placeSkill/remove | C13/C06; same sparse IDs, click move + drag | six slots, 0/0/6/14/24/36 thresholds, empty swap replace cancel |
| I17 tree footer 2586/2742 | skillNext startNextBattle | C18/C01 | combat runBase snapshot, bonus reset only |
| I18 notice/title | failure/conditions/tooltip | C16; custom tooltip keyboard access | complete data, no success spam, boundary |
| I19 direct query | ?tree=1 | dev fixture vs player shortcut pending | direct route no invalid save |
| I20 comparison modes | icon role theme | C20/approved role resolver; default Willosuna; others hold/retire only approval | no changed role meaning |
| I21 debug | test controls/test bridge | isolated test runner/Gallery only, release excludes | debug not exported/visible |
| I22 partial skill effects | applyCombatValues empty | model implementation separate approval BLOCKED | effect-by-effect test not UI mock |
| I23 missing BGM/reload | not port existing nonexistent feature | preserve target existing audio settings, scope decision | no false claim |
| I24 legacy definitions | old files/CSS | hold; no deletion | reference/runtime coverage and approval |

## 순서 및 게이트
0. Phase 1~5 잔여: 실제 source runtime coverage/screenshots, font/alpha/ink/asset rights, full dynamic refs, feature map, target native/web rerun, design/contract approval.
1. Phase 6 별도 승인: token generator/lint & approved asset pipeline, existing foundation tests baseline. new GameButton/Panel/StatRow/Modal and same-production Gallery.
2. 시범 settings/result UI (기능 변경 없음 먼저) 및 HUD fixture. 비교 화면/상태 승인. 필요 시 common component 수정 후 전체 회귀.
3. world geometry + battle HUD slots/HP/stat/build, model integration 별도 gameplay 계획. all seasons/slot counts. source balance contracts 고정.
4. tree graph/detail/loadout; skill IDs/requirements/price/refund/discovery/slot mapping, drag/click/zoom. art replacement interface only.
5. routing, session/storage/settings conflicts 승인된 계약으로 연결. persistence schema changes migration and failure rollback.
6. full native/web/keyboard/mouse and approved devices, accessibility, visual baselines; test runner and export. 승인 후 레거시 정리 별도 commit.
완료는 모든 I01~I20 범위 및 target 기존 회귀, required gates PASS; I21~24 제외/보류 근거 승인, 기능 결함/데이터 손실 0 unresolved. 미검증을 점수/완료율에 넣지 않는다.

## Phase 6 실행 착수 (2026-12-06)
현재 실행 계약: [PHASE_6_EXECUTION_PLAN.md](PHASE_6_EXECUTION_PLAN.md), A 조사→B 결정→C 공통→D HUD→E 스킬→F 통합→G 인수. 각 V01–V10의 실제 판정은 UI_VALIDATION_LOG.md에 기록한다. 이번 기준선 실행 승인 대기 중; A/B 정적 근거는 UI_INVENTORY.md/UI_DECISIONS.md에 보강. 원본 읽기 전용, Git 반영 없음. 구현 후보와 검증 완료/디자인 승인은 별개.


## Phase 6 구현 착수 기록 — 2026-12-06
실행 기준: PHASE_6_EXECUTION_PLAN.md. A/B 조사·결정은 UI_INVENTORY.md 및 UI_DECISIONS.md 참조.
| 단계 | 현재 상태 | 실제 경로 / 미완료 |
|---|---|---|
| A | 조사 부분 완료 | 대상 Git/AGENTS/코드/씬/리소스, 원본 활성 req/좌표/라이선스 정적 조사. 실제 cascade·기준선 실행 미확인 |
| B | 후보 결정 | 40/18 A, 44/28 B 및 역할 토큰. 실제 비교·디자인 승인 대기 |
| C | 구현 후보 | assets/ui/generated/, scripts/ui/components/, tools/ui/generate_tokens.mjs, tests/ui/ui_gallery.tscn. Import·Smoke 미실행 |
| D | 구현 후보 | battle_screen.gd, phase6_health.gd, phase6_model.gd. HP/구매/방벽/슬롯 공급자 연결, 실제 월드 연동 보류 |
| E | 구현 후보 | assets/ui/data/, skill_tree_screen.gd, phase6_skill_button.gd, phase6_graph_edges.gd. 실제 입력/렌더 검증 대기 |
| F | 연결 후보 | main.gd, game_session.gd, screen.gd, 기존 battle/skill_tree 씬. v1 데이터 형식 변경 없음; 실제 회귀 대기 |
| G | 러너·기록 작성 | tests/ui/phase6_model_runner.gd, phase6_native_runner.gd, tools/web_qa.mjs, tools/check_pack.gd. 실행 승인 전 NOT_RUN |
전체 인수 완료 아님. 요구사항 판정은 UI_VALIDATION_LOG.md. 디자인 상태 candidate_not_approved.

## Phase 6 실제 검증 현황 — 실행 요청 7
A 원본 정적 조사 및 B 후보 A/B 실물 비교 일부, C 공통·D HUD·E Tree·F Router/세션 후보 구현 및 G 자동화 검증 수행. 토큰/Import/Smoke/파싱, 모델 125/125, Foundation 91/91, Phase 6 Native 39/39, Gallery 기동, 독립 PCK, Web 19/19 PASS. 기존 Native 28/30 FAIL(실제 OS 포커스 전환 미관측), 비정수 배율 가독성 결함과 전체 V01–V10 세부 입력/시각 인수 미완료. 원본 활성 cascade 실물 비교, A/B 선택과 에셋 권리, 월드/경제/효과/신규 성장 영속화 계약은 별도 승인 필요. 상세 증거와 최종 인수 판정은 UI_VALIDATION_LOG.md. 전체 인수 보류, candidate_not_approved.

## 제품 배치 재작업 (사용자 재지시)
실제 Battle/Skill Tree 씬의 상하단 구조 및 원본 geometry 기반 재배치, role pixel frame, 장착·상세 패널 배치 개선. Gallery는 실제 씬 재사용. 상세 변경·검증 계획은 UI_VALIDATION_LOG.md의 제품 배치 재작업 기록. 이전 검증은 이전 리비전 근거, 현재 실행 NOT_RUN.

## 최신 공통 제품 표준
최신 사용자 요구에 따른 UI_PRODUCT_STANDARD.md가 이 파일의 과거 제품 배치 후보/40·18 및 A/B, 원본 절대좌표 일치 기준보다 우선한다. 단일 Theme·SlotFace·공통 크기 및 여백과 실제 화면 조합 구현 후보가 작성되었으며 실행 검증 0/5, 최종 승인 미완료. 이전 관측과 테스트 결과는 삭제하지 않는다.

## Loop 5 최종 실행 결과 — 2026-12-06
사용자 요청에 따른 원본 의도 기반 공통 제품 규격 적용 및 검증·수정 5회 실행 완료. 최종 모델 125/125, Foundation 91/91, 제품 Native 218/218, 기존 Native 28/30, Web 41/41; 총 503/505, Export/PCK PASS, 콘솔 오류 0. 공통 캡션 수정 후 재검증 PASS. 최신 증거 build/ui_standard_l5/ (35 PNG 및 assertions.json/로그), build/web_qa_iR1MPX/ (32 PNG 및 console.json). 상세 판정 UI_VALIDATION_LOG.md. 실제 OS focus 이벤트 미관측(2 FAIL), 853x480 비정수 배율 glyph 손상, 전체 V01–V10 세부 인수 및 디자인 승인 미완료. 기존 world/효과/경제, 성장 영속화, 개별 artwork 권리는 별도 계약. 현 구현은 실제 제품 UI 검증 후보이며 최종 승인 아님. 원본 및 Git stage/commit/push/배포 변경 없음. 이전 0/5 및 NOT_RUN 전 실행 기록은 역사적 기록이며 현재 상태는 5/5 실제 실행 완료.

## Loop 6 후속 검증 결과
최신 모델 135/135, Foundation 91/91, 제품 Native 255/255, 기존 Native 28/30, Web 41/41(합 550/552), Export/PCK PASS, 콘솔 오류 0. HP 실제 pixel 및 클릭, 1~6 입력, 환급·용량 감소·stale drag, 모의 window focus 해제 PASS. 실제 OS 이벤트 미관측 2 FAIL 유지. 동일 853x480 A/B에서 폰트 래스터화 후보의 유의미한 시각 개선 확인 못함, V10 FAIL 유지. 전체 인수 미완료. build/ui_standard_l6/ PNG 37개 및 로그, build/web_qa_sa48k1/ PNG 32개 및 console.json. 구체 근거 UI_VALIDATION_LOG.md. 신규 월드/경제/효과, 성장 저장 및 artwork 정책은 별도 범위. 제품 코드 추가 변경 없이 결과만 기록.

## Loop 11 최신 최종 결과 — 2026-12-06
추가 5회 L7~11 및 이전 L1~6 실행 완료. 최종 통합 941/941 (model 376, Foundation 91, product Native 396, legacy Native 30, Web 48), token/import/smoke/export/isolated PCK PASS, 콘솔 오류 0, exit 0. 실제 OS 포커스, 상세 scroll, Native/Web 853x480 구매/max 차단 재검증 완료. 증거 build/ui_standard_l11/ (44 PNG, assertions.json, 로그), build/web_qa_cSHCY8/ (38 PNG, console.json), build/web/. 최신 V01~V10 판정/잔여 항목은 UI_ACCEPTANCE_CLOSURE.md와 UI_VALIDATION_LOG.md 참조. 이전 FAIL/NOT_RUN은 역사적 기록이며 최신 실행 실패 0건. 전체 디자인 승인 및 미검증 세부 조합은 미완료, 미확정 artwork/world/경제/효과/신규 성장 저장 별도. 최종 100% 자동화 통과와 전체 인수는 구분. 원본/제품 코드 추가 변경 및 Git stage/commit/push/배포 없음.

## 최신 최종 요구사항 인수 — 2026-12-06
이전 L11 이후 V01 원본 직접 비교(480 field/41 map position 차이0), V04 전체64 mask/0~6 GUI, V05 wall poor/stock/실제 ESC·전이/보상·승패 분리, V08 실제40-node keyboard/scroll/focus, V10 여섯 해상도 최대 밀도 및 Web all/growth 추가. tools/ui/final_acceptance.ps1 실제 실행 종료0, 1991/1991(model969, Foundation91, product Native843, legacy30, Web58), 11단계 PASS, Web 오류0. 상세 UI_REMAINING_ACCEPTANCE.md, UI_VALIDATION_LOG.md, 증거 build/ui_standard_final/ 및 build/web_qa_sKR3PX/. 현재 공통 UI의 기술 인수 완료, 이전 부분/FAIL 판정은 역사적 기록. 실제 월드/효과/경제/성장 저장, 미채택 원본 artwork 권리 및 사용자 주관 디자인 승인은 별도. 원본 변경 없음. 사용자 요청에 따른 로컬 커밋 진행, push/배포 없음.


## 2026-12-07 별도 GuiAssets 실행 계획
최신 세부 요구/4개 표/에셋 측정/권리/검증 계획은 UI_GUIASSETS_MIGRATION_PLAN.md가 담당한다. Before HTML/Native/Web 기준선 및 생성기 검증 통과. 승인 가능 role에만 텍스처 연결; stone/b·HP·Willosuna 미확정 및 artwork 제외. 기존 0.1.x 계획과 12-06 인수는 역사적 증거. 신규 after 필수 실행과 시각 검토 전 최종 인수 금지. 원본 read-only, no stage/commit/push/deploy.


## 2026-12-07 GuiAssets 부분 이전 실행 결과
신규 통합 실행 Exit 0, 13/13 단계 PASS, model 969/969 + Foundation 91/91 + Native 939/939 + legacy Native 30/30 + Web 58/58 = 2087/2087, PCK 승인 PNG 26개/라이선스 포함 및 crop 제외 PASS, Web errors=[]; before 844개 대비 Native 신규 95개 검사. 이전의 After NOT_RUN은 이력. 6해상도 Native 최대밀도·Web 초기 상태 대표 화면과 주요 조작/모달 화면 직접 확인, 853px 비정수 softness/작은 글자 및 dark skin 대비 제약, Native OS DPI 미계측/모든 상태×DPR 미검증. Stone/b·HP·Willosuna 보류, artwork 제외. 전체 이전/사용자 미학 인수 미완료. 정확한 증거 경로·geometry 차이·판정: UI_GUIASSETS_MIGRATION_PLAN.md §13. Git stage/commit/push/deploy 없음.
