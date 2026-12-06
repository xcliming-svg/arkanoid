# Phase 6 잔여 작업 종료 기준 — 2026-12-06

사용자 지시: 횟수 기반 추가 루프가 아니라 남은 항목 자체를 끝내고 완료 후 커밋. 이전 L11(941/941)은 보존하며 추가 검증은 `build/ui_standard_final/` 단일 인수 실행으로 관리한다.

## V01 — 원본 의도와 현재 실제 사용 에셋
원본 `C:/GPT-Workspace/castle-arkanoid/demo/index.html` 2849행을 읽기 전용 재조회했다. 이전 실측과 현재 구현의 대응:
| 원본 활성 경로/관계 | 제품 구현 및 기술 결정 |
|---|---|
| 1885 activeHudProfile b, 1915 selectedFrameSource, 1934/1945 frame | 48px 공통 SlotFace/Phase6Slot/SlotFrame, 상태별 frame·focus; 원본 40px 및 runtime recolor를 복사하지 않고 의미 보존 |
| 2075–2084 equippedHud, 2091~ castleHudLayout | 실제 장착 수에 따른 중앙 정렬, 방벽 별도 간격, 원래 인덱스·수치, 공통 구매 버튼, 우측 status/하단 HP |
| 2318/2329–2333 중앙 및 tree theme | 단일 DESIGN_TOKENS→Theme/roles; 동일 slot/padding/frame |
| 2374 skillIconMarkup, 2379 applyCombatValues 빈 함수 | 아이콘 역할과 full/compact 이름·상태 유지. 실제 artwork와 전투 효과는 승인되지 않았으며 무단 반입/구현 금지 |
| 2531/2536~2547 graph node/detail | 발견/잠금/선택/상세·인접 배치·요구조건, graph zoom 독립 text/panel |
| 2595/2603–2612 loadout, 2622/2655 drag preview | growth/all, 6-slot capacity, 원래 인덱스, 공통 drag face |
| 2015 compactPrice | 현재 안전 범위의 전체 비용/코인 및 tooltip. 장문 수치 status row 보호 |

7개 분류: 유지(DS/Router/v1/폰트), 보완(UI 모델 명령/입력/포커스), 재산정(크기/여백/폰트), 충돌 해결(원본 좌표/과거 후보보다 최신 관계 기준), 누락 보완(상세 scroll/반응형/실제 창 전환), 실물 검증(기존 L1~11 A/B 및 신규 전체 밀도 화면), 별도 승인(artwork·world/economy·영속화). 기존 외부 자산 전수 ink/hotspot은 채택하지 않은 레거시 원본에 대한 역사 자료이며 현재 제품에 사용되지 않음. 권리 불명확한 원본 이미지/파생 bitmap/커서/스킬 그림 복사 없음. 실제 사용 글꼴은 기존 Fusion Pixel 10px regional TTF, SOURCE.txt release 2026.11.10 archive sha256 cccdaef5abca366b014895981c1856e7831e617a0cff7f2326515848fd5c0935 및 OFL.txt/SIL OFL1.1, LICENSES 존재(원본 기록의 archive 해시이며 이번에 재해시하지 않음). frame/coin/status/hp는 자체 procedural recipe, 커서는 엔진 내장. 사용자에게 기존 후보의 최종 시각 승인 또는 원본 artwork 권한을 받았다고 간주하지 않는다. 현재 채택한 자체 구현의 검증과 승인되지 않은 artwork 요구를 구분한다.

## V04 / V05 / V08 / V10 남은 실제 구현 및 검사
- V04: 64개 장착 점유 mask × 6 원래 index의 모델 구매/빈 슬롯 불변, 같은 revision 재진입 차단. Native 0~6 실제 카드·키·중앙 정렬, 마우스 hold+key 최대 경합 원자 검사.
- V05: 실제 미해금/부족 wall 입력, stock/placed 경계 pack, tooltip 차단 원인; Main 실제 B→ESC, 전이→복귀 시 해제, 기존 승패 notification 및 provider coin/kills/time 변경이 세션 결과/저장과 독립임을 확인. 신규 reward/physics 규칙은 미구현 범위.
- V08: 명시적 visible/enabled tab 순서, graph 선택 뒤 상세 닫기/scroll/action, PageUp/Down/Home/End 키, 기존 공통 focus frame, 40개 실제 노드 tab 및 화면 경계/상세 keyboard 접근/스크롤/복귀.
- V10: 기존 6 해상도와 입력 검사 유지, 최대 밀도 HUD/모든 그래프의 실제 Native 캡처 및 공통 slot/여백/안전 경계; 브라우저 5개 resize에서 실제 all/growth 클릭 및 캡처. 실제 캡처 검토 전 시각 PASS 선언하지 않는다.

현재 제품 수정 및 검사 작성 완료, 최종 실행은 NOT_RUN. `tools/ui/final_acceptance.ps1` 에 통합 실행을 정의한다. 실행 및 증거 확인 후 조건 충족 여부 판단; 기존 사용자 변경 및 원본 보존, Git stage/commit은 전체 요청 범위 완료 조건 충족 시만 수행, push/배포 없음.

