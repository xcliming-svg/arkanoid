# 이전 수치 중심 검토본 — 참고 전용

이 문서는 0.1.1 이전 후보를 보존한 기록이다. 현재 상위 가이드는 UI_DESIGN_SYSTEM.md(0.2.0)이며 아래 값·규칙·구현 제안은 활성 표준 또는 승인값이 아니다.

---

# Arkanoid UI 디자인 시스템 — 0.1.1 검토 초안
상태: **미승인 / Phase 6 금지**. 기준일 2026-12-06. 소스: castle-arkanoid/demo/index.html (2849행), UI_RULES.md, 대상 project.godot 및 README. 기존 구현을 정답으로 간주하지 않는다. [결정 기록](UI_DECISIONS.md), [검증 기록](UI_VALIDATION_LOG.md) 참조.

## 1. 방향 및 규칙의 효력
- R-001 필수: 기능·경제·저장 의미 보존. 디자인 변경과 기능 변경 분리. UI는 의도 전달/스냅샷 표시만 담당. 기존 데이터와 대상 저장 계약 충돌 시 승인 전 보류.
- R-002 필수: 픽셀아트 성채와 웜그레이 석재 프레임, 금색 자원/선택, 어두운 배경의 기존 커스텀 표현 우선. 원본 팩 직접 사용 금지. 원본과의 비교는 [에셋 가이드](UI_ASSET_GUIDE.md) 참조.
- R-003 필수: 유일한 토큰 편집 원본은 DESIGN_TOKENS.json. primitive → semantic → component/layout 단방향 의존. 값은 초안이며 승인된 뒤 구현. Gallery JS와 Godot 리소스는 생성물. 반복 의미에 별도 RGB·크기 금지. 기능 상수(스킬 최대, 비용, 월드 셀 계산 등)는 게임 모델 소유.
- R-004 필수: 공통 컴포넌트 우선; 화면별 복제 금지. [컴포넌트](UI_COMPONENTS.md), [상호작용](UI_INTERACTION_SPEC.md), [Godot 구조](GODOT_UI_ARCHITECTURE.md).
- R-005 필수: 라이선스, 기능 무결성, 입력/접근성 안전이 시각적 유사성보다 우선. 충돌 시 결정 기록/예외 등록; 임의 변경 금지. 새 기능에 필요한 규칙은 [운영 정책](UI_GOVERNANCE.md) 순서대로.

