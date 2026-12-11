# 제품 UI 공통화 구현 규격 — 2026-12-06

> **V5 우선 적용:** 스킬 및 전투 입력/효과/장착 규칙은 [V5 원본](../SKILL_SYSTEM_V5_IMPLEMENTATION_PLAN.md)과 [상세기획](../SKILL_SYSTEM_V5_DEVELOPMENT_SPEC.md)을 적용한다. 아래 Phase 6 기록은 과거 검증·디자인 자료이며 배타 계열, 선행 랭크, 재고 가벽, 누적 랭크 슬롯 및 숫자키 강화 계약은 현행이 아니다. 신규 3개 노드의 이미지는 비워 두며 문자·아이콘 대체를 하지 않는다. 공용 테마 및 접근성 원칙은 유지한다.
상위 기준: UI_DESIGN_SYSTEM.md DS-01~20 및 최신 사용자 지시. 원본 소스와 실측은 기능/의도 관측 자료이지 좌표·색·크기의 승인 기준이 아니다. 기존 Phase 6 원본 좌표 일치 검사는 새로운 관계 기준과 충돌하는 부분만 교정하고 이전 증거는 보존한다.

## 의도 → 설계 결정
| 계열 | 원본에서 보존할 관계 | 공통 제품 규격 후보 |
|---|---|---|
| 전투/장착/그래프/상세 미리보기 슬롯 | 정사각, 식별·상태·수치 계층, 슬롯과 구매/장착 대응 | 같은 SlotFace 구성, 4px 프레임, 48px 기본, 4px inset, 10px 글리프; 번호/이름/수치 역할, 그래프 zoom에 따라 랭크 우선 축약 및 full tooltip; 상세 48px preview |
| 구매·해제·일반·메뉴·닫기 버튼 | 기능별 명확한 조작, 관련 요소 인접, 동일 역할 반복 | 공통 Theme 및 role variant; compact 24px, standard 32px, menu 40px, icon 24px; x padding 8/12, y padding 4, 아이콘 간격 4; 구매만 자원색. hit=실제 표시 버튼 전체 |
| 정보·상세·메뉴·모달 패널 | 정보 그룹화, 선택과 인접, 경계 안전, 배경 분리 | 동일 4px 9-slice 표면; HUD 8, detail 12, modal/menu 16 padding; 섹션 8/그룹 16, 콘텐츠 기반 높이·scroll cap, 상세 288 폭 후보 |
| 수치·아이콘·텍스트 | 빠른 스캔, 동일 숫자 끝선, 선택/포커스 독립 | 공통 10px 기본/수치/보조, 20px 섹션, 30px 화면 제목, 40px 타이틀(10px bitmap 정수 배율); 공통 coin 텍스처, 12px icon cell, 우측 수치 정렬 |
| 레이아웃 | HUD 중앙/우측 bay/하단 HP, 트리 상단·중앙·하단 띠, 상세 선택 인접 | 콘텐츠 크기/공통 여백으로 계산. viewport/world provider 기준, safe16, micro2/tight4/normal8/panel12/group16. 원본 좌표 고정 금지. 트리 헤더 높이=standard+2*tight/normal padding, footer=slot+compact+gap+2*normal. |
| 기존 화면 | 제목/메뉴/설정/일시정지/확인/결과의 기능·전이 | 동일 Theme/패널/버튼/텍스트 사용; 설정 행 공통 정렬. 저장/라우터/모델 그대로 |

48px 후보 근거: 10px 텍스트 3역할 + 2px 간격 2회 + 4px 프레임 양쪽 = 42px 최소; 48px 선택으로 6px 여유, 6개+벽의 폭 392px로 기준 중앙 bay 436px 내 수용. 24px 버튼은 10px 글리프 및 양측 4px 여백 + 프레임, 충분한 분리. 288 상세 폭은 12px 양측 패딩 및 긴 한글/상태/스크롤 확보. 기존 A/B는 과거 실험이며 제품 강제 선택 아님. 48/24는 검증 후보, 최종 디자인 승인이 아니다. 모든 미세 수치는 역할 토큰 또는 월드 기하(명시된 예외). 동일 의미의 중복 원시값 제거. 외부 artwork·world 계약·v1 성장 저장 변경 없음.

