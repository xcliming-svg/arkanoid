# 기존 UI 문제 및 개선 후보 (정적 근거)
평가 기준은 UI_VALIDATION.md. 런타임 검사 미실행이므로 전체 점수 산출 금지. 정적 규칙 위반 및 충돌과 실제 외형 미확인 위험을 구분. 정상 항목 나열 제외.

| ID/우선순위 | 문제/근거 | 위반·영향 | 개선 및 검증 |
|---|---|---|---|
| A01 P0 | target Router.ALLOWED result→menu만; HTML 결과는 tree/next/retry/menu (index 875, 2824 전후) | R-001 기능 보존 누락 위험 | route 계약/세션 snapshot 확장 별도 승인; 모든 경로+save failure 테스트 |
| A02 P0 | HTML 새 전투는 영구 스킬/코인 유지, 이어하기는 페이지 세션; target 새 게임은 저장 덮어쓰기 확인, 파일 기반 이어하기 | R-001 데이터 의미 충돌 | '새 게임'과 '새 전투' 구분, save migration/version/rollback. 사용자 승인 전 기능 변경 금지 |
| A03 P0 | HTML applyCombatValues() 빈 함수 2379; target battle/tree placeholders | R-001 시각 구현으로 실제 스킬 효과 완료 처리 위험 | 모델/스킬별 효과/밸런스 목록 별도 승인, UI 명령 mock과 실게임 테스트 분리 |
| A04 P1 | 8px 폰트 CSS 9px, HUD 8~10 논리 px (1970~1981), zoom .6 | R-T01/X01 위험: 작은 잉크/비정수 | 기존 8/9/10과 native-size/확대 후보 비교, 최소 창·다국어·DPI 실측 |
| A05 P1 | 구매 40×18+3 여유, 닫기 18 hit (UI_RULES) | R-S02 작은 입력 영역 위험, 인접/HP 겹침 | hit 확대 vs layout, 0~6+wall, keyboard/click boundary QA |
| A06 P1 | 원본·custom·runtime recolor 혼재 (1875~1932,2248~2298), 실패 시 원본 fallback | R-A01/C03 색 및 상태의 단일 기준 이탈 위험 | 파생 asset recipe/hash, alpha/corner 픽셀 golden, fail visible log; fallback 승인 |
| A07 P1 | 여러 독립 keydown listener (1824,2145,2745,2836), CSS/DOM inert + stopImmediatePropagation | R-I01 모달/포커스 경합 위험. 실제 중복 발생 단정 안 함 | router/input owner, _unhandled_input guard, simultaneous tests |
| A08 P1 | browser confirm (2715,2816~2818), native title tooltip (2120,2127), font/palette UI 자체와 불일치 | R-F01/I01/X01; focus/locale/visual 통제 어려움 | C04/C16, cancel focus restore, tooltip keyboard/overflow QA |
| A09 P1 | tree locked 노드는 concealed인데 detail text에 n.name/n.desc 세팅 (2541~2552). 12월 4일 과거 실제 locked-detail 캡처에서도 이름/설명/조건 표시 확인 | R-001 정보 공개 범위 계약 검토; 노드 은폐와 상세 공개가 다른 기존 동작이며 결함 단정 금지 | 최신 runtime 재현 및 유지/은폐 범위 승인; 승인 없이 정보 변경 금지 |
| A10 P1 | target ui_layout.gd per-call overrides padding 20, sep 12, font rounding, foundation theme flat | R-003/004/002 target foundation 스타일과 source custom 불일치 | 공통 Theme/variations 생성, 기존 기능/실제 입력 보존, screen diffs |
| A11 P1 | target settings bus-only + apply/cancel, source fullscreen/scenery/motion/SFX 즉시 저장 | R-001 설정 의미/기능 차이 | schema v2 또는 별도 설정 계약 승인, rollback/unsupported platform test |
| A12 P1 | 원본 GuiAssets 권리 문서 미확인, 공개 repo; Willosuna pack redistribution 금지 | R-A01 권리 게이트 | 권리 증빙 전 approved path 복사/commit 금지 |
| A13 P2 | source price compactPrice, tree full coins, 숫자 동적(2015,2120~2132) | R-T02 큰 값/번역 안정성 위험 | full accessible value, max value fixtures, row width/overflow tests |
| A14 P2 | CSS pixels + canvas transforms + world seasons + tree scale (934~964,2407~2494) | R-L02/E01 정렬·hit 동기화 위험 | 좌표 변환 단일 geometry model, boundary property tests |
| A15 P2 | graph rebuild innerHTML(2540) 및 renderLoadout; drag clear on render(2537) | R-P01/I01 focus/gesture 비용·상태 소실 위험 | model diff 갱신, render during drag 정책, profile actual 40/expanded |
| A16 P2 | 5 icon themes 비교 및 debug controls 노출 경로 (UI_RULES, 892~908, 2698~2744) | R-A01 사용자 기본 정책/디버그 분리 필요 | 정식 기본 Willosuna; 비교 기능 폐기/보존 승인, 출시 debug 경로 차단 |
| A17 P2 | frame/edge palette lockedEdge #414650 대비 panel 1.42:1 (정적 계산) | R-C02 위험: 상태 정보가 선 색에만 의존하면 부족. 장식 edge는 일반 텍스트 기준 비적용 | shape/lock/info + contrast on actual tree #151923, 색각 시뮬 및 실제 QA |
| A18 P2 | 현재 target locale ko, source 일부 detail/완료 다국어 label이나 데이터는 한국어 (2382~2390) | R-T02 번역 범위 불명확 | locale fallback·glyph coverage·문자열 길이, 전체 번역은 별도 요구 |

