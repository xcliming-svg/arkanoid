# 지속 개발 및 변경 관리

아래는 0.1.1 운영 초안이다. 신규 개발, 승인 및 예외 처리는 [현행 UI 가이드](UI_DESIGN_SYSTEM.md)를 따른다. 아래 버전 체계와 횟수 기준은 검토용 제안이다.

책임: 사용자=디자인/기능/권리 승인; 구현 담당=규칙·토큰/Scene 변경·영향 분석; 검증 담당=게이트, 증적 및 golden 승인 검토(동일인 가능, 별도 단계). 리뷰 전 승인 상태 pending 유지.

신규 UI: 요구·화면/상태·모델 연결 → 상위 가이드/토큰/컴포넌트/manifest 확인 → 유사 사례 비교 → 기존 variant/slot/property 재사용 → 확장 검토 → 공통 신규 제안 → 토큰 추가/영향 분석 → 계획/완료 기준 → 구현 → 검사→실패 수정→재검사 → Gallery/문서/manifest/결정 갱신 → 게이트 판정. 기존 기능·밸런스 변경은 별도 승인. 화면별 자체 스타일 체계 금지.

변경 순서: 기존 규칙 > 기존 variant > component 확장 > 규칙 개선 > 공통 규칙 추가 > 신규 component > 제한적 예외. token rename/delete는 consumer graph와 migration, deprecation 경로 포함. 버전 0.x draft; 승인 후 1.0, 기능/계약 호환 깨짐 major, 추가 minor, 교정 patch(프로젝트 제안). 생성물 수동 편집 금지; diff와 기준 hash/버전 검증. 토큰 변경은 consumer list, Godot scene/resource/HTML/Gallery, golden diff까지 확인.

예외 레코드: EX-ID / rule ID / scope & consumer / reason / alternatives / permitted range / risk / approval / introduced version / expiry or removal trigger / test. 예외가 2곳 이상 반복되면 공통 규칙 재검토(수치 자체는 운영 제안). pending 예외로 필수 게이트 통과 금지.

변경 요청 템플릿: DEC-ID, F/I/P/E 분류, source anchor, alternatives, token refs, affected scenes, assets/license, state/interaction, migration, test fixture, approval/status, date/version. 사용자 선택과 실측 근거 분리. 원본/파생물/사용처 및 권리 변경은 manifest 업데이트. 기존 AGENTS.md는 그대로 유지하고 승인 후 산출물 AGENTS.md의 추가 절만 통합한다.
