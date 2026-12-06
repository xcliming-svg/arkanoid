# 결정 기록 (DRAFT)
분류: F=소스 사실, I=해석, P=제안, E=외부 원칙. 승인 상태는 모두 pending.

| ID | 분류 | 결정 및 대안 | 근거/한계·재검토 |
|---|---|---|---|
| D01 | F/P | 1024×576 유지 후보 vs 새 기준 해상도 | 양 프로젝트 동일; 실제 16:9 기준이며 계절별 가변 높이는 별도. 정수 확대/비정수/창 테스트 후 승인 |
| D02 | F/P | stone/b 40×40, 4px 테두리, 32px 내부 및 8/16 간격 유지 후보 | 실측 슬롯 40×40, 기존 규칙. 접근성/밀도 상충 시 확대 비교 |
| D03 | F/P | 기존 palette 및 1.25 hover 유지 후보 vs raw GuiAssets 색상 | 기존 의도와 렌더 함수; 실제 합성/색각 검증 필요 |
| D04 | P | custom JSON(flat aliases within groups) vs 완전 DTCG | 현 규모에서 직접 파싱; DTCG 구조·alias 원칙 참고만, 호환 규격이라고 주장하지 않음. Godot/HTML 생성 및 순환 검증 가능. 필요 시 변환 어댑터 |
| D05 | P | 8/10/12 HUD 기존 비교 + 대상 10px 배수 메뉴(20,40) | 9px CSS 8px 폰트의 비정수 문제와 작은 글자. 8/12 TTF 편입 권리 확인, 실제 언어/잉크 비교 후 확정 |
| D06 | P | focus #F0D375, menu 42, modal alpha .82 유지 후보, feedback 120ms 실험 | 대상 foundation_theme/overlay/Layout의 기존값 근사(색은 sRGB 반올림); 120은 프로젝트 제안, 애니메이션 불필요하면 제거. 시각적 승인 |
| D07 | F/P | 기존 browser confirm → 대상 공통 overlay에 통합 | 키보드 복귀/입력 차단; 취소 기본. save/new 의미 불일치 해결 후 구현 |
| D08 | P | Theme + PackedScene, 기존 Router 및 main의 트랜잭션 유지 vs 신규 전역 매니저 | 대상 기존 책임 분리; 그래프와 월드 가이드는 제한적 custom draw. API 4.7 공식 문서 확인, 실제 엔진 미실행 |
| D09 | F/P | Willosuna x1 사용 후보, 스킬 그림 교체, 비교 테마 미채택 후보 | 사용자 정책. 비교 기능은 발견되었으므로 폐기 승인 필요. 공개 repo 권리 검토 전 복사 금지 |
| D10 | P | 작은 HUD 원래 밀도 vs 가독성 확대 옵션 | 실제 글리프/물리 크기·오입력 측정 전 수치 최종화 금지. UI 배율 지원 범위 미승인 |
| D11 | P | 기존 세션 내 이어하기와 Godot 저장 재시작 이어하기 병존 여부 | source mainMenu/roundStarted, target progress_v1; 새 전투와 새 게임/저장 덮어쓰기 의미 차이. 반드시 기능 계약 승인 |
| D12 | P | Gallery는 상대 로컬 참조만; 제한 팩 복사하지 않음 | public repository. 경로/브라우저 정책으로 이미지 로드 실패 가능; 오류 표시. 최종 Godot Gallery가 진실 |
| D13 | P | 4.5:1 일반 중요 텍스트, 3:1 큰 텍스트를 프로젝트 게이트로 채택 후보 | XAG 102; 대형 기준은 화면/플랫폼 맥락에서 측정. 그래프 잠금 edge 장식 색을 텍스트 대비 기준으로 평가하지 않음 |
| D14 | P | 계절·월드 스케일과 HUD/트리 zoom 분리 | 레거시 geometry 의도; 실제 world bounds 및 대상 카메라 계약 승인 필요 |
| D15 | P | 평가 가중치와 0픽셀 deterministic 목표 | 프로젝트 제안이지 업계 표준 아님. 비결정적 영역 마스크/차이 승인 필요 |
| D16 | P | 문서 위치 docs/ui-design-system, .gdignore 포함, 루트 AGENTS 미변경 | 요청대로 별도 산출물; export 실제 확인은 Phase 6 |