## 2. 기준과 적용
| ID | 규칙/수치의 기준 | 근거 및 검증 | 수준 |
|---|---|---|---|
| R-C01 | semantic.color로 의미 지정. 코인 #FAD246, 선택 금색 두 링, 위험 별도 색. 팔레트는 토큰 파일 | 기존 UI_RULES, index 1887~1890, 2148~2154. 색만으로 상태 구별 금지, 아이콘/텍스트 병행 | 필수 |
| R-C02 | 중요 일반 텍스트 대비 4.5:1 목표, 큰 텍스트 3:1 예외는 실제 화면 기준 확인; 월드 위 HUD는 최악 배경 측정 | XAG 102 원칙의 프로젝트 적용; 패널 정적 대비와 실제 합성 대비 구별 | 필수 |
| R-C03 | 호버는 프레임 RGB ×1.25, 알파 유지. 선택 프레임도 동일. pressed 전용 이미지, disabled/drag target 호버 제외 | UI_RULES, index 2261~2298. 픽셀 비교 및 상태 표 | 필수 |
| R-T01 | Fusion Pixel proportional 8/10/12의 고유 그리드 우선. 레거시 HUD 8/9/10, 제목 16/32, detail 12/10/8은 비교 기준; 메뉴 가독성 후보 20px | 기존 CSS 9px on 8px font 비정수 렌더를 비교, 대상 10px×정수 정책. 작은 텍스트 최종 승인 보류 | 권장/검증 필수 |
| R-T02 | 텍스트는 의미 계층과 스케일, 숫자는 우측 정렬·고정 숫자 열·잉크 중심. 줄바꿈 허용, 중요 값 축약 시 전체 값 접근 | index glyphMetrics/alignCentralInk; XAG 101. 지역 폰트 및 실제 잉크 높이 확인 | 필수 |
| R-S01 | 논리 1024×576 기준, 월드 32px 셀. 슬롯 40=32+2×4. 코인 원본 9×9, 헤더 2배. 스킬 내부 그림은 교체 인터페이스만 | project.godot, index 920~933, 원본 PNG 실측. 비정수 스케일 흐림 비교 | 필수/승인 후보 |
| R-S02 | 시각 영역과 hit 영역 분리. 구매 40×18 및 3px 여유는 기존 비교 기준; 닫기 8px 그림/18px hit은 확대 검증 대상. 메뉴 높이 후보 42(대상 Layout) | GAG 크고 충분히 떨어진 입력 영역; 절대적 표준 아님. 인접 히트 겹침 금지 | 필수 |
| R-L01 | 간격 2/4/8/12/16, 구매 예외 3, 슬롯 8 및 방벽 16. 그룹 간격 ≥ 그룹 내부, 패널 padding 12 | UI_RULES 기존 관계, 3은 성벽 공간 제약. 컨테이너 측정 | 필수 |
| R-L02 | 성벽 몸체와 첫 벽돌 경계/탑 기둥 내측을 기준으로 HUD 배치. 두 중앙 탑의 중점에 실제 표시 슬롯 그룹 중앙 정렬 | index 934~964, 2090~2118, 2135~2141. 계절별 월드 스케일에도 동일 HUD 논리 단위 | 필수 |
| R-L03 | Tree 상하 밴드와 전투 슬롯 기준선 공유; 32px 격자, 패딩 16. 상세창 화면 안으로 보정, 확대와 HUD 독립 | index 2103~2117, 2407~2494. 팝업 오버플로, 격자 정렬 검사 | 필수 |
| R-F01 | 석재 4px 링, 패널 nine-slice. 버튼은 각 원본의 실제 코너 픽셀과 텍스처 마진 별도 측정. 장식 그림자 무분별 추가 금지 | 기존 custom/원본 비교. 13×13 버튼과 40×40 슬롯 실측; 마진 수치 전체 확정 보류 | 필수 |
| R-A01 | 상태·조작·HUD Willosuna x1 우선, GUI pack 아이콘 채택 제외, 스킬 그림 교체 예정. nearest 필터, 알파·중심/핫스팟 검사 | 라이선스/manifest. 정확한 핫스팟 미확정 | 필수 |
| R-I01 | Focus는 선택/hover와 독립. 입력 우선순위 modal > 활성 gesture > Control > world. 취소/포커스 상실 시 임시 상태 복구 | XAG 112/113 + 기존 drag 정리; 상태 매트릭스 | 필수 |
| R-M01 | drag 안내 pulse 1600ms×2 + 휴지 2000ms, 동작 중/감소 모션 제외; feedback 120ms는 실험 후보이며 기능 입력 지연 금지 | UI_RULES; 모션 옵션. 애니메이션 없이 상태 인지 가능 | 필수/후보 |
| R-E01 | 16:9 keep 기본, letterbox 입력 제외. 1×/2× 정수 배율과 720p/1080p 비정수 배율 모두 검사. UI 확대는 카메라와 분리, 화면 부족 시 재배치/스크롤 | Godot 4.7 공식 해상도 문서, target 설정. 최소 지원 해상도·배율 승인 전 확정하지 않음 | 필수 |
| R-X01 | 실제 입력 장치에 모든 필수 기능 접근, 논리적 포커스 이동, 비색상 단서, 취소 가능한 조작, 글자 확대 후보 | XAG/GAG. 게임패드/터치 범위 승인 필요; 현재 지원으로 주장 금지 | 필수 |
| R-P01 | 공유 텍스처/Theme, 상태 변경 시만 갱신, graph 선 일괄 렌더, 비가시 노드 처리 필요성 프로파일 후 선택 | 기존 hudSignature 및 대상 AGENTS. 측정 전 성능 수치 단정 금지 | 필수 |
| R-V01 | 기능·시각 회귀, 데이터 무결성, 모달/입력 게이트 통과. 100점은 명세 준수만 의미 | [검증](UI_VALIDATION.md) | 필수 |

## 3. 정렬 산정식
표시 일반 슬롯 n, 방벽 b∈{0,1}. width=40(n+b)+8max(0,n−1)+(16 if n>0 and b=1 else 0). n=b=0이면 width=0. left=midpoint−width/2; 일반 슬롯 center_i=left+20+48i, 방벽 center=left+width−20. 중심은 논리 좌표로 변환한 중앙 탑 두 개의 중심 평균. 논리 탑 중심 [32,288,736,992]는 관측값이지 독립 디자인 토큰이 아님. 오른쪽 정보 panel은 오른쪽 두 탑의 실제 shaft 안쪽과 성벽 몸체 경계 사용. 월드 seasonal scale 1/1.25/1.5/2, world cell 32, HUD 크기는 별도. HP bar는 하단 경계에 붙이되 구매 hit 영역과 분리. Tree band는 실제 slot top에서 역산하여 정수 격자 행수, caption 공간을 확보. 작은 창에서는 clipping 대신 화면별 콘텐츠 정책을 적용하되 gameplay 좌표 변경은 승인 필요.

