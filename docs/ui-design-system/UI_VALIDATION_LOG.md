# 반복 분석 및 검증 기록 (Phase 1–5 초안)

아래는 0.1.x 분석 당시의 검증 기록이다. 회차별 정적 검토와 실제 실행 미검증 상태를 당시 기록대로 보존한다. 가이드 중심 개정의 범위와 이후 작업 기준은 [현행 UI 가이드](UI_DESIGN_SYSTEM.md)에 있다.

이번 세션의 정적 검사와 과거 문서 기록을 구분한다. 10개 관점별 분석 패스는 서로 다른 자료/규칙을 대조한 것으로, 15절의 각 회차별 실제 실행까지 포함한 10회 full loop 완료가 아니다. 소스 실행 결과 비교는 전 회차 NOT_RUN. 승인 없는 PowerShell 명령 실행 금지. 아래 PASS는 특정 정적 검증에만 해당.

| 회차 | 이번에 실제 확인한 자료·검사 | 발견/변경한 규칙·교차 적용 | 판정 및 남은 것 |
|---|---|---|---|
| 01 범위 | 두 root list, AGENTS/UI_RULES, 2849행 HTML 전체 읽기, DOM/함수/이벤트 추출 | 로딩/confirm/notice/direct URL/debug 추가 I01~I24, target G01~G08. 초기 목록으로 제한하지 않음 | STATIC partial; 모든 runtime reachability, CSS cascade, 실제 스크린샷 NOT_RUN |
| 02 에셋 계보 | assets manifest 188, Willosuna 121, directory tree 및 외부 encoded URL 대조; PNG 5종 + atlas header 및 4종 그림 관찰 | A-D01~07, 40×40/13×13/40×18/1024×6/256×256. 최초 경로 검사는 encoded 외부 2개 missing 오판→decode+외부 폴더 확인 후 0 missing. 원본/파생 구분 | existence PASS; full alpha/ink/hash/license/atlas region 및 cache mapping NOT_RUN |
| 03 색상 | UI_RULES, index 1887~1890,2148~2154,2248~2298; 패널 #2B2F36 sRGB contrast 계산 | R-C01~03: text 9.06, body 7.06, muted 5.31, coin 9.20, dangerText 4.72, focus 9.14, frameDark 3.82, frameLight 6.79, lockedEdge 1.42. edge는 텍스트 기준과 구별 | 정적 계산 PASS; 합성/색각/실제 contrast NOT_RUN |
| 04 타이포·비율 | index 1970~1981, UI_RULES 8/9/10 및 detail, target ui_layout 10px multiple/font inventory | R-T01~02, D05 작은 글자/noninteger 후보 승인 보류; 메뉴 20 vs HUD compare; 다국어 fallback | STATIC partial; glyph/physical size/resize NOT_RUN |
| 05 정렬 | battlefieldLayout/castleHudLayout 934~964, combatSlotGeometry 2090~2102, band 2103~2117, rightStatusBounds 2135~2141 | R-L02 수식에서 n=0,b=0 빈 그룹, n=0,b=1 단독 방벽, 실제 표시 수 기준; 월드/트리 scale 분리 | source formula 검토; geometry assertions 및 actual render NOT_RUN (후속 정적 체크 예정) |
| 06 컴포넌트 | target screen.gd/layout/overlay, source 2074/2536/2603 | C06 공유 visual frame와 다른 hit behavior, C07 vs C08, C04, C12, C16. 신규 slot art_key | STATIC partial; production reuse/Gallery runtime NOT_RUN |
| 07 상태·입력 | source unlock/refund/place 1846~1869, 2621~2745, 2836~2844; target main modal/Router | 독립 progression/purchase/selection/gesture, pressed/hover/focus/drag priority, ESC/cancel, no model mutation on invalid | source contract partial; competing listeners/keyboard/mouse/focus loss NOT_RUN |
| 08 환경·접근성 | project.godot 1024×576 keep/canvas_items, 4.7 docs, XAG101/102/112/113, GAG | R-E01/R-X01, physical text/hit/scale/letterbox fixtures, reduced motion. 고유 수치를 업계 표준으로 표시하지 않음 | 문서 근거 확인; 실제 native/web/zoom/long locale NOT_RUN |
| 09 Godot/보존 | README, main.gd/router/session/schemas, export_presets, docs/reference | A01~A03/A11: result route 제한, 새 게임/전투 계약, empty applyCombatValues, schema v1 한계. Phase 6 gate; existing test commands 보존 | STATIC contract mismatch 확인; engine --version/launch/verify NOT_RUN |
| 10 일관성/회귀 | 142 token leaves alias resolve, source skill node 40 IDs/50 edges (중복 0, dangling req 0), governance/decision & migration mapping | SSOT custom schema D04, approval pending, R-V01 scoring coverage, AGENTS 통합 초안, fixture 및 visual regression policy | alias/skill referential checks PASS; runtime, Gallery, full 10 repeated loop NOT_RUN |

기록 보강: 회차 02에서 첫 manifest 업데이트 코드가 변수명 오류로 실패하여 쓰기 미실행; 재호출에서 수정하고 실제 매니페스트 저장 확인. target root 기존 git status main...origin/main [ahead 2], 미추적 없음. 과거 architecture 문서의 foundation/native/web pass는 이번 재실행 아님. 재검증 결과 및 산출물 확인은 아래 후속 섹션에 추가한다.