## 구현 및 인수
- 단일 생성기·토큰, 공통 Theme: Main/Overlay/Gallery 동일 경로, 화면별 Theme 복제 제거, 기존 fallback 폰트 유지.
- SlotFace: label/number/marker의 공통 레이아웃, 표시와 명령 분리, drag preview 공유. 실제 소비자 Battle/Tree/Loadout/detail.
- 화면별 조합: panel/row/buttons/spacing helpers, dynamic bands, geometry provider. 기존 앱 기능·버튼 신호와 입력 계약 유지.
- 검증: 원본 일치 절대좌표 대신 shared slot actual rect, gap, group center, safe bounds, no overlap, same styles/padding, panel compact/content/scroll, 모델 무결성. 원본 측정은 비교 기록으로 유지.
- 5회 검증·수정 루프: L1 정적/Import/Smoke/공통 규격, L2 Native 실제 화면·입력 및 회귀, L3 다해상도/경계 상태·드래그, L4 Web Export/격리 PCK/브라우저, L5 수정 후 전체 회귀 및 최종 인수. 각 단계 실제 실행 결과→원인 분석→필요 수정→재실행. 실행 없이 완료로 집계하지 않음. 정확한 SE PowerShell 명령별 사용자 승인 필수; 같은 OS 포커스 재현 실패나 미해결 비정수 글리프는 별도 기록. 각 단계에 실패가 없으면 불필요한 변경을 만들지 않는다.
- Git stage/commit/push/배포 없음. 원본 읽기 전용. 기존 사용자 변경 보존.

## 1차 구현 정적 점검
실제 원격 파일 46개(32 GDScript 포함)를 읽어 토큰 72개, alias 181개, 원시 JSON 중복 키 검증 및 중복 거부, 생성물 2개 독립 순수 함수 2회 일치, 폐기 프로필/미정의 토큰/누락 preload·씬 리소스/런타임→tests 참조/후행 공백 0건 확인. JavaScript 두 파일은 V8 compile-only 통과(실제 Node 실행 아님). 동적 UI_BUS_ 접두어는 MASTER/BGM/SFX 번역 실재 확인. 기존 원본 절대좌표 assertion은 최신 승인 요구에 따라 공통 규격·관계 검사로 교정했고 명령/저장/HP 등 기능 기준 유지. Native runner의 루프별 build/ui_standard_l1..l5/ assertions.json 및 실제 설정 컨트롤 좌표 기록; Web QA는 최신 Native 보고서 경로를 읽고 Chromium의 실제 클릭/IndexedDB 검증 유지. 실제 파싱/Import/Native/Web 실행은 아직 미실행(정확 명령 사용자 승인 필요), 5회 루프 0/5. 이전 2차 Native FAIL 증거 보존. 디자인 후보 미승인.

## Loop 1 실물 관측 후 규격 보정
48px 슬롯에서 실제 Fusion Pixel label 최소 높이 때문에 세 줄을 수용하지 못하여 이름/인덱스가 숨겨졌다. 외곽 슬롯 48/내부 inset4 유지, 내부 2줄(상단 index 좌·value 우, 하단 name 중앙, micro2 간격)으로 변경. rank-only 그래프/실제로 작은 zoom만 단일 수치 우선. 동일 SlotFace 전체 소비자에 적용. 메뉴 텍스트는 이미 정의된 semantic.type.readableMenu=20을 Theme role에 연결. 성장 초기 화면은 원본 좌표 대신 발견된 그래프 bounds에 따라 fit하여 가로 잘림 방지, 세로 여유 시 하단 root 유지. 새 Native assertion은 표시 가시성·실제 inset·텍스트 간 비겹침·공통 row gap 및 메뉴 폰트, 확인/결과 실제 화면. Loop 1 자동화 PASS, 시각 결함 수정 후 실제 재검증은 Loop 2 대기. 비정수 배율 글리프, OS focus, artwork/world 별도 미해결.

