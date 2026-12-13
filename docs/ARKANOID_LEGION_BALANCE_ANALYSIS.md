# Arkanoid Legion V2.1 — 밸런스 계측 및 인수 자료
2026-12-14. 밸런스 튜닝 제외. 기존 결과 보존, 신규 기능 구현과 구분.

## 데이터 및 재현
- 원본 설계 §5 병종, §6 스테이지, §7 80구간, §8 성장. data/legion/enemies.json, stages.json, tests/legion_tiers.json. 독립 원본 대조 181/181 행 일치(49+16+80+36). 수치 변경 없음.
- tests/legion_campaign_runner.gd: 실제 Godot runtime, stage/seed/policy/tier/loadout/aim/admission/formation/upgrade/element/bottom 등의 인자와 JSON 결과. P0/P1/P2/P3 및 T0~T7 설정은 기존 코드/데이터 유지. 정식 738 사례는 tools/verify_legion.ps1 -Acceptance 경로 유지. 명령: `& .\tools\verify_legion.ps1 -Full -Export -Resume -Acceptance`. 동일 seed와 전체 인자, engine/source hash 고정. 정상 인수와 격리 진입 probe/강제 종료 fixture를 분리. 신규 정식 인수 미실행.
- 조정 가능한 위치(이번 변경 금지): 병종 HP/속도/공격/주기 및 저항과 행동 data/legion/enemies.json, 예정 병력/시간표/계수 data/legion/stages.json, V5 스킬 정의/모델 scripts/session 및 V5 원본 명세, 시험 성장 tests/legion_tiers.json. runtime 물리·경계·수명 계약은 단순 밸런스 변수로 취급하지 않는다.

## 이전 실패 (현재 결과로 혼용 금지)
출처 build/legion/implementation-31B0FFD4-dev-combat-results.json 및 implementation-31B0FFD4-dev-entry-results.json. 이전 소스 31B0FFD4, seed501, Godot 4.7.2.
| 사례 | 정책 | 요청 / 실제 입장 | 처치 | 종료 | 판정 |
|---|---|---:|---:|---|---|
| S03 T1 | P0 | 98/98 | 54 | 4913틱, HP0, 예정 미도래538 | 패배 |
| S09 T3 | P0 | 432/411 | 105 | 3291틱, HP0, 만료21, 예정 미도래5194 | 패배 및 입장 누락 |
| S16 마지막 패킷 격리 | strict-row legacy | 190/28 | 해당 없음 | 240틱, 강화64/28, 누락162 | FAIL |
| S16 마지막 패킷 격리 | z-two-front 시험 | 190/41 | 해당 없음 | 240틱, 강화64/41, 누락149 | FAIL |
S16 격리 시험은 정상 전투가 아님. 과거 HZ/stream 시험도 제품 정책이나 현재 성과로 해석하지 않는다. S03/S09 HP0가 직접 패배 사유이며 전체 원인 규명은 미완; S09와 S16의 만료/누락 문제도 별도 기능/인수 잔여로 추적. S16 시간표/승리 기준 완화 및 시험 정책 채택 금지.

## 이번 기능 검증
최종 해시 DD0633DC6BE91BADB40C48CC18C99DEC5FF46A3E1DC3090F310B16CEB72641DD. 구현 검사 14/14, strict/staged S01 checkpoint parity 각각 seed501 P0 lead 10800틱, 요청/입장/처치214, HP100. 격리된 자동 플레이 재현성 증거이며 전체 정상 인수나 밸런스 성공으로 환산하지 않는다. Z 190명 반복 배치의 역할 및 전열 2겹 계약 PASS; 현재 S16 전체 입장 재시험 NOT_RUN.

## 현재 계측/공백
기존 campaign JSON: requested/admitted/entered/expired/not_due, enhanced 별도 요청/입장/처치/누락, damage_by_skill, kills, HP min/end/loss_net/recovery_net, 구간 history, peak active/pending/balls/shots, interceptions, longest_wait, 정책/seed/tier/엔진. 원시 로그와 이전 실패를 build/legion에서 삭제하지 않음. 신규 archive/ 하위에 이전 결과 및 체크별 로그/스탬프, 새 실행 조건 분리 보존. 기존 24행 campaign-results.json은 과거 결과이며 정식 738 완료 아님.
미완: 병종별 피해·처치·생존시간의 전체 개체 통계, 개별 normal/enhanced 및 스킬 발사/명중/접촉/반사 상세 집계, 성벽 피해/회복 총량(net과 별개), 구간별 상세 교차 집계와 계측 회귀 테스트. 기존 계측의 일부 동작은 S01 실제 결과로 확인했으나 전체 계측 인수 미완. 밸런스 튜닝 하지 않음. 최종 기획 인수 기준 그대로 유지.
