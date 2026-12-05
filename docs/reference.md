# 기존 데모 참조 기준 (2026-12-05)

원본: C:/GPT-Workspace/castle-arkanoid/demo/index.html 및 UI_RULES.md.
원본 프로젝트는 수정하거나 복사하지 않는다. HTML/JS와 기존 Godot 로직은 전부 재구현 대상.
아래 내용은 현재 데모에서 관찰된 시각 규칙이며 확정 디자인이 아니다.

- 최신 HUD 상수: 1024×576, 32px 월드 격자. 초기 CSS 960×540 흔적은 구 기준이다.
- 화면 후보: 메인 메뉴, 전장, 스킬 트리, 설정 및 결과 팝업.
- 픽셀 아트 월드, nearest texture filter. UI 픽셀 폰트는 Fusion Pixel 8/10/12px 계열.
- 스킬/전투 슬롯: stone/b 40×40, 내부 32×32, 일반 간격 8px, 방벽 간격 16px.
- 기본 프레임 #B9B9AD / #868A81, 내부 #2B2F36, 외곽 #16191B.
- 선택 프레임 #E0C58A / #AD9565, 텍스트 #C6BAAD, 코인 #FAD246.
- Hover: 프레임/배경 RGB만 1.25배. 아이콘/텍스트/알파/크기 유지.
- 패널: 4px nine-slice, 12px 패딩. 스킬 트리 배경 #151923, 32px 격자.
- 실제 화면 비율 및 UI 렌더링은 Godot에서 별도 검증한다.

## 에셋 인수 후보

| 용도 | 기존 경로 (demo/ 기준) |
|---|---|
| 성/지형 | assets/source.png, Medieval Kingdoms 원본 시트 |
| 적 | assets/monster-source.png |
| UI 프레임 | assets/slot-border-palettes/stone/b/ |
| 일반 버튼 | assets/original-gui-profiles/b/buttons/ |
| 관리 버튼 | assets/gui-management-assets/ |
| HUD | assets/hud/ |
| 스킬 트리 | assets/skill-tree/ |
| 아이콘 | pixel-cursors-icons-r4/x1/ |
| 폰트 | fusion-pixel-font-8px/10px/12px 계열 TTF 및 라이선스 |

기존 Godot data/arena/art/에도 가공된 전장 에셋이 있다. 기존 data/arena/NOTICE.txt는 이전 저장소에서 5개 가공 리소스에 대해 소유자가 공개 허용을 확인했다고 기록한다. 신규 공개 저장소에도 적용되는지는 별도 확인한다.
Willosuna 원본은 게임 사용/수정이 허용되나 독립 에셋 팩/라이브러리/컬렉션 재배포가 금지된다. 기타 에셋도 개별 라이선스 검토 후 선별한다.
기존 데모의 원본 에셋, 폰트, 내장 base64 및 구매 ZIP은 신규 저장소에 복사하지 않았다.