## 4. 자료 지도
| 파일 | 책임/수명 |
|---|---|
| DESIGN_TOKENS.json | 지속; 값 SSOT |
| UI_COMPONENTS.md / UI_INTERACTION_SPEC.md | 지속; 구조·상태 계약 |
| UI_ASSET_GUIDE.md / UI_ASSET_MANIFEST.json | 지속; 사용·권리·계보 |
| GODOT_UI_ARCHITECTURE.md | 지속; 구현 구조, 예정 경로 |
| UI_VALIDATION.md / UI_GOVERNANCE.md / UI_DECISIONS.md | 지속; 게이트·변경 이력 |
| UI_INVENTORY.md / UI_SOURCE_INDEX.json / UI_AUDIT_REPORT.md / UI_MIGRATION_PLAN.md | 초기 조사 및 전환 추적; 완료 후 보관 |
| UI_GALLERY.html / tokens.generated.js | 검토 레퍼런스, 이후 Godot Gallery로 교체 |
| UI_VALIDATION_LOG.md | 검증 증적; append |
| AGENTS.md | 산출물 내 통합 초안; 루트 지침 변경 없음 |

최종 승인 전까지 모든 기준값은 비교 후보. 실제 대비·잉크·입력·에셋 알파·라이선스·전환 결과를 검증하고 사용자 결정이 필요한 항목은 UI_DECISIONS.md에 기록한다.

## 5. 0.1.1 비교·검증 보완 (미승인)
- 슬롯 40px 기준은 변경하지 않았다. 36px(기존 base profile), 40px(현재 stone/b), 48px(12월 4일 기존 별도 Godot 후보)를 동일한 4px 프레임 조건에서 비교한다. 기존 일반 슬롯 n=6 + 방벽에서 너비 36/40/48 후보 각각 308/336/392px(기존 8/16 간격 유지 조건); 중앙 탑 간 448px에서 양측 남는 공간 각각 70/56/28px이다. 이 수치는 탑 기둥 폭·hit padding·실제 월드 좌표를 제외한 계산으로, 48px 채택 근거가 아니라 비교의 출발점이다.
- 기존 Fusion 8/10/12 native 및 각 2배를 비교하고 ko/en/ja/zh-Hans/zh-Hant/es의 지역/Latin 글꼴을 명시적으로 로드하는 18개 표본을 Gallery에 추가했다. 번역·글리프 전수 검증은 별도다.
- 12월 4일의 별도 Godot 후보가 사용한 48px 슬롯, 12px 본문/24px 제목, flat frame, 고정 상세 패널은 승인되지 않은 대안이다. 이번 기준 40px 및 기존 custom 석재 프레임 우선 정책을 덮어쓰지 않는다.
- R-C02 보강: XAG 102의 archived PC/VR 기준에서 큰 텍스트 36px@1080p, 일반 중요 정보 4.5:1, inactive text 3:1, high contrast mode 7:1을 제시한다. 논리 px를 물리 글리프 높이와 동일시하지 않으며 작은 HUD/줌 레벨에 큰 텍스트 예외를 적용하지 않는다. 고대비 모드는 지원 요구 승인 후 결정.
- R-A01 보강: 원본 normal/pressed 13px 추출 위치의 RGBA 일치 확인. 저장된 selected.png의 밝은 링 #E4E4D8은 런타임 선택 #E0C58A와 다르다. 최종 기준은 선택 변환 규칙과 승인된 파생물, 원본 저장 파일명 자체가 아니다. UI_ASSET_MANIFEST samplePixelAudit 참조.
- R-I01 보강: 전투 일반 정보 슬롯은 비인터랙티브 visual-only, 구매 버튼 및 방벽만 조작 가능; Gallery도 동일한 역할을 분리한다. 잠김 노드의 내부 그림 은폐와 상세 정보 공개를 독립 계약으로 다룬다.
- Gallery 전체 화면 확대는 경계 스트레스 fixture일 뿐 실제 반응형 재배치가 아니다. 화면별 실제 최소 크기, 겹침 및 scroll/focus 정책을 승인하고 엔진에서 검증한다. 원본 게임 소스 또는 실제 gameplay의 변경 없음.
- 추가 검증 도구 qa_review.mjs 및 .gitignore: 산출물 전용 폴더에 작성, 로컬 브라우저 테스트 출력은 .qa/에 격리·Git 제외. 실행 승인 후 사용하며 자동화 구현 예정인 production Godot validator와 구분한다.