## Loop 2 실물 검토 후 규격 보정
170/170 제품 Native PASS, 기존 Native 28/30 FAIL(OS focus). 실제 슬롯 2줄과 메뉴 20px 확인. 긴 슬롯 이름의 기계적 잘림 대신 동일 compact_name과 40개 SHORT 번역으로 의미 보존, 전체 상세 및 tooltip 유지. 초기 graph bounds는 최종 viewport resize 후 자동 fit; 사용자의 수동 pan/zoom과 분리한다. Loop 3에서 실제 graph root/노드/캡션 bounds, 이름 폭, 해상도별 안전 경계, 실제 pointer drag/cancel/click move 및 wall 입력 검증. 853x480 글리프 손실 및 OS 포커스는 미해결이며 프로젝트 stretch/nearest 계약은 일방 변경하지 않는다. 실행 후 시각 인수 별도.

## Loop 3 실측
Native 215/215, model 125/125 PASS, 실제 graph 경계/compact 이름 폭/drag swap·cancel·remove·click move/wall·B/해상도 경계 검증. 대표 화면 직접 확인, graph root 및 슬롯 명칭 개선. 비정수 853x480 가독성은 여전히 FAIL; 기존 렌더링 계약 변경 없음. 제품 코드 유지하고 최신 Native 보고서 명시 사용 및 해상도별 브라우저 PNG 크기·전환 검사 추가. 다음 Loop 4 Export/격리/Web 실행 대기.

## Loop 4 Web 실측 및 캡션 보정
Export/독립 PCK/Web 34/34 PASS, console 오류 0, Web PNG 25개. 2배 정수/4:3 레터박스 확인. 연결선이 이름 캡션을 지나가는 현상을 실제 Web 확대 캡처에서 발견하여 공통 Phase6GraphCaption 표면으로 글자와 연결선을 분리하고 필요시 SHORT 명칭 사용. 853x480 글리프 손상은 계속 인수 차단. Loop 5에서 수정 후 Native 및 최신 Export/Web의 실제 해금·장착·구매(화면 영역 비교 및 v1 불변), Foundation/기존 Native 회귀를 모두 재검증. 현재 수정 후 실행 대기, 전체 인수 미완료.

## Loop 5 최종 실행 결과 — 2026-12-06
사용자 요청에 따른 원본 의도 기반 공통 제품 규격 적용 및 검증·수정 5회 실행 완료. 최종 모델 125/125, Foundation 91/91, 제품 Native 218/218, 기존 Native 28/30, Web 41/41; 총 503/505, Export/PCK PASS, 콘솔 오류 0. 공통 캡션 수정 후 재검증 PASS. 최신 증거 build/ui_standard_l5/ (35 PNG 및 assertions.json/로그), build/web_qa_iR1MPX/ (32 PNG 및 console.json). 상세 판정 UI_VALIDATION_LOG.md. 실제 OS focus 이벤트 미관측(2 FAIL), 853x480 비정수 배율 glyph 손상, 전체 V01–V10 세부 인수 및 디자인 승인 미완료. 기존 world/효과/경제, 성장 영속화, 개별 artwork 권리는 별도 계약. 현 구현은 실제 제품 UI 검증 후보이며 최종 승인 아님. 원본 및 Git stage/commit/push/배포 변경 없음. 이전 0/5 및 NOT_RUN 전 실행 기록은 역사적 기록이며 현재 상태는 5/5 실제 실행 완료.