## 미해결 및 승인 게이트
- 실제 source run/reachable UI 상태 전수/visual baselines, 실제 Godot 실행 버전 및 native/web regression.
- GuiAssets license, 전체 asset lineage/alpha/ink/hotspot/derived final pixel, dynamic resource dependency closure 및 8/12 font license.
- Source comparison modes 유지/폐기, conceal detail behavior, source incomplete skills, target route/save/setting compatibility, support platform/locale/resolution/scale.
- 문서/토큰/HTML 후보는 모두 검토용. Phase 5 정식 승인 및 Phase 6 착수 gate NOT_MET. 이번 작업으로 production implementation을 완료했다고 주장하지 않는다.

## 2026-12-06 후속 정적 검토 — 0.1.1
SE 복구 후 21/21 파일 재조회(326.32KB). target Git 시작 main...origin/main, 미추적 docs/ui-design-system/만; 이전 ahead 2 상태가 이미 변경되어 있었음(이번 작업의 commit/push 아님). source root devel에 기존 다수 미커밋 파일 존재, 보호. 이전 source root 후보 자료와 실제 12월 4일 PNG를 비교했다.
| 회차 보완 | 실제 검증·수정 | 판정/한계 |
|---|---|---|
| 01 | 현재 index 2849행, script 1개, external link tag 0, 정적 quoted resource 후보 76(인코딩 외부 경로 2개 포함); JS parse | PASS syntax; runtime request trace 미실행 |
| 02 | 내장 Willosuna33 CRC/IHDR, 실제 x1 파일33 바이트 일치, 별도 cache16 일치, 비교테마33 CRC | PASS. 8개 PNG + 33개 내장 디코딩, alpha/ink/색 분포, atlas crop 2×169/169. 최초 24개 media 조회 batch는 tool-call 제한으로 실패 → 작은 batch 및 내장 바이트 사용으로 수정·재검증. 전체 파일/해시와 cursor hotspot 별도 |
| 03 | gold selected runtime과 저장된 selected 파일 밝은 링 차이 확인. Gallery stored selected fallback 제거, token gold border와 Canvas 파생 비교 분리 | PASS 파일 측정; Canvas 실제 렌더 NOT_RUN |
| 04 | 기존 root 48px/12px 후보 확인, 36/40/48 대안 및 8/10/12 native 1×/2×·6 locale 18 표본 추가 | 비교 HTML 생성; 실제 폰트/글리프 NOT_RUN |
| 05 | 14개 슬롯 그룹 n/wall 배치 수식과 생성 card/passive count 재검사 | 14/14 PASS (DOM stub); 실제 월드/타워 hit 미검증 |
| 06 | 과거 실제 HTML/Godot 비교 증거 23개 image tag, 12개 실제 이미지 관찰. Gallery passive combat slot, 메뉴 emblem/중앙 stack, 결과 win/loss 및 elapsed time label, 원본 HP sample 추가 | 정적 재검증 PASS; 신규 Gallery 실제 render NOT_RUN |
| 07 | click move, valid target/drop, ESC cancel, blur cancel, single command, reset 7개 모의 이벤트, 8개 상태 fixture | 7/7 + 8/8 PASS (DOM stub, 실제 OS/브라우저 drag 아님); concealed detail 공개는 기존 동작으로 관측, 승인 대상 D20 |
| 08 | 6 화면 ×7 viewport×4 UI scale 168개 문자열 생성·토큰 및 HTML id/CSS 참조 | 168/168 PASS; 실제 레이아웃/픽셀/overflow 측정 아님. scale>1 경계 fixture 문구 추가. 외부 Godot 4.7/XAG/GAG/DTCG/Playwright 재확인 |
| 09 | source root prior candidate 자료와 target root 구조 구분. 기존 후보의 test pass/PNG는 과거 다른 프로젝트 증거. 3개 P0 기존 계약 승인 보류 | 현재 Godot engine/runtime NOT_RUN |
| 10 | SSOT 157 leaf, alias 해석 실패0, 생성 JS 동일, CSS var missing0, HTML JS id missing0. qa_review.mjs 작성 및 V8 구문 검토(ESM imports 제거 후 wrapper parse) | PASS static; Windows Node/Chrome 실행 및 검증은 미승인/NOT_RUN |

후속 작업 결과: 이전 10개 관점에 추가 증거·수정 및 재검사 수행. 실제 실행을 포함하는 원요청의 full 10회 반복은 아직 완료되지 않았다. 실제 명령 승인 필요: 대상 root에서 node .\docs\ui-design-system\qa_review.mjs. 이 명령은 로컬 loopback 및 격리 browser profile/.qa 결과 생성; source/game config/asset/AGENTS 미수정. 실제 target Godot runtime 및 natural battle, actual input/resize/manual visual QA 별도. Phase 5 gate NOT_MET, Phase 6 미착수.

### 후속 작업 최종 재조회
- 23/23 파일 존재, 누락/예상 외 파일 0, 434.65KB(이 기록 추가 전). 0.1.1-draft와 생성 JS 일치, Gallery/상위 문서 개정 일치, A09 판정 수정 저장 확인. Gallery JS 및 qa_review.mjs의 V8 구문 검토 재통과.
- raw JSON duplicate-key 검사 함수 추가: 중복/중첩/배열/이스케이프/현재 토큰 입력 5/5 사례 PASS; 토큰 tier 및 alias 검증을 runner에 추가했다. 과거 제외 GuiAssets 폰트 참조와 예상 외 누락을 구분하도록 runner 수정. 실제 Windows runner는 아직 NOT_RUN.
- 작업 후 target Git status: main...origin/main, ?? docs/ui-design-system/만. Source root devel 기존 59개 변경/미추적 상태 항목이 존재하며 이번 작업은 demo 및 source root 파일에 쓰지 않았다. commit/push 없음. 사용자가 승인해야 하는 정확한 명령은 UI_VALIDATION.md 참조.