P0=기능/데이터 승인 선행, P1=공통화/접근성/권리 차단, P2=개선/실측. A04/A05/A07/A09/A13~A17은 위험 또는 정적 후보이며 런타임 결함 단정 금지. 점수는 U/NOT_RUN, 관측 가능한 정적 사실과 실제 평가를 분리한다.

## 0.1.1 추가 문제/개선 대상 (역사적 증거와 현재 소스 분리)
| ID | 근거와 문제 | 개선 및 검증 |
|---|---|---|
| A19 P1 | 실제 저장 stone/b/selected.png는 밝은 링 #E4E4D8(157px) 및 #868A81(141px), 런타임 recolorSelectionFrame의 gold selection과 불일치. 원본 atlas normal/pressed는 각각 169/169 RGBA 일치하나 resume는 runtime recolor/alpha flatten. 파일명만으로 최종 외형 결정하면 오류 | R-A01/C03/F01: 파생물 recipe 기반, 승인된 gold 렌더 비교, fallback을 명시하고 파일과 runtime의 diff 기록. Gallery는 stored selected를 기본 fallback으로 사용하지 않음 |
| A20 P1 | 12월 4일 실제 HTML 캡처에서 전투 설정/트리 보기 select 및 구매 녹색 프레임과 메뉴 공통 회색 버튼의 역할별 외관 차이가 보임. 실제 source CSS에서도 --resume-* 별도 selector, 일반/구매용 에셋 구분 | R-004/C03: 조작 역할별 허용 variant 또는 공통 surface 통일 대안을 비교. 구매 버튼 기능적 강조 유지 여부 검토; 원본 전체 Theme 도입 금지 |
| A21 P1 | 12월 4일 실제 HTML 트리 기본 보기 캡처에서 하단 장착 스킬 문구가 이미지 경계에 걸린 모습, 상세 보기 캡처에서는 문구가 보임 | R-L03/E01: band/slot caption 및 viewport bottom edge 재측정. 캡처가 최신 코드/동일 상태라는 단정 금지. 1024×576 및 작은 창/언어 변형에서 실측 |
| A22 P2 | 과거 별도 Godot 후보의 48px slot/12px text와 고정 detail은 실제 월드가 생략되고 중앙 bay 기준을 입증하지 못함 | R-L02/R-T01: 36/40/48 및 native font 8/10/12 비교. 원본 custom 보존과 확대 가능성·화면 가독성을 함께 평가, 후보의 과거 PASS를 제품 적용 PASS로 사용하지 않음 |

A09는 위와 같이 판정 수정. 이전 실제 캡처는 .tools/ui-review-update/ui-before-after.html(2026-12-04, 기존 프로젝트)의 증거이며 현재 target 실행 증거가 아니다. 11개 Before/After 쌍 및 1 Gallery 이미지의 목록 확인, 이미지 12개(전투/메뉴/설정/승리/패배/트리/상세/방벽) 실제 관찰. 현재 실행 테스트 전 종합점수 미산출 유지.