## Loop 5 후속 개선 후보
비정수 글리프 결함에 대해 동일 UI 폰트의 배율별 래스터화(NONE/1 at integer, GRAY/2 at fractional)를 공통 Theme 경계에서만 적용하는 후보. 논리 크기, world nearest, canvas_items/keep, 저장 계약 불변. 실물 동일 화면 A/B 및 레이아웃 재검증 전 승인/해결 판정 금지. Window.focus_exited 연결로 기존 app focus 처리 보강, 실제 OS 검증 별도. V03~V07 실제 경계/입력 검사 확장; 상세 UI_VALIDATION_LOG.md. follow-up 실행 승인 대기.

## Loop 6 후속 검증 결과
최신 모델 135/135, Foundation 91/91, 제품 Native 255/255, 기존 Native 28/30, Web 41/41(합 550/552), Export/PCK PASS, 콘솔 오류 0. HP 실제 pixel 및 클릭, 1~6 입력, 환급·용량 감소·stale drag, 모의 window focus 해제 PASS. 실제 OS 이벤트 미관측 2 FAIL 유지. 동일 853x480 A/B에서 폰트 래스터화 후보의 유의미한 시각 개선 확인 못함, V10 FAIL 유지. 전체 인수 미완료. build/ui_standard_l6/ PNG 37개 및 로그, build/web_qa_sa48k1/ PNG 32개 및 console.json. 구체 근거 UI_VALIDATION_LOG.md. 신규 월드/경제/효과, 성장 저장 및 artwork 정책은 별도 범위. 제품 코드 추가 변경 없이 결과만 기록.

## Loop 11 최신 최종 결과 — 2026-12-06
추가 5회 L7~11 및 이전 L1~6 실행 완료. 최종 통합 941/941 (model 376, Foundation 91, product Native 396, legacy Native 30, Web 48), token/import/smoke/export/isolated PCK PASS, 콘솔 오류 0, exit 0. 실제 OS 포커스, 상세 scroll, Native/Web 853x480 구매/max 차단 재검증 완료. 증거 build/ui_standard_l11/ (44 PNG, assertions.json, 로그), build/web_qa_cSHCY8/ (38 PNG, console.json), build/web/. 최신 V01~V10 판정/잔여 항목은 UI_ACCEPTANCE_CLOSURE.md와 UI_VALIDATION_LOG.md 참조. 이전 FAIL/NOT_RUN은 역사적 기록이며 최신 실행 실패 0건. 전체 디자인 승인 및 미검증 세부 조합은 미완료, 미확정 artwork/world/경제/효과/신규 성장 저장 별도. 최종 100% 자동화 통과와 전체 인수는 구분. 원본/제품 코드 추가 변경 및 Git stage/commit/push/배포 없음.

## 최신 최종 요구사항 인수 — 2026-12-06
이전 L11 이후 V01 원본 직접 비교(480 field/41 map position 차이0), V04 전체64 mask/0~6 GUI, V05 wall poor/stock/실제 ESC·전이/보상·승패 분리, V08 실제40-node keyboard/scroll/focus, V10 여섯 해상도 최대 밀도 및 Web all/growth 추가. tools/ui/final_acceptance.ps1 실제 실행 종료0, 1991/1991(model969, Foundation91, product Native843, legacy30, Web58), 11단계 PASS, Web 오류0. 상세 UI_REMAINING_ACCEPTANCE.md, UI_VALIDATION_LOG.md, 증거 build/ui_standard_final/ 및 build/web_qa_sKR3PX/. 현재 공통 UI의 기술 인수 완료, 이전 부분/FAIL 판정은 역사적 기록. 실제 월드/효과/경제/성장 저장, 미채택 원본 artwork 권리 및 사용자 주관 디자인 승인은 별도. 원본 변경 없음. 사용자 요청에 따른 로컬 커밋 진행, push/배포 없음.