## 근거 레지스트리 (조회 2026-12-06)
- E01 Godot 4.7 [Control](https://docs.godotengine.org/en/4.7/classes/class_control.html): anchors, offset, GUI input. 프로젝트 실제 바이너리 4.7.2 여부는 README 기재이며 미실행.
- E02 [Theme](https://docs.godotengine.org/en/4.7/classes/class_theme.html), [StyleBoxTexture](https://docs.godotengine.org/en/4.7/classes/class_styleboxtexture.html): 공통 style, nine-patch. 코너 여백은 에셋 실측 필요.
- E03 [Multiple resolutions](https://docs.godotengine.org/en/4.7/tutorials/rendering/multiple_resolutions.html), [Transforms](https://docs.godotengine.org/en/4.7/tutorials/2d/2d_transforms.html): 논리/뷰포트 변환, 정수 스케일. 특정 게임 최적 수치는 제시하지 않음.
- E04 [XAG 101](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/101), [102](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/102), [112](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/112), [113](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/113): 실제 글자 크기, 대비, 탐색, 포커스. 플랫폼별 수치 무비판 적용 금지; 접근성 인증 아님.
- E05 [Game Accessibility Guidelines](https://gameaccessibilityguidelines.com/full-list/): 충분한 히트 영역/간격, 입력 방식 일관, UI 확대, 드래그 대체. 프로젝트 지원 기기 확정 필요.
- E06 [DTCG 2025.10](https://www.w3.org/community/reports/design-tokens/CG-FINAL-format-20251028/): 그룹·타입·alias 교환 규격. 본 JSON은 프로젝트 자체 스키마.
- E07 [Playwright visual comparisons](https://playwright.dev/docs/test-snapshots): 기준 스크린샷, 환경 고정. 기존 Node Web QA에 우선 통합; 도구 추가 승인 별도.
- L01 demo/UI_RULES.md (2026-12-02/03), index.html, asset manifest, Willosuna license. L02 target project.godot, README, AGENTS, scripts/ui, main/router, schemas. 문서에 기재된 과거 실행 기록은 이번 실행 증거 아님.

## 0.1.1 후속 결정
| ID | 분류 | 결정/근거 | 상태 |
|---|---|---|---|
| D17 | F/P | 기존 root docs/ui-design-system.md, ui-g1-review.md, ui-asset-catalog.md의 2026-12-04 후보를 비교 자료로 추가. 48px/12px/24px/flat frame 및 고정 상세 panel vs 현행 custom 40px/8·10·12px/stone frame. 6+wall 폭 392 vs 336px, 중앙 bay 기하 및 화면 실측 필요. 과거 후보는 대상 arkanoid와 다른 프로젝트이며 제품 적용 미승인 | pending |
| D18 | F/P | 원본 atlas normal rect(1,29,13,13), pressed rect(1,57,13,13) 실제 RGBA 일치 각각 169/169. 원본 .tres의 좌우 margin 10은 원본 폭보다 합이 커 직접 복사 불가. source CSS 실제 resume slice 3/3/3/4 및 색상·알파 파생을 별도 비교. 가시 결과 승인 필요 | pending |
| D19 | F/P | 저장 selected PNG dominant 밝은 링 #E4E4D8, 런타임 selection gold #E0C58A/#AD9565. 저장된 selected PNG를 실제 선택 표현이라고 간주하지 않음. Gallery는 Canvas 재생성 성공 시 적용, 실패하면 token gold border fallback + 진단 | pending |
| D20 | F/P | 과거 locked-detail 캡처에서 node 그림은 숨겨지고 detail에는 이름/설명/조건이 표시됨. 기존 소스 renderSkillTree 2541–2552와 일치. 정보 공개 범위를 유지 후보로 보되 사용자가 은폐 정책 변경을 승인하기 전 동작 변경 금지 | pending |
| D21 | P | 이전 후보와 같은 크기 대안 및 지역 폰트 표본을 Gallery에서 비교. 실제 18개 font load는 Windows 실행 후, glyph 전수/물리 가독성은 별도. 0.1.1은 비교·검증 보완 개정이지 제품 규격 승인 아님 | pending |
| D22 | P | 일회성 qa_review.mjs는 Node stdlib + 기존 Chrome/Edge CDP, localhost allowlist, 격리 profile, .qa/ ignored. 새 라이브러리 설치/게임 원본 복사/저장 변경/production 구현 없음. 현재 V8 구문 모의 검사만; Windows 실제 실행 미승인 | pending |

### 외부 자료 재확인
2026-12-06 직접 조회 확인: Godot 4.7 Control/Theme/StyleBoxTexture/Multiple resolutions 페이지가 실제 제공됨. Theme의 상속은 Control 계층이 이어지는 경우이며 별도 branch theme 가능. StyleBoxTexture의 texture_margin/expand_margin과 content margin을 구분. Multiple resolutions는 정수 배율과 viewport 모드를 픽셀 아트 후보로 제시하나 현재 canvas_items/keep을 강제 변경하지 않는다. PC/VR XAG 102의 일반 4.5:1, 큰 텍스트 36px@1080p에서 3:1, inactive text 3:1 및 high contrast 7:1을 확인. Microsoft Learn XAG 페이지는 docs.xbox.com 이동 후 archive라는 안내가 있으므로 최신 문서 동일성은 미확인. GAG full-list는 입력 크기/간격·같은 입력 장치로 UI 접근·UI 크기 조정, Playwright visual comparisons는 렌더 환경별 차이 관리, DTCG 2025.10은 alias 규칙 참고. 외부 기준은 권장 및 프로젝트 적용 근거이며 인증으로 보지 않는다.

## Phase 6 B — 구현 후보 (2026-12-06, 디자인 승인 전)
| 분류 | 결정 | 검증 |
|---|---|---|
| 그대로 적용 | DS-01~20, v1/Router/Overlay/기존 폰트 | V02/V09 |
| 계약 보완 | 공유 세션 UI 모델, 명령 및 revision, 표시/입력 분리 | V03~V09 |
| 수치 재검토 | A 40/18, B 44/28, 간격 8/16, 안전 여백 16, 정수 10px 폰트; B를 검증용 초기 후보로 사용 | V01/V10 실제 비교 전 미승인 |
| 충돌 | 과거 JSON 후보는 승인 데이터 아님; 원본 라운드 종료 대신 Router, 앱 ESC 우선 | V02/V09 |
| 누락 | 기본 geometry 교체 지점, 상세 도킹, 상태별 포커스/취소, 격리 Gallery | V05/V08/V10 |
| 실물 | 웜그레이 전경, 냉색 표면, 선택/포커스/잠금/위험 텍스트 | 대비/한글/클릭/배율 미실행 |
| 별도 승인 | 신규 영속화·실제 경제/전투·원본 에셋 공개 재배포 | 보류; 기존 v1 불변 |

## Phase 6 실물 검토 후 미승인 결정
- 그래프 역스케일로 논리 글리프 10px 유지, 축소 시 제목 우선/레벨 tooltip, 상세 선택점 위치 보정. 1024x576 캡처에서 개선 확인. 작은 창 853x480의 전역 비정수 배율에서는 글리프 손실 잔존. 기존 canvas_items/keep 설정을 일방적으로 변경하지 않으며 최소 지원 창 크기·정수 스케일/레터박스·반응형 글꼴 대안은 사용자 디자인 결정 대상으로 보류.
- A/B 실제 Native 비교 캡처 생성; 임시 중립 프레임 및 글자 기반 표현. B 기본값은 검증 후보이며 선택 확정 아님. 권리 미확정 artwork 반입 없음. 최종 디자인 candidate_not_approved.

## 제품 UI 배치 재작업 결정
원본 활성 hud profile b의 40/18+3 및 gap8/wall gap16을 현재 제품 기본값(기존 후보 A)으로 선정, Gallery 비교 B는 유지. 근거 index.html 915–959, 1877–1885, 2090–2116. 별도 world 공급자 미연결로 자체 절차적 성벽 geometry만 표시하고 실제 원본 월드로 간주하지 않는다. Tree header47/graph bottom81/loadout y505, 노드 square frame+캡션, 상세 인접 popup으로 제품 배치 후보 수정. 에셋 권리 미확정으로 자체 9-slice/의미 아이콘, skill artwork 비움. 디자인 승인 전, 실제 캡처 비교 대기.

제품 배치 1차 원본 실측 결과(see UI_VALIDATION_LOG.md)에 따라 상세 폭 228px·내용 기반 높이, 내용/레벨/조건/액션 분리, 빈 슬롯 해제 표면 비표시, F1 Gallery chrome 전환, 원본과 동일 성장 fixture 및 full viewport 캡처를 추가. 제품 기본 40/18 유지. 2차 실물 검증 전 후보. 원본 구매 hit 24px와 제품 18px 차이 및 853x480 비정수 배율 결함은 잔여.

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
