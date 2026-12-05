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