## 2026-12-07 GuiAssets 이식 부분 구현
신규 수정 전 기준선: 원본 HTML 19/19, Native 844/844, Web 58/58, 에셋 --prepare/--check-source/--check PASS (17 crop, 26 output). 기존 48px 슬롯과 24/32/40px 제품 버튼, 288 detail, label/font·콘텐츠 여백·hit·기존 모델 유지. 일반 버튼/Resume/구매 및 Native scroll/slider/toggle를 공통 생성 Theme로 연결. Source 13×13, buy 40×18, 제품 48×24 buy와 separate keyboard focus는 의도된 차이. Stone/b·HP·Willosuna 보류 및 artwork 제외 유지. After의 실행·시각 검증/인수는 NOT_RUN이며 이전 인수 결과와 합산하지 않는다.


## 2026-12-07 GuiAssets 부분 이전 실행 결과
신규 통합 실행 Exit 0, 13/13 단계 PASS, model 969/969 + Foundation 91/91 + Native 939/939 + legacy Native 30/30 + Web 58/58 = 2087/2087, PCK 승인 PNG 26개/라이선스 포함 및 crop 제외 PASS, Web errors=[]; before 844개 대비 Native 신규 95개 검사. 이전의 After NOT_RUN은 이력. 6해상도 Native 최대밀도·Web 초기 상태 대표 화면과 주요 조작/모달 화면 직접 확인, 853px 비정수 softness/작은 글자 및 dark skin 대비 제약, Native OS DPI 미계측/모든 상태×DPR 미검증. Stone/b·HP·Willosuna 보류, artwork 제외. 전체 이전/사용자 미학 인수 미완료. 정확한 증거 경로·geometry 차이·판정: UI_GUIASSETS_MIGRATION_PLAN.md §13. Git stage/commit/push/deploy 없음.

## 2026-12-07 UI 렌더링 교정 구현
기존 승인 화면 규격, 48px 슬롯, 24/32/40px 버튼, 288px 상세, 4px 절차형 프레임 및 명암 색상 유지. 단색 내부의 보간 색상 번짐을 공통 컴포넌트에서 제거; 절차형 테두리 직접 렌더링 및 그래프 표시 위치 정렬. 폰트 프로파일/줌 범위/입력·모델·저장 정책 변경 없음. Native 제품1044/1044, Web 제품58/58, 원본/토큰 재생성, 격리 패키지 및 Native 프레임·내부 검사 합격(PS014/015). 비정수 글꼴 안티앨리어싱은 유지; DPR1 이외/전체 미학 인수 및 나머지 전수 상태 검사는 완료 선언 금지. 증거 및 잔여 게이트는 UI_RENDERING_QUALITY_CORRECTION_PLAN.md.

## 2026-12-07 렌더링 교정 최종 실행 결과
PS-017 최종 retry1 통합 48/48 PASS, 모델969 + Foundation91 + 제품 Native1044 + legacy30 + 실제 Web58 = 2192/2192. Native/Web 각각 procedural30, asset preservation312(균일 불투명 center168/168, center N/A144), tree input96, roles204 및 독립 Range12, HUD6 모두 지정 검사 기준 통과. 원본 전체 텍스처를 그린 뒤 균일 불투명 center만 독립 fill하여 center/outline raster tie의 배경 노출 Native444+Web16픽셀도 제거. 원본/Theme/hash 변경 없음, RGB0 기준 유지; Web 실제 SUBPIXEL_BITS=4의 경계 ownership 반영, 기존 실패 증거 보존. 최종 증거 build/ui_rendering_quality/after_retry1/, 상세 UI_RENDERING_QUALITY_CORRECTION_PLAN.md §22. 위 과거 미실행 표기는 해당 시점의 기록. 일반 입력/상태 자동 검증 및 대표 시각 비교 통과를 전체 디자인의 개별 육안 승인, screen-reader focus, DPR1 이외 환경 또는 비정수 배율에서 모든 글꼴/texture 흐림 제거로 해석하지 않는다. 기존 폰트 AA 및 853px 밀집 캡션 제한 유지. 실제 공개 배포 상태는 GitHub Actions/배포 URL에서 별도 확인.