### 원본 직접 데이터 대조
원본 1838행 progressionData JSON을 실제 파싱하고 skill_definitions.gd의 NODES 및 ko.po와 독립 비교. 40/40 node ID, 45 req edge 및 5 root, 각 node의 cat/req/stage/major/group/max/extra/reqLevels와 name/desc/applies/growth 번역 총 480개 필드, 차이 0건. 원본 내용 변경 없음. 비교는 읽기 전용 tool 내 JavaScript 데이터 파싱이며 Godot 실행과 별개.
원본 2498행 skillMapLayout과 현재 skill_map.gd 그래프 내부 좌표 직접 비교: 41/41 위치, 차이 0개. 이는 기술 관계를 보존하는 그래프 내부 좌표이며 화면 배치·크기 절대 일치 강제가 아니다.

## 최종 요구사항 기반 인수 결과 — 2026-12-06
승인 명령: ` .\tools\ui\final_acceptance.ps1 -Godot "C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"` (cwd C:/GPT-Workspace/arkanoid). 종료 0, UI_FINAL_ACCEPTANCE_FAILED=0. diff/tokens/web_syntax/verify/model/foundation/native/legacy_native/export/pack/web 11개 실행 단계 PASS.
| 검증 | PASS | FAIL |
|---|---:|---:|
| 모델 | 969 | 0 |
| Foundation | 91 | 0 |
| 제품 Native | 843 | 0 |
| 기존 Native | 30 | 0 |
| Web | 58 | 0 |
| 합 | 1991 | 0 |
Native build/ui_standard_final/ PNG 66개, assertions.json 및 로그. Web build/web_qa_sKR3PX/ PNG 48개, console.json checks=58,failures=0,errors=[]. 최신 export build/web/. 실제 OS wall/drag focus 신호 각 1, legacy actual second native window focus_exited=1 pause_held=false. Detail scroll 0→104, zoom/pan 불변. 이전 실패 조건 완화 없음.
### 인수 기준별 최종 기술 판정 (현재 승인된 공통 UI 구현)
| ID | 판정 | 근거 및 경계 |
|---|---|---|
| V01 | PASS (채택된 UI) | 원본 40개/480 필드/41 내부 지도 위치 직접 비교 불일치 0, 관계/역할 대응표, 현재 사용 procedural frame/icon 및 기존 OFL 폰트 계보. 미채택 원본 artwork의 권리/ink/hotspot은 별도; 사용자 시각 승인 미획득 |
| V02 | PASS | 단일 tokens/theme, 실제 import/smoke/Export/PCK |
| V03 | PASS | HP 실제 픽셀·클램프·회복·최대·잘못된 입력·pointer pass |
| V04 | PASS | 64 occupancy mask 모델 × 6 원래 index 및 revision race, 0~6개 실제 UI 카드/키/중앙 정렬, 실제 held mouse+key 최대 경합, poor/disabled/max/stale/ended |
| V05 | PASS (UI provider) | 부족/미해금/stock/placed 및 pack 경계, 실제 B/ESC/전이/focus, 보상 provider와 승패 notification의 세션 독립, status 수치; 실제 월드/효과/경제 별도 |
| V06 | PASS | 40개 노드 독립 fixture, DAG·선행·배타·발견·구매·환급·용량 |
| V07 | PASS | 실제 장착/교환/이동/제거/교체/locked/outside/stale/취소/focus |
| V08 | PASS | 실제 40개 Tab 순서 및 visible, Enter 상세/닫기 focus 복원, keyboard scroll, pointer pan/zoom/scroll, 기존 all/growth/hidden/fit |
| V09 | PASS | Foundation91/91, legacy30/30, 실제 UI 전이·모달·저장 v1 회귀·Web, 실제 OS 전환 |
| V10 | PASS (검증된 기술/시각 기준) | 6개 해상도 최대밀도 HUD/graph 실제 경계/여백/face, Native 12개 실제 화면 및 Web 5개 all + 853 detail 직접 열람. 작은 화면 수치/조작부는 작고 비정수 frame은 linear 흐림; 검토한 화면에서 필수 정보 잘림·겹침 또는 조작 불가 미발견. Native 4:3 캡처는 viewport 콘텐츠, Web 4:3은 keep letterbox 포함. 모든 가능한 상태/플랫폼 및 사용자 주관 디자인 만족도 보장 아님 |
최신 사용자 요구인 공통 UI의 잔여 기술 작업 종료 및 커밋 조건을 충족한다고 판정. V01/V10의 별도 사용자 미학 승인이나 미확정 원본 artwork 권리를 취득한 것으로 처리하지 않는다. 전체 게임 완성/실제 월드/전투 효과·경제/성장 영속화/출시 승인은 별도. 기존 원본, v1/Router 계약 유지. 제품 코드 변경 없이 이번 최종 검사 및 문서 갱신 후 요청된 로컬 Git 커밋 진행. push/배포 없음.
